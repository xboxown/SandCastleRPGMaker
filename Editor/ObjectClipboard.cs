using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Copy / Paste of objects and Object Kits (the user, 2026-12-26) - shared by the Object Editor and Tools > Object Kits: Paste makes a
/// new object of its own from the copied one ("<name> (copy)"); a kit's pieces are copied too (KitOwnership), so it shares nothing
/// with the original - its own prefab.
/// </summary>
internal static class ObjectClipboard
{
    public static string? Json { get; private set; }
    public static string? Name { get; private set; }

    public static void Copy(WorldObject obj) { Json = System.Text.Json.JsonSerializer.Serialize(obj); Name = obj.Name; }

    /// <summary>The copied object pasted into db as a new one; null if nothing was copied.</summary>
    public static WorldObject? Paste(ObjectDatabase db)
    {
        if (Json is null || System.Text.Json.JsonSerializer.Deserialize<WorldObject>(Json) is not { } copy) return null;
        copy.Id = db.Objects.Count == 0 ? 1 : db.Objects.Max(o => o.Id) + 1;
        copy.Name += " (copy)";
        copy.UpgradedFrom = null;
        copy.OwnerKitId = 0; // (a kit's piece pasted: a free object of its own)
        if (copy.Container is { } c) c.Id = copy.Id;
        if (copy.Book is { } b) b.Id = copy.Id;
        if (db.Folders.All(f => f.Id != copy.FolderId)) copy.FolderId = -1;
        db.Objects.Add(copy);
        if (copy.Type == ObjectType.Custom && copy.Kit is not null) KitOwnership.MakeIndependent(db, copy); // its pieces copied too
        return copy;
    }
}
