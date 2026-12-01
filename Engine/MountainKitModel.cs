namespace SandcastleRpgMaker.Engine;

/// <summary>
/// A mountain kit (Tools > Mountain Kits; Map Editor > Mode > Mountain Plot): mountains painted with the mouse as GROUND
/// TILES, every cell picking its own tile from its 8 neighbours - edges, outer corners, inner corners, the inside - like
/// the Wall Kit does for walls (Mountkit.txt, the user's answers 2026-12-01). Ultima 6 draws mountains this way: Nuvie
/// lays one map tile per cell, nothing drawn over the cell to the north (only objects do that), so no overlays are needed.
///
/// Height: three levels - 1 rock (against the ground round it), 2 high rock, 3 peaks. A cell's depth is how far it is
/// from the mountain's rim (automatic) or what the brush painted (by hand); at level L a cell's neighbour counts when its
/// depth is L or more, so level 2 has its own edges where high rock meets low rock, level 3 where peaks meet high rock.
/// A level with no tiles uses the one below. Several tiles in one slot: one picked by the cell's place (always the same).
/// A cave mouth is a tile put in by hand on the rim and never changed by the kit; it leads to another map by an event
/// on its cell (Change Map) - Ultima 6's way.
/// Only the Map Editor knows about kits: what it puts down are ordinary tiles, on every platform.
/// </summary>
public class MountainKit
{
    // The 8 neighbours, as bits.
    public const int N = 1, NE = 2, E = 4, SE = 8, S = 16, SW = 32, W = 64, NW = 128;
    public const int Levels = 3;

    public int Id { get; set; }
    public string Name { get; set; } = "New Mountain Kit";
    /// <summary>The ground the mountain stands on (grass): what the eraser leaves, and Auto-fill's "not rock".</summary>
    public int GroundTile { get; set; } = -1;
    public List<MountainPiece> Pieces { get; set; } = new();
    /// <summary>Cave mouths opening south, east, west (the sides the player sees).</summary>
    public List<int> MouthSouth { get; set; } = new();
    public List<int> MouthEast { get; set; } = new();
    public List<int> MouthWest { get; set; } = new();

    /// <summary>A neighbour mask with the corners that don't matter taken out: a corner counts only when both its sides are rock (the 47 "blob" shapes).</summary>
    public static int Canonical(int mask)
    {
        if ((mask & N) == 0 || (mask & E) == 0) mask &= ~NE;
        if ((mask & S) == 0 || (mask & E) == 0) mask &= ~SE;
        if ((mask & S) == 0 || (mask & W) == 0) mask &= ~SW;
        if ((mask & N) == 0 || (mask & W) == 0) mask &= ~NW;
        return mask;
    }

    /// <summary>The 13 every kit needs: the inside, 4 edges, 4 outer corners, 4 inner corners.</summary>
    public static readonly int[] RequiredShapes =
    {
        255,
        E | SE | S | SW | W,      // edge, open north
        N | NE | E | SE | S,      // edge, open west
        N | S | SW | W | NW,      // edge, open east
        N | NE | E | W | NW,      // edge, open south
        E | SE | S,               // outer corner top-left
        S | SW | W,               // outer corner top-right
        N | NE | E,               // outer corner bottom-left
        N | W | NW,               // outer corner bottom-right
        255 & ~NW, 255 & ~NE, 255 & ~SW, 255 & ~SE // inner corners
    };

    /// <summary>All 47 shapes: the 13 first, then the rest (narrow ridges, ends, lone rocks...).</summary>
    public static readonly int[] AllShapes = RequiredShapes.Concat(Enumerable.Range(0, 256).Select(Canonical).Distinct().Where(m => !RequiredShapes.Contains(m)).OrderByDescending(BitCount)).ToArray();

    private static int BitCount(int m) { int c = 0; for (; m != 0; m &= m - 1) c++; return c; }

