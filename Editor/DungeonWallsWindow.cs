using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Mode > Dungeon Walls' window (Ultima 5's 3D dungeons; ultima5.txt items 29-30, issues.odt: the idea of Dungeon Craft's editor):
/// the project's 48 wall slots - pick one, then click near a square's side on the map to put it there (right-click takes a wall
/// away); double-click a slot to edit it - and the level's look, with a first-person preview from a square (Shift+click on the map).
/// </summary>
public sealed class DungeonWallsWindow : Window
{
    private readonly Ultima6Settings _u6;
    private readonly SpriteDatabase _sprites;
    private readonly Func<MapData?> _map;
    private readonly Action _changed;
    private readonly DungeonPictures _pictures;
    private readonly WrapPanel _slotPanel = new();
    private readonly Image _preview = new() { Width = 352, Height = 352, Stretch = Stretch.Fill };
    private readonly TextBlock _previewNote = new() { Margin = new Thickness(0, 4, 0, 0), TextWrapping = TextWrapping.Wrap };
    private readonly StackPanel _lookPanel = new();
    private WriteableBitmap? _bitmap;
    private const int PreviewW = 176, PreviewH = 176;

    /// <summary>The slot put on a click (0: the eraser).</summary>
    public int CurrentSlot { get; private set; } = 1;
    public int PreviewX { get; set; }
    public int PreviewY { get; set; }
    public int PreviewFacing { get; set; }

