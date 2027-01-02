// The MEGA65 Ultima 6 player's data, version 2 (b913 - Player/mega65/PORT.md): the Apple IIgs's own game data (GAME.DAT and the
// other maps - MakeAppleIIgsPack: one compiler for the events, talk and formulas, the same numbering everywhere) in the attic RAM,
// beside it the same tiles and sprites in 256 colours (the builder's full-colour pictures, not the IIgs's 16), and a table of
// facts the player reads first (INFO): where GAME.DAT's parts are, the palette, the view, the font.
using System.IO;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class MainWindow
{
    // The attic RAM (8 MB, $8000000-$87FFFFF): nothing overlaps - each part's room checked (MakeMega65Data's problems).
    /// <summary>The player's hidden view ($8770000, 64 KB - Player/mega65/u6.s present, b1049): kept free of the game's data.</summary>
    public const uint M2View = 0x8770000;
    public const uint M2HudAlt = 0x8780000, M2Panels = 0x8080000, M2PortPanel = 0x8000000, M2Title = 0x8010000, M2Snd = 0x87C0000, M2Ovl = 0x8020000, M2Ovl2 = 0x8060000, M2Ovl3 = 0x8050000, M2Ovl4 = 0x82F0000, M2Ovl5 = 0x82E0000, M2Ovl6 = 0x82D0000, M2Info = 0x8040000, M2Game = 0x8300000, M2Maps = 0x8480000, M2MapStride = 0x30000, M2Tiles = 0x8100000,
        M2SpriteTable = 0x8180000, M2SpriteData = 0x8190000, M2Font = 0x8048000, M2Hud = 0x8140000, M2Swap = 0x8150000, M2SwapFrames = 0x8160000;
    /// <summary>GAME.DAT's parts, in this order, their offsets at INFO + 800 (4 bytes each; the IIgs writer's Marks).</summary>
    public static readonly string[] M2MarkOrder = { "tiles", "map", "avatar", "sprites", "font", "objects", "characters", "hud", "words",
        "names", "variables", "talks", "sounds", "swap", "events", "avatarstats", "schedules",
        "levelling", "start", "slots", "spells", "books", "items", "summons", "codes", "charevents", "objevents", "ambient", "music", "weather", "vehicles", "levels", "charids", "textvars", "dials", "specials", "eggs", "bodies", "wraps", "traps", "lights", "levers", "modes", "tempzones", "doors", "joiners", "wornmagic", "responses", "hands", "factions", "money", "liquids", "breakables", "spellsys", "texts", "daynight", "colours", "live", "facwar", "panelwords", "title", "qty", "weights", "weapons", "kits", "spark", "slotrules", "boxlooks", "hear", "spots", "partylist", "verbose", "theft", "kites", "floatfont", "creatures"};

    /// <summary>An Apple IIgs key code (AppleIIgsTalk.IIgsKeyCode) as the MEGA65's ($D610): the arrows, Escape, Delete its own;
    /// letters in lower case; 0 none (the player's own key for that action).</summary>
    internal static byte Mega65Key(int k) => k switch
    {
        0x0B => 145, 0x0A => 17, 0x08 => 157, 0x15 => 29, 0x7F => 20,
        >= 'A' and <= 'Z' => (byte)(k | 0x20),
        > 0 and < 256 => (byte)k,
        _ => 0,
    };

    internal List<(uint Address, byte[] Data)> MakeMega65Data(List<string> problems)
    {
        var pack = MakeAppleIIgsPack();
        // The IIgs's own 16-colour copies of the pictures are of no use here: blanked (same places, packed to almost nothing).
        for (int i = 0; i < pack.Tiles.Count; i++) pack.Tiles[i] = new byte[pack.Tiles[i].Length];
        for (int i = 0; i < pack.Sprites.Count; i++) pack.Sprites[i] = (pack.Sprites[i].Width, pack.Sprites[i].Height, new byte[pack.Sprites[i].Data.Length]);
        var files = pack.Files();
        var game = files.First(f => f.Name == "GAME.DAT").Data;
        // MAP.n at its number's place (n - 1): the player finds map n at M2Maps + (n - 1) x M2MapStride (Player/mega65/m65maps.s).
        var mapFiles = files.Where(f => f.Name.StartsWith("MAP.")).Select(f => (N: int.Parse(f.Name[4..]), f.Data)).OrderBy(m => m.N).ToList();
        var maps = new List<byte[]>();
        foreach (var (n, data) in mapFiles) { while (maps.Count < n - 1) maps.Add(Array.Empty<byte>()); if (n >= 1) maps.Add(data); }

        // The palette: the game's colours brought to 252 by median cut (each box of colours its average), 0 black, 1-3 the text's.
        var counts = new Dictionary<uint, int>();
        var hud = pack.Preview?.Hud;
        var avatar = pack.Preview?.Avatar ?? new List<uint[]>();
        foreach (var c in pack.ArgbTiles.SelectMany(p => p).Concat(pack.ArgbSprites.SelectMany(sp => sp.Px)).Concat(avatar.SelectMany(a => a)).Concat(hud ?? Array.Empty<uint>()).Concat(pack.ArgbSwap ?? Array.Empty<uint>()).Concat(pack.ArgbHudAlts.Take(4).SelectMany(a => a)).Concat(pack.ArgbPanelPictures.Take(8).SelectMany(p => p.Px)).Concat(pack.ArgbPortraitPanel ?? Array.Empty<uint>()).Concat(pack.ArgbTitle ?? Array.Empty<uint>()).Concat(pack.AnimScenes.SelectMany(a => a.Frames).SelectMany(f => f.Px)))
            if ((c >> 24) >= 128) { uint k = c & 0xFFFFFF; counts[k] = counts.GetValueOrDefault(k) + 1; }
        var palette = new List<uint> { 0x000000, 0xFFFFFF, 0xEEEE77, 0xBBBBBB };
        palette.AddRange(MedianCut(counts, 252));
        var index = new Dictionary<uint, byte>();
        byte Near(uint c)
        {
            c &= 0xFFFFFF;
            if (index.TryGetValue(c, out var b)) return b;
            int best = 4, bd = int.MaxValue;
            for (int i = 4; i < palette.Count; i++)
            {
                int dr = (int)((c >> 16) & 255) - (int)((palette[i] >> 16) & 255), dg = (int)((c >> 8) & 255) - (int)((palette[i] >> 8) & 255), db = (int)(c & 255) - (int)(palette[i] & 255);
                int d = dr * dr * 3 + dg * dg * 4 + db * db * 2; if (d < bd) { bd = d; best = i; }
            }
            return index[c] = (byte)best;
        }

        // Tiles: 16 x 16, as two 8-pixel strips (left, right) of 16 rows - the framebuffer's columns (player: FB address).
        // Animated tiles (look.s TileAnim - b1028): each one's first frame (the tile itself) copied after the tiles, so the player can
        // copy a frame's pixels over the tile and back (Player/mega65/ov48.s); the table at INFO + 4096 (b1050).
        // (b1050: up to 255 - no limit of the IIgs's; their spare copies kept under the HUD's picture at tile 1024)
        var animTiles = pack.AnimTiles.Where(f => f.Count > 1 && f[0] >= 0 && f[0] < pack.ArgbTiles.Count).Take(Math.Clamp(1024 - pack.ArgbTiles.Count, 0, 255)).ToList();
        var tileSrc = pack.ArgbTiles.ToList();
        foreach (var f in animTiles) tileSrc.Add(pack.ArgbTiles[f[0]]);
        var tiles = new byte[tileSrc.Count * 256];
        for (int t = 0; t < tileSrc.Count; t++)
            for (int strip = 0; strip < 2; strip++)
                for (int y = 0; y < 16; y++)
                    for (int x = 0; x < 8; x++)
                    {
                        uint c = tileSrc[t][y * 16 + strip * 8 + x];
                        tiles[t * 256 + strip * 128 + y * 8 + x] = (c >> 24) < 128 ? (byte)0 : Near(c);
                    }
        // Sprites: row by row (0 see-through); their table: offset from M2SpriteData (4), width, height (2 each). After GAME.DAT's
        // sprites, the Avatar's frames (16 x 16 - INFO + 1044: the first one's number, + 1046: how many).
        var sprites = pack.ArgbSprites.ToList();
        int avatarFirst = sprites.Count;
        sprites.AddRange(avatar.Select(a => (a, 16, 16)));
        var spriteTable = new byte[sprites.Count * 8];
        var spriteData = new MemoryStream();
        for (int i = 0; i < sprites.Count; i++)
        {
            var (px, w, h) = sprites[i];
            BitConverter.GetBytes((uint)spriteData.Position).CopyTo(spriteTable, i * 8);
            BitConverter.GetBytes((ushort)w).CopyTo(spriteTable, i * 8 + 4);
            BitConverter.GetBytes((ushort)h).CopyTo(spriteTable, i * 8 + 6);
            foreach (var c in px.Take(w * h)) spriteData.WriteByte((c >> 24) < 128 ? (byte)0 : Near(c));
        }

        // INFO: what the player reads first.
        var info = new byte[4096 + 1 + 255 * 20];
        void W16(int at, int v) { info[at] = (byte)v; info[at + 1] = (byte)(v >> 8); }
        void W32(int at, uint v) { BitConverter.GetBytes(v).CopyTo(info, at); }
        System.Text.Encoding.ASCII.GetBytes("M65U").CopyTo(info, 0);
        W32(4, (uint)game.Length);
        W16(8, maps.Count); W16(10, pack.ArgbTiles.Count); W16(12, pack.ArgbSprites.Count); W16(14, palette.Count);
        for (int i = 0; i < palette.Count; i++) { info[16 + i * 3] = (byte)(palette[i] >> 16); info[17 + i * 3] = (byte)(palette[i] >> 8); info[18 + i * 3] = (byte)palette[i]; }
        // GAME.DAT's parts and sub-parts: their offsets at INFO + 3072 (Player/mega65/m65marks.s: the same order; room for 256).
        for (int i = 0; i < M2MarkOrder.Length; i++) W32(3072 + i * 4, pack.Marks.TryGetValue(M2MarkOrder[i], out int mk) ? (uint)mk : 0xFFFFFFFF);
        // the view and the text area (the HUD's), the start
        W16(1024, pack.View.X & ~7); W16(1026, pack.View.Y); W16(1028, pack.View.Columns); W16(1030, pack.View.Rows);
        W16(1032, pack.TextArea.X & ~7); W16(1034, pack.TextArea.Y); W16(1036, pack.TextArea.Width); W16(1038, pack.TextArea.Height);
        W16(1040, pack.StartX); W16(1042, pack.StartY);
        W16(1044, avatarFirst); W16(1046, avatar.Count); W16(1048, hud is null ? 0 : 1);
        // the HUD's Member Name (b1147): drawn live - the shown member's name, as Windows (Player/mega65/ov8.s hudname): x, y, colour, 1
        foreach (var lb in pack.Labels.Where(l => l.Text == "\u0001").Take(1)) { W16(1160, lb.X); W16(1162, lb.Y); info[1164] = (byte)(lb.Color is >= 0 and < 16 ? lb.Color : 16); info[1165] = 1; }
        // Animated tiles (INFO + 4096 - b1050, was 3584: room for 48 only - count, then 12 bytes each - the tile, frames, 4 frames' tiles - the first its spare copy) and
        // animated sprites (INFO + 3400: count, then 8 bytes each - the sprite, its first other frame, frames - bit 15 once - and
        // ticks a frame; at most 20) - Player/mega65/ov48.s (b1028)
        info[4096] = (byte)animTiles.Count;
        for (int a = 0; a < animTiles.Count; a++)
        {
            // (b1055: 20 bytes each - the tile, frames, 8 frames' tiles; at 10 the 4th frame was the next one's tile: shore over grass)
            var f = animTiles[a]; int at = 4097 + a * 20;
            W16(at, f[0]); W16(at + 2, Math.Min(f.Count, 8));
            for (int k = 0; k < 8; k++) W16(at + 4 + k * 2, k == 0 ? pack.ArgbTiles.Count + a : f[Math.Min(k, f.Count - 1)]);
        }
        var sanims = pack.SpriteAnims.OrderBy(a => a.Sprite == pack.AvatarIdleSprite ? 0 : a.Sprite >= pack.QtyDigitSprite && a.Sprite < pack.QtyDigitSprite + 10 && pack.QtyDigitSprite >= 0 ? 1 : 2) /* (b1187: the stacks' digits pulse, as Windows - never cut off by the 31) */.GroupBy(a => a.Sprite).Select(g => g.First()).Where(a => a.Sprite >= 0 && a.Sprite < pack.ArgbSprites.Count).Take(31).ToList(); // (b1050: 31 - was 20)
        info[3400] = (byte)sanims.Count;
        W16(3390, pack.AvatarIdleSprite); // the Character Sprite's look: the Avatar's Idle pose, animated (Player/mega65/ov57.s charspr - b1060)
        for (int a = 0; a < sanims.Count; a++)
        {
            int at = 3401 + a * 8; var sa = sanims[a];
            W16(at, sa.Sprite); W16(at + 2, sa.First); W16(at + 4, (sa.Frames & 0x7FFF) | (sa.Once ? 0x8000 : 0)); W16(at + 6, Math.Max(1, sa.Ticks));
        }
        // the HUD's Carried Items grid: x, y, columns, rows, cell (columns 0: none) - Player/mega65/ov8.s invdraw (b947)
        W16(1120, pack.PortraitRect.X); W16(1122, pack.PortraitRect.Y); W16(1124, pack.PortraitRect.Width); W16(1126, pack.PortraitRect.Height); // the talker's portrait (b992)
        W16(1050, pack.CarriedGrid.X); W16(1052, pack.CarriedGrid.Y); W16(1054, pack.CarriedGrid.Columns); W16(1056, pack.CarriedGrid.Rows); W16(1058, pack.CarriedGrid.Cell);
        // The IIgs's 16 colours (its SetColor's numbers: 0x0RGB) as this palette's nearest entries (INFO + 1100, 16 bytes);
        // the text's and keywords' colours (+ 1116, + 1117: IIgs numbers, $FF the brightest).
        for (int i = 0; i < 16; i++)
        {
            ushort c = pack.Palette[i];
            uint rgb = (uint)(((c >> 8) & 15) * 17 << 16 | ((c >> 4) & 15) * 17 << 8 | (c & 15) * 17);
            int best = 0, bd = int.MaxValue;
            for (int k = 0; k < palette.Count; k++)
            {
                int dr = (int)((rgb >> 16) & 255) - (int)((palette[k] >> 16) & 255), dg = (int)((rgb >> 8) & 255) - (int)((palette[k] >> 8) & 255), db = (int)(rgb & 255) - (int)(palette[k] & 255);
                int d = dr * dr * 3 + dg * dg * 4 + db * db * 2; if (d < bd) { bd = d; best = k; }
            }
            info[1100 + i] = (byte)best;
        }
        info[1118] = (byte)(pack.ArgbSwap is { Length: >= 64000 } ? 1 : 0); // the Disk Swap picture at M2Swap (Player/mega65/m65swap.s)
        info[1116] = (byte)(pack.TextColor is >= 0 and < 16 ? pack.TextColor : 0xFF);
        info[1117] = (byte)(pack.KeywordColor is >= 0 and < 16 ? pack.KeywordColor : 0xFF);
        // the font: the in-game font's glyphs, 8 x 8, each its width (1) and rows (8): characters 32-127
        var f8 = Mega65Font();
        for (int ch = 32; ch < 128; ch++)
        {
            int at = 2048 + (ch - 32) * 9;
            int width = 0;
            for (int y = 0; y < 8; y++) { byte row = f8[ch * 8 + y]; info[at + 1 + y] = row; for (int x = 0; x < 8; x++) if ((row & (0x80 >> x)) != 0) width = Math.Max(width, x + 1); }
            info[at] = (byte)(ch == ' ' ? 4 : Math.Min(8, width + 1));
        }
        var sections = new List<(uint, byte[])> { (M2Info, info), (M2Game, game), (M2Tiles, tiles), (M2SpriteTable, spriteTable), (M2SpriteData, spriteData.ToArray()) };
        // The HUD's background, 320 x 200, already in the framebuffer's order (column by column of 8 pixels: one DMA copy).
        if (hud is { Length: >= 64000 })
        {
            var fb = new byte[64000];
            for (int y = 0; y < 200; y++)
                for (int x = 0; x < 320; x++)
                {
                    uint c = hud[y * 320 + x];
                    fb[(x >> 3) * 1600 + y * 8 + (x & 7)] = (c >> 24) < 128 ? (byte)0 : Near(c);
                }
            sections.Add((M2Hud, fb));
        }
        // The HUD's other frames (Change HUD Frame - b989): 4 at most, each as the HUD's, 64 KB apart; their count at INFO + 1060.
        if (hud is { Length: >= 64000 })
        {
            int alts = 0;
            foreach (var alt in pack.ArgbHudAlts.Take(4))
            {
                if (alt.Length < 64000 || alts >= 4) break; // (b1126: 4 slots before the sounds at M2Snd)
                var fa = new byte[64000];
                for (int y = 0; y < 200; y++)
                    for (int x = 0; x < 320; x++)
                    {
                        uint c = alt[y * 320 + x];
                        fa[(x >> 3) * 1600 + y * 8 + (x & 7)] = (c >> 24) < 128 ? (byte)0 : Near(c);
                    }
                sections.Add((M2HudAlt + (uint)alts * 0x10000, fa));
                alts++;
            }
            info[1060] = (byte)alts;
        }
        // The custom panels' pictures (Player/mega65/ov28.s - b993): 8 at most, 64 KB apart, each its rows of MEGA65 colours.
        for (int i = 0; i < Math.Min(pack.ArgbPanelPictures.Count, 8); i++)
        {
            var (ppx, pw, ph) = pack.ArgbPanelPictures[i];
            if (pw * ph > 0x10000) { problems.Add($"Custom panel {i + 1}'s picture is bigger than 64 KB: the MEGA65 player can't show it."); continue; }
            var pd = new byte[pw * ph];
            for (int k = 0; k < pd.Length && k < ppx.Length; k++) pd[k] = (ppx[k] >> 24) < 128 ? (byte)0 : Near(ppx[k]);
            sections.Add((M2Panels + (uint)i * 0x10000, pd));
        }
        // The portrait view (Player/mega65/ov29.s - b994): its place and the name's (INFO + 1128, + 1136), its picture's rows at $8000000.
        if (pack.ArgbPortraitPanel is { } ppn && pack.PanelRect.Width > 0 && pack.PanelRect.Width * pack.PanelRect.Height <= 0x10000)
        {
            int pw2 = pack.PanelRect.Width & ~1, ph2 = pack.PanelRect.Height;
            W16(1128, pack.PanelRect.X & ~1); W16(1130, pack.PanelRect.Y); W16(1132, pw2); W16(1134, ph2);
            var pd2 = new byte[pw2 * ph2];
            for (int y = 0; y < ph2; y++) for (int x = 0; x < pw2; x++) { int k = y * pack.PanelRect.Width + x; uint c = k < ppn.Length ? ppn[k] : 0; pd2[y * pw2 + x] = (c >> 24) < 128 ? (byte)0 : Near(c); }
            sections.Add((M2PortPanel, pd2));
        }
        W16(1136, pack.NameRect.X); W16(1138, pack.NameRect.Y); W16(1140, pack.NameRect.Width); W16(1142, pack.NameRect.Height);
        // The title's picture (Player/mega65/ov31.s - b998): as the HUD's, in the framebuffer's order, at $8010000.
        if (pack.ArgbTitle is { Length: >= 64000 } tpic)
        {
            var tf = new byte[64000];
            for (int y = 0; y < 200; y++) for (int x = 0; x < 320; x++) { uint c = tpic[y * 320 + x]; tf[(x >> 3) * 1600 + y * 8 + (x & 7)] = (c >> 24) < 128 ? (byte)0 : Near(c); }
            sections.Add((M2Title, tf));
        }
        // Play Animation Scene's scenes (Player/mega65/ov32.s - b999), after GAME.DAT (64 KB aligned; their place at INFO + 1144): how
        // many, each its offset (4), then each scene - u16 frames; a frame: u16 ticks (60ths), u16 sound, u16 runs; a run: u16 the
        // framebuffer's offset (its columns of 8 pixels), u16 length, the bytes - only what differs from the frame before (the first: all).
        if (pack.AnimScenes.Count > 0)
        {
            uint animAt = (M2Game + (uint)game.Length + 0xFFFF) & ~0xFFFFu;
            var blobs = new List<byte[]>();
            foreach (var (ax, ay, aw, ah, frames) in pack.AnimScenes)
            {
                var o = new List<byte>();
                void W2(int v) { o.Add((byte)v); o.Add((byte)(v >> 8)); }
                W2(frames.Count);
                byte[]? prevF = null;
                foreach (var (px, ticks, sound) in frames)
                {
                    var now = new byte[64000];
                    var mask = new bool[64000];
                    for (int y = 0; y < ah; y++)
                        for (int x = 0; x < aw; x++)
                        {
                            int sx = ax + x, sy = ay + y;
                            if (sx < 0 || sx >= 320 || sy < 0 || sy >= 200) continue;
                            int k = (sx >> 3) * 1600 + sy * 8 + (sx & 7);
                            uint c = y * aw + x < px.Length ? px[y * aw + x] : 0;
                            now[k] = (c >> 24) < 128 ? (byte)0 : Near(c);
                            mask[k] = true;
                        }
                    var runs = new List<(int Off, int Len)>();
                    int i2 = 0;
                    while (i2 < 64000)
                    {
                        if (!mask[i2] || (prevF is not null && prevF[i2] == now[i2])) { i2++; continue; }
                        int start = i2, same = 0;
                        while (i2 < 64000 && mask[i2] && same < 4) // a run, bridging gaps of under 4 unchanged bytes
                        {
                            if (prevF is not null && prevF[i2] == now[i2]) same++; else same = 0;
                            i2++;
                        }
                        runs.Add((start, i2 - start - same));
                    }
                    W2(Math.Clamp(ticks, 1, 65535)); W2(sound); W2(runs.Count);
                    foreach (var (off, len) in runs) { W2(off); W2(len); for (int b = 0; b < len; b++) o.Add(now[off + b]); }
                    prevF = now;
                }
                blobs.Add(o.ToArray());
            }
            var all = new List<byte>(); all.AddRange(BitConverter.GetBytes((ushort)blobs.Count));
            int at2 = 2 + blobs.Count * 4;
            foreach (var bl in blobs) { all.AddRange(BitConverter.GetBytes((uint)at2)); at2 += bl.Length; }
            foreach (var bl in blobs) all.AddRange(bl);
            if (animAt + all.Count > M2Maps) problems.Add($"The animation scenes take {all.Count / 1024} KB: there isn't room for them after GAME.DAT on the MEGA65.");
            else { sections.Add((animAt, all.ToArray())); W32(1144, animAt); }
        }
        // The saved game's image (Player/mega65/ov34.s - b1001; 768 KB from b1045: the whole core, six overlay rooms): the attic the
        // game doesn't use - the map slots past the last map - its place at INFO + 1148 (the save is built there first, checked, then written).
        {
            uint mapsEnd = M2Maps + (uint)maps.Count * M2MapStride;
            if (M2View >= mapsEnd + 0xC0000) W32(1148, mapsEnd); // (below the hidden view the player draws into - b1049)
            else problems.Add($"No room left in the MEGA65's memory for a saved game ({maps.Count} maps leave less than 768 KB): saving won't be possible.");
        }
        // The maker's keys (System Settings > Ultima 6 - actkeys.s), as the MEGA65's key codes, 29 at INFO + 1064 (0: Ultima 6's).
        for (int ak = 0; ak < Math.Min(pack.ActKeys.Length, 29); ak++) info[1064 + ak] = Mega65Key(pack.ActKeys[ak]);
        // The Disk Swap screen's picture, as the HUD's (b934).
        if (pack.ArgbSwap is { Length: >= 64000 } sw)
        {
            var fb = new byte[64000];
            for (int y = 0; y < 200; y++)
                for (int x = 0; x < 320; x++)
                {
                    uint c = sw[y * 320 + x];
                    fb[(x >> 3) * 1600 + y * 8 + (x & 7)] = (c >> 24) < 128 ? (byte)0 : Near(c);
                }
            sections.Insert(2, (M2Swap, fb)); // (on the first disk: it is shown while the rest loads)
        }
        // Its animation's frames (the game's sprites, which may still be on a later disk): count, then each width, height (2 + 2)
        // and its pixels - beside the picture, on the first disk.
        {
            var fr = new MemoryStream();
            var swapFrames = pack.SwapFrames.Where(f => f >= 0 && f < pack.ArgbSprites.Count).Take(8).ToList();
            fr.WriteByte((byte)swapFrames.Count);
            foreach (int f in swapFrames)
            {
                // cropped to what shows on the screen from its place (the player's pictures are at most 255 wide)
                var (px, w, h) = pack.ArgbSprites[f];
                int ax = pack.SwapAnimation.X & ~1, ay = pack.SwapAnimation.Y;
                int cw = Math.Clamp(Math.Min(w, 320 - ax), 0, 255), ch = Math.Clamp(Math.Min(h, 200 - ay), 0, 200);
                fr.WriteByte((byte)cw); fr.WriteByte(0); fr.WriteByte((byte)ch); fr.WriteByte(0);
                for (int y = 0; y < ch; y++)
                    for (int x = 0; x < cw; x++) { uint c = px[y * w + x]; fr.WriteByte((c >> 24) < 128 ? (byte)0 : Near(c)); }
            }
            // (room up to the sprites' table: 128 KB; bigger - no frames, the picture alone - and never a stray one drawn)
            if (fr.Length > M2SpriteTable - M2SwapFrames)
            {
                problems.Add("The Disk Swap screen's animation is bigger than 128 KB: the MEGA65 shows its picture without it.");
                fr = new MemoryStream(new byte[] { 0 });
            }
            sections.Insert(Math.Min(3, sections.Count), (M2SwapFrames, fr.ToArray()));
        }
        for (int i = 0; i < maps.Count; i++) if (maps[i].Length > 0) sections.Add((M2Maps + (uint)i * M2MapStride, maps[i]));
        // The sounds (Player/mega65/ov24.s): a count, then each its offset (4), length (2) and the audio DMA's step for its rate (2) - 8-bit unsigned samples, at
        // most 38 KB each (the player's sound buffer in chip RAM, bank 5 - the audio DMA reads only the first 16 MB).
        if (pack.Sounds.Count > 0)
        {
            const int sndMax = 38 * 1024;
            var snd = new List<byte>();
            int n = Math.Min(pack.Sounds.Count, 255), at = 2 + n * 8;
            snd.AddRange(BitConverter.GetBytes((ushort)n));
            var datas = new List<byte[]>();
            for (int i = 0; i < n; i++)
            {
                var d = pack.Sounds[i].Data.Length > sndMax ? pack.Sounds[i].Data[..sndMax] : pack.Sounds[i].Data;
                datas.Add(d);
                snd.AddRange(BitConverter.GetBytes((uint)at)); snd.AddRange(BitConverter.GetBytes((ushort)d.Length)); snd.AddRange(BitConverter.GetBytes((ushort)Math.Min(65535L, (long)pack.Sounds[i].Rate * (1L << 24) / 40_500_000))); // the audio DMA's step (40.5 MHz)
                at += d.Length;
            }
            foreach (var d in datas) snd.AddRange(d);
            if (snd.Count > 256 * 1024) problems.Add($"The sounds come to {snd.Count / 1024} KB: the MEGA65 player has room for 256 KB of them.");
            else sections.Add((M2Snd, snd.ToArray()));
        }
        // The player's overlays (Player/mega65/mkov.py: 8 KB each - the commands, DMA-copied to $A000 when needed).
        string ovFile = Path.Combine(Mega65RuntimeFolder, "overlays.bin");
        if (File.Exists(ovFile))
        {
            // overlays 0-15 at M2Ovl (up to M2Info), 16-31 at M2Ovl2, 32-39 at M2Ovl3 (Player/mega65/m65ov.s ovaddr - b999),
            // 40-47 at M2Ovl4 (the last 64 KB before GAME.DAT - b1008)
            var ovl = File.ReadAllBytes(ovFile);
            const int room = 16 * 0x2000;
            sections.Add((M2Ovl, ovl.Length > room ? ovl[..room] : ovl));
            if (ovl.Length > room) sections.Add((M2Ovl2, ovl.Length > 2 * room ? ovl[room..(2 * room)] : ovl[room..]));
            const int third = 2 * room + 8 * 0x2000;
            if (ovl.Length > 2 * room) sections.Add((M2Ovl3, ovl.Length > third ? ovl[(2 * room)..third] : ovl[(2 * room)..]));
            const int fourth = third + 8 * 0x2000;
            if (ovl.Length > third) sections.Add((M2Ovl4, ovl.Length > fourth ? ovl[third..fourth] : ovl[third..]));
            const int fifth = fourth + 8 * 0x2000;
            if (ovl.Length > fourth) sections.Add((M2Ovl5, ovl.Length > fifth ? ovl[fourth..fifth] : ovl[fourth..])); // 48-55 (b1028)
            if (ovl.Length > fifth) sections.Add((M2Ovl6, ovl[fifth..])); // 56-63 (b1043)
            if (ovl.Length > fifth + 8 * 0x2000) problems.Add("More than 64 overlays: the MEGA65 player has room for 64.");
        }
        else problems.Add("The MEGA65 player's overlays.bin isn't beside the editor: events won't run.");
        // Each part in its room: the tiles before the HUD, the sprites' pixels before GAME.DAT, GAME.DAT before the maps.
        if (M2Tiles + tiles.Length > M2Hud) problems.Add($"The tiles take {tiles.Length / 1024} KB: the MEGA65 player has room for {(M2Hud - M2Tiles) / 1024} KB.");
        if (M2SpriteData + spriteData.Length > M2Ovl6) problems.Add($"The sprites take {spriteData.Length / 1024} KB: the MEGA65 player has room for {(M2Ovl6 - M2SpriteData) / 1024} KB.");
        if (M2Game + game.Length > M2Maps) problems.Add($"GAME.DAT is {game.Length / 1024} KB: the MEGA65 player has room for {(M2Maps - M2Game) / 1024} KB.");
        if (sections.Count > 32) problems.Add($"{sections.Count} parts of data: the MEGA65 player's loader holds 32.");
        if (maps.Count > 15 || maps.Any(mp => mp.Length > M2MapStride)) problems.Add("More than 15 other maps, or one bigger than 192 KB: the MEGA65 player can't hold it (its hidden view takes the 16th's room - b1049)."); // (M2Maps + 16 x stride reaches M2View)
        return sections;
    }

    /// <summary>At most n colours for the counted ones: the box of colours with the most pixels and widest spread cut in two at its
    /// median, again and again; each box its pixels' average. Fewer colours than n: themselves.</summary>
    internal static List<uint> MedianCut(Dictionary<uint, int> counts, int n)
    {
        if (counts.Count <= n) return counts.Keys.ToList();
        var boxes = new List<List<(uint C, int N)>> { counts.Select(kv => (kv.Key, kv.Value)).ToList() };
        static int Ch(uint c, int k) => (int)(c >> (16 - 8 * k)) & 255;
        while (boxes.Count < n)
        {
            int pick = -1, axis = 0; long bestScore = -1;
            for (int i = 0; i < boxes.Count; i++)
            {
                var bx = boxes[i];
                if (bx.Count < 2) continue;
                for (int k = 0; k < 3; k++)
                {
                    int lo = bx.Min(e => Ch(e.C, k)), hi = bx.Max(e => Ch(e.C, k));
                    long score = (long)(hi - lo) * bx.Sum(e => (long)e.N);
                    if (score > bestScore) { bestScore = score; pick = i; axis = k; }
                }
            }
            if (pick < 0) break;
            var box = boxes[pick].OrderBy(e => Ch(e.C, axis)).ToList();
            long half = box.Sum(e => (long)e.N) / 2, run = 0;
            int cut = 1;
            for (int i = 0; i < box.Count - 1; i++) { run += box[i].N; if (run >= half) { cut = i + 1; break; } }
            boxes[pick] = box.Take(cut).ToList();
            boxes.Add(box.Skip(cut).ToList());
        }
        return boxes.Select(bx =>
        {
            long t = bx.Sum(e => (long)e.N), r = 0, g = 0, b = 0;
            foreach (var (c, cnt) in bx) { r += Ch(c, 0) * (long)cnt; g += Ch(c, 1) * (long)cnt; b += Ch(c, 2) * (long)cnt; }
            return (uint)((r / t) << 16 | (g / t) << 8 | (b / t));
        }).ToList();
    }
}
