using System.Text.Json;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// An Object Kit in play (the user's design, issues.odt 2026-12-21). A Custom object on the map stays as itself - its "anchor",
/// never drawn and never in anyone's way - and its pieces are put on the map as real objects, books and containers, its events
/// and spawn points as the map's own, all marked with the anchor's InstanceId (KitBodyId): one body.
///  - Build: every Custom object on a map as the game starts (BuildInto), and one put down again (Expand) - each piece exactly
///    where it was glued: the layout's picture corner (Box) lies where the Map Editor drew the copy, each piece at the corner plus
///    (its place - the corner), turned into the map's cell, 8-pixel offset and pixel rest (FineX/FineY) by the same rule the Map
///    Editor draws with (a picture centred on its cell and standing on its bottom edge).
///  - Collapse: the body taken off the map (picked up, moved, destroyed): every part removed, and the pieces' states (open,
///    locked, lit, hit points, contents) kept in the anchor's KitStateRuntime, so it is built again as it was.
///  - An Object Kit inside another is part of the same body: its pieces are the outer one's.
/// </summary>
public static class ObjectKitBuilder
{
    /// <summary>The 8-pixel world unit placements are counted in (the editor's SpriteSizing.BaseUnit).</summary>
    private const int Unit = 8;

    /// <summary>What the game knows of pictures: an Object Kit's layout picture (its corner in the kit's pixels, its size) and a piece's picture size - both as the Map Editor draws them.</summary>
    public sealed class Sizes
    {
        public required Func<WorldObject, SpriteDirection, (int L, int T, int W, int H)> Box { get; init; }
        public required Func<KitPiece, (int W, int H)> Piece { get; init; }
        public int TileWidth { get; init; } = 32;
        public int TileHeight { get; init; } = 32;
        /// <summary>Pixels a lift raises a picture (up and left): 4 in Ultima 7 and 8, 0 in Ultima 6.</summary>
        public int LiftPixels { get; init; } = 4;
    }

    /// <summary>One piece's state while its body is carried.</summary>
    public sealed class PieceState
    {
        public int Index { get; set; }
        public bool? Open { get; set; }
        public bool? Locked { get; set; }
        public bool? MagicLocked { get; set; }
        public bool? Lit { get; set; }
        public int Hits { get; set; } = -1;
        public int Frame { get; set; }
        public List<InventoryItemInstance>? Contents { get; set; }
    }

    public static bool IsKit(ObjectInstance o, ObjectDatabase objects) =>
        objects.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { Type: ObjectType.Custom, Kit: not null };

    /// <summary>Every Custom object lying on the map: its body built (game start).</summary>
    public static void BuildInto(MapData map, ObjectDatabase objects, Sizes sizes)
    {
        foreach (var anchor in map.Objects.Where(o => o.ContainerInstanceId < 0 && o.KitBodyId == 0 && IsKit(o, objects)).ToList())
            Expand(map, anchor, objects, sizes);
    }

    /// <summary>Is this one of the map's Object Kit bodies' pieces, books, containers?</summary>
    /// <summary>A kit's pieces as Thing keys (b905): "KitPiece:Object:71:0" - the first object 71 of the copy, wherever it stands.
    /// Every look (facing) and kits inside counted; each different piece once per how many there are at most.</summary>
    public static List<(string Key, KitPieceKind Kind, int Id, int Nth)> PieceKeys(WorldObject kit, ObjectDatabase objects)
    {
        var most = new Dictionary<(KitPieceKind, int), int>();
        if (kit.Kit is null) return new();
        foreach (var look in kit.Kit.Looks.Values)
        {
            var count = new Dictionary<(KitPieceKind, int), int>();
            void Walk(ObjectKitLook l, int depth)
            {
                foreach (var p in l.Pieces)
                {
                    if (p.Kind == KitPieceKind.Object && depth < 8 && objects.Objects.FirstOrDefault(d => d.Id == p.Id) is { Type: ObjectType.Custom, Kit: { } inner }) { Walk(inner.LookFor(p.Facing), depth + 1); continue; }
                    count[(p.Kind, p.Id)] = count.GetValueOrDefault((p.Kind, p.Id)) + 1;
                }
            }
            Walk(look, 0);
            foreach (var (k, n) in count) most[k] = Math.Max(most.GetValueOrDefault(k), n);
        }
        var list = new List<(string, KitPieceKind, int, int)>();
        foreach (var ((kind, id), n) in most.OrderBy(m => m.Key.Item1).ThenBy(m => m.Key.Item2))
            for (int i = 0; i < n; i++) list.Add(($"KitPiece:{kind}:{id}:{i}", kind, id, i));
        return list;
    }

