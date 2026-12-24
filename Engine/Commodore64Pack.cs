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
    /// <summary>A saved game on the C64: $C400-$C7FF whole (Player/c64/extra.s xsave).</summary>
    public const int SaveBytes = 1024;
    /// <summary>The most a Command Key's event may be ($6D00-$6EFF).</summary>
    public const int ScriptBytes = 512;
    /// <summary>Instead of a Command Key's name: its chunk is machine code (the magic's parts) or a page of its data.</summary>
    public const string CodePart = "\u0001code";
    /// <summary>Where the looks are loaded and extra3.s runs after.</summary>
    public const int LooksAt = 0x6800;
    public const int Base = 0x3800, Top = 0xB900, TileBytes = 40;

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
    /// <summary>A picture for the screen at cell column cx, row cy (multicolour, the background black): w x h cells, px w * 8 x h * 8 (every
    /// other pixel taken). Its chunk (scene.s): cx, cy, w, h, the bitmap rows, the screen rows, the colour rows.</summary>
    public static byte[] Picture(uint[] px, int cx, int cy, int w, int h)
    {
        var bitmap = new byte[w * h * 8]; var screen = new byte[w * h]; var colour = new byte[w * h];
        for (int r = 0; r < h; r++)
            for (int c = 0; c < w; c++)
            {
                var cell = new int[8, 4]; var counts = new int[16];
                for (int y = 0; y < 8; y++)
                    for (int m = 0; m < 4; m++)
                    {
                        int at = (r * 8 + y) * w * 8 + c * 8 + m * 2;
                        int left = Index(px[at]), right = Index(px[at + 1]), k = left >= 0 ? left : right;
                        cell[y, m] = k;
                        if (k > 0) counts[k]++;
                    }
                var top = Enumerable.Range(1, 15).Where(i => counts[i] > 0).OrderByDescending(i => counts[i]).Take(3).ToList();
                while (top.Count < 3) top.Add(top.Count == 0 ? 1 : top[0]);
                var allowed = new[] { 0, top[0], top[1], top[2] };
                for (int y = 0; y < 8; y++)
                {
                    int b = 0;
                    for (int m = 0; m < 4; m++) b |= (cell[y, m] <= 0 ? 0 : Closest(cell[y, m], allowed)) << ((3 - m) * 2);
                    bitmap[(r * w + c) * 8 + y] = (byte)b;
                }
                screen[r * w + c] = (byte)(top[0] << 4 | top[1]); colour[r * w + c] = (byte)top[2];
            }
        return new byte[] { (byte)cx, (byte)cy, (byte)w, (byte)h }.Concat(bitmap).Concat(screen).Concat(colour).ToArray();
    }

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
    public sealed record Door(string Key, uint[]? Closed, uint[]? Open, bool StartsOpen, bool StartsLocked, bool Magic, string KeyName, int Difficulty, string Name);

    /// <summary>A container on a square: its lock (Player/c64/extra4.s; a door's rules), whether it blocks.</summary>
    public sealed record Box(string Key, bool Locked, bool Magic, string KeyName, int Difficulty, string Name);

    /// <summary>A change an event makes (EXT WORLD - Player/c64/extra2.s): on map Map, square X, Y. Thing at least 0: that one of its Things is there
    /// now (There) or gone; Door: "Open", "Closed", "Locked", "Unlocked"; else the square shows Look.</summary>
    public sealed record Change(int Map, int X, int Y, int Thing = -1, bool There = false, string? Door = null, (string Key, uint[]? Picture, bool Blocked, bool Stops, string? Name)? Look = null);

    public sealed record Vehicle(string Key, uint[] Picture, uint[] Boarded, string Name, int Kind, string Deed, bool Blocked, uint[][]? Ways = null); // Ways: its looks going N, E, S, W (else Boarded alone)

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
        /// <summary>The experience each is worth, killed - in People's order.</summary>
        public List<int> PeopleExperience = new();
        public List<int> PeopleDexterity = new();
        public List<int> PeopleMana = new();
        public List<int> PeopleLevel = new(); // (after the magic points: Join gives it - the circles they can cast) // (after the dexterities: Join gives it - a party member casts with it) // (after the people's records: Join gives it to the party member - their blows land by it)
        /// <summary>Ultima 5's combat (Maps tab): the map its fights move to (its place in the list; -1: none); on a combat map, where
        /// the Avatar starts (its first party start square).</summary>
        public int CombatMap = -1, CombatStartX, CombatStartY;
        public List<(int X, int Y, byte[] Code)> Events = new();
        /// <summary>Things that can be picked up (Get): their square's look without them, their name, what they are (0 a thing,
        /// 1 a weapon, 2 armour) and its power (a weapon's damage, armour's points).</summary>
        public List<(int X, int Y, string Name, int Kind, int Power)> Things = new();
        /// <summary>What lies in the containers of this map (U, O and a way): the container's square, the thing.</summary>
        public List<(int X, int Y, string Name, int Kind, int Power)> Inside = new();
        public Func<int, int, Box?>? BoxAt;
        /// <summary>A vehicle on a square (Player/c64/ride.s): 1 on land, 2 on water, 3 in the air, 4 on water with sails (the wind); its picture there, its look boarded, its deed.</summary>
        public Func<int, int, Vehicle?>? VehicleAt;
        /// <summary>Water (Tile Properties), nothing on it that blocks: boats go there.</summary>
        public Func<int, int, bool>? WaterAt;
        /// <summary>Of Things: those not there at the start (an event puts them there), those events take away or put there that can't be picked up.</summary>
        public HashSet<int> Hidden = new(), Fixtures = new();
        /// <summary>The square of Things' number n without it (null: Ground).</summary>
        public Func<int, (string Key, uint[]? Picture, bool Blocked)?>? BareOf;
        public Func<int, int, (string Key, uint[]? Picture, bool Blocked)>? Ground;
        /// <summary>The name of the thing standing on a square (Look, Search); null: nothing.</summary>
        public Func<int, int, string?>? NameAt;
        /// <summary>A missile stops at this square (a wall, bars, a solid thing).</summary>
        public Func<int, int, bool>? StopsMissile;
        /// <summary>A door on a square (null: none): its square's look closed and open (key, picture), how it starts, its lock.</summary>
        public Func<int, int, Door?>? DoorAt;
        /// <summary>A thing on a square that can be moved (Move Object): its own key and picture, its name; null: none.</summary>
        public Func<int, int, (string Key, uint[]? Picture, string Name)?>? MovableAt;
        /// <summary>Each person's schedule (in People's order; empty: none): its entries - the 3-hour period (0-7), the activity
        /// (Engine/AppleIIgs.cs ActivityCode: 0 stand, 1 wander, 2 sleep, 3 / 4 pace, 5 loiter...), the spot.</summary>
        public List<List<(int Period, int Act, int X, int Y)>> Schedules = new();
        /// <summary>The lit lights (light sources lit from the start): their square, their globe's level (Engine/U6Lighting.cs).</summary>
        public List<(int X, int Y, int Level)> Lights = new();
        /// <summary>Ultima 5's minutes a turn on this map (Maps tab).</summary>
        public int MinutesPerTurn = 1;
        /// <summary>A 3D dungeon (Maps tab; Ultima 5): its walls - the slot on each square's north (West false) or west edge, x up to the
        /// width and y up to the height (the far edges too); the 48 slots (seen, its C64 colour, its kind, a key's name); the ceiling's
        /// and floor's C64 colours.</summary>
        public bool Dungeon;
        public Dictionary<(int X, int Y, bool West), int> Walls = new();
        public List<(bool Seen, int Colour, int Kind, string Key)> Slots = new();
        public int CeilingColour = 11, FloorColour = 9;
        /// <summary>The map's music on the C64: its own SID song (compiled; kept in its chunk), or a song of the music bank (combat
        /// maps: the combat music), 255 none.</summary>
        public byte[]? Song;
        public int SongIndex = 255;
        /// <summary>The map's Cave zones (Zones: always dark - night's light; ground floor).</summary>
        public List<(int X, int Y, int W, int H)> Caves = new();
    }

    /// <summary>
    /// A map's drive chunk: what the 1581 keeps in its own RAM ($0A00-$0BFF) for this map and works with as the game's second
    /// computer (Player/c64/cop.s) - the schedules, the lit lights, the light's steps through the day, the globes' tables. 512 bytes:
    ///   0 people, 1 [32] first entry, 33 [32] entries, 65 lights, 66 [16] x, 82 [16] y, 98 [16] level, 114 steps, 115 [16] minute low,
    ///   131 [16] minute high, 147 [16] level, 163 [6] squares 0-25, 169 [40] the globes' thresholds, 210 [100] entries (period * 16 +
    ///   activity: 0 stays, 1 wanders, 3 / 4 paces), 310 [100] x, 410 [100] y.
    /// </summary>
    public static byte[] DriveChunk(List<List<(int Period, int Act, int X, int Y)>> schedules, List<(int X, int Y, int Level)> lights,
        List<(int Minute, int Level)> lightSteps, int width, int height)
    {
        var c = new byte[512];
        int n = Math.Min(32, schedules.Count), e = 0;
        c[0] = (byte)n;
        for (int i = 0; i < n; i++)
        {
            c[1 + i] = (byte)e;
            int count = 0;
            foreach (var (period, act, x, y) in schedules[i].OrderBy(s => s.Period))
            {
                if (e >= 100) break;
                // sleep stays like stand; loiter and the work wander round the spot like wander (schedule.s); sit stands
                int a = (act & 0x7F) switch { 1 or 5 or 6 or 7 => 1, 3 => 3, 4 => 4, _ => 0 };
                c[210 + e] = (byte)((period & 7) << 4 | a);
                c[310 + e] = (byte)Math.Clamp(x, 0, width - 1);
                c[410 + e] = (byte)Math.Clamp(y, 0, height - 1);
                e++; count++;
            }
            c[33 + i] = (byte)count;
        }
        var ls = lights.Where(l => l.X < width && l.Y < height && l.Level > 0).Take(16).ToList();
        c[65] = (byte)ls.Count;
        for (int i = 0; i < ls.Count; i++) { c[66 + i] = (byte)ls[i].X; c[82 + i] = (byte)ls[i].Y; c[98 + i] = (byte)Math.Min(10, ls[i].Level); }
        var st = lightSteps.Take(16).ToList();
        c[114] = (byte)st.Count;
        for (int i = 0; i < st.Count; i++) { c[115 + i] = (byte)st[i].Minute; c[131 + i] = (byte)(st[i].Minute >> 8); c[147 + i] = (byte)st[i].Level; }
        byte[] sq = { 0, 1, 4, 9, 16, 25 };
        Array.Copy(sq, 0, c, 163, 6);
        var thr = GlobeThresholds();
        Array.Copy(thr, 0, c, 169, 40);
        return c;
    }

    /// <summary>Nuvie's globes (U6Lighting.Globes) as 4 thresholds a level: every globe is radial - a square's light is how many
    /// of its level's thresholds dx * dx + dy * dy is under (0: never). Checked against the tables themselves.</summary>
    public static byte[] GlobeThresholds()
    {
        var o = new byte[40];
        for (int l = 1; l <= 10; l++)
        {
            var g = U6Lighting.Globes[l - 1];
            int side = (int)Math.Round(Math.Sqrt(g.Length)), r = side / 2;
            for (int v = 1; v <= 4; v++)
            {
                int most = -1;
                for (int y = 0; y < side; y++)
                    for (int x = 0; x < side; x++)
                        if (g[y * side + x] >= v) most = Math.Max(most, (x - r) * (x - r) + (y - r) * (y - r));
                o[(l - 1) * 4 + v - 1] = (byte)(most + 1);
            }
            for (int y = 0; y < side; y++)
                for (int x = 0; x < side; x++)
                {
                    int d2 = (x - r) * (x - r) + (y - r) * (y - r), have = 0;
                    for (int v = 0; v < 4; v++) if (d2 < o[(l - 1) * 4 + v]) have++;
                    if (have != g[y * side + x]) throw new InvalidOperationException($"Globe {l} isn't radial - the 1581's light can't make it.");
                }
        }
        return o;
    }

    /// <summary>The light's steps through the day (the Avatar's globe level, 0 day) - each minute it changes, from U6Lighting.AmbientLevel.</summary>
    public static List<(int Minute, int Level)> LightSteps(DayNightSettings d)
    {
        var steps = new List<(int, int)>();
        int last = -1;
        for (int m = 0; m < 1440; m++)
        {
            int l = U6Lighting.AmbientLevel(m / 60, m % 60, d, false);
            if (l != last) { steps.Add((m, l)); last = l; }
        }
        return steps;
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
    ///   $0400 at the start; track 0 none), 56 the hour the game starts, 58 the day's light steps (how many; 59 16 minutes low,
    ///   75 high, 91 levels), 107 extra2.s's chunk (track, sector, key: the third part, at $D000 under the I/O chips), 111 each map's disk
    ///   (32; 0: one disk), 143 the words asked for each disk (word), 145 how many disks, 146 the 3 Save Game
    ///   chains (track, sector, key each: slots 0 and 1 in turn, 2 the game's start; SaveBytes each) the 1581 writes, 158 extra3.s's chunk (the fourth
    ///   part, at $6800), 162 the Command Keys (6 bytes each: the key, its name - 255 none -, track, sector, key), 164 how many, 165 each
    ///   tile's thing's name (256; 255 none), 167 the looks' chunk (to $6800 at the start, then to the sprites), 171 the name "North"
    ///   (East, South, West after it), 172 each tile's other tile (256: Player/c64/extra4.s), 174 the locked doors (tile, key's name - 255 none -,
    ///   how hard) - 176 how many, 177 extra4.s's chunk (the fifth part, at $B900) - 181 bytes.
    ///   a map's chunk: width, height, people, their table (word), squares (word), events, their table (word), things (word 10, count 12:
    ///   x, y, the tile without it, its name), its combat map 13 (255 none), on a combat map the Avatar's start 14, 15, its drive chunk
    ///   16-19 (track, sector, key - DriveChunk, read by the 1581 itself), 20 the minutes a turn, 21 its Cave zones (how many; 22 where -
    ///   x, y, width, height each, after the things), 24 a 3D dungeon (25 its north edges, 27 west edges, 29 the 48 slots, 31 the
    ///   ceiling's and floor's colours), 32 its music (a song of the bank; 254 its own: 33 where, in this chunk; 255 none) -
    ///   35 bytes; then the
    ///   squares (a tile a square), the people (x, y, look, flags 1 wanders 2 hostile, talk address, hit points, strength, weapon,
    ///   armour, name - 11 bytes),
    ///   the events (x, y, code address), the code.
    /// </summary>
    public static byte[] PackGame(List<Map> maps, int startMap, uint[]? avatar, string avatarName, D81Disk disk, ushort key, int[]? stats = null,
        List<(string Name, int Kind, int Power, bool Ready)>? startItems = null, byte[]? extra = null, List<(string Name, int Kind, int Power)>? itemNames = null,
        int startHour = 6, List<(int Minute, int Level)>? lightSteps = null, byte[]? extra2 = null,
        Func<int, D81Disk>? anotherDisk = null, Func<int, string>? swapWords = null, bool everyMapOnItsOwnDisk = false,
        List<byte[]>? bankSongs = null, byte[]? extra3 = null, List<(byte Key, string Name, byte[] Code)>? commandKeys = null, byte[]? extra4 = null, bool movesThings = false, List<Change>? changes = null, ulong knownSpells = 0, (int PerHour, int HungryAt, int Chance, int Damage) hunger = default, (List<int> Needs, int Hits, int Most, int Cap)? levels = null, int poisonMost = 2, List<byte[]>? pictures = null, List<string>? windWords = null, List<(string Key, uint[] Picture, string Name, bool Blocked)>? fields = null, List<uint[]>? summonLooks = null,
        List<(int Variable, int Value)>? startVars = null)
    {
        var names = new List<string>();
        var kindOf = new Dictionary<int, (int Kind, int Power)>();
        // The names the talks and events were compiled with (Give / Remove Item, the item conditions) keep their numbers.
        foreach (var (inm, ik, ip) in itemNames ?? new())
        {
            string n = inm.Length > 16 ? inm[..16] : inm;
            if (names.Count >= 255) break;
            names.Add(n);
            if (ik != 0) kindOf[names.Count - 1] = (ik, Math.Clamp(ip, 1, 255));
        }
        int NameIndex(string n, int kind = 0, int power = 0)
        {
            n = n.Length > 16 ? n[..16] : n;
            int i = names.IndexOf(n);
            if (i < 0) { if (names.Count >= 255) return 0; names.Add(n); i = names.Count - 1; }
            if (kind != 0 && !kindOf.ContainsKey(i)) kindOf[i] = (kind, Math.Clamp(power, 1, 255));
            return i;
        }
        // The ways' words (Ask For Direction's direction): together.
        int northName = NameIndex("North");
        if (NameIndex("East") != northName + 1 || NameIndex("South") != northName + 2 || NameIndex("West") != northName + 3) throw new InvalidOperationException("The ways' names aren't together.");
        int avatarIndex = NameIndex(avatarName); // the Avatar's name among them: a new one goes there too (scene.s)
        // The Avatar's starting things (MAXCARRY 32 on the C64).
        var start = new List<byte>();
        foreach (var it in (startItems ?? new()).Take(32)) { start.Add((byte)NameIndex(it.Name, it.Kind, it.Power)); start.Add((byte)(it.Ready && it.Kind != 0 ? 1 : 0)); }
        int startCount = start.Count / 2;
        // Then the variables' starting values (a scenario's - the Scenario Developer): how many, then the variable, its low and high byte each.
        var startVarList = (startVars ?? new()).Where(v => v.Variable is >= 0 and < 117).Take(117).ToList();
        start.Add((byte)startVarList.Count);
        foreach (var (v, value) in startVarList) { start.Add((byte)v); start.Add((byte)(value & 0xFF)); start.Add((byte)((value >> 8) & 0xFF)); }
        if (maps.Count == 0) throw new InvalidOperationException("There is no map.");
        // Save Game: chains made now, empty - the 1581 writes into their sectors in play (Player/c64/cop.s SAVE).
        // Then the Command Keys' events: on every disk of the game, at the same place (whichever is in the drive has them).
        byte[] Common(D81Disk on)
        {
            var at = new List<byte>();
            void Hide(byte[] data, int n) { ushort k = MapKey(key, n); var (t, s, _) = on.AddHidden(data, k); at.AddRange(new[] { (byte)t, (byte)s, (byte)k, (byte)(k >> 8) }); }
            for (int s = 0; s < 3; s++) Hide(new byte[SaveBytes], 240 + s);
            for (int i = 0; i < (commandKeys?.Count ?? 0); i++)
            {
                int same = commandKeys!.FindIndex(k => ReferenceEquals(k.Code, commandKeys[i].Code)); // (C and Do Verb Cast: one chunk)
                if (same < i) at.AddRange(at.Skip(12 + same * 4).Take(4).ToArray()); else Hide(commandKeys[i].Code, 300 + i);
            }
            for (int i = 0; i < (pictures?.Count ?? 0); i++) Hide(pictures![i], 400 + i); // the scenes' pictures and the portraits (scene.s)
            return at.ToArray();
        }
        if (commandKeys?.Count > 80) throw new InvalidOperationException($"The Command Keys and the magic's parts are {commandKeys.Count} - the Commodore 64's disk holds 80 (fewer keys, or fewer spells).");
        foreach (var ck in commandKeys ?? new())
            if (ck.Code.Length > (ck.Name == CodePart ? 768 : ck.Key == 0xCD ? Top - MapArea : ScriptBytes)) throw new InvalidOperationException($"The Command Key \"{(ck.Name == CodePart ? "magic" : ck.Name)}\"'s event is {ck.Code.Length} bytes - the Commodore 64 holds {ScriptBytes} for one.");
        var savesAt = Common(disk);
        var tiles = new List<byte[]>();
        var flags = new List<byte>();
        var tileNames = new List<byte>(); // the thing standing on it (Look: its name)
        var byKey = new Dictionary<string, int>();
        // Sprites: the Avatar and everyone on every map, sharing two colours.
        var allPeople = maps.SelectMany(m => m.People).ToList();
        // The vehicles of every map: their boarded looks among the people's, each on every ground it can be left on (after the maps).
        var vehicles = maps.Where(m => m.VehicleAt is not null).SelectMany(m => Enumerable.Range(0, m.Height).SelectMany(y => Enumerable.Range(0, m.Width).Select(x => m.VehicleAt!(x, y)))).Where(v => v is not null).Select(v => v!).DistinctBy(v => v.Key).ToList();
        allPeople.InsertRange(0, vehicles.SelectMany(v => v.Ways is { Length: 4 } w ? w : new[] { v.Boarded }).Select(p => (0, 0, p, (byte[]?)null)));
        // Summon's creatures (magic8.s - b1048): their looks first, so the spells' records can name them by number.
        if (summonLooks is { Count: > 0 }) allPeople.InsertRange(0, summonLooks.Select(p => (0, 0, p, (byte[]?)null)));
        var waters = new Dictionary<string, (uint[]? Picture, int Count)>();
        var (multi1, multi2) = SharedColours(allPeople.Select(p => p.Picture).Prepend(avatar ?? new uint[256]));
        var looks = new List<(byte[] Data, int Own)>();
        var lookOf = new Dictionary<uint[], int>();
        foreach (var pic in allPeople.Select(p => p.Picture).Distinct())
        {
            if (looks.Count >= 31) break;
            lookOf[pic] = looks.Count;
            looks.Add(SpriteShared(pic, multi1, multi2));
        }
        var hiddenBits = new byte[128];                     // the things not there at the start (their taken bits)
        var changeTable = new byte[(changes?.Count ?? 0) * 5]; // the events' changes: map, x, y, tile, thing
        var directory = new List<byte>();
        // The disks (the D81 holds 800 KB): a map and its drive chunk go on the first disk with room - the first keeps room for the
        // player and the game's base (they go on it last); a game too big for one is spread over more (anotherDisk: disk 2, 3 ...).
        var disks = new List<D81Disk> { disk };
        var mapDisk = new List<int>();
        const int ReserveOnFirst = 170; // sectors: the player's code and data ($1000-$6FFF), extra.s, extra2.s, the boot program
        int DiskFor(int sectors, int mapIndex)
        {
            for (int d = 0; d < disks.Count; d++)
            {
                if (everyMapOnItsOwnDisk && mapIndex > 0 && d == 0) continue; // (the tests: a second disk with few maps)
                if (disks[d].FreeSectors - (d == 0 ? ReserveOnFirst : 0) >= sectors) return d;
            }
            if (anotherDisk is null || disks.Count >= 9) throw new InvalidOperationException("The game doesn't fit on its disks (9 D81s at most) - fewer or smaller maps.");
            disks.Add(anotherDisk(disks.Count + 1));
            if (!Common(disks[^1]).SequenceEqual(savesAt)) throw new InvalidOperationException("The disks' common part isn't at the same place.");
            return disks.Count - 1;
        }
        var other = new Dictionary<int, int>();                                             // a tile -> its other tile
        var locks = new Dictionary<int, (int Key, int Hard)>();                             // a locked door's tile -> its key's name, how hard
        var movable = new Dictionary<string, (uint[] Picture, bool Blocked, string Name)>();
        var grounds = new Dictionary<string, (uint[]? Picture, int Count)>();
        for (int mi = 0; mi < maps.Count; mi++)
        {
            var m = maps[mi];
            int w = Math.Min(m.Width, Commodore64Limits.MaxMapWidth), h = Math.Min(m.Height, Commodore64Limits.MaxMapHeight);
            var squares = new byte[w * h];
            // A tile of its own meaning (a door's looks, a movable thing on its ground): made once, its flags and its name with it.
            int Special(string k, uint[]? pic, int fl, string? name)
            {
                if (byKey.TryGetValue(k, out int at)) return at;
                if (tiles.Count >= 256) return -1;
                byKey[k] = at = tiles.Count;
                tiles.Add(pic is null ? new byte[TileBytes] : Tile(pic));
                flags.Add((byte)fl);
                tileNames.Add(name is { Length: > 0 } ? (byte)NameIndex(name) : (byte)255);
                return at;
            }
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    if (m.DoorAt?.Invoke(x, y) is { } door)
                    {
                        string look = $"door|{door.Key}|{door.KeyName}|{door.Difficulty}|{door.Magic}";
                        int shut = Special(look + "|C", door.Closed, 1 | 2 | 64, door.Name), open = Special(look + "|O", door.Open, 2 | 4, door.Name);
                        int locked = door.StartsLocked ? Special(look + "|L", door.Closed, 1 | 2 | 8 | 64 | (door.Magic ? 16 : 0), door.Name) : 0;
                        if (shut < 0 || open < 0 || locked < 0) throw new InvalidOperationException("More than 256 different squares (tiles with what stands on them, a door's looks) in the game - the Commodore 64 holds 256.");
                        other[shut] = open; other[open] = shut;
                        if (door.StartsLocked) { other[locked] = shut; if (!locks.ContainsKey(locked)) locks[locked] = (door.KeyName.Length > 0 ? NameIndex(door.KeyName) : 255, Math.Clamp(door.Difficulty, 0, 60)); }
                        squares[y * w + x] = (byte)(door.StartsLocked ? locked : door.StartsOpen ? open : shut);
                        continue;
                    }
                    if (m.VehicleAt?.Invoke(x, y) is { } vh && m.Ground is not null)
                    {
                        var (vgk, vgpic, vgb) = m.Ground(x, y); bool wet = m.WaterAt?.Invoke(x, y) == true;
                        string bareKey = vgk + (vgb ? wet ? "|W" : "|B" : "");
                        int bareTile = Special(bareKey, vgpic, vgb ? wet ? 1 | 16 : 1 : 0, null);
                        (wet ? waters : grounds)[bareKey] = (vgpic, int.MaxValue / 2);
                        int onIt = Special($"ride|{vh.Key}|{bareKey}", m.Square(x, y).Picture, (vh.Blocked || vgb ? 1 : 0) | 32, vh.Name);
                        if (bareTile < 0 || onIt < 0) throw new InvalidOperationException("More than 256 different squares (tiles with what stands on them) in the game - the Commodore 64 holds 256.");
                        other[onIt] = bareTile;
                        squares[y * w + x] = (byte)onIt;
                        continue;
                    }
                    var (k, pic, blocked) = m.Square(x, y);
                    bool water = blocked && m.WaterAt?.Invoke(x, y) == true;
                    k += blocked ? water ? "|W" : "|B" : "";
                    if (vehicles.Count > 0 && (water || !blocked) && m.VehicleAt is not null)
                    {
                        var into = water ? waters : grounds; // where one can be left
                        if (water || (m.Ground ?? m.Square)(x, y).Key == k) into[k] = (pic, into.TryGetValue(k, out var gc0) ? gc0.Count + 1 : 1);
                    }
                    if (m.BoxAt?.Invoke(x, y) is { } box)
                    {
                        // A container: flag 128; locked, its other tile the same unlocked (its key, a lockpick: as a door)
                        int bf = (blocked ? 1 | 64 : 0) | 128, open = Special($"box|{k}|{box.Name}", pic, bf, box.Name);
                        int shut = box.Locked ? Special($"box|{k}|{box.Name}|{box.KeyName}|{box.Difficulty}|{box.Magic}|L", pic, bf | 8 | (box.Magic ? 16 : 0), box.Name) : open;
                        if (open < 0 || shut < 0) throw new InvalidOperationException("More than 256 different squares (tiles with what stands on them, containers) in the game - the Commodore 64 holds 256.");
                        if (box.Locked) { other[shut] = open; if (!locks.ContainsKey(shut)) locks[shut] = (box.KeyName.Length > 0 ? NameIndex(box.KeyName) : 255, Math.Clamp(box.Difficulty, 0, 60)); }
                        squares[y * w + x] = (byte)shut;
                        continue;
                    }
                    if (movesThings && m.MovableAt?.Invoke(x, y) is { } mv && m.Ground is not null)
                    {
                        // Push: the thing on its ground - its other tile the ground bare; the same thing on the other grounds after the maps
                        var (gk0, gpic0, gb0) = m.Ground(x, y);
                        int bare = Special(gk0 + (gb0 ? "|B" : ""), gpic0, gb0 ? 1 : 0, null), on = Special($"move|{mv.Key}|{gk0}", pic, (blocked ? 1 : 0) | 32, mv.Name);
                        if (bare >= 0 && on >= 0) { other[on] = bare; if (mv.Picture is not null) movable.TryAdd(mv.Key, (mv.Picture, blocked, mv.Name)); squares[y * w + x] = (byte)on; continue; }
                    }
                    if ((movesThings || fields?.Count > 0) && !blocked) { var (gk1, gpic1, gb1) = (m.Ground ?? m.Square)(x, y); if (!gb1 && gk1 == k) grounds[k] = (gpic1, grounds.TryGetValue(k, out var gc) ? gc.Count + 1 : 1); }
                    if (!byKey.TryGetValue(k, out int index))
                    {
                        if (tiles.Count >= 256) throw new InvalidOperationException("More than 256 different squares (tiles with what stands on them) in the game - the Commodore 64 holds 256.");
                        index = tiles.Count;
                        byKey[k] = index;
                        tiles.Add(pic is null ? new byte[TileBytes] : Tile(pic));
                        flags.Add((byte)((blocked ? 1 : 0) | (water ? 16 : 0) | (m.StopsMissile?.Invoke(x, y) == true ? 64 : 0)));
                        tileNames.Add(m.NameAt?.Invoke(x, y) is { Length: > 0 } tn ? (byte)NameIndex(tn) : (byte)255);
                    }
                    squares[y * w + x] = (byte)index;
                }
            // The things to pick up: x, y, the tile under them (the square without them), their name.
            var things = new List<byte>();
            int nthings = 0;
            foreach (var (t, ti) in m.Things.Take(32).Select((t, i) => (t, i)))
            {
                if (t.X >= w || t.Y >= h) { things.AddRange(new byte[] { 255, 255, 0, 255 }); nthings++; continue; }
                var (gk, gpic, gblocked) = m.BareOf?.Invoke(ti) ?? (m.Ground ?? m.Square)(t.X, t.Y);
                gk += gblocked ? "|B" : "";
                if (!byKey.TryGetValue(gk, out int gi))
                {
                    if (tiles.Count >= 256) break;
                    gi = tiles.Count; byKey[gk] = gi;
                    tiles.Add(gpic is null ? new byte[TileBytes] : Tile(gpic));
                    flags.Add((byte)(gblocked ? 1 : 0));
                    tileNames.Add(255);
                }
                things.AddRange(new[] { (byte)t.X, (byte)t.Y, (byte)gi, m.Fixtures.Contains(ti) ? (byte)255 : (byte)NameIndex(t.Name, t.Kind, t.Power) });
                if (m.Hidden.Contains(ti)) hiddenBits[mi * 4 + ti / 8] |= (byte)(1 << (ti & 7));
                nthings++;
            }
            // The changes events make on this map: the tile each shows.
            for (int ci = 0; ci < (changes?.Count ?? 0); ci++)
            {
                var c = changes![ci];
                if (c.Map != mi || c.X < 0 || c.Y < 0 || c.X >= w || c.Y >= h) { if (c.Map == mi) changeTable[ci * 5] = 255; continue; }
                int at = c.Y * w + c.X, tile = squares[at], th = 255;
                if (c.Thing >= 0)
                {
                    if (c.Thing >= 32) throw new InvalidOperationException($"Map {mi + 1} has more than 32 things to pick up, in containers or put there by events - the Commodore 64 remembers 32 a map.");
                    th = c.Thing | (c.There ? 64 : 128);
                    if (!c.There) tile = things[c.Thing * 4 + 2];
                }
                else if (c.Door is { } state && m.DoorAt?.Invoke(c.X, c.Y) is { } dr)
                {
                    string look = $"door|{dr.Key}|{dr.KeyName}|{dr.Difficulty}|{dr.Magic}";
                    tile = byKey[look + (state == "Open" ? "|O" : "|C")];
                    if (state == "Locked")
                    {
                        int shut = tile;
                        tile = Special(look + "|L", dr.Closed, 1 | 2 | 8 | 64 | (dr.Magic ? 16 : 0), dr.Name);
                        if (tile >= 0) { other[tile] = shut; if (!locks.ContainsKey(tile)) locks[tile] = (dr.KeyName.Length > 0 ? NameIndex(dr.KeyName) : 255, Math.Clamp(dr.Difficulty, 0, 60)); }
                    }
                }
                else if (c.Look is { } lk) tile = Special(lk.Key + (lk.Blocked ? "|B" : ""), lk.Picture, (lk.Blocked ? 1 : 0) | (lk.Stops ? 64 : 0), lk.Name);
                if (tile < 0) throw new InvalidOperationException("More than 256 different squares (tiles with what stands on them, and what events change them to) in the game - the Commodore 64 holds 256.");
                changeTable[ci * 5] = (byte)mi; changeTable[ci * 5 + 1] = (byte)c.X; changeTable[ci * 5 + 2] = (byte)c.Y; changeTable[ci * 5 + 3] = (byte)tile; changeTable[ci * 5 + 4] = (byte)th;
            }
            int nall = nthings;
            foreach (var t in m.Inside.Where(t => t.X < w && t.Y < h).Take(32 - nthings)) { things.AddRange(new[] { (byte)t.X, (byte)t.Y, (byte)0, (byte)NameIndex(t.Name, t.Kind, t.Power) }); nall++; }
            var people = m.People.Select((p, i) => (p, f: i < m.Fighters.Count ? m.Fighters[i] : (false, 10, 10, 1, 0), n: i < m.PeopleNames.Count ? m.PeopleNames[i] : "someone", i)).Where(t => lookOf.ContainsKey(t.p.Picture) && t.p.X < w && t.p.Y < h).Take(Commodore64Limits.MaxCharactersPerMap).ToList();
            var events = m.Events.Where(e => e.X < w && e.Y < h && e.Code.Length > 0).Take(255).ToList();
            // The 1581's chunk for this map: the schedules (in the people's order), the lights, the day's light.
            var sched = people.Select(t => t.i < m.Schedules.Count ? m.Schedules[t.i] : new List<(int, int, int, int)>()).ToList();
            ushort dk = MapKey(key, 100 + mi);
            var driveChunk = DriveChunk(sched, m.Lights, lightSteps ?? new() { (0, 0) }, w, h);
            int sectorsGuess = (w * h + 8000 + 253) / 254 + 4; // (the map's chunk at most: its squares and its people, events, walls)
            var mdisk = disks[DiskFor(sectorsGuess, mi)];
            mapDisk.Add(disks.IndexOf(mdisk) + 1);
            var dat = mdisk.AddHidden(driveChunk, dk);
            var chunk = new List<byte>(new byte[36]);
            chunk[35] = (byte)nall;
            chunk[16] = (byte)dat.Track; chunk[17] = (byte)dat.Sector; chunk[18] = (byte)dk; chunk[19] = (byte)(dk >> 8);
            chunk[20] = (byte)Math.Clamp(m.MinutesPerTurn, 0, 60);
            int squaresAt = MapArea + chunk.Count; chunk.AddRange(squares);
            int peopleAt = MapArea + chunk.Count;
            int eventsAt = peopleAt + people.Count * 14;
            int codeAt = eventsAt + events.Count * 4;
            var code = new List<byte>();
            foreach (var (p, f, pn, pi) in people)
            {
                int worth = pi < m.PeopleExperience.Count ? m.PeopleExperience[pi] : 0;
                int at = p.Talk is { Length: > 0 } ? codeAt + code.Count : 0;
                if (p.Talk is { Length: > 0 }) code.AddRange(p.Talk);
                // x, y, look, flags (1 wanders, 2 hostile), talk, hit points, strength, weapon, armour
                chunk.AddRange(new[] { (byte)p.X, (byte)p.Y, (byte)lookOf[p.Picture], (byte)(1 | (f.Item1 ? 2 : 0)), (byte)at, (byte)(at >> 8), (byte)Math.Clamp(f.Item2, 1, 255), (byte)Math.Clamp(f.Item3, 1, 255),
                    (byte)Math.Clamp(f.Item4, 1, 120), (byte)Math.Clamp(f.Item5, 0, 120), (byte)NameIndex(pn, worth <= 0 ? 0 : worth <= 255 ? 11 : 12, worth <= 255 ? worth : Math.Min(255, worth / 10)) });
            }
            foreach (var (_, _, _, pi) in people) chunk.Add((byte)Math.Clamp(pi < m.PeopleDexterity.Count ? m.PeopleDexterity[pi] : 10, 1, 255)); // their dexterities
            foreach (var (_, _, _, pi) in people) chunk.Add((byte)Math.Clamp(pi < m.PeopleMana.Count ? m.PeopleMana[pi] : 0, 0, 255)); // their magic points
            foreach (var (_, _, _, pi) in people) chunk.Add((byte)Math.Clamp(pi < m.PeopleLevel.Count ? m.PeopleLevel[pi] : 1, 1, 8)); // their levels
            var codeOf = new Dictionary<string, int>();
            foreach (var e in events)
            {
                string same = Convert.ToBase64String(e.Code); // (ten of one thing: their pages once)
                if (!codeOf.TryGetValue(same, out int at)) { codeOf[same] = at = codeAt + code.Count; code.AddRange(e.Code); }
                chunk.AddRange(new[] { (byte)e.X, (byte)e.Y, (byte)at, (byte)(at >> 8) });
            }
            chunk.AddRange(code);
            int thingsAt = MapArea + chunk.Count; chunk.AddRange(things);
            var caves = m.Caves.Where(c => c.X < w && c.Y < h && c.W > 0 && c.H > 0).Take(8).ToList();
            int cavesAt = MapArea + chunk.Count;
            foreach (var c in caves) chunk.AddRange(new[] { (byte)c.X, (byte)c.Y, (byte)Math.Min(255, Math.Min(c.W, w - c.X)), (byte)Math.Min(255, Math.Min(c.H, h - c.Y)) });
            chunk[21] = (byte)caves.Count; chunk[22] = (byte)cavesAt; chunk[23] = (byte)(cavesAt >> 8);
            chunk[32] = (byte)(m.Song is { Length: > 0 } ? 254 : Math.Clamp(m.SongIndex, 0, 255)); // its music (Player/c64 sid: 254 its own)
            if (m.Song is { Length: > 0 })
            {
                int songAt = MapArea + chunk.Count;
                chunk.AddRange(m.Song);
                chunk[33] = (byte)songAt; chunk[34] = (byte)(songAt >> 8);
            }
            if (m.Dungeon)
            {
                // Ultima 5's 3D dungeon (Player/c64/extra.s xdview): (width + 1) x (height + 1) north edges, the same of west edges,
                // the 48 slots (look: bit 7 seen, the low 4 its colour; kind; the key's name), the ceiling's / floor's colours.
                if (w > 64 || h > 64) throw new InvalidOperationException($"Map {mi + 1} is a 3D dungeon of {w} x {h} - the Commodore 64 holds 64 x 64 at most for a dungeon level.");
                int w1 = w + 1, h1 = h + 1;
                var north = new byte[w1 * h1]; var west = new byte[w1 * h1];
                foreach (var ((ex, ey, isWest), slot) in m.Walls)
                    if (ex >= 0 && ey >= 0 && ex <= w && ey <= h && slot > 0 && slot <= 48) (isWest ? west : north)[ey * w1 + ex] = (byte)slot;
                int northAt = MapArea + chunk.Count; chunk.AddRange(north);
                int westAt = MapArea + chunk.Count; chunk.AddRange(west);
                int slotsAt = MapArea + chunk.Count;
                for (int si = 0; si < 48; si++)
                {
                    (bool Seen, int Colour, int Kind, string Key) sl = si < m.Slots.Count ? m.Slots[si] : (false, 0, 2, "");
                    chunk.Add((byte)((sl.Seen ? 0x80 : 0) | (sl.Colour & 15)));
                    chunk.Add((byte)Math.Clamp(sl.Kind, 0, 7));
                    chunk.Add((byte)(sl.Key.Trim().Length > 0 ? NameIndex(sl.Key.Trim()) : 255));
                }
                chunk[24] = 1;
                chunk[25] = (byte)northAt; chunk[26] = (byte)(northAt >> 8); chunk[27] = (byte)westAt; chunk[28] = (byte)(westAt >> 8);
                chunk[29] = (byte)slotsAt; chunk[30] = (byte)(slotsAt >> 8);
                chunk[31] = (byte)(((m.CeilingColour & 15) << 4) | (m.FloorColour & 15));
            }
            chunk[10] = (byte)thingsAt; chunk[11] = (byte)(thingsAt >> 8); chunk[12] = (byte)nthings;
            chunk[13] = (byte)(m.CombatMap >= 0 && m.CombatMap < maps.Count ? m.CombatMap : 255);
            chunk[14] = (byte)Math.Clamp(m.CombatStartX, 0, w - 1); chunk[15] = (byte)Math.Clamp(m.CombatStartY, 0, h - 1);
            if (MapArea + chunk.Count > Top) throw new InvalidOperationException($"Map {mi + 1} with its people and events is {chunk.Count} bytes - the Commodore 64 holds {Top - MapArea} for a map.");
            chunk[0] = (byte)w; chunk[1] = (byte)h; chunk[2] = (byte)people.Count; chunk[3] = (byte)peopleAt; chunk[4] = (byte)(peopleAt >> 8);
            chunk[5] = (byte)squaresAt; chunk[6] = (byte)(squaresAt >> 8); chunk[7] = (byte)events.Count; chunk[8] = (byte)eventsAt; chunk[9] = (byte)(eventsAt >> 8);
            ushort mk = MapKey(key, mi);
            var at2 = mdisk.AddHidden(chunk.ToArray(), mk);
            directory.AddRange(new[] { (byte)at2.Track, (byte)at2.Sector, (byte)mk, (byte)(mk >> 8), (byte)w, (byte)h, (byte)Math.Clamp(m.StartX, 0, w - 1), (byte)Math.Clamp(m.StartY, 0, h - 1) });
        }
        // A vehicle on each ground it can be left on (land: open ground; water; air: both), the commonest first, while the 256 tiles last; its deed.
        foreach (var v in vehicles)
        {
            foreach (var (gk, g) in (v.Kind is 2 or 4 ? waters : v.Kind == 1 ? grounds : grounds.Concat(waters)).OrderByDescending(g => g.Value.Count).Take(24))
            {
                string k = $"ride|{v.Key}|{gk}";
                if (g.Picture is null || byKey.ContainsKey(k) || !byKey.TryGetValue(gk, out int bareAt) || tiles.Count >= 256) continue;
                var pic = (uint[])g.Picture.Clone();
                for (int i = 0; i < 256; i++) if ((v.Picture[i] >> 24) >= 128) pic[i] = v.Picture[i];
                byKey[k] = tiles.Count; other[tiles.Count] = bareAt;
                tiles.Add(Tile(pic)); flags.Add((byte)((v.Blocked || waters.ContainsKey(gk) ? 1 : 0) | 32)); tileNames.Add(255);
            }
            int vn = NameIndex(v.Name);
            kindOf[vn] = (12 + v.Kind, v.Ways is { Length: 4 } ways && ways.All(lookOf.ContainsKey) && Enumerable.Range(0, 4).All(i => lookOf[ways[i]] == lookOf[ways[0]] + i)
                ? lookOf[ways[0]] | 128 // its four looks, together (ride.s, extra2.s d2ride)
                : lookOf.TryGetValue(v.Ways?[0] ?? v.Boarded, out int vl) ? vl : 0);
            foreach (var (k, ti) in byKey.Where(b => b.Key.StartsWith($"ride|{v.Key}|")).ToList())
            {
                tileNames[ti] = (byte)vn;
                if (v.Deed.Length > 0) locks[ti] = (NameIndex(v.Deed), 0);
            }
        }
        foreach (var f in fields ?? new()) movable.TryAdd(f.Key, (f.Picture, f.Blocked, f.Name)); // Create Field's fields: on the grounds too (magic6.s)
        // Push: each movable thing on each open ground of the game (the commonest first), while the 256 tiles last - a thing isn't
        // moved onto a ground it has no tile for ("Won't budge").
        foreach (var (gk, g) in grounds.OrderByDescending(g => g.Value.Count))
            foreach (var (mk0, mv) in movable)
            {
                string k = $"move|{mk0}|{gk}";
                if (g.Picture is null || byKey.ContainsKey(k) || tiles.Count >= 256) continue;
                var pic = (uint[])g.Picture.Clone();
                for (int i = 0; i < 256; i++) if ((mv.Picture[i] >> 24) >= 128) pic[i] = mv.Picture[i];
                byKey[k] = tiles.Count; other[tiles.Count] = byKey[gk];
                tiles.Add(Tile(pic)); flags.Add((byte)((mv.Blocked ? 1 : 0) | 32)); tileNames.Add((byte)NameIndex(mv.Name));
            }
        var me = SpriteShared(avatar ?? new uint[256], multi1, multi2);
        var o = new List<byte>(new byte[221]);
        o[214] = (byte)avatarIndex;
        int picsAt = Base + o.Count + 256; // (after the flags)
        o[215] = (byte)picsAt; o[216] = (byte)(picsAt >> 8);
        int flagsAt = Base + o.Count; o.AddRange(flags); o.AddRange(new byte[256 - flags.Count]); // 256: any tile number reads a flag; right after the header (main.s flags = DATA+221)
        o.AddRange(savesAt.Skip(12 + (commandKeys?.Count ?? 0) * 4)); // the pictures' table
        int tilesAt = Base + o.Count; foreach (var t in tiles) o.AddRange(t);
        int spriteAt = Base + o.Count; o.AddRange(me.Data);
        int looksAt = LooksAt; // (a chunk of their own: their room is extra3.s's after the start)
        int tileNamesAt = Base + o.Count; o.AddRange(tileNames); o.AddRange(Enumerable.Repeat((byte)255, 256 - tileNames.Count));
        var keyTable = (commandKeys ?? new()).SelectMany((k, i) => new[] { k.Key, k.Name == CodePart ? (byte)254 : k.Name.Length > 0 ? (byte)NameIndex(k.Name) : (byte)255 }.Concat(savesAt.Skip(12 + i * 4).Take(4))).ToArray();
        int keysAt = Base + o.Count; o.AddRange(keyTable);
        int otherAt = Base + o.Count; for (int i = 0; i < 256; i++) o.Add((byte)(other.TryGetValue(i, out int ot) ? ot : i));
        int locksAt = Base + o.Count; foreach (var (lt, (lk, hard)) in locks) o.AddRange(new[] { (byte)lt, (byte)lk, (byte)hard });
        int changesAt = Base + o.Count; o.AddRange(changeTable);
        int hiddenAt = Base + o.Count; o.AddRange(hiddenBits);
        // The levels (rise.s): what each needs for the next (a word each), then the same in 50s; hit points a level, the most, the stats' limit.
        var needs = (levels?.Needs ?? new()).Take(100).ToList();
        int needsAt = Base + o.Count;
        foreach (int n in needs) { o.Add((byte)Math.Clamp(n, 0, 65535)); o.Add((byte)(Math.Clamp(n, 0, 65535) >> 8)); }
        foreach (int n in needs) o.Add((byte)Math.Clamp((n + 49) / 50, 1, 255));
        int coloursAt = Base + o.Count; foreach (var l in looks) o.Add((byte)l.Own);
        int dirAt = Base + o.Count; o.AddRange(directory);
        int namesAt = Base + o.Count; foreach (var n in names) for (int i = 0; i < 16; i++) o.Add(i < n.Length ? Commodore64Build.ScreenCode(n[i]) : (byte)32);
        int statsAt = Base + o.Count; foreach (int v in (stats ?? new int[8]).Concat(new int[10]).Take(10)) { o.Add((byte)Math.Clamp(v, 0, 65535)); o.Add((byte)(Math.Clamp(v, 0, 65535) >> 8)); }
        int kindsAt = Base + o.Count; for (int i = 0; i < names.Count; i++) { var kp = kindOf.TryGetValue(i, out var v) ? v : (0, 0); o.Add((byte)kp.Item1); o.Add((byte)kp.Item2); }
        int startAt = Base + o.Count; o.AddRange(start);
        // The words asked for each disk (Ultima 6 settings > Disk Swap screen: {0} the disk's number, {$} its name) in lines of the
        // text area's 16 letters, a 0 after each line, another after a disk's lines.
        int swapAt = Base + o.Count;
        if (disks.Count > 1)
            for (int d = 1; d <= disks.Count; d++)
            {
                foreach (var line in WrapC64((swapWords?.Invoke(d) ?? $"Please insert disk {d} and press a key.").Trim(), 16))
                {
                    foreach (char ch in line) o.Add(Commodore64Build.ScreenCode(char.ToLowerInvariant(ch) is >= 'a' and <= 'z' ? char.ToLowerInvariant(ch) : ch));
                    o.Add(0);
                }
                o.Add(0);
            }
        if (Base + o.Count > LooksAt) throw new InvalidOperationException($"The game's tiles and names are {o.Count} bytes - the Commodore 64 holds {LooksAt - Base} (fewer different squares, or things with names).");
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
        Word(47, kindsAt); head[49] = (byte)startCount; Word(50, startAt);
        head[56] = (byte)Math.Clamp(startHour, 0, 23);
        for (int i = 0; i < 12; i++) head[146 + i] = savesAt[i];
        if (disks.Count > 1) // each map's disk (111 on: 1 - 9) and the words asked for each (143), how many disks (145)
        {
            for (int i = 0; i < mapDisk.Count && i < 32; i++) head[111 + i] = (byte)mapDisk[i];
            head[143] = (byte)swapAt; head[144] = (byte)(swapAt >> 8); head[145] = (byte)disks.Count;
        }
        // The day's light steps (the C64 works out the Avatar's globe level: extra.s xlight): how many, minutes low, high, levels.
        var steps = (lightSteps ?? new() { (0, 0) }).Take(16).ToList();
        head[58] = (byte)steps.Count;
        for (int i = 0; i < steps.Count; i++) { head[59 + i] = (byte)steps[i].Minute; head[75 + i] = (byte)(steps[i].Minute >> 8); head[91 + i] = (byte)steps[i].Level; }
        if (extra is { Length: > 0 })
        {
            if (extra.Length > 0xC4C) throw new InvalidOperationException("extra.bin is more than 3148 bytes ($0334-$0F7F) - rebuild Player/c64.");
            ushort ek = MapKey(key, 250);
            var ex = disk.AddHidden(extra, ek);
            head[52] = (byte)ex.Track; head[53] = (byte)ex.Sector; head[54] = (byte)ek; head[55] = (byte)(ek >> 8);
        }
        void Part(int field, byte[] data, int n) { ushort k = MapKey(key, n); var (t, s, _) = disk.AddHidden(data, k); head[field] = (byte)t; head[field + 1] = (byte)s; head[field + 2] = (byte)k; head[field + 3] = (byte)(k >> 8); }
        Part(167, looks.Count == 0 ? new byte[64] : looks.SelectMany(l => l.Data).ToArray(), 252);
        if (extra3 is null or { Length: 0 }) throw new InvalidOperationException("extra3.bin is missing - rebuild Player/c64 or reinstall the editor.");
        Part(158, extra3, 253);
        if (extra4 is null or { Length: 0 }) throw new InvalidOperationException("extra4.bin is missing - rebuild Player/c64 or reinstall the editor.");
        Part(177, extra4, 254);
        Word(181, changesAt); Word(183, hiddenAt);
        head[199] = (byte)Math.Clamp(hunger.PerHour, 0, 31); head[200] = (byte)Math.Clamp(hunger.HungryAt, 0, 31); head[201] = (byte)Math.Clamp(hunger.Chance, 0, 100); head[202] = (byte)Math.Clamp(hunger.Damage, 0, 255);
        Word(203, needsAt); head[205] = (byte)needs.Count; head[206] = (byte)Math.Clamp(levels?.Hits ?? 30, 1, 255); head[207] = (byte)Math.Clamp(levels?.Most ?? 240, 1, 255); head[208] = (byte)Math.Clamp(levels?.Cap ?? 50, 1, 255);
        head[213] = (byte)Math.Clamp(poisonMost, 1, 255);
        head[185 + 5] = 128; for (int i = 0; i < 8; i++) head[191 + i] = (byte)(knownSpells >> (i * 8)); // no spell lasting, how often a blow lands, the spells learned
        Word(172, otherAt); Word(174, locksAt); head[176] = (byte)locks.Count;
        Word(162, keysAt); head[164] = (byte)(commandKeys?.Count ?? 0); Word(165, tileNamesAt); head[171] = (byte)northName;
        if (extra2 is { Length: > 0 })
        {
            extra2 = WithMusicBank(extra2, bankSongs ?? new());
            if (extra2.Length > 0x1000) throw new InvalidOperationException("extra2.bin is more than 4 KB ($D000-$DFFF) - rebuild Player/c64.");
            ushort ek2 = MapKey(key, 251);
            var ex2 = disk.AddHidden(extra2, ek2);
            head[107] = (byte)ex2.Track; head[108] = (byte)ex2.Sector; head[109] = (byte)ek2; head[110] = (byte)(ek2 >> 8);
        }
        // The wind's words (System Settings > Ultima 6 > Words: No wind, Into the wind) - said when a ship with sails can't go (extra2.s ridecode).
        var winds = windWords ?? new List<string> { "No wind!", "Thou canst not sail into the wind!" };
        for (int i = 0; i < 2; i++)
        {
            Word(217 + i * 2, Base + o.Count);
            foreach (char ch in (i < winds.Count ? winds[i] : "").Take(120)) o.Add((byte)(ch is >= 'A' and <= 'Z' ? ch + 32 : ch is >= ' ' and <= '~' ? ch : '?')); // (ASCII, as saytext wraps it)
            o.Add(0);
        }
        return o.ToArray();
    }

    /// <summary>
    /// The music bank after extra2.s (under the I/O chips; Player/c64/extra.s's SID player): the 96 notes' frequencies (low bytes, then
    /// high), how many songs, each one's address, the songs (SidSong.Compile) - its address written into extra2's $D00F. The sound
    /// effects, the combat music and the songs events play; a map's own music travels in its chunk.
    /// </summary>
    public static byte[] WithMusicBank(byte[] extra2, List<byte[]> songs)
    {
        int bankAt = 0xD000 + extra2.Length;
        var bank = new List<byte>();
        for (int n = 0; n < 96; n++) bank.Add((byte)SidSong.Frequency(n));
        for (int n = 0; n < 96; n++) bank.Add((byte)(SidSong.Frequency(n) >> 8));
        var list = songs.Take(31).ToList();
        bank.Add((byte)list.Count);
        int at = bankAt + bank.Count + list.Count * 2;
        foreach (var s in list) { bank.Add((byte)at); bank.Add((byte)(at >> 8)); at += s.Length; }
        foreach (var s in list) bank.AddRange(s);
        int room = 0x1000 - extra2.Length;
        if (bank.Count > room) throw new InvalidOperationException($"The Commodore 64's music bank (the sound effects, the combat music and the songs events play) is {bank.Count} bytes - {room} fit under the I/O chips. Shorter songs, fewer of them, or give a map its own music (Edit > Map Ambient Sounds) - a map's own goes with the map.");
        var o = extra2.Concat(bank).ToArray();
        o[0x0F] = (byte)bankAt; o[0x10] = (byte)(bankAt >> 8);
        return o;
    }

    /// <summary>Words in lines of at most width letters (a word too long is cut).</summary>
    public static List<string> WrapC64(string text, int width)
    {
        var lines = new List<string>();
        var line = "";
        foreach (var word in text.Replace("\r", "").Split(new[] { ' ', '\n' }, StringSplitOptions.RemoveEmptyEntries))
        {
            string w = word.Length > width ? word[..width] : word;
            if (line.Length == 0) line = w;
            else if (line.Length + 1 + w.Length <= width) line += " " + w;
            else { lines.Add(line); line = w; }
        }
        if (line.Length > 0) lines.Add(line);
        return lines;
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
