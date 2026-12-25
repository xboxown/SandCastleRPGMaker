using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Map Editor's tiles, drawn 16 x 16 cells to a picture (as Game Test's ground chunks) instead of a picture
/// per cell: a 300 x 500 map is 600 pictures, not 150 000 - built in moments, light on memory, and nothing for
/// WPF to walk each frame. Painting a cell redraws its chunk. Animated tiles keep a picture of their own (their
/// animation plays in it) over the chunk.
/// </summary>
public partial class MainWindow
{
    private const int EditorChunkCells = 16;
    private readonly Dictionary<(int X, int Y), Image> _tileChunks = new();
    private readonly HashSet<(int X, int Y)> _dirtyChunks = new();
    private bool _deferChunks;

    /// <summary>A cell's tile changed: an animated tile gets its own picture; the chunk is drawn again (or, while the whole map is built, once at the end).</summary>
    private void PaintCellVisual(int x, int y, int tileIndex)
    {
        if (_tilesetBitmap is null || _tileset is null) return;
        RemoveAnimatedCell(x, y);
        var animationSprite = tileIndex >= 0 ? LinkedAnimationOfMapTile(tileIndex) : null; // its own sheet's tile animation
        if (animationSprite is { Frames.Count: > 0 })
        {
            // (issues.odt 2026-12-25: a 256 x 256 map's water took minutes to build, close and undo - a picture and an animator for
            // every animated square. Now only the squares on the screen have them, made and dropped as the view moves - b1072.)
            _animatedCells[(x, y)] = animationSprite;
            HookAnimatedCellsView();
            if (!_deferChunks && CellInView(x, y)) MaterializeAnimatedCell(x, y);
        }
        MarkChunk(x, y);
    }

    /// <summary>Every animated square of the picked floor (its animation) - only those on the screen have a picture.</summary>
    private readonly Dictionary<(int X, int Y), SpriteEntry> _animatedCells = new();

    /// <summary>An animated square's own picture and animator (it is on the screen).</summary>
    private void MaterializeAnimatedCell(int x, int y)
    {
        if (_tileset is null || _mapCellVisuals.ContainsKey((x, y)) || !_animatedCells.TryGetValue((x, y), out var animationSprite)) return;
        {
            var image = new Image { Width = _tileset.TileWidth, Height = _tileset.TileHeight, IsHitTestVisible = false };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            Canvas.SetLeft(image, x * CellW);
            Canvas.SetTop(image, y * CellH);
            if (IsUltima8) U8ProjectionCanvas.SetPlacement(image, U8Placement.Cell); // its diamond on its cell, as the game draws it
            MapCanvas.Children.Add(image);
            _mapCellVisuals[(x, y)] = image;
            var cellAnimator = new SpriteAnimator(animationSprite, image, _resourceDatabase);
            _mapCellAnimators[(x, y)] = cellAnimator;
            // Ultima 6 / 5: the overlay's tile over the moving ground (issues.odt 2026-12-08: the sea under its shore stood still) - the
            // chunk draws the overlay under this picture, so the square's own overlay goes over it.
            if (_currentFloor <= 1 && _map?.OverlayLayer() is { } over && over.GetTile(x, y, _map.Width) is int o and >= 0 && TileSource(o) is { } top)
            {
                var overImage = new Image { Source = top, Width = _tileset.TileWidth, Height = _tileset.TileHeight, IsHitTestVisible = false };
                RenderOptions.SetBitmapScalingMode(overImage, BitmapScalingMode.NearestNeighbor);
                Canvas.SetLeft(overImage, x * CellW);
                Canvas.SetTop(overImage, y * CellH);
                MapCanvas.Children.Add(overImage);
                _mapCellOverlays[(x, y)] = overImage;
            }
        }
    }

    private readonly Dictionary<(int X, int Y), Image> _mapCellOverlays = new();

