using System.Text.Json;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Object Editor > Custom > Open Object Kit: the object's pieces glued together freely, like a paint program (the user,
/// issues.odt 2026-12-21) - no grid, nothing snaps: a piece goes exactly where it is put, to the pixel, overlapping or on top
/// of others. Objects (an Object Kit too), books, containers and floor tiles from the left; Event and Spawn put in an event or
/// a spawn point (hidden in play, part of the object). Zoom with the box or Ctrl + wheel; Ctrl+Z / Ctrl+Y undo and redo,
/// Ctrl+X / Ctrl+C / Ctrl+V cut, copy and paste, Delete, the arrows nudge a pixel (Shift: 8), Page Up / Page Down bring
/// forward and send back. Each direction is a layout of its own - flip and rotate turn the layout (or what is picked).
/// </summary>
public class ObjectKitWindow : Window
{
    private enum Tool { Select, Place, Tile, Event, Spawn }

    private const double Pad = 400; // the kit's corner on the canvas (pieces may go left of it and above it)
    private const double CanvasSize = 1600;

    private readonly WorldObject _kit;
    private readonly ObjectDatabase _objects;
    private readonly SpriteDatabase _sprites;
    private readonly BookDatabase _books;
    private readonly ContainerDatabase _containers;
    private readonly ResourceDatabase _resources;
    private readonly VariableDatabase _variables;
    private readonly StatDatabase _stats;
    private readonly CharacterDatabase? _characters;
    private readonly PoseDatabase? _poses;
    private readonly BitmapSource? _tileset;
    private readonly int _tileW, _tileH;
    private readonly SpriteDirection[] _directions;

