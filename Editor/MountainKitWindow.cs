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
/// Tools > Mountain Kits (Mountkit.txt, the user's answers 2026-12-01): which ground tile goes where when mountains are
/// painted in the Map Editor (Mode > Mountain Plot). Each slot is a shape - which of the 8 neighbours are rock - at a
/// level (1 rock, 2 high rock, 3 peaks); its small drawing shows the shape (brown rock, green ground). Click a slot, then
/// click tiles in the sheet on the right: each click adds a tile to the slot (several: variety); click a tile in the
/// slot's row to take it out. The 13 basic shapes are needed; the others are there if you want them (an empty one uses
/// the nearest basic shape). Auto-fill from a sheet: drag over a block of your sheet - each tile's slot is guessed from
/// where the ground is in it; check and fix. The sample shows the kit as the Map Editor paints it.
/// </summary>
public class MountainKitWindow : Window
{
    private static readonly string[] Sample =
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

    public sealed record SheetInfo(string Name, int Slot, BitmapSource Bitmap, int Columns, int Rows);

    private readonly ObjectDatabase _objects;
    private readonly List<SheetInfo> _sheets;
    private readonly Func<int, BitmapSource?> _tileSource;
    private readonly int _tileW, _tileH;

    private readonly ListBox _kitList = new() { Margin = new Thickness(0, 4, 0, 4), DisplayMemberPath = nameof(MountainKit.Name) };
    private readonly TextBox _nameBox = new() { Margin = new Thickness(0, 2, 0, 6) };
    private readonly ComboBox _levelBox = new() { Margin = new Thickness(0, 2, 0, 6), ItemsSource = Enumerable.Range(1, MountainKit.Levels).Select(MountainKit.LevelName).ToList(), SelectedIndex = 0 };
    private readonly WrapPanel _requiredSlots = new();
    private readonly WrapPanel _otherSlots = new();
    private readonly WrapPanel _mouthSlots = new();
    private readonly Canvas _sample = new() { Background = new SolidColorBrush(Color.FromRgb(0x1c, 0x1c, 0x1c)), ClipToBounds = true };
    private readonly ComboBox _sheetBox = new() { Margin = new Thickness(0, 2, 0, 4), DisplayMemberPath = nameof(SheetInfo.Name) };
    private readonly Canvas _sheetCanvas = new() { Background = Brushes.Black, HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top };
    private readonly TextBlock _slotInfo = new() { TextWrapping = TextWrapping.Wrap, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 6, 0, 2) };
    private readonly WrapPanel _slotTiles = new() { Margin = new Thickness(0, 0, 0, 6) };
    private readonly Image _groundImage = new() { Width = 32, Height = 32, Margin = new Thickness(0, 0, 6, 0) };
    private readonly ToggleButton _groundPick = new() { Content = "Set the ground tile...", Padding = new Thickness(6, 2, 6, 2), ToolTip = "Then click the ground (grass) tile in the sheet" };
    private readonly ToggleButton _autoFill = new() { Content = "Auto-fill from a sheet...", Padding = new Thickness(6, 2, 6, 2), Margin = new Thickness(0, 4, 0, 4), ToolTip = "Then drag over a block of rock tiles in the sheet: each one's slot is guessed from where the ground is in it" };
    private readonly TextBlock _status = new() { TextWrapping = TextWrapping.Wrap, Opacity = 0.8, FontSize = 11, Margin = new Thickness(0, 4, 0, 0) };

    /// <summary>The picked slot: a shape at the picked level, or a cave mouth (-1 south, -2 east, -3 west).</summary>
    private int _shape = 255;
    private bool _refreshing;
    private Point? _dragStart;
    private Rectangle? _dragBox;
    private const int SheetZoom = 2;

    private MountainKit? Kit => _kitList.SelectedItem as MountainKit;
    private int Level => _levelBox.SelectedIndex + 1;
    private SheetInfo? Sheet => _sheetBox.SelectedItem as SheetInfo;

    public MountainKitWindow(ObjectDatabase objects, List<SheetInfo> sheets, Func<int, BitmapSource?> tileSource, int tileWidth, int tileHeight, int selectKitId = -1)
    {
        _objects = objects;
        _sheets = sheets;
        _tileSource = tileSource;
        _tileW = Math.Max(8, tileWidth);
        _tileH = Math.Max(8, tileHeight);
        Title = "Mountain Kits";
        Width = 1400;
        Height = 860;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;

        var root = new Grid { Margin = new Thickness(8) };
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(210) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(400) });

        // ---- Kits ----
        var left = new DockPanel { Margin = new Thickness(0, 0, 8, 0) };
        var leftTop = new StackPanel();
        leftTop.Children.Add(new TextBlock { Text = "Mountain kits", FontWeight = FontWeights.Bold });
        var kitButtons = new WrapPanel();
        kitButtons.Children.Add(MakeButton("New", NewKit));
        kitButtons.Children.Add(MakeButton("Duplicate", DuplicateKit));
        kitButtons.Children.Add(MakeButton("Delete", DeleteKit));
        kitButtons.Children.Add(MakeButton("Frame Guide...", () => MountainGuideWindow.ShowFor(this, () => Kit, _tileSource)));
        leftTop.Children.Add(kitButtons);
        DockPanel.SetDock(leftTop, Dock.Top);
        left.Children.Add(leftTop);
        var leftBottom = new StackPanel();
        leftBottom.Children.Add(new TextBlock { Text = "Name" });
        leftBottom.Children.Add(_nameBox);
        leftBottom.Children.Add(new TextBlock { Text = "The ground it stands on" });
        var ground = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 6) };
        RenderOptions.SetBitmapScalingMode(_groundImage, BitmapScalingMode.NearestNeighbor);
        ground.Children.Add(new Border { BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Child = _groundImage });
        ground.Children.Add(_groundPick);
        leftBottom.Children.Add(ground);
        leftBottom.Children.Add(Note("The eraser leaves this tile, and Auto-fill tells ground from rock by it.\n\n" +
                                     "Paint with a kit in the Map Editor: Mode > Mountain Plot, then the Mountain Kits tab.\n\n" +
                                     "A cave: put a cave mouth on the mountain's south, east or west edge (the Cave mouth tool) and an event on it that changes the map - Ultima 6's way."));
        DockPanel.SetDock(leftBottom, Dock.Bottom);
        left.Children.Add(leftBottom);
        left.Children.Add(_kitList);
        Grid.SetColumn(left, 0);
        root.Children.Add(left);

        // ---- Slots and the sample ----
        var middleStack = new StackPanel();
        var levelRow = new StackPanel { Orientation = Orientation.Horizontal };
        levelRow.Children.Add(new TextBlock { Text = "Level  ", FontWeight = FontWeights.Bold, VerticalAlignment = VerticalAlignment.Center });
        _levelBox.Width = 200;
        levelRow.Children.Add(_levelBox);
        middleStack.Children.Add(levelRow);
        middleStack.Children.Add(Note("Level 1 is rock against the ground. Levels 2 (high rock) and 3 (peaks) are optional: their edges are where they meet the level below. A level with no tiles uses the one below."));
        middleStack.Children.Add(new TextBlock { Text = "The 13 basic shapes (needed)", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 4, 0, 2) });
        middleStack.Children.Add(_requiredSlots);
        var more = new Expander { Header = "More shapes (optional: narrow ridges, ends, lone rocks - empty ones use the nearest basic shape)", Content = _otherSlots, Margin = new Thickness(0, 4, 0, 4) };
        middleStack.Children.Add(more);
        middleStack.Children.Add(new TextBlock { Text = "Cave mouths (rock with a dark opening; put in by hand on the edge)", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 4, 0, 2) });
        middleStack.Children.Add(_mouthSlots);
        middleStack.Children.Add(new TextBlock { Text = "Sample, painted as the Map Editor paints it (height automatic)", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 8, 0, 2) });
        middleStack.Children.Add(new ScrollViewer { Content = _sample, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Disabled });
        var middle = new ScrollViewer { Content = middleStack, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        Grid.SetColumn(middle, 1);
        root.Children.Add(middle);

        // ---- The sheet ----
        var right = new DockPanel { Margin = new Thickness(8, 0, 0, 0) };
        var rightTop = new StackPanel();
        rightTop.Children.Add(new TextBlock { Text = "Tiles (the map's tilesheets)", FontWeight = FontWeights.Bold });
        rightTop.Children.Add(_sheetBox);
        rightTop.Children.Add(_slotInfo);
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

        _kitList.ItemsSource = _objects.MountainKits;
        _kitList.SelectionChanged += (_, _) => RefreshAll();
        _nameBox.TextChanged += (_, _) =>
        {
            if (_refreshing || Kit is not { } kit) return;
            kit.Name = _nameBox.Text;
            _kitList.Items.Refresh();
        };
        _levelBox.SelectionChanged += (_, _) => RefreshAll();
        _sheetBox.ItemsSource = _sheets;
        _sheetBox.SelectionChanged += (_, _) => DrawSheet();
        _sheetBox.SelectedIndex = _sheets.Count > 0 ? 0 : -1;
        _groundPick.Checked += (_, _) => { _autoFill.IsChecked = false; _status.Text = "Click the ground (grass) tile in the sheet."; };
        _autoFill.Checked += (_, _) =>
        {
            _groundPick.IsChecked = false;
            _status.Text = Kit is { GroundTile: < 0 } && Level == 1 ? "Set the ground tile first (left), then drag over the rock tiles." : "Drag over a block of rock tiles in the sheet.";
        };
        _sheetCanvas.MouseLeftButtonDown += Sheet_MouseLeftButtonDown;
        _sheetCanvas.MouseMove += Sheet_MouseMove;
        _sheetCanvas.MouseLeftButtonUp += Sheet_MouseLeftButtonUp;

        _kitList.SelectedItem = _objects.MountainKits.FirstOrDefault(k => k.Id == selectKitId) ?? _objects.MountainKits.FirstOrDefault();
        if (_sheets.Count == 0) _status.Text = "This map has no tilesheet: pick one in the Tileset tab first.";
        RefreshAll();
        Loaded += (_, _) => MountainGuideWindow.ShowFor(this, () => Kit, _tileSource); // the Frame Guide alongside (it stays open after)
    }

    private static Button MakeButton(string text, Action click)
    {
        var b = new Button { Content = text, Padding = new Thickness(6, 2, 6, 2), Margin = new Thickness(0, 2, 4, 2) };
        b.Click += (_, _) => click();
        return b;
    }

    private static TextBlock Note(string text) => new() { Text = text, TextWrapping = TextWrapping.Wrap, Opacity = 0.75, FontSize = 11, Margin = new Thickness(0, 2, 0, 4) };

    // ================= Kits =================

    private void NewKit()
    {
        var kit = new MountainKit { Id = _objects.NextMountainKitId(), Name = $"Mountain Kit {_objects.MountainKits.Count + 1}" };
        _objects.MountainKits.Add(kit);
        _kitList.Items.Refresh();
        _kitList.SelectedItem = kit;
    }

    private void DuplicateKit()
    {
        if (Kit is not { } source) return;
        var copy = source.Clone();
        copy.Id = _objects.NextMountainKitId();
        copy.Name = source.Name + " copy";
        _objects.MountainKits.Add(copy);
        _kitList.Items.Refresh();
        _kitList.SelectedItem = copy;
    }

    private void DeleteKit()
    {
        if (Kit is not { } kit) return;
        if (MessageBox.Show(this, $"Delete \"{kit.Name}\"? Mountains already painted with it stay on the map as they are (ordinary tiles); they just aren't fixed up any more when you paint next to them.",
                "Mountain Kits", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        _objects.MountainKits.Remove(kit);
        _kitList.Items.Refresh();
        _kitList.SelectedItem = _objects.MountainKits.FirstOrDefault();
    }

    // ================= Slots =================

    /// <summary>The picked slot's tiles (made when first needed).</summary>
    private List<int>? SlotTiles(bool make)
    {
        if (Kit is not { } kit) return null;
        switch (_shape)
        {
            case -1: return kit.MouthSouth;
            case -2: return kit.MouthEast;
            case -3: return kit.MouthWest;
        }
        var piece = kit.Pieces.FirstOrDefault(p => p.Level == Level && p.Shape == _shape);
        if (piece is null && make) kit.Pieces.Add(piece = new MountainPiece { Level = Level, Shape = _shape });
        return piece?.Tiles;
    }

    private void RefreshAll()
    {
        _refreshing = true;
        _nameBox.Text = Kit?.Name ?? "";
        _nameBox.IsEnabled = Kit is not null;
        _refreshing = false;
        _groundImage.Source = Kit is { GroundTile: >= 0 } k ? _tileSource(k.GroundTile) : null;
        BuildSlots();
        ShowSlot();
        DrawSample();
        MountainGuideWindow.RefreshOpen(); // the Frame Guide, if open, shows the tiles as they go in
    }

    private void BuildSlots()
    {
        _requiredSlots.Children.Clear();
        _otherSlots.Children.Clear();
        _mouthSlots.Children.Clear();
        foreach (int shape in MountainKit.AllShapes)
            (MountainKit.RequiredShapes.Contains(shape) ? _requiredSlots : _otherSlots).Children.Add(SlotButton(shape));
        foreach (int mouth in new[] { -1, -2, -3 }) _mouthSlots.Children.Add(SlotButton(mouth));
    }

    private FrameworkElement SlotButton(int shape)
    {
        var kit = Kit;
        List<int>? tiles = kit is null ? null : shape switch
        {
            -1 => kit.MouthSouth, -2 => kit.MouthEast, -3 => kit.MouthWest,
            _ => kit.Pieces.FirstOrDefault(p => p.Level == Level && p.Shape == shape)?.Tiles
        };
        var stack = new StackPanel { Orientation = Orientation.Horizontal };
        stack.Children.Add(ShapeDrawing(shape));
        var first = tiles?.FirstOrDefault(t => t >= 0) ?? -1;
        var image = new Image { Width = 32, Height = 32, Margin = new Thickness(4, 0, 0, 0), Source = first >= 0 ? _tileSource(first) : null };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        stack.Children.Add(image);
        if (tiles is { Count: > 1 }) stack.Children.Add(new TextBlock { Text = $"x{tiles.Count}", VerticalAlignment = VerticalAlignment.Bottom, FontSize = 10 });
        bool needed = shape >= 0 && Level == 1 && MountainKit.RequiredShapes.Contains(shape) && (tiles is null || tiles.Count == 0);
        var border = new Border
        {
            Child = stack, Padding = new Thickness(3), Margin = new Thickness(0, 0, 4, 4), Cursor = Cursors.Hand,
            BorderThickness = new Thickness(2),
            BorderBrush = shape == _shape ? Brushes.Gold : needed ? Brushes.IndianRed : Brushes.DimGray,
            ToolTip = SlotName(shape) + (needed ? " - needed, still empty" : "")
        };
        border.MouseLeftButtonDown += (_, _) => { _shape = shape; BuildSlots(); ShowSlot(); };
        return border;
    }

    private static string SlotName(int shape) => shape switch
    {
        -1 => "Cave mouth opening south",
        -2 => "Cave mouth opening east",
        -3 => "Cave mouth opening west",
        _ => MountainKit.ShapeName(shape)
    };

    /// <summary>A 3 x 3 drawing of a shape: the cell in the middle, brown where a neighbour is rock, green where it is ground.</summary>
    internal static FrameworkElement ShapeDrawing(int shape)
    {
        var grid = new UniformGrid { Rows = 3, Columns = 3, Width = 30, Height = 30 };
        var rock = new SolidColorBrush(Color.FromRgb(0x8a, 0x6a, 0x48));
        var grass = new SolidColorBrush(Color.FromRgb(0x3c, 0x8a, 0x3c));
        int[] bits = { MountainKit.NW, MountainKit.N, MountainKit.NE, MountainKit.W, -1, MountainKit.E, MountainKit.SW, MountainKit.S, MountainKit.SE };
        for (int i = 0; i < 9; i++)
        {
            Brush fill = bits[i] == -1 ? Brushes.SaddleBrown : (shape >= 0 ? (shape & bits[i]) != 0 : shape == -1 ? bits[i] != MountainKit.S : shape == -2 ? bits[i] != MountainKit.E : bits[i] != MountainKit.W) ? rock : grass;
            if (bits[i] == -1 && shape < 0) fill = Brushes.Black; // the opening
            grid.Children.Add(new Rectangle { Fill = fill, Stroke = Brushes.Black, StrokeThickness = 0.5 });
        }
        return grid;
    }

    private void ShowSlot()
    {
        _slotTiles.Children.Clear();
        _slotInfo.Text = Kit is null ? "Make a kit first (New)." : (_shape >= 0 ? MountainKit.LevelName(Level) + " - " : "") + SlotName(_shape);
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

    // ================= The sheet =================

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

    private int TileAt(SheetInfo sheet, int col, int row) =>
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

    private void Sheet_MouseMove(object sender, MouseEventArgs e)
    {
        if (_dragStart is null) return;
        ShowDrag(e.GetPosition(_sheetCanvas));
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

    // ================= Auto-fill =================

    /// <summary>The tile's pixels (BGRA), or null.</summary>
    private static uint[]? PixelsOf(BitmapSource? source)
    {
        if (source is null) return null;
        var converted = new FormatConvertedBitmap(source, PixelFormats.Bgra32, null, 0);
        int w = converted.PixelWidth, h = converted.PixelHeight;
        var pixels = new uint[w * h];
        converted.CopyPixels(pixels, w * 4, 0);
        return pixels;
    }

    /// <summary>
    /// Each tile of the block put in the slot its ground shows: the tile cut in 3 x 3; a part is ground when enough of its pixels
    /// (3 in 10 or more) are near a colour of the "outside" tile (level 1: the kit's ground; level 2 / 3: the inside of the level below).
    /// A tile whose middle is ground isn't rock: skipped.
    /// </summary>
    private void AutoFill(MountainKit kit, List<int> block)
    {
        int outside = Level == 1 ? kit.GroundTile : kit.PieceFor(Level - 1, 255)?.Tiles.FirstOrDefault() ?? -1;
        if (outside < 0)
        {
            _status.Text = Level == 1 ? "Set the ground tile first (left): Auto-fill tells ground from rock by it." : $"Give {MountainKit.LevelName(Level - 1)} its Inside tile first: it is what level {Level}'s edges meet.";
            return;
        }
        if (PixelsOf(_tileSource(outside)) is not { } outsidePixels) return;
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
        var counts = new Dictionary<int, int>();
        foreach (int tile in block)
        {
            if (tile == outside) { skipped++; continue; }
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
            bool Rock(int cx, int cy) => total[cx, cy] == 0 || ground[cx, cy] / total[cx, cy] < 0.3; // rock: under 3 pixels in 10 are ground (rim grass is a sparse speckle)
            if (!Rock(1, 1)) { skipped++; continue; }
            int mask = 0;
            if (Rock(1, 0)) mask |= MountainKit.N;
            if (Rock(2, 0)) mask |= MountainKit.NE;
            if (Rock(2, 1)) mask |= MountainKit.E;
            if (Rock(2, 2)) mask |= MountainKit.SE;
            if (Rock(1, 2)) mask |= MountainKit.S;
            if (Rock(0, 2)) mask |= MountainKit.SW;
            if (Rock(0, 1)) mask |= MountainKit.W;
            if (Rock(0, 0)) mask |= MountainKit.NW;
            int shape = MountainKit.Canonical(mask);
            var piece = kit.Pieces.FirstOrDefault(p => p.Level == Level && p.Shape == shape);
            if (piece is null) kit.Pieces.Add(piece = new MountainPiece { Level = Level, Shape = shape });
            if (!piece.Tiles.Contains(tile)) { piece.Tiles.Add(tile); placed++; counts[shape] = counts.GetValueOrDefault(shape) + 1; }
        }
        int missing = Level == 1 ? MountainKit.RequiredShapes.Count(r => kit.PieceFor(1, r) is null) : 0;
        _status.Text = $"Auto-fill: {placed} tile(s) put in {counts.Count} slot(s), {skipped} skipped (ground, or not rock in the middle). Check each slot and fix it - click a wrong tile in a slot to take it out." +
                       (missing > 0 ? $" {missing} basic shape(s) still empty (red)." : "");
        RefreshAll();
    }

    // ================= The sample =================

    private void DrawSample()
    {
        _sample.Children.Clear();
        int h = Sample.Length, w = Sample[0].Length, zoom = Math.Max(1, 32 / Math.Max(_tileW, _tileH)) * 1;
        int cw = _tileW * zoom, ch = _tileH * zoom;
        _sample.Width = w * cw;
        _sample.Height = h * ch;
        if (Kit is not { } kit) return;
        var grid = new int[w, h];
        int rockSeed = kit.PieceFor(1, 255)?.Tiles.FirstOrDefault() ?? kit.Pieces.FirstOrDefault(p => p.Level == 1 && p.Tiles.Count > 0)?.Tiles[0] ?? -1;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                grid[x, y] = Sample[y][x] == '#' ? rockSeed : kit.GroundTile;
        if (rockSeed >= 0)
            kit.Restamp(0, 0, w - 1, h - 1, (x, y) => x < 0 || y < 0 || x >= w || y >= h ? -1 : grid[x, y], (x, y, t) => grid[x, y] = t, autoDepth: true,
                (x, y) => x >= 0 && y >= 0 && x < w && y < h);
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
                else cell = new Rectangle { Width = cw, Height = ch, Fill = Sample[y][x] == '#' ? Brushes.SaddleBrown : new SolidColorBrush(Color.FromRgb(0x3c, 0x8a, 0x3c)) };
                Canvas.SetLeft(cell, x * cw);
                Canvas.SetTop(cell, y * ch);
                _sample.Children.Add(cell);
            }
        if (rockSeed < 0) _sample.Children.Add(new TextBlock { Text = "Give the Inside slot (level 1) a tile to see the sample.", Foreground = Brushes.White, Margin = new Thickness(6) });
    }
}
