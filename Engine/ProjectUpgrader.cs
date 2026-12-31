using System.Collections;
using System.Reflection;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The final edition's project upgrade (FINAL-EDITION-PLAN.md stage 1): every container and every book becomes an object
/// (ObjectType.Container / Book, its old settings kept whole in WorldObject.Container / Book), and everything that pointed at
/// one is pointed at its object: references (ItemReference, and any Category + ItemId pair - carried things, shops, kits, starting
/// gear...), event commands' parameters ("Category" + "ItemId", "Category2" + "ItemId2"..., the "Thing" strings, conditions kept
/// as JSON), and the placed containers and books on every map become object instances keeping their place, contents, locks and
/// owner. One table of old id -> new id does it all; a check afterwards says what is left (it must be nothing).
/// </summary>
public static class ProjectUpgrader
{
    public sealed class Report
    {
        public int Containers, Books, References, Commands, Placed, Things;
        public List<string> Steps { get; } = new();
        public List<string> Problems { get; } = new();
        public bool Ok => Problems.Count == 0;
        public override string ToString() => $"{Containers} containers and {Books} books made objects; {References} references, {Commands} event command settings, {Things} event things and {Placed} placed ones re-pointed" + (Ok ? "" : $"; {Problems.Count} problem(s)");
    }

    /// <summary>True when the project still has containers or books of the old kind (it needs the upgrade).</summary>
    public static bool Needed(ContainerDatabase containers, BookDatabase books) => containers.Containers.Count > 0 || books.Books.Count > 0;