    // Only the animated squares on the screen move (issues.odt 2026-12-10: a map with 3366 moving water squares kept the editor at
    // 70% of a processor drawing them all, off the screen too - typing in every window lagged, the caret jumping). Scrolled or
    // zoomed: those coming into view move on, those leaving stop on their frame.
    private bool _animatedViewHooked;
    private void HookAnimatedCellsView()
    {
        if (_animatedViewHooked) return;
        _animatedViewHooked = true;
        MapScrollViewer.ScrollChanged += (_, _) => UpdateAnimatedCellsInView();
    }

    /// <summary>The cell is on the screen (or near it): its animation plays. Before the view is laid out, and in Ultima 8's diamonds: always.</summary>
    private bool CellInView(int x, int y)
    {
        if (IsUltima8 || MapScrollViewer.ViewportWidth <= 0 || MapScrollViewer.ViewportHeight <= 0) return true;
        double cw = CellW * ZoomScale, ch = CellH * ZoomScale;
        if (cw <= 0 || ch <= 0) return true;
        int left = (int)Math.Floor(MapScrollViewer.HorizontalOffset / cw) - 2, top = (int)Math.Floor(MapScrollViewer.VerticalOffset / ch) - 2;
        int right = (int)Math.Ceiling((MapScrollViewer.HorizontalOffset + MapScrollViewer.ViewportWidth) / cw) + 2;
        int bottom = (int)Math.Ceiling((MapScrollViewer.VerticalOffset + MapScrollViewer.ViewportHeight) / ch) + 2;
        return x >= left && x <= right && y >= top && y <= bottom;
    }

    /// <summary>The view moved (scrolled, zoomed, laid out): the animated squares leaving it dropped, those coming in made.</summary>
    private void UpdateAnimatedCellsInView()
    {
        if (_map is null) return;
        foreach (var key in _mapCellVisuals.Keys.Where(k => !CellInView(k.x, k.y)).ToList()) DropAnimatedPicture(key.x, key.y);
        if (IsUltima8 || MapScrollViewer.ViewportWidth <= 0 || MapScrollViewer.ViewportHeight <= 0)
        {
            if (IsUltima8) foreach (var key in _animatedCells.Keys.ToList()) MaterializeAnimatedCell(key.X, key.Y); // (the diamonds: all)
            return;
        }
        double cw = CellW * ZoomScale, ch = CellH * ZoomScale;
        if (cw <= 0 || ch <= 0) return;
        int left = Math.Max(0, (int)Math.Floor(MapScrollViewer.HorizontalOffset / cw) - 2), top = Math.Max(0, (int)Math.Floor(MapScrollViewer.VerticalOffset / ch) - 2);
        int right = Math.Min(_map.Width - 1, (int)Math.Ceiling((MapScrollViewer.HorizontalOffset + MapScrollViewer.ViewportWidth) / cw) + 2);
        int bottom = Math.Min(_map.Height - 1, (int)Math.Ceiling((MapScrollViewer.VerticalOffset + MapScrollViewer.ViewportHeight) / ch) + 2);
        if ((long)(right - left + 1) * (bottom - top + 1) > 40000) return; // (zoomed far out: they stand still, their tile in the chunks)
        for (int y = top; y <= bottom; y++)
            for (int x = left; x <= right; x++)
                if (_animatedCells.ContainsKey((x, y))) MaterializeAnimatedCell(x, y);
    }

    /// <summary>An animated square's picture and animator dropped (it left the screen) - it is still animated.</summary>
    private void DropAnimatedPicture(int x, int y)
    {
        if (_mapCellAnimators.Remove((x, y), out var animator)) animator.Stop();
        if (_mapCellVisuals.Remove((x, y), out var image)) MapCanvas.Children.Remove(image);
        if (_mapCellOverlays.Remove((x, y), out var over)) MapCanvas.Children.Remove(over);
    }

    /// <summary>A square drawn again from what it is now: its ground (moving, if animated) and its overlay over it - after painting
    /// the ground or the overlay, erasing, filling under the overlay.</summary>
    private void RefreshCellVisual(int x, int y)
    {
        if (_map is null) return;
        int ground = _map.LayerForFloor(_currentFloor)?.GetTile(x, y, _map.Width) ?? -1;
        PaintCellVisual(x, y, ground);
    }

