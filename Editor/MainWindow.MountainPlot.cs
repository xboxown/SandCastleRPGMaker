using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Mode > Mountain Plot (Mountkit.txt, 2026-12-01): mountains painted with a mountain kit (Tools > Mountain Kits). Every
/// cell of rock picks its ground tile from its 8 neighbours - edges, corners, the inside, the higher levels - and the
/// cells round a changed one are fixed up too. Pencil (hold and move), line, filled rectangle, fill (the whole patch
/// of ground clicked), eraser (or the right button: the kit's ground goes back), cave mouth (on a south, east or west
/// edge; an event on it changes the map). Height: automatic (by distance from the edge) or by hand (the brush's level).
/// A whole stroke is one Undo. What's painted are ordinary tiles: every platform plays it unchanged.
/// </summary>
public partial class MainWindow
{
    private enum MountainTool { Pencil, Line, Rectangle, Fill, Eraser, Mouth }

    private MenuItem? _mountainPlotModeItem;
    private TabItem? _mountainKitsTab;
    private ListBox? _mountainKitList;
    private ComboBox? _mountainLevelBox;
    private MountainTool _mountainTool = MountainTool.Pencil;
    /// <summary>Height: automatic (by distance from the edge), or by hand at the brush's level.</summary>
    private bool _mountainAutoDepth = true;
    private int _mountainBrushLevel = 1;
    private bool _mountainStroking, _mountainErasing;
    private (int X, int Y)? _mountainShapeStart;
    private Rectangle? _mountainPreview;

    private MountainKit? PickedMountainKit => _mountainKitList?.SelectedItem as MountainKit;

    private void AddMountainPlotMode()
    {
        if (_mountainPlotModeItem is not null) return;
        _mountainPlotModeItem = new MenuItem { Header = "Mountain Plot (paint mountains with a mountain kit)", IsCheckable = true, ToolTip = "Paint mountains with the mouse: edges, corners and peaks are picked by themselves from a mountain kit (Tools > Mountain Kits)" };
        _mountainPlotModeItem.Click += (_, _) => EnterMountainPlotMode();
        int at = _wallPlotModeItem is not null ? ModeMenu.Items.IndexOf(_wallPlotModeItem) + 1 : ModeMenu.Items.IndexOf(FreeModeMenuItem) + 1;
        ModeMenu.Items.Insert(at, _mountainPlotModeItem);
        BuildMountainKitsTab();
    }

    private void EnterMountainPlotMode()
    {
        _editMode = EditMode.MountainPlot;
        ClearModeChecks();
        _mountainPlotModeItem!.IsChecked = true;
        RefreshMountainKitList();
        PaletteTabs.SelectedItem = _mountainKitsTab;
        StatusText.Text = PickedMountainKit is null
            ? "Mountain Plot: make a mountain kit first - Tools > Mountain Kits (or the button in the Mountain Kits tab)."
            : "Mountain Plot: hold the left button and move to paint mountains; the right button erases. Tools in the Mountain Kits tab.";
    }