    /// <summary>
    /// Upgrades in place (the caller keeps a backup first). roots: everything else the project saves - maps (worlds), characters,
    /// system settings, variables, shops... - walked for references. progress: (0-1, what is being done) as it goes.
    /// </summary>
    public static Report Upgrade(ObjectDatabase objects, ContainerDatabase containers, BookDatabase books, IEnumerable<MapData> maps,
        IEnumerable<object> roots, Action<double, string>? progress = null)
    {
        var report = new Report();
        var map = new Dictionary<(ReferencedItemCategory, int), int>();
        int next = objects.Objects.Count == 0 ? 1 : objects.Objects.Max(o => o.Id) + 1;
        int folderId = -1;

        // 1. Every container and book an object.
        progress?.Invoke(0.05, "Turning containers into objects");
        if (containers.Containers.Count > 0 || books.Books.Count > 0)
        {
            var folder = new ObjectFolder { Id = objects.NextFolderId(), Name = "Containers and Books (upgraded)" };
            objects.Folders.Add(folder);
            folderId = folder.Id;
        }
        foreach (var c in containers.Containers)
        {
            var o = FromPlaceable(c, next++, ObjectType.Container, folderId);
            o.Container = c;
            o.EventPages = c.EventPages;
            o.UpgradedFrom = $"Container:{c.Id}";
            objects.Objects.Add(o);
            map[(ReferencedItemCategory.Container, c.Id)] = o.Id;
            report.Containers++;
        }
        progress?.Invoke(0.15, "Turning books into objects");
        foreach (var b in books.Books)
        {
            var o = FromPlaceable(b, next++, ObjectType.Book, folderId);
            o.Book = b;
            o.EventPages = b.EventPages;
            o.UpgradedFrom = $"Book:{b.Id}";
            objects.Objects.Add(o);
            map[(ReferencedItemCategory.Book, b.Id)] = o.Id;
            report.Books++;
        }
        report.Steps.Add($"{report.Containers} containers and {report.Books} books became objects.");

        // 2. The placed ones on every map: object instances (their place, contents, locks, owner, kit body).
        progress?.Invoke(0.25, "Moving the placed containers and books");
        var mapList = maps.ToList();
        foreach (var m in mapList)
        {
            int nextInstance = (m.Objects.Count == 0 ? 0 : m.Objects.Max(o => o.InstanceId)) + 1;
            foreach (var placed in m.Items.Where(i => i.Category is ReferencedItemCategory.Container or ReferencedItemCategory.Book).ToList())
            {
                if (!map.TryGetValue((placed.Category, placed.ItemId), out int objectId)) { report.Problems.Add($"Map \"{m.MapName}\": a placed {placed.Category} #{placed.ItemId} that no longer exists - left as it was."); continue; }
                var inst = new ObjectInstance
                {
                    ObjectId = objectId, X = placed.X, Y = placed.Y, InstanceId = placed.InstanceId > 0 && m.Objects.All(o => o.InstanceId != placed.InstanceId) ? placed.InstanceId : nextInstance++,
                    Z = placed.Z, OffsetX = placed.OffsetX, OffsetY = placed.OffsetY, LiesUnder = placed.LiesUnder, HangsOnWall = placed.HangsOnWall, StaysPut = placed.StaysPut,
                    KitBodyId = placed.KitBodyId, KitIndex = placed.KitIndex, FineX = placed.FineX, FineY = placed.FineY,
                    IsLockedRuntime = placed.IsLockedRuntime, IsOpenRuntime = placed.IsOpenRuntime, IsMagicLockedRuntime = placed.IsMagicLockedRuntime,
                    BelongsToId = placed.BelongsToId, Contents = placed.Contents, OwnContents = placed.OwnContents,
                    OwnKeyItemId = placed.OwnKeyItemId, OwnPickLockDifficulty = placed.OwnPickLockDifficulty
                };
                CopyFloor(placed, inst);
                m.Objects.Add(inst);
                m.Items.Remove(placed);
                report.Placed++;
            }
        }

        // 3. Every reference in everything the project saves.
        progress?.Invoke(0.4, "Re-pointing what refers to them");
        var seen = new HashSet<object>(ReferenceEqualityComparer.Instance);
        foreach (var m in mapList) Walk(m, map, report, seen);
        foreach (var r in roots) Walk(r, map, report, seen);
        foreach (var o in objects.Objects) Walk(o, map, report, seen);
        report.Steps.Add($"{report.References} references, {report.Commands} event command settings and {report.Things} event things re-pointed; {report.Placed} placed containers and books moved.");

        // 4. The check: nothing of the old kind left anywhere.
        progress?.Invoke(0.85, "Checking every reference");
        var left = new List<string>();
        var seen2 = new HashSet<object>(ReferenceEqualityComparer.Instance);
        foreach (var m in mapList) Check(m, left, seen2, "map " + m.MapName);
        foreach (var r in roots) Check(r, left, seen2, r.GetType().Name);
        foreach (var o in objects.Objects) Check(o, left, seen2, "object " + o.Name);
        foreach (var l in left.Distinct().Take(50)) report.Problems.Add("Still pointing at an old container / book: " + l);
        if (report.Ok)
        {
            containers.Containers.Clear();
            books.Books.Clear();
            report.Steps.Add("Checked: nothing points at an old container or book any more.");
        }
        progress?.Invoke(1, report.Ok ? "Done" : "Done - with problems (see the report)");
        return report;
    }

    // ---------------- The bridge (stages 3-4): the old shape, for the engines and players, on a COPY ----------------

    /// <summary>True when the project has Container / Book objects (the engines and players then get the old shape - Downgrade).</summary>
    public static bool HasNewKinds(ObjectDatabase objects) => objects.Objects.Any(o => o.Type is ObjectType.Container or ObjectType.Book);