    /// <summary>"KitPiece:Object:71:0" in the copy whose body is bodyId: that piece of it (the nth of that kind, in the order glued), or null.</summary>
    public static object? FindPiece(MapData map, int bodyId, string key)
    {
        var parts = key.Split(':');
        if (bodyId == 0 || parts.Length != 4 || parts[0] != "KitPiece" || !Enum.TryParse<KitPieceKind>(parts[1], out var kind) || !int.TryParse(parts[2], out int id) || !int.TryParse(parts[3], out int nth)) return null;
        IEnumerable<(object Thing, int Index)> pieces = kind == KitPieceKind.Object
            ? map.Objects.Where(o => o.KitBodyId == bodyId && o.ObjectId == id).Select(o => ((object)o, o.KitIndex))
            : map.Items.Where(i => i.KitBodyId == bodyId && i.ItemId == id && i.Category == (kind == KitPieceKind.Book ? ReferencedItemCategory.Book : ReferencedItemCategory.Container)).Select(i => ((object)i, i.KitIndex));
        return pieces.OrderBy(p => p.Index).Skip(nth).Select(p => p.Thing).FirstOrDefault();
    }

    public static int BodyOf(object thing) => thing switch { ObjectInstance o => o.KitBodyId, PlacedItemInstance i => i.KitBodyId, _ => 0 };

    /// <summary>The body taken off the map to be carried or moved: its anchor back among the map's objects (the game then lifts it as one thing), its parts gone.</summary>
    public static ObjectInstance? Lift(MapData map, int bodyId)
    {
        if (map.KitAnchors.FirstOrDefault(a => a.InstanceId == bodyId) is not { } anchor) return null;
        Collapse(map, anchor);
        map.KitAnchors.Remove(anchor);
        map.Objects.Add(anchor);
        return anchor;
    }

    /// <summary>The body of the Custom object on the map, built round it (its KitStateRuntime, if it was carried, gives its pieces' states back).</summary>
    public static void Expand(MapData map, ObjectInstance anchor, ObjectDatabase objects, Sizes sizes)
    {
        if (objects.Objects.FirstOrDefault(d => d.Id == anchor.ObjectId) is not { Type: ObjectType.Custom, Kit: not null } kit) return;
        if (anchor.InstanceId == 0) anchor.InstanceId = NextInstanceId(map);
        Remove(map, anchor.InstanceId); // (never two bodies)
        map.Objects.Remove(anchor); // the anchor kept apart: never drawn, never in the way
        if (!map.KitAnchors.Contains(anchor)) map.KitAnchors.Add(anchor);
        var states = anchor.KitStateRuntime is { Length: > 0 } json ? JsonSerializer.Deserialize<List<PieceState>>(json) ?? new() : new();
        anchor.KitStateRuntime = null;
        var (bl, bt, bw, bh) = sizes.Box(kit, anchor.Facing);
        // Where the Map Editor draws the copy's picture: centred on its cell, standing on its bottom edge, raised by its lift.
        int tw = sizes.TileWidth, th = sizes.TileHeight;
        int raised = anchor.Z - MapFloors.BaseLift(MapFloors.FloorOfLift(anchor.Z));
        double left = anchor.X * tw + (tw - bw) / 2.0 + anchor.OffsetX * Unit + anchor.FineX - raised * sizes.LiftPixels;
        double top = (anchor.Y + 1) * th - bh + anchor.OffsetY * Unit + anchor.FineY - raised * sizes.LiftPixels;
        int index = 0;
        Place(map, kit, anchor, anchor.Facing, left - bl, top - bt, 0, objects, sizes, states, ref index, 0);
    }