    private readonly Canvas _canvas = new() { Width = CanvasSize, Height = CanvasSize, Background = new SolidColorBrush(Color.FromRgb(0x22, 0x22, 0x26)), ClipToBounds = true, Focusable = true };
    private readonly ScaleTransform _scale = new(2, 2);
    private readonly ComboBox _zoomBox = new() { Width = 70, ItemsSource = new[] { "50%", "100%", "200%", "300%", "400%", "600%", "800%" }, SelectedIndex = 2 };
    private readonly ComboBox _dirBox = new() { Width = 110 };
    private readonly StackPanel _props = new();
    private readonly TextBlock _totals = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 8) };
    private readonly TextBlock _status = new() { Opacity = 0.75, Margin = new Thickness(6, 2, 0, 0) };
    private readonly CheckBox _gridBox = new() { Content = "Show the tile grid (to look at - nothing snaps)", Margin = new Thickness(8, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
    private readonly ListBox _objectList = new() { DisplayMemberPath = nameof(Entry.Name) };
    private readonly ListBox _bookList = new() { DisplayMemberPath = nameof(Entry.Name) };
    private readonly ListBox _containerList = new() { DisplayMemberPath = nameof(Entry.Name) };
    private readonly TextBox _search = new() { Margin = new Thickness(0, 0, 0, 4) };
    private readonly Dictionary<Tool, ToggleButtonLike> _toolButtons = new();

    private Tool _tool = Tool.Select;
    private (KitPieceKind Kind, int Id)? _placing;
    private int _placingTile = -1;
    private SpriteDirection _dir = SpriteDirection.South;
    private readonly List<object> _selected = new();
    private readonly Stack<string> _undo = new(), _redo = new();
    private static string? _clipboard; // shared by every Object Kit window (copy in one kit, paste in another)

    // dragging
    private Point _dragStart;
    private List<(object Item, int X, int Y)>? _dragFrom;
    private bool _dragSnapped;
    private Rectangle? _band;

    private ObjectKitLook Look => _kit.Kit!.LookFor(_dir);

    public ObjectKitWindow(WorldObject kit, ObjectDatabase objects, SpriteDatabase sprites, BookDatabase books, ContainerDatabase containers,
        ResourceDatabase resources, VariableDatabase variables, StatDatabase stats, CharacterDatabase? characters, PoseDatabase? poses,
        BitmapSource? tileset, int tileWidth, int tileHeight)
    {
        _kit = kit;
        _kit.Kit ??= new ObjectKitSettings();
        _kit.Kit.LookFor(SpriteDirection.South);
        _objects = objects; _sprites = sprites; _books = books; _containers = containers; _resources = resources; _variables = variables; _stats = stats;
        _characters = characters; _poses = poses; _tileset = tileset;
        _tileW = Math.Max(8, tileWidth); _tileH = Math.Max(8, tileHeight);
        _directions = ProjectSession.IsUltima8
            ? new[] { SpriteDirection.South, SpriteDirection.SouthWest, SpriteDirection.West, SpriteDirection.NorthWest, SpriteDirection.North, SpriteDirection.NorthEast, SpriteDirection.East, SpriteDirection.SouthEast }
            : new[] { SpriteDirection.South, SpriteDirection.West, SpriteDirection.North, SpriteDirection.East };
        Title = $"Object Kit - {kit.Name}";
        Width = 1400; Height = 900;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;

        var root = new Grid { Margin = new Thickness(8) };
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(250) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(300) });
        root.Children.Add(BuildPalette());
        var middle = BuildMiddle(); Grid.SetColumn(middle, 1); root.Children.Add(middle);
        var right = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Content = BuildRight(), Margin = new Thickness(8, 0, 0, 0) };
        Grid.SetColumn(right, 2); root.Children.Add(right);
        Content = root;

        PreviewKeyDown += OnKey;
        Loaded += (_, _) => { Render(); _canvas.Focus(); };
    }

    // ================= The three columns =================

    private UIElement BuildPalette()
    {
        var panel = new DockPanel();
        var tabs = new TabControl();
        _search.TextChanged += (_, _) => FillObjects();
        var objectsTab = new DockPanel();
        DockPanel.SetDock(_search, Dock.Top);
        objectsTab.Children.Add(new TextBlock { Text = "Search:", FontSize = 11 }); DockPanel.SetDock(objectsTab.Children[0], Dock.Top);
        objectsTab.Children.Add(_search);
        objectsTab.Children.Add(_objectList);
        FillObjects();
        tabs.Items.Add(new TabItem { Header = "Objects", Content = objectsTab });
        _bookList.ItemsSource = _books.Books.Select(b => new Entry(b.Id, b.Name)).ToList();
        _containerList.ItemsSource = _containers.Containers.Select(c => new Entry(c.Id, c.Name)).ToList();
        // (the final edition: books and containers are objects - the Objects tab has them; their old tabs only while a project still has some)
        if (_books.Books.Count > 0) tabs.Items.Add(new TabItem { Header = "Books", Content = _bookList });
        if (_containers.Containers.Count > 0) tabs.Items.Add(new TabItem { Header = "Containers", Content = _containerList });
        tabs.Items.Add(new TabItem { Header = "Tiles", Content = BuildTilePicker() });
        _objectList.SelectionChanged += (_, _) => { if (_objectList.SelectedItem is Entry o) StartPlacing(KitPieceKind.Object, o.Id); };
        _bookList.SelectionChanged += (_, _) => { if (_bookList.SelectedItem is Entry o) StartPlacing(KitPieceKind.Book, o.Id); };
        _containerList.SelectionChanged += (_, _) => { if (_containerList.SelectedItem is Entry o) StartPlacing(KitPieceKind.Container, o.Id); };
        panel.Children.Add(tabs);
        return panel;
    }

    private void FillObjects()
    {
        string q = _search.Text.Trim();
        _objectList.ItemsSource = _objects.Objects
            .Where(o => o.Id != _kit.Id && !(o.Type == ObjectType.Custom && ObjectKitSettings.Holds(o, _kit.Id, _objects)))
            .Where(o => q.Length == 0 || o.Name.Contains(q, StringComparison.OrdinalIgnoreCase))
            .OrderBy(o => o.Name).Select(o => new Entry(o.Id, o.Type == ObjectType.Custom ? o.Name + "  (Object Kit)" : o.Name)).ToList();
    }

    private UIElement BuildTilePicker()
    {
        if (_tileset is null) return new TextBlock { Text = "The map's tileset isn't loaded - open a map first.", TextWrapping = TextWrapping.Wrap };
        var image = new Image { Source = _tileset, Stretch = Stretch.None, LayoutTransform = new ScaleTransform(2, 2), HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        var mark = new Rectangle { Stroke = Brushes.Yellow, StrokeThickness = 1, Width = _tileW * 2, Height = _tileH * 2, Visibility = Visibility.Collapsed, IsHitTestVisible = false };
        var holder = new Canvas { Width = _tileset.PixelWidth * 2, Height = _tileset.PixelHeight * 2, Background = Brushes.Transparent };
        holder.Children.Add(image); holder.Children.Add(mark);
        holder.MouseLeftButtonDown += (_, e) =>
        {
            var p = e.GetPosition(holder);
            int cols = Math.Max(1, _tileset.PixelWidth / _tileW), col = (int)(p.X / 2) / _tileW, row = (int)(p.Y / 2) / _tileH;
            if (col >= cols) return;
            _placingTile = row * cols + col;
            Canvas.SetLeft(mark, col * _tileW * 2); Canvas.SetTop(mark, row * _tileH * 2); mark.Visibility = Visibility.Visible;
            SetTool(Tool.Tile);
        };
        return new ScrollViewer { HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Content = holder };
    }

    private UIElement BuildMiddle()
    {
        var dock = new DockPanel();
        var bar = new WrapPanel { Margin = new Thickness(0, 0, 0, 4) };
        foreach (var (tool, label, tip) in new[] {
            (Tool.Select, "Select / move", "Click to pick (Shift: more), drag to move - exactly where you let go; drag on empty space to pick a group."),
            (Tool.Place, "Place", "Click to glue the picked object, book or container exactly there (it keeps placing)."),
            (Tool.Tile, "Tile", "Click to paint the picked floor tile exactly there (the Tiles tab)."),
            (Tool.Event, "Event", "Click to put in an event: hidden in play, part of the object - double-click it to write its script."),
            (Tool.Spawn, "Spawn", "Click to put in a spawn point: it goes wherever the object goes - double-click it to set it up.") })
        {
            var b = new ToggleButtonLike(label, tip, () => SetTool(tool));
            _toolButtons[tool] = b;
            bar.Children.Add(b.Button);
        }
        bar.Children.Add(new ToggleButtonLike("Variables", "This Object Kit's own variables: its events' pickers show them (the Local tab), and in play every copy has its own.", OpenVariables).Button);
        bar.Children.Add(Sep());
        foreach (var (label, act, tip) in new (string, Action, string)[] {
            ("Undo", Undo, "Ctrl+Z"), ("Redo", Redo, "Ctrl+Y"), ("Cut", Cut, "Ctrl+X"), ("Copy", Copy, "Ctrl+C"), ("Paste", Paste, "Ctrl+V"), ("Delete", DeleteSelected, "Delete"),
            ("Forward", () => Reorder(+1), "Page Up: drawn over what it overlaps"), ("Back", () => Reorder(-1), "Page Down: drawn under what it overlaps") })
            bar.Children.Add(Btn(label, act, tip));
        bar.Children.Add(Sep());
        bar.Children.Add(new TextBlock { Text = "Zoom ", VerticalAlignment = VerticalAlignment.Center });
        _zoomBox.SelectionChanged += (_, _) => ApplyZoom();
        bar.Children.Add(_zoomBox);
        _gridBox.Checked += (_, _) => Render(); _gridBox.Unchecked += (_, _) => Render();
        bar.Children.Add(_gridBox);
        DockPanel.SetDock(bar, Dock.Top);
        dock.Children.Add(bar);
        DockPanel.SetDock(_status, Dock.Bottom);
        dock.Children.Add(_status);
        _canvas.LayoutTransform = _scale;
        _canvas.MouseLeftButtonDown += OnDown;
        _canvas.MouseMove += OnMove;
        _canvas.MouseLeftButtonUp += OnUp;
        _canvas.MouseWheel += (_, e) =>
        {
            if ((Keyboard.Modifiers & ModifierKeys.Control) == 0) return;
            _zoomBox.SelectedIndex = Math.Clamp(_zoomBox.SelectedIndex + (e.Delta > 0 ? 1 : -1), 0, _zoomBox.Items.Count - 1);
            e.Handled = true;
        };
        var scroller = new ScrollViewer { HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Content = _canvas };
        scroller.Loaded += (_, _) => { scroller.ScrollToHorizontalOffset((Pad - 60) * _scale.ScaleX); scroller.ScrollToVerticalOffset((Pad - 60) * _scale.ScaleY); };
        dock.Children.Add(scroller);
        SetTool(Tool.Select);
        return dock;
    }

    private UIElement BuildRight()
    {
        var panel = new StackPanel();
        panel.Children.Add(Head("This object"));
        var kitName = new TextBox { Text = _kit.Name, Width = 180 };
        void Rename() { if (kitName.Text.Trim().Length > 0 && kitName.Text.Trim() != _kit.Name) { _kit.Name = kitName.Text.Trim(); Title = $"Object Kit - {_kit.Name}"; } }
        kitName.LostFocus += (_, _) => Rename();
        kitName.KeyDown += (_, e) => { if (e.Key == Key.Enter) { Rename(); e.Handled = true; } };
        panel.Children.Add(Labeled("Name", kitName));
        panel.Children.Add(Note("Its price, owner (Belongs To), weight, Too Heavy, hit points, defense, sprite and events are set in the Object Editor - its sprite is what it is called and shows in a pack or a shop. Its own variables: the Variables button."));
        panel.Children.Add(_totals);
        panel.Children.Add(Head("Direction"));
        panel.Children.Add(Note(ProjectSession.IsUltima8 ? "Ultima 8: a layout for each of 8 directions (South: as built). One left empty uses South's." : "A layout for each of 4 directions (South: as built). One left empty uses South's."));
        _dirBox.ItemsSource = _directions.Select(d => d.ToString()).ToList();
        _dirBox.SelectedIndex = 0;
        _dirBox.SelectionChanged += (_, _) => { _dir = _directions[Math.Max(0, _dirBox.SelectedIndex)]; _selected.Clear(); Render(); };
        panel.Children.Add(Labeled("Editing", _dirBox));
        var from = new ComboBox { Width = 110, ItemsSource = _directions.Select(d => d.ToString()).ToList(), SelectedIndex = 0 };
        var start = Btn("Start from", () =>
        {
            var src = _directions[Math.Max(0, from.SelectedIndex)];
            if (src == _dir) return;
            Snap();
            _kit.Kit!.Looks[_dir] = Clone(_kit.Kit.LookFor(src));
            _selected.Clear(); Render();
        }, "This direction becomes a copy of the one picked - then flip or turn it.");
        var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 2) };
        row.Children.Add(start); row.Children.Add(from);
        panel.Children.Add(row);
        var tools = new WrapPanel();
        tools.Children.Add(Btn("Flip left-right", () => Transform(FlipH), "Mirror the layout (or what is picked) left to right."));
        tools.Children.Add(Btn("Flip top-bottom", () => Transform(FlipV), "Mirror the layout (or what is picked) top to bottom."));
        tools.Children.Add(Btn("Turn 90° clockwise", () => Transform(TurnCw), "Turn the layout (or what is picked) a quarter turn clockwise: each piece faces a quarter turn round too."));
        tools.Children.Add(Btn("Turn 90° counter", () => Transform(TurnCcw), "Turn the layout (or what is picked) a quarter turn counterclockwise."));
        panel.Children.Add(tools);
        panel.Children.Add(Head("Picked"));
        panel.Children.Add(_props);
        var done = new Button { Content = "Done", Padding = new Thickness(16, 4, 16, 4), Margin = new Thickness(0, 14, 0, 0), HorizontalAlignment = HorizontalAlignment.Left };
        done.Click += (_, _) => Close();
        panel.Children.Add(done);
        return panel;
    }

    // ================= Tools =================

    private void SetTool(Tool tool)
    {
        if (tool == Tool.Spawn && (_characters is null || _poses is null)) { _status.Text = "Spawn points need the project's characters - open the Object Editor from the main window."; return; }
        _tool = tool;
        foreach (var (t, b) in _toolButtons) b.SetOn(t == tool);
        _canvas.Cursor = tool == Tool.Select ? Cursors.Arrow : Cursors.Cross;
        _status.Text = tool switch
        {
            Tool.Place => _placing is null ? "Pick an object, book or container on the left." : $"Click to glue {PieceName(_placing.Value.Kind, _placing.Value.Id)} - exactly where you click.",
            Tool.Tile => _placingTile < 0 ? "Pick a tile in the Tiles tab." : $"Click to paint tile {_placingTile}.",
            Tool.Event => "Click to put in an event (hidden in play). Double-click an event to write its script.",
            Tool.Spawn => "Click to put in a spawn point. Double-click it to set it up.",
            _ => "Click to pick, drag to move. Arrows nudge 1 pixel (Shift: 8). Ctrl + wheel zooms."
        };
    }

    private void Select(object item) { _selected.Clear(); _selected.Add(item); Render(); }

    private void StartPlacing(KitPieceKind kind, int id) { _placing = (kind, id); SetTool(Tool.Place); }

    private void ApplyZoom()
    {
        double z = _zoomBox.SelectedIndex switch { 0 => 0.5, 1 => 1, 2 => 2, 3 => 3, 4 => 4, 5 => 6, _ => 8 };
        _scale.ScaleX = _scale.ScaleY = z;
    }

    // ================= Mouse =================

    private (int X, int Y) KitPoint(MouseEventArgs e) { var p = e.GetPosition(_canvas); return ((int)Math.Floor(p.X - Pad), (int)Math.Floor(p.Y - Pad)); }

    private void OnDown(object sender, MouseButtonEventArgs e)
    {
        _canvas.Focus();
        var (x, y) = KitPoint(e);
        var hit = HitTest(x, y);
        if (e.ClickCount == 2 && hit is KitEvent or KitSpawn) { OpenItem(hit!); return; }
        switch (_tool)
        {
            case Tool.Place when _placing is { } p:
            {
                Snap();
                // (b1080: the kit's own copy of the object - shared with no other kit; the user, 2026-12-26)
                int ownId = p.Kind == KitPieceKind.Object ? KitOwnership.OwnPiece(_objects, _kit, p.Id) : p.Id;
                var size = SizeOf(new KitPiece { Kind = p.Kind, Id = ownId });
                var piece = new KitPiece { Kind = p.Kind, Id = ownId, X = x - (int)size.Width / 2, Y = y - (int)size.Height / 2 };
                Look.Pieces.Add(piece);
                Select(piece);
                return;
            }
            case Tool.Tile when _placingTile >= 0:
                Snap();
                var tile = new KitTile { Tile = _placingTile, X = x - _tileW / 2, Y = y - _tileH / 2 };
                Look.Tiles.Add(tile);
                Select(tile);
                return;
            case Tool.Event:
            {
                Snap();
                var ev = new KitEvent { X = x - _tileW / 2, Y = y - _tileH / 2, Event = new GameEvent { Name = "Kit Event " + (Look.Events.Count + 1) } };
                Look.Events.Add(ev);
                Select(ev);
                return;
            }
            case Tool.Spawn:
            {
                Snap();
                var sp = new KitSpawn { X = x - _tileW / 2, Y = y - _tileH / 2 };
                Look.Spawns.Add(sp);
                Select(sp);
                return;
            }
        }
        // Select: pick (Shift: add / take away), then drag what is picked; on empty space, a band.
        if (hit is not null)
        {
            if ((Keyboard.Modifiers & ModifierKeys.Shift) != 0) { if (!_selected.Remove(hit)) _selected.Add(hit); }
            else if (!_selected.Contains(hit)) { _selected.Clear(); _selected.Add(hit); }
            _dragStart = new Point(x, y);
            _dragFrom = _selected.Select(i => (i, PosOf(i).X, PosOf(i).Y)).ToList();
            _dragSnapped = false;
            _canvas.CaptureMouse();
        }
        else
        {
            if ((Keyboard.Modifiers & ModifierKeys.Shift) == 0) _selected.Clear();
            _dragStart = new Point(x, y);
            _band = new Rectangle { Stroke = Brushes.Yellow, StrokeDashArray = new DoubleCollection { 2, 2 }, StrokeThickness = 0.5 };
            _canvas.Children.Add(_band);
            _canvas.CaptureMouse();
        }
        Render();
    }

    private void OnMove(object sender, MouseEventArgs e)
    {
        var (x, y) = KitPoint(e);
        if (_dragFrom is not null && e.LeftButton == MouseButtonState.Pressed)
        {
            int dx = x - (int)_dragStart.X, dy = y - (int)_dragStart.Y;
            if (dx == 0 && dy == 0) return;
            if (!_dragSnapped) { Snap(); _dragSnapped = true; }
            foreach (var (item, fx, fy) in _dragFrom) SetPos(item, fx + dx, fy + dy);
            Render();
        }
        else if (_band is not null)
        {
            double l = Math.Min(x, _dragStart.X), t = Math.Min(y, _dragStart.Y);
            Canvas.SetLeft(_band, l + Pad); Canvas.SetTop(_band, t + Pad);
            _band.Width = Math.Abs(x - _dragStart.X); _band.Height = Math.Abs(y - _dragStart.Y);
        }
        _status.Text = $"x {x}, y {y}" + (_selected.Count > 0 ? $"   -  {_selected.Count} picked" : "");
    }

    private void OnUp(object sender, MouseButtonEventArgs e)
    {
        _canvas.ReleaseMouseCapture();
        if (_band is not null)
        {
            var (x, y) = KitPoint(e);
            var r = new Rect(new Point(_dragStart.X, _dragStart.Y), new Point(x, y));
            foreach (var item in AllItems()) if (r.IntersectsWith(BoundsOf(item)) && !_selected.Contains(item)) _selected.Add(item);
            _canvas.Children.Remove(_band);
            _band = null;
        }
        _dragFrom = null;
        Render();
    }

    private void OpenItem(object item)
    {
        if (item is KitEvent ev)
        {
            Snap();
            _kit.LocalVariables ??= new List<VariableDefinition>();
            ProjectSession.EditingKit = _kit; // its commands can name its own pieces (b905)
            try { new EventEditorWindow(ev.Event, _resources, _variables, _books, _objects, _sprites, _stats, _containers, _kit.LocalVariables) { Owner = this }.ShowDialog(); }
            finally { ProjectSession.EditingKit = null; }
        }
        else if (item is KitSpawn sp && _characters is not null && _poses is not null)
        {
            Snap();
            new SpawnPointWindow(sp.Spawn, _characters, _poses, _sprites, _resources) { Owner = this }.ShowDialog();
        }
        Render();
    }

    // ================= Keys, the edit commands =================

    private void OnKey(object sender, KeyEventArgs e)
    {
        if (e.OriginalSource is TextBox) return;
        bool ctrl = (Keyboard.Modifiers & ModifierKeys.Control) != 0;
        int step = (Keyboard.Modifiers & ModifierKeys.Shift) != 0 ? 8 : 1;
        switch (e.Key)
        {
            case Key.Z when ctrl: Undo(); break;
            case Key.Y when ctrl: Redo(); break;
            case Key.C when ctrl: Copy(); break;
            case Key.X when ctrl: Cut(); break;
            case Key.V when ctrl: Paste(); break;
            case Key.A when ctrl: _selected.Clear(); _selected.AddRange(AllItems()); Render(); break;
            case Key.Delete: DeleteSelected(); break;
            case Key.PageUp: Reorder(+1); break;
            case Key.PageDown: Reorder(-1); break;
            case Key.Left: Nudge(-step, 0); break;
            case Key.Right: Nudge(step, 0); break;
            case Key.Up: Nudge(0, -step); break;
            case Key.Down: Nudge(0, step); break;
            case Key.Escape: _selected.Clear(); SetTool(Tool.Select); Render(); break;
            default: return;
        }
        e.Handled = true;
    }

    private void Nudge(int dx, int dy)
    {
        if (_selected.Count == 0) return;
        Snap();
        foreach (var item in _selected) { var (x, y) = PosOf(item); SetPos(item, x + dx, y + dy); }
        Render();
    }

    private void Snap() { _undo.Push(JsonSerializer.Serialize(_kit.Kit)); _redo.Clear(); if (_undo.Count > 300) TrimUndo(); }

    private void TrimUndo() { var keep = _undo.Take(200).Reverse().ToList(); _undo.Clear(); foreach (var s in keep) _undo.Push(s); }

    private void Undo()
    {
        if (_undo.Count == 0) return;
        _redo.Push(JsonSerializer.Serialize(_kit.Kit));
        _kit.Kit = JsonSerializer.Deserialize<ObjectKitSettings>(_undo.Pop())!;
        _selected.Clear(); Render();
    }

    private void Redo()
    {
        if (_redo.Count == 0) return;
        _undo.Push(JsonSerializer.Serialize(_kit.Kit));
        _kit.Kit = JsonSerializer.Deserialize<ObjectKitSettings>(_redo.Pop())!;
        _selected.Clear(); Render();
    }

    private void Copy()
    {
        if (_selected.Count == 0) return;
        var clip = new ObjectKitLook();
        foreach (var item in _selected)
            switch (item)
            {
                case KitPiece p: clip.Pieces.Add(p); break;
                case KitTile t: clip.Tiles.Add(t); break;
                case KitEvent ev: clip.Events.Add(ev); break;
                case KitSpawn sp: clip.Spawns.Add(sp); break;
            }
        _clipboard = JsonSerializer.Serialize(clip);
        _status.Text = $"Copied {_selected.Count}.";
    }

    private void Cut() { if (_selected.Count == 0) return; Copy(); DeleteSelected(); }

    private void Paste()
    {
        if (_clipboard is null || JsonSerializer.Deserialize<ObjectKitLook>(_clipboard) is not { } clip) return;
        Snap();
        clip.Pieces.RemoveAll(p => p.Kind == KitPieceKind.Object && (p.Id == _kit.Id || _objects.Objects.FirstOrDefault(o => o.Id == p.Id) is { Type: ObjectType.Custom } inner && ObjectKitSettings.Holds(inner, _kit.Id, _objects)));
        _selected.Clear();
        foreach (var p in clip.Pieces) { p.X += 8; p.Y += 8; Look.Pieces.Add(p); _selected.Add(p); }
        foreach (var t in clip.Tiles) { t.X += 8; t.Y += 8; Look.Tiles.Add(t); _selected.Add(t); }
        foreach (var ev in clip.Events) { ev.X += 8; ev.Y += 8; Look.Events.Add(ev); _selected.Add(ev); }
        foreach (var sp in clip.Spawns) { sp.X += 8; sp.Y += 8; Look.Spawns.Add(sp); _selected.Add(sp); }
        _clipboard = JsonSerializer.Serialize(clip); // (pasting again puts the next copy 8 further on)
        Render();
    }

    private void DeleteSelected()
    {
        if (_selected.Count == 0) return;
        Snap();
        foreach (var item in _selected)
            switch (item)
            {
                case KitPiece p: Look.Pieces.Remove(p); break;
                case KitTile t: Look.Tiles.Remove(t); break;
                case KitEvent ev: Look.Events.Remove(ev); break;
                case KitSpawn sp: Look.Spawns.Remove(sp); break;
            }
        _selected.Clear(); Render();
    }

    /// <summary>Drawn over (+1) or under (-1) what it overlaps: its place in its list.</summary>
    private void Reorder(int by)
    {
        var picked = _selected.OfType<KitPiece>().ToList();
        var tiles = _selected.OfType<KitTile>().ToList();
        if (picked.Count == 0 && tiles.Count == 0) return;
        Snap();
        Move(Look.Pieces, picked, by);
        Move(Look.Tiles, tiles, by);
        Render();
    }

    private static void Move<T>(List<T> list, List<T> picked, int by)
    {
        foreach (var item in by > 0 ? picked.OrderByDescending(list.IndexOf) : picked.OrderBy(list.IndexOf))
        {
            int i = list.IndexOf(item), j = Math.Clamp(i + by, 0, list.Count - 1);
            if (i == j) continue;
            list.RemoveAt(i); list.Insert(j, item);
        }
    }

    // ================= Flip and turn =================

    private static SpriteDirection FlipFacingH(SpriteDirection d) => (SpriteDirection)((8 - (int)d) % 8);
    private static SpriteDirection FlipFacingV(SpriteDirection d) => (SpriteDirection)((12 - (int)d) % 8);
    private static SpriteDirection TurnFacing(SpriteDirection d, int quarter) => (SpriteDirection)(((int)d + quarter * 2 + 8) % 8);

    private (Point, SpriteDirection) FlipH(Point c, Point pivot, SpriteDirection f) => (new Point(2 * pivot.X - c.X, c.Y), FlipFacingH(f));
    private (Point, SpriteDirection) FlipV(Point c, Point pivot, SpriteDirection f) => (new Point(c.X, 2 * pivot.Y - c.Y), FlipFacingV(f));
    private (Point, SpriteDirection) TurnCw(Point c, Point pivot, SpriteDirection f) => (new Point(pivot.X - (c.Y - pivot.Y), pivot.Y + (c.X - pivot.X)), TurnFacing(f, 1));
    private (Point, SpriteDirection) TurnCcw(Point c, Point pivot, SpriteDirection f) => (new Point(pivot.X + (c.Y - pivot.Y), pivot.Y - (c.X - pivot.X)), TurnFacing(f, -1));

    /// <summary>Each item's middle moved by the flip or turn round the middle of what is picked (nothing picked: everything); a piece's facing turns with it.</summary>
    private void Transform(Func<Point, Point, SpriteDirection, (Point, SpriteDirection)> how)
    {
        var items = _selected.Count > 0 ? _selected.ToList() : AllItems().ToList();
        if (items.Count == 0) return;
        Snap();
        var all = items.Select(BoundsOf).ToList();
        double l = all.Min(r => r.Left), t = all.Min(r => r.Top), rr = all.Max(r => r.Right), b = all.Max(r => r.Bottom);
        var pivot = new Point((l + rr) / 2, (t + b) / 2);
        foreach (var item in items)
        {
            var r = BoundsOf(item);
            var facing = item is KitPiece p ? p.Facing : SpriteDirection.South;
            var (c, nf) = how(new Point(r.X + r.Width / 2, r.Y + r.Height / 2), pivot, facing);
            if (item is KitPiece piece) piece.Facing = nf;
            var size = BoundsOf(item).Size; // (a piece facing another way may have another picture)
            SetPos(item, (int)Math.Round(c.X - size.Width / 2), (int)Math.Round(c.Y - size.Height / 2));
        }
        Render();
    }

    // ================= Items: where, how big, drawn =================

    private IEnumerable<object> AllItems() => Look.Tiles.Cast<object>().Concat(Look.Pieces).Concat(Look.Events).Concat(Look.Spawns);

    private static (int X, int Y) PosOf(object item) => item switch
    {
        KitPiece p => (p.X, p.Y), KitTile t => (t.X, t.Y), KitEvent ev => (ev.X, ev.Y), KitSpawn sp => (sp.X, sp.Y), _ => (0, 0)
    };

    private static void SetPos(object item, int x, int y)
    {
        switch (item)
        {
            case KitPiece p: p.X = x; p.Y = y; break;
            case KitTile t: t.X = x; t.Y = y; break;
            case KitEvent ev: ev.X = x; ev.Y = y; break;
            case KitSpawn sp: sp.X = x; sp.Y = y; break;
        }
    }

    private Rect BoundsOf(object item)
    {
        var (x, y) = PosOf(item);
        var size = item is KitPiece p ? SizeOf(p) : new Size(_tileW, _tileH);
        int lift = item is KitPiece lp ? lp.Lift * LiftPixels : 0;
        return new Rect(x - lift, y - lift, size.Width, size.Height); // (a lift raises it up and left, as the game draws it)
    }

    private static int LiftPixels => ProjectSession.IsUltima6 ? 0 : 4; // (Ultima 7 and 8: a lift is drawn 4 pixels up)

    private Size SizeOf(KitPiece p)
    {
        if (p.Kind == KitPieceKind.Object && _objects.Objects.FirstOrDefault(o => o.Id == p.Id) is { Type: ObjectType.Custom } inner)
        {
            var r = KitBounds(inner, p.Facing, 0);
            return r.IsEmpty ? new Size(_tileW, _tileH) : new Size(Math.Max(1, r.Right), Math.Max(1, r.Bottom));
        }
        return PictureOf(p) is { } bmp ? new Size(bmp.PixelWidth, bmp.PixelHeight) : new Size(_tileW, _tileH);
    }

    private object? HitTest(int x, int y)
    {
        var pt = new Point(x + 0.5, y + 0.5);
        foreach (var item in Look.Spawns.Cast<object>().Concat(Look.Events).Reverse()) if (BoundsOf(item).Contains(pt)) return item;
        foreach (var item in Enumerable.Reverse(Look.Pieces)) if (BoundsOf(item).Contains(pt)) return item;
        foreach (var item in Enumerable.Reverse(Look.Tiles)) if (BoundsOf(item).Contains(pt)) return item;
        return null;
    }

    private BitmapSource? PictureOf(KitPiece p) => p.Kind switch
    {
        KitPieceKind.Object => _objects.Objects.FirstOrDefault(o => o.Id == p.Id) is { } obj && ObjectLooks.SpriteFor(obj, ObjectLooks.DefaultState(obj) with { Facing = p.Facing }, _sprites) is { } sprite
            && (sprite.Frames.Count > 0 ? sprite.Frames[0].FilePath : sprite.FilePath) is { Length: > 0 } path ? FrameCache.Get(path) : null,
        KitPieceKind.Book => _books.Books.FirstOrDefault(b => b.Id == p.Id) is { } book ? SolidSizeEditor.LoadSpriteFrame(_sprites, book.SpriteGroup, book.SpriteName) : null,
        _ => _containers.Containers.FirstOrDefault(c => c.Id == p.Id) is { } box ? SolidSizeEditor.LoadSpriteFrame(_sprites, box.SpriteGroup, box.SpriteName) : null
    };

    private BitmapSource? TileBitmap(int tile)
    {
        if (_tileset is null || tile < 0) return null;
        int cols = Math.Max(1, _tileset.PixelWidth / _tileW), col = tile % cols, row = tile / cols;
        if ((row + 1) * _tileH > _tileset.PixelHeight) return null;
        return new CroppedBitmap(_tileset, new Int32Rect(col * _tileW, row * _tileH, _tileW, _tileH));
    }

    /// <summary>A nested Object Kit's pieces' bounds (from its corner).</summary>
    private Rect KitBounds(WorldObject kit, SpriteDirection facing, int depth)
    {
        if (kit.Kit is null || depth > 8) return Rect.Empty;
        var look = kit.Kit.LookFor(facing);
        var r = Rect.Empty;
        foreach (var p in look.Pieces) r.Union(new Rect(new Point(p.X - p.Lift * LiftPixels, p.Y - p.Lift * LiftPixels), SizeOf(p)));
        foreach (var t in look.Tiles) r.Union(new Rect(t.X, t.Y, _tileW, _tileH));
        return r;
    }

    private void Render()
    {
        _canvas.Children.Clear();
        if (_gridBox.IsChecked == true)
            for (double gx = Pad % _tileW; gx < CanvasSize; gx += _tileW)
                _canvas.Children.Add(new Line { X1 = gx, Y1 = 0, X2 = gx, Y2 = CanvasSize, Stroke = new SolidColorBrush(Color.FromArgb(40, 255, 255, 255)), StrokeThickness = 0.25 });
        if (_gridBox.IsChecked == true)
            for (double gy = Pad % _tileH; gy < CanvasSize; gy += _tileH)
                _canvas.Children.Add(new Line { X1 = 0, Y1 = gy, X2 = CanvasSize, Y2 = gy, Stroke = new SolidColorBrush(Color.FromArgb(40, 255, 255, 255)), StrokeThickness = 0.25 });
        // the kit's corner
        _canvas.Children.Add(new Line { X1 = Pad - 6, Y1 = Pad, X2 = Pad + 6, Y2 = Pad, Stroke = Brushes.SteelBlue, StrokeThickness = 0.5 });
        _canvas.Children.Add(new Line { X1 = Pad, Y1 = Pad - 6, X2 = Pad, Y2 = Pad + 6, Stroke = Brushes.SteelBlue, StrokeThickness = 0.5 });
        foreach (var t in Look.Tiles) AddImage(TileBitmap(t.Tile), t.X, t.Y);
        foreach (var p in Look.Pieces) DrawPiece(p, 0, 0, 0);
        foreach (var ev in Look.Events) AddMarker(ev.X, ev.Y, "E", Color.FromArgb(150, 230, 140, 30));
        foreach (var sp in Look.Spawns) AddMarker(sp.X, sp.Y, "Sp", Color.FromArgb(150, 60, 190, 90));
        foreach (var item in _selected)
        {
            var r = BoundsOf(item);
            var box = new Rectangle { Width = r.Width + 1, Height = r.Height + 1, Stroke = Brushes.Yellow, StrokeThickness = 0.5, IsHitTestVisible = false };
            Canvas.SetLeft(box, r.X + Pad - 0.5); Canvas.SetTop(box, r.Y + Pad - 0.5);
            _canvas.Children.Add(box);
        }
        ShowProps();
        ShowTotals();
    }

    private void DrawPiece(KitPiece p, int ox, int oy, int depth)
    {
        int x = ox + p.X - p.Lift * LiftPixels, y = oy + p.Y - p.Lift * LiftPixels;
        if (p.Kind == KitPieceKind.Object && _objects.Objects.FirstOrDefault(o => o.Id == p.Id) is { Type: ObjectType.Custom, Kit: not null } inner && depth < 8)
        {
            var look = inner.Kit.LookFor(p.Facing);
            foreach (var t in look.Tiles) AddImage(TileBitmap(t.Tile), x + t.X, y + t.Y);
            foreach (var q in look.Pieces) DrawPiece(q, x, y, depth + 1);
            return;
        }
        if (PictureOf(p) is { } bmp) AddImage(bmp, x, y);
        else AddMarker(x, y, "?", Color.FromArgb(120, 200, 60, 60));
    }

    private void AddImage(BitmapSource? bmp, int x, int y)
    {
        if (bmp is null) return;
        var img = new Image { Source = bmp, Width = bmp.PixelWidth, Height = bmp.PixelHeight, IsHitTestVisible = false };
        RenderOptions.SetBitmapScalingMode(img, BitmapScalingMode.NearestNeighbor);
        Canvas.SetLeft(img, x + Pad); Canvas.SetTop(img, y + Pad);
        _canvas.Children.Add(img);
    }

    private void AddMarker(int x, int y, string text, Color color)
    {
        var box = new Border { Width = _tileW, Height = _tileH, Background = new SolidColorBrush(color), BorderBrush = Brushes.White, BorderThickness = new Thickness(0.5), IsHitTestVisible = false,
            Child = new TextBlock { Text = text, FontSize = Math.Max(5, _tileH / 3.0), Foreground = Brushes.White, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center } };
        Canvas.SetLeft(box, x + Pad); Canvas.SetTop(box, y + Pad);
        _canvas.Children.Add(box);
    }

    // ================= The right column =================

    private string PieceName(KitPieceKind kind, int id) => kind switch
    {
        KitPieceKind.Object => _objects.Objects.FirstOrDefault(o => o.Id == id)?.Name ?? "(deleted object)",
        KitPieceKind.Book => _books.Books.FirstOrDefault(b => b.Id == id)?.Name ?? "(deleted book)",
        _ => _containers.Containers.FirstOrDefault(c => c.Id == id)?.Name ?? "(deleted container)"
    };

    /// <summary>The whole body: its own numbers plus every piece's (Engine/ObjectKitBuilder.cs).</summary>
    public static (double Weight, int Hits, int Defense, int Pieces) Totals(WorldObject kit, ObjectDatabase objects, BookDatabase books, ContainerDatabase containers) =>
        ObjectKitBuilder.Totals(kit, objects, books, containers);

    private void ShowTotals()
    {
        var (w, h, d, n) = Totals(_kit, _objects, _books, _containers);
        var look = Look;
        _totals.Text = $"The whole body (its own + {n} piece{(n == 1 ? "" : "s")}): weight {w:0.##}, hit points {h}, defense {d}. {(_kit.Furniture is { } ? "" : "")}" +
                       $"\nThis direction: {look.Pieces.Count} pieces, {look.Tiles.Count} tiles, {look.Events.Count} events, {look.Spawns.Count} spawn points." +
                       "\nIts own Too Heavy (Object Editor) rules the whole body.";
    }

    private void ShowProps()
    {
        _props.Children.Clear();
        if (_selected.Count == 0) { _props.Children.Add(Note("Nothing picked.")); return; }
        if (_selected.Count > 1) { _props.Children.Add(Note($"{_selected.Count} picked: move them together, flip or turn them, cut, copy or paste them.")); return; }
        var item = _selected[0];
        var (x, y) = PosOf(item);
        switch (item)
        {
            case KitPiece p:
            {
                var obj = p.Kind == KitPieceKind.Object ? _objects.Objects.FirstOrDefault(o => o.Id == p.Id) : null;
                _props.Children.Add(new TextBlock { Text = PieceName(p.Kind, p.Id) + (obj is null ? "" : $"  ({ObjectTypes.Name(obj.Type)})"), FontWeight = FontWeights.Bold, TextWrapping = TextWrapping.Wrap });
                _props.Children.Add(Note("Its own events and settings come with it. In play it names itself when looked at, but it is part of the body: it can't be taken out or destroyed alone."));
                AddPos(item, x, y);
                if (!ProjectSession.IsUltima6) _props.Children.Add(Num("Lift (height)", p.Lift, v => p.Lift = Math.Clamp(v, 0, 15)));
                var facing = new ComboBox { Width = 110, ItemsSource = Enum.GetNames<SpriteDirection>(), SelectedIndex = (int)p.Facing };
                facing.SelectionChanged += (_, _) => { Snap(); p.Facing = (SpriteDirection)Math.Max(0, facing.SelectedIndex); Render(); };
                _props.Children.Add(Labeled("Faces", facing));
                bool opens = obj?.Type == ObjectType.Door || p.Kind == KitPieceKind.Container;
                if (opens) _props.Children.Add(Tri("Starts open", p.StartsOpen, v => p.StartsOpen = v));
                if (opens) _props.Children.Add(Tri("Starts locked", p.StartsLocked, v => p.StartsLocked = v));
                if (obj?.Type == ObjectType.LightSource) _props.Children.Add(Tri("Starts lit", p.StartsLit, v => p.StartsLit = v));
                break;
            }
            case KitTile t:
                _props.Children.Add(new TextBlock { Text = $"Floor tile {t.Tile}", FontWeight = FontWeights.Bold });
                _props.Children.Add(Note("Painted under the pieces; it goes wherever the object goes."));
                AddPos(item, x, y);
                break;
            case KitEvent ev:
            {
                _props.Children.Add(new TextBlock { Text = "Event", FontWeight = FontWeights.Bold });
                _props.Children.Add(Note("Hidden in play, part of the object: it fires for this copy, and its variables are this copy's own."));
                var name = new TextBox { Text = ev.Event.Name, Width = 180 };
                name.LostFocus += (_, _) => { if (name.Text != ev.Event.Name) { Snap(); ev.Event.Name = name.Text; } };
                _props.Children.Add(Labeled("Name", name));
                AddPos(item, x, y);
                _props.Children.Add(Btn("Write its script...", () => OpenItem(ev), "The event's pages and commands (double-click it on the canvas too)."));
                break;
            }
            case KitSpawn sp:
                _props.Children.Add(new TextBlock { Text = "Spawn point", FontWeight = FontWeights.Bold });
                _props.Children.Add(Note("It goes wherever the object goes."));
                AddPos(item, x, y);
                _props.Children.Add(Btn("Set it up...", () => OpenItem(sp), "Who may appear, how often, when (double-click it on the canvas too)."));
                break;
        }
    }

    private void AddPos(object item, int x, int y)
    {
        _props.Children.Add(Num("X (pixels)", x, v => SetPos(item, v, PosOf(item).Y)));
        _props.Children.Add(Num("Y (pixels)", y, v => SetPos(item, PosOf(item).X, v)));
    }

    private FrameworkElement Num(string label, int value, Action<int> set)
    {
        var box = new TextBox { Text = value.ToString(), Width = 70 };
        box.LostFocus += (_, _) => { if (int.TryParse(box.Text, out int v) && v != value) { Snap(); set(v); Render(); } };
        box.KeyDown += (_, e) => { if (e.Key == Key.Enter) { if (int.TryParse(box.Text, out int v) && v != value) { Snap(); set(v); Render(); } e.Handled = true; } };
        return Labeled(label, box);
    }

    private FrameworkElement Tri(string label, bool? value, Action<bool?> set)
    {
        var box = new CheckBox { Content = label + " (dimmed: as its own settings say)", IsThreeState = true, IsChecked = value, Margin = new Thickness(0, 2, 0, 2) };
        box.Click += (_, _) => { Snap(); set(box.IsChecked); };
        return box;
    }

    // ================= Its own variables =================

    /// <summary>The kit's own variables (WorldObject.LocalVariables): declared here, seen in its events' pickers; in play each copy has its own.</summary>
    private void OpenVariables()
    {
        _kit.LocalVariables ??= new List<VariableDefinition>();
        var vars = _kit.LocalVariables;
        var list = new ListBox { Height = 220, Margin = new Thickness(0, 4, 0, 6) };
        var name = new TextBox { Width = 170, Margin = new Thickness(0, 0, 6, 0) };
        var type = new ComboBox { Width = 90, ItemsSource = Enum.GetNames<VariableValueType>(), SelectedIndex = 0 };
        var warn = new TextBlock { Foreground = Brushes.DarkOrange, TextWrapping = TextWrapping.Wrap, FontSize = 11 };
        void Fill(VariableDefinition? pick = null)
        {
            list.ItemsSource = vars.Select(v => $"{v.Name}  ({v.Type})").ToList();
            if (pick is not null) list.SelectedIndex = vars.IndexOf(pick);
            warn.Text = vars.Any(v => _variables.Variables.Any(g => g.Name.Equals(v.Name, StringComparison.OrdinalIgnoreCase)))
                ? "A name that is also in the Variable Editor is that global variable, not the kit's own - give it another name." : "";
        }
        list.SelectionChanged += (_, _) => { if (list.SelectedIndex >= 0) { name.Text = vars[list.SelectedIndex].Name; type.SelectedIndex = (int)vars[list.SelectedIndex].Type; } };
        bool Taken(string n, VariableDefinition? except) => vars.Any(v => v != except && v.Name.Equals(n, StringComparison.OrdinalIgnoreCase));
        var add = new Button { Content = "Add", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 4, 0) };
        add.Click += (_, _) =>
        {
            string n = name.Text.Trim();
            if (n.Length == 0 || Taken(n, null)) return;
            var v = new VariableDefinition { Id = vars.Count == 0 ? 1 : vars.Max(x => x.Id) + 1, Name = n, Type = (VariableValueType)Math.Max(0, type.SelectedIndex) };
            vars.Add(v); Fill(v);
        };
        var change = new Button { Content = "Rename / retype", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 4, 0) };
        change.Click += (_, _) =>
        {
            if (list.SelectedIndex < 0) return;
            var v = vars[list.SelectedIndex]; string n = name.Text.Trim();
            if (n.Length == 0 || Taken(n, v)) return;
            v.Name = n; v.Type = (VariableValueType)Math.Max(0, type.SelectedIndex); Fill(v);
        };
        var delete = new Button { Content = "Delete", Padding = new Thickness(8, 2, 8, 2) };
        delete.Click += (_, _) => { if (list.SelectedIndex >= 0) { vars.RemoveAt(list.SelectedIndex); Fill(); } };
        var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 4) };
        row.Children.Add(name); row.Children.Add(type);
        var buttons = new StackPanel { Orientation = Orientation.Horizontal };
        buttons.Children.Add(add); buttons.Children.Add(change); buttons.Children.Add(delete);
        var panel = new StackPanel { Margin = new Thickness(10) };
        panel.Children.Add(Note("This Object Kit's own variables. Its events' Set Variable, Set Switch, Conditional Branch and conditions show them in the Local tab. In play every copy of the kit has its own - ten mirrors, ten counts. A name also in the Variable Editor is that global variable instead."));
        panel.Children.Add(list); panel.Children.Add(row); panel.Children.Add(buttons); panel.Children.Add(warn);
        Fill();
        new Window { Title = $"{_kit.Name}: its own variables", Width = 440, Height = 440, Owner = this, WindowStartupLocation = WindowStartupLocation.CenterOwner, Content = panel }.ShowDialog();
    }

    // ================= Small helpers =================

    private static ObjectKitLook Clone(ObjectKitLook look) => JsonSerializer.Deserialize<ObjectKitLook>(JsonSerializer.Serialize(look))!;
    private static TextBlock Head(string text) => new() { Text = text, FontWeight = FontWeights.Bold, FontSize = 14, Margin = new Thickness(0, 10, 0, 2) };
    private static TextBlock Note(string text) => new() { Text = text, TextWrapping = TextWrapping.Wrap, FontSize = 11, Opacity = 0.75, Margin = new Thickness(0, 2, 0, 4) };
    private static Border Sep() => new() { Width = 10 };

    private static FrameworkElement Labeled(string label, FrameworkElement control)
    {
        var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 2) };
        row.Children.Add(new TextBlock { Text = label, Width = 100, VerticalAlignment = VerticalAlignment.Center });
        row.Children.Add(control);
        return row;
    }

    private static Button Btn(string text, Action click, string tip)
    {
        var b = new Button { Content = text, Padding = new Thickness(6, 2, 6, 2), Margin = new Thickness(0, 0, 4, 4), ToolTip = tip };
        b.Click += (_, _) => click();
        return b;
    }

    private sealed record Entry(int Id, string Name);

    /// <summary>A button that stays lit while its tool is on.</summary>
    private sealed class ToggleButtonLike
    {
        public readonly Button Button;
        public ToggleButtonLike(string text, string tip, Action click)
        {
            Button = new Button { Content = text, Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 4, 4), ToolTip = tip };
            Button.Click += (_, _) => click();
        }
        public void SetOn(bool on)
        {
            Button.FontWeight = on ? FontWeights.Bold : FontWeights.Normal;
            if (on) { Button.Background = new SolidColorBrush(Color.FromRgb(0x3a, 0x6e, 0xa5)); Button.Foreground = Brushes.White; }
            else { Button.ClearValue(Control.BackgroundProperty); Button.ClearValue(Control.ForegroundProperty); }
        }
    }
}

