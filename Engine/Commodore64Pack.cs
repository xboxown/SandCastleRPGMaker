namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Ultima 5 Commodore 64 game's data, as the 6502 player (Player/c64/main.s) reads it at $3000 - made by the editor at Build.
/// The screen is multicolour bitmap mode (160 x 200, each 4 x 8 cell: the background and 3 colours of its own), so a 16 x 16 tile
/// is 4 cells (2 x 2): 32 bitmap bytes, 4 screen-matrix bytes (two colours each), 4 colour-RAM bytes - 40 bytes. A map square is
/// one such tile (its ground and the objects on it drawn together); a flag a tile: bit 0 blocked. The Avatar is a multicolour
/// hardware sprite (64 bytes, 3 colours).
///   $3000 "U5", tiles (0 = 256), map width, height, start x, y, sprite colour, sprite multicolour 1, 2,
///   then words: tiles, map, flags, sprite (addresses); 18-33 the Avatar's name (screen codes); 34 people; 35 their table (x, y,
///   look, wanders, talk address - 6 bytes each); 37 the looks (sprites, 64 bytes each); 39 how many looks; 40 their own colours - 48 bytes in all.
/// </summary>
public static class Commodore64Pack
{
    public const int Base = 0x3800, Top = 0xC000, TileBytes = 40;

    private static (int R, int G, int B) Rgb(int index) { uint c = Commodore64Limits.Palette[index]; return ((int)(c >> 16) & 255, (int)(c >> 8) & 255, (int)c & 255); }

    /// <summary>A pixel (ARGB) as one of the 16, or -1 when see-through.</summary>
    public static int Index(uint argb) => (argb >> 24) < 128 ? -1 : Commodore64Limits.NearestIndex((byte)(argb >> 16), (byte)(argb >> 8), (byte)argb);

    private static int Closest(int index, int[] allowed)
    {
        if (index < 0) return 0;
        var (r, g, b) = Rgb(index);
        int best = 0; long bestD = long.MaxValue;
        for (int i = 0; i < allowed.Length; i++)
        {
            var (ar, ag, ab) = Rgb(allowed[i]);
            long d = 3L * (r - ar) * (r - ar) + 4L * (g - ag) * (g - ag) + 2L * (b - ab) * (b - ab);
            if (d < bestD) { bestD = d; best = i; }
        }
        return best;
    }

    /// <summary>A 16 x 16 picture (ARGB) as a C64 tile: 4 cells (top left, top right, bottom left, bottom right), each 8 rows of
    /// 4 double-wide pixels - black (00), the screen byte's high (01) and low (10) colours, the colour RAM's (11).</summary>
    public static byte[] Tile(uint[] px)
    {
        var o = new byte[TileBytes];
        for (int q = 0; q < 4; q++)
        {
            int ox = q % 2 * 8, oy = q / 2 * 8;
            var cell = new int[8, 4];
            var counts = new int[16];
            for (int y = 0; y < 8; y++)
                for (int m = 0; m < 4; m++)
                {
                    int left = Index(px[(oy + y) * 16 + ox + m * 2]), right = Index(px[(oy + y) * 16 + ox + m * 2 + 1]);
                    int c = left >= 0 ? left : right;
                    cell[y, m] = c;
                    if (c > 0) counts[c]++;
                }
            var top = Enumerable.Range(1, 15).Where(i => counts[i] > 0).OrderByDescending(i => counts[i]).Take(3).ToList();
            while (top.Count < 3) top.Add(top.Count == 0 ? 1 : top[0]);
            var allowed = new[] { 0, top[0], top[1], top[2] };
            for (int y = 0; y < 8; y++)
            {
                int b = 0;
                for (int m = 0; m < 4; m++) b |= (cell[y, m] <= 0 ? 0 : Closest(cell[y, m], allowed)) << ((3 - m) * 2);
                o[q * 8 + y] = (byte)b;
            }
            o[32 + q] = (byte)(top[0] << 4 | top[1]);
            o[36 + q] = (byte)top[2];
        }
        return o;
    }