    public DungeonWallsWindow(Ultima6Settings u6, SpriteDatabase sprites, Func<int, BitmapSource?> tile, Func<MapData?> map, Action changed)
    {
        _u6 = u6;
        _sprites = sprites;
        _map = map;
        _changed = changed;
        _pictures = new DungeonPictures(sprites, tile, n => _u6.DungeonWallSlots.FirstOrDefault(s => s.Slot == n));
        Title = "Dungeon Walls (Ultima 5)";
        Width = 820;
        Height = 760;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        ShowInTaskbar = false;
        RenderOptions.SetBitmapScalingMode(_preview, BitmapScalingMode.NearestNeighbor);

        var root = new Grid { Margin = new Thickness(8) };
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var left = new StackPanel();
        left.Children.Add(new TextBlock
        {
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 6),
            Text = "Pick a wall slot, then click near a square's side on the map to put it there (drag to draw along); right-click a side to take its wall away. " +
                   "Double-click a slot to edit it: its pictures (wall, a door over it, an overlay over both) and what it does - open, secret, blocked, locked. " +
                   "Shift+click a square on the map: the preview looks from there. The map must be a 3D dungeon level (Maps tab, right-click it)."
        });
        left.Children.Add(new ScrollViewer { Content = _slotPanel, Height = 300, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        var slotButtons = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 6, 0, 0) };
        var edit = new Button { Content = "Edit Slot...", Padding = new Thickness(8, 2, 8, 2) };
        edit.Click += (_, _) => EditSlot(CurrentSlot);
        var eraser = new Button { Content = "Eraser (no wall)", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(6, 0, 0, 0) };
        eraser.Click += (_, _) => { CurrentSlot = 0; BuildSlots(); };
        slotButtons.Children.Add(edit);
        slotButtons.Children.Add(eraser);
        left.Children.Add(slotButtons);
        left.Children.Add(Legend());
        left.Children.Add(new TextBlock { Text = "This level's look", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 10, 0, 4) });
        left.Children.Add(_lookPanel);
        root.Children.Add(new ScrollViewer { Content = left, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });

        var right = new StackPanel { Margin = new Thickness(10, 0, 0, 0) };
        right.Children.Add(new Border { BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Child = _preview });
        var moves = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 6, 0, 0) };
        void Move(string label, Action act)
        {
            var b = new Button { Content = label, Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(2) };
            b.Click += (_, _) => { act(); RefreshPreview(); };
            moves.Children.Add(b);
        }
        Move("Turn Left", () => PreviewFacing = (PreviewFacing + 3) % 4);
        Move("Forward", () => Step(0));
        Move("Back", () => Step(2));
        Move("Turn Right", () => PreviewFacing = (PreviewFacing + 1) % 4);
        right.Children.Add(moves);
        right.Children.Add(_previewNote);
        Grid.SetColumn(right, 1);
        root.Children.Add(right);
        Content = root;

        PreviewKeyDown += (_, e) =>
        {
            switch (e.Key)
            {
                case Key.Left: PreviewFacing = (PreviewFacing + 3) % 4; break;
                case Key.Right: PreviewFacing = (PreviewFacing + 1) % 4; break;
                case Key.Up: Step(0); break;
                case Key.Down: Step(2); break;
                default: return;
            }
            e.Handled = true;
            RefreshPreview();
        };
        BuildSlots();
        BuildLook();
        RefreshPreview();
    }

    private void Step(int turn)
    {
        var way = DungeonRenderer.Ways[(PreviewFacing + turn) % 4];
        if (_map() is not { } map) return;
        int nx = PreviewX + way.Dx, ny = PreviewY + way.Dy;
        if (nx < 0 || ny < 0 || nx >= map.Width || ny >= map.Height) return;
        PreviewX = nx;
        PreviewY = ny;
    }

    private static Brush BrushOf(string colour) => new SolidColorBrush((Color)ColorConverter.ConvertFromString(colour));

    private FrameworkElement Legend()
    {
        var wrap = new WrapPanel { Margin = new Thickness(0, 8, 0, 0) };
        foreach (DungeonObstruction kind in Enum.GetValues(typeof(DungeonObstruction)))
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 10, 2) };
            row.Children.Add(new Border { Width = 12, Height = 12, Background = BrushOf(DungeonWallSlot.ColourOf(kind)), BorderBrush = Brushes.Black, BorderThickness = new Thickness(1), Margin = new Thickness(0, 0, 4, 0) });
            row.Children.Add(new TextBlock { Text = DungeonWallSlot.KindName(kind) });
            wrap.Children.Add(row);
        }
        return wrap;
    }

    private DungeonWallSlot? Slot(int n) => _u6.DungeonWallSlots.FirstOrDefault(s => s.Slot == n);

    private void BuildSlots()
    {
        _slotPanel.Children.Clear();
        for (int n = 1; n <= DungeonWalls.SlotCount; n++)
        {
            int slot = n;
            var s = Slot(slot);
            var picture = new Image { Width = 48, Height = 48, Stretch = Stretch.Uniform };
            RenderOptions.SetBitmapScalingMode(picture, BitmapScalingMode.NearestNeighbor);
            if (_pictures.SlotPicture(slot) is { } tex) picture.Source = BitmapSource.Create(tex.W, tex.H, 96, 96, PixelFormats.Bgra32, null, tex.Px, tex.W * 4);
            var stack = new StackPanel();
            stack.Children.Add(new Border { Width = 48, Height = 48, Background = Brushes.Black, Child = picture });
            stack.Children.Add(new Border { Height = 6, Background = s is null ? Brushes.Transparent : BrushOf(DungeonWallSlot.ColourOf(s.Kind)) });
            stack.Children.Add(new TextBlock { Text = s is { Name.Length: > 0 } ? $"{slot} {s.Name}" : slot.ToString(), FontSize = 10, Width = 52, TextTrimming = TextTrimming.CharacterEllipsis, HorizontalAlignment = HorizontalAlignment.Center });
            var button = new Border
            {
                Child = stack, Margin = new Thickness(2), Padding = new Thickness(2), Cursor = Cursors.Hand,
                BorderThickness = new Thickness(2), BorderBrush = slot == CurrentSlot ? Brushes.DodgerBlue : Brushes.Transparent,
                ToolTip = s is null ? $"Slot {slot}: empty - double-click to make it" : $"Slot {slot}: {DungeonWallSlot.KindName(s.Kind)}"
            };
            button.MouseLeftButtonDown += (_, e) =>
            {
                CurrentSlot = slot;
                if (e.ClickCount >= 2) EditSlot(slot);
                else BuildSlots();
            };
            _slotPanel.Children.Add(button);
        }
    }

    private void EditSlot(int n)
    {
        if (n <= 0) return;
        var existing = Slot(n);
        var copy = existing is null ? new DungeonWallSlot { Slot = n } : new DungeonWallSlot
        {
            Slot = n, Name = existing.Name, Kind = existing.Kind, Colour = existing.Colour, KeyItem = existing.KeyItem, UnlockSpell = existing.UnlockSpell,
            Wall = new SpriteLink { SpriteGroup = existing.Wall.SpriteGroup, SpriteName = existing.Wall.SpriteName },
            Door = new SpriteLink { SpriteGroup = existing.Door.SpriteGroup, SpriteName = existing.Door.SpriteName },
            Overlay = new SpriteLink { SpriteGroup = existing.Overlay.SpriteGroup, SpriteName = existing.Overlay.SpriteName }
        };
        var dialog = new DungeonSlotWindow(copy, _sprites) { Owner = this };
        if (dialog.ShowDialog() != true) return;
        _u6.DungeonWallSlots.RemoveAll(s => s.Slot == n);
        if (!dialog.Cleared) _u6.DungeonWallSlots.Add(copy);
        _u6.DungeonWallSlots.Sort((a, b) => a.Slot.CompareTo(b.Slot));
        _pictures.Forget();
        BuildSlots();
        _changed();
        RefreshPreview();
    }

    private void BuildLook()
    {
        _lookPanel.Children.Clear();
        if (_map() is not { } map) { _lookPanel.Children.Add(new TextBlock { Text = "(no map)" }); return; }
        var look = map.DungeonLook;
        StackPanel Row(string label, UIElement field)
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 2) };
            row.Children.Add(new TextBlock { Text = label, Width = 190, VerticalAlignment = VerticalAlignment.Center });
            row.Children.Add(field);
            _lookPanel.Children.Add(row);
            return row;
        }
        TextBox Text(string value, Action<string> set, double width = 90)
        {
            var box = new TextBox { Text = value, Width = width };
            box.LostFocus += (_, _) => { set(box.Text.Trim()); _changed(); RefreshPreview(); };
            return box;
        }
        Row("Ceiling colour (#RRGGBB)", Text(look.CeilingColour, v => look.CeilingColour = v));
        Row("Floor colour (#RRGGBB)", Text(look.FloorColour, v => look.FloorColour = v));
        var fromTiles = new CheckBox { IsChecked = look.FloorFromTiles, Content = "the map's own tile in each square (else the colour)" };
        fromTiles.Click += (_, _) => { look.FloorFromTiles = fromTiles.IsChecked == true; _changed(); RefreshPreview(); };
        Row("Floor", fromTiles);
        Row("Ceiling picture", DungeonSlotWindow.SpriteField(this, _sprites, look.Ceiling, link => { look.Ceiling = link; _pictures.Forget(); _changed(); RefreshPreview(); }));
        Row("Sight (squares)", Text(look.SightSquares.ToString(), v => { if (int.TryParse(v, out int n)) look.SightSquares = Math.Clamp(n, 1, 32); }, 50));
        var fade = new CheckBox { IsChecked = look.Fade, Content = "darker further away (torchlight)" };
        fade.Click += (_, _) => { look.Fade = fade.IsChecked == true; _changed(); RefreshPreview(); };
        Row("Fade", fade);
    }

    /// <summary>The map changed (another map, a wall put, a tile painted): the look's fields and the preview again.</summary>
    public void MapChanged(bool lookToo)
    {
        if (lookToo) BuildLook();
        if (_map() is { } map) { PreviewX = Math.Clamp(PreviewX, 0, Math.Max(0, map.Width - 1)); PreviewY = Math.Clamp(PreviewY, 0, Math.Max(0, map.Height - 1)); }
        RefreshPreview();
    }

    public void RefreshPreview()
    {
        if (_map() is not { } map) return;
        _bitmap ??= new WriteableBitmap(PreviewW, PreviewH, 96, 96, PixelFormats.Bgra32, null);
        _preview.Source = _bitmap;
        var px = new int[PreviewW * PreviewH];
        DungeonRenderer.Render(map, DungeonWalls.Index(map), _pictures, PreviewX + 0.5, PreviewY + 0.5, PreviewFacing, PreviewW, PreviewH, px, new double[PreviewW],
            Array.Empty<(double, double, BitmapSource, double)>());
        _bitmap.WritePixels(new Int32Rect(0, 0, PreviewW, PreviewH), px, PreviewW * 4, 0);
        _previewNote.Text = $"From square ({PreviewX}, {PreviewY}), looking {DungeonRenderer.Ways[PreviewFacing].Name}. Arrow keys here walk and turn." +
                            (map.IsDungeon3D ? "" : "\nThis map isn't a 3D dungeon level yet: Maps tab, right-click it > 3D dungeon level.");
    }
}

