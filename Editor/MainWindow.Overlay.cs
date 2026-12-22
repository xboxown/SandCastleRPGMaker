using System.Windows.Media;
using System.Windows;
using System.Windows.Controls;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>Draw > Paint on the overlay (Ultima 6 / 5 - Ultima6tile.txt T4, Q1): the pencil, shapes and eraser paint the map's overlay,
/// tiles lying over the ground's (MapData.OverlayLayer).</summary>
public partial class MainWindow
{
    private MenuItem? _overlayMenuItem;
    private MenuItem? _fillUnderMenuItem, _sameUnderMenuItem;

    /// <summary>The tile a hand-painted square gets (Ultima 6 / 5 - Ultima6tile.txt T6): one of the tile's variants (Tile Properties >
    /// Variants) or itself, picked by the square's place - the same square always the same one, a big field not looking tiled.</summary>
    private int VariantOf(int tile, int x, int y)
    {
        if (tile < 0 || !IsUltima6 || _map is null) return tile;
        var sheet = _map.Tileset.SheetNameOf(tile);
        var props = _tilePropertiesDatabase.ByTileKey.GetValueOrDefault($"{(sheet.Length > 0 ? sheet : _tilesetSpriteNameForVariants)}:{TileSheets.Local(tile)}");
        if (props is not { Variants.Count: > 0 }) return tile;
        int slot = TileSheets.Slot(tile);
        var all = props.Variants.Select(v => TileSheets.Make(slot, v)).Prepend(tile).ToList();
        uint h = (uint)(x * 73856093 ^ y * 19349663);
        return all[(int)(h % (uint)all.Count)];
    }

    private string _tilesetSpriteNameForVariants => _map?.Tileset.TilesetSpriteName ?? "";

    /// <summary>issues.odt 2026-12-08: an overlay tile over empty ground showed black through its see-through pixels (a shore's corner
    /// beside water). Each overlay square in the box with no ground under it gets a ground: the kit's "ground round it" if it has
    /// one, else the ground most of its neighbours have (the water beside the shore) - again and again until no more can be
    /// filled, so a long shore over nothing fills from its ends. One step back (Undo) takes it away.</summary>
    /// <param name="replace">issues.odt 2026-12-08 (the sea animates, the water under its shore doesn't): every overlay square's ground
    /// made the same as beside it, not only the empty ones - the animated sea's own tile under its shore.</param>
    private int FillGroundUnderOverlay(int x0, int y0, int x1, int y1, int groundTile = -1, bool replace = false)
    {
        if (_map is null || !IsUltima6 || _currentFloor > 1 || _map.OverlayLayer() is not { } over) return 0;
        var ground = _map.Layers[0];
        x0 = Math.Max(0, x0); y0 = Math.Max(0, y0); x1 = Math.Min(_map.Width - 1, x1); y1 = Math.Min(_map.Height - 1, y1);
        int filled = 0;
        var done = new HashSet<(int, int)>(); // (replace: each square once; its new ground then counts for the ones after it)
        for (int pass = 0; pass < 64; pass++)
        {
            var now = new List<(int X, int Y, int Tile)>();
            for (int y = y0; y <= y1; y++)
                for (int x = x0; x <= x1; x++)
                {
                    if (over.GetTile(x, y, _map.Width) < 0 || (!replace && ground.GetTile(x, y, _map.Width) >= 0) || (replace && done.Contains((x, y)))) continue;
                    int pick = groundTile;
                    if (pick < 0)
                    {
                        var count = new Dictionary<int, int>();
                        for (int dy = -1; dy <= 1; dy++)
                            for (int dx = -1; dx <= 1; dx++)
                            {
                                int nx = x + dx, ny = y + dy;
                                if ((dx == 0 && dy == 0) || nx < 0 || ny < 0 || nx >= _map.Width || ny >= _map.Height) continue;
                                int g = ground.GetTile(nx, ny, _map.Width);
                                if (g >= 0 && (over.GetTile(nx, ny, _map.Width) < 0 || done.Contains((nx, ny)))) count[g] = count.GetValueOrDefault(g) + (dx == 0 || dy == 0 ? 2 : 1); // (ground with nothing over it: the real neighbour)
                            }
                        if (count.Count == 0 && !replace)
                            for (int dy = -1; dy <= 1; dy++)
                                for (int dx = -1; dx <= 1; dx++)
                                {
                                    int nx = x + dx, ny = y + dy;
                                    if ((dx == 0 && dy == 0) || nx < 0 || ny < 0 || nx >= _map.Width || ny >= _map.Height) continue;
                                    int g = ground.GetTile(nx, ny, _map.Width);
                                    if (g >= 0) count[g] = count.GetValueOrDefault(g) + 1;
                                }
                        if (count.Count > 0) pick = count.OrderByDescending(kv => kv.Value).First().Key;
                    }
                    if (pick >= 0) now.Add((x, y, pick));
                }
            if (now.Count == 0) break;
            foreach (var (x, y, t) in now) { done.Add((x, y)); if (ground.GetTile(x, y, _map.Width) != t) SetTileUndoable(ground, x, y, t); RefreshCellVisual(x, y); } // (moving water under the shore)
            filled += now.Count;
            if (groundTile >= 0) break;
        }
        return filled;
    }

