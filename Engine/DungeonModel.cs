namespace SandcastleRpgMaker.Engine;

/// <summary>
/// Ultima 5's first-person 3D dungeons (ultima5.txt items 29-30; issues.odt, the user: the idea of Dungeon Craft's editor, our own
/// editor and look). A dungeon level is a map marked "3D dungeon" (Maps tab) - its squares, characters, objects and events as any
/// map's; its walls stand on the EDGES between squares, each edge holding one of the project's wall slots. A slot is a picture
/// (wall, door over it, an overlay over both) and what it does to the party: open, secret, blocked, locked...
/// </summary>
public enum DungeonObstruction
{
    /// <summary>Walk through it (an archway; no picture: nothing there).</summary>
    Open,
    /// <summary>Looks like a wall, walk through it: a secret passage.</summary>
    OpenSecret,
    /// <summary>A wall.</summary>
    Blocked,
    /// <summary>Looks like a door; it never opens.</summary>
    FalseDoor,
    /// <summary>A locked door: opened by an event (Dungeon Wall command) - Jimmy, a lever...</summary>
    Locked,
    /// <summary>A locked door that looks like a wall.</summary>
    LockedSecret,
    /// <summary>Locked; the party passes while carrying the slot's key (an item, by name).</summary>
    LockedKey,
    /// <summary>Locked; opened by casting the slot's spell (or an event).</summary>
    LockedSpell
}

/// <summary>One of the project's dungeon wall slots (1-48; Mode > Dungeon Walls > Edit Slot).</summary>
public class DungeonWallSlot
{
    public int Slot { get; set; }
    public string Name { get; set; } = string.Empty;
    /// <summary>The wall's picture, stretched over the whole wall face.</summary>
    public SpriteLink Wall { get; set; } = new();
    /// <summary>A door drawn over the wall (any slot kind - a false door, a locked one, an open archway's frame).</summary>
    public SpriteLink Door { get; set; } = new();
    /// <summary>Drawn over both: a torch, a sign, writing on the wall, a picture.</summary>
    public SpriteLink Overlay { get; set; } = new();
    public DungeonObstruction Kind { get; set; } = DungeonObstruction.Blocked;
    /// <summary>No picture: the wall is this flat colour (#RRGGBB) - Ultima 5's own look, and walls before the art is made.</summary>
    public string Colour { get; set; } = "#808080";
    /// <summary>LockedKey: the item (its name) the party must carry.</summary>
    public string KeyItem { get; set; } = string.Empty;
    /// <summary>LockedSpell: the spell (its name) that opens it.</summary>
    public string UnlockSpell { get; set; } = string.Empty;

    /// <summary>Whether the party is stopped by it (LockedKey: before the key is checked).</summary>
    public bool Stops => Kind is DungeonObstruction.Blocked or DungeonObstruction.FalseDoor or DungeonObstruction.Locked
        or DungeonObstruction.LockedSecret or DungeonObstruction.LockedKey or DungeonObstruction.LockedSpell;
    /// <summary>Whether it has anything to draw.</summary>
    public bool HasPicture => Wall.IsSet || Door.IsSet || Overlay.IsSet;

    /// <summary>The editor's colour for a kind (the map's edge lines and the slot list).</summary>
    public static string ColourOf(DungeonObstruction kind) => kind switch
    {
        DungeonObstruction.Open => "#C0C0C0",
        DungeonObstruction.OpenSecret => "#2040C0",
        DungeonObstruction.Blocked => "#F0E020",
        DungeonObstruction.FalseDoor => "#FFFFFF",
        DungeonObstruction.Locked => "#20A020",
        DungeonObstruction.LockedSecret => "#20A0A0",
        DungeonObstruction.LockedKey => "#A05A10",
        _ => "#E02020"
    };

    public static string KindName(DungeonObstruction kind) => kind switch
    {
        DungeonObstruction.Open => "Open",
        DungeonObstruction.OpenSecret => "Open, secret",
        DungeonObstruction.Blocked => "Blocked",
        DungeonObstruction.FalseDoor => "False door",
        DungeonObstruction.Locked => "Locked (an event opens it)",
        DungeonObstruction.LockedSecret => "Locked and secret",
        DungeonObstruction.LockedKey => "Locked, a key opens it",
        _ => "Locked, a spell opens it"
    };
}

/// <summary>A wall on an edge: the north edge (Side "N") or the west edge ("W") of square X, Y - so each edge is stored once (the
/// east edge of a square is the west edge of the one to its right). Slot 0: no wall.</summary>
public class DungeonEdge
{
    public int X { get; set; }
    public int Y { get; set; }
    public string Side { get; set; } = "N";
    public int Slot { get; set; }
}

/// <summary>A dungeon level's look (Mode > Dungeon Walls): the ceiling and the floor where no tile is painted.</summary>
public class DungeonLook
{
    public string CeilingColour { get; set; } = "#101018";
    public string FloorColour { get; set; } = "#383028";
    /// <summary>A picture over the whole ceiling, square by square (none: the colour).</summary>
    public SpriteLink Ceiling { get; set; } = new();
    /// <summary>The floor: the map's own ground tile in each square (none painted: the colour).</summary>
    public bool FloorFromTiles { get; set; } = true;
    /// <summary>How far the party sees, in squares (beyond: dark).</summary>
    public int SightSquares { get; set; } = 8;
    /// <summary>Darker with distance, as torchlight.</summary>
    public bool Fade { get; set; } = true;
}

/// <summary>Edge lookups shared by the editor and the game.</summary>
public static class DungeonWalls
{
    public const int SlotCount = 48;

    /// <summary>The stored edge between two squares next to each other (null if they aren't next to each other).</summary>
    public static (int X, int Y, string Side)? EdgeBetween(int ax, int ay, int bx, int by)
    {
        if (ay == by && Math.Abs(ax - bx) == 1) return (Math.Max(ax, bx), ay, "W");
        if (ax == bx && Math.Abs(ay - by) == 1) return (ax, Math.Max(ay, by), "N");
        return null;
    }

    /// <summary>A square's side as the stored edge: N, S, E or W.</summary>
    public static (int X, int Y, string Side) Canonical(int x, int y, string side) => side switch
    {
        "S" => (x, y + 1, "N"),
        "E" => (x + 1, y, "W"),
        _ => (x, y, side)
    };

    public static long Key(int x, int y, string side) => ((long)(x + 1) << 33) | ((long)(y + 1) << 1) | (side == "W" ? 1L : 0L);

    public static Dictionary<long, int> Index(MapData map)
    {
        var d = new Dictionary<long, int>();
        foreach (var e in map.DungeonWalls) if (e.Slot > 0) d[Key(e.X, e.Y, e.Side)] = e.Slot;
        return d;
    }

    /// <summary>Puts (slot > 0) or takes away (slot 0) the wall on a square's side.</summary>
    public static void Set(MapData map, int x, int y, string side, int slot)
    {
        var (cx, cy, cs) = Canonical(x, y, side);
        map.DungeonWalls.RemoveAll(e => e.X == cx && e.Y == cy && e.Side == cs);
        if (slot > 0) map.DungeonWalls.Add(new DungeonEdge { X = cx, Y = cy, Side = cs, Slot = slot });
    }

    public static int Get(MapData map, int x, int y, string side)
    {
        var (cx, cy, cs) = Canonical(x, y, side);
        return map.DungeonWalls.FirstOrDefault(e => e.X == cx && e.Y == cy && e.Side == cs)?.Slot ?? 0;
    }
}