    /// <summary>A 16 x 16 picture as a multicolour sprite (12 x 21 double-wide pixels, the picture in the middle): its 64 bytes and
    /// its colours - its own (10), multicolour 1 (01), multicolour 2 (11).</summary>
    /// <summary>The two colours every sprite shares (the VIC-II's $D025 / $D026): the most used across all the pictures.</summary>
    public static (int Multi1, int Multi2) SharedColours(IEnumerable<uint[]> pictures)
    {
        var counts = new int[16];
        foreach (var px in pictures) foreach (uint c in px) { int i = Index(c); if (i >= 0) counts[i]++; }
        var top = Enumerable.Range(0, 16).Where(i => counts[i] > 0).OrderByDescending(i => counts[i]).Take(2).ToList();
        while (top.Count < 2) top.Add(top.Count == 0 ? 0 : 1);
        return (top[0], top[1]);
    }

    /// <summary>A 16 x 16 picture as a multicolour sprite with the shared colours: its own colour (its most used of the others).</summary>
    public static (byte[] Data, int Own) SpriteShared(uint[] px, int multi1, int multi2)
    {
        var counts = new int[16];
        foreach (uint c in px) { int i = Index(c); if (i >= 0 && i != multi1 && i != multi2) counts[i]++; }
        int own = Enumerable.Range(0, 16).Where(i => counts[i] > 0).OrderByDescending(i => counts[i]).DefaultIfEmpty(multi1 == 1 ? 7 : 1).First();
        var allowed = new[] { own, multi1, multi2 };
        int[] pairOf = { 2, 1, 3 }; // own 10, multicolour 1 01, multicolour 2 11
        var data = new byte[64];
        for (int y = 0; y < 16; y++)
            for (int m = 0; m < 8; m++)
            {
                int left = Index(px[y * 16 + m * 2]), right = Index(px[y * 16 + m * 2 + 1]);
                int c = left >= 0 ? left : right;
                if (c < 0) continue;
                int col = m + 2, row = y + 2;
                data[row * 3 + col / 4] |= (byte)(pairOf[Closest(c, allowed)] << ((3 - col % 4) * 2));
            }
        return (data, own);
    }

    public static (byte[] Data, int Own, int Multi1, int Multi2) Sprite(uint[] px)
    {
        var cells = new int[16, 8];
        var counts = new int[16];
        for (int y = 0; y < 16; y++)
            for (int m = 0; m < 8; m++)
            {
                int left = Index(px[y * 16 + m * 2]), right = Index(px[y * 16 + m * 2 + 1]);
                int c = left >= 0 ? left : right;
                cells[y, m] = c;
                if (c >= 0) counts[c]++;
            }
        var top = Enumerable.Range(0, 16).Where(i => counts[i] > 0).OrderByDescending(i => counts[i]).Take(3).ToList();
        while (top.Count < 3) top.Add(top.Count == 0 ? 1 : top[0]);
        // bit pairs: 10 = own (top[0]), 01 = multicolour 1 (top[1]), 11 = multicolour 2 (top[2])
        int[] pairOf = { 2, 1, 3 };
        var data = new byte[64];
        for (int y = 0; y < 16; y++)
            for (int m = 0; m < 8; m++)
            {
                if (cells[y, m] < 0) continue;
                int which = Closest(cells[y, m], top.ToArray());
                int col = m + 2, row = y + 2;
                data[row * 3 + col / 4] |= (byte)(pairOf[which] << ((3 - col % 4) * 2));
            }
        return (data, top[0], top[1], top[2]);
    }