    /// <summary>
    /// issues.odt 2026-12-21: an overlay kit's shore painted over grass kept the grass under it, showing through its see-through pixels.
    /// Every square of the kit's in the box that touches something else (an edge, a corner) gets as its ground the kit's "ground
    /// round it" if it has one, else the ground most of its neighbours outside the kit have (the water beside the shore) - never
    /// the kit's own terrain. Squares inside the kit (all round it) keep theirs. One step back (Undo) takes it away.
    /// </summary>
    private void GroundUnderShore(TileKit kit, int x0, int y0, int x1, int y1)
    {
        if (_map is null || !IsUltima6 || _currentFloor > 1 || _map.OverlayLayer() is not { } over) return;
        var ground = _map.Layers[0];
        var terrain = kit.OwnTiles().Concat(TileKitAlso(kit)).ToHashSet();
        x0 = Math.Max(0, x0); y0 = Math.Max(0, y0); x1 = Math.Min(_map.Width - 1, x1); y1 = Math.Min(_map.Height - 1, y1);
        bool Kit(int x, int y) => x >= 0 && y >= 0 && x < _map.Width && y < _map.Height && terrain.Contains(over.GetTile(x, y, _map.Width));
        var changes = new List<(int X, int Y, int Tile)>();
        for (int y = y0; y <= y1; y++)
            for (int x = x0; x <= x1; x++)
            {
                if (!Kit(x, y)) continue;
                var count = new Dictionary<int, int>();
                bool edge = false;
                for (int dy = -1; dy <= 1; dy++)
                    for (int dx = -1; dx <= 1; dx++)
                    {
                        int nx = x + dx, ny = y + dy;
                        if ((dx == 0 && dy == 0) || nx < 0 || ny < 0 || nx >= _map.Width || ny >= _map.Height || Kit(nx, ny)) continue;
                        edge = true;
                        int g = ground.GetTile(nx, ny, _map.Width);
                        if (g >= 0 && over.GetTile(nx, ny, _map.Width) < 0) count[g] = count.GetValueOrDefault(g) + (dx == 0 || dy == 0 ? 2 : 1); // (side by side counts double)
                    }
                if (!edge) continue; // inside the kit: its own tile covers the ground
                int pick = kit.GroundTile >= 0 ? kit.GroundTile : count.Count > 0 ? count.OrderByDescending(kv => kv.Value).First().Key : -1;
                if (pick >= 0 && ground.GetTile(x, y, _map.Width) != pick) changes.Add((x, y, pick));
            }
        foreach (var (x, y, t) in changes) { SetTileUndoable(ground, x, y, t); RefreshCellVisual(x, y); }
    }

    // ---------- Show blocked squares (b901): a red tint over every square that cannot be walked on - where the party stops ----------
    private MenuItem? _blockedMenuItem;
    private System.Windows.Controls.Image? _blockedImage;
    private System.Windows.Media.Imaging.WriteableBitmap? _blockedBitmap;

    private bool CellBlocked(int x, int y)
    {
        if (_map is null || _tileset is null) return false;
        bool blocked = false;
        foreach (var layer in new[] { _map.LayerForFloor(_currentFloor), _currentFloor == 1 ? _map.OverlayLayer() : null })
        {
            int t = layer?.GetTile(x, y, _map.Width) ?? -1;
            if (t < 0) continue;
            blocked = !_tilePropertiesDatabase.GetOrCreate(_tileset.SheetNameOf(t), TileSheets.Local(t)).Walkable; // the top tile's rule (the overlay over the ground)
        }
        return blocked;
    }

    private void DrawBlockedSquares()
    {
        if (_blockedImage is not null) { MapCanvas.Children.Remove(_blockedImage); _blockedImage = null; _blockedBitmap = null; }
        if (_blockedMenuItem?.IsChecked != true || _map is null || _tileset is null) return;
        var bmp = new System.Windows.Media.Imaging.WriteableBitmap(_map.Width, _map.Height, 96, 96, PixelFormats.Bgra32, null);
        var px = new int[_map.Width * _map.Height];
        for (int y = 0; y < _map.Height; y++)
            for (int x = 0; x < _map.Width; x++)
                if (CellBlocked(x, y)) px[y * _map.Width + x] = unchecked((int)0x80FF0000);
        bmp.WritePixels(new Int32Rect(0, 0, _map.Width, _map.Height), px, _map.Width * 4, 0);
        _blockedBitmap = bmp;
        _blockedImage = new System.Windows.Controls.Image { Source = bmp, Width = _map.Width * CellW, Height = _map.Height * CellH, Stretch = Stretch.Fill, IsHitTestVisible = false };
        RenderOptions.SetBitmapScalingMode(_blockedImage, BitmapScalingMode.NearestNeighbor);
        Panel.SetZIndex(_blockedImage, 900);
        MapCanvas.Children.Add(FlatOnMap(_blockedImage));
    }