    private static void Place(MapData map, WorldObject kit, ObjectInstance anchor, SpriteDirection facing, double ox, double oy, int lift, ObjectDatabase objects, Sizes sizes,
        List<PieceState> states, ref int index, int depth)
    {
        if (kit.Kit is null || depth > 8) return;
        var look = kit.Kit.LookFor(facing);
        int tw = sizes.TileWidth, th = sizes.TileHeight;
        int floor = MapFloors.FloorOfLift(anchor.Z);
        foreach (var t in look.Tiles) // its floor tiles: where they were painted, under everything
            map.KitTiles.Add(new KitTilePlaced { BodyId = anchor.InstanceId, Tile = t.Tile, X = (int)Math.Round(ox + t.X), Y = (int)Math.Round(oy + t.Y), Floor = floor });
        foreach (var p in look.Pieces)
        {
            int z = anchor.Z + lift + p.Lift;
            if (p.Kind == KitPieceKind.Object && objects.Objects.FirstOrDefault(d => d.Id == p.Id) is { Type: ObjectType.Custom } inner)
            {
                // an Object Kit inside: its pieces are this body's, its corner where it was glued
                Place(map, inner, anchor, p.Facing, ox + p.X - p.Lift * sizes.LiftPixels, oy + p.Y - p.Lift * sizes.LiftPixels, lift + p.Lift, objects, sizes, states, ref index, depth + 1);
                continue;
            }
            var (w, h) = sizes.Piece(p);
            // its picture's corner on the map (its lift is drawn by the game from Z: take it out of the corner first)
            double px = ox + p.X - p.Lift * sizes.LiftPixels, py = oy + p.Y - p.Lift * sizes.LiftPixels; // (as the layout draws it: raised up and left)
            int r = z - MapFloors.BaseLift(MapFloors.FloorOfLift(z));
            double gx = px + r * sizes.LiftPixels - (tw - w) / 2.0, gy = py + r * sizes.LiftPixels + h - th;
            int cx = (int)Math.Floor(gx / tw), cy = (int)Math.Floor(gy / th);
            int restX = (int)Math.Round(gx - cx * tw), restY = (int)Math.Round(gy - cy * th);
            int at = index;
            var state = states.FirstOrDefault(s => s.Index == at);
            if (p.Kind == KitPieceKind.Object)
            {
                var o = new ObjectInstance
                {
                    ObjectId = p.Id, X = cx, Y = cy, Z = z, OffsetX = restX / Unit, OffsetY = restY / Unit,
                    FineX = restX % Unit, FineY = restY % Unit, Facing = p.Facing, StaysPut = true,
                    StartsOpen = p.StartsOpen, StartsLocked = p.StartsLocked, StartsLit = p.StartsLit,
                    KitBodyId = anchor.InstanceId, KitIndex = index, InstanceId = NextInstanceId(map)
                };
                if (state is not null) { o.IsOpenRuntime = state.Open; o.IsLockedRuntime = state.Locked; o.IsLitRuntime = state.Lit; o.HitPointsRuntime = state.Hits; o.FrameRuntime = state.Frame; }
                map.Objects.Add(o);
            }
            else
            {
                var item = new PlacedItemInstance
                {
                    Category = p.Kind == KitPieceKind.Book ? ReferencedItemCategory.Book : ReferencedItemCategory.Container, ItemId = p.Id,
                    X = cx, Y = cy, Z = z, OffsetX = restX / Unit, OffsetY = restY / Unit,
                    FineX = restX % Unit, FineY = restY % Unit, StaysPut = true,
                    KitBodyId = anchor.InstanceId, KitIndex = index, InstanceId = NextInstanceId(map)
                };
                if (p.StartsLocked is { } locked) item.IsLockedRuntime = locked;
                if (p.StartsOpen is { } open) item.IsOpenRuntime = open;
                if (state is not null)
                {
                    item.IsOpenRuntime = state.Open; item.IsLockedRuntime = state.Locked; item.IsMagicLockedRuntime = state.MagicLocked;
                    if (state.Contents is not null) { item.Contents = state.Contents; item.OwnContents = state.Contents; }
                }
                map.Items.Add(item);
            }
            index++;
        }
        // its events and spawn points: on the cell under where they were put, the copy's own (GameEvent.KitBodyId: its variables too)
        foreach (var e in look.Events)
        {
            var copy = JsonSerializer.Deserialize<GameEvent>(JsonSerializer.Serialize(e.Event))!;
            copy.Id = map.Events.Count == 0 ? 1 : map.Events.Max(x => x.Id) + 1;
            copy.X = (int)Math.Floor((ox + e.X + tw / 2.0) / tw);
            copy.Y = (int)Math.Floor((oy + e.Y + th / 2.0) / th);
            copy.Floor = floor;
            copy.KitBodyId = anchor.InstanceId;
            map.Events.Add(copy);
        }
        foreach (var s in look.Spawns)
        {
            var copy = JsonSerializer.Deserialize<SpawnPoint>(JsonSerializer.Serialize(s.Spawn))!;
            copy.Id = map.SpawnPoints.Count == 0 ? 1 : map.SpawnPoints.Max(x => x.Id) + 1;
            copy.X = (int)Math.Floor((ox + s.X + tw / 2.0) / tw);
            copy.Y = (int)Math.Floor((oy + s.Y + th / 2.0) / th);
            copy.Floor = floor;
            copy.KitBodyId = anchor.InstanceId;
            map.SpawnPoints.Add(copy);
        }
    }

