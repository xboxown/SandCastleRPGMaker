namespace SandcastleRpgMaker.Engine;

/// <summary>
/// Object Kit (the user's design, issues.odt 2026-12-21): an object of type Custom is built from other objects glued together
/// freely, like a paint program - no grid, no snapping, pieces overlapping and stacked where they are put - with floor tiles,
/// books, containers, other Object Kits, events and spawn points among them (no characters, no start). It is one object
/// with its own name, price, owner, weight, sprite and events (the Object Editor's own settings):
///  - one body: its pieces keep their own nature (a door opens, a chest is filled, each names itself when looked at) but can
///    never be separated or destroyed alone; picking it up or striking any piece acts on the whole;
///  - its hit points, defense and weight are its own plus every piece's; its own Too Heavy rules the whole body;
///  - its events and spawn points are hidden in play and go wherever it goes; their variables are each copy's own;
///  - destroyed, its On Destroy event decides what happens, and every container in it spills;
///  - its look in each direction (4; Ultima 8: 8) is a layout of its own, made with flip and rotate.
/// Ultima 6, 7 and 8 only - Ultima 5 stays plain.
/// </summary>
public class ObjectKitSettings
{
    /// <summary>Each direction's layout (South: as built). A direction with none uses South's.</summary>
    public Dictionary<SpriteDirection, ObjectKitLook> Looks { get; set; } = new();

    public ObjectKitLook LookFor(SpriteDirection direction) =>
        Looks.TryGetValue(direction, out var look) ? look : Looks.TryGetValue(SpriteDirection.South, out var south) ? south : (Looks[SpriteDirection.South] = new ObjectKitLook());

    /// <summary>Every Object Kit this one holds, at any depth (a kit can't hold itself).</summary>
    public static bool Holds(WorldObject kit, int objectId, ObjectDatabase objects, int depth = 0)
    {
        if (kit.Kit is null || depth > 16) return false;
        foreach (var piece in kit.Kit.Looks.Values.SelectMany(l => l.Pieces).Where(p => p.Kind == KitPieceKind.Object))
        {
            if (piece.Id == objectId) return true;
            if (objects.Objects.FirstOrDefault(o => o.Id == piece.Id) is { Type: ObjectType.Custom } inner && Holds(inner, objectId, objects, depth + 1)) return true;
        }
        return false;
    }
}

/// <summary>One direction's layout: positions are pixels from the kit's corner (free - no grid), drawn in list order (later on top).</summary>
public class ObjectKitLook
{
    public List<KitPiece> Pieces { get; set; } = new();
    public List<KitTile> Tiles { get; set; } = new();
    public List<KitEvent> Events { get; set; } = new();
    public List<KitSpawn> Spawns { get; set; } = new();
}

public enum KitPieceKind { Object, Book, Container }

/// <summary>A piece glued in: an object (any type, an Object Kit too), a book or a container, where it was put to the pixel.</summary>
public class KitPiece
{
    public KitPieceKind Kind { get; set; }
    public int Id { get; set; }
    public int X { get; set; }
    public int Y { get; set; }
    /// <summary>Its height (Ultima 7 and 8 lifts): stacked on what is under it.</summary>
    public int Lift { get; set; }
    public SpriteDirection Facing { get; set; } = SpriteDirection.South;
    public bool? StartsOpen { get; set; }
    public bool? StartsLocked { get; set; }
    public bool? StartsLit { get; set; }
}

/// <summary>A floor tile painted in (a rug under a table): the tileset's tile, where it was put - it goes with the object.</summary>
public class KitTile
{
    public int Tile { get; set; }
    public int X { get; set; }
    public int Y { get; set; }
}

/// <summary>In play: an Object Kit's floor tile on the map - its body, the tileset's tile, its corner in map pixels, its floor.</summary>
public class KitTilePlaced
{
    public int BodyId { get; set; }
    public int Tile { get; set; }
    public int X { get; set; }
    public int Y { get; set; }
    public int Floor { get; set; } = 1;
}

/// <summary>An event put in with Event mode: hidden in play, part of the object - it fires for this copy, with this copy's own variables.</summary>
public class KitEvent
{
    public int X { get; set; }
    public int Y { get; set; }
    public GameEvent Event { get; set; } = new();
}

/// <summary>A spawn point put in: it goes with the object.</summary>
public class KitSpawn
{
    public int X { get; set; }
    public int Y { get; set; }
    public SpawnPoint Spawn { get; set; } = new();
}