/// <summary>
/// Tools > Object Kits: the project's Object Kits (objects of type Custom) in a list - New makes one, Open opens its Object Kit
/// (the free-paint gluing window), its name is changed here; its price, owner, weight, sprite, hit points and events are the
/// Object Editor's. Not in Ultima 5 mode (MainWindow.ApplyUltima5Tools).
/// </summary>
public class ObjectKitsListWindow : Window
{
    public ObjectKitsListWindow(ObjectDatabase objects, Func<WorldObject, Window> openKit, Func<WorldObject, int>? placedCopies = null)
    {
        Title = "Object Kits";
        Width = 460; Height = 520;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        var list = new ListBox { DisplayMemberPath = nameof(WorldObject.Name), Margin = new Thickness(0, 4, 0, 6) };
        var name = new TextBox { Width = 220, Margin = new Thickness(0, 0, 6, 0) };
        void Fill(WorldObject? pick = null)
        {
            list.ItemsSource = objects.Objects.Where(o => o.Type == ObjectType.Custom && o.OwnerKitId == 0).OrderBy(o => o.Name).ToList(); // (a kit's own pieces are under it)
            if (pick is not null) list.SelectedItem = pick;
        }
        list.SelectionChanged += (_, _) => name.Text = (list.SelectedItem as WorldObject)?.Name ?? "";
        void Open() { if (list.SelectedItem is WorldObject kit) { openKit(kit).ShowDialog(); Fill(kit); } }
        list.MouseDoubleClick += (_, _) => Open();
        var newButton = new Button { Content = "New Object Kit", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 6, 0) };
        newButton.Click += (_, _) =>
        {
            var kit = objects.CreateNew();
            kit.Type = ObjectType.Custom; kit.TypeChosen = true; kit.Name = $"Object Kit {objects.Objects.Count(o => o.Type == ObjectType.Custom)}";
            kit.Kit = new ObjectKitSettings();
            Fill(kit);
            Open();
        };
        var openButton = new Button { Content = "Open...", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 6, 0) };
        openButton.Click += (_, _) => Open();
        var rename = new Button { Content = "Rename", Padding = new Thickness(8, 2, 8, 2) };
        WorldObject? renaming = null; // (the kit picked when its name is typed: the list may lose the pick while typing)
        list.SelectionChanged += (_, _) => { if (list.SelectedItem is WorldObject k) renaming = k; };
        void DoRename() { if ((list.SelectedItem as WorldObject ?? renaming) is { } kit && name.Text.Trim().Length > 0) { kit.Name = name.Text.Trim(); Fill(kit); } }
        rename.Click += (_, _) => DoRename();
        name.KeyDown += (_, e) => { if (e.Key == System.Windows.Input.Key.Enter) { DoRename(); e.Handled = true; } };
        var delete = new Button { Content = "Delete", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 6, 0) };
        delete.Click += (_, _) =>
        {
            if (list.SelectedItem is not WorldObject kit) return;
            int copies = placedCopies?.Invoke(kit) ?? 0;
            string more = copies > 0 ? $"\n\n{copies} cop{(copies == 1 ? "y is" : "ies are")} placed on maps: they show as deleted objects in the Map Editor and are left out of the game." : "";
            if (MessageBox.Show(this, $"Delete the Object Kit \"{kit.Name}\"?{more}", "Delete Object Kit", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
            objects.Objects.Remove(kit);
            Fill();
        };
        // Copy / Paste (the user, 2026-12-26): the pasted kit is a new one with its own pieces - its own prefab, apart from the original
        var copyButton = new Button { Content = "Copy", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 6, 0),
            ToolTip = "Copy this Object Kit - Paste then makes a new one from it with its own pieces (its own prefab, apart from this one)." };
        copyButton.Click += (_, _) => { if (list.SelectedItem is WorldObject kit) { ObjectClipboard.Copy(kit); Title = $"Object Kits - copied \"{kit.Name}\""; } };
        var pasteButton = new Button { Content = "Paste", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 6, 0),
            ToolTip = "A new Object Kit made from the one copied: \"<name> (copy)\" - its own pieces; change it freely, the original stays as it is." };
        pasteButton.Click += (_, _) => { if (ObjectClipboard.Paste(objects) is { } pasted) Fill(pasted); };
        var buttons = new StackPanel { Orientation = Orientation.Horizontal };
        buttons.Children.Add(newButton); buttons.Children.Add(openButton); buttons.Children.Add(copyButton); buttons.Children.Add(pasteButton); buttons.Children.Add(delete);
        var naming = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 6) };
        naming.Children.Add(name); naming.Children.Add(rename);
        var panel = new DockPanel { Margin = new Thickness(10) };
        var top = new StackPanel();
        top.Children.Add(new TextBlock { Text = "Objects built from other objects glued together (Ultima 6, 7 and 8). Their price, owner, weight, sprite, hit points and events are set in the Object Editor; they are placed on maps in Objects mode.", TextWrapping = TextWrapping.Wrap, FontSize = 11, Opacity = 0.75, Margin = new Thickness(0, 0, 0, 6) });
        top.Children.Add(buttons);
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(naming, Dock.Bottom);
        panel.Children.Add(top); panel.Children.Add(naming); panel.Children.Add(list);
        Content = panel;
        Fill();
    }
}
