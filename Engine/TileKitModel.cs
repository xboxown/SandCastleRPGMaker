namespace SandcastleRpgMaker.Engine;

/// <summary>The kinds of tile kit (issues.odt, the last page - the user).</summary>
public enum TileKitKind
{
    /// <summary>A terrain with edges: water with its shore, sand, a field - the centre, edges, outer and inner corners.</summary>
    Edge,
    /// <summary>A road or a path: the piece by which of the 4 sides it joins (16 - straights, bends, T-junctions, a crossing, ends).</summary>
    Road,
    /// <summary>A cliff: edges and corners as Edge, the painted side the high side - the cliff faces away from it.</summary>
    Cliff
}

/// <summary>How many shapes an Edge or Cliff kit has slots for (the user: both, a choice).</summary>
public enum TileKitLayout { Simple13, Full47 }

/// <summary>
/// A tile kit (Tools > Tile Kits; Map Editor > Mode > Tile Plot - issues.odt's last page, the user): terrain painted with the
/// mouse as ordinary ground tiles, every cell picking its tile from its neighbours - a shore round water, a road's bends and
/// junctions, a cliff's edges - as the Wall Kit does for walls and the Mountain Kit for mountains. Several tiles in a slot:
/// one picked by the cell's place (always the same one there). Two terrains meeting (sand between grass and water): a kit may
/// count another kit's tiles as its own (the sand kit counts the water kit's), so painting water into sand leaves the sand
/// round it whole, and the water kit's ground is sand. Only the Map Editor knows about kits: the map holds ordinary tiles, so
/// every Ultima mode and every platform (the Apple IIgs too) plays it unchanged.
/// </summary>
public class TileKit
{
    public int Id { get; set; }
    public string Name { get; set; } = "New Tile Kit";
    public TileKitKind Kind { get; set; } = TileKitKind.Edge;
    public TileKitLayout Layout { get; set; } = TileKitLayout.Simple13;
    /// <summary>Painted over the ground (the map's overlay - Ultima 6 / 5): its tiles lie over whatever ground is under them, their
    /// see-through pixels showing it - one shore kit over any water, one cliff kit over any ground. Off: the ground's own tiles.</summary>
    public bool Overlay { get; set; }
    /// <summary>What lies round it (grass): what the eraser leaves, and Auto-fill's "not this terrain".</summary>
    public int GroundTile { get; set; } = -1;
    /// <summary>Other kits whose tiles count as this terrain too (two terrains meeting: sand counts water).</summary>
    public List<int> CountsAlso { get; set; } = new();
    /// <summary>The slots: a shape (MountainKit's neighbour bits; a road: only N, E, S, W) and its tiles. Level is always 1.</summary>
    public List<MountainPiece> Pieces { get; set; } = new();
    /// <summary>The slots that cannot be walked on - a cliff's face (b901): their tiles' Tile Properties Walkable is turned off
    /// (on every platform, as Ultima 6 / Savage Empire cliffs: the picture gives the height, whole squares block).</summary>
    public List<int> BlockingShapes { get; set; } = new();

    public static readonly int[] RoadShapes = Enumerable.Range(0, 16).Select(i =>
        ((i & 1) != 0 ? MountainKit.N : 0) | ((i & 2) != 0 ? MountainKit.E : 0) | ((i & 4) != 0 ? MountainKit.S : 0) | ((i & 8) != 0 ? MountainKit.W : 0)).ToArray();

    /// <summary>The slots this kit shows: an Edge / Cliff kit 13 or 47 shapes, a road 16.</summary>
    public int[] Shapes => Kind == TileKitKind.Road ? RoadShapes : Layout == TileKitLayout.Full47 ? MountainKit.AllShapes : MountainKit.RequiredShapes;

    /// <summary>The slots that must have a tile: Edge / Cliff the 13 basic shapes; a road its 16.</summary>
    public int[] NeededShapes => Kind == TileKitKind.Road ? RoadShapes : MountainKit.RequiredShapes;

    public static string ShapeName(TileKitKind kind, int shape)
    {
        if (kind != TileKitKind.Road)
        {
            string s = MountainKit.ShapeName(shape).Replace("rock", "this terrain").Replace("Rock", "This terrain").Replace("ground", "the ground round it");
            return kind == TileKitKind.Cliff ? s + " (the high side: this terrain)" : s;
        }
        var sides = new[] { (MountainKit.N, "north"), (MountainKit.E, "east"), (MountainKit.S, "south"), (MountainKit.W, "west") }.Where(t => (shape & t.Item1) != 0).Select(t => t.Item2).ToList();
        return sides.Count switch
        {
            0 => "Alone (no road round it)",
            1 => $"Dead end, open to the {sides[0]}",
            2 when shape is (MountainKit.N | MountainKit.S) or (MountainKit.E | MountainKit.W) => $"Straight, {sides[0]}-{sides[1]}",
            2 => $"Bend, {sides[0]} and {sides[1]}",
            3 => $"T-junction, {string.Join(", ", sides)}",
            _ => "Crossing (all four sides)"
        };
    }

