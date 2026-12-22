using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Object Kits in play (the user's design, issues.odt 2026-12-21 - Engine/ObjectKitBuilder.cs does the building):
///  - as the game starts every Custom object on the map becomes its body: its pieces, books and containers on the map (each
///    exactly where it was glued: FineX / FineY on top of its place), its events and spawn points the map's own;
///  - a piece grabbed lifts the whole body as one thing (its own Too Heavy - IsPortable - decides; its weight is the whole
///    body's): the parts go, the Custom object itself is what is dragged, carried, put in a pack - and wherever it is put down
///    again its body is built round it as it was (open, locked, lit, contents);
///  - a blow on any piece is a blow on the body (its hit points and defense the whole body's); broken, every container of it
///    spills, the body goes, and its own By Destroy event runs;
///  - its events run with the copy's own variables (ScriptScope) - TryFireEventPages.
/// </summary>
public partial class GameTestWindow
{
    private ObjectKitBuilder.Sizes? _kitSizes;
    /// <summary>The Move verb at work (Ultima 6's push - a pick-up and a put-down): the object's own By Pushed / Moved fires, not Picked Up / Put Down.</summary>
    private bool _pushingObject;
    private ObjectKitBuilder.Sizes KitSizes => _kitSizes ??= ObjectKitSizes.For(_objects, _sprites, _books, _containers, _tilesetBitmap, _tileWidth, _tileHeight);

    /// <summary>Game start (before the pictures are made): every Object Kit's body on the map; the Variable Editor's names stay global inside them.</summary>
    private void BuildKitBodies()
    {
        ObjectKitBuilder.BuildInto(_map, _objects, KitSizes);
        var globals = new HashSet<string>(_variables.Variables.Select(v => v.Name), StringComparer.OrdinalIgnoreCase);
        ScriptScope.IsGlobal = globals.Contains;
    }

    /// <summary>A piece's exact pixel rest past its place (an Object Kit's pieces sit where they were glued).</summary>
    private static void ApplyKitFine(UIElement visual, int fineX, int fineY)
    {
        if (fineX != 0) Canvas.SetLeft(visual, Canvas.GetLeft(visual) + fineX);
        if (fineY != 0) Canvas.SetTop(visual, Canvas.GetTop(visual) + fineY);
    }

    /// <summary>The scope a map event's commands run in: an Object Kit copy's own (null: the game's).</summary>
    private static string? KitScopeOf(object owner) => owner is GameEvent { KitBodyId: > 0 } e ? $"kit{e.KitBodyId}" : null;

    /// <summary>A piece grabbed: the whole body lifted as one thing - the Custom object, back on the map with its own picture where the body was (null: refused).</summary>
    private ObjectInstance? LiftKitBody(object piece)
    {
        int body = ObjectKitBuilder.BodyOf(piece);
        if (ObjectKitBuilder.AnchorOf(_map, body) is not { } anchor) return null;
        if (ObjectDef(anchor.ObjectId) is { IsPortable: false } def) { Refuse(MousePointerKind.TooHeavy, $"\"{def.Name}\" is too heavy to move."); return null; }
        RemoveKitVisuals(body);
        ObjectKitBuilder.Lift(_map, body);
        _map.Objects.Remove(anchor);
        AddMapEntity(null, anchor);
        if (_objectVisuals.GetValueOrDefault(anchor) is FrameworkElement visual) ApplyZToVisual(visual, anchor.X, anchor.Y, anchor.Z, anchor.OffsetX, anchor.OffsetY);
        return anchor;
    }

    private readonly Dictionary<int, List<UIElement>> _kitTileVisuals = new();

    /// <summary>The body's floor tiles: just over the ground, under everything standing there.</summary>
    private void AddKitTiles(int body)
    {
        if (_tilesetBitmap is null || _tileWidth <= 0 || _tileHeight <= 0) return;
        var list = new List<UIElement>();
        int cols = Math.Max(1, _tilesetBitmap.PixelWidth / _tileWidth);
        foreach (var t in _map.KitTiles.Where(t => t.BodyId == body))
        {
            int col = t.Tile % cols, row = t.Tile / cols;
            if (t.Tile < 0 || (row + 1) * _tileHeight > _tilesetBitmap.PixelHeight) continue;
            var image = new Image { Source = new CroppedBitmap(_tilesetBitmap, new Int32Rect(col * _tileWidth, row * _tileHeight, _tileWidth, _tileHeight)), Width = _tileWidth, Height = _tileHeight, IsHitTestVisible = false };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            Canvas.SetLeft(image, t.X); Canvas.SetTop(image, t.Y);
            Panel.SetZIndex(image, 1);
            GameCanvas.Children.Add(image);
            list.Add(image);
        }
        _kitTileVisuals[body] = list;
    }

    /// <summary>Every body's floor tiles (the game's first pictures).</summary>
    private void AddAllKitTiles() { foreach (var anchor in _map.KitAnchors) AddKitTiles(anchor.InstanceId); }

    private void RemoveKitVisuals(int body)
    {
        if (_kitTileVisuals.Remove(body, out var tiles)) foreach (var t in tiles) GameCanvas.Children.Remove(t);
        foreach (var o in _map.Objects.Where(o => o.KitBodyId == body).ToList())
            if (_objectVisuals.Remove(o, out var gone)) { UnregisterWorldAnimator(gone); GameCanvas.Children.Remove(gone); }
        foreach (var i in _map.Items.Where(i => i.KitBodyId == body).ToList())
            if (_itemVisuals.Remove(i, out var gone)) GameCanvas.Children.Remove(gone);
    }

    /// <summary>Every Object Kit lying on the map without its body (put down, dropped, a drag let go): its body built round it again.</summary>
    private void BuildLooseKits()
    {
        foreach (var o in _map.Objects.Where(o => o.ContainerInstanceId < 0 && o.KitBodyId == 0 && ObjectKitBuilder.IsKit(o, _objects)).ToList())
        {
            if (_objectVisuals.Remove(o, out var gone)) { UnregisterWorldAnimator(gone); GameCanvas.Children.Remove(gone); }
            ObjectKitBuilder.Expand(_map, o, _objects, KitSizes);
            AddKitVisuals(o.InstanceId);
        }
    }

    private void AddKitVisuals(int body)
    {
        AddKitTiles(body);
        foreach (var piece in _map.Objects.Where(o => o.KitBodyId == body).ToList())
        {
            _map.Objects.Remove(piece);
            AddMapEntity(null, piece);
            if (_objectVisuals.GetValueOrDefault(piece) is FrameworkElement v) { ApplyZToVisual(v, piece.X, piece.Y, piece.Z, piece.OffsetX, piece.OffsetY); ApplyKitFine(v, piece.FineX, piece.FineY); }
        }
        foreach (var item in _map.Items.Where(i => i.KitBodyId == body).ToList())
        {
            _map.Items.Remove(item);
            AddMapEntity(item, null);
            if (_itemVisuals.GetValueOrDefault(item) is FrameworkElement v)
            {
                PositionQuantizedVisual(v, item.X, item.Y, (int)v.Width, (int)v.Height, item.OffsetX, item.OffsetY);
                Panel.SetZIndex(v, ComputeDepthZIndex(item.X + 0.5, item.Y + 0.5, item.Z));
                ApplyKitFine(v, item.FineX, item.FineY);
            }
        }
    }

    /// <summary>A blow on a piece is a blow on the whole body: its hit points and defense are the body's (its own plus every piece's).</summary>
    private void StrikeKitBody(ObjectInstance piece, int damage, MapCharacter? attacker, bool byPlayer)
    {
        if (ObjectKitBuilder.AnchorOf(_map, piece.KitBodyId) is not { } anchor || ObjectDef(anchor.ObjectId) is not { } kit) return;
        var visual = VisualOf(piece);
        var (_, hits, defense, _) = ObjectKitBuilder.Totals(kit, _objects, _books, _containers);
        if (kit.CannotBeDestroyed || hits <= 0) { ShowFloatingTextOver(visual, "no effect"); return; }
        if (defense > 0) damage -= 1 + Rng.Next(defense);
        if (damage <= 0) { ShowFloatingTextOver(visual, "no damage"); return; }
        if (anchor.HitPointsRuntime < 0) anchor.HitPointsRuntime = hits;
        anchor.HitPointsRuntime -= damage;
        if (ShowHitNumbers) ShowFloatingTextOver(visual, $"-{damage}");
        if (anchor.HitPointsRuntime > 0) return;
        _playerTargetThing = null;
        BreakKitBody(anchor, kit);
    }

    /// <summary>Broken: every container of the body spills where it stood, the body goes, and its own By Destroy event decides the rest.</summary>
    private void BreakKitBody(ObjectInstance anchor, WorldObject kit)
    {
        var spilled = ObjectKitBuilder.Spill(_map, anchor.InstanceId);
        RemoveKitVisuals(anchor.InstanceId);
        ObjectKitBuilder.Remove(_map, anchor.InstanceId);
        _map.KitAnchors.Remove(anchor);
        foreach (var (item, x, y, z) in spilled)
        {
            var entity = CreateMapEntityFor(item);
            if (entity is ObjectInstance o) { o.X = x; o.Y = y; o.Z = z; AddMapEntity(null, o); if (_objectVisuals.GetValueOrDefault(o) is FrameworkElement v) ApplyZToVisual(v, x, y, z, 0, 0); }
            else if (entity is PlacedItemInstance p) { p.X = x; p.Y = y; p.Z = z; AddMapEntity(p, null); if (_itemVisuals.GetValueOrDefault(p) is FrameworkElement v) PositionQuantizedVisual(v, x, y, (int)v.Width, (int)v.Height, 0, 0); }
        }
        FireObjectEvent(anchor, kit, BookTriggerConditionBased.ByDestroyItem);
        RefreshAfterMove();
    }
}