    /// <summary>
    /// The reverse, on a COPY of the project made for a game test or a build: every Container / Book object becomes a container /
    /// book again (its id kept: container n / book n = object n), placed ones placed items, references pointed back - so every
    /// engine and player reads what it always did. Never on the editor's own data.
    /// </summary>
    public static void Downgrade(ObjectDatabase objects, ContainerDatabase containers, BookDatabase books, IEnumerable<MapData> maps, IEnumerable<object> roots)
    {
        var back = new Dictionary<int, ReferencedItemCategory>();
        foreach (var o in objects.Objects.Where(o => o.Type == ObjectType.Container).ToList())
        {
            var c = o.Container ?? new ContainerData();
            c.Id = o.Id; c.Name = o.Name; c.SpriteGroup = o.SpriteGroup; c.SpriteName = o.SpriteName; c.EventPages = o.EventPages;
            CopyShared(o, c); // (b1152: the Object Editor's own Solid / Portable / weight / price - they were left at the old settings)
            if (containers.Containers.All(x => x.Id != c.Id)) containers.Containers.Add(c);
            back[o.Id] = ReferencedItemCategory.Container;
        }
        foreach (var o in objects.Objects.Where(o => o.Type == ObjectType.Book).ToList())
        {
            var b = o.Book ?? new BookData();
            b.Id = o.Id; b.Name = o.Name; b.SpriteGroup = o.SpriteGroup; b.SpriteName = o.SpriteName; b.EventPages = o.EventPages;
            CopyShared(o, b); // (b1152)
            if (books.Books.All(x => x.Id != b.Id)) books.Books.Add(b);
            back[o.Id] = ReferencedItemCategory.Book;
        }
        if (back.Count == 0) return;
        objects.Objects.RemoveAll(o => back.ContainsKey(o.Id));
        var mapList = maps.ToList();
        foreach (var m in mapList)
            foreach (var inst in m.Objects.Where(i => back.ContainsKey(i.ObjectId)).ToList())
            {
                // (issues.odt 2026-12-29: every container was empty - the games fill a placed container from its starting contents only
                // while its instance number is 0 (never played); the upgrade had numbered them all. Nothing of its own: 0 again.)
                bool ownThings = inst.Contents is { Count: > 0 };
                var placed = new PlacedItemInstance
                {
                    Category = back[inst.ObjectId], ItemId = inst.ObjectId, X = inst.X, Y = inst.Y, InstanceId = ownThings ? inst.InstanceId : 0, Z = inst.Z,
                    OffsetX = inst.OffsetX, OffsetY = inst.OffsetY, LiesUnder = inst.LiesUnder, HangsOnWall = inst.HangsOnWall, StaysPut = inst.StaysPut,
                    KitBodyId = inst.KitBodyId, KitIndex = inst.KitIndex, FineX = inst.FineX, FineY = inst.FineY,
                    IsLockedRuntime = inst.IsLockedRuntime, IsOpenRuntime = inst.IsOpenRuntime, IsMagicLockedRuntime = inst.IsMagicLockedRuntime,
                    BelongsToId = inst.BelongsToId, OwnContents = inst.OwnContents,
                    OwnKeyItemId = inst.OwnKeyItemId, OwnPickLockDifficulty = inst.OwnPickLockDifficulty,
                    // (one placed since the upgrade from the Objects palette: what its kind starts with, as placing a container did)
                    Contents = ownThings ? inst.Contents! : (back[inst.ObjectId] == ReferencedItemCategory.Container && containers.Containers.FirstOrDefault(c => c.Id == inst.ObjectId) is { } kind
                        ? JsonSerializer.Deserialize<List<InventoryItemInstance>>(JsonSerializer.Serialize(kind.StartingContents)) ?? new() : new List<InventoryItemInstance>())
                };
                m.Items.Add(placed);
                m.Objects.Remove(inst);
            }
        var seen = new HashSet<object>(ReferenceEqualityComparer.Instance);
        foreach (var m in mapList) WalkBack(m, back, seen);
        foreach (var r in roots) WalkBack(r, back, seen);
        foreach (var o in objects.Objects) WalkBack(o, back, seen);
        foreach (var c in containers.Containers) WalkBack(c, back, seen);
        foreach (var b in books.Books) WalkBack(b, back, seen);
    }

