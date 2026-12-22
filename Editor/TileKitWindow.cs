using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Tools > Tile Kits (issues.odt's last page, the user): which ground tile goes where when terrain is painted in the Map Editor
/// (Mode > Tile Plot) - a shore round water, a road's bends and junctions, a cliff's edges. A kit is Edge (a terrain with its
/// shore: 13 basic shapes, or all 47), Road (16 pieces by which of the 4 sides join) or Cliff (as Edge, the painted side high).
/// Click a slot, then tiles in the sheet (several in a slot: variety); click a tile in the slot's row to take it out. Counts as
/// this terrain too: other kits (sand counts water, so water painted into sand keeps the sand whole). Auto-fill from a sheet
/// guesses each tile's slot from where the ground is in it. The sample shows the kit as the Map Editor paints it.
/// </summary>
public class TileKitWindow : Window
{
    private static readonly string[] EdgeSample =
    {
        "....................",
        "...######...........",
        "..##########........",
        "..############......",
        "...###########..###.",
        "....#####.####.####.",
        "....####...########.",
        "...######.#########.",
        "...################.",
        "....##############..",
        "......########......",
        "........###.........",
        "....................",
    };
    private static readonly string[] RoadSample =
    {
        "....................",
        ".#######.....#......",
        ".#.....#.....#......",
        ".#.....#######......",
        ".#.....#.....#......",
        ".#######.....####...",
        "....#...........#...",
        "....#....#####..#...",
        "....######...#..#...",
        ".........#...####...",
        ".........#..........",
        "...#.....#.....#....",
        "....................",
    };

    private readonly ObjectDatabase _objects;
    private readonly List<MountainKitWindow.SheetInfo> _sheets;
    private readonly Func<int, BitmapSource?> _tileSource;
    private readonly int _tileW, _tileH;

    private readonly ListBox _kitList = new() { Margin = new Thickness(0, 4, 0, 4), DisplayMemberPath = nameof(TileKit.Name) };
    private readonly TextBox _nameBox = new() { Margin = new Thickness(0, 2, 0, 6) };
    private readonly ComboBox _kindBox = new() { Margin = new Thickness(0, 2, 0, 6), ItemsSource = new[] { "Edge (a terrain and its shore)", "Road or path (16 pieces)", "Cliff (the painted side is high)" } };
    private readonly CheckBox _overlayBox = new() { Content = "Draw over the ground (overlay)", Margin = new Thickness(0, 2, 0, 6),
        ToolTip = "Ultima 6 / 5: the kit's tiles lie OVER whatever ground is under them (the map's overlay) - their see-through pixels show it, so one shore works over any water, one cliff over any ground. Its tiles' walking rules are the square's." };
    private readonly ComboBox _layoutBox = new() { Margin = new Thickness(0, 2, 0, 6), ItemsSource = new[] { "The simple set (13 tiles)", "The full set (47 tiles)" } };
    private readonly StackPanel _alsoPanel = new() { Margin = new Thickness(0, 2, 0, 6) };
    private readonly WrapPanel _slots = new();
    private readonly Canvas _sample = new() { Background = new SolidColorBrush(Color.FromRgb(0x1c, 0x1c, 0x1c)), ClipToBounds = true };
    private readonly ComboBox _sheetBox = new() { Margin = new Thickness(0, 2, 0, 4), DisplayMemberPath = nameof(MountainKitWindow.SheetInfo.Name) };
    private readonly Canvas _sheetCanvas = new() { Background = Brushes.Black, HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top };
    private readonly TextBlock _slotInfo = new() { TextWrapping = TextWrapping.Wrap, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 6, 0, 2) };
    private readonly WrapPanel _slotTiles = new() { Margin = new Thickness(0, 0, 0, 6) };
    private readonly Image _groundImage = new() { Width = 32, Height = 32, Margin = new Thickness(0, 0, 6, 0) };
    private readonly ToggleButton _groundPick = new() { Content = "Set the ground tile...", Padding = new Thickness(6, 2, 6, 2), ToolTip = "Then click the ground (grass) tile in the sheet" };
    private readonly ToggleButton _autoFill = new() { Content = "Auto-fill from a sheet...", Padding = new Thickness(6, 2, 6, 2), Margin = new Thickness(0, 4, 0, 4), ToolTip = "Then drag over a block of tiles in the sheet: each one's slot is guessed from where the ground is in it" };
    private readonly TextBlock _status = new() { TextWrapping = TextWrapping.Wrap, Opacity = 0.8, FontSize = 11, Margin = new Thickness(0, 4, 0, 0) };

    private int _shape = 255;
    private bool _refreshing;
    /// <summary>A tile walkable or not (Tile Properties) - the Map Editor's (b901: Blocks walking).</summary>
    public Action<int, bool>? SetTileWalkable { get; init; }
    private readonly CheckBox _blocksBox = new() { Content = "Blocks walking (a cliff's face: whole squares, as Ultima 6)", Margin = new Thickness(0, 2, 0, 4),
        ToolTip = "Ticked: this slot's tiles cannot be walked on (their Tile Properties Walkable is turned off). Tick the cliff face; leave the grass on top and below walkable." };
    private Point? _dragStart;
    private Rectangle? _dragBox;
    private const int SheetZoom = 2;

    private TileKit? Kit => _kitList.SelectedItem as TileKit;
    private MountainKitWindow.SheetInfo? Sheet => _sheetBox.SelectedItem as MountainKitWindow.SheetInfo;

    public TileKitWindow(ObjectDatabase objects, List<MountainKitWindow.SheetInfo> sheets, Func<int, BitmapSource?> tileSource, int tileWidth, int tileHeight, int selectKitId = -1)
    {
        _objects = objects;
        _sheets = sheets;
        _tileSource = tileSource;
        _tileW = Math.Max(8, tileWidth);
        _tileH = Math.Max(8, tileHeight);
        Title = "Tile Kits";
        Width = 1400;
        Height = 860;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;

        var root = new Grid { Margin = new Thickness(8) };
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(230) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(400) });

        var left = new DockPanel { Margin = new Thickness(0, 0, 8, 0) };
        var leftTop = new StackPanel();
        leftTop.Children.Add(new TextBlock { Text = "Tile kits", FontWeight = FontWeights.Bold });
        var kitButtons = new WrapPanel();
        kitButtons.Children.Add(MakeButton("New", NewKit));
        kitButtons.Children.Add(MakeButton("Duplicate", DuplicateKit));
        kitButtons.Children.Add(MakeButton("Delete", DeleteKit));
        kitButtons.Children.Add(MakeButton("Guide...", () => TileKitGuideWindow.ShowFor(this, () => Kit, _tileSource)));
        leftTop.Children.Add(kitButtons);
        DockPanel.SetDock(leftTop, Dock.Top);
        left.Children.Add(leftTop);
        var leftBottom = new StackPanel();
        leftBottom.Children.Add(new TextBlock { Text = "Name" });
        leftBottom.Children.Add(_nameBox);
        leftBottom.Children.Add(new TextBlock { Text = "Kind" });
        leftBottom.Children.Add(_kindBox);
        leftBottom.Children.Add(new TextBlock { Text = "Slots" });
        leftBottom.Children.Add(_layoutBox);
        if (ProjectSession.IsUltima6) leftBottom.Children.Add(_overlayBox); // (Ultima6tile.txt T4 / Q1)
        leftBottom.Children.Add(new TextBlock { Text = "The ground round it" });
        var ground = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 6) };
        RenderOptions.SetBitmapScalingMode(_groundImage, BitmapScalingMode.NearestNeighbor);
        ground.Children.Add(new Border { BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Child = _groundImage });
        ground.Children.Add(_groundPick);
        leftBottom.Children.Add(ground);
        leftBottom.Children.Add(new TextBlock { Text = "Counts as this terrain too" });
        leftBottom.Children.Add(_alsoPanel);
        leftBottom.Children.Add(Note("Two terrains meeting (sand between grass and water): the sand kit counts the water kit, and the water kit's ground is sand - paint the sand, then the water inside it.\n\n" +
                                     "Paint with a kit in the Map Editor: Mode > Tile Plot, then the Tile Kits tab."));
        DockPanel.SetDock(leftBottom, Dock.Bottom);
        left.Children.Add(leftBottom);
        left.Children.Add(_kitList);
        Grid.SetColumn(left, 0);
        root.Children.Add(left);

        var middleStack = new StackPanel();
        middleStack.Children.Add(new TextBlock { Text = "Slots (red: needed, still empty)", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 4, 0, 2) });
        middleStack.Children.Add(_slots);
        middleStack.Children.Add(new TextBlock { Text = "Sample, painted as the Map Editor paints it", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 8, 0, 2) });
        middleStack.Children.Add(new ScrollViewer { Content = _sample, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Disabled });
        var middle = new ScrollViewer { Content = middleStack, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        Grid.SetColumn(middle, 1);
        root.Children.Add(middle);

        var right = new DockPanel { Margin = new Thickness(8, 0, 0, 0) };
        var rightTop = new StackPanel();
        rightTop.Children.Add(new TextBlock { Text = "Tiles (the map's tilesheets)", FontWeight = FontWeights.Bold });
        rightTop.Children.Add(_sheetBox);
        rightTop.Children.Add(_slotInfo);
        rightTop.Children.Add(_blocksBox);
        _blocksBox.Click += (_, _) =>
        {
            if (_refreshing || Kit is not { } kit) return;
            bool on = _blocksBox.IsChecked == true;
            kit.BlockingShapes.Remove(_shape);
            if (on) kit.BlockingShapes.Add(_shape);
            foreach (int t in kit.Pieces.FirstOrDefault(p => p.Shape == _shape)?.Tiles ?? new()) if (t >= 0) SetTileWalkable?.Invoke(t, !on);
            BuildSlots();
        };
        rightTop.Children.Add(Note("Click a tile below to add it to the slot. Click a tile here to take it out."));
        rightTop.Children.Add(_slotTiles);
        rightTop.Children.Add(_autoFill);
        rightTop.Children.Add(_status);
        DockPanel.SetDock(rightTop, Dock.Top);
        right.Children.Add(rightTop);
        RenderOptions.SetBitmapScalingMode(_sheetCanvas, BitmapScalingMode.NearestNeighbor);
        right.Children.Add(new ScrollViewer { Content = _sheetCanvas, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        Grid.SetColumn(right, 2);
        root.Children.Add(right);
        Content = root;

        _kitList.ItemsSource = _objects.TileKits;
        _kitList.SelectionChanged += (_, _) => { _shape = Kit?.Kind == TileKitKind.Road ? TileKit.RoadShapes[15] : 255; RefreshAll(); };
        _nameBox.TextChanged += (_, _) => { if (_refreshing || Kit is not { } kit) return; kit.Name = _nameBox.Text; _kitList.Items.Refresh(); };
        _kindBox.SelectionChanged += (_, _) =>
        {
            if (_refreshing || Kit is not { } kit) return;
            kit.Kind = (TileKitKind)Math.Max(0, _kindBox.SelectedIndex);
            _shape = kit.Kind == TileKitKind.Road ? TileKit.RoadShapes[15] : 255;
            RefreshAll();
        };
        _layoutBox.SelectionChanged += (_, _) => { if (_refreshing || Kit is not { } kit) return; kit.Layout = (TileKitLayout)Math.Max(0, _layoutBox.SelectedIndex); RefreshAll(); };
        _overlayBox.Click += (_, _) => { if (_refreshing || Kit is not { } kit) return; kit.Overlay = _overlayBox.IsChecked == true; };
        _sheetBox.ItemsSource = _sheets;
        _sheetBox.SelectionChanged += (_, _) => DrawSheet();
        _sheetBox.SelectedIndex = _sheets.Count > 0 ? 0 : -1;
        _groundPick.Checked += (_, _) => { _autoFill.IsChecked = false; _status.Text = "Click the ground (grass) tile in the sheet."; };
        _autoFill.Checked += (_, _) => { _groundPick.IsChecked = false; _status.Text = Kit is { GroundTile: < 0 } ? "Set the ground tile first (left), then drag over the tiles." : "Drag over a block of tiles in the sheet."; };
        _sheetCanvas.MouseLeftButtonDown += Sheet_MouseLeftButtonDown;
        _sheetCanvas.MouseMove += (_, e) => { if (_dragStart is not null) ShowDrag(e.GetPosition(_sheetCanvas)); };
        _sheetCanvas.MouseLeftButtonUp += Sheet_MouseLeftButtonUp;

        _kitList.SelectedItem = _objects.TileKits.FirstOrDefault(k => k.Id == selectKitId) ?? _objects.TileKits.FirstOrDefault();
        if (_sheets.Count == 0) _status.Text = "This map has no tilesheet: pick one in the Tileset tab first.";
        RefreshAll();
        Loaded += (_, _) => TileKitGuideWindow.ShowFor(this, () => Kit, _tileSource);
    }

    private static Button MakeButton(string text, Action click)
    {
        var b = new Button { Content = text, Padding = new Thickness(6, 2, 6, 2), Margin = new Thickness(0, 2, 4, 2) };
        b.Click += (_, _) => click();
        return b;
    }

    private static TextBlock Note(string text) => new() { Text = text, TextWrapping = TextWrapping.Wrap, Opacity = 0.75, FontSize = 11, Margin = new Thickness(0, 2, 0, 4) };

    private int NextId() => _objects.TileKits.Count == 0 ? 1 : _objects.TileKits.Max(k => k.Id) + 1;

    private void NewKit()
    {
        var kit = new TileKit { Id = NextId(), Name = $"Tile Kit {_objects.TileKits.Count + 1}" };
        _objects.TileKits.Add(kit);
        _kitList.Items.Refresh();
        _kitList.SelectedItem = kit;
    }

    private void DuplicateKit()
    {
        if (Kit is not { } source) return;
        var copy = source.Clone();
        copy.Id = NextId();
        copy.Name = source.Name + " copy";
        _objects.TileKits.Add(copy);
        _kitList.Items.Refresh();
        _kitList.SelectedItem = copy;
    }

    private void DeleteKit()
    {
        if (Kit is not { } kit) return;
        if (MessageBox.Show(this, $"Delete \"{kit.Name}\"? Terrain already painted with it stays on the map as it is (ordinary tiles); it just isn't fixed up any more when you paint next to it.",
                "Tile Kits", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        _objects.TileKits.Remove(kit);
        foreach (var k in _objects.TileKits) k.CountsAlso.Remove(kit.Id);
        _kitList.Items.Refresh();
        _kitList.SelectedItem = _objects.TileKits.FirstOrDefault();
    }

    private List<int>? SlotTiles(bool make)
    {
        if (Kit is not { } kit) return null;
        var piece = kit.Pieces.FirstOrDefault(p => p.Shape == _shape);
        if (piece is null && make) kit.Pieces.Add(piece = new MountainPiece { Level = 1, Shape = _shape });
        return piece?.Tiles;
    }

    private void RefreshAll()
    {
        _refreshing = true;
        var kit = Kit;
        _nameBox.Text = kit?.Name ?? "";
        _nameBox.IsEnabled = _kindBox.IsEnabled = kit is not null;
        _kindBox.SelectedIndex = kit is null ? -1 : (int)kit.Kind;
        _layoutBox.SelectedIndex = kit is null ? -1 : (int)kit.Layout;
        _overlayBox.IsChecked = kit?.Overlay == true;
        _layoutBox.IsEnabled = kit is not null && kit.Kind != TileKitKind.Road;
        _refreshing = false;
        _groundImage.Source = kit is { GroundTile: >= 0 } ? _tileSource(kit.GroundTile) : null;
        _alsoPanel.Children.Clear();
        if (kit is not null)
            foreach (var other in _objects.TileKits.Where(o => o != kit))
            {
                var box = new CheckBox { Content = other.Name, IsChecked = kit.CountsAlso.Contains(other.Id), Margin = new Thickness(0, 1, 0, 1) };
                int id = other.Id;
                box.Checked += (_, _) => { if (!kit.CountsAlso.Contains(id)) kit.CountsAlso.Add(id); DrawSample(); };
                box.Unchecked += (_, _) => { kit.CountsAlso.Remove(id); DrawSample(); };
                _alsoPanel.Children.Add(box);
            }
        if (kit is not null && _alsoPanel.Children.Count == 0) _alsoPanel.Children.Add(Note("(no other kit yet)"));
        BuildSlots();
        ShowSlot();
        DrawSample();
        TileKitGuideWindow.RefreshOpen();
    }

    private void BuildSlots()
    {
        _slots.Children.Clear();
        if (Kit is not { } kit) return;
        foreach (int shape in kit.Shapes) _slots.Children.Add(SlotButton(kit, shape));
    }

    private FrameworkElement SlotButton(TileKit kit, int shape)
    {
        var tiles = kit.Pieces.FirstOrDefault(p => p.Shape == shape)?.Tiles;
        var stack = new StackPanel { Orientation = Orientation.Horizontal };
        stack.Children.Add(ShapeDrawing(kit.Kind, shape));
        var first = tiles?.FirstOrDefault(t => t >= 0) ?? -1;
        var image = new Image { Width = 32, Height = 32, Margin = new Thickness(4, 0, 0, 0), Source = first >= 0 ? _tileSource(first) : null };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        stack.Children.Add(image);
        if (tiles is { Count: > 1 }) stack.Children.Add(new TextBlock { Text = $"x{tiles.Count}", VerticalAlignment = VerticalAlignment.Bottom, FontSize = 10 });
        if (kit.BlockingShapes.Contains(shape)) stack.Children.Add(new TextBlock { Text = "blocks", Foreground = Brushes.Red, FontWeight = FontWeights.Bold, VerticalAlignment = VerticalAlignment.Bottom, FontSize = 10, Margin = new Thickness(3, 0, 0, 0) });
        bool needed = kit.NeededShapes.Contains(shape) && (tiles is null || tiles.Count == 0);
        var border = new Border
        {
            Child = stack, Padding = new Thickness(3), Margin = new Thickness(0, 0, 4, 4), Cursor = Cursors.Hand, BorderThickness = new Thickness(2),
            BorderBrush = shape == _shape ? Brushes.Gold : needed ? Brushes.IndianRed : Brushes.DimGray,
            ToolTip = TileKit.ShapeName(kit.Kind, shape) + (needed ? " - needed, still empty" : "")
        };
        border.MouseLeftButtonDown += (_, _) => { _shape = shape; BuildSlots(); ShowSlot(); };
        return border;
    }

    /// <summary>A 3 x 3 drawing of a slot: the cell in the middle; an edge / cliff kit brown where a neighbour is this terrain, green
    /// ground; a road grey where it joins (the corners don't count).</summary>
    internal static FrameworkElement ShapeDrawing(TileKitKind kind, int shape)
    {
        if (kind != TileKitKind.Road) return MountainKitWindow.ShapeDrawing(shape);
        var grid = new UniformGrid { Rows = 3, Columns = 3, Width = 30, Height = 30 };
        var road = new SolidColorBrush(Color.FromRgb(0x9a, 0x8a, 0x70));
        var grass = new SolidColorBrush(Color.FromRgb(0x3c, 0x8a, 0x3c));
        int[] bits = { 0, MountainKit.N, 0, MountainKit.W, -1, MountainKit.E, 0, MountainKit.S, 0 };
        for (int i = 0; i < 9; i++)
            grid.Children.Add(new Rectangle { Fill = bits[i] == -1 ? Brushes.SaddleBrown : bits[i] != 0 && (shape & bits[i]) != 0 ? road : grass, Stroke = Brushes.Black, StrokeThickness = 0.5 });
        return grid;
    }

    private void ShowSlot()
    {
        _slotTiles.Children.Clear();
        _slotInfo.Text = Kit is { } kit ? TileKit.ShapeName(kit.Kind, _shape) : "Make a kit first (New).";
        _refreshing = true;
        _blocksBox.IsEnabled = Kit is not null;
        _blocksBox.IsChecked = Kit?.BlockingShapes.Contains(_shape) == true;
        _refreshing = false;
        if (Kit is { } bk && bk.BlockingShapes.Contains(_shape)) // a tile just added to a blocking slot blocks too
            foreach (int t in bk.Pieces.FirstOrDefault(p => p.Shape == _shape)?.Tiles ?? new()) if (t >= 0) SetTileWalkable?.Invoke(t, false);
        var tiles = SlotTiles(false);
        if (tiles is null) return;
        foreach (int t in tiles.ToList())
        {
            int tile = t;
            var image = new Image { Width = 32, Height = 32, Source = _tileSource(tile), Margin = new Thickness(0, 0, 4, 4), Cursor = Cursors.Hand, ToolTip = "Click: take it out of this slot" };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            image.MouseLeftButtonDown += (_, _) => { tiles.Remove(tile); RefreshAll(); };
            _slotTiles.Children.Add(new Border { BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Child = image, Margin = new Thickness(0, 0, 2, 2) });
        }
    }

    private void DrawSheet()
    {
        _sheetCanvas.Children.Clear();
        if (Sheet is not { } sheet) return;
        var image = new Image { Source = sheet.Bitmap, Width = sheet.Bitmap.PixelWidth * SheetZoom, Height = sheet.Bitmap.PixelHeight * SheetZoom };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        _sheetCanvas.Children.Add(image);
        _sheetCanvas.Width = image.Width;
        _sheetCanvas.Height = image.Height;
    }

    private (int Col, int Row) CellAt(Point p) => ((int)(p.X / (_tileW * SheetZoom)), (int)(p.Y / (_tileH * SheetZoom)));

    private static int TileAt(MountainKitWindow.SheetInfo sheet, int col, int row) =>
        col < 0 || row < 0 || col >= sheet.Columns || row >= sheet.Rows ? -1 : TileSheets.Make(sheet.Slot, row * sheet.Columns + col);

    private void Sheet_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        if (Sheet is not { } sheet || Kit is not { } kit) { _status.Text = "Make a kit first (New)."; return; }
        var p = e.GetPosition(_sheetCanvas);
        if (_autoFill.IsChecked == true)
        {
            _dragStart = p;
            _dragBox = new Rectangle { Stroke = Brushes.Orange, StrokeThickness = 2, StrokeDashArray = new DoubleCollection { 3, 2 }, IsHitTestVisible = false };
            _sheetCanvas.Children.Add(_dragBox);
            ShowDrag(p);
            _sheetCanvas.CaptureMouse();
            return;
        }
        var (col, row) = CellAt(p);
        int tile = TileAt(sheet, col, row);
        if (tile < 0) return;
        if (_groundPick.IsChecked == true)
        {
            kit.GroundTile = tile;
            _groundPick.IsChecked = false;
            _status.Text = "Ground tile set.";
            RefreshAll();
            return;
        }
        var tiles = SlotTiles(true)!;
        if (!tiles.Contains(tile)) tiles.Add(tile);
        RefreshAll();
    }

    private void ShowDrag(Point p)
    {
        if (_dragStart is not { } s || _dragBox is null) return;
        var (c0, r0) = CellAt(s);
        var (c1, r1) = CellAt(p);
        int cw = _tileW * SheetZoom, ch = _tileH * SheetZoom;
        Canvas.SetLeft(_dragBox, Math.Min(c0, c1) * cw);
        Canvas.SetTop(_dragBox, Math.Min(r0, r1) * ch);
        _dragBox.Width = (Math.Abs(c1 - c0) + 1) * cw;
        _dragBox.Height = (Math.Abs(r1 - r0) + 1) * ch;
    }

    private void Sheet_MouseLeftButtonUp(object sender, MouseButtonEventArgs e)
    {
        if (_dragStart is not { } s) return;
        _sheetCanvas.ReleaseMouseCapture();
        if (_dragBox is not null) _sheetCanvas.Children.Remove(_dragBox);
        _dragBox = null;
        _dragStart = null;
        _autoFill.IsChecked = false;
        if (Sheet is not { } sheet || Kit is not { } kit) return;
        var (c0, r0) = CellAt(s);
        var (c1, r1) = CellAt(e.GetPosition(_sheetCanvas));
        var block = new List<int>();
        for (int r = Math.Min(r0, r1); r <= Math.Max(r0, r1); r++)
            for (int c = Math.Min(c0, c1); c <= Math.Max(c0, c1); c++)
                if (TileAt(sheet, c, r) is int t and >= 0) block.Add(t);
        AutoFill(kit, block);
    }

    private static uint[]? PixelsOf(BitmapSource? source)
    {
        if (source is null) return null;
        var converted = new FormatConvertedBitmap(source, PixelFormats.Bgra32, null, 0);
        int w = converted.PixelWidth, h = converted.PixelHeight;
        var pixels = new uint[w * h];
        converted.CopyPixels(pixels, w * 4, 0);
        return pixels;
    }

    /// <summary>Each tile of the block put in the slot its ground shows (as the Mountain Kit's Auto-fill): cut in 3 x 3, a part is
    /// ground when 3 pixels in 10 or more are near a colour of the kit's ground tile. A tile whose middle is ground: skipped.</summary>
    private void AutoFill(TileKit kit, List<int> block)
    {
        if (kit.GroundTile < 0) { _status.Text = "Set the ground tile first (left): Auto-fill tells ground from the terrain by it."; return; }
        if (PixelsOf(_tileSource(kit.GroundTile)) is not { } outsidePixels) return;
        var palette = outsidePixels.Where(px => (px >> 24) > 128).Select(px => px & 0xFFFFFF).Distinct().Take(256).ToList();
        bool IsOutside(uint px)
        {
            if ((px >> 24) <= 128) return true;
            int r = (int)(px >> 16 & 255), g = (int)(px >> 8 & 255), b = (int)(px & 255);
            foreach (uint q in palette)
            {
                int dr = r - (int)(q >> 16 & 255), dg = g - (int)(q >> 8 & 255), db = b - (int)(q & 255);
                if (dr * dr + dg * dg + db * db < 24 * 24) return true;
            }
            return false;
        }
        int placed = 0, skipped = 0;
        var used = new HashSet<int>();
        foreach (int tile in block)
        {
            if (tile == kit.GroundTile) { skipped++; continue; }
            var src = _tileSource(tile);
            if (PixelsOf(src) is not { } px || src is null) { skipped++; continue; }
            int w = src.PixelWidth, h = src.PixelHeight;
            var ground = new double[3, 3];
            var total = new int[3, 3];
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    int cx = Math.Min(2, x * 3 / w), cy = Math.Min(2, y * 3 / h);
                    total[cx, cy]++;
                    if (IsOutside(px[y * w + x])) ground[cx, cy]++;
                }
            bool Here(int cx, int cy) => total[cx, cy] == 0 || ground[cx, cy] / total[cx, cy] < 0.3;
            if (!Here(1, 1)) { skipped++; continue; }
            int mask = 0;
            if (Here(1, 0)) mask |= MountainKit.N;
            if (Here(2, 0)) mask |= MountainKit.NE;
            if (Here(2, 1)) mask |= MountainKit.E;
            if (Here(2, 2)) mask |= MountainKit.SE;
            if (Here(1, 2)) mask |= MountainKit.S;
            if (Here(0, 2)) mask |= MountainKit.SW;
            if (Here(0, 1)) mask |= MountainKit.W;
            if (Here(0, 0)) mask |= MountainKit.NW;
            int shape = kit.Kind == TileKitKind.Road ? mask & (MountainKit.N | MountainKit.E | MountainKit.S | MountainKit.W) : MountainKit.Canonical(mask);
            if (!kit.Shapes.Contains(shape)) { skipped++; continue; } // (the simple set has no slot for it)
            var piece = kit.Pieces.FirstOrDefault(p => p.Shape == shape);
            if (piece is null) kit.Pieces.Add(piece = new MountainPiece { Level = 1, Shape = shape });
            if (!piece.Tiles.Contains(tile)) { piece.Tiles.Add(tile); placed++; used.Add(shape); }
        }
        int missing = kit.NeededShapes.Count(r => kit.Pieces.FirstOrDefault(p => p.Shape == r) is not { Tiles.Count: > 0 });
        _status.Text = $"Auto-fill: {placed} tile(s) put in {used.Count} slot(s), {skipped} skipped. Check each slot and fix it - click a wrong tile in a slot to take it out." +
                       (missing > 0 ? $" {missing} needed slot(s) still empty (red)." : "");
        RefreshAll();
    }

    private void DrawSample()
    {
        _sample.Children.Clear();
        var rows = Kit?.Kind == TileKitKind.Road ? RoadSample : EdgeSample;
        int h = rows.Length, w = rows[0].Length, zoom = Math.Max(1, 32 / Math.Max(_tileW, _tileH));
        int cw = _tileW * zoom, ch = _tileH * zoom;
        _sample.Width = w * cw;
        _sample.Height = h * ch;
        if (Kit is not { } kit) return;
        var grid = new int[w, h];
        int seed = kit.SeedTile();
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                grid[x, y] = rows[y][x] == '#' ? seed : kit.GroundTile;
        if (seed >= 0)
            kit.Restamp(0, 0, w - 1, h - 1, (x, y) => x < 0 || y < 0 || x >= w || y >= h ? -1 : grid[x, y], (x, y, t) => grid[x, y] = t,
                (x, y) => x >= 0 && y >= 0 && x < w && y < h, new HashSet<int>());
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                FrameworkElement cell;
                if (grid[x, y] >= 0 && _tileSource(grid[x, y]) is { } pic)
                {
                    var image = new Image { Source = pic, Width = cw, Height = ch };
                    RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
                    cell = image;
                }
                else cell = new Rectangle { Width = cw, Height = ch, Fill = rows[y][x] == '#' ? Brushes.SaddleBrown : new SolidColorBrush(Color.FromRgb(0x3c, 0x8a, 0x3c)) };
                Canvas.SetLeft(cell, x * cw);
                Canvas.SetTop(cell, y * ch);
                _sample.Children.Add(cell);
            }
        if (seed < 0) _sample.Children.Add(new TextBlock { Text = kit.Kind == TileKitKind.Road ? "Give the crossing slot a tile to see the sample." : "Give the inside slot a tile to see the sample.", Foreground = Brushes.White, Margin = new Thickness(6) });
    }
}