    /// <summary>The body taken off the map: its parts removed, their states kept in the anchor (built again as they were).</summary>
    public static void Collapse(MapData map, ObjectInstance anchor)
    {
        var states = new List<PieceState>();
        foreach (var o in map.Objects.Where(o => o.KitBodyId == anchor.InstanceId))
            states.Add(new PieceState { Index = o.KitIndex, Open = o.IsOpenRuntime, Locked = o.IsLockedRuntime, Lit = o.IsLitRuntime, Hits = o.HitPointsRuntime, Frame = o.FrameRuntime });
        foreach (var i in map.Items.Where(i => i.KitBodyId == anchor.InstanceId))
            states.Add(new PieceState { Index = i.KitIndex, Open = i.IsOpenRuntime, Locked = i.IsLockedRuntime, MagicLocked = i.IsMagicLockedRuntime, Contents = i.Contents.Count > 0 ? i.Contents : i.OwnContents });
        anchor.KitStateRuntime = states.Count == 0 ? null : JsonSerializer.Serialize(states);
        Remove(map, anchor.InstanceId);
    }

    /// <summary>Every part of the body off the map (nothing kept).</summary>
    public static void Remove(MapData map, int bodyId)
    {
        if (bodyId == 0) return;
        map.Objects.RemoveAll(o => o.KitBodyId == bodyId);
        map.Items.RemoveAll(i => i.KitBodyId == bodyId);
        map.Events.RemoveAll(e => e.KitBodyId == bodyId);
        map.SpawnPoints.RemoveAll(s => s.KitBodyId == bodyId);
        map.KitTiles.RemoveAll(t => t.BodyId == bodyId);
    }

    /// <summary>The Custom object a piece is part of (or the thing itself when it is none).</summary>
    public static ObjectInstance? AnchorOf(MapData map, int kitBodyId) =>
        kitBodyId == 0 ? null : map.KitAnchors.FirstOrDefault(o => o.InstanceId == kitBodyId);

    /// <summary>Destroyed: every container of the body spills its contents where it stood (then the body is removed - the caller runs its On Destroy event).</summary>
    public static List<(InventoryItemInstance Item, int X, int Y, int Z)> Spill(MapData map, int bodyId)
    {
        var spilled = new List<(InventoryItemInstance, int, int, int)>();
        foreach (var box in map.Items.Where(i => i.KitBodyId == bodyId))
            foreach (var item in box.Contents.Count > 0 ? box.Contents : box.OwnContents ?? new())
                spilled.Add((item, box.X, box.Y, box.Z));
        return spilled;
    }

    /// <summary>The whole body's numbers: its own plus every piece's (an Object Kit piece with all of its own) - South's layout.</summary>
    public static (double Weight, int Hits, int Defense, int Pieces) Totals(WorldObject kit, ObjectDatabase objects, BookDatabase? books, ContainerDatabase? containers, int depth = 0)
    {
        double w = kit.Weight; int h = kit.HitPoints, d = kit.Defense, n = 0;
        if (kit.Kit is null || depth > 16) return (w, h, d, n);
        foreach (var p in kit.Kit.LookFor(SpriteDirection.South).Pieces)
        {
            n++;
            switch (p.Kind)
            {
                case KitPieceKind.Object when objects.Objects.FirstOrDefault(o => o.Id == p.Id) is { } obj:
                    if (obj.Type == ObjectType.Custom) { var (iw, ih, id, inn) = Totals(obj, objects, books, containers, depth + 1); w += iw; h += ih; d += id; n += inn; }
                    else { w += obj.Weight; h += obj.HitPoints; d += obj.Defense; }
                    break;
                case KitPieceKind.Book when books?.Books.FirstOrDefault(b => b.Id == p.Id) is { } book: w += book.Weight; break;
                case KitPieceKind.Container when containers?.Containers.FirstOrDefault(c => c.Id == p.Id) is { } box: w += box.Weight; break;
            }
        }
        return (w, h, d, n);
    }

    private static int NextInstanceId(MapData map)
    {
        int max = 0;
        foreach (var o in map.Objects) max = Math.Max(max, o.InstanceId);
        foreach (var o in map.KitAnchors) max = Math.Max(max, o.InstanceId);
        foreach (var i in map.Items) max = Math.Max(max, i.InstanceId);
        return max + 1;
    }
}