    private static void WalkBack(object? node, Dictionary<int, ReferencedItemCategory> back, HashSet<object> seen)
    {
        if (node is null || node is string || node.GetType().IsPrimitive || node.GetType().IsEnum || !seen.Add(node)) return;
        if (node is EventCommand cmd) FixBack(cmd.Parameters, back);
        if (node is KitPiece kp && kp.Kind == KitPieceKind.Object && back.TryGetValue(kp.Id, out var kpto))
            kp.Kind = kpto == ReferencedItemCategory.Book ? KitPieceKind.Book : KitPieceKind.Container;
        if (node is Dictionary<string, string> dict) { FixBack(dict, back); return; }
        var type = node.GetType();
        var cat = type.GetProperty("Category", BindingFlags.Public | BindingFlags.Instance);
        var id = type.GetProperty("ItemId", BindingFlags.Public | BindingFlags.Instance);
        if (cat?.PropertyType == typeof(ReferencedItemCategory) && id?.PropertyType == typeof(int) && cat.CanWrite
            && cat.GetValue(node) is ReferencedItemCategory.Object && id.GetValue(node) is int iid && back.TryGetValue(iid, out var to))
            cat.SetValue(node, to);
        if (node is IEnumerable list && node is not IDictionary) { foreach (var item in list) WalkBack(item, back, seen); return; }
        if (node is IDictionary d) { foreach (var v in d.Values) WalkBack(v, back, seen); return; }
        if (type.Namespace is null || !type.Namespace.StartsWith("SandcastleRpgMaker")) return;
        foreach (var p in type.GetProperties(BindingFlags.Public | BindingFlags.Instance))
        {
            if (p.GetIndexParameters().Length > 0 || !p.CanRead || p.PropertyType.IsPrimitive || p.PropertyType == typeof(string) || p.PropertyType.IsEnum) continue;
            object? v;
            try { v = p.GetValue(node); } catch { continue; }
            WalkBack(v, back, seen);
        }
    }

    private static void FixBack(Dictionary<string, string> p, Dictionary<int, ReferencedItemCategory> back)
    {
        foreach (var key in p.Keys.ToList())
        {
            if (key.StartsWith("Category"))
            {
                string idKey = "ItemId" + key["Category".Length..];
                if (p[key] == nameof(ReferencedItemCategory.Object) && p.TryGetValue(idKey, out var sid) && int.TryParse(sid, out int iid) && back.TryGetValue(iid, out var to))
                    p[key] = to.ToString();
                continue;
            }
            string v = p[key];
            if (v.StartsWith("Object:"))
            {
                var parts = v.Split(':');
                if (parts.Length == 3 && int.TryParse(parts[2], out int oid) && back.TryGetValue(oid, out var to)) p[key] = $"Item:{to}:{oid}";
                continue;
            }
            if (v.Contains("\"Category\"") && (v.StartsWith("{") || v.StartsWith("[")))
            {
                try
                {
                    var node = JsonNode.Parse(v);
                    if (node is not null && FixJsonBack(node, back)) p[key] = node.ToJsonString();
                }
                catch { }
            }
        }
    }

    private static bool FixJsonBack(JsonNode node, Dictionary<int, ReferencedItemCategory> back)
    {
        bool changed = false;
        if (node is JsonObject o)
        {
            if (o["Category"] is JsonValue cv && o["ItemId"] is JsonValue iv && iv.TryGetValue(out int iid) && back.TryGetValue(iid, out var to))
            {
                bool isObject = cv.TryGetValue(out int ci) ? ci == (int)ReferencedItemCategory.Object : cv.TryGetValue(out string? cs) && cs == nameof(ReferencedItemCategory.Object);
                if (isObject) { o["Category"] = cv.TryGetValue(out int _) ? (int)to : to.ToString(); changed = true; }
            }
            foreach (var kv in o.ToList()) if (kv.Value is not null && FixJsonBack(kv.Value, back)) changed = true;
        }
        else if (node is JsonArray a) foreach (var item in a) if (item is not null && FixJsonBack(item, back)) changed = true;
        return changed;
    }

    private static WorldObject FromPlaceable(PlaceableItemBase p, int id, ObjectType type, int folderId) => new()
    {
        Id = id, Name = p.Name, Type = type, FolderId = folderId,
        SpriteGroup = p.SpriteGroup, SpriteName = p.SpriteName,
        Weight = p.Weight, Price = p.Price, BelongToId = p.BelongToId, FactionId = p.FactionId,
        IsSolid = p.IsSolid, IsStackable = p.IsStackable, IsPortable = p.CanBePicked
    };

    /// <summary>The object's settings the Object Editor shows for every kind (b1152 - the user: a bookshelf set Solid could be walked
    /// onto: Downgrade kept the container's old, pre-merge settings) - made the container's / book's for the engines.</summary>
    private static void CopyShared(WorldObject o, PlaceableItemBase p)
    {
        p.IsSolid = o.IsSolid; p.CanBePicked = o.IsPortable; p.IsStackable = o.IsStackable;
        p.Weight = (float)o.Weight; p.Price = o.Price; p.BelongToId = o.BelongToId; p.FactionId = o.FactionId;
    }

