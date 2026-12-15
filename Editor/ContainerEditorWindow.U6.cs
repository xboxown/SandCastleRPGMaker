// Container Editor, Ultima 6 projects only: no Location (every container opens where the HUD's Carried Items are), no open view
// of its own (background, close button, item frame, open/close sounds), and in place of Max Volume a grid - cells across and down.
// Ultima 7 and Ultima 8 projects never run any of this.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class ContainerEditorWindow
{
    private sealed record U6SpriteChoice(string Group, string Name, string Display);

    private readonly StackPanel _u6Grid = new() { Margin = new Thickness(0, 0, 0, 8) };

    /// <summary>Hides what Ultima 6 has no use for, moves the World Sprite above the solid-size preview, and puts the grid where Location was.</summary>
    private void SetUpU6Layout()
    {
        // Location: its title, its note and its list (the two unnamed texts just before the list).
        if (LocationCombo.Parent is Panel settings)
        {
            int at = settings.Children.IndexOf(LocationCombo);
            for (int i = Math.Max(0, at - 2); i <= at; i++) settings.Children[i].Visibility = Visibility.Collapsed;
            settings.Children.Insert(at + 1, _u6Grid);
        }

        // Sprites and Sound: only the World Sprite stays - moved to the top of Behavior, right above the preview that shows it.
        if (WorldSpriteCombo.Parent is DockPanel spriteRow && spriteRow.Parent is Panel sprites && sprites.Parent is GroupBox spritesGroup
            && SolidSize.Parent is Panel behavior)
        {
            int at = sprites.Children.IndexOf(spriteRow);
            var title = sprites.Children[at - 1];
            sprites.Children.Remove(title);
            sprites.Children.Remove(spriteRow);
            int solid = behavior.Children.IndexOf(SolidSize);
            behavior.Children.Insert(solid, spriteRow);
            behavior.Children.Insert(solid, title);
            spritesGroup.Visibility = Visibility.Collapsed; // the locked sprite, the open view's background, its sounds, close button and item frame
            // Ultima 6's own looks (the user, issues.odt 2026-12-14 - Nuvie's chest frames): optional, each used only when set.
            int next = behavior.Children.IndexOf(spriteRow) + 1;
            foreach (var row in BuildU6Looks()) behavior.Children.Insert(next++, row);
        }

        // Starting Contents: the preview is the picked thing alone (BuildU6ContentsPreview) - its note says so; picking one to add shows it too.
        if (ContentsPreviewCanvas.Parent is Border pb && pb.Parent is Panel pp && pp.Children.IndexOf(pb) is int pi and > 0 && pp.Children[pi - 1] is TextBlock note)
        {
            _u6PreviewNote = note;
            note.Text = "Preview - the thing picked in the list below (or picked above to add), as it looks in the game; an animated one plays. Ultima 6: one thing to a cell - Columns x Rows of the Properties tab decide how many it holds.";
        }
        ContentsItemCombo.SelectionChanged += (_, _) => { if (ContainerListBox.SelectedItem is ContainerData c) BuildContentsPreview(c); };
    }

    private TextBlock? _u6PreviewNote;

    // ---------- Ultima 6: its looks while locked, magically locked and open ----------

    private sealed record U6Look(ComboBox Combo, Func<ContainerData, (string Group, string Name)> Get, Action<ContainerData, string, string> Set);
    private readonly List<U6Look> _u6Looks = new();
    private readonly CheckBox _u6MagicLocked = new() { Content = "Starts magically locked (no key or lockpick opens it - only Unlock Magic)", Margin = new Thickness(0, 2, 0, 8) };

    private IEnumerable<UIElement> BuildU6Looks()
    {
        UIElement Row(string title, string tip, Func<ContainerData, (string, string)> get, Action<ContainerData, string, string> set)
        {
            var combo = new ComboBox { DisplayMemberPath = "Name" };
            var look = new U6Look(combo, get, set);
            _u6Looks.Add(look);
            combo.SelectionChanged += (_, _) =>
            {
                if (_suppress || ContainerListBox.SelectedItem is not ContainerData c || combo.SelectedItem is not SpriteEntry sp) return;
                set(c, _sprites.Groups.FirstOrDefault(g => g.Sprites.Contains(sp))?.Name ?? string.Empty, sp.Name);
            };
            var expand = new Button { Content = "Expand...", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(8, 0, 0, 0), ToolTip = "Pick it from the Container folders' sprites, with their pictures." };
            expand.Click += (_, _) =>
            {
                if (ContainerListBox.SelectedItem is not ContainerData c) return;
                var (g, n) = get(c);
                if (SpriteBrowserWindow.Pick(this, _sprites, SpriteFolderIdentity.Container, null, g.Length > 0 ? g : null, n) is not { } picked) return;
                set(c, picked.Group, picked.Name);
                PopulateSpriteChoices(combo, picked.Group, picked.Name);
            };
            var clear = new Button { Content = "Clear", Padding = new Thickness(8, 1, 8, 1), Margin = new Thickness(6, 0, 0, 0), ToolTip = "None: this look isn't used." };
            clear.Click += (_, _) =>
            {
                if (ContainerListBox.SelectedItem is not ContainerData c) return;
                set(c, string.Empty, string.Empty);
                _suppress = true; combo.SelectedItem = null; _suppress = false;
            };
            var dock = new DockPanel { Margin = new Thickness(0, 0, 0, 8) };
            DockPanel.SetDock(clear, Dock.Right); DockPanel.SetDock(expand, Dock.Right);
            dock.Children.Add(clear); dock.Children.Add(expand); dock.Children.Add(combo);
            var panel = new StackPanel();
            panel.Children.Add(new TextBlock { Text = title, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 0, 0, 2), ToolTip = tip });
            panel.Children.Add(dock);
            return panel;
        }
        yield return Row("Locked Sprite (optional - how it looks while locked)", "Shown instead of the World Sprite while it is locked - on the map and in the inventory. Empty: locked or not, it looks the same.",
            c => (c.LockedSpriteGroup, c.LockedSpriteName), (c, g, n) => { c.LockedSpriteGroup = g; c.LockedSpriteName = n; });
        yield return Row("Magically Locked Sprite (optional)", "Shown while it is magically locked (Magic Lock, or Starts magically locked below). Empty: its Locked Sprite, else the World Sprite.",
            c => (c.MagicLockedSpriteGroup, c.MagicLockedSpriteName), (c, g, n) => { c.MagicLockedSpriteGroup = g; c.MagicLockedSpriteName = n; });
        yield return Row("Open Sprite (optional - how it looks opened)", "Set: Use opens it - on the map it shows this and what is inside spills out, Use again closes it; carried, it shows this while it is open in the inventory. Empty (a backpack): it never looks open.",
            c => (c.OpenSpriteGroup, c.OpenSpriteName), (c, g, n) => { c.OpenSpriteGroup = g; c.OpenSpriteName = n; });
        _u6MagicLocked.Checked += (_, _) => { if (!_suppress && ContainerListBox.SelectedItem is ContainerData c) c.IsMagicallyLocked = true; };
        _u6MagicLocked.Unchecked += (_, _) => { if (!_suppress && ContainerListBox.SelectedItem is ContainerData c) c.IsMagicallyLocked = false; };
        yield return _u6MagicLocked;
        yield return new TextBlock { Text = "As Ultima 6, The Savage Empire and Martian Dreams draw a chest or crate (Nuvie: closed, open, locked and magically locked are frames of its tile): each look here is used only when it is set.", TextWrapping = TextWrapping.Wrap, Foreground = System.Windows.Media.Brushes.DimGray, Margin = new Thickness(0, 0, 0, 8) };
    }

    /// <summary>The selected container's Ultima 6 looks and its magic lock, shown.</summary>
    private void LoadU6Looks(ContainerData container)
    {
        _suppress = true;
        foreach (var look in _u6Looks) { var (g, n) = look.Get(container); PopulateSpriteChoices(look.Combo, g.Length > 0 ? g : null, n); }
        _u6MagicLocked.IsChecked = container.IsMagicallyLocked;
        _suppress = false;
    }

    /// <summary>Ultima 6's Starting Contents preview (issues.odt 2026-12-08): not Ultima 7's free canvas - the thing picked in the list
    /// (or the one about to be added), at its own size doubled, its frames played if it is animated.</summary>
    private void BuildU6ContentsPreview()
    {
        ContentsPreviewCanvas.Background = System.Windows.Media.Brushes.Transparent;
        var (category, id) = _selectedContentsItem is { } picked ? (picked.Category, picked.ItemId)
            : ContentsCategoryCombo.SelectedItem is StartingContentsChoice { Category: var c } ? (c, ContentsItemCombo.SelectedItem switch
            {
                BookData b => b.Id, WorldObject o => o.Id, ContainerData k => k.Id, _ => -1
            }) : (ReferencedItemCategory.Object, -1);
        var sprite = id < 0 ? null : DollLook.ItemSprite(category, id, _objects, _books, Database, _sprites);
        int w = 16, h = 16;
        if (sprite?.Frames.FirstOrDefault()?.FilePath is { } f && System.IO.File.Exists(f))
            try { var bmp = new System.Windows.Media.Imaging.BitmapImage(new Uri(f)); w = Math.Max(8, bmp.PixelWidth); h = Math.Max(8, bmp.PixelHeight); } catch { }
        double scale = Math.Clamp(Math.Floor(96.0 / Math.Max(w, h)), 1, 4);
        ContentsPreviewCanvas.Width = w * scale; ContentsPreviewCanvas.Height = h * scale;
        if (ContentsPreviewCanvas.Parent is Border border) { border.Width = w * scale + 2; border.Height = h * scale + 2; border.Background = new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromRgb(0x22, 0x22, 0x22)); }
        if (sprite is null || sprite.Frames.Count == 0) return;
        var img = new Image { Width = w * scale, Height = h * scale, Stretch = System.Windows.Media.Stretch.Fill, IsHitTestVisible = false };
        System.Windows.Media.RenderOptions.SetBitmapScalingMode(img, System.Windows.Media.BitmapScalingMode.NearestNeighbor);
        _contentsPreviewAnimators.Add(new SpriteAnimator(sprite, img, _resources));
        ContentsPreviewCanvas.Children.Add(img);
    }

    /// <summary>The grid's fields for this container: X and Y are the HUD's Carried Items' (locked), Across / Down / Cell size its own.</summary>
    private void ShowU6Grid(ContainerData container)
    {
        _u6Grid.Children.Clear();
        var carried = ProjectSession.SettingsProvider?.Invoke().Ultima6.Hud.First(HudPieceKind.CarriedItems);
        if (container.U6Columns <= 0 || container.U6Rows <= 0 || container.U6CellSize <= 0) // first time: the HUD's own grid to start from
        {
            container.U6Columns = carried?.Columns ?? 4;
            container.U6Rows = carried?.Rows ?? 3;
            container.U6CellSize = carried?.CellSize ?? 16;
        }

        _u6Grid.Children.Add(new TextBlock { Text = "Inside it (opened)", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 0, 0, 2) });
        _u6Grid.Children.Add(new TextBlock
        {
            Text = carried is null
                ? "Opened, what it holds shows where the HUD's Carried Items are - this HUD has none yet (HUD Editor > Panel > Carried Items)."
                : "Opened, what it holds shows where the HUD's Carried Items are - X and Y come from there (HUD Editor) and can't be changed here.",
            Opacity = 0.6, FontSize = 11, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 2)
        });

        var capacity = new TextBlock { Opacity = 0.7, FontSize = 11, Margin = new Thickness(0, 2, 0, 0) };
        void ShowCapacity() => capacity.Text = $"Holds {container.U6Capacity ?? 0} things - {container.U6Columns} x {container.U6Rows} cells, the first one the container itself (Use it again to close it, as in Ultima 6).";

        var row = new WrapPanel();
        row.Children.Add(U6Field("X", (carried?.X ?? 0).ToString(), null));
        row.Children.Add(U6Field("Y", (carried?.Y ?? 0).ToString(), null));
        row.Children.Add(U6Field("Columns", container.U6Columns.ToString(), v => { container.U6Columns = Math.Clamp(v, 1, 20); ShowCapacity(); return container.U6Columns; }));
        row.Children.Add(U6Field("Rows", container.U6Rows.ToString(), v => { container.U6Rows = Math.Clamp(v, 1, 20); ShowCapacity(); return container.U6Rows; }));
        row.Children.Add(U6Field("Cell size (pixels)", container.U6CellSize.ToString(), v => container.U6CellSize = Math.Clamp(v, 4, 64)));
        _u6Grid.Children.Add(row);
        _u6Grid.Children.Add(U6EmptyCellPicker(container));
        ShowCapacity();
        _u6Grid.Children.Add(capacity);
    }

    /// <summary>A number box; set null: locked (shown, not editable). set returns the value kept (clamped).</summary>
    private static FrameworkElement U6Field(string label, string value, Func<int, int>? set)
    {
        var box = new TextBox { Width = 56, Text = value, IsReadOnly = set is null, IsEnabled = set is not null };
        if (set is not null)
        {
            void Commit()
            {
                if (int.TryParse(box.Text.Trim(), out int v)) box.Text = set(v).ToString();
            }
            box.LostFocus += (_, _) => Commit();
            box.KeyDown += (_, e) => { if (e.Key == Key.Enter) Commit(); };
            box.PreviewTextInput += (_, e) => e.Handled = !e.Text.All(char.IsDigit);
        }
        var panel = new StackPanel { Margin = new Thickness(0, 0, 10, 4) };
        panel.Children.Add(new TextBlock { Text = label });
        panel.Children.Add(box);
        return panel;
    }

    /// <summary>"Sprite of an empty cell (optional)" - as the HUD Editor's Carried Items has it (none: the HUD's own empty cell).</summary>
    private FrameworkElement U6EmptyCellPicker(ContainerData container)
    {
        var choices = new List<U6SpriteChoice> { new("", "", "(none - the HUD's Carried Items empty cell)") };
        foreach (var group in _sprites.FoldersFor(SpriteFolderIdentity.Paperdoll).Where(g => g.Name != SpriteDatabase.TilesetGroupName && g.Name != SpriteDatabase.FontsGroupName))
            choices.AddRange(group.Sprites.Select(s => new U6SpriteChoice(group.Name, s.Name, $"{s.Name}   ({group.Name})")));
        var combo = new ComboBox { Width = 260, ItemsSource = choices, DisplayMemberPath = nameof(U6SpriteChoice.Display) };
        var current = container.U6EmptyCell;
        combo.SelectedItem = choices.FirstOrDefault(c => c.Name == current.SpriteName && (c.Group == current.SpriteGroup || string.IsNullOrEmpty(current.SpriteGroup))) ?? choices[0];
        combo.SelectionChanged += (_, _) =>
        {
            var c = combo.SelectedItem as U6SpriteChoice;
            container.U6EmptyCell = new SpriteLink { SpriteGroup = c?.Group ?? "", SpriteName = c?.Name ?? "" };
        };
        var expand = new Button { Content = "Expand...", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(4, 0, 0, 0), ToolTip = "The Paperdoll folders and their sprites, with their pictures and a search box." };
        expand.Click += (_, _) =>
        {
            var now = combo.SelectedItem as U6SpriteChoice;
            if (SpriteBrowserWindow.Pick(this, _sprites, SpriteFolderIdentity.Paperdoll, null, now?.Group, now?.Name) is not { } picked) return;
            var choice = choices.FirstOrDefault(c => c.Group == picked.Group && c.Name == picked.Name);
            if (choice is null) { choice = new U6SpriteChoice(picked.Group, picked.Name, $"{picked.Name}   ({picked.Group})"); choices.Add(choice); combo.Items.Refresh(); }
            combo.SelectedItem = choice;
        };
        var pick = new StackPanel { Orientation = Orientation.Horizontal };
        pick.Children.Add(combo);
        pick.Children.Add(expand);
        var panel = new StackPanel { Margin = new Thickness(0, 0, 0, 2) };
        panel.Children.Add(new TextBlock { Text = "Sprite of an empty cell (optional)" });
        panel.Children.Add(pick);
        return panel;
    }
}