    private void BuildMountainKitsTab()
    {
        var panel = new StackPanel { Margin = new Thickness(6) };
        panel.Children.Add(new TextBlock { Text = "Mode > Mountain Plot: pick a kit and a tool, paint on the map. Edges, corners and peaks are picked by themselves.", TextWrapping = TextWrapping.Wrap, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 0, 0, 6) });
        _mountainKitList = new ListBox { Height = 120, DisplayMemberPath = nameof(MountainKit.Name) };
        _mountainKitList.SelectionChanged += (_, _) => { if (_editMode != EditMode.MountainPlot) EnterMountainPlotMode(); MountainGuideWindow.RefreshOpen(); };
        panel.Children.Add(_mountainKitList);
        var edit = new Button { Content = "Mountain Kits...", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 4, 0, 8), HorizontalAlignment = HorizontalAlignment.Left, ToolTip = "Make and change mountain kits: which tile goes on each edge, corner and peak" };
        edit.Click += (_, _) => MountainKitsMenuItem_Click(this, new RoutedEventArgs());
        panel.Children.Add(edit);
        var guide = new Button { Content = "Frame Guide...", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 0, 8), HorizontalAlignment = HorizontalAlignment.Left, ToolTip = "Every piece of the picked kit: what it stands for and its tiles - it stays open while you paint" };
        guide.Click += (_, _) => MountainGuideWindow.ShowFor(this, () => PickedMountainKit, TileSource);
        panel.Children.Add(guide);
        panel.Children.Add(new TextBlock { Text = "Tool", FontWeight = FontWeights.Bold });
        foreach (var (tool, name, tip) in new[]
                 {
                     (MountainTool.Pencil, "Mountain pencil", "Hold the left button and move: every cell you pass becomes mountain"),
                     (MountainTool.Line, "Mountain line", "Drag from one cell to another: a ridge between them"),
                     (MountainTool.Rectangle, "Mountain rectangle (filled)", "Drag from one corner to the other: all of it becomes mountain"),
                     (MountainTool.Fill, "Fill", "Click a patch of ground: all of that patch (the same tile, joined) becomes mountain"),
                     (MountainTool.Eraser, "Mountain eraser", "Hold and move: the rock goes (the kit's ground comes back) and the cells round it are fixed (the right button erases with any tool)"),
                     (MountainTool.Mouth, "Cave mouth", "Click a cell on the mountain's south, east or west edge: a cave mouth goes there, with a flashing ? - double-click it to set where it leads (Enter Cave)")
                 })
        {
            var t = tool;
            var radio = new RadioButton { Content = name, GroupName = "MountainTool", IsChecked = tool == _mountainTool, ToolTip = tip, Margin = new Thickness(0, 2, 0, 2) };
            radio.Checked += (_, _) => { _mountainTool = t; if (_editMode != EditMode.MountainPlot) EnterMountainPlotMode(); };
            panel.Children.Add(radio);
        }
        panel.Children.Add(new TextBlock { Text = "Height", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 8, 0, 2) });
        var depthBox = new ComboBox
        {
            ItemsSource = new[] { "Automatic (by distance from the edge)", "By hand (the level below)" },
            SelectedIndex = _mountainAutoDepth ? 0 : 1,
            ToolTip = "Automatic: cells 1 step in are rock, 2 steps high rock, 3 or more peaks. By hand: what you paint is the level below."
        };
        _mountainLevelBox = new ComboBox { ItemsSource = Enumerable.Range(1, MountainKit.Levels).Select(MountainKit.LevelName).ToList(), SelectedIndex = _mountainBrushLevel - 1, IsEnabled = !_mountainAutoDepth, Margin = new Thickness(0, 4, 0, 0) };
        depthBox.SelectionChanged += (_, _) => { _mountainAutoDepth = depthBox.SelectedIndex == 0; _mountainLevelBox.IsEnabled = !_mountainAutoDepth; };
        _mountainLevelBox.SelectionChanged += (_, _) => _mountainBrushLevel = Math.Max(1, _mountainLevelBox.SelectedIndex + 1);
        panel.Children.Add(depthBox);
        panel.Children.Add(_mountainLevelBox);
        panel.Children.Add(new TextBlock
        {
            Text = "A whole stroke is one Undo (Ctrl+Z). What's painted are ordinary tiles on the floor shown (Floor in the toolbar). A cave: the Cave mouth tool, then double-click its flashing ? (Enter Cave).",
            TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11, Margin = new Thickness(0, 8, 0, 0)
        });
        _mountainKitsTab = new TabItem { Header = "Mountain Kits", Content = new ScrollViewer { Content = panel, VerticalScrollBarVisibility = ScrollBarVisibility.Auto } };
        PaletteTabs.Items.Add(_mountainKitsTab);
        RefreshMountainKitList();
    }

    private void RefreshMountainKitList()
    {
        if (_mountainKitList is null) return;
        int keep = PickedMountainKit?.Id ?? -1;
        _mountainKitList.ItemsSource = null;
        _mountainKitList.ItemsSource = _objectDatabase.MountainKits;
        _mountainKitList.SelectedItem = _objectDatabase.MountainKits.FirstOrDefault(k => k.Id == keep) ?? _objectDatabase.MountainKits.FirstOrDefault();
    }

    private void MountainKitsMenuItem_Click(object sender, RoutedEventArgs e)
    {
        // The map's tilesheets: the kit's tiles are numbered as the map numbers them (sheet and tile).
        var sheets = new List<MountainKitWindow.SheetInfo>();
        if (_tileset is not null)
        {
            var names = new List<string> { _tileset.TilesetSpriteName };
            names.AddRange(_tileset.ExtraSheetNames);
            for (int slot = 0; slot < names.Count; slot++)
                if (Sheet(names[slot]) is { } sheet) sheets.Add(new MountainKitWindow.SheetInfo(names[slot], slot, sheet.Bitmap, sheet.Columns, sheet.Rows));
        }
        new MountainKitWindow(_objectDatabase, sheets, TileSource, _tileset?.TileWidth ?? 16, _tileset?.TileHeight ?? 16, PickedMountainKit?.Id ?? -1) { Owner = this }.ShowDialog();
        RefreshMountainKitList();
    }

    // ---------- Mouse ----------

    private bool MountainKitReady(out MountainKit kit)
    {
        kit = PickedMountainKit!;
        if (kit is null) { StatusText.Text = "Make a mountain kit first: Tools > Mountain Kits."; return false; }
        if (!kit.HasAnyPiece) { StatusText.Text = $"\"{kit.Name}\" has no level 1 tiles yet: Tools > Mountain Kits."; return false; }
        return true;
    }

    private void MountainPlot_MouseLeftButtonDown(int x, int y)
    {
        if (_map is null || !MountainKitReady(out var kit)) return;
        switch (_mountainTool)
        {
            case MountainTool.Eraser: BeginMountainStroke(erase: true); MountainCell(kit, x, y); return;
            case MountainTool.Mouth: PutCaveMouth(kit, x, y); return;
            case MountainTool.Fill: FillMountain(kit, x, y); return;
            case MountainTool.Line:
            case MountainTool.Rectangle: _mountainShapeStart = (x, y); ShowMountainPreview(x, y, x, y); return;
            default: BeginMountainStroke(erase: false); MountainCell(kit, x, y); return;
        }
    }

    private void MountainPlot_MouseRightButtonDown(int x, int y)
    {
        if (_map is null || !MountainKitReady(out var kit)) return;
        BeginMountainStroke(erase: true);
        MountainCell(kit, x, y);
    }

    private void MountainPlot_MouseMove(int x, int y, MouseEventArgs e)
    {
        if (_mountainShapeStart is { } start)
        {
            if (e.LeftButton != MouseButtonState.Pressed) { EndMountainShape(x, y); return; }
            ShowMountainPreview(start.X, start.Y, x, y);
            return;
        }
        if (!_mountainStroking || PickedMountainKit is not { } kit) return;
        bool held = _mountainErasing && e.RightButton == MouseButtonState.Pressed || e.LeftButton == MouseButtonState.Pressed;
        if (!held) { _mountainStroking = false; return; }
        MountainCell(kit, x, y);
    }

    /// <summary>The left button let go: a line or rectangle is painted; a stroke ends. True when Mountain Plot used it.</summary>
    private bool MountainPlot_MouseLeftButtonUp(int x, int y)
    {
        if (_editMode != EditMode.MountainPlot) return false;
        if (_mountainShapeStart is not null) EndMountainShape(x, y);
        _mountainStroking = false;
        return true;
    }

    private void ShowMountainPreview(int x0, int y0, int x1, int y1)
    {
        if (_mountainPreview is null)
        {
            _mountainPreview = new Rectangle { Stroke = Brushes.SandyBrown, StrokeThickness = 2, StrokeDashArray = new DoubleCollection { 3, 2 }, IsHitTestVisible = false };
            Panel.SetZIndex(_mountainPreview, 100000);
            MapCanvas.Children.Add(_mountainPreview);
        }
        int left = Math.Min(x0, x1), top = Math.Min(y0, y1);
        Canvas.SetLeft(_mountainPreview, left * CellW);
        Canvas.SetTop(_mountainPreview, top * CellH);
        _mountainPreview.Width = (Math.Abs(x1 - x0) + 1) * CellW;
        _mountainPreview.Height = (Math.Abs(y1 - y0) + 1) * CellH;
    }

    private void HideMountainPreview()
    {
        if (_mountainPreview is not null) MapCanvas.Children.Remove(_mountainPreview);
        _mountainPreview = null;
        _mountainShapeStart = null;
    }

    private void EndMountainShape(int x, int y)
    {
        if (_mountainShapeStart is not { } start || _map is null || PickedMountainKit is not { } kit) { HideMountainPreview(); return; }
        HideMountainPreview();
        x = Math.Clamp(x, 0, _map.Width - 1);
        y = Math.Clamp(y, 0, _map.Height - 1);
        var cells = _mountainTool == MountainTool.Line
            ? CellsForLine(start.X, start.Y, x, y).ToList()
            : Enumerable.Range(Math.Min(start.X, x), Math.Abs(x - start.X) + 1).SelectMany(cx => Enumerable.Range(Math.Min(start.Y, y), Math.Abs(y - start.Y) + 1).Select(cy => (cx, cy))).ToList();
        PaintMountainCells(kit, cells, erase: false);
        StatusText.Text = $"Mountain from ({start.X}, {start.Y}) to ({x}, {y}).";
    }

    // ---------- Painting ----------

    private void BeginMountainStroke(bool erase)
    {
        _mountainStroking = true;
        _mountainErasing = erase;
    }

    private int MountainTileAt(int x, int y) => _map is null ? -1 : !_map.WrapsAround && !IsInsideMap(x, y) ? -1 : PaintLayer.GetTile(WrapX(x), WrapY(y), _map.Width);

    private void SetMountainTile(int x, int y, int tile)
    {
        int wx = WrapX(x), wy = WrapY(y);
        if (!IsInsideMap(wx, wy)) return;
        SetTileUndoable(PaintLayer, wx, wy, tile); // kept for Undo (MainWindow.Undo.cs)
        if (ReferenceEquals(PaintLayer, CurrentFloorLayer)) PaintCellVisual(wx, wy, tile);
        else MarkChunk(wx, wy); // the overlay: drawn with the ground's chunk
    }

    /// <summary>The tile a newly painted cell starts as: rock of the brush's level (automatic height: level 1; the kit picks the rest).</summary>
    private int MountainSeedTile(MountainKit kit)
    {
        int level = _mountainAutoDepth ? 1 : Math.Max(1, kit.UsableLevel(_mountainBrushLevel));
        return kit.TilesFor(level, 255) is { Count: > 0 } tiles ? tiles[0] : -1;
    }

    private void MountainCell(MountainKit kit, int x, int y) => PaintMountainCells(kit, new List<(int, int)> { (x, y) }, _mountainErasing);

    /// <summary>Cells become rock (or, erasing, the kit's ground), then they and the cells round them pick their tiles anew.</summary>
    private void PaintMountainCells(MountainKit kit, List<(int X, int Y)> cells, bool erase)
    {
        if (_map is null) return;
        var levels = kit.TileLevels();
        int seed = MountainSeedTile(kit), changed = 0;
        int x0 = int.MaxValue, y0 = int.MaxValue, x1 = int.MinValue, y1 = int.MinValue;
        foreach (var (x, y) in cells)
        {
            if (!_map.WrapsAround && !IsInsideMap(x, y)) continue;
            int now = MountainTileAt(x, y);
            bool rock = levels.ContainsKey(now);
            if (erase)
            {
                if (!rock) continue;
                SetMountainTile(x, y, kit.GroundTile);
            }
            else
            {
                if (seed < 0) return;
                if (rock && (_mountainAutoDepth || levels[now] == kit.UsableLevel(_mountainBrushLevel) || levels[now] == 0)) continue; // already so
                SetMountainTile(x, y, seed);
            }
            changed++;
            x0 = Math.Min(x0, x); y0 = Math.Min(y0, y); x1 = Math.Max(x1, x); y1 = Math.Max(y1, y);
        }
        if (changed == 0) return;
        kit.Restamp(x0, y0, x1, y1, MountainTileAt, SetMountainTile, _mountainAutoDepth, (x, y) => _map.WrapsAround || IsInsideMap(x, y));
        StatusText.Text = erase
            ? (kit.GroundTile < 0 ? "Rock taken away - the kit has no ground tile, so the cells are left empty (Tools > Mountain Kits > the ground it stands on)." : $"Rock taken away ({changed} cell(s)).")
            : $"Mountain painted ({changed} cell(s)).";
    }

    /// <summary>Fill: the patch of ground clicked (the same tile, joined side to side) becomes mountain.</summary>
    private void FillMountain(MountainKit kit, int x, int y)
    {
        if (_map is null || !IsInsideMap(x, y)) return;
        int ground = MountainTileAt(x, y);
        if (kit.TileLevels().ContainsKey(ground)) { StatusText.Text = "That is mountain already: Fill paints a patch of ground."; return; }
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
        PaintMountainCells(kit, seen.ToList(), erase: false);
        StatusText.Text = $"Filled {seen.Count} cell(s) with mountain" + (seen.Count >= most ? " (stopped at 200000 cells)." : ".");
    }

    /// <summary>A cave mouth on the mountain's edge: south if the ground is south of it, else east or west. It stays as put; an event on it leads in.</summary>
    private void PutCaveMouth(MountainKit kit, int x, int y)
    {
        if (_map is null || !IsInsideMap(x, y)) return;
        var levels = kit.TileLevels();
        if (!levels.ContainsKey(MountainTileAt(x, y))) { StatusText.Text = "Click a cell of mountain on its south, east or west edge."; return; }
        bool Open(int dx, int dy) => !levels.ContainsKey(MountainTileAt(x + dx, y + dy)) && (_map.WrapsAround || IsInsideMap(x + dx, y + dy));
        List<int>? mouths = Open(0, 1) ? kit.MouthSouth : Open(1, 0) ? kit.MouthEast : Open(-1, 0) ? kit.MouthWest : null;
        string side = Open(0, 1) ? "south" : Open(1, 0) ? "east" : "west";
        if (mouths is null) { StatusText.Text = "A cave mouth goes on the mountain's edge: ground must be south, east or west of the cell."; return; }
        if (mouths.Count == 0) { StatusText.Text = $"\"{kit.Name}\" has no cave mouth opening {side}: Tools > Mountain Kits > Cave mouths."; return; }
        SetMountainTile(x, y, MountainKit.Pick(mouths, x, y));
        kit.Restamp(x, y, x, y, MountainTileAt, SetMountainTile, _mountainAutoDepth, (cx, cy) => _map.WrapsAround || IsInsideMap(cx, cy));
        DrawCaveMarkers(); // its flashing "?" (MainWindow.CaveMarkers.cs)
        StatusText.Text = $"Cave mouth (opening {side}) at ({x}, {y}). Double-click its flashing ? to set where it leads (Enter Cave).";
    }
}