    /// <summary>A cell's own animated picture, stopped and taken away.</summary>
    private void RemoveAnimatedCell(int x, int y)
    {
        _animatedCells.Remove((x, y));
        if (_mapCellAnimators.Remove((x, y), out var animator)) animator.Stop();
        if (_mapCellVisuals.Remove((x, y), out var image)) MapCanvas.Children.Remove(image);
        if (_mapCellOverlays.Remove((x, y), out var over)) MapCanvas.Children.Remove(over);
    }

    private void MarkChunk(int x, int y)
    {
        BlockedPixel(x, y); // Show blocked squares (b901)
        var key = (x / EditorChunkCells, y / EditorChunkCells);
        if (_deferChunks) _dirtyChunks.Add(key);
        else RebuildChunk(key);
    }

    /// <summary>While the whole map is built: chunks are drawn once, at the end.</summary>
    private void FlushChunks()
    {
        _deferChunks = false;
        foreach (var key in _dirtyChunks) RebuildChunk(key);
        _dirtyChunks.Clear();
    }

    /// <summary>One chunk of the picked floor drawn again: its static tiles (with their tiles under them on the ground).</summary>
    private void RebuildChunk((int X, int Y) key)
    {
        if (_map is null || _tileset is null) return;
        var picture = _map.LayerForFloor(_currentFloor) is { } layer ? ChunkPicture(layer, key.X, key.Y, skipAnimated: true, withUnder: _currentFloor <= 1) : null;
        if (picture is null)
        {
            if (_tileChunks.Remove(key, out var gone)) MapCanvas.Children.Remove(gone);
            return;
        }
        if (!_tileChunks.TryGetValue(key, out var image))
        {
            image = new Image { IsHitTestVisible = false, Stretch = Stretch.None };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            PlaceChunk(image, key.X, key.Y, 0);
            MapCanvas.Children.Insert(0, image); // under everything else on this floor (the floors below have their own, lower Z)
            _tileChunks[key] = image;
        }
        image.Source = picture;
    }

    /// <summary>
    /// Where a chunk's picture goes, lowered by <paramref name="shift"/> (a floor below). Ultima 7: its square of cells.
    /// Ultima 8: its cells' diamonds are drawn into it already (ChunkPicture), so it's placed on the screen as it is - a
    /// lift's up-left shift is a straight drop in the diamond view.
    /// </summary>
    private void PlaceChunk(Image image, int cx, int cy, double shift)
    {
        if (!IsUltima8)
        {
            Canvas.SetLeft(image, cx * EditorChunkCells * CellW + shift);
            Canvas.SetTop(image, cy * EditorChunkCells * CellH + shift);
            return;
        }
        var (left, top) = DiamondChunkCorner(cx, cy);
        U8ProjectionCanvas.SetPlacement(image, U8Placement.Screen);
        Canvas.SetLeft(image, left + MapCanvas.OriginX);
        Canvas.SetTop(image, top + MapCanvas.OriginY + shift);
    }

    /// <summary>Ultima 8: a chunk's cells as a range, and the top-left of the box round their diamonds (without the canvas's origin).</summary>
    private (double Left, double Top) DiamondChunkCorner(int cx, int cy)
    {
        int c = CellH, x0 = cx * EditorChunkCells, y0 = cy * EditorChunkCells, y1 = Math.Min(y0 + EditorChunkCells, _map!.Height);
        return ((x0 - y1) * c, (x0 + y0) * c / 2.0);
    }