    public bool HasAnyPiece => Pieces.Any(p => p.Tiles.Count > 0);

    public HashSet<int> OwnTiles() => Pieces.SelectMany(p => p.Tiles).Where(t => t >= 0).ToHashSet();

    /// <summary>The tiles for a shape: its own slot, else the nearest one filled (a side differing counts 4, a corner 1).</summary>
    public List<int>? TilesFor(int shape)
    {
        if (Pieces.FirstOrDefault(p => p.Shape == shape && p.Tiles.Count > 0) is { } own) return own.Tiles;
        MountainPiece? best = null;
        int bestScore = int.MaxValue;
        foreach (var p in Pieces)
        {
            if (p.Tiles.Count == 0) continue;
            int diff = p.Shape ^ shape, score = 0;
            foreach (int bit in new[] { MountainKit.N, MountainKit.E, MountainKit.S, MountainKit.W }) if ((diff & bit) != 0) score += 4;
            foreach (int bit in new[] { MountainKit.NE, MountainKit.SE, MountainKit.SW, MountainKit.NW }) if ((diff & bit) != 0) score += 1;
            if (score < bestScore) { bestScore = score; best = p; }
        }
        return best?.Tiles;
    }

    /// <summary>The tile a newly painted cell starts as: the inside (a road: the crossing), the kit picks the rest.</summary>
    public int SeedTile() => TilesFor(Kind == TileKitKind.Road ? RoadShapes[15] : 255) is { Count: > 0 } t ? t[0] : -1;

    /// <summary>
    /// The kit's cells in a box (and the ones round it) pick their tiles anew. get / set read and write a cell's tile (get: -1
    /// off the map); inside: the cell is on the map (or the map wraps). also: the tiles of the kits counted as this terrain.
    /// </summary>
    public void Restamp(int x0, int y0, int x1, int y1, Func<int, int, int> get, Action<int, int, int> set, Func<int, int, bool> inside, HashSet<int> also)
    {
        if (!HasAnyPiece) return;
        var own = OwnTiles();
        bool Here(int x, int y) => !inside(x, y) ? Kind != TileKitKind.Road : own.Contains(get(x, y)) || also.Contains(get(x, y)); // off the map: as this terrain (no edge at the map's edge), never a road
        int bx0 = Math.Min(x0, x1) - 1, by0 = Math.Min(y0, y1) - 1, bx1 = Math.Max(x0, x1) + 1, by1 = Math.Max(y0, y1) + 1;
        (int dx, int dy, int bit)[] round = Kind == TileKitKind.Road
            ? new[] { (0, -1, MountainKit.N), (1, 0, MountainKit.E), (0, 1, MountainKit.S), (-1, 0, MountainKit.W) }
            : new[] { (0, -1, MountainKit.N), (1, -1, MountainKit.NE), (1, 0, MountainKit.E), (1, 1, MountainKit.SE), (0, 1, MountainKit.S), (-1, 1, MountainKit.SW), (-1, 0, MountainKit.W), (-1, -1, MountainKit.NW) };
        for (int x = bx0; x <= bx1; x++)
            for (int y = by0; y <= by1; y++)
            {
                if (!inside(x, y) || !own.Contains(get(x, y))) continue; // only this kit's own cells change (another kit's never)
                int mask = 0;
                foreach (var (dx, dy, bit) in round) if (Here(x + dx, y + dy)) mask |= bit;
                int shape = Kind == TileKitKind.Road ? mask : MountainKit.Canonical(mask);
                if (TilesFor(shape) is not { Count: > 0 } tiles) continue;
                int tile = MountainKit.Pick(tiles, x, y);
                if (get(x, y) != tile) set(x, y, tile);
            }
    }

    public TileKit Clone() => new()
    {
        Id = Id, Name = Name, Kind = Kind, Layout = Layout, Overlay = Overlay, GroundTile = GroundTile, CountsAlso = CountsAlso.ToList(),
        Pieces = Pieces.Select(p => p.Clone()).ToList(), BlockingShapes = BlockingShapes.ToList()
    };
}