    private static void CopyFloor(PlacedItemInstance from, ObjectInstance to)
    {
        var f = typeof(PlacedItemInstance).GetProperty("Floor");
        var t = typeof(ObjectInstance).GetProperty("Floor");
        if (f is not null && t is not null && f.PropertyType == t.PropertyType) t.SetValue(to, f.GetValue(from));
    }

    private static bool OldKind(ReferencedItemCategory c) => c is ReferencedItemCategory.Container or ReferencedItemCategory.Book;

    /// <summary>The object graph walked: every Category + ItemId pair, every event command's settings, re-pointed.</summary>
    private static void Walk(object? node, Dictionary<(ReferencedItemCategory, int), int> map, Report report, HashSet<object> seen)
    {
        if (node is null || node is string || node.GetType().IsPrimitive || node.GetType().IsEnum || !seen.Add(node)) return;
        if (node is EventCommand cmd) { FixCommand(cmd.Parameters, map, report); }
        if (node is KitPiece kp && kp.Kind != KitPieceKind.Object // an Object Kit's piece that was a book or a container
            && map.TryGetValue((kp.Kind == KitPieceKind.Book ? ReferencedItemCategory.Book : ReferencedItemCategory.Container, kp.Id), out int kpid))
        { kp.Kind = KitPieceKind.Object; kp.Id = kpid; report.References++; }
        if (node is Dictionary<string, string> dict) { FixCommand(dict, map, report); return; }
        var type = node.GetType();
        var cat = type.GetProperty("Category", BindingFlags.Public | BindingFlags.Instance);
        var id = type.GetProperty("ItemId", BindingFlags.Public | BindingFlags.Instance);
        if (cat?.PropertyType == typeof(ReferencedItemCategory) && id?.PropertyType == typeof(int) && cat.CanWrite && id.CanWrite
            && cat.GetValue(node) is ReferencedItemCategory c && OldKind(c) && id.GetValue(node) is int iid && map.TryGetValue((c, iid), out int nid))
        {
            cat.SetValue(node, ReferencedItemCategory.Object);
            id.SetValue(node, nid);
            report.References++;
        }
        if (node is IEnumerable list && node is not IDictionary) { foreach (var item in list) Walk(item, map, report, seen); return; }
        if (node is IDictionary d) { foreach (var v in d.Values) Walk(v, map, report, seen); return; }
        if (type.Namespace is null || !type.Namespace.StartsWith("SandcastleRpgMaker")) return;
        foreach (var p in type.GetProperties(BindingFlags.Public | BindingFlags.Instance))
        {
            if (p.GetIndexParameters().Length > 0 || !p.CanRead) continue;
            if (p.PropertyType.IsPrimitive || p.PropertyType == typeof(string) || p.PropertyType.IsEnum) continue;
            object? v;
            try { v = p.GetValue(node); } catch { continue; }
            Walk(v, map, report, seen);
        }
    }

    /// <summary>An event command's settings: "Category" + "ItemId" (and numbered pairs), "Thing" strings, JSON conditions.</summary>
    private static void FixCommand(Dictionary<string, string> p, Dictionary<(ReferencedItemCategory, int), int> map, Report report)
    {
        foreach (var key in p.Keys.ToList())
        {
            if (key.StartsWith("Category"))
            {
                string suffix = key["Category".Length..];
                string idKey = "ItemId" + suffix;
                if (Enum.TryParse<ReferencedItemCategory>(p[key], out var c) && OldKind(c) && p.TryGetValue(idKey, out var sid) && int.TryParse(sid, out int iid) && map.TryGetValue((c, iid), out int nid))
                {
                    p[key] = nameof(ReferencedItemCategory.Object);
                    p[idKey] = nid.ToString();
                    report.Commands++;
                }
                continue;
            }
            string v = p[key];
            // "Item:Container:12" / "Item:Book:3" - a placed one: now "Object:<any copy>:<object>" (found by its object near X, Y)
            if (v.StartsWith("Item:"))
            {
                var parts = v.Split(':');
                if (parts.Length == 3 && Enum.TryParse<ReferencedItemCategory>(parts[1], out var tc) && OldKind(tc) && int.TryParse(parts[2], out int tid) && map.TryGetValue((tc, tid), out int tnid))
                {
                    p[key] = $"Object:-1:{tnid}";
                    report.Things++;
                }
                continue;
            }
            // "KitPiece:Item:Container:12:0"-like keys and JSON settings (conditions): any Category + ItemId pair inside
            if (v.Contains("\"Category\"") && (v.StartsWith("{") || v.StartsWith("[")))
            {
                try
                {
                    var node = JsonNode.Parse(v);
                    if (node is not null && FixJson(node, map, report)) p[key] = node.ToJsonString();
                }
                catch { }
            }
        }
    }

