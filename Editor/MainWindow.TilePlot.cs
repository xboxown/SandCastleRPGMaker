using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Mode > Tile Plot (issues.odt's last page, the user): terrain painted with a tile kit (Tools > Tile Kits) - water and its
/// shore, roads, cliffs. Every cell of the kit picks its tile from its neighbours, and the cells round a changed one are fixed
/// up too - the kits counting it as their terrain as well (sand round water). Pencil (hold and move), line, filled rectangle,
/// fill (the patch of ground clicked), eraser (or the right button: the kit's ground goes back and the edges round it update).
/// A whole stroke is one Undo. What's painted are ordinary tiles: every Ultima mode and platform plays it unchanged.
/// </summary>
public partial class MainWindow
{
    private enum TileKitTool { Pencil, Line, Rectangle, Fill, Eraser }

    private MenuItem? _tilePlotModeItem;
    private TabItem? _tileKitsTab;
    private ListBox? _tileKitList;
    private TileKitTool _tileKitTool = TileKitTool.Pencil;
    /// <summary>The height a Cliff kit paints (Ultima 6 / 5: 1-3; Tile Kits tab).</summary>
    private int _cliffHeight = 1;
    private StackPanel? _cliffPanel;
    private bool _showHeights;
    private readonly List<UIElement> _heightMarkers = new();

    /// <summary>The ground's heights as numbers on the map (Tile Kits tab: Show the heights).</summary>
    private void DrawHeights()
    {
        foreach (var m in _heightMarkers) MapCanvas.Children.Remove(m);
        _heightMarkers.Clear();
        if (!_showHeights || _map is null || _tileset is null || _map.Heights.Count == 0 || !IsUltima6 || _currentFloor > 1) return;
        for (int y = 0; y < _map.Height; y++)
            for (int x = 0; x < _map.Width; x++)
            {
                int h = _map.HeightAt(x, y);
                if (h <= 0) continue;
                var label = new TextBlock { Text = h.ToString(), Foreground = Brushes.White, Background = new SolidColorBrush(Color.FromArgb(150, 120, 60, 20)), FontSize = 10, FontWeight = FontWeights.Bold, IsHitTestVisible = false, Padding = new Thickness(2, 0, 2, 0) };
                Canvas.SetLeft(label, x * CellW + 1);
                Canvas.SetTop(label, y * CellH + 1);
                Panel.SetZIndex(label, MarkerZIndex);
                MapCanvas.Children.Add(label);
                _heightMarkers.Add(label);
            }
    }
    private bool _tileKitStroking, _tileKitErasing;
    private (int X, int Y)? _tileKitShapeStart;
    private Rectangle? _tileKitPreview;

    private TileKit? PickedTileKit => _tileKitList?.SelectedItem as TileKit;

    private void AddTilePlotMode()
    {
        if (_tilePlotModeItem is not null) return;
        _tilePlotModeItem = new MenuItem { Header = "Tile Plot (paint terrain with a tile kit)", IsCheckable = true, ToolTip = "Paint water, roads, cliffs with the mouse: edges and corners are picked by themselves from a tile kit (Tools > Tile Kits)" };
        _tilePlotModeItem.Click += (_, _) => EnterTilePlotMode();
        int at = _mountainPlotModeItem is not null ? ModeMenu.Items.IndexOf(_mountainPlotModeItem) + 1 : ModeMenu.Items.IndexOf(FreeModeMenuItem) + 1;
        ModeMenu.Items.Insert(at, _tilePlotModeItem);
        BuildTileKitsTab();
    }

    private void EnterTilePlotMode()
    {
        _editMode = EditMode.TilePlot;
        ClearModeChecks();
        _tilePlotModeItem!.IsChecked = true;
        RefreshTileKitList();
        PaletteTabs.SelectedItem = _tileKitsTab;
        StatusText.Text = PickedTileKit is null
            ? "Tile Plot: make a tile kit first - Tools > Tile Kits (or the button in the Tile Kits tab)."
            : "Tile Plot: hold the left button and move to paint; the right button erases. Tools in the Tile Kits tab.";
    }

    private void BuildTileKitsTab()
    {
        var panel = new StackPanel { Margin = new Thickness(6) };
        panel.Children.Add(new TextBlock { Text = "Mode > Tile Plot: pick a kit and a tool, paint on the map. Edges, corners, bends and junctions are picked by themselves.", TextWrapping = TextWrapping.Wrap, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 0, 0, 6) });
        _tileKitList = new ListBox { Height = 120, DisplayMemberPath = nameof(TileKit.Name) };
        _tileKitList.SelectionChanged += (_, _) => { if (_editMode != EditMode.TilePlot) EnterTilePlotMode(); TileKitGuideWindow.RefreshOpen(); };
        panel.Children.Add(_tileKitList);
        var edit = new Button { Content = "Tile Kits...", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 4, 0, 8), HorizontalAlignment = HorizontalAlignment.Left, ToolTip = "Make and change tile kits: which tile goes on each edge, corner, bend and junction" };
        edit.Click += (_, _) => TileKitsMenuItem_Click(this, new RoutedEventArgs());
        panel.Children.Add(edit);
        var guide = new Button { Content = "Guide...", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 0, 8), HorizontalAlignment = HorizontalAlignment.Left, ToolTip = "Every slot of the picked kit: what it stands for and its tiles - it stays open while you paint" };
        guide.Click += (_, _) => TileKitGuideWindow.ShowFor(this, () => PickedTileKit, TileSource);
        panel.Children.Add(guide);
        panel.Children.Add(new TextBlock { Text = "Tool", FontWeight = FontWeights.Bold });
        foreach (var (tool, name, tip) in new[]
                 {
                     (TileKitTool.Pencil, "Pencil", "Hold the left button and move: every cell you pass becomes the kit's terrain (a road: the road)"),
                     (TileKitTool.Line, "Line", "Drag from one cell to another: a line between them (a road, a river)"),
                     (TileKitTool.Rectangle, "Rectangle (filled)", "Drag from one corner to the other: all of it becomes the terrain"),
                     (TileKitTool.Fill, "Fill", "Click a patch of ground: all of that patch (the same tile, joined) becomes the terrain"),
                     (TileKitTool.Eraser, "Eraser", "Hold and move: the kit's ground comes back and the edges round it update (the right button erases with any tool)")
                 })
        {
            var t = tool;
            var radio = new RadioButton { Content = name, GroupName = "TileKitTool", IsChecked = tool == _tileKitTool, ToolTip = tip, Margin = new Thickness(0, 2, 0, 2) };
            radio.Checked += (_, _) => { _tileKitTool = t; if (_editMode != EditMode.TilePlot) EnterTilePlotMode(); };
            panel.Children.Add(radio);
        }
        // Ultima 6 / 5: a Cliff kit paints high ground - its height; the heights shown on the map (Ultima6tile.txt T1-T3).
        _cliffPanel = new StackPanel { Margin = new Thickness(0, 8, 0, 0) };
        _cliffPanel.Children.Add(new TextBlock { Text = "Cliffs (a Cliff kit)", FontWeight = FontWeights.Bold });
        var heightRow = new StackPanel { Orientation = Orientation.Horizontal };
        heightRow.Children.Add(new TextBlock { Text = "Its ground's height: ", VerticalAlignment = VerticalAlignment.Center });
        var heightBox = new ComboBox { Width = 60, ItemsSource = new[] { "1", "2", "3" }, SelectedIndex = _cliffHeight - 1, ToolTip = "What a Cliff kit paints is this high (the plain is 0). Erasing it: back to 0." };
        heightBox.SelectionChanged += (_, _) => _cliffHeight = Math.Max(0, heightBox.SelectedIndex) + 1;
        heightRow.Children.Add(heightBox);
        _cliffPanel.Children.Add(heightRow);
        var show = new CheckBox { Content = "Show the heights on the map", Margin = new Thickness(0, 4, 0, 0), ToolTip = "A number on each square that is higher than the plain" };
        show.Click += (_, _) => { _showHeights = show.IsChecked == true; DrawHeights(); };
        _cliffPanel.Children.Add(show);
        _cliffPanel.Children.Add(new TextBlock
        {
            Text = "A Cliff kit's painted ground is high: the party walks right up to its edge but never over it - only where a ramp or stairs tile is (Tile Properties > Ramp, a height apart of one). Its edge and corner tiles are the cliff's faces; tick Draw over the ground (Tools > Tile Kits) so they lie over any ground.",
            TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11
        });
        _cliffPanel.Visibility = IsUltima6 ? Visibility.Visible : Visibility.Collapsed;
        panel.Children.Add(_cliffPanel);
        panel.Children.Add(new TextBlock
        {
            Text = "A whole stroke is one Undo (Ctrl+Z). What's painted are ordinary tiles on the floor shown (Floor in the toolbar). Sand between grass and water: paint the sand, then the water inside it (the sand kit counts the water kit - Tools > Tile Kits).",
            TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11, Margin = new Thickness(0, 8, 0, 0)
        });
        _tileKitsTab = new TabItem { Header = "Tile Kits", Content = new ScrollViewer { Content = panel, VerticalScrollBarVisibility = ScrollBarVisibility.Auto } };
        PaletteTabs.Items.Add(_tileKitsTab);
        RefreshTileKitList();
    }

    private void RefreshTileKitList()
    {
        if (_tileKitList is null) return;
        int keep = PickedTileKit?.Id ?? -1;
        _tileKitList.ItemsSource = null;
        _tileKitList.ItemsSource = _objectDatabase.TileKits;
        _tileKitList.SelectedItem = _objectDatabase.TileKits.FirstOrDefault(k => k.Id == keep) ?? _objectDatabase.TileKits.FirstOrDefault();
    }

    private void TileKitsMenuItem_Click(object sender, RoutedEventArgs e)
    {
        var sheets = new List<MountainKitWindow.SheetInfo>();
        if (_tileset is not null)
        {
            var names = new List<string> { _tileset.TilesetSpriteName };
            names.AddRange(_tileset.ExtraSheetNames);
            for (int slot = 0; slot < names.Count; slot++)
                if (Sheet(names[slot]) is { } sheet) sheets.Add(new MountainKitWindow.SheetInfo(names[slot], slot, sheet.Bitmap, sheet.Columns, sheet.Rows));
        }
        new TileKitWindow(_objectDatabase, sheets, TileSource, _tileset?.TileWidth ?? 16, _tileset?.TileHeight ?? 16, PickedTileKit?.Id ?? -1)
        {
            Owner = this,
            SetTileWalkable = (t, walkable) => { if (_tileset is not null) _tilePropertiesDatabase.GetOrCreate(_tileset.SheetNameOf(t), TileSheets.Local(t)).Walkable = walkable; }
        }.ShowDialog();
        RefreshTileKitList();
        DrawBlockedSquares(); // a kit's Blocks walking may have changed (b901)
    }

    // ---------- Mouse ----------

    private bool TileKitReady(out TileKit kit)
    {
        kit = PickedTileKit!;
        if (kit is null) { StatusText.Text = "Make a tile kit first: Tools > Tile Kits."; return false; }
        if (kit.SeedTile() < 0) { StatusText.Text = $"\"{kit.Name}\" has no {(kit.Kind == TileKitKind.Road ? "crossing" : "inside")} tile yet: Tools > Tile Kits."; return false; }
        return true;
    }

    private void TilePlot_MouseLeftButtonDown(int x, int y)
    {
        if (_map is null || !TileKitReady(out var kit)) return;
        switch (_tileKitTool)
        {
            case TileKitTool.Eraser: _tileKitStroking = true; _tileKitErasing = true; PaintTileKitCells(kit, new() { (x, y) }, true); return;
            case TileKitTool.Fill: FillTileKit(kit, x, y); return;
            case TileKitTool.Line:
            case TileKitTool.Rectangle: _tileKitShapeStart = (x, y); ShowTileKitPreview(x, y, x, y); return;
            default: _tileKitStroking = true; _tileKitErasing = false; PaintTileKitCells(kit, new() { (x, y) }, false); return;
        }
    }

    private void TilePlot_MouseRightButtonDown(int x, int y)
    {
        if (_map is null || !TileKitReady(out var kit)) return;
        _tileKitStroking = true;
        _tileKitErasing = true;
        PaintTileKitCells(kit, new() { (x, y) }, true);
    }

    private void TilePlot_MouseMove(int x, int y, MouseEventArgs e)
    {
        if (_tileKitShapeStart is { } start)
        {
            if (e.LeftButton != MouseButtonState.Pressed) { EndTileKitShape(x, y); return; }
            ShowTileKitPreview(start.X, start.Y, x, y);
            return;
        }
        if (!_tileKitStroking || PickedTileKit is not { } kit) return;
        bool held = _tileKitErasing && e.RightButton == MouseButtonState.Pressed || e.LeftButton == MouseButtonState.Pressed;
        if (!held) { _tileKitStroking = false; return; }
        PaintTileKitCells(kit, new() { (x, y) }, _tileKitErasing);
    }

    private bool TilePlot_MouseLeftButtonUp(int x, int y)
    {
        if (_editMode != EditMode.TilePlot) return false;
        if (_tileKitShapeStart is not null) EndTileKitShape(x, y);
        _tileKitStroking = false;
        return true;
    }

    private void ShowTileKitPreview(int x0, int y0, int x1, int y1)
    {
        if (_tileKitPreview is null)
        {
            _tileKitPreview = new Rectangle { Stroke = Brushes.DeepSkyBlue, StrokeThickness = 2, StrokeDashArray = new DoubleCollection { 3, 2 }, IsHitTestVisible = false };
            Panel.SetZIndex(_tileKitPreview, 100000);
            MapCanvas.Children.Add(_tileKitPreview);
        }
        Canvas.SetLeft(_tileKitPreview, Math.Min(x0, x1) * CellW);
        Canvas.SetTop(_tileKitPreview, Math.Min(y0, y1) * CellH);
        _tileKitPreview.Width = (Math.Abs(x1 - x0) + 1) * CellW;
        _tileKitPreview.Height = (Math.Abs(y1 - y0) + 1) * CellH;
    }

    private void EndTileKitShape(int x, int y)
    {
        var start = _tileKitShapeStart;
        if (_tileKitPreview is not null) MapCanvas.Children.Remove(_tileKitPreview);
        _tileKitPreview = null;
        _tileKitShapeStart = null;
        if (start is not { } s || _map is null || PickedTileKit is not { } kit) return;
        x = Math.Clamp(x, 0, _map.Width - 1);
        y = Math.Clamp(y, 0, _map.Height - 1);
        var cells = _tileKitTool == TileKitTool.Line
            ? CellsForLine(s.X, s.Y, x, y).ToList()
            : Enumerable.Range(Math.Min(s.X, x), Math.Abs(x - s.X) + 1).SelectMany(cx => Enumerable.Range(Math.Min(s.Y, y), Math.Abs(y - s.Y) + 1).Select(cy => (cx, cy))).ToList();
        PaintTileKitCells(kit, cells, false);
    }

    // ---------- Painting ----------

    /// <summary>The tiles of the kits a kit counts as its terrain too.</summary>
    private HashSet<int> TileKitAlso(TileKit kit) => _objectDatabase.TileKits.Where(k => kit.CountsAlso.Contains(k.Id)).SelectMany(k => k.OwnTiles()).ToHashSet();

    /// <summary>Cells become the kit's terrain (or, erasing, its ground), then they and the cells round them pick their tiles anew -
    /// in this kit and in every kit that counts it as its terrain too.</summary>
    private void PaintTileKitCells(TileKit kit, List<(int X, int Y)> cells, bool erase)
    {
        if (_map is null) return;
        _kitOnOverlay = kit.Overlay && IsUltima6; // an overlay kit: its tiles over the ground (MainWindow.Floors.cs PaintLayer)
        try { PaintTileKitCellsOn(kit, cells, erase); }
        finally { _kitOnOverlay = false; }
    }

    private void PaintTileKitCellsOn(TileKit kit, List<(int X, int Y)> cells, bool erase)
    {
        if (_map is null) return;
        var own = kit.OwnTiles();
        int seed = kit.SeedTile(), changed = 0;
        int x0 = int.MaxValue, y0 = int.MaxValue, x1 = int.MinValue, y1 = int.MinValue;
        foreach (var (x, y) in cells)
        {
            if (!_map.WrapsAround && !IsInsideMap(x, y)) continue;
            int now = MountainTileAt(x, y);
            if (erase) { if (!own.Contains(now)) continue; SetMountainTile(x, y, _kitOnOverlay ? -1 : kit.GroundTile); } // (an overlay kit: the ground under it shows again)
            else { if (seed < 0) return; if (own.Contains(now)) continue; SetMountainTile(x, y, seed); }
            // A cliff kit (Ultima 6 / 5): its ground is high - the height picked in the Tile Kits tab; taken away: back to the plain.
            if (kit.Kind == TileKitKind.Cliff && IsUltima6 && _currentFloor <= 1) { int wx = WrapX(x), wy = WrapY(y); _map.SetHeight(wx, wy, erase ? 0 : _cliffHeight); }
            changed++;
            x0 = Math.Min(x0, x); y0 = Math.Min(y0, y); x1 = Math.Max(x1, x); y1 = Math.Max(y1, y);
        }
        if (changed == 0)
        {
            // Painted over the kit's own squares (a shore painted before build 897): nothing new, but its ground is put right.
            if (_kitOnOverlay && !erase && cells.Count > 0)
            {
                GroundUnderShore(kit, cells.Min(c => c.X) - 2, cells.Min(c => c.Y) - 2, cells.Max(c => c.X) + 2, cells.Max(c => c.Y) + 2);
                StatusText.Text = "The ground under the shore put right.";
            }
            return;
        }
        bool Inside(int x, int y) => _map.WrapsAround || IsInsideMap(x, y);
        kit.Restamp(x0, y0, x1, y1, MountainTileAt, SetMountainTile, Inside, TileKitAlso(kit));
        foreach (var other in _objectDatabase.TileKits.Where(k => k != kit && k.CountsAlso.Contains(kit.Id)))
            other.Restamp(x0, y0, x1, y1, MountainTileAt, SetMountainTile, Inside, TileKitAlso(other));
        if (_kitOnOverlay && !erase) GroundUnderShore(kit, x0 - 2, y0 - 2, x1 + 2, y1 + 2); // the shore over the water beside it, not the grass that was there (MainWindow.Overlay.cs)
        if (_kitOnOverlay && !erase) FillGroundUnderOverlay(x0 - 1, y0 - 1, x1 + 1, y1 + 1, kit.GroundTile); // no black under the shore (MainWindow.Overlay.cs)
        if (kit.Kind == TileKitKind.Cliff) DrawHeights();
        StatusText.Text = erase
            ? (kit.GroundTile < 0 && !_kitOnOverlay ? "Taken away - the kit has no ground tile, so the cells are left empty (Tools > Tile Kits > the ground round it)." : $"Taken away ({changed} cell(s)).")
            : $"Painted ({changed} cell(s)).";
    }

    /// <summary>Fill: the patch of ground clicked (the same tile, joined side to side) becomes the kit's terrain.</summary>
    private void FillTileKit(TileKit kit, int x, int y)
    {
        if (_map is null || !IsInsideMap(x, y)) return;
        int ground = MountainTileAt(x, y);
        if (kit.OwnTiles().Contains(ground)) { StatusText.Text = "That is the kit's terrain already: Fill paints a patch of ground."; return; }
        var seen = new HashSet<(int, int)> { (x, y) };
        var queue = new Queue<(int X, int Y)>();
        queue.Enqueue((x, y));
        const int most = 200000;
        while (queue.Count > 0 && seen.Count < most)
        {
            var (cx, cy) = queue.Dequeue();
            foreach (var (nx, ny) in new[] { (cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1) })
            {
                if (!_map.WrapsAround && !IsInsideMap(nx, ny)) continue;
                var c = (WrapX(nx), WrapY(ny));
                if (seen.Contains(c) || MountainTileAt(c.Item1, c.Item2) != ground) continue;
                seen.Add(c);
                queue.Enqueue(c);
            }
        }
        PaintTileKitCells(kit, seen.ToList(), false);
        StatusText.Text = $"Filled {seen.Count} cell(s)" + (seen.Count >= most ? " (stopped at 200000 cells)." : ".");
    }
}