    private void BlockedPixel(int x, int y)
    {
        if (_blockedBitmap is null || _map is null || x < 0 || y < 0 || x >= _map.Width || y >= _map.Height) return;
        var one = new[] { CellBlocked(x, y) ? unchecked((int)0x80FF0000) : 0 };
        _blockedBitmap.WritePixels(new Int32Rect(x, y, 1, 1), one, 4, 0);
    }

    private void ApplyBlockedMenu()
    {
        if (_blockedMenuItem is not null) return;
        _blockedMenuItem = new MenuItem { Header = "Show blocked squares", IsCheckable = true,
            ToolTip = "A red tint over every square that cannot be walked on (Tile Properties > Walkable off): exactly where the party stops - a cliff's top and bottom." };
        _blockedMenuItem.Click += (_, _) => { DrawBlockedSquares(); StatusText.Text = _blockedMenuItem.IsChecked ? "Red: squares that cannot be walked on." : "Blocked squares hidden."; };
        DrawMenu.Items.Add(new Separator());
        DrawMenu.Items.Add(_blockedMenuItem);
    }

    private void ApplyOverlayMenu()
    {
        ApplyBlockedMenu();
        if (_overlayMenuItem is null)
        {
            _overlayMenuItem = new MenuItem { Header = "Paint on the overlay (over the ground)", IsCheckable = true,
                ToolTip = "Ultima 6 / 5: the pencil, shapes and eraser paint tiles that lie over the ground's - a shore over water, flowers over grass; their see-through pixels show the ground. Where the overlay has a tile, its walking and sight rules are the square's." };
            _overlayMenuItem.Click += (_, _) =>
            {
                _paintOnOverlay = _overlayMenuItem.IsChecked;
                StatusText.Text = _paintOnOverlay ? "Painting on the overlay: tiles over the ground (right-click takes an overlay tile away, the ground stays)." : "Painting the ground.";
            };
            DrawMenu.Items.Add(new Separator());
            DrawMenu.Items.Add(_overlayMenuItem);
            _fillUnderMenuItem = new MenuItem { Header = "Fill the ground under the overlay",
                ToolTip = "Ultima 6 / 5: every overlay tile with no ground under it (black through its see-through pixels) gets the ground its neighbours have - the water beside a shore. Undo takes it back." };
            _fillUnderMenuItem.Click += (_, _) =>
            {
                if (_map is null) return;
                UndoCheckpoint();
                _deferChunks = true; // (drawn once, at the end)
                int n;
                try { n = FillGroundUnderOverlay(0, 0, _map.Width - 1, _map.Height - 1); }
                finally { FlushChunks(); }
                UndoCheckpoint();
                StatusText.Text = n == 0 ? "Every overlay tile has ground under it already." : $"Ground put under {n} overlay tile(s).";
            };
            DrawMenu.Items.Add(_fillUnderMenuItem);
            _sameUnderMenuItem = new MenuItem { Header = "Ground under the overlay: the same as beside it",
                ToolTip = "Ultima 6 / 5: every overlay tile's ground made the ground beside it (where there is no overlay) - the animated sea's own tile under its shore, so the water there moves too. Undo takes it back." };
            _sameUnderMenuItem.Click += (_, _) =>
            {
                if (_map is null) return;
                UndoCheckpoint();
                _deferChunks = true;
                int n;
                try { n = FillGroundUnderOverlay(0, 0, _map.Width - 1, _map.Height - 1, -1, replace: true); }
                finally { FlushChunks(); }
                UndoCheckpoint();
                StatusText.Text = $"The ground under {n} overlay tile(s) is now the ground beside it.";
            };
            DrawMenu.Items.Add(_sameUnderMenuItem);
        }
        _overlayMenuItem.Visibility = IsUltima6 ? Visibility.Visible : Visibility.Collapsed;
        if (_fillUnderMenuItem is not null) _fillUnderMenuItem.Visibility = _overlayMenuItem.Visibility;
        if (_sameUnderMenuItem is not null) _sameUnderMenuItem.Visibility = _overlayMenuItem.Visibility;
        if (!IsUltima6) { _overlayMenuItem.IsChecked = false; _paintOnOverlay = false; }
    }
}
