using System.Collections.ObjectModel;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 6 projects only: the HUD Editor, in place of the PaperDoll Editor. The game's whole screen - a frame drawn in
/// the Sprite Editor - and its pieces placed on it with their size: where the world shows, the text area, the panel
/// (inventory or portrait and stats, one member at a time, in the same place), the command buttons, your own buttons,
/// compass, sun and moons, date. Several HUDs (issues.odt 2026-11-30): the default one (System Settings' Ultima6.Hud, bold with a
/// star) is the game's; the others (Ultima6.OtherHuds) are for a title screen (System Settings > Title Screen > HUD) and the like.
/// </summary>
public sealed partial class HudEditorWindow : Window
{
    private HudDesign _hud;
    private readonly Ultima6Settings _u6;
    private readonly ListBox _hudList = new() { Height = 120, Margin = new Thickness(0, 4, 0, 4) };
    private readonly SpriteDatabase _sprites;
    private readonly StatDatabase _stats;
    private readonly ResourceDatabase _resources;
    private readonly BookDatabase _books;
    private readonly ObjectDatabase _objects;
    private readonly ContainerDatabase _containers;
    private readonly VariableDatabase _variables;
    private readonly Canvas _canvas = new() { Background = new SolidColorBrush(Color.FromRgb(0x1c, 0x1c, 0x1c)), ClipToBounds = true, Focusable = true };
    private readonly ListBox _pieceList = new() { Height = 220, Margin = new Thickness(0, 4, 0, 4) };
    private readonly StackPanel _props = new();
    private readonly StackPanel _hudProps = new();
    private readonly ComboBox _zoomBox = new() { Width = 60, ItemsSource = new[] { 1, 2, 3, 4 }, SelectedItem = 2 };
    private readonly ComboBox _viewBox = new() { Width = 230, DisplayMemberPath = "Display" }; // (b1190: every view - Inventory, Portrait and stats, the maker's own)
    private int _shownViewId;
    private readonly CheckBox _showNames = new() { Content = "Show names", IsChecked = true, Margin = new Thickness(10, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBlock _status = new() { TextWrapping = TextWrapping.Wrap, FontSize = 11, Margin = new Thickness(0, 6, 0, 0) };
    private int _selectedId = -1;
    private bool _refreshing;
    // b1189: the editor's own - pieces hidden while designing (never saved: all shown again when the editor closes), and Undo / Redo
    private readonly HashSet<int> _hiddenIds = new();
    private readonly LinkedList<string> _undo = new();
    private readonly Stack<string> _redo = new();
    private string _lastJson = "";
    private bool _restoring;
    private const int UndoSteps = 50;
    private (Point Start, int X, int Y)? _drag;
    private (Point Start, int Width, int Height)? _resize;

    private int Zoom => _zoomBox.SelectedItem is int z ? z : 2;
    private HudPanelView ShownView => _shownViewId == 1 ? HudPanelView.Portrait : _shownViewId == 0 ? HudPanelView.Inventory : HudPanelView.Always;
    private int ShownCustom => _shownViewId >= HudDesign.FirstCustomViewId ? _shownViewId : 0;
    private HudPiece? Piece => _hud.Piece(_selectedId);

    public HudEditorWindow(Ultima6Settings u6, SpriteDatabase sprites, StatDatabase stats, ResourceDatabase resources, BookDatabase books, ObjectDatabase objects,
        ContainerDatabase containers, VariableDatabase variables)
    {
        _u6 = u6;
        _hud = u6.Hud;
        _sprites = sprites;
        _stats = stats;
        _resources = resources;
        _books = books;
        _objects = objects;
        _containers = containers;
        _variables = variables;
        Title = $"HUD Editor (Ultima 6) [{BuildInfo.CurrentBuild}]";
        Width = 1360;
        Height = 860;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;

        var root = new Grid { Margin = new Thickness(8) };
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(260) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(380) });

        // ---- The HUD itself ----
        var left = new StackPanel { Margin = new Thickness(0, 0, 8, 0) };
        // ---- The HUDs: the default (the game's) and the others (a title screen...) ----
        left.Children.Add(new TextBlock { Text = "HUDs", FontWeight = FontWeights.Bold });
        left.Children.Add(_hudList);
        var hudButtons = new WrapPanel();
        hudButtons.Children.Add(MakeButton("New HUD", NewHud));
        hudButtons.Children.Add(MakeButton("Rename", RenameHud));
        hudButtons.Children.Add(MakeButton("Delete", DeleteHud));
        hudButtons.Children.Add(MakeButton("Make Default", MakeDefaultHud));
        left.Children.Add(hudButtons);
        left.Children.Add(Note("The default HUD (bold, with a star) is the one the game plays on. Make others for a title screen: pictures, words (Labels) and Custom Buttons - " +
                               "each button's look, its look under the mouse and while pressed, and its event (Ultima 6 tab > Scenes: Title Menu Action starts the game, Journey Onward...; scenes for an introduction or making a character). " +
                               "Then pick it in System Settings > Title Screen > HUD. A game can't be built or tested without a default HUD (a Game View on it)."));
        _hudList.SelectionChanged += (_, _) =>
        {
            if (_refreshing || _hudList.SelectedItem is not ListBoxItem { Tag: HudDesign picked } || ReferenceEquals(picked, _hud)) return;
            ShowHud(picked);
        };
        left.Children.Add(new TextBlock { Text = "The HUD", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 10, 0, 0) });
        left.Children.Add(Note("The whole screen: its frame is a picture you draw in the Sprite Editor (any Paperdoll folder), the size of the screen. Pieces go on it. The event command Change HUD Frame swaps the game HUD's frame in play."));
        left.Children.Add(_hudProps);
        left.Children.Add(MakeButton(ProjectSession.IsUltima5 ? "Ultima 5 starter layout" : "Ultima 6 starter layout", StarterLayout));
        left.Children.Add(Note("Puts the pieces where Ultima 6 has them (Nuvie): the world at 8,8 (160 x 160), the panel at 176,8, the messages at 176,112, the ten command buttons at 8,176 with the date over them. Pieces already there stay; move anything anywhere."));
        if (ProjectSession.IsAppleIIgs) // Ultima 6 Apple IIgs mode: the screen that asks for another floppy
            left.Children.Add(MakeButton("Disk Swap screen (Apple IIgs, Commodore 64)...", () => new DiskSwapScreenWindow(_u6.Hud.DiskSwap, _sprites, _resources) { Owner = this }.ShowDialog()));
        Grid.SetColumn(left, 0);
        root.Children.Add(new ScrollViewer { Content = left, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        Grid.SetColumn((UIElement)root.Children[^1], 0);

        // ---- Toolbox and canvas ----
        var middle = new DockPanel();
        var top = new StackPanel();
        foreach (var (label, group) in new[]
        {
            ("Screen:", new[] { HudPieceKind.GameView, HudPieceKind.TextArea, HudPieceKind.Panel, HudPieceKind.Picture }),
            ("Panel:", new[] { HudPieceKind.BodySlot, HudPieceKind.CarriedItems, HudPieceKind.CharacterSprite, HudPieceKind.Weights, HudPieceKind.Portrait, HudPieceKind.Stats, HudPieceKind.MemberName, HudPieceKind.CombatMode }),
            ("Buttons:", new[] { HudPieceKind.CommandButton, HudPieceKind.CustomButton }),
            ("Extras:", new[] { HudPieceKind.Compass, HudPieceKind.SunMoon, HudPieceKind.DateText, HudPieceKind.Label, HudPieceKind.PartyList })
        })
        {
            var toolbox = new WrapPanel { Margin = new Thickness(0, 0, 0, 2) };
            toolbox.Children.Add(new TextBlock { Text = label, Width = 70, FontWeight = FontWeights.Bold, VerticalAlignment = VerticalAlignment.Center });
            foreach (var kind in group)
            {
                var k = kind;
                var button = MakeButton(HudPiece.KindName(kind), () => AddPiece(k));
                button.ToolTip = KindHelp(kind);
                toolbox.Children.Add(button);
            }
            top.Children.Add(toolbox);
        }
        var tools = new WrapPanel { Margin = new Thickness(0, 0, 0, 4) };
        tools.Children.Add(new TextBlock { Text = "Zoom", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 4, 0) });
        tools.Children.Add(_zoomBox);
        tools.Children.Add(new TextBlock { Text = "Panel shows:", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(12, 0, 4, 0) });
        tools.Children.Add(_viewBox);
        tools.Children.Add(MakeButton("Add view", AddView));
        tools.Children.Add(MakeButton("Rename", RenameView));
        tools.Children.Add(MakeButton("Delete", DeleteView));
        tools.Children.Add(MakeButton("Keys...", SetViewKeys));
        tools.Children.Add(MakeButton("Default", MakeViewDefault));
        tools.Children.Add(_showNames);
        top.Children.Add(tools);
        top.Children.Add(Note("Click a piece to pick it; drag to move it, drag its corner to size it. Arrows: 1px (Shift: 8px). Delete: remove. Ctrl+D: duplicate. " +
                              "The panel shows one member at a time: inventory pieces (body slots, carried items) or portrait pieces (portrait, stats) - \"Panel shows\" switches which you see here; in play the player switches (1-9 picks the member)."));
        DockPanel.SetDock(top, Dock.Top);
        middle.Children.Add(top);
        DockPanel.SetDock(_status, Dock.Bottom);
        middle.Children.Add(_status);
        middle.Children.Add(new ScrollViewer { Content = _canvas, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        Grid.SetColumn(middle, 1);
        root.Children.Add(middle);

        // ---- Pieces ----
        var right = new StackPanel { Margin = new Thickness(8, 0, 0, 0) };
        right.Children.Add(new TextBlock { Text = "Pieces (top of the list = drawn at the back)", FontWeight = FontWeights.Bold });
        var buttons = new WrapPanel();
        buttons.Children.Add(MakeButton("Duplicate", DuplicatePiece));
        buttons.Children.Add(MakeButton("Delete", DeletePiece));
        buttons.Children.Add(MakeButton("Backward", () => MovePiece(-1)));
        buttons.Children.Add(MakeButton("Forward", () => MovePiece(1)));
        buttons.Children.Add(MakeButton("Lock / Unlock", ToggleLock));
        buttons.Children.Add(MakeButton("Lock all", () => LockAll(true)));
        buttons.Children.Add(MakeButton("Unlock all", () => LockAll(false)));
        buttons.Children.Add(MakeButton("Hide / Show", ToggleHidden));
        buttons.Children.Add(MakeButton("Show all", () => { _hiddenIds.Clear(); RefreshList(); Redraw(); }));
        buttons.Children.Add(MakeButton("Undo", Undo));
        buttons.Children.Add(MakeButton("Redo", Redo));
        right.Children.Add(buttons);
        right.Children.Add(Note("Lock: the piece can't be dragged, nudged or resized here (its settings still change). Hide: only here, while you design - " +
            "the game still shows it, and every piece is shown again when the HUD Editor closes. Ctrl+Z undoes, Ctrl+Y or Ctrl+Shift+Z redoes (50 steps)."));
        right.Children.Add(_pieceList);
        right.Children.Add(_props);
        var rightScroll = new ScrollViewer { Content = right, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        Grid.SetColumn(rightScroll, 2);
        root.Children.Add(rightScroll);
        Content = root;

        _pieceList.SelectionChanged += (_, _) =>
        {
            if (_refreshing) return;
            _selectedId = _pieceList.SelectedItem is HudPiece p ? p.Id : -1;
            ShowProps();
            Redraw();
        };
        _zoomBox.SelectionChanged += (_, _) => Redraw();
        _viewBox.SelectionChanged += (_, _) =>
        {
            if (_refreshing || _viewBox.SelectedItem is not ViewChoice v) return;
            _shownViewId = v.Id;
            Redraw();
        };
        _showNames.Click += (_, _) => Redraw();
        _canvas.MouseLeftButtonDown += Canvas_MouseLeftButtonDown;
        _canvas.MouseMove += Canvas_MouseMove;
        _canvas.MouseLeftButtonUp += (_, _) =>
        {
            if (_drag is null && _resize is null) return;
            _drag = null;
            _resize = null;
            _canvas.ReleaseMouseCapture();
            ShowProps();
            Track(); // (the whole drag: one step to undo)
        };
        var menu = new ContextMenu();
        var lockItem = new MenuItem();
        lockItem.Click += (_, _) => ToggleLock();
        var hideItem = new MenuItem { Header = "Hide here (the editor only)" };
        hideItem.Click += (_, _) => ToggleHidden();
        menu.Items.Add(lockItem);
        menu.Items.Add(hideItem);
        menu.Opened += (_, _) => lockItem.Header = Piece is { Locked: true } ? "Unlock" : "Lock";
        _canvas.MouseRightButtonDown += (_, e) =>
        {
            var at = e.GetPosition(_canvas);
            if (PieceAt(new Point(at.X / Zoom, at.Y / Zoom)) is { } hit && hit.Id != _selectedId) Select(hit.Id);
        };
        _canvas.ContextMenu = menu;
        Closed += (_, _) => _hiddenIds.Clear(); // (hidden only while designing)
        PreviewKeyDown += Window_PreviewKeyDown;

        RefreshHudList();
        ShowHudProps();
        RefreshList();
        RefreshViews();
        _lastJson = HudJson();
        Redraw();
    }

    // ---------- The panel's views (b1190): Inventory, Portrait and stats, and the maker's own - each its keys; one the default ----------

    private sealed record ViewChoice(int Id, string Display);

    private int MostViews => ProjectSession.IsAppleIIgs || ProjectSession.IsMega65 ? 4 : int.MaxValue;

    private void RefreshViews()
    {
        _refreshing = true;
        var list = _hud.AllViews().Select(v => new ViewChoice(v.Id, v.Name + (v.Keys.Length > 0 ? $"   [{v.Keys}]" : "") + (v.Id == _hud.DefaultView ? "   (default)" : ""))).ToList();
        if (!list.Any(v => v.Id == _shownViewId)) _shownViewId = 0;
        _viewBox.ItemsSource = list;
        _viewBox.SelectedItem = list.First(v => v.Id == _shownViewId);
        _refreshing = false;
    }

    private void ShowView(int id)
    {
        _shownViewId = id;
        RefreshViews();
    }

    private string? AskName(string title, string current)
    {
        var box = new TextBox { Text = current, Width = 260, Margin = new Thickness(0, 6, 0, 8) };
        var ok = new Button { Content = "OK", IsDefault = true, Width = 70, Margin = new Thickness(0, 0, 6, 0) };
        var cancel = new Button { Content = "Cancel", IsCancel = true, Width = 70 };
        var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        row.Children.Add(ok); row.Children.Add(cancel);
        var panel = new StackPanel { Margin = new Thickness(12) };
        panel.Children.Add(new TextBlock { Text = "Its name:" }); panel.Children.Add(box); panel.Children.Add(row);
        var w = new Window { Title = title, Content = panel, SizeToContent = SizeToContent.WidthAndHeight, ResizeMode = ResizeMode.NoResize, Owner = this, WindowStartupLocation = WindowStartupLocation.CenterOwner };
        ok.Click += (_, _) => w.DialogResult = true;
        w.Loaded += (_, _) => { box.Focus(); box.SelectAll(); };
        return w.ShowDialog() == true && box.Text.Trim().Length > 0 ? box.Text.Trim() : null;
    }

    private void AddView()
    {
        if (_hud.AllViews().Count() >= MostViews)
        {
            MessageBox.Show(this, $"An Apple IIgs or MEGA65 game has at most {MostViews} panel views.", "HUD Editor", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        if (AskName("Add a panel view", $"View {_hud.CustomViews.Count + 1}") is not { } name) return;
        var view = new HudPanelViewDef { Id = _hud.NextViewId(), Name = name };
        _hud.CustomViews.Add(view);
        ShowView(view.Id);
        _status.Text = $"\"{name}\" added: pick a panel piece and set its \"Shows in view\" to it, then give the view its keys (Keys...).";
        Redraw();
    }

    private void RenameView()
    {
        var current = _hud.AllViews().First(v => v.Id == _shownViewId);
        if (AskName("Rename the panel view", current.Name) is not { } name) return;
        if (_shownViewId == 0) _hud.InventoryViewName = name;
        else if (_shownViewId == 1) _hud.PortraitViewName = name;
        else _hud.CustomViews.First(v => v.Id == _shownViewId).Name = name;
        RefreshViews();
        ShowProps();
        Redraw();
    }

    private void DeleteView()
    {
        if (_shownViewId < HudDesign.FirstCustomViewId)
        {
            MessageBox.Show(this, "The inventory and the portrait and stats are the game's own views - they can be renamed and given keys, not deleted. " +
                "(So there is always a panel view.)", "HUD Editor", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        var view = _hud.CustomViews.First(v => v.Id == _shownViewId);
        if (MessageBox.Show(this, $"Delete the view \"{view.Name}\"? Its pieces go back to their own views.", "HUD Editor", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        _hud.CustomViews.Remove(view);
        foreach (var p in _hud.Pieces.Where(p => p.ViewId == view.Id)) p.ViewId = 0;
        if (_hud.DefaultView == view.Id) _hud.DefaultView = 0;
        ShowView(0);
        ShowProps();
        Redraw();
    }

    private void MakeViewDefault()
    {
        _hud.DefaultView = _shownViewId;
        _status.Text = "The game starts with this view, and shows it again after resting.";
        RefreshViews();
        Redraw();
    }

    /// <summary>The view's keys: up to three pressed together (Ctrl, Shift, Alt and a key), the other views' shown; none - Clear.</summary>
    private void SetViewKeys()
    {
        var current = _hud.AllViews().First(v => v.Id == _shownViewId);
        string keys = current.Keys;
        var shown = new TextBlock { FontSize = 18, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 8, 0, 8), Text = keys.Length > 0 ? keys : "(none)" };
        var others = new TextBlock { TextWrapping = TextWrapping.Wrap, FontSize = 11, Opacity = 0.8,
            Text = "The other views' keys:\n" + string.Join("\n", _hud.AllViews().Where(v => v.Id != _shownViewId).Select(v => $"  {v.Name}: {(v.Keys.Length > 0 ? v.Keys : "(none)")}")) };
        var warn = new TextBlock { Foreground = Brushes.IndianRed, TextWrapping = TextWrapping.Wrap, FontSize = 11 };
        var ok = new Button { Content = "OK", Width = 70, Margin = new Thickness(0, 0, 6, 0) };
        var clear = new Button { Content = "Clear", Width = 70, Margin = new Thickness(0, 0, 6, 0) };
        var cancel = new Button { Content = "Cancel", IsCancel = true, Width = 70 };
        var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 8, 0, 0) };
        row.Children.Add(ok); row.Children.Add(clear); row.Children.Add(cancel);
        var panel = new StackPanel { Margin = new Thickness(12), Width = 340 };
        panel.Children.Add(new TextBlock { Text = $"Press the keys that show \"{current.Name}\" in the game - up to three together (Ctrl, Shift, Alt and one key), e.g. Ctrl+Shift+K.", TextWrapping = TextWrapping.Wrap });
        panel.Children.Add(shown); panel.Children.Add(warn); panel.Children.Add(others); panel.Children.Add(row);
        var w = new Window { Title = "Panel view keys", Content = panel, SizeToContent = SizeToContent.WidthAndHeight, ResizeMode = ResizeMode.NoResize, Owner = this, WindowStartupLocation = WindowStartupLocation.CenterOwner };
        w.PreviewKeyDown += (_, e) =>
        {
            var key = e.Key == Key.System ? e.SystemKey : e.Key;
            if (key == Key.Escape) return;
            string combo = HudKeyCombo.Of(Keyboard.Modifiers, key);
            if (combo.Length == 0) { e.Handled = true; return; }
            var taken = _hud.AllViews().FirstOrDefault(v => v.Id != _shownViewId && string.Equals(v.Keys, combo, StringComparison.OrdinalIgnoreCase));
            warn.Text = taken.Name is { } tn && taken.Keys is { Length: > 0 } ? $"{combo} already shows \"{tn}\"." : "";
            if (warn.Text.Length == 0) { keys = combo; shown.Text = combo; }
            e.Handled = true;
        };
        ok.Click += (_, _) => w.DialogResult = true;
        clear.Click += (_, _) => { keys = ""; w.DialogResult = true; };
        if (w.ShowDialog() != true) return;
        if (_shownViewId == 0) _hud.InventoryKeys = keys;
        else if (_shownViewId == 1) _hud.PortraitKeys = keys;
        else _hud.CustomViews.First(v => v.Id == _shownViewId).Keys = keys;
        RefreshViews();
        Redraw();
    }

    // ---------- Lock, hide, Undo / Redo (b1189) ----------

    private string HudJson() => System.Text.Json.JsonSerializer.Serialize(_hud);

    /// <summary>After a change: the HUD as it was before it kept to undo (not in the middle of a drag - the whole drag is one step).</summary>
    private void Track()
    {
        if (_restoring || _drag is not null || _resize is not null) return;
        string now = HudJson();
        if (now == _lastJson) return;
        if (_lastJson.Length > 0) { _undo.AddLast(_lastJson); while (_undo.Count > UndoSteps) _undo.RemoveFirst(); }
        _redo.Clear();
        _lastJson = now;
    }

    private void Undo()
    {
        Track();
        if (_undo.Count == 0) { _status.Text = "Nothing to undo."; return; }
        string back = _undo.Last!.Value;
        _undo.RemoveLast();
        _redo.Push(_lastJson);
        Restore(back);
        _status.Text = $"Undone ({_undo.Count} more to undo).";
    }

    private void Redo()
    {
        if (_redo.Count == 0) { _status.Text = "Nothing to redo."; return; }
        string again = _redo.Pop();
        _undo.AddLast(_lastJson);
        Restore(again);
        _status.Text = $"Redone ({_redo.Count} more to redo).";
    }

    /// <summary>The HUD back as it was: every setting copied onto the same HUD (the project keeps pointing at it).</summary>
    private void Restore(string json)
    {
        if (System.Text.Json.JsonSerializer.Deserialize<HudDesign>(json) is not { } was) return;
        _restoring = true;
        foreach (var prop in typeof(HudDesign).GetProperties().Where(p => p.CanRead && p.CanWrite))
            prop.SetValue(_hud, prop.GetValue(was));
        _lastJson = json;
        if (_hud.Piece(_selectedId) is null) _selectedId = -1;
        RefreshViews();
        ShowHudProps();
        RefreshList();
        ShowProps();
        Redraw();
        _restoring = false;
    }

    private void ToggleLock()
    {
        if (Piece is not { } piece) { _status.Text = "Pick a piece to lock."; return; }
        piece.Locked = !piece.Locked;
        _status.Text = piece.Locked ? $"\"{piece.Name}\" locked: it stays where it is." : $"\"{piece.Name}\" unlocked.";
        RefreshList();
        ShowProps();
        Redraw();
    }

    private void LockAll(bool locked)
    {
        foreach (var p in _hud.Pieces) p.Locked = locked;
        _status.Text = locked ? "Every piece locked." : "Every piece unlocked.";
        RefreshList();
        ShowProps();
        Redraw();
    }

    private void ToggleHidden()
    {
        if (Piece is not { } piece) { _status.Text = "Pick a piece to hide."; return; }
        if (!_hiddenIds.Remove(piece.Id)) _hiddenIds.Add(piece.Id);
        _status.Text = _hiddenIds.Contains(piece.Id) ? $"\"{piece.Name}\" hidden here (the game still shows it)." : $"\"{piece.Name}\" shown.";
        RefreshList();
        Redraw();
    }

    // ---------- The HUDs ----------

    private IEnumerable<HudDesign> AllHuds => new[] { _u6.Hud }.Concat(_u6.OtherHuds);

    private void RefreshHudList()
    {
        _refreshing = true;
        _hudList.Items.Clear();
        foreach (var design in AllHuds)
        {
            bool isDefault = ReferenceEquals(design, _u6.Hud);
            bool isTitle = ReferenceEquals(design, _u6.TitleHudDesign);
            var item = new ListBoxItem
            {
                Tag = design,
                Content = (isDefault ? "\u2605 " : "") + design.Name + (isDefault ? "  (default - the game's)" : isTitle ? "  (the title screen)" : ""),
                FontWeight = isDefault ? FontWeights.Bold : FontWeights.Normal
            };
            _hudList.Items.Add(item);
            if (ReferenceEquals(design, _hud)) _hudList.SelectedItem = item;
        }
        _refreshing = false;
    }

    private void ShowHud(HudDesign design)
    {
        _hud = design;
        _selectedId = -1;
        _undo.Clear(); // (another HUD: its own changes from here)
        _redo.Clear();
        _lastJson = HudJson();
        _shownViewId = 0;
        RefreshViews();
        RefreshHudList();
        ShowHudProps();
        RefreshList();
        ShowProps();
        Redraw();
    }

    private string UniqueHudName(string wanted)
    {
        string name = wanted;
        for (int n = 2; AllHuds.Any(h => string.Equals(h.Name.Trim(), name, StringComparison.OrdinalIgnoreCase)); n++) name = $"{wanted} {n}";
        return name;
    }

    private void NewHud()
    {
        var name = SimpleInputWindow.Show(this, "The new HUD's name (a title screen: \"Title\"):", "New HUD", UniqueHudName("Title"))?.Trim();
        if (string.IsNullOrEmpty(name)) return;
        var design = new HudDesign { Name = UniqueHudName(name), Width = _u6.Hud.Width, Height = _u6.Hud.Height };
        _u6.OtherHuds.Add(design);
        ShowHud(design);
    }

    private void RenameHud()
    {
        var name = SimpleInputWindow.Show(this, "The HUD's new name:", "Rename HUD", _hud.Name)?.Trim();
        if (string.IsNullOrEmpty(name) || name == _hud.Name) return;
        if (AllHuds.Any(h => !ReferenceEquals(h, _hud) && string.Equals(h.Name.Trim(), name, StringComparison.OrdinalIgnoreCase)))
        {
            MessageBox.Show(this, $"There's already a HUD called \"{name}\".", "Rename HUD", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        bool wasTitle = ReferenceEquals(_hud, _u6.TitleHudDesign);
        _hud.Name = name;
        if (wasTitle) _u6.TitleHud = name; // the title screen follows it
        RefreshHudList();
    }

    private void DeleteHud()
    {
        if (ReferenceEquals(_hud, _u6.Hud))
        {
            MessageBox.Show(this, "The default HUD is the game's - it can't be deleted. Make another the default first.", "Delete HUD", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        if (MessageBox.Show(this, $"Delete the HUD \"{_hud.Name}\" and everything on it?", "Delete HUD", MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes) return;
        if (ReferenceEquals(_hud, _u6.TitleHudDesign)) _u6.TitleHud = ""; // the title: Ultima 6's own menu again
        _u6.OtherHuds.Remove(_hud);
        ShowHud(_u6.Hud);
    }

    /// <summary>This HUD becomes the game's; the old default joins the others. A HUD that was the title screen can't be both.</summary>
    private void MakeDefaultHud()
    {
        if (ReferenceEquals(_hud, _u6.Hud)) return;
        int at = _u6.OtherHuds.IndexOf(_hud);
        if (at < 0) return;
        if (ReferenceEquals(_hud, _u6.TitleHudDesign)) _u6.TitleHud = "";
        _u6.OtherHuds[at] = _u6.Hud;
        _u6.Hud = _hud;
        RefreshHudList();
    }

    private static string KindHelp(HudPieceKind kind) => kind switch
    {
        HudPieceKind.PartyList => "The party, a row each: their animated sprite, name and hit points - laid out and coloured as you like (ailments, health). Party only.",
        HudPieceKind.CharacterSprite => "The member shown, animated - a bag's look while it is open (Savage Empire, Martian Dreams). The cursor picks it: its On Activate Common Event, or it closes the bag / shows the stats.",
        HudPieceKind.GameView => "Where the world shows, and how big (Ultima 6: 160 x 160 at 8,8). Only one.",
        HudPieceKind.TextArea => "The messages, scrolling, and what the player types: Move-, Talk to-, the conversation, everything that happens in a fight. Only one.",
        HudPieceKind.Panel => "The first panel is the main one (Ultima 6: 176,8, 136 x 96): a member's inventory or portrait and stats show there, one member at a time. " +
                              "Add more panels for your own: each opens and closes with its key (below) or Show / Hide HUD Panel, and the pieces you put In it show only while it is open. Its sprite, if any, is drawn behind. At least one panel.",
        HudPieceKind.Label => "Words of your own, in a font and colour. Set HUD Piece Text changes them in play.",
        HudPieceKind.Picture => "A picture (still or animated) laid on the frame.",
        HudPieceKind.BodySlot => "Inventory view: one body slot - head, neck, body, a hand, a ring, feet... What the member wears there shows in it. Its sprite, if any, is the empty slot.",
        HudPieceKind.CarriedItems => "Inventory view: what the member carries, a grid of cells; a container opens into it.",
        HudPieceKind.Portrait => "Portrait view: the member's face (Character Editor's Face).",
        HudPieceKind.Stats => "Portrait view: the member's stats, one per line.",
        HudPieceKind.MemberName => "The shown member's name, in either view.",
        HudPieceKind.CombatMode => "The shown member's combat mode, as words (Command, Front, Rear, Flank, Berserk, Retreat, Assault).",
        HudPieceKind.Weights => "Inventory view: what the member carries, in stones, as Ultima 6 shows under the paper doll - E what they wear and hold (at most their Strength: more can't be readied), I everything (at most 2 x Strength).",
        HudPieceKind.CommandButton => "A verb: Attack, Cast, Talk, Look, Get, Drop, Move, Use, Rest, Combat - clicked, or its key typed. Its own sprite (animated or not), and one while pressed.",
        HudPieceKind.CustomButton => "Your own button: a click runs its event once (Always, Only Once - it can be clicked again when the event has finished). Its own sprite.",
        HudPieceKind.Compass => "Which way the wind blows: a sprite of 8 frames - N, NE, E, SE, S, SW, W, NW.",
        HudPieceKind.SunMoon => "The sun and the two moons over the day: a sprite whose frames go through the day (frame 0 = midnight).",
        HudPieceKind.DateText => "The date and the wind as words (Ultima 6: \"7-19-0161 Wind:NW\" over the command buttons).",
        _ => ""
    };

    // ---------- The HUD's own properties ----------

    private void ShowHudProps()
    {
        _hudProps.Children.Clear();
        _hudProps.Children.Add(SpritePicker("Frame (the whole screen)", _hud.Frame, link => { _hud.Frame = link; Redraw(); }, 160));
        var size = new WrapPanel();
        size.Children.Add(IntField("Screen width", () => _hud.Width, v => _hud.Width = Math.Clamp(v, 160, 1280)));
        size.Children.Add(IntField("Screen height", () => _hud.Height, v => _hud.Height = Math.Clamp(v, 100, 960)));
        _hudProps.Children.Add(size);
        _hudProps.Children.Add(Note("Ultima 6, Savage Empire and Martian Dreams: 320 x 200 - the game scales it up to the window, pixels kept square."));
    }

    private void StarterLayout()
    {
        void Add(HudPieceKind kind, string name, int x, int y, int w, int h, Action<HudPiece>? also = null)
        {
            if (HudPiece.IsSingle(kind) && _hud.First(kind) is not null) return;
            if (_hud.Pieces.Any(p => p.Name == name)) return;
            var piece = new HudPiece { Id = _hud.NextId(), Kind = kind, Name = name, X = x, Y = y, Width = w, Height = h };
            also?.Invoke(piece);
            if (kind == HudPieceKind.CustomButton) piece.EventPages.Add(NewButtonPage());
            _hud.Pieces.Add(piece);
        }
        if (ProjectSession.IsUltima5)
        {
            // Ultima 5's screen (the user, 2026-12-03 - made of the HUD Editor's own pieces): the 11 x 11 view on the left, the moons
            // over the party member's name and stats on the right, the text scroll under them, the date and wind under the view.
            // No buttons (Ultima 5 has no mouse), no portrait or body slots.
            Add(HudPieceKind.GameView, "Game View", 8, 8, 176, 176);
            Add(HudPieceKind.SunMoon, "Moons", 192, 8, 120, 16);
            Add(HudPieceKind.Panel, "Panel", 192, 28, 120, 72);
            Add(HudPieceKind.MemberName, "Member Name", 196, 32, 112, 8);
            Add(HudPieceKind.Stats, "Stats", 196, 44, 112, 52);
            Add(HudPieceKind.TextArea, "Text Area", 192, 104, 120, 88);
            Add(HudPieceKind.DateText, "Date And Wind", 8, 188, 176, 8);
            // Ztats: a panel of its own over the view, closed till the Z command key (the template's Common Event) opens it -
            // the member's name, stats and what they carry (Ready from it with the keys).
            Add(HudPieceKind.Panel, "Ztats", 8, 8, 176, 176);
            if (_hud.Pieces.FirstOrDefault(p => p.Name == "Ztats") is { } ztats)
            {
                Add(HudPieceKind.MemberName, "Ztats Name", 16, 14, 160, 8, p => p.PanelId = ztats.Id);
                Add(HudPieceKind.Stats, "Ztats Stats", 16, 28, 160, 72, p => p.PanelId = ztats.Id);
                Add(HudPieceKind.CarriedItems, "Ztats Carried", 24, 108, 128, 64, p => { p.PanelId = ztats.Id; p.Columns = 8; p.Rows = 4; p.CellSize = 16; });
            }
            _hud.Width = 320;
            _hud.Height = 200;
            ShowHudProps();
            RefreshList();
            Redraw();
            return;
        }
        Add(HudPieceKind.GameView, "Game View", 8, 8, 160, 160);
        Add(HudPieceKind.Panel, "Panel", 176, 8, 136, 96);
        Add(HudPieceKind.TextArea, "Text Area", 176, 112, 136, 80);
        Add(HudPieceKind.DateText, "Date And Wind", 16, 168, 144, 8);
        int i = 0;
        foreach (var verb in Enum.GetValues<HudVerb>())
        {
            var v = verb;
            Add(HudPieceKind.CommandButton, verb.ToString(), 8 + 16 * i++, 176, 16, 16, p => p.Verb = v);
        }
        Add(HudPieceKind.MemberName, "Member Name", 176, 8, 136, 8);
        Add(HudPieceKind.Portrait, "Portrait", 180, 20, 56, 64);
        Add(HudPieceKind.Stats, "Stats", 240, 20, 72, 80);
        foreach (var (slot, x, y) in new[] { (EquipmentSlot.Head, 196, 18), (EquipmentSlot.Neck, 180, 34), (EquipmentSlot.Body, 196, 42), (EquipmentSlot.RightHand, 180, 58),
                     (EquipmentSlot.LeftHand, 212, 58), (EquipmentSlot.Ring1, 180, 76), (EquipmentSlot.Ring2, 212, 76), (EquipmentSlot.Feet, 196, 84) })
        {
            var s = slot;
            Add(HudPieceKind.BodySlot, SlotName(slot), x, y, 16, 16, p => p.Slot = s);
        }
        Add(HudPieceKind.CarriedItems, "Carried Items", 240, 24, 64, 64, p => { p.Columns = 4; p.Rows = 4; p.CellSize = 16; });
        _hud.Width = 320;
        _hud.Height = 200;
        ShowHudProps();
        RefreshList();
        Redraw();
    }

    private static string SlotName(EquipmentSlot slot) => slot switch
    {
        EquipmentSlot.RightHand => "Right Hand",
        EquipmentSlot.LeftHand => "Left Hand",
        EquipmentSlot.Ring1 => "Ring 1",
        EquipmentSlot.Ring2 => "Ring 2",
        _ => slot.ToString()
    };

    private static BookEventPage NewButtonPage() => new()
    {
        Conditions = new BookEventConditions { TriggerConditionBased = BookTriggerConditionBased.Always, CycleCondition = CycleConditionType.Once }
    };

    // ---------- Pieces ----------

    private void AddPiece(HudPieceKind kind)
    {
        if (HudPiece.IsSingle(kind) && _hud.First(kind) is { } existing)
        {
            _status.Text = $"There is one {HudPiece.KindName(kind)} already - picked it.";
            Select(existing.Id);
            return;
        }
        var (w, h) = kind switch
        {
            HudPieceKind.GameView => (160, 160),
            HudPieceKind.TextArea => (136, 80),
            HudPieceKind.Panel => (136, 96),
            HudPieceKind.CarriedItems => (64, 48),
            HudPieceKind.Portrait => (56, 64),
            HudPieceKind.Stats => (72, 80),
            HudPieceKind.MemberName or HudPieceKind.DateText or HudPieceKind.CombatMode or HudPieceKind.Label => (100, 8),
            HudPieceKind.Weights => (120, 8),
            HudPieceKind.SunMoon => (136, 16),
            _ => (16, 16)
        };
        var piece = new HudPiece
        {
            Id = _hud.NextId(), Kind = kind, Width = w, Height = h,
            Name = $"{HudPiece.KindName(kind)} {_hud.Pieces.Count(p => p.Kind == kind) + 1}",
            X = Math.Max(0, (_hud.Width - w) / 2), Y = Math.Max(0, (_hud.Height - h) / 2)
        };
        if (kind == HudPieceKind.CustomButton) piece.EventPages.Add(NewButtonPage());
        if (kind == HudPieceKind.CarriedItems) { piece.Columns = 4; piece.Rows = 3; }
        if (kind == HudPieceKind.Label) piece.Text = "Words";
        // A piece of the panel's view shows it in the editor.
        if (ShownCustom > 0 && kind is not (HudPieceKind.GameView or HudPieceKind.TextArea or HudPieceKind.Panel)) piece.ViewId = ShownCustom;
        else if (HudPiece.ViewOf(kind) == HudPanelView.Always && kind is not (HudPieceKind.GameView or HudPieceKind.TextArea or HudPieceKind.Panel)
                 && HudPiece.CanBeInPanel(kind) && kind is HudPieceKind.Picture or HudPieceKind.Label or HudPieceKind.CustomButton)
            piece.ViewId = _shownViewId + 1; // (b1191: added while the inventory / portrait is shown - in that view only; "Shows in view" changes it) // (added while a view of the maker's is shown: in it)
        else if (HudPiece.ViewOf(kind) == HudPanelView.Portrait) ShowView(1);
        else if (HudPiece.ViewOf(kind) == HudPanelView.Inventory) ShowView(0);
        _hud.Pieces.Add(piece);
        RefreshList();
        Select(piece.Id);
    }

    private void DuplicatePiece()
    {
        if (Piece is not { } piece) return;
        if (HudPiece.IsSingle(piece.Kind)) { _status.Text = $"Only one {HudPiece.KindName(piece.Kind)}."; return; }
        var copy = System.Text.Json.JsonSerializer.Deserialize<HudPiece>(System.Text.Json.JsonSerializer.Serialize(piece))!;
        copy.Id = _hud.NextId();
        copy.Name = piece.Name + " copy";
        copy.X += 8;
        copy.Y += 8;
        _hud.Pieces.Insert(_hud.Pieces.IndexOf(piece) + 1, copy);
        RefreshList();
        Select(copy.Id);
    }

    private void DeletePiece()
    {
        if (Piece is not { } piece) return;
        if (piece.Kind == HudPieceKind.Panel && _hud.Pieces.Count(p => p.Kind == HudPieceKind.Panel) <= 1)
        {
            MessageBox.Show(this, "A HUD has at least one panel - it can't be deleted. Add another panel first.", "HUD Editor", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        if (MessageBox.Show(this, $"Delete \"{piece.Name}\"?", "HUD Editor", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        int index = _hud.Pieces.IndexOf(piece);
        _hud.Pieces.Remove(piece);
        foreach (var inside in _hud.Pieces.Where(p => p.PanelId == piece.Id)) inside.PanelId = 0; // (its pieces: back on the HUD itself)
        _selectedId = _hud.Pieces.Count == 0 ? -1 : _hud.Pieces[Math.Min(index, _hud.Pieces.Count - 1)].Id;
        RefreshList();
        ShowProps();
        Redraw();
    }

    private void MovePiece(int by)
    {
        if (Piece is not { } piece) return;
        int index = _hud.Pieces.IndexOf(piece), to = index + by;
        if (to < 0 || to >= _hud.Pieces.Count) return;
        _hud.Pieces.RemoveAt(index);
        _hud.Pieces.Insert(to, piece);
        RefreshList();
        Select(piece.Id);
    }

    private void Select(int id)
    {
        _selectedId = id;
        _refreshing = true;
        _pieceList.SelectedItem = _hud.Piece(id);
        _refreshing = false;
        ShowProps();
        Redraw();
    }

    private void RefreshList()
    {
        _refreshing = true;
        _pieceList.ItemsSource = null;
        _pieceList.ItemsSource = _hud.Pieces;
        _pieceList.SelectedItem = Piece;
        _refreshing = false;
    }

    // ---------- The picked piece's properties ----------

    private void ShowProps()
    {
        _props.Children.Clear();
        if (Piece is not { } piece) { _props.Children.Add(Note("Pick a piece, or add one from the toolbox.")); return; }
        _props.Children.Add(new TextBlock { Text = HudPiece.KindName(piece.Kind), FontWeight = FontWeights.Bold, Margin = new Thickness(0, 6, 0, 2) });
        if (piece.Kind is not (HudPieceKind.GameView or HudPieceKind.TextArea or HudPieceKind.Panel)) // which panel view shows it (b1190; b1191: every piece but these)
        {
            var own = HudPiece.ViewOf(piece.Kind);
            var choices = new List<ViewChoice> { new(0, own == HudPanelView.Portrait ? $"Its own: {_hud.PortraitViewName}" : own == HudPanelView.Inventory ? $"Its own: {_hud.InventoryViewName}" : "Every view") };
            if (own == HudPanelView.Always) { choices.Add(new(1, _hud.InventoryViewName)); choices.Add(new(2, _hud.PortraitViewName)); } // (b1191)
            choices.AddRange(_hud.CustomViews.Select(v => new ViewChoice(v.Id, v.Name)));
            var pick = new ComboBox { Width = 230, ItemsSource = choices, DisplayMemberPath = nameof(ViewChoice.Display) };
            pick.SelectedItem = choices.FirstOrDefault(c => c.Id == piece.ViewId) ?? choices[0];
            pick.SelectionChanged += (_, _) =>
            {
                if (pick.SelectedItem is not ViewChoice c) return;
                piece.ViewId = c.Id;
                if (c.Id >= HudDesign.FirstCustomViewId) ShowView(c.Id);
                else if (c.Id is 1 or 2) ShowView(c.Id - 1);
                Redraw();
            };
            _props.Children.Add(Labeled("Shows in view:", pick));
        }
        _props.Children.Add(Note(KindHelp(piece.Kind)));
        _props.Children.Add(Field("Name", piece.Name, s => { piece.Name = s.Length > 0 ? s : piece.Name; RefreshList(); Redraw(); }, 220));
        var place = new WrapPanel();
        place.Children.Add(IntField("X", () => piece.X, v => piece.X = v));
        place.Children.Add(IntField("Y", () => piece.Y, v => piece.Y = v));
        if (piece.Kind != HudPieceKind.CarriedItems)
        {
            place.Children.Add(IntField("Width", () => piece.Width, v => piece.Width = Math.Max(1, v)));
            place.Children.Add(IntField("Height", () => piece.Height, v => piece.Height = Math.Max(1, v)));
        }
        _props.Children.Add(place);
        if (HudPiece.CanBeInPanel(piece.Kind) && _hud.CustomPanels.Any()) _props.Children.Add(InPanelPicker(piece));

        switch (piece.Kind)
        {
            case HudPieceKind.Panel:
                _props.Children.Add(SpritePicker("Sprite behind it (optional)", piece.Sprite, link => { piece.Sprite = link; Redraw(); }));
                if (!_hud.IsCustomPanel(piece)) { _props.Children.Add(Note("The main panel: the member's inventory or portrait and stats. Add another Panel for your own.")); break; }
                _props.Children.Add(PanelKeyPicker(piece));
                _props.Children.Add(Check("Open at the start", () => piece.StartsOpen, on => piece.StartsOpen = on));
                _props.Children.Add(Note("A custom panel: closed as the game starts (unless ticked), opened and closed by its key and by Show / Hide HUD Panel; Enable / Disable Panel Key switch its key. " +
                                        "Put pieces in it with their In panel (Pictures, buttons, Labels, the date, the compass, the sun and moons)."));
                break;
            case HudPieceKind.Label:
                _props.Children.Add(Field("Words", piece.Text, s => { piece.Text = s; Redraw(); }, 220));
                _props.Children.Add(FontRow(piece));
                break;
            case HudPieceKind.CommandButton:
            {
                var verbs = Enum.GetValues<HudVerb>();
                var verb = new ComboBox { Width = 160, ItemsSource = verbs, SelectedItem = piece.Verb };
                verb.SelectionChanged += (_, _) => { if (verb.SelectedItem is HudVerb v) { piece.Verb = v; Redraw(); } };
                _props.Children.Add(Labeled("Verb", verb));
                _props.Children.Add(SpritePicker("Sprite (animated or not)", piece.Sprite, link => { piece.Sprite = link; Redraw(); }));
                _props.Children.Add(SpritePicker("Sprite under the mouse (none: its own)", piece.HoverSprite, link => piece.HoverSprite = link));
                _props.Children.Add(SpritePicker("Sprite while pressed (none: its own, darkened)", piece.PressedSprite, link => piece.PressedSprite = link));
                _props.Children.Add(Note("Its key is the verb's key (Ultima 6: the first letter; Combat: B) - the keys are set in System Settings > Ultima 6."));
                break;
            }
            case HudPieceKind.CustomButton:
                _props.Children.Add(SpritePicker("Sprite (animated or not)", piece.Sprite, link => { piece.Sprite = link; Redraw(); }));
                _props.Children.Add(SpritePicker("Sprite under the mouse (none: its own)", piece.HoverSprite, link => piece.HoverSprite = link));
                _props.Children.Add(SpritePicker("Sprite while pressed (none: its own, darkened)", piece.PressedSprite, link => piece.PressedSprite = link));
                _props.Children.Add(MakeButton("Event...", () => OpenButtonEvent(piece)));
                _props.Children.Add(Note("Trigger: Always. Cycle: Only Once. Both fixed - a click runs the event once; when it has finished, another click runs it again."));
                break;
            case HudPieceKind.PartyList:
                BuildPartyListProps(piece); // (HudEditorWindow.PartyList.cs - b1106)
                break;
            case HudPieceKind.CharacterSprite:
            {
                _props.Children.Add(Note("In play: the member shown, animated (their Idle look, facing south); while a bag is open, the bag's look - its things fill the grid. " +
                                         "Set HUD Piece Picture changes it. The cursor (Tab) picks it as it picks a cell: its On Activate below runs, the member it shows the Activator; none - an open bag closes, else the stats show (Savage Empire, Martian Dreams)."));
                var events = new List<CommonEventDefinition> { new() { Id = -1, Name = "(none: close the bag, else the stats)" } };
                events.AddRange(ProjectSession.SettingsProvider?.Invoke()?.CommonEvents ?? new List<CommonEventDefinition>());
                var pick = new ComboBox { Width = 260, DisplayMemberPath = "Name", ItemsSource = events, SelectedItem = events.FirstOrDefault(c => c.Id == piece.CommonEventId) ?? events[0] };
                pick.SelectionChanged += (_, _) => piece.CommonEventId = (pick.SelectedItem as CommonEventDefinition)?.Id ?? -1;
                _props.Children.Add(Labeled("On Activate (a Common Event)", pick));
                _props.Children.Add(Note("A Common Event can use the HUD Panel command (Ultima 6 tab > Screen): Close the open bag, else switch inventory / stats - the built-in, written out - and Show / Hide HUD Piece, Set HUD Piece Picture..."));
                break;
            }
            case HudPieceKind.BodySlot:
            {
                var slots = Enum.GetValues<EquipmentSlot>().Where(s => s is not (EquipmentSlot.Backpack or EquipmentSlot.Pouch)).ToArray();
                var slot = new ComboBox { Width = 160, ItemsSource = slots, SelectedItem = piece.Slot };
                slot.SelectionChanged += (_, _) => { if (slot.SelectedItem is EquipmentSlot s) { piece.Slot = s; Redraw(); } };
                _props.Children.Add(Labeled("Body slot", slot));
                _props.Children.Add(SpritePicker("Sprite of the empty slot (optional)", piece.Sprite, link => { piece.Sprite = link; Redraw(); }));
                // While a two-handed weapon is held in another slot (the user, 2026-12-09): this slot as ever, hidden, or another sprite.
                var twoChoices = new[] { "Show it as ever", "Hide it", "Replace it with another sprite" };
                var two = new ComboBox { Width = 220, ItemsSource = twoChoices, SelectedIndex = Math.Clamp(piece.WhileTwoHanded, 0, 2) };
                _props.Children.Add(Labeled("While a two-handed weapon is held", two));
                var twoSprite = SpritePicker("The sprite shown in its place", piece.TwoHandedSprite, link => { piece.TwoHandedSprite = link; Redraw(); });
                twoSprite.Visibility = piece.WhileTwoHanded == 2 ? Visibility.Visible : Visibility.Collapsed;
                two.SelectionChanged += (_, _) => { piece.WhileTwoHanded = Math.Max(0, two.SelectedIndex); twoSprite.Visibility = piece.WhileTwoHanded == 2 ? Visibility.Visible : Visibility.Collapsed; Redraw(); };
                _props.Children.Add(twoSprite);
                _props.Children.Add(Note("In play, while the member holds a weapon marked Two-Handed (Object Editor) in another slot - the right hand: this slot hides, or shows the sprite above instead. Nothing can be put in it then, so the cursor skips it. Usually set on the left hand."));
                break;
            }
            case HudPieceKind.CarriedItems:
            {
                var grid = new WrapPanel();
                grid.Children.Add(IntField("Columns", () => piece.Columns, v => piece.Columns = Math.Clamp(v, 1, 20)));
                grid.Children.Add(IntField("Rows", () => piece.Rows, v => piece.Rows = Math.Clamp(v, 1, 20)));
                grid.Children.Add(IntField("Cell size (pixels)", () => piece.CellSize, v => piece.CellSize = Math.Clamp(v, 4, 64)));
                _props.Children.Add(grid);
                _props.Children.Add(SpritePicker("Sprite of an empty cell (optional)", piece.Sprite, link => { piece.Sprite = link; Redraw(); }));
                break;
            }
            case HudPieceKind.Stats:
                _props.Children.Add(StatsPicker(piece));
                _props.Children.Add(FontRow(piece));
                break;
            case HudPieceKind.TextArea:
                _props.Children.Add(FontRow(piece));
                _props.Children.Add(SpritePicker("Cursor (frames: animated; one frame: blinks; none: _)", piece.Sprite, link => { piece.Sprite = link; Redraw(); }));
                _props.Children.Add(Note("The cursor where the player types, and while words wait for a key to go on (a long speech, a book)."));
                break;
            case HudPieceKind.MemberName or HudPieceKind.DateText or HudPieceKind.CombatMode:
                _props.Children.Add(FontRow(piece));
                break;
            case HudPieceKind.Weights:
            {
                _props.Children.Add(FontRow(piece));
                var pattern = new TextBox { Text = piece.Text.Length > 0 ? piece.Text : HudPiece.WeightsPattern, Width = 220, HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 2, 0, 2) };
                pattern.TextChanged += (_, _) => { piece.Text = pattern.Text.Trim() == HudPiece.WeightsPattern ? string.Empty : pattern.Text; Redraw(); };
                _props.Children.Add(new TextBlock { Text = "Words ({E} {EMax} {I} {IMax})" });
                _props.Children.Add(pattern);
                _props.Children.Add(Note("E: what the member wears and holds, at most their Strength (more can't be readied). I: everything they carry, at most 2 x Strength. In stones (Object Editor > Weight)."));
                break;
            }
            case HudPieceKind.GameView:
                _props.Children.Add(Note($"{piece.Width / 16.0:0.#} x {piece.Height / 16.0:0.#} cells of 16 pixels."));
                break;
            case HudPieceKind.Picture:
                _props.Children.Add(SpritePicker("Sprite (animated or not)", piece.Sprite, link => { piece.Sprite = link; Redraw(); }));
                _props.Children.Add(Check("In front of the panel's pieces", () => piece.InFront, on => { piece.InFront = on; Redraw(); }));
                _props.Children.Add(Note("Off: behind the body slots, what they wear and the carried items (a paperdoll picture under the weapons and armour). On: over them. Backward / Forward still order it among the frame's other pieces."));
                break;
            default:
                _props.Children.Add(SpritePicker(piece.Kind == HudPieceKind.Compass ? "Sprite (8 frames: N, NE, E, SE, S, SW, W, NW)" : piece.Kind == HudPieceKind.SunMoon ? "Sprite (frames through the day)" : "Sprite (animated or not)",
                    piece.Sprite, link => { piece.Sprite = link; Redraw(); }));
                break;
        }
    }

    /// <summary>Which custom panel a piece is in (none: on the HUD itself).</summary>
    private UIElement InPanelPicker(HudPiece piece)
    {
        var choices = new List<HudPiece> { new() { Id = 0, Name = "(none - on the HUD itself)" } };
        choices.AddRange(_hud.CustomPanels);
        var combo = new ComboBox { Width = 220, ItemsSource = choices, DisplayMemberPath = nameof(HudPiece.Name) };
        combo.SelectedItem = choices.FirstOrDefault(p => p.Id == piece.PanelId) ?? choices[0];
        combo.SelectionChanged += (_, _) => { piece.PanelId = (combo.SelectedItem as HudPiece)?.Id ?? 0; Redraw(); };
        return Labeled("In panel (shown only while it is open)", combo);
    }

    /// <summary>A custom panel's key: a key, held with nothing, Ctrl, Shift or Alt (U8Keys' names, as Set Key's).</summary>
    private UIElement PanelKeyPicker(HudPiece piece)
    {
        var (held, keyName) = piece.Key.Length > 0 ? U8Keys.Split(piece.Key) : (Array.Empty<string>(), "");
        var keys = new List<string> { "(no key)" };
        keys.AddRange(U8Keys.BindableWords);
        var key = new ComboBox { Width = 140, ItemsSource = keys, SelectedItem = keyName.Length > 0 ? U8Keys.Display(keyName) : keys[0] };
        var withs = new[] { "Nothing" }.Concat(U8Keys.HeldWith).ToArray();
        var with = new ComboBox { Width = 90, ItemsSource = withs, SelectedItem = held.Length > 0 ? held[0] : "Nothing", Margin = new Thickness(6, 0, 0, 0) };
        void Store()
        {
            string? k = key.SelectedIndex <= 0 ? null : U8Keys.FromWords((string)key.SelectedItem);
            piece.Key = k is null ? string.Empty : with.SelectedItem is string w && w != "Nothing" ? w + "+" + k : k;
        }
        key.SelectionChanged += (_, _) => Store();
        with.SelectionChanged += (_, _) => Store();
        var row = new StackPanel { Orientation = Orientation.Horizontal };
        row.Children.Add(key);
        row.Children.Add(with);
        return Labeled("Its key (opens and closes it) - held with", row);
    }

    private UIElement StatsPicker(HudPiece piece)
    {
        var panel = new StackPanel();
        panel.Children.Add(new TextBlock { Text = "Stats shown (none ticked: every stat)", FontSize = 11 });
        foreach (var stat in _stats.Stats)
        {
            int id = stat.Id;
            panel.Children.Add(Check(stat.Name, () => piece.StatIds.Contains(id), on =>
            {
                piece.StatIds.Remove(id);
                if (on) piece.StatIds.Add(id);
                Redraw();
            }));
        }
        return panel;
    }

    private UIElement FontRow(HudPiece piece)
    {
        var row = new WrapPanel();
        var fonts = new List<string> { "(InGameFont)" };
        fonts.AddRange(_sprites.Groups.Where(g => g.Name == SpriteDatabase.FontsGroupName).SelectMany(g => g.Sprites.Select(s => s.Name)).Where(n => n != SpriteDatabase.InGameFontName).OrderBy(n => n));
        // Ultima 6 (list item 58, the user): one font for everything - InGameFont; no font to pick.
        piece.FontName = string.Empty;
        row.Children.Add(Labeled("Font", new TextBlock { Text = "InGameFont (Ultima 6: one font for every word)", VerticalAlignment = VerticalAlignment.Center, Opacity = 0.7 }));
        var swatch = new Button { Width = 40, Height = 20 };
        void Show() => swatch.Background = piece.TextColor.Length > 0 && ColorConverter.ConvertFromString(piece.TextColor) is Color c ? new SolidColorBrush(c) : Brushes.Transparent;
        swatch.Click += (_, _) =>
        {
            var start = piece.TextColor.Length > 0 && ColorConverter.ConvertFromString(piece.TextColor) is Color c ? c : Colors.White;
            var picker = new ColorPickerWindow(start) { Owner = this };
            if (picker.ShowDialog() != true) return;
            piece.TextColor = $"#{picker.Result.R:X2}{picker.Result.G:X2}{picker.Result.B:X2}";
            Show();
            Redraw();
        };
        Show();
        var plain = new Button { Content = "Font's own", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(4, 0, 0, 0) };
        plain.Click += (_, _) => { piece.TextColor = string.Empty; Show(); Redraw(); };
        var colour = new StackPanel { Orientation = Orientation.Horizontal };
        colour.Children.Add(swatch);
        colour.Children.Add(plain);
        row.Children.Add(Labeled("Colour", colour));
        return row;
    }

    private void OpenSceneEvent(string name, List<EventCommand> commands, Action<List<EventCommand>> store)
    {
        var pages = new ObservableCollection<EventCommandPage> { new() { Label = "1", Commands = commands } };
        var editor = new EventEditorControl
        {
            ResourceDatabase = _resources,
            Variables = _variables,
            CurrentBookLocalVariables = new List<VariableDefinition>(),
            Books = _books,
            Objects = _objects,
            Containers = _containers,
            Sprites = _sprites,
            CurrentBook = null
        };
        editor.ContentChanged += () => { if (editor.Pages.Count > 0) store(editor.Pages[0].Commands); };
        editor.Pages = pages;
        new Window
        {
            Title = $"{name} scene (title menu) [{BuildInfo.CurrentBuild}]", Width = 960, Height = 720, Owner = this,
            WindowStartupLocation = WindowStartupLocation.CenterOwner, Content = new Border { Padding = new Thickness(8), Child = editor }
        }.ShowDialog();
    }

    private void OpenButtonEvent(HudPiece piece)
    {
        if (piece.EventPages.Count == 0) piece.EventPages.Add(NewButtonPage());
        var page = piece.EventPages[0];
        page.Conditions.TriggerConditionBased = BookTriggerConditionBased.Always; // fixed, as the user asked
        page.Conditions.CycleCondition = CycleConditionType.Once;
        var pages = new ObservableCollection<EventCommandPage> { new() { Label = "1", Commands = page.Commands } };
        var editor = new EventEditorControl
        {
            ResourceDatabase = _resources,
            Variables = _variables,
            CurrentBookLocalVariables = new List<VariableDefinition>(),
            Books = _books,
            Objects = _objects,
            Containers = _containers,
            Sprites = _sprites,
            CurrentBook = null
        };
        editor.ContentChanged += () => { if (editor.Pages.Count > 0) page.Commands = editor.Pages[0].Commands; };
        editor.Pages = pages;
        var head = new StackPanel { Margin = new Thickness(0, 0, 0, 6) };
        head.Children.Add(new TextBlock { Text = "Trigger Conditions Based:  Always   (fixed)", FontWeight = FontWeights.SemiBold });
        head.Children.Add(new TextBlock { Text = "Cycle Condition:  Only Once   (fixed - again once it has finished, on the next click)", FontWeight = FontWeights.SemiBold });
        var dock = new DockPanel { Margin = new Thickness(8) };
        DockPanel.SetDock(head, Dock.Top);
        dock.Children.Add(head);
        dock.Children.Add(editor);
        new Window
        {
            Title = $"Event - {piece.Name} (Custom Button) [{BuildInfo.CurrentBuild}]", Width = 960, Height = 720, Owner = this,
            WindowStartupLocation = WindowStartupLocation.CenterOwner, Content = dock
        }.ShowDialog();
    }

    // ---------- Drawing ----------

    private void Redraw()
    {
        RedrawCanvas();
        Track(); // (every change ends in a redraw: the step before it kept to undo - b1189)
    }

    private void RedrawCanvas()
    {
        int z = Zoom;
        _canvas.Children.Clear();
        _canvas.Width = _hud.Width * z;
        _canvas.Height = _hud.Height * z;
        if (DollLook.Frame(DollLook.SpriteOf(_hud.Frame, _sprites)) is { } frame) _canvas.Children.Add(Pixel(frame, frame.PixelWidth, frame.PixelHeight, z));
        else _canvas.Children.Add(Dashed(new Size(_hud.Width, _hud.Height), z, Brushes.DimGray, "frame: pick its sprite (left)"));
        // As the game draws them: the HUD's pieces in list order, then the panel's contents over them, then pictures ticked In front.
        foreach (var piece in _hud.Pieces.OrderBy(p => p.Kind == HudPieceKind.Picture && p.InFront ? 2 : HudPiece.IsPanelContent(p.Kind) ? 1 : 0))
        {
            if (!_hud.Shown(piece, ShownView, ShownCustom)) continue; // (the view shown - b1190)
            if (_hiddenIds.Contains(piece.Id)) continue; // (hidden here only, while designing)
            var visual = PieceVisual(piece, z);
            Canvas.SetLeft(visual, piece.X * z);
            Canvas.SetTop(visual, piece.Y * z);
            _canvas.Children.Add(visual);
            if (piece.Locked) // a tiny padlock at its top left
            {
                var padlock = new TextBlock { Text = "\U0001F512", FontSize = 8, IsHitTestVisible = false, Foreground = Brushes.Gold };
                Canvas.SetLeft(padlock, piece.X * z + 1);
                Canvas.SetTop(padlock, piece.Y * z);
                _canvas.Children.Add(padlock);
            }
            if (piece.Id == _selectedId)
            {
                var (w, h) = SizeOf(piece);
                var outline = new Rectangle { Width = w * z + 2, Height = h * z + 2, Stroke = Brushes.Cyan, StrokeThickness = 1, IsHitTestVisible = false };
                Canvas.SetLeft(outline, piece.X * z - 1);
                Canvas.SetTop(outline, piece.Y * z - 1);
                _canvas.Children.Add(outline);
                var grip = new Rectangle { Width = 7, Height = 7, Fill = Brushes.Cyan, IsHitTestVisible = false };
                Canvas.SetLeft(grip, (piece.X + w) * z - 4);
                Canvas.SetTop(grip, (piece.Y + h) * z - 4);
                _canvas.Children.Add(grip);
            }
        }
        _status.Text = $"{_hud.Width} x {_hud.Height}, {_hud.Pieces.Count} piece(s)." + (_hud.First(HudPieceKind.GameView) is null ? "  No Game View yet - the world won't show." : "")
            + (_hud.First(HudPieceKind.TextArea) is null ? "  No Text Area yet." : "");
    }

    private static (int W, int H) SizeOf(HudPiece piece) =>
        piece.Kind == HudPieceKind.CarriedItems ? (piece.Columns * piece.CellSize, piece.Rows * piece.CellSize) : (piece.Width, piece.Height);

    private FrameworkElement PieceVisual(HudPiece piece, int z)
    {
        var (w, h) = SizeOf(piece);
        var holder = new Canvas { Width = w * z, Height = h * z };
        string? name = _showNames.IsChecked == true ? piece.Name : null;
        switch (piece.Kind)
        {
            case HudPieceKind.GameView:
                holder.Children.Add(new Rectangle { Width = w * z, Height = h * z, Fill = new SolidColorBrush(Color.FromArgb(0x60, 0x20, 0x70, 0x20)) });
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.LimeGreen, name ?? "game view"));
                return holder;
            case HudPieceKind.TextArea:
                holder.Children.Add(Words("Welcome!\n\nTalk to-Dupre\n:", piece, w, z));
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Khaki, name));
                return holder;
            case HudPieceKind.Panel:
                if (DollLook.Frame(DollLook.SpriteOf(piece.Sprite, _sprites)) is { } back) holder.Children.Add(Pixel(back, back.PixelWidth, back.PixelHeight, z));
                holder.Children.Add(Dashed(new Size(w, h), z, _hud.IsCustomPanel(piece) ? Brushes.MediumSeaGreen : Brushes.SteelBlue,
                    _hud.IsCustomPanel(piece) ? $"{piece.Name}{(piece.Key.Length > 0 ? " [" + U8Keys.Display(piece.Key) + "]" : "")}" : name ?? "panel"));
                return holder;
            case HudPieceKind.Label:
                holder.Children.Add(Words(piece.Text, piece, w, z));
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Orange, null));
                return holder;
            case HudPieceKind.CarriedItems:
            {
                var cell = DollLook.Frame(DollLook.SpriteOf(piece.Sprite, _sprites));
                for (int r = 0; r < piece.Rows; r++)
                    for (int c = 0; c < piece.Columns; c++)
                    {
                        FrameworkElement box = cell is not null ? Pixel(cell, piece.CellSize, piece.CellSize, z)
                            : new Rectangle { Width = piece.CellSize * z, Height = piece.CellSize * z, Stroke = Brushes.MediumPurple, StrokeThickness = 1, Opacity = 0.7 };
                        Canvas.SetLeft(box, c * piece.CellSize * z);
                        Canvas.SetTop(box, r * piece.CellSize * z);
                        holder.Children.Add(box);
                    }
                if (name is not null) holder.Children.Add(Label(name, Brushes.MediumPurple));
                return holder;
            }
            case HudPieceKind.Stats:
            {
                var stats = piece.StatIds.Count > 0 ? _stats.Stats.Where(s => piece.StatIds.Contains(s.Id)) : _stats.Stats;
                holder.Children.Add(Words(string.Join("\n", stats.Select(s => $"{s.Name} 10")), piece, w, z));
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Orange, name));
                return holder;
            }
            case HudPieceKind.MemberName:
                holder.Children.Add(Words("Dupre", piece, w, z));
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Orange, null));
                return holder;
            case HudPieceKind.DateText:
                holder.Children.Add(Words("7-19-0161 Wind:NW", piece, w, z));
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Orange, null));
                return holder;
            case HudPieceKind.Weights:
                holder.Children.Add(Words(HudPiece.WeightsText(piece.Text, 12, 25, 30, 50), piece, w, z));
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Orange, null));
                return holder;
            case HudPieceKind.CombatMode:
                holder.Children.Add(Words("Command", piece, w, z));
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Orange, null));
                return holder;
            case HudPieceKind.Portrait:
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Orange, name ?? "portrait"));
                return holder;
            case HudPieceKind.PartyList:
                holder.Children.Add(PartyListPreview(piece, w, h, z));
                return holder;
            case HudPieceKind.CharacterSprite:
                if (DollLook.Frame(DollLook.SpriteOf(piece.Sprite, _sprites)) is { } own) holder.Children.Add(Pixel(own, w, h, z));
                holder.Children.Add(Dashed(new Size(w, h), z, Brushes.Orange, name ?? "member"));
                return holder;
            default:
            {
                if (DollLook.Frame(DollLook.SpriteOf(piece.Sprite, _sprites)) is { } bitmap) holder.Children.Add(Pixel(bitmap, w, h, z));
                string tag = piece.Kind switch
                {
                    HudPieceKind.CommandButton => piece.Verb.ToString(),
                    HudPieceKind.BodySlot => SlotName(piece.Slot),
                    _ => name ?? HudPiece.KindName(piece.Kind)
                };
                holder.Children.Add(Dashed(new Size(w, h), z, piece.Kind is HudPieceKind.CommandButton or HudPieceKind.CustomButton ? Brushes.Gold : Brushes.Tan,
                    _showNames.IsChecked == true || DollLook.SpriteOf(piece.Sprite, _sprites) is null ? tag : null));
                return holder;
            }
        }
    }

    /// <summary>Words as the game draws them: the piece's font (InGameFont when none) and colour, at this zoom.</summary>
    private FrameworkElement Words(string text, HudPiece piece, int width, int z)
    {
        Brush? tint = piece.TextColor.Length > 0 && ColorConverter.ConvertFromString(piece.TextColor) is Color c ? new SolidColorBrush(c) : null;
        var font = SpriteFont.For(_sprites, piece.FontName.Length > 0 ? piece.FontName : SpriteDatabase.InGameFontName) ?? SpriteFont.For(_sprites, SpriteDatabase.InGameFontName);
        var lines = new StackPanel();
        foreach (var line in text.Split('\n'))
        {
            if (font?.RenderText(line.Length == 0 ? " " : line, 1, tint) is { } bitmap) lines.Children.Add(Pixel(bitmap, bitmap.PixelWidth, bitmap.PixelHeight, z));
            else lines.Children.Add(new TextBlock { Text = line, Foreground = tint ?? Brushes.White, FontSize = 5.5 * z, FontFamily = new FontFamily("Consolas") });
        }
        return new Border { Width = width * z, ClipToBounds = true, Child = lines, IsHitTestVisible = false };
    }

    private static Image Pixel(ImageSource source, double width, double height, double z)
    {
        var image = new Image { Source = source, Width = width * z, Height = height * z, Stretch = Stretch.Fill, IsHitTestVisible = false };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        return image;
    }

    private static TextBlock Label(string text, Brush brush) => new() { Text = text, Foreground = brush, FontSize = 10, Margin = new Thickness(2, 0, 0, 0), IsHitTestVisible = false };

    private static FrameworkElement Dashed(Size size, double z, Brush brush, string? text) => new Border
    {
        Width = size.Width * z, Height = size.Height * z, BorderBrush = brush, BorderThickness = new Thickness(1), IsHitTestVisible = false,
        Child = text is null ? null : new TextBlock { Text = text, Foreground = brush, FontSize = 10, Margin = new Thickness(2, 0, 0, 0), TextWrapping = TextWrapping.Wrap }
    };

    // ---------- Mouse and keys ----------

    private HudPiece? PieceAt(Point p)
    {
        for (int i = _hud.Pieces.Count - 1; i >= 0; i--)
        {
            var piece = _hud.Pieces[i];
            if (!_hud.Shown(piece, ShownView, ShownCustom)) continue; // (the view shown - b1190)
            if (_hiddenIds.Contains(piece.Id)) continue; // (hidden: clicks go to what is under it)
            var (w, h) = SizeOf(piece);
            if (p.X >= piece.X && p.Y >= piece.Y && p.X < piece.X + w && p.Y < piece.Y + h) return piece;
        }
        return null;
    }

    private void Canvas_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        _canvas.Focus();
        var at = e.GetPosition(_canvas);
        var p = new Point(at.X / Zoom, at.Y / Zoom);
        if (Piece is { } current && current.Kind != HudPieceKind.CarriedItems && !current.Locked)
        {
            var (w, h) = SizeOf(current);
            if (Math.Abs(p.X - (current.X + w)) * Zoom <= 5 && Math.Abs(p.Y - (current.Y + h)) * Zoom <= 5)
            {
                _resize = (p, current.Width, current.Height);
                _canvas.CaptureMouse();
                return;
            }
        }
        if (PieceAt(p) is not { } piece) return;
        if (piece.Id != _selectedId) Select(piece.Id);
        if (piece.Locked) { _status.Text = $"\"{piece.Name}\" is locked - unlock it to move it."; return; }
        _drag = (p, piece.X, piece.Y);
        _canvas.CaptureMouse();
    }

    private void Canvas_MouseMove(object sender, MouseEventArgs e)
    {
        if (Piece is not { } piece || (_drag is null && _resize is null)) return;
        var at = e.GetPosition(_canvas);
        var p = new Point(at.X / Zoom, at.Y / Zoom);
        if (_drag is { } d)
        {
            piece.X = d.X + (int)Math.Round(p.X - d.Start.X);
            piece.Y = d.Y + (int)Math.Round(p.Y - d.Start.Y);
        }
        else if (_resize is { } r)
        {
            piece.Width = Math.Max(1, r.Width + (int)Math.Round(p.X - r.Start.X));
            piece.Height = Math.Max(1, r.Height + (int)Math.Round(p.Y - r.Start.Y));
        }
        Redraw();
    }

    private void Window_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (Keyboard.FocusedElement is TextBox) return;
        bool ctrl = Keyboard.Modifiers.HasFlag(ModifierKeys.Control), shift = Keyboard.Modifiers.HasFlag(ModifierKeys.Shift);
        if (ctrl && (e.Key == Key.Y || (e.Key == Key.Z && shift))) { Redo(); e.Handled = true; return; }
        if (ctrl && e.Key == Key.Z) { Undo(); e.Handled = true; return; }
        if (Piece is not { } piece) return;
        int step = Keyboard.Modifiers.HasFlag(ModifierKeys.Shift) ? 8 : 1;
        if (piece.Locked && e.Key is Key.Left or Key.Right or Key.Up or Key.Down) { _status.Text = $"\"{piece.Name}\" is locked - unlock it to move it."; e.Handled = true; return; }
        switch (e.Key)
        {
            case Key.Left: piece.X -= step; break;
            case Key.Right: piece.X += step; break;
            case Key.Up: piece.Y -= step; break;
            case Key.Down: piece.Y += step; break;
            case Key.Delete: DeletePiece(); e.Handled = true; return;
            case Key.D when Keyboard.Modifiers.HasFlag(ModifierKeys.Control): DuplicatePiece(); e.Handled = true; return;
            default: return;
        }
        e.Handled = true;
        Redraw();
        ShowProps();
    }

    // ---------- Small builders ----------

    private sealed record SpriteChoice(string Group, string Name, string Display);

    private FrameworkElement SpritePicker(string label, SpriteLink current, Action<SpriteLink> set, double width = 230)
    {
        var choices = new List<SpriteChoice> { new("", "", "(none)") };
        foreach (var group in _sprites.FoldersFor(SpriteFolderIdentity.Paperdoll).Where(g => g.Name != SpriteDatabase.TilesetGroupName && g.Name != SpriteDatabase.FontsGroupName))
            choices.AddRange(group.Sprites.Select(s => new SpriteChoice(group.Name, s.Name, $"{s.Name}   ({group.Name})")));
        var combo = new ComboBox { Width = width, ItemsSource = choices, DisplayMemberPath = nameof(SpriteChoice.Display) };
        combo.SelectedItem = choices.FirstOrDefault(c => c.Name == current.SpriteName && (c.Group == current.SpriteGroup || string.IsNullOrEmpty(current.SpriteGroup))) ?? choices[0];
        combo.SelectionChanged += (_, _) =>
        {
            var c = combo.SelectedItem as SpriteChoice;
            set(new SpriteLink { SpriteGroup = c?.Group ?? "", SpriteName = c?.Name ?? "" });
        };
        var expand = new Button { Content = "Expand...", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(4, 0, 0, 0), ToolTip = "The Paperdoll folders and their sprites, with their pictures and a search box." };
        expand.Click += (_, _) =>
        {
            var now = combo.SelectedItem as SpriteChoice;
            if (SpriteBrowserWindow.Pick(this, _sprites, SpriteFolderIdentity.Paperdoll, null, now?.Group, now?.Name) is not { } picked) return;
            var choice = choices.FirstOrDefault(c => c.Group == picked.Group && c.Name == picked.Name);
            if (choice is null) { choice = new SpriteChoice(picked.Group, picked.Name, $"{picked.Name}   ({picked.Group})"); choices.Add(choice); combo.Items.Refresh(); }
            combo.SelectedItem = choice;
        };
        var row = new StackPanel { Orientation = Orientation.Horizontal };
        row.Children.Add(combo);
        row.Children.Add(expand);
        return Labeled(label, row);
    }

    private FrameworkElement IntField(string label, Func<int> get, Action<int> set)
    {
        var box = new TextBox { Width = 50, Text = get().ToString() };
        void Commit()
        {
            if (int.TryParse(box.Text.Trim(), out int v)) { set(v); Redraw(); }
            box.Text = get().ToString();
        }
        box.LostFocus += (_, _) => Commit();
        box.KeyDown += (_, e) => { if (e.Key == Key.Enter) Commit(); };
        return Labeled(label, box);
    }

    private static FrameworkElement Field(string label, string value, Action<string> set, double width)
    {
        var box = new TextBox { Width = width, Text = value };
        box.LostFocus += (_, _) => set(box.Text.Trim());
        box.KeyDown += (_, e) => { if (e.Key == Key.Enter) set(box.Text.Trim()); };
        return Labeled(label, box);
    }

    private static CheckBox Check(string label, Func<bool> get, Action<bool> set)
    {
        var check = new CheckBox { Content = label, IsChecked = get(), Margin = new Thickness(0, 2, 0, 2) };
        check.Checked += (_, _) => set(true);
        check.Unchecked += (_, _) => set(false);
        return check;
    }

    private static FrameworkElement Labeled(string label, FrameworkElement control)
    {
        var panel = new StackPanel { Margin = new Thickness(0, 0, 10, 4) };
        panel.Children.Add(new TextBlock { Text = label, FontSize = 11 });
        control.HorizontalAlignment = HorizontalAlignment.Left;
        panel.Children.Add(control);
        return panel;
    }

    private static TextBlock Note(string text) => new() { Text = text, TextWrapping = TextWrapping.Wrap, FontSize = 11, Opacity = 0.7, Margin = new Thickness(0, 2, 0, 4) };

    private static Button MakeButton(string text, Action click)
    {
        var button = new Button { Content = text, Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 2, 4, 2) };
        button.Click += (_, _) => click();
        return button;
    }
}