    /// <summary>A map as the C64 game has it: its squares, its people (their look, their talk's code), its events (their code).</summary>
    public sealed class Map
    {
        public int Width, Height, StartX, StartY;
        public Func<int, int, (string Key, uint[]? Picture, bool Blocked)> Square = (_, _) => ("", null, false);
        public List<(int X, int Y, uint[] Picture, byte[]? Talk)> People = new();
        /// <summary>Each person's fighting: hostile (their faction attacks the Avatar's), hit points, strength, their weapon's damage
        /// (bare hands 1), all their armour - in People's order.</summary>
        public List<(bool Hostile, int Hits, int Strength, int Weapon, int Armour)> Fighters = new();
        /// <summary>Each person's name (Join Party: the party's names in Ztats) - in People's order.</summary>
        public List<string> PeopleNames = new();
        /// <summary>Ultima 5's combat (Maps tab): the map its fights move to (its place in the list; -1: none); on a combat map, where
        /// the Avatar starts (its first party start square).</summary>
        public int CombatMap = -1, CombatStartX, CombatStartY;
        public List<(int X, int Y, byte[] Code)> Events = new();
        /// <summary>Things that can be picked up (Get): their square's look without them, their name, what they are (0 a thing,
        /// 1 a weapon, 2 armour) and its power (a weapon's damage, armour's points).</summary>
        public List<(int X, int Y, string Name, int Kind, int Power)> Things = new();
        public Func<int, int, (string Key, uint[]? Picture, bool Blocked)>? Ground;
    }

    /// <summary>The Avatar's numbers for Ztats: hit points, most hit points, strength, dexterity, intelligence, level, experience, mana.</summary>
    public static int[] AvatarStats = new int[8];

    /// <summary>Where a map is loaded (the map's chunk: its squares, people, events, their code).</summary>
    public const int MapArea = 0x7000;

    /// <summary>The disk's key for a map's chunk (each its own).</summary>
    public static ushort MapKey(ushort key, int map) { ushort k = (ushort)(key ^ (map + 1) * 0x1D31); return k == 0 ? (ushort)0x5EED : k; }