    /// <summary>A layer's chunk as one frozen picture (null when it has no tiles), its size the chunk's full size.</summary>
    private ImageSource? ChunkPicture(MapLayer layer, int cx, int cy, bool skipAnimated, bool withUnder)
    {
        if (_map is null || _tileset is null) return null;
        if (IsUltima8) return DiamondChunkPicture(layer, cx, cy, skipAnimated, withUnder);
        int tw = _tileset.TileWidth, th = _tileset.TileHeight, drawn = 0;
        var group = new DrawingGroup();
        RenderOptions.SetBitmapScalingMode(group, BitmapScalingMode.NearestNeighbor);
        RenderOptions.SetEdgeMode(group, EdgeMode.Aliased); // no seams between tiles
        using (var dc = group.Open())
        {
            dc.DrawRectangle(Brushes.Transparent, null, new Rect(0, 0, EditorChunkCells * tw, EditorChunkCells * th));
            for (int y = 0; y < EditorChunkCells; y++)
                for (int x = 0; x < EditorChunkCells; x++)
                {
                    int mx = cx * EditorChunkCells + x, my = cy * EditorChunkCells + y;
                    if (mx >= _map.Width || my >= _map.Height) continue;
                    if (skipAnimated && false) continue; // (b1072: an animated square's tile is drawn too - its moving picture, while on the screen, covers it)
                    int tile = layer.GetTile(mx, my, _map.Width);
                    if (tile < 0 || TileSource(tile) is not { } source) continue;
                    var at = new Rect(x * tw, y * th, tw, th);
                    if (withUnder && UnderTileOf(tile) is int under && TileSource(under) is { } below) dc.DrawImage(below, at); // its tile under it, through its see-through pixels
                    dc.DrawImage(source, at);
                    drawn++;
                }
            // The overlay over the ground (Ultima 6 / 5: MapData.OverlayLayer) - drawn in the same chunk, over each square's ground.
            if (withUnder && _map.OverlayLayer() is { } over && layer == _map.Layers[0])
                for (int y = 0; y < EditorChunkCells; y++)
                for (int x = 0; x < EditorChunkCells; x++)
                {
                    int mx = cx * EditorChunkCells + x, my = cy * EditorChunkCells + y;
                    if (mx >= _map.Width || my >= _map.Height) continue;
                    int tile = over.GetTile(mx, my, _map.Width);
                    if (tile < 0 || TileSource(tile) is not { } source) continue;
                    dc.DrawImage(source, new Rect(x * tw, y * th, tw, th));
                    drawn++;
                }
        }
        if (drawn == 0) return null;
        group.Freeze();
        var image = new DrawingImage(group);
        image.Freeze();
        return image;
    }

    /// <summary>
    /// Ultima 8: a chunk drawn as the game draws its ground - each cell's tile, a diamond twice as wide as the cell, laid on
    /// that cell's diamond (square map cell c: its diamond 2c wide, c tall), so the tiles interlock with no gaps.
    /// </summary>
    private ImageSource? DiamondChunkPicture(MapLayer layer, int cx, int cy, bool skipAnimated, bool withUnder)
    {
        int c = CellH, drawn = 0;
        int x0 = cx * EditorChunkCells, y0 = cy * EditorChunkCells;
        int x1 = Math.Min(x0 + EditorChunkCells, _map!.Width), y1 = Math.Min(y0 + EditorChunkCells, _map.Height);
        var (left, top) = DiamondChunkCorner(cx, cy);
        var group = new DrawingGroup();
        RenderOptions.SetBitmapScalingMode(group, BitmapScalingMode.NearestNeighbor);
        RenderOptions.SetEdgeMode(group, EdgeMode.Aliased);
        using (var dc = group.Open())
        {
            int span = x1 - x0 + y1 - y0;
            dc.DrawRectangle(Brushes.Transparent, null, new Rect(0, 0, span * c, span * c / 2.0));
            for (int my = y0; my < y1; my++)
                for (int mx = x0; mx < x1; mx++)
                {
                    if (skipAnimated && false) continue; // (b1072: an animated square's tile is drawn too - its moving picture, while on the screen, covers it)
                    int tile = layer.GetTile(mx, my, _map.Width);
                    if (tile < 0 || TileSource(tile) is not { } source) continue;
                    // The cell's north corner on the screen: (x - y, (x + y) / 2) of its top-left; its diamond spans c either side.
                    var at = new Rect((mx - my) * c - c - left, (mx + my) * c / 2.0 - top, 2 * c, c);
                    if (withUnder && UnderTileOf(tile) is int under && TileSource(under) is { } below) dc.DrawImage(below, at);
                    dc.DrawImage(source, at);
                    drawn++;
                }
        }
        if (drawn == 0) return null;
        group.Freeze();
        var image = new DrawingImage(group);
        image.Freeze();
        return image;
    }
}
