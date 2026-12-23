// The MEGA65 Ultima 6 player's game data (b910 - the first stage: the starting map, its objects, the Avatar). Sections the
// player loads where they belong (Player/mega65/player.s): the game's facts in the attic RAM, the pictures as full-colour (FCM)
// characters copied by the DMA, the map in the attic RAM. Colours: 252 of the game's own (the user: 256 colours, not the IIgs's 16) -
// palette entry 0 black (the background; pixel 0 is see-through), 1-3 the text's white, yellow and grey, 4-255 the game's.
using System.IO;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class MainWindow
{
    public const uint M65Info = 0x8040000, M65Gfx = 0x8100000, M65Map = 0x8000000, M65Font = 0x40800;
    /// <summary>The texts in the facts: the Avatar's name, the map's name (32 bytes each, 0-ended, ASCII = the font's characters).</summary>
    public const int M65InfoAvatarName = 800, M65InfoMapName = 840;
    public const int M65InfoFlags = 1024, M65InfoObjects = 6144, M65MaxObjects = 4000, M65MaxPictures = 4096;

    /// <summary>The game's data as sections (where, bytes); problems: what was left out.</summary>
    internal List<(uint Address, byte[] Data)> MakeMega65Pack(List<string> problems)
    {
        var first = _worlds.FirstOrDefault() ?? _map ?? throw new InvalidOperationException("There is no map.");
        // as the Apple IIgs builder: a copy with its houses and Object Kits built in
        var world = System.Text.Json.JsonSerializer.Deserialize<MapData>(System.Text.Json.JsonSerializer.Serialize(first))!;
        HouseBuilder.BuildInto(world, ProjectSession.Houses);
        ObjectKitBuilder.BuildInto(world, _objectDatabase, ObjectKitSizes.For(_objectDatabase, _spriteDatabase, _bookDatabase, _containerDatabase,
            Sheet(world.Tileset.TilesetSpriteName)?.Bitmap ?? _tilesetBitmap, world.Tileset.TileWidth, world.Tileset.TileHeight));
        int w = Math.Min(world.Width, Mega65Limits.MaxMapSide), h = Math.Min(world.Height, Mega65Limits.MaxMapSide);

        // Every different square: its layers composed (ground, then what lies over it), its rules from the top tile.
        var pictures = new List<uint[]>();
        var flags = new List<byte>();
        var keyIndex = new Dictionary<string, int>();
        var grid = new ushort[w * h];
        var layers = world.Layers.Where(l => l.Floor <= 1).ToList();
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                var parts = layers.Select(l => l.GetTile(x, y, world.Width)).Where(t => t >= 0).ToList();
                string key = string.Join("|", parts);
                if (!keyIndex.TryGetValue(key, out int n))
                {
                    var px = new uint[256];
                    bool walk = true, water = false;
                    foreach (int t in parts)
                    {
                        string sheet = world.Tileset.SheetNameOf(t);
                        int local = TileSheets.Local(t);
                        if (TilePixels(sheet, local) is { } top) for (int i = 0; i < 256; i++) if ((top[i] >> 24) >= 128) px[i] = top[i] | 0xFF000000;
                        var props = _tilePropertiesDatabase.GetOrCreate(sheet, local);
                        walk = props.Walkable; water = props.IsWater;
                    }
                    for (int i = 0; i < 256; i++) if ((px[i] >> 24) < 128) px[i] = 0xFF000000; // nothing at all: black, never see-through
                    n = keyIndex[key] = pictures.Count;
                    pictures.Add(px);
                    flags.Add((byte)((walk && !water ? 1 : 0) | (water ? 2 : 0)));
                }
                grid[y * w + x] = (ushort)n;
            }
        int tileCount = pictures.Count;

        // The Avatar's four facings (south, north, east, west), then the objects' pictures (each different one once).
        var avatar = AvatarPictures();
        while (avatar.Count < 4) avatar.Add(new uint[256]);
        var avatarIds = new List<int>();
        foreach (var a in avatar.Take(4)) { avatarIds.Add(pictures.Count); pictures.Add(a); }
        var objects = new List<(int X, int Y, int Picture, int Flags)>();
        var objPicture = new Dictionary<string, int>();
        foreach (var inst in world.Objects.Where(o => o.ContainerInstanceId < 0 && MapFloors.FloorOfLift(o.Z) == 1 && o.X < w && o.Y < h))
        {
            var def = _objectDatabase.Objects.FirstOrDefault(o => o.Id == inst.ObjectId);
            if (def is null || def.Type == ObjectType.Custom || def.Type == ObjectType.Roof) continue;
            var state = new ObjectState(inst.IsOpenRuntime ?? false, inst.IsLockedRuntime ?? false, inst.IsLitRuntime ?? false, inst.IsSpentRuntime,
                Math.Max(1, inst.Quantity), inst.Facing, Stage: inst.FrameRuntime, LiquidId: inst.LiquidIdRuntime ?? -1);
            string? file = ObjectLooks.SpriteFor(def, state, _spriteDatabase)?.Frames.FirstOrDefault()?.FilePath ?? (string.IsNullOrEmpty(def.IconPath) ? null : def.IconPath);
            if (file is null || !File.Exists(file)) continue;
            if (!objPicture.TryGetValue(file, out int pic)) { pic = objPicture[file] = pictures.Count; pictures.Add(FitInto16(file)); }
            if (objects.Count >= M65MaxObjects) { problems.Add($"More than {M65MaxObjects} objects on the map: the rest left out."); break; }
            objects.Add((inst.X, inst.Y, pic, def.IsSolid ? 1 : 0));
        }
        if (pictures.Count > M65MaxPictures) problems.Add($"{pictures.Count} different pictures: the MEGA65 player holds {M65MaxPictures} for now - the rest left out.");

        // The palette: the colours used (more than 252: fewer bits until they fit), entries 4 on; pixel 0 is see-through.
        var palette = new List<uint> { 0 };
        int shift = 0;
        Dictionary<uint, byte> index;
        while (true)
        {
            uint mask = (uint)((0xFF << shift) & 0xFF) * 0x010101u;
            var colours = pictures.SelectMany(p => p).Where(c => (c >> 24) >= 128).Select(c => c & 0xFFFFFF & mask).Distinct().ToList();
            if (colours.Count <= 252 || shift >= 7)
            {
                palette = new List<uint> { 0x000000, 0xFFFFFF, 0xEEEE77, 0xBBBBBB }; // black, the text's white, yellow, grey
                palette.AddRange(colours.Take(252));
                index = new Dictionary<uint, byte>();
                for (int i = 4; i < palette.Count; i++) index[palette[i]] = (byte)i;
                byte Near(uint c)
                {
                    c &= mask;
                    if (index.TryGetValue(c, out var b)) return b;
                    int best = 4, bd = int.MaxValue;
                    for (int i = 4; i < palette.Count; i++)
                    {
                        int dr = (int)((c >> 16) & 255) - (int)((palette[i] >> 16) & 255), dg = (int)((c >> 8) & 255) - (int)((palette[i] >> 8) & 255), db = (int)(c & 255) - (int)(palette[i] & 255);
                        int d = dr * dr + dg * dg + db * db; if (d < bd) { bd = d; best = i; }
                    }
                    return index[c] = (byte)best;
                }
                // the pictures as FCM characters: 16 x 16 = four 8 x 8 characters (top left, top right, bottom left, bottom right)
                var gfx = new byte[Math.Min(pictures.Count, M65MaxPictures) * 256];
                for (int p = 0; p < Math.Min(pictures.Count, M65MaxPictures); p++)
                    for (int ch = 0; ch < 4; ch++)
                        for (int r = 0; r < 8; r++)
                            for (int c = 0; c < 8; c++)
                            {
                                uint px = pictures[p][((ch >> 1) * 8 + r) * 16 + (ch & 1) * 8 + c];
                                gfx[p * 256 + ch * 64 + r * 8 + c] = (px >> 24) < 128 ? (byte)0 : Near(px);
                            }
                if (shift > 0) problems.Add($"More than 252 colours: they were brought down to {8 - shift} bits a colour.");
                var info = new byte[M65InfoObjects + objects.Count * 6];
                void W16(int at, int v) { info[at] = (byte)v; info[at + 1] = (byte)(v >> 8); }
                W16(0, w); W16(2, h); W16(4, Math.Clamp(world.StartX, 0, w - 1)); W16(6, Math.Clamp(world.StartY, 0, h - 1));
                W16(8, tileCount); W16(10, pictures.Count - tileCount); W16(12, objects.Count);
                for (int i = 0; i < 4; i++) W16(14 + i * 2, avatarIds[i]);
                W16(22, palette.Count);
                for (int i = 0; i < palette.Count; i++) { info[24 + i * 3] = (byte)(palette[i] >> 16); info[25 + i * 3] = (byte)(palette[i] >> 8); info[26 + i * 3] = (byte)palette[i]; }
                for (int i = 0; i < Math.Min(tileCount, M65InfoObjects - M65InfoFlags); i++) info[M65InfoFlags + i] = flags[i];
                for (int i = 0; i < objects.Count; i++) { var o = objects[i]; W16(M65InfoObjects + i * 6, o.X); W16(M65InfoObjects + i * 6 + 2, o.Y); W16(M65InfoObjects + i * 6 + 4, o.Picture | (o.Flags << 15)); }
                void Text(int at, string text) { var b = System.Text.Encoding.ASCII.GetBytes(new string(text.Select(c => c is >= ' ' and <= '~' ? c : ' ').Take(31).ToArray())); Array.Copy(b, 0, info, at, b.Length); }
                Text(M65InfoAvatarName, PlayerCharacter()?.Name ?? "Avatar");
                Text(M65InfoMapName, world.MapName);
                var map = new byte[w * h * 2];
                for (int i = 0; i < grid.Length; i++) { map[i * 2] = (byte)grid[i]; map[i * 2 + 1] = (byte)(grid[i] >> 8); }
                return new List<(uint, byte[])> { (M65Info, info), (M65Gfx, gfx), (M65Map, map), (M65Font, Mega65Font()) };
            }
            shift++;
        }
    }

    /// <summary>The game's own in-game font (Fonts > InGameFont: frame N is character 32 + N - Ultima 6's) as the VIC-IV's 1-bit
    /// characters: 256 x 8 bytes, a character's number its ASCII code; taller than 8: squeezed. None: a plain built-in look.</summary>
    private byte[] Mega65Font()
    {
        var font = new byte[2048];
        if (_spriteDatabase.FindFont(SpriteDatabase.InGameFontName) is not { Frames.Count: > 0 } entry) return font;
        for (int i = 0; i < entry.Frames.Count; i++)
        {
            if (SpriteDatabase.FontCharForFrame(i) is not char ch || ch > '~') break;
            var file = entry.Frames[i].FilePath;
            if (string.IsNullOrEmpty(file) || !File.Exists(file)) continue;
            var img = new System.Windows.Media.Imaging.BitmapImage();
            img.BeginInit(); img.CacheOption = System.Windows.Media.Imaging.BitmapCacheOption.OnLoad; img.UriSource = new Uri(Path.GetFullPath(file)); img.EndInit();
            var px = Pixels(img, out int fw, out int fh);
            for (int y = 0; y < 8; y++)
            {
                int sy = fh <= 8 ? y : y * fh / 8;
                if (sy >= fh) continue;
                byte row = 0;
                for (int x = 0; x < 8; x++)
                {
                    int sx = fw <= 8 ? x : x * fw / 8;
                    if (sx < fw && (px[sy * fw + sx] >> 24) >= 128) row |= (byte)(0x80 >> x);
                }
                font[ch * 8 + y] = row;
            }
        }
        return font;
    }

    /// <summary>The sections as one stream: how many, then each one's address (4 bytes) and length (4, unpacked), then each one packed
    /// (Mega65Pack - b912: the loading 4-5 times shorter).</summary>
    internal static byte[] Mega65Stream(List<(uint Address, byte[] Data)> sections)
    {
        using var ms = new MemoryStream();
        using var bw = new BinaryWriter(ms);
        bw.Write((ushort)sections.Count);
        foreach (var (a, d) in sections) { bw.Write(a); bw.Write((uint)d.Length); }
        foreach (var (_, d) in sections) bw.Write(Mega65Pack(d));
        return ms.ToArray();
    }

    /// <summary>
    /// The player's packing (player.s unpacks it into the section's own memory, so a copy reaches back into what is already
    /// there): a byte below $80 - that many + 1 bytes as they are follow; $80 and up - (it - $80) + 3 bytes (3-130) copied from
    /// the 2-byte distance back that follows (1-65535). Greedy, the longest of a few earlier places with the same 3 bytes.
    /// </summary>
    internal static byte[] Mega65Pack(byte[] d)
    {
        var o = new List<byte>(d.Length / 3);
        var heads = new Dictionary<int, List<int>>();
        int lit = -1, litCount = 0;
        void Flush() { if (litCount > 0) { o[lit] = (byte)(litCount - 1); litCount = 0; lit = -1; } }
        void Remember(int at) { if (at + 2 >= d.Length) return; int k = d[at] | d[at + 1] << 8 | d[at + 2] << 16; if (!heads.TryGetValue(k, out var l)) heads[k] = l = new List<int>(); l.Add(at); }
        int i = 0;
        while (i < d.Length)
        {
            int best = 0, bestAt = 0;
            if (i + 2 < d.Length && heads.TryGetValue(d[i] | d[i + 1] << 8 | d[i + 2] << 16, out var cands))
                for (int c = cands.Count - 1, tries = 0; c >= 0 && tries < 48; c--, tries++)
                {
                    int j = cands[c];
                    if (i - j > 65535) break;
                    int n = 0;
                    while (i + n < d.Length && n < 130 && d[j + n] == d[i + n]) n++;
                    if (n > best) { best = n; bestAt = j; if (n == 130) break; }
                }
            if (best >= 3)
            {
                Flush();
                int dist = i - bestAt;
                o.Add((byte)(0x80 + best - 3)); o.Add((byte)dist); o.Add((byte)(dist >> 8));
                for (int k = 0; k < best; k++) Remember(i + k);
                i += best;
            }
            else
            {
                if (litCount == 0) { lit = o.Count; o.Add(0); }
                o.Add(d[i]); litCount++;
                Remember(i);
                i++;
                if (litCount == 128) Flush();
            }
        }
        Flush();
        return o.ToArray();
    }

    /// <summary>Mega65Pack undone (the tests: what the player gets back).</summary>
    internal static byte[] Mega65Unpack(byte[] p, int length)
    {
        var o = new byte[length];
        int at = 0, i = 0;
        while (at < length)
        {
            int t = p[i++];
            if (t < 0x80) { for (int k = 0; k <= t; k++) o[at++] = p[i++]; }
            else { int n = t - 0x80 + 3, dist = p[i] | p[i + 1] << 8; i += 2; for (int k = 0; k < n; k++, at++) o[at] = o[at - dist]; }
        }
        return o;
    }
}