    /// <summary>
    /// The whole game for the disk: each map a hidden chunk (scrambled with its own key) - loaded at $6800 when the party goes there
    /// (through the 1581's code, at the player's request) - and the base block at $3000: the tiles every map uses (256 at most),
    /// their flags, the Avatar's sprite, the people's looks (31), the maps' list. Returns the base block.
    ///   base: "U5", tiles, maps, start map, start x, y, sprite colour, shared colours 1, 2; words: tiles 10, maps' list 12, flags 14,
    ///   sprite 16; 18-33 the Avatar's name; 37 looks, 39 how many, 40 their colours. The maps' list: 8 bytes a map - track, sector,
    ///   key (2), width, height, start x, y.
    ///   42 the names (16 screen codes each), 44 how many, 45 the Avatar's numbers (8 words: hits, most, STR, DEX, INT, level, exp, mana),
    ///   47 what each name is (2 bytes a name: 0 a thing, 1 a weapon, 2 armour; its power), 49 how many things the Avatar starts with,
    ///   50 them (2 bytes each: the name, 1 readied), 52 extra.s's chunk (track, sector, key: the player's second part, loaded at
    ///   $0800 at the start; track 0 none) - 56 bytes in all.
    ///   a map's chunk: width, height, people, their table (word), squares (word), events, their table (word), things (word 10, count 12:
    ///   x, y, the tile without it, its name), its combat map 13 (255 none), on a combat map the Avatar's start 14, 15 - 16 bytes; then the
    ///   squares (a tile a square), the people (x, y, look, flags 1 wanders 2 hostile, talk address, hit points, strength, weapon,
    ///   armour, name - 11 bytes),
    ///   the events (x, y, code address), the code.
    /// </summary>
    public static byte[] PackGame(List<Map> maps, int startMap, uint[]? avatar, string avatarName, D81Disk disk, ushort key, int[]? stats = null,
        List<(string Name, int Kind, int Power, bool Ready)>? startItems = null, byte[]? extra = null, List<(string Name, int Kind, int Power)>? itemNames = null)
    {
        var names = new List<string>();
        var kindOf = new Dictionary<int, (int Kind, int Power)>();
        // The names the talks and events were compiled with (Give / Remove Item, the item conditions) keep their numbers.
        foreach (var (inm, ik, ip) in itemNames ?? new())
        {
            string n = inm.Length > 16 ? inm[..16] : inm;
            if (names.Count >= 255) break;
            names.Add(n);
            if (ik != 0) kindOf[names.Count - 1] = (ik, Math.Clamp(ip, 1, 120));
        }
        int NameIndex(string n, int kind = 0, int power = 0)
        {
            n = n.Length > 16 ? n[..16] : n;
            int i = names.IndexOf(n);
            if (i < 0) { if (names.Count >= 255) return 0; names.Add(n); i = names.Count - 1; }
            if (kind != 0 && !kindOf.ContainsKey(i)) kindOf[i] = (kind, Math.Clamp(power, 1, 120));
            return i;
        }
        // The Avatar's starting things (MAXCARRY 32 on the C64).
        var start = new List<byte>();
        foreach (var it in (startItems ?? new()).Take(32)) { start.Add((byte)NameIndex(it.Name, it.Kind, it.Power)); start.Add((byte)(it.Ready && it.Kind != 0 ? 1 : 0)); }
        if (maps.Count == 0) throw new InvalidOperationException("There is no map.");
        var tiles = new List<byte[]>();
        var flags = new List<byte>();
        var byKey = new Dictionary<string, int>();
        // Sprites: the Avatar and everyone on every map, sharing two colours.
        var allPeople = maps.SelectMany(m => m.People).ToList();
        var (multi1, multi2) = SharedColours(allPeople.Select(p => p.Picture).Prepend(avatar ?? new uint[256]));
        var looks = new List<(byte[] Data, int Own)>();
        var lookOf = new Dictionary<uint[], int>();
        foreach (var pic in allPeople.Select(p => p.Picture).Distinct())
        {
            if (looks.Count >= 31) break;
            lookOf[pic] = looks.Count;
            looks.Add(SpriteShared(pic, multi1, multi2));
        }
        var directory = new List<byte>();
        for (int mi = 0; mi < maps.Count; mi++)
        {
            var m = maps[mi];
            int w = Math.Min(m.Width, Commodore64Limits.MaxMapWidth), h = Math.Min(m.Height, Commodore64Limits.MaxMapHeight);
            var squares = new byte[w * h];
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    var (k, pic, blocked) = m.Square(x, y);
                    k += blocked ? "|B" : "";
                    if (!byKey.TryGetValue(k, out int index))
                    {
                        if (tiles.Count >= 256) throw new InvalidOperationException("More than 256 different squares (tiles with what stands on them) in the game - the Commodore 64 holds 256.");
                        index = tiles.Count;
                        byKey[k] = index;
                        tiles.Add(pic is null ? new byte[TileBytes] : Tile(pic));
                        flags.Add((byte)(blocked ? 1 : 0));
                    }
                    squares[y * w + x] = (byte)index;
                }
            // The things to pick up: x, y, the tile under them (the square without them), their name.
            var things = new List<byte>();
            int nthings = 0;
            foreach (var t in m.Things.Where(t => t.X < w && t.Y < h).Take(32))
            {
                var (gk, gpic, gblocked) = (m.Ground ?? m.Square)(t.X, t.Y);
                gk += gblocked ? "|B" : "";
                if (!byKey.TryGetValue(gk, out int gi))
                {
                    if (tiles.Count >= 256) break;
                    gi = tiles.Count; byKey[gk] = gi;
                    tiles.Add(gpic is null ? new byte[TileBytes] : Tile(gpic));
                    flags.Add((byte)(gblocked ? 1 : 0));
                }
                things.AddRange(new[] { (byte)t.X, (byte)t.Y, (byte)gi, (byte)NameIndex(t.Name, t.Kind, t.Power) });
                nthings++;
            }
            var people = m.People.Select((p, i) => (p, f: i < m.Fighters.Count ? m.Fighters[i] : (false, 10, 10, 1, 0), n: i < m.PeopleNames.Count ? m.PeopleNames[i] : "someone")).Where(t => lookOf.ContainsKey(t.p.Picture) && t.p.X < w && t.p.Y < h).Take(Commodore64Limits.MaxCharactersPerMap).ToList();
            var events = m.Events.Where(e => e.X < w && e.Y < h && e.Code.Length > 0).Take(255).ToList();
            var chunk = new List<byte>(new byte[16]);
            int squaresAt = MapArea + chunk.Count; chunk.AddRange(squares);
            int peopleAt = MapArea + chunk.Count;
            int eventsAt = peopleAt + people.Count * 11;
            int codeAt = eventsAt + events.Count * 4;
            var code = new List<byte>();
            foreach (var (p, f, pn) in people)
            {
                int at = p.Talk is { Length: > 0 } ? codeAt + code.Count : 0;
                if (p.Talk is { Length: > 0 }) code.AddRange(p.Talk);
                // x, y, look, flags (1 wanders, 2 hostile), talk, hit points, strength, weapon, armour
                chunk.AddRange(new[] { (byte)p.X, (byte)p.Y, (byte)lookOf[p.Picture], (byte)(1 | (f.Item1 ? 2 : 0)), (byte)at, (byte)(at >> 8), (byte)Math.Clamp(f.Item2, 1, 255), (byte)Math.Clamp(f.Item3, 1, 255),
                    (byte)Math.Clamp(f.Item4, 1, 120), (byte)Math.Clamp(f.Item5, 0, 120), (byte)NameIndex(pn) });
            }
            foreach (var e in events)
            {
                int at = codeAt + code.Count;
                code.AddRange(e.Code);
                chunk.AddRange(new[] { (byte)e.X, (byte)e.Y, (byte)at, (byte)(at >> 8) });
            }
            chunk.AddRange(code);
            int thingsAt = MapArea + chunk.Count; chunk.AddRange(things);
            chunk[10] = (byte)thingsAt; chunk[11] = (byte)(thingsAt >> 8); chunk[12] = (byte)nthings;
            chunk[13] = (byte)(m.CombatMap >= 0 && m.CombatMap < maps.Count ? m.CombatMap : 255);
            chunk[14] = (byte)Math.Clamp(m.CombatStartX, 0, w - 1); chunk[15] = (byte)Math.Clamp(m.CombatStartY, 0, h - 1);
            if (MapArea + chunk.Count > Top) throw new InvalidOperationException($"Map {mi + 1} with its people and events is {chunk.Count} bytes - the Commodore 64 holds {Top - MapArea} for a map.");
            chunk[0] = (byte)w; chunk[1] = (byte)h; chunk[2] = (byte)people.Count; chunk[3] = (byte)peopleAt; chunk[4] = (byte)(peopleAt >> 8);
            chunk[5] = (byte)squaresAt; chunk[6] = (byte)(squaresAt >> 8); chunk[7] = (byte)events.Count; chunk[8] = (byte)eventsAt; chunk[9] = (byte)(eventsAt >> 8);
            ushort mk = MapKey(key, mi);
            var at2 = disk.AddHidden(chunk.ToArray(), mk);
            directory.AddRange(new[] { (byte)at2.Track, (byte)at2.Sector, (byte)mk, (byte)(mk >> 8), (byte)w, (byte)h, (byte)Math.Clamp(m.StartX, 0, w - 1), (byte)Math.Clamp(m.StartY, 0, h - 1) });
        }
        var me = SpriteShared(avatar ?? new uint[256], multi1, multi2);
        var o = new List<byte>(new byte[56]);
        int tilesAt = Base + o.Count; foreach (var t in tiles) o.AddRange(t);
        int flagsAt = Base + o.Count; o.AddRange(flags); o.AddRange(new byte[256 - flags.Count]); // 256: any tile number reads a flag
        int spriteAt = Base + o.Count; o.AddRange(me.Data);
        int looksAt = Base + o.Count; foreach (var l in looks) o.AddRange(l.Data);
        int coloursAt = Base + o.Count; foreach (var l in looks) o.Add((byte)l.Own);
        int dirAt = Base + o.Count; o.AddRange(directory);
        int namesAt = Base + o.Count; foreach (var n in names) for (int i = 0; i < 16; i++) o.Add(i < n.Length ? Commodore64Build.ScreenCode(n[i]) : (byte)32);
        int statsAt = Base + o.Count; foreach (int v in (stats ?? new int[8]).Concat(new int[8]).Take(8)) { o.Add((byte)Math.Clamp(v, 0, 65535)); o.Add((byte)(Math.Clamp(v, 0, 65535) >> 8)); }
        int kindsAt = Base + o.Count; for (int i = 0; i < names.Count; i++) { var kp = kindOf.TryGetValue(i, out var v) ? v : (0, 0); o.Add((byte)kp.Item1); o.Add((byte)kp.Item2); }
        int startAt = Base + o.Count; o.AddRange(start);
        if (Base + o.Count > MapArea) throw new InvalidOperationException($"The game's tiles and looks are {o.Count} bytes - the Commodore 64 holds {MapArea - Base} (fewer different squares or looks).");
        var head = o;
        head[0] = (byte)'U'; head[1] = (byte)'5';
        head[2] = (byte)(tiles.Count & 255); head[3] = (byte)maps.Count; head[4] = (byte)startMap;
        head[5] = directory[startMap * 8 + 6]; head[6] = directory[startMap * 8 + 7];
        head[7] = (byte)me.Own; head[8] = (byte)multi1; head[9] = (byte)multi2;
        void Word(int at, int v) { head[at] = (byte)v; head[at + 1] = (byte)(v >> 8); }
        Word(10, tilesAt); Word(12, dirAt); Word(14, flagsAt); Word(16, spriteAt);
        for (int i = 0; i < 16; i++) head[18 + i] = i < avatarName.Length ? Commodore64Build.ScreenCode(avatarName[i]) : (byte)32;
        Word(37, looksAt); head[39] = (byte)looks.Count; Word(40, coloursAt);
        Word(42, namesAt); head[44] = (byte)names.Count; Word(45, statsAt);
        Word(47, kindsAt); head[49] = (byte)(start.Count / 2); Word(50, startAt);
        if (extra is { Length: > 0 })
        {
            if (extra.Length > 0x800) throw new InvalidOperationException("extra.bin is more than 2 KB - rebuild Player/c64.");
            ushort ek = MapKey(key, 250);
            var ex = disk.AddHidden(extra, ek);
            head[52] = (byte)ex.Track; head[53] = (byte)ex.Sector; head[54] = (byte)ek; head[55] = (byte)(ek >> 8);
        }
        return o.ToArray();
    }

    /// <summary>The disk's hidden game: the player's code (game.prg, at $1000) padded to $3000, then the data.</summary>
    public static byte[] GamePrg(byte[] playerPrg, byte[] data)
    {
        int load = playerPrg[0] | playerPrg[1] << 8;
        int codeLength = playerPrg.Length - 2;
        if (load + codeLength > Base) throw new InvalidOperationException("The player's code runs past $3000.");
        var o = new byte[2 + (Base - load) + data.Length];
        o[0] = playerPrg[0]; o[1] = playerPrg[1];
        Array.Copy(playerPrg, 2, o, 2, codeLength);
        Array.Copy(data, 0, o, 2 + (Base - load), data.Length);
        return o;
    }
}