    public static string ShapeName(int shape) => shape switch
    {
        255 => "Inside (rock all round)",
        E | SE | S | SW | W => "Edge: ground to the north",
        N | NE | E | SE | S => "Edge: ground to the west",
        N | S | SW | W | NW => "Edge: ground to the east",
        N | NE | E | W | NW => "Edge: ground to the south",
        E | SE | S => "Outer corner, top-left",
        S | SW | W => "Outer corner, top-right",
        N | NE | E => "Outer corner, bottom-left",
        N | W | NW => "Outer corner, bottom-right",
        255 & ~NW => "Inner corner: ground to the north-west only",
        255 & ~NE => "Inner corner: ground to the north-east only",
        255 & ~SW => "Inner corner: ground to the south-west only",
        255 & ~SE => "Inner corner: ground to the south-east only",
        0 => "A lone rock",
        _ => "Rock to the " + string.Join(", ", new[] { (N, "N"), (NE, "NE"), (E, "E"), (SE, "SE"), (S, "S"), (SW, "SW"), (W, "W"), (NW, "NW") }.Where(t => (shape & t.Item1) != 0).Select(t => t.Item2))
    };

    public static string LevelName(int level) => level switch { 1 => "Level 1: rock", 2 => "Level 2: high rock", _ => "Level 3: peaks" };

    public MountainPiece? PieceFor(int level, int shape) => Pieces.FirstOrDefault(p => p.Level == level && p.Shape == shape && p.Tiles.Count > 0);

    public bool HasLevel(int level) => Pieces.Any(p => p.Level == level && p.Tiles.Count > 0);

    public bool HasAnyPiece => HasLevel(1);

    /// <summary>The highest level at or under this one that has tiles (0: none).</summary>
    public int UsableLevel(int level)
    {
        for (int l = Math.Min(level, Levels); l >= 1; l--) if (HasLevel(l)) return l;
        return 0;
    }

    /// <summary>The tiles for a shape at a level: its own slot, else the nearest shape the level has (a side differing counts 4, a corner 1).</summary>
    public List<int>? TilesFor(int level, int shape)
    {
        if (PieceFor(level, shape) is { } own) return own.Tiles;
        MountainPiece? best = null;
        int bestScore = int.MaxValue;
        foreach (var p in Pieces)
        {
            if (p.Level != level || p.Tiles.Count == 0) continue;
            int diff = p.Shape ^ shape, score = 0;
            foreach (int bit in new[] { N, E, S, W }) if ((diff & bit) != 0) score += 4;
            foreach (int bit in new[] { NE, SE, SW, NW }) if ((diff & bit) != 0) score += 1;
            if (score < bestScore) { bestScore = score; best = p; }
        }
        return best?.Tiles;
    }

    /// <summary>One of a slot's tiles, by the cell's place - the same one every time.</summary>
    public static int Pick(List<int> tiles, int x, int y)
    {
        if (tiles.Count == 1) return tiles[0];
        uint h = (uint)(x * 73856093) ^ (uint)(y * 19349663);
        h ^= h >> 13; h *= 0x5bd1e995; h ^= h >> 15;
        return tiles[(int)(h % (uint)tiles.Count)];
    }

    /// <summary>Every tile of the kit with what it is: its level (1-3), or 0 for a cave mouth (rock, never changed).</summary>
    public Dictionary<int, int> TileLevels()
    {
        var map = new Dictionary<int, int>();
        foreach (int t in MouthSouth.Concat(MouthEast).Concat(MouthWest)) map[t] = 0;
        foreach (var p in Pieces.OrderByDescending(p => p.Level))
            foreach (int t in p.Tiles) if (t >= 0) map.TryAdd(t, p.Level);
        return map;
    }

