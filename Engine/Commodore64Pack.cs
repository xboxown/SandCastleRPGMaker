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
    public const int Base = 0x3000, Top = 0xC000, TileBytes = 40;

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

    /// <summary>The whole block for $3000: tiles (each square's picture, the same picture once), the map (a tile a square), the
    /// flags, the Avatar's sprite.</summary>
    public static byte[] Pack(int width, int height, Func<int, int, (string Key, uint[]? Picture, bool Blocked)> square, int startX, int startY, uint[]? avatar, string avatarName = "",
        List<(int X, int Y, uint[] Picture)>? people = null, List<byte[]?>? talks = null)
    {
        var tiles = new List<byte[]>();
        var flags = new List<byte>();
        var byKey = new Dictionary<string, int>();
        var map = new byte[width * height];
        for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++)
            {
                var (key, pic, blocked) = square(x, y);
                key += blocked ? "|B" : "";
                if (!byKey.TryGetValue(key, out int index))
                {
                    if (tiles.Count >= 256) throw new InvalidOperationException("More than 256 different squares (tiles with what stands on them) - the Commodore 64 holds 256.");
                    index = tiles.Count;
                    byKey[key] = index;
                    tiles.Add(pic is null ? new byte[TileBytes] : Tile(pic));
                    flags.Add((byte)(blocked ? 1 : 0));
                }
                map[y * width + x] = (byte)index;
            }
        // Sprites: the Avatar and the people, sharing two colours (the most used across them all).
        people ??= new List<(int X, int Y, uint[] Picture)>();
        if (people.Count > 255) people = people.Take(255).ToList();
        var allPictures = people.Select(p => p.Picture).Prepend(avatar ?? new uint[256]).ToList();
        var (multi1, multi2) = SharedColours(allPictures);
        var looks = new List<(byte[] Data, int Own)>();
        var lookOf = new Dictionary<uint[], int>();
        foreach (var pic in people.Select(p => p.Picture).Distinct())
        {
            if (looks.Count >= 31) break;
            lookOf[pic] = looks.Count;
            looks.Add(SpriteShared(pic, multi1, multi2));
        }
        var me = SpriteShared(avatar ?? new uint[256], multi1, multi2);
        var sprite = (me.Data, me.Own, multi1, multi2);
        var o = new List<byte>(new byte[48]);
        int tilesAt = Base + o.Count; foreach (var t in tiles) o.AddRange(t);
        int mapAt = Base + o.Count; o.AddRange(map);
        int flagsAt = Base + o.Count; o.AddRange(flags); o.AddRange(new byte[256 - flags.Count]); // 256: any tile number reads a flag
        int spriteAt = Base + o.Count; o.AddRange(sprite.Item1);
        int looksAt = Base + o.Count; foreach (var l in looks) o.AddRange(l.Data);
        int coloursAt = Base + o.Count; foreach (var l in looks) o.Add((byte)l.Own);
        // The people: x, y, look, wanders, their talk's address (0: none) - the talks (the event code, Engine/AppleIIgsTalk.cs) after them.
        var shown = people.Select((p, i) => (p, i)).Where(t => lookOf.ContainsKey(t.p.Picture) && t.p.X < width && t.p.Y < height).ToList();
        int peopleAt = Base + o.Count;
        int talkAt = peopleAt + shown.Count * 6;
        var talkBytes = new List<byte>();
        foreach (var (p, i) in shown)
        {
            byte[]? talk = talks is not null && i < talks.Count ? talks[i] : null;
            int at = talk is { Length: > 0 } ? talkAt + talkBytes.Count : 0;
            if (talk is { Length: > 0 }) talkBytes.AddRange(talk);
            o.Add((byte)p.X); o.Add((byte)p.Y); o.Add((byte)lookOf[p.Picture]); o.Add(1); o.Add((byte)at); o.Add((byte)(at >> 8));
        }
        o.AddRange(talkBytes);
        int peopleCount = shown.Count;
        if (Base + o.Count > Top) throw new InvalidOperationException($"The game's data is {o.Count} bytes - the Commodore 64 holds {Top - Base} (a smaller map, fewer tiles).");
        var head = o;
        head[0] = (byte)'U'; head[1] = (byte)'5';
        head[2] = (byte)(tiles.Count & 255);
        head[3] = (byte)width; head[4] = (byte)height;
        head[5] = (byte)startX; head[6] = (byte)startY;
        head[7] = (byte)sprite.Item2; head[8] = (byte)sprite.Item3; head[9] = (byte)sprite.Item4;
        void Word(int at, int v) { head[at] = (byte)v; head[at + 1] = (byte)(v >> 8); }
        Word(10, tilesAt); Word(12, mapAt); Word(14, flagsAt); Word(16, spriteAt);
        for (int i = 0; i < 16; i++) head[18 + i] = i < avatarName.Length ? Commodore64Build.ScreenCode(avatarName[i]) : (byte)32; // the name, 16 screen codes
        head[34] = (byte)peopleCount; Word(35, peopleAt); Word(37, looksAt); head[39] = (byte)looks.Count; Word(40, coloursAt);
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
