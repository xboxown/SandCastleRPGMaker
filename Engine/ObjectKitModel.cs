using System.Text.Json;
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

/// <summary>
/// Object Kits own their pieces (the user, 2026-12-26): an object glued into a kit is the kit's own copy (WorldObject.OwnerKitId),
/// never shared with another kit; a kit copied (Object Editor > Copy / Paste) gets copies of its pieces too. The only sharing left is
/// the prefab's: every placed copy of a kit is built from that kit (change the kit, they all change). A kit's events name their
/// pieces "KitPiece:Object:<id>:<n>" - re-pointed when a piece becomes the kit's own.
/// </summary>
public static class KitOwnership
{
    private static int NextId(ObjectDatabase db) => db.Objects.Count == 0 ? 1 : db.Objects.Max(o => o.Id) + 1;

    private static int PiecesFolder(ObjectDatabase db, WorldObject kit)
    {
        string name = $"{kit.Name} - its pieces";
        var folder = db.Folders.FirstOrDefault(f => f.Name == name);
        if (folder is null) { folder = new ObjectFolder { Id = db.NextFolderId(), Name = name }; db.Folders.Add(folder); }
        return folder.Id;
    }

    /// <summary>The kit's own copy of object objectId (made if it isn't the kit's already); its id.</summary>
    public static int OwnPiece(ObjectDatabase db, WorldObject kit, int objectId, int depth = 0)
    {
        if (db.Objects.FirstOrDefault(o => o.Id == objectId) is not { } source) return objectId;
        if (source.OwnerKitId == kit.Id) return objectId;
        var copy = JsonSerializer.Deserialize<WorldObject>(JsonSerializer.Serialize(source))!;
        copy.Id = NextId(db);
        copy.OwnerKitId = kit.Id;
        copy.UpgradedFrom = null;
        copy.FolderId = PiecesFolder(db, kit);
        if (copy.Container is { } c) c.Id = copy.Id;
        if (copy.Book is { } b) b.Id = copy.Id;
        db.Objects.Add(copy);
        if (copy.Type == ObjectType.Custom && copy.Kit is not null && depth < 8) MakeIndependent(db, copy, depth + 1); // a kit inside: its pieces its own too
        return copy.Id;
    }

    /// <summary>Every piece of the kit made its own, its events re-pointed. How many pieces were copied.</summary>
    public static int MakeIndependent(ObjectDatabase db, WorldObject kit, int depth = 0)
    {
        if (kit.Kit is null) return 0;
        var moved = new Dictionary<int, int>();
        int made = 0;
        foreach (var look in kit.Kit.Looks.Values)
            foreach (var piece in look.Pieces.Where(p => p.Kind == KitPieceKind.Object))
            {
                if (!moved.TryGetValue(piece.Id, out int mine))
                {
                    mine = OwnPiece(db, kit, piece.Id, depth);
                    moved[piece.Id] = mine;
                    if (mine != piece.Id) made++;
                }
                piece.Id = mine;
            }
        var changed = moved.Where(kv => kv.Key != kv.Value).ToDictionary(kv => kv.Key, kv => kv.Value);
        if (changed.Count > 0)
        {
            foreach (var look in kit.Kit.Looks.Values)
                foreach (var ev in look.Events) Repoint(ev.Event.EventPages, changed);
            Repoint(kit.EventPages, changed);
        }
        return made;
    }

    /// <summary>A copy of the kit that shares nothing with it (its pieces copied too); added to the database.</summary>
    public static void IndependentCopy(ObjectDatabase db, WorldObject pastedKit) => MakeIndependent(db, pastedKit);

    /// <summary>Every kit in the project made independent (an older project's shared pieces). How many pieces were copied.</summary>
    /// <summary>A kit with a piece that can't be destroyed (a door, a wall) can't be either: a blow strikes the kit itself
    /// (issues.odt 2026-12-29: the WoodenDoor kit broke though its wooden door says Cannot Be Destroyed - b1091). How many changed.</summary>
    public static int CarryCannotBeDestroyed(ObjectDatabase db)
    {
        int changed = 0;
        foreach (var kit in db.Objects.Where(o => o.Type == ObjectType.Custom && o.Kit is not null && !o.CannotBeDestroyed))
            if (kit.Kit!.Looks.Values.SelectMany(l => l.Pieces).Any(p => p.Kind == KitPieceKind.Object && db.Objects.FirstOrDefault(o => o.Id == p.Id) is { CannotBeDestroyed: true }))
            { kit.CannotBeDestroyed = true; changed++; }
        return changed;
    }

    public static int MakeAllIndependent(ObjectDatabase db)
    {
        int made = 0;
        foreach (var kit in db.Objects.Where(o => o.Type == ObjectType.Custom && o.Kit is not null && o.OwnerKitId == 0).ToList())
            made += MakeIndependent(db, kit);
        return made;
    }

    private static void Repoint(List<BookEventPage> pages, Dictionary<int, int> moved)
    {
        foreach (var page in pages)
            foreach (var cmd in page.Commands)
                foreach (var key in cmd.Parameters.Keys.ToList())
                {
                    string v = cmd.Parameters[key];
                    if (!v.Contains("KitPiece:Object:")) continue;
                    foreach (var (from, to) in moved) v = v.Replace($"KitPiece:Object:{from}:", $"KitPiece:Object:{to}:");
                    cmd.Parameters[key] = v;
                }
    }
}