/// <summary>A dungeon wall slot (Dungeon Walls > Edit Slot): its name, pictures and what it does.</summary>
public sealed class DungeonSlotWindow : Window
{
    public bool Cleared { get; private set; }

    public DungeonSlotWindow(DungeonWallSlot slot, SpriteDatabase sprites)
    {
        Title = $"Wall slot {slot.Slot}";
        Width = 560;
        SizeToContent = SizeToContent.Height;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        ResizeMode = ResizeMode.NoResize;
        ShowInTaskbar = false;
        var panel = new StackPanel { Margin = new Thickness(10) };
        void Row(string label, UIElement field)
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 3, 0, 3) };
            row.Children.Add(new TextBlock { Text = label, Width = 170, VerticalAlignment = VerticalAlignment.Center });
            row.Children.Add(field);
            panel.Children.Add(row);
        }
        var name = new TextBox { Text = slot.Name, Width = 220 };
        Row("Name", name);
        Row("Wall picture", SpriteField(this, sprites, slot.Wall, l => slot.Wall = l));
        Row("Door (over the wall)", SpriteField(this, sprites, slot.Door, l => slot.Door = l));
        Row("Overlay (over both)", SpriteField(this, sprites, slot.Overlay, l => slot.Overlay = l));
        var colour = new TextBox { Text = slot.Colour, Width = 90, ToolTip = "No picture: the wall is this flat colour (#RRGGBB), as Ultima 5's dungeons" };
        Row("No picture: colour", colour);
        var kinds = new StackPanel();
        foreach (DungeonObstruction kind in Enum.GetValues(typeof(DungeonObstruction)))
        {
            var k = kind;
            var radio = new RadioButton { Content = DungeonWallSlot.KindName(kind), IsChecked = slot.Kind == kind, GroupName = "kind", Margin = new Thickness(0, 1, 0, 1) };
            radio.Checked += (_, _) => slot.Kind = k;
            kinds.Children.Add(radio);
        }
        Row("What it does", kinds);
        var key = new TextBox { Text = slot.KeyItem, Width = 220, ToolTip = "Locked, a key opens it: the party passes while someone carries an object of this name" };
        Row("Key (an object's name)", key);
        var spell = new TextBox { Text = slot.UnlockSpell, Width = 220, ToolTip = "Locked, a spell opens it: the spell's name (its event uses Dungeon Wall to open it)" };
        Row("Unlock spell (its name)", spell);
        panel.Children.Add(new TextBlock
        {
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 6, 0, 6), Opacity = 0.8,
            Text = "Every slot with a picture is drawn; without one, a flat wall of its colour (but Open: nothing). Open and Open, secret: the party walks through. Locked: an event opens it (Dungeon Wall puts another slot there - Jimmy, a lever). " +
                   "Locked, a key opens it: the party passes while carrying the key."
        });
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        var clear = new Button { Content = "Clear Slot", Padding = new Thickness(10, 2, 10, 2), Margin = new Thickness(0, 0, 20, 0) };
        clear.Click += (_, _) => { Cleared = true; DialogResult = true; };
        var ok = new Button { Content = "OK", IsDefault = true, Padding = new Thickness(16, 2, 16, 2), Margin = new Thickness(0, 0, 6, 0) };
        ok.Click += (_, _) => { slot.Name = name.Text.Trim(); slot.KeyItem = key.Text.Trim(); slot.UnlockSpell = spell.Text.Trim(); slot.Colour = colour.Text.Trim(); DialogResult = true; };
        var cancel = new Button { Content = "Cancel", IsCancel = true, Padding = new Thickness(10, 2, 10, 2) };
        buttons.Children.Add(clear);
        buttons.Children.Add(ok);
        buttons.Children.Add(cancel);
        panel.Children.Add(buttons);
        Content = panel;
    }

    /// <summary>A sprite chosen from every folder (Pick... opens the sprite browser with its pictures).</summary>
    public static FrameworkElement SpriteField(Window owner, SpriteDatabase sprites, SpriteLink current, Action<SpriteLink> set)
    {
        var row = new StackPanel { Orientation = Orientation.Horizontal };
        var label = new TextBlock { Width = 200, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis };
        void Show(SpriteLink l) => label.Text = l.IsSet ? $"{l.SpriteName} ({l.SpriteGroup})" : "(none)";
        Show(current);
        var pick = new Button { Content = "Pick...", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(4, 0, 0, 0) };
        pick.Click += (_, _) =>
        {
            if (SpriteBrowserWindow.Pick(owner, sprites, SpriteFolderIdentity.None, null, current.SpriteGroup, current.SpriteName) is not { } picked) return;
            current = new SpriteLink { SpriteGroup = picked.Group, SpriteName = picked.Name };
            Show(current);
            set(current);
        };
        var none = new Button { Content = "None", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(4, 0, 0, 0) };
        none.Click += (_, _) => { current = new SpriteLink(); Show(current); set(current); };
        row.Children.Add(label);
        row.Children.Add(pick);
        row.Children.Add(none);
        return row;
    }
}