    /// <summary>
    /// The kit's cells in a box (and the cells near it whose looks depend on it) pick their tiles anew. get / set read and
    /// write a cell's tile (set only when it changes; get gives -1 off the map). autoDepth: a cell's depth is how far it is
    /// from the rim; else the depth its tile has now (the brush painted it).
    /// </summary>
    public void Restamp(int x0, int y0, int x1, int y1, Func<int, int, int> get, Action<int, int, int> set, bool autoDepth, Func<int, int, bool> inside)
    {
        if (!HasAnyPiece) return;
        var levels = TileLevels();
        int reach = Levels + 1;
        int bx0 = Math.Min(x0, x1) - reach, by0 = Math.Min(y0, y1) - reach, bx1 = Math.Max(x0, x1) + reach, by1 = Math.Max(y0, y1) + reach;
        int pad = Levels + 1, ox = bx0 - pad, oy = by0 - pad, w = bx1 - bx0 + 1 + 2 * pad, h = by1 - by0 + 1 + 2 * pad;
        // What each cell round is: -1 not this kit's, 0 a cave mouth, 1-3 its level now.
        var kind = new int[w, h];
        for (int i = 0; i < w; i++)
            for (int j = 0; j < h; j++)
            {
                int x = ox + i, y = oy + j;
                if (!inside(x, y)) { kind[i, j] = -2; continue; } // off the map: as rock, so a mountain at the map's edge has no rim there
                kind[i, j] = levels.TryGetValue(get(x, y), out int lv) ? lv : -1;
            }
        bool Rock(int i, int j) => i < 0 || j < 0 || i >= w || j >= h || kind[i, j] != -1;
        var depth = new int[w, h];
        for (int i = 0; i < w; i++)
            for (int j = 0; j < h; j++)
            {
                if (!Rock(i, j)) continue;
                if (!autoDepth) { depth[i, j] = kind[i, j] >= 1 ? kind[i, j] : kind[i, j] == 0 ? 1 : Levels; continue; }
                int d = Levels;
                for (int r = 1; r < Levels && d == Levels; r++)
                    for (int di = -r; di <= r && d == Levels; di++)
                        for (int dj = -r; dj <= r; dj++)
                            if (Math.Max(Math.Abs(di), Math.Abs(dj)) == r && !Rock(i + di, j + dj)) { d = r; break; }
                depth[i, j] = d;
            }
        int Depth(int i, int j) => i < 0 || j < 0 || i >= w || j >= h ? Levels : depth[i, j];
        for (int x = bx0; x <= bx1; x++)
            for (int y = by0; y <= by1; y++)
            {
                int i = x - ox, j = y - oy;
                if (kind[i, j] < 1) continue; // not this kit's, a cave mouth, or off the map
                int level = UsableLevel(depth[i, j]);
                if (level == 0) continue;
                int mask = 0;
                (int dx, int dy, int bit)[] round = { (0, -1, N), (1, -1, NE), (1, 0, E), (1, 1, SE), (0, 1, S), (-1, 1, SW), (-1, 0, W), (-1, -1, NW) };
                foreach (var (dx, dy, bit) in round)
                    if (Rock(i + dx, j + dy) && Depth(i + dx, j + dy) >= level) mask |= bit;
                if (TilesFor(level, Canonical(mask)) is not { Count: > 0 } tiles) continue;
                int tile = Pick(tiles, x, y);
                if (get(x, y) != tile) set(x, y, tile);
            }
    }

    public MountainKit Clone() => new()
    {
        Id = Id, Name = Name, GroundTile = GroundTile, Pieces = Pieces.Select(p => p.Clone()).ToList(),
        MouthSouth = MouthSouth.ToList(), MouthEast = MouthEast.ToList(), MouthWest = MouthWest.ToList()
    };
}

/// <summary>One slot of a mountain kit: the tiles for one shape at one level (several: variety).</summary>
public class MountainPiece
{
    public int Level { get; set; } = 1;
    /// <summary>Which neighbours are rock (MountainKit.N | NE | ...), canonical.</summary>
    public int Shape { get; set; }
    public List<int> Tiles { get; set; } = new();
    public MountainPiece Clone() => new() { Level = Level, Shape = Shape, Tiles = Tiles.ToList() };
}