    private static bool FixJson(JsonNode node, Dictionary<(ReferencedItemCategory, int), int> map, Report report)
    {
        bool changed = false;
        if (node is JsonObject o)
        {
            if (o["Category"] is JsonValue cv && o["ItemId"] is JsonValue iv && iv.TryGetValue(out int iid))
            {
                ReferencedItemCategory? c = cv.TryGetValue(out int ci) ? (ReferencedItemCategory)ci : cv.TryGetValue(out string? cs) && Enum.TryParse<ReferencedItemCategory>(cs, out var pc) ? pc : null;
                if (c is { } cc && OldKind(cc) && map.TryGetValue((cc, iid), out int nid))
                {
                    o["Category"] = cv.TryGetValue(out int _) ? (int)ReferencedItemCategory.Object : nameof(ReferencedItemCategory.Object);
                    o["ItemId"] = nid;
                    report.References++;
                    changed = true;
                }
            }
            foreach (var kv in o.ToList()) if (kv.Value is not null && FixJson(kv.Value, map, report)) changed = true;
        }
        else if (node is JsonArray a) foreach (var item in a) if (item is not null && FixJson(item, map, report)) changed = true;
        return changed;
    }

    /// <summary>Anything still of the old kind (the check).</summary>
    private static void Check(object? node, List<string> left, HashSet<object> seen, string where)
    {
        if (node is null || node is string || node.GetType().IsPrimitive || node.GetType().IsEnum || !seen.Add(node)) return;
        if (node is KitPiece kp && kp.Kind != KitPieceKind.Object) left.Add($"{where}: a kit piece ({kp.Kind} #{kp.Id})");
        if (node is EventCommand cmd)
            foreach (var (k, v) in cmd.Parameters)
                if (k.StartsWith("Category") && Enum.TryParse<ReferencedItemCategory>(v, out var c) && OldKind(c) && cmd.Get("ItemId" + k["Category".Length..]) is { Length: > 0 } id && id != "-1") left.Add($"{where}: {cmd.Type} ({v} #{id})");
                else if (v.StartsWith("Item:Container:") || v.StartsWith("Item:Book:")) left.Add($"{where}: {cmd.Type} ({v})");
        var type = node.GetType();
        var cat = type.GetProperty("Category");
        var iid = type.GetProperty("ItemId");
        if (cat?.PropertyType == typeof(ReferencedItemCategory) && iid?.PropertyType == typeof(int) && cat.GetValue(node) is ReferencedItemCategory k2 && OldKind(k2) && iid.GetValue(node) is int n && n >= 0)
            left.Add($"{where}: {type.Name} ({k2} #{n})");
        if (node is IEnumerable list && node is not IDictionary && node is not Dictionary<string, string>) { foreach (var item in list) Check(item, left, seen, where); return; }
        if (type.Namespace is null || !type.Namespace.StartsWith("SandcastleRpgMaker")) return;
        foreach (var p in type.GetProperties(BindingFlags.Public | BindingFlags.Instance))
        {
            if (p.GetIndexParameters().Length > 0 || !p.CanRead || p.PropertyType.IsPrimitive || p.PropertyType == typeof(string) || p.PropertyType.IsEnum) continue;
            object? v;
            try { v = p.GetValue(node); } catch { continue; }
            Check(v, left, seen, where);
        }
    }
}
