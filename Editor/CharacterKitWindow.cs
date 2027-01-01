using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Tools > Character Kits (b1153 - the user: "the Character Kit needs to be a dream come true"): new creatures built from characters.
/// Every part is a character made in the Character Editor (its picture, stats and events); glued here into a creature its own AI no
/// longer applies - the leader (the head) runs them all, and together they are ONE new creature, placed from the Map Editor like any
/// character (each placed one its own copy). The canvas shows it as glued - the leader in the middle, parts at their places (drag
/// them), the trail body behind. Its AI: the engine's (with the kit's rules), mixed, or its events alone. Examples: the Silver Serpent.
/// </summary>
public sealed class CharacterKitWindow : Window
{
    private readonly CharacterDatabase _characters;
    private readonly SpriteDatabase _sprites;
    private readonly StatDatabase _stats;
    private readonly PoseDatabase _poses;
    private readonly ListBox _list = new() { Width = 220 };
    private readonly Canvas _canvas = new() { Width = Cells * Cell, Height = Cells * Cell, Background = new SolidColorBrush(Color.FromRgb(36, 52, 36)), ClipToBounds = true };
    private readonly StackPanel _settings = new() { Margin = new Thickness(8) };
    private const int Cells = 11, Cell = 40, Mid = Cells / 2;
    private CharacterDefinition? _creature;
    private KitPartKind? _dragging;

    private readonly ResourceDatabase? _resources;
    private readonly BookDatabase? _books;
    private readonly ObjectDatabase? _objects;

    public CharacterKitWindow(CharacterDatabase characters, SpriteDatabase sprites, StatDatabase stats, PoseDatabase poses,
        ResourceDatabase? resources = null, BookDatabase? books = null, ObjectDatabase? objects = null)
    {
        _characters = characters; _sprites = sprites; _stats = stats; _poses = poses; _resources = resources; _books = books; _objects = objects;
        Title = "Character Kits - creatures built from characters";
        Width = 1250; Height = 820; WindowStartupLocation = WindowStartupLocation.CenterOwner;
        var root = new DockPanel { Margin = new Thickness(8) };

        var left = new StackPanel { Width = 230 };
        left.Children.Add(new TextBlock { Text = "Creatures", FontWeight = FontWeights.Bold });
        left.Children.Add(new TextBlock { Text = "A creature is led by one character; its parts are other characters glued to it.", TextWrapping = TextWrapping.Wrap, Foreground = Brushes.DimGray, Margin = new Thickness(0, 2, 0, 6) });
        _list.Height = 380;
        _list.SelectionChanged += (_, _) => { _creature = (_list.SelectedItem as ListBoxItem)?.Tag as CharacterDefinition; Show(); };
        left.Children.Add(_list);
        var leaders = new ComboBox { Margin = new Thickness(0, 6, 0, 0) };
        var newButton = new Button { Content = "New creature led by this character", Margin = new Thickness(0, 4, 0, 0) };
        newButton.Click += (_, _) =>
        {
            if (leaders.SelectedItem is not ComboBoxItem { Tag: CharacterDefinition leader }) return;
            leader.Kit ??= new CharacterKitSettings();
            leader.Kit.Enabled = true;
            Refresh(leader);
        };
        left.Children.Add(new TextBlock { Text = "Leader (the head):", Margin = new Thickness(0, 10, 0, 0) });
        left.Children.Add(leaders);
        left.Children.Add(newButton);
        var unglue = new Button { Content = "Un-glue this creature", Margin = new Thickness(0, 4, 0, 0), ToolTip = "Its characters become ordinary characters again (nothing is deleted)" };
        unglue.Click += (_, _) => { if (_creature is null) return; _creature.Kit.Enabled = false; Refresh(null); };
        left.Children.Add(unglue);
        var delete = new Button { Content = "Delete this creature and its characters", Margin = new Thickness(0, 4, 0, 0), Foreground = Brushes.DarkRed,
            ToolTip = "Deletes the leader and every character made for it (its body, its parts) - a part character another creature also uses is kept" };
        delete.Click += (_, _) => DeleteCreature();
        left.Children.Add(delete);
        left.Children.Add(new TextBlock { Text = "Creature kind (a guide for each):", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 16, 0, 2) });
        var kinds = new ComboBox { ItemsSource = CreatureKinds.All.Select(k => $"{k.Name}  -  {k.Examples}").ToList(), SelectedIndex = 0, ToolTip = "Twelve of the most common kinds. The Kit isn't limited to them - they are starting points." };
        left.Children.Add(kinds);
        var guide = new Button { Content = "Show the guide...", Margin = new Thickness(0, 4, 0, 0) };
        guide.Click += (_, _) =>
        {
            var kind = CreatureKinds.All[Math.Max(0, kinds.SelectedIndex)];
            CreatureKinds.ShowGuide(this, kind, _creature is null ? null : () => { kind.Apply(_creature.Kit); Show(); MessageBox.Show(this, $"\"{_creature.Name}\" is set up as a {kind.Name}. Its suggested event pages are added (empty: the guide says what to put in them). Add its parts, pick its pictures, and place it.", Title); });
        };
        left.Children.Add(guide);
        left.Children.Add(new TextBlock { Text = "Examples (built with the Kit):", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 16, 0, 2) });
        var folder = new ComboBox { ItemsSource = _sprites.Groups.Select(g => g.Name).ToList() };
        folder.SelectedItem = _sprites.Groups.FirstOrDefault(g => g.Name.Replace(" ", "").Contains("snake", StringComparison.OrdinalIgnoreCase) || g.Name.Contains("Nake", StringComparison.OrdinalIgnoreCase) || g.Name.Contains("serpent", StringComparison.OrdinalIgnoreCase))?.Name;
        left.Children.Add(new TextBlock { Text = "Its pictures' folder:", Foreground = Brushes.DimGray });
        left.Children.Add(folder);
        var serpent = new Button { Content = "Make the Silver Serpent", Margin = new Thickness(0, 4, 0, 0), ToolTip = "Two characters (its head and its body) and a creature gluing them, as Ultima 6's: STR 60, DEX 21, INT 8, 200 HP" };
        serpent.Click += (_, _) => { if (folder.SelectedItem is string g) MakeSilverSerpent(g); };
        left.Children.Add(serpent);
        leaders.ItemsSource = _characters.Characters.Where(c => !c.IsTestPlayer).Select(c => new ComboBoxItem { Content = c.Name, Tag = c }).ToList();
        DockPanel.SetDock(left, Dock.Left);
        root.Children.Add(left);

        var middle = new StackPanel { Margin = new Thickness(10, 0, 10, 0) };
        middle.Children.Add(new TextBlock { Text = "The creature as glued (drag a part to move it; the leader stays in the middle, facing south)", Foreground = Brushes.DimGray });
        middle.Children.Add(new Border { Child = _canvas, BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1) });
        _canvas.MouseLeftButtonDown += CanvasDown; _canvas.MouseMove += CanvasMove; _canvas.MouseLeftButtonUp += (_, _) => { _dragging = null; _canvas.ReleaseMouseCapture(); };
        DockPanel.SetDock(middle, Dock.Left);
        root.Children.Add(middle);

        root.Children.Add(new ScrollViewer { Content = _settings, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        Content = root;
        Refresh(null);
    }

    private void Refresh(CharacterDefinition? select)
    {
        var items = _characters.Characters.Where(c => c.Kit?.Enabled == true).Select(c => new ListBoxItem { Content = c.Name, Tag = c }).ToList();
        _list.ItemsSource = items;
        _list.SelectedItem = items.FirstOrDefault(i => i.Tag == select) ?? items.FirstOrDefault();
        _creature = (_list.SelectedItem as ListBoxItem)?.Tag as CharacterDefinition;
        Show();
    }

    // ---------------- the canvas ----------------

    private void Show()
    {
        DrawCanvas();
        _settings.Children.Clear();
        if (_creature is null) { _settings.Children.Add(new TextBlock { Text = "No creature yet: pick a leader and press \"New creature\", or make an example.", TextWrapping = TextWrapping.Wrap }); return; }
        var kit = _creature.Kit;
        TextBlock Head(string t) => new() { Text = t, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 10, 0, 2) };
        TextBlock Note(string t) => new() { Text = t, TextWrapping = TextWrapping.Wrap, Foreground = Brushes.DimGray, Margin = new Thickness(0, 0, 0, 4) };
        CheckBox Check(string label, bool v, Action<bool> set) { var c = new CheckBox { Content = label, IsChecked = v, Margin = new Thickness(0, 2, 0, 2) }; c.Checked += (_, _) => { set(true); DrawCanvas(); }; c.Unchecked += (_, _) => { set(false); DrawCanvas(); }; return c; }
        FrameworkElement Number(string label, int v, int min, int max, Action<int> set)
        {
            var row = new WrapPanel { Margin = new Thickness(0, 2, 0, 2) };
            row.Children.Add(new TextBlock { Text = label, Width = 250, VerticalAlignment = VerticalAlignment.Center });
            var box = new TextBox { Text = v.ToString(), Width = 60 };
            box.LostFocus += (_, _) => { if (int.TryParse(box.Text, out int n)) { n = Math.Clamp(n, min, max); set(n); box.Text = n.ToString(); DrawCanvas(); } };
            row.Children.Add(box);
            return row;
        }
        FrameworkElement Choice<T>(string label, T v, Action<T> set) where T : struct, Enum
        {
            var row = new WrapPanel { Margin = new Thickness(0, 2, 0, 2) };
            row.Children.Add(new TextBlock { Text = label, Width = 250, VerticalAlignment = VerticalAlignment.Center });
            var box = new ComboBox { Width = 150, ItemsSource = Enum.GetValues<T>(), SelectedItem = v };
            box.SelectionChanged += (_, _) => { if (box.SelectedItem is T t) { set(t); Show(); } };
            row.Children.Add(box);
            return row;
        }
        FrameworkElement CharacterChoice(string label, int id, Action<int> set)
        {
            var row = new WrapPanel { Margin = new Thickness(0, 2, 0, 2) };
            row.Children.Add(new TextBlock { Text = label, Width = 250, VerticalAlignment = VerticalAlignment.Center });
            var list = new List<ComboBoxItem> { new() { Content = "(the leader's own)", Tag = -1 } };
            list.AddRange(_characters.Characters.Where(c => !c.IsTestPlayer && c != _creature).Select(c => new ComboBoxItem { Content = c.Name, Tag = c.Id }));
            var box = new ComboBox { Width = 200, ItemsSource = list, SelectedItem = list.FirstOrDefault(i => (int)i.Tag == id) ?? list[0] };
            box.SelectionChanged += (_, _) => { if (box.SelectedItem is ComboBoxItem { Tag: int n }) { set(n); DrawCanvas(); } };
            row.Children.Add(box);
            return row;
        }

        _settings.Children.Add(new TextBlock { Text = _creature.Name, FontSize = 18, FontWeight = FontWeights.Bold });
        _settings.Children.Add(Note("Led by this character (its stats, hit points, attack and events are the creature's). Its parts' own AI no longer applies: the leader runs them."));
        _settings.Children.Add(Head("How it takes up room"));
        _settings.Children.Add(Choice("Room", kit.Room, v => kit.Room = v));
        _settings.Children.Add(Note(kit.Room switch
        {
            KitRoom.Trail => "Trail (snake-like): its body follows the path its head took, laid on free squares, curling round walls, trees and things; with too little room it starts shorter and grows as it moves.",
            KitRoom.SolidBlock => "Solid block (dragon-like): the whole shape must fit - it only steps, and turns its parts round, where every part's square is free. Stuck, it keeps looking for a way out.",
            _ => "Rooted (vine-like): the leader never moves; its parts grow only on free squares."
        }));
        _settings.Children.Add(Head("Who runs it"));
        _settings.Children.Add(Choice("AI", kit.Ai, v => kit.Ai = v));
        _settings.Children.Add(Note(kit.Ai switch
        {
            KitAi.Engine => "Engine: the game's own AI with the kit's rules below (the Silver Serpent).",
            KitAi.Mixed => "Mixed: the game's AI, and the leader's events (On Its Turn, On Part Hit...) may step in.",
            _ => "Events only: the game's AI does nothing - the leader's events run the whole creature each turn (On Its Turn)."
        }));
        _settings.Children.Add(Head("Its stats"));
        _settings.Children.Add(Choice("Parts' stats", kit.StatRule, v => kit.StatRule = v));
        _settings.Children.Add(Note(kit.StatRule == KitStatRule.Separate
            ? "Separate: each part keeps its own hit points, strength, dexterity... (a vine's pods) - kill the leader to end them all."
            : "Combined: every part's hit points, strength, dexterity, intelligence, immunities and attributes ADD to the leader's - one single monster (head 20 HP + tail 40 + feet 30 + body 10 = 100)."));
        _settings.Children.Add(Check("Its AI brings the leader beside its target before striking", kit.HeadSeeks, v => kit.HeadSeeks = v));
        _settings.Children.Add(Check("The leader destroyed: every part goes with it", kit.LeaderDeathEndsAll, v => kit.LeaderDeathEndsAll = v));

        _settings.Children.Add(Head("Trail body (follows the leader like the Snake game)"));
        _settings.Children.Add(Number("Segments (0: none)", kit.TrailLength, 0, 40, v => kit.TrailLength = v));
        _settings.Children.Add(CharacterChoice("The segments are this character", kit.TrailCharacterId, v => kit.TrailCharacterId = v));
        _settings.Children.Add(Check("Never steps back into its neck or across its own body", kit.NoReverse, v => kit.NoReverse = v));
        _settings.Children.Add(Number("A blow to a segment: % to the leader", kit.DamageToLeader, 0, 100, v => kit.DamageToLeader = v));
        _settings.Children.Add(Check("Segments can be attacked", kit.PartsCanBeHit, v => kit.PartsCanBeHit = v));
        _settings.Children.Add(Check("Segments block the way", kit.PartsBlock, v => kit.PartsBlock = v));
        var fill = new WrapPanel { Margin = new Thickness(0, 4, 0, 0) };
        var folders = new ComboBox { Width = 200, ItemsSource = _sprites.Groups.Select(g => g.Name).ToList() };
        var fillButton = new Button { Content = "Fill its pictures from this folder", Margin = new Thickness(6, 0, 0, 0) };
        fillButton.Click += (_, _) => { if (folders.SelectedItem is string g) { int n = KitLooks.Fill(_sprites, kit.TrailLooks, g); MessageBox.Show(this, $"{n} of 18 pictures found in \"{g}\" (corners, straights and tails told apart by the pictures themselves).", Title); DrawCanvas(); } };
        fill.Children.Add(folders); fill.Children.Add(fillButton);
        _settings.Children.Add(fill);
        _settings.Children.Add(Note("Heads, bites, straights, corners and tails: each segment shows the picture its neighbours ask for (set one by one on the leader's Character Editor > Character Kit tab)."));

        _settings.Children.Add(Head("Parts (characters glued on)"));
        var add = new WrapPanel();
        var partPick = new ComboBox { Width = 200, ItemsSource = _characters.Characters.Where(c => !c.IsTestPlayer && c != _creature).Select(c => new ComboBoxItem { Content = c.Name, Tag = c }).ToList() };
        var addButton = new Button { Content = "Add as a part", Margin = new Thickness(6, 0, 0, 0) };
        addButton.Click += (_, _) =>
        {
            if (partPick.SelectedItem is not ComboBoxItem { Tag: CharacterDefinition pc }) return;
            kit.PartKinds.Add(new KitPartKind { Name = pc.Name, CharacterId = pc.Id, Movement = KitPartMovement.StaysBeside, OffsetX = 1, OffsetY = 0 });
            Show();
        };
        add.Children.Add(partPick); add.Children.Add(addButton);
        _settings.Children.Add(add);
        foreach (var part in kit.PartKinds.ToList())
        {
            var box = new GroupBox { Header = $"{part.Name}  (at {part.OffsetX}, {part.OffsetY} from the leader)", Margin = new Thickness(0, 6, 0, 0) };
            var p = new StackPanel();
            p.Children.Add(Choice("Moves", part.Movement, v => part.Movement = v));
            if (part.Movement == KitPartMovement.Free) p.Children.Add(Number("Never further from the leader than (cells)", part.Reach, 1, 20, v => part.Reach = v));
            p.Children.Add(Number("A blow to it: % to the leader", part.DamageToLeader, 0, 100, v => part.DamageToLeader = v));
            p.Children.Add(Check("Has its own hit points too", part.OwnHitPoints, v => part.OwnHitPoints = v));
            p.Children.Add(Check("Can be attacked", part.CanBeHit, v => part.CanBeHit = v));
            p.Children.Add(Check("Blocks the way", part.Blocks, v => part.Blocks = v));
            p.Children.Add(Check("Strikes on its own turn (a claw, a tentacle)", part.AttacksOnOwnTurn, v => part.AttacksOnOwnTurn = v));
            p.Children.Add(Number("Hidden until someone is within (cells; 0 always seen)", part.HiddenUntilWithin, 0, 20, v => part.HiddenUntilWithin = v));
            p.Children.Add(Choice("Who runs it", part.Ai, v => part.Ai = v));
            p.Children.Add(Choice("Its stats", part.StatRule, v => part.StatRule = v));
            p.Children.Add(Check("Destroying it kills the leader (a heart, a brain)", part.LeaderDiesWithIt, v => part.LeaderDiesWithIt = v));
            var dmg = new WrapPanel();
            dmg.Children.Add(new TextBlock { Text = "Only hurt by (empty: anything): ", VerticalAlignment = VerticalAlignment.Center });
            foreach (var dt in Enum.GetValues<DamageType>())
            {
                var c = new CheckBox { Content = dt.ToString(), IsChecked = part.OnlyHurtByDamage.Contains(dt), Margin = new Thickness(4, 0, 4, 0) };
                c.Checked += (_, _) => { if (!part.OnlyHurtByDamage.Contains(dt)) part.OnlyHurtByDamage.Add(dt); };
                c.Unchecked += (_, _) => part.OnlyHurtByDamage.Remove(dt);
                dmg.Children.Add(c);
            }
            p.Children.Add(dmg);
            var remove = new Button { Content = "Remove this part", HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 4, 0, 0) };
            remove.Click += (_, _) => { kit.PartKinds.Remove(part); Show(); };
            p.Children.Add(remove);
            box.Content = p;
            _settings.Children.Add(box);
        }

        _settings.Children.Add(Head("Event pages (what it does when...)"));
        _settings.Children.Add(Note("Each page: a trigger, then the commands it runs as the creature. With AI \"Events only\", Each Turn runs the whole creature. Pages on one part fire for that part only."));
        var addPage = new Button { Content = "Add an event page", HorizontalAlignment = HorizontalAlignment.Left };
        addPage.Click += (_, _) => { kit.Events.Add(new KitEventPage { Trigger = KitTrigger.EachTurn, Value = 1 }); Show(); };
        _settings.Children.Add(addPage);
        foreach (var page in kit.Events.ToList())
        {
            var box = new GroupBox { Header = $"{Nice(page.Trigger)}{(page.Part >= 0 && page.Part < kit.PartKinds.Count ? " - part: " + kit.PartKinds[page.Part].Name : "")}  ({page.Commands.Count} commands)", Margin = new Thickness(0, 6, 0, 0) };
            var p = new StackPanel();
            if (page.Note.Length > 0) p.Children.Add(Note("Suggested: " + page.Note));
            p.Children.Add(Choice("When", page.Trigger, v => page.Trigger = v));
            var parts = new List<ComboBoxItem> { new() { Content = "the whole creature", Tag = -1 } };
            for (int i = 0; i < kit.PartKinds.Count; i++) parts.Add(new ComboBoxItem { Content = kit.PartKinds[i].Name, Tag = i });
            var partRow = new WrapPanel(); partRow.Children.Add(new TextBlock { Text = "On", Width = 250 });
            var partBox = new ComboBox { Width = 200, ItemsSource = parts, SelectedItem = parts.FirstOrDefault(x => (int)x.Tag == page.Part) ?? parts[0] };
            partBox.SelectionChanged += (_, _) => { if (partBox.SelectedItem is ComboBoxItem { Tag: int n }) page.Part = n; };
            partRow.Children.Add(partBox); p.Children.Add(partRow);
            if (page.Trigger is KitTrigger.OnAilmentGained or KitTrigger.OnAilmentCured or KitTrigger.OnProtected)
                p.Children.Add(Choice("Which (None: any)", page.Ailment, v => page.Ailment = v));
            if (page.Trigger == KitTrigger.OnHealthBelow) p.Children.Add(Number("Health falls below (% of full)", page.Value, 1, 99, v => page.Value = v));
            if (page.Trigger == KitTrigger.EachTurn) p.Children.Add(Number("Every (turns; 1 every turn)", page.Value, 1, 1000, v => page.Value = v));
            if (page.Trigger is KitTrigger.OnSeesTarget or KitTrigger.OnLosesTarget) p.Children.Add(Number("Within (cells)", page.Value, 1, 40, v => page.Value = v));
            var row = new WrapPanel { Margin = new Thickness(0, 4, 0, 0) };
            var editCmds = new Button { Content = "Edit its commands..." };
            editCmds.Click += (_, _) => { EditCommands(page); Show(); };
            var del = new Button { Content = "Remove page", Margin = new Thickness(6, 0, 0, 0) };
            del.Click += (_, _) => { kit.Events.Remove(page); Show(); };
            row.Children.Add(editCmds); row.Children.Add(del);
            p.Children.Add(row);
            box.Content = p;
            _settings.Children.Add(box);
        }

        _settings.Children.Add(Head("Grower (optional: new parts in time - a vine's pod, a Leviathan's maw)"));
        _settings.Children.Add(Check("Grows new parts", kit.Grower.Enabled, v => kit.Grower.Enabled = v));
        if (kit.Grower.Enabled)
        {
            _settings.Children.Add(Number("Every (turns)", kit.Grower.EveryTurns, 1, 100, v => kit.Grower.EveryTurns = v));
            _settings.Children.Add(Number("At most (parts)", kit.Grower.Most, 1, 64, v => kit.Grower.Most = v));
            _settings.Children.Add(Number("Within (cells of the leader)", kit.Grower.Radius, 1, 20, v => kit.Grower.Radius = v));
            _settings.Children.Add(Check("Only on spot cells put on the map", kit.Grower.OnlyOnSpots, v => kit.Grower.OnlyOnSpots = v));
        }
    }

    /// <summary>The creature gone, with the characters it was built from (the user, issues.odt 2026-12-31) - a part character another creature
    /// also uses, or the main character, is kept.</summary>
    private void DeleteCreature()
    {
        if (_creature is null) return;
        var kit = _creature.Kit;
        var ids = new HashSet<int> { _creature.Id };
        if (kit.TrailCharacterId >= 0) ids.Add(kit.TrailCharacterId);
        foreach (var p in kit.PartKinds) ids.Add(p.CharacterId);
        var others = _characters.Characters.Where(c => c != _creature && c.Kit?.Enabled == true);
        foreach (var o in others) { ids.Remove(o.Id); if (o.Kit.TrailCharacterId >= 0 && o.Kit.TrailCharacterId != _creature.Id) ids.Remove(o.Kit.TrailCharacterId); foreach (var p in o.Kit.PartKinds) ids.Remove(p.CharacterId); }
        var gone = _characters.Characters.Where(c => ids.Contains(c.Id) && !c.IsTestPlayer).ToList();
        if (MessageBox.Show(this, $"Delete the creature \"{_creature.Name}\" and these characters?\n\n  " + string.Join("\n  ", gone.Select(c => c.Name)) + "\n\nThis cannot be undone (places where it stands on maps are left as with the Character Editor's Delete).",
            Title, MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes) return;
        foreach (var c in gone) _characters.Characters.Remove(c);
        Refresh(null);
    }

    private static string Nice(KitTrigger t) => t switch
    {
        KitTrigger.Create => "When it appears", KitTrigger.EachTurn => "Each turn", KitTrigger.OnKilled => "On killed",
        KitTrigger.OnLeaderDestroyed => "On leader destroyed", KitTrigger.OnPartDestroyed => "On part destroyed", KitTrigger.OnHit => "On hit",
        KitTrigger.OnHealthBelow => "On health below", KitTrigger.OnSeesTarget => "On sees target", KitTrigger.OnLosesTarget => "On loses target",
        KitTrigger.OnStrikes => "On strikes", KitTrigger.OnCollide => "On bumps into something", KitTrigger.OnStuck => "On stuck (no way to its target)", KitTrigger.OnPartGrown => "On part grown",
        KitTrigger.OnPartEmerges => "On part emerges", KitTrigger.OnAilmentGained => "On ailment gained", KitTrigger.OnAilmentCured => "On ailment cured",
        KitTrigger.OnHealed => "On healed", KitTrigger.OnProtected => "On protected", _ => t.ToString()
    };

    /// <summary>The shared event command editor (as the Character Editor's Talk tab) on one page's commands.</summary>
    private void EditCommands(KitEventPage page)
    {
        var cmdPage = new EventCommandPage { Label = "1", Commands = page.Commands };
        var editor = new EventEditorControl
        {
            ResourceDatabase = _resources, Variables = ProjectSession.VariablesProvider?.Invoke(), CurrentBookLocalVariables = new List<VariableDefinition>(),
            Books = _books, Objects = _objects, Containers = ProjectSession.ContainersProvider?.Invoke(), Sprites = _sprites
        };
        editor.SelfCharacter = _creature;
        editor.Pages = new System.Collections.ObjectModel.ObservableCollection<EventCommandPage> { cmdPage };
        editor.ContentChanged += () => page.Commands = cmdPage.Commands;
        new Window { Title = $"{_creature?.Name}: {Nice(page.Trigger)}", Owner = this, Width = 1000, Height = 700, WindowStartupLocation = WindowStartupLocation.CenterOwner, Content = editor }.ShowDialog();
        page.Commands = cmdPage.Commands;
    }

    private void DrawCanvas()
    {
        _canvas.Children.Clear();
        for (int i = 0; i <= Cells; i++)
        {
            _canvas.Children.Add(new Line { X1 = i * Cell, X2 = i * Cell, Y1 = 0, Y2 = Cells * Cell, Stroke = new SolidColorBrush(Color.FromArgb(50, 255, 255, 255)) });
            _canvas.Children.Add(new Line { Y1 = i * Cell, Y2 = i * Cell, X1 = 0, X2 = Cells * Cell, Stroke = new SolidColorBrush(Color.FromArgb(50, 255, 255, 255)) });
        }
        if (_creature is null) return;
        var kit = _creature.Kit;
        var L = kit.TrailLooks;
        // the trail, laid out behind the leader (it faces south: its body goes north)
        if (kit.TrailLength > 0)
        {
            int n = Math.Min(kit.TrailLength, Mid);
            for (int i = 1; i <= n; i++) Place(i == n ? L.TailSouth.SpriteName.Length > 0 ? L.TailSouth : L.TailNorth : L.StraightVertical, Mid, Mid - i, null, "");
        }
        var headLink = L.HeadSouth.SpriteName.Length > 0 ? L.HeadSouth : null;
        Place(headLink, Mid, Mid, _creature, "leader");
        foreach (var part in kit.PartKinds.Where(p => p.Movement != KitPartMovement.FollowsTrail))
        {
            var pc = _characters.Characters.FirstOrDefault(c => c.Id == part.CharacterId);
            Place(null, Mid + part.OffsetX, Mid + part.OffsetY, pc, part.Name);
        }
    }

    private void Place(SpriteLink? link, int cx, int cy, CharacterDefinition? who, string label)
    {
        if (cx < 0 || cy < 0 || cx >= Cells || cy >= Cells) return;
        ImageSource? pic = link is { SpriteName.Length: > 0 } ? Picture(link.SpriteGroup, link.SpriteName) : who is not null ? IdlePicture(who) : null;
        FrameworkElement el = pic is not null
            ? new Image { Source = pic, Width = Cell, Height = Cell, Stretch = Stretch.Uniform }
            : new Border { Width = Cell - 4, Height = Cell - 4, Background = new SolidColorBrush(Color.FromArgb(120, 200, 200, 90)), Child = new TextBlock { Text = label, FontSize = 9, TextWrapping = TextWrapping.Wrap } };
        RenderOptions.SetBitmapScalingMode(el, BitmapScalingMode.NearestNeighbor);
        Canvas.SetLeft(el, cx * Cell + (pic is null ? 2 : 0)); Canvas.SetTop(el, cy * Cell + (pic is null ? 2 : 0));
        _canvas.Children.Add(el);
        if (label == "leader") _canvas.Children.Add(new Rectangle { Width = Cell, Height = Cell, Stroke = Brushes.Gold, StrokeThickness = 2, IsHitTestVisible = false, Tag = "leader" }.Also(r => { Canvas.SetLeft(r, cx * Cell); Canvas.SetTop(r, cy * Cell); }));
    }

    private ImageSource? IdlePicture(CharacterDefinition who)
    {
        var idle = _poses.Poses.FirstOrDefault(p => p.Name == "Idle");
        if (idle is null || !who.PoseSprites.TryGetValue(idle.Id, out var asg)) return null;
        var link = asg.Directions.TryGetValue(SpriteDirection.South, out var s) ? s : asg.Directions.Values.FirstOrDefault();
        return link is null ? null : Picture(link.SpriteGroup, link.SpriteName);
    }

    private ImageSource? Picture(string group, string name)
    {
        var sprite = _sprites.Groups.FirstOrDefault(g => g.Name == group)?.Sprites.FirstOrDefault(s => s.Name == name) ?? _sprites.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == name);
        string? file = sprite?.Frames.FirstOrDefault()?.FilePath ?? sprite?.FilePath;
        if (string.IsNullOrEmpty(file) || !System.IO.File.Exists(file)) return null;
        try { var b = new BitmapImage(); b.BeginInit(); b.CacheOption = BitmapCacheOption.OnLoad; b.UriSource = new Uri(System.IO.Path.GetFullPath(file)); b.EndInit(); return b; } catch { return null; }
    }

    private void CanvasDown(object sender, MouseButtonEventArgs e)
    {
        if (_creature is null) return;
        var at = e.GetPosition(_canvas);
        int cx = (int)(at.X / Cell) - Mid, cy = (int)(at.Y / Cell) - Mid;
        _dragging = _creature.Kit.PartKinds.LastOrDefault(p => p.Movement != KitPartMovement.FollowsTrail && p.OffsetX == cx && p.OffsetY == cy);
        if (_dragging is not null) _canvas.CaptureMouse();
    }

    private void CanvasMove(object sender, MouseEventArgs e)
    {
        if (_dragging is null || e.LeftButton != MouseButtonState.Pressed) return;
        var at = e.GetPosition(_canvas);
        int cx = Math.Clamp((int)(at.X / Cell), 0, Cells - 1) - Mid, cy = Math.Clamp((int)(at.Y / Cell), 0, Cells - 1) - Mid;
        if (cx == 0 && cy == 0) return; // (the leader's own cell)
        if (cx == _dragging.OffsetX && cy == _dragging.OffsetY) return;
        _dragging.OffsetX = cx; _dragging.OffsetY = cy;
        DrawCanvas();
    }

    // ---------------- the example ----------------

    /// <summary>The Silver Serpent, built with the Kit (Ultima 6's - Ultima Codex): a head character (STR 60, DEX 21, INT 8, 200 HP) and a
    /// body character, glued: 6 segments following its trail, every blow to the body the head's, its pictures from the folder.</summary>
    private void MakeSilverSerpent(string folder)
    {
        var head = BuildSilverSerpent(_characters, _sprites, _stats, _poses, folder);
        Refresh(head);
        MessageBox.Show(this, "The Silver Serpent is made: two characters (\"Silver Serpent\", the head, and \"Silver Serpent Body\") glued into one creature - 6 segments following the head's trail, every blow to the body the head's (200 HP), its pictures from \"" + folder + "\".\n\nPlace \"Silver Serpent\" on a map (Map Editor > Characters) and press F5. Give it its bite and armour as things it carries and wears (Character Editor), and its faction if it should hunt you.", Title);
    }

    /// <summary>The Silver Serpent example, built with the Kit (no window needed - the tests use it too).</summary>
    public static CharacterDefinition BuildSilverSerpent(CharacterDatabase _characters, SpriteDatabase _sprites, StatDatabase _stats, PoseDatabase _poses, string folder)
    {
        int Stat(BuiltInStatKind k) => _stats.Stats.FirstOrDefault(s => s.Kind == k)?.Id ?? -1;
        var monster = _characters.Characters.FirstOrDefault(c => !c.IsTestPlayer && !c.IsHuman && c.FactionId >= 0);
        CharacterDefinition Make(string name, string lookSouth, string lookNorth, string lookEast, string lookWest)
        {
            var c = new CharacterDefinition { Id = _characters.GetNextId(), Name = name, IsHuman = false, FactionId = monster?.FactionId ?? -1 };
            if (name == "Silver Serpent") // (the head holds all: the body adds nothing to the combined creature)
                foreach (var (k, v) in new[] { (BuiltInStatKind.Strength, 60), (BuiltInStatKind.Dexterity, 21), (BuiltInStatKind.Intelligence, 8), (BuiltInStatKind.Hits, 200) })
                    if (Stat(k) is int id and >= 0) c.StatValues[id] = v.ToString();
            var idle = _poses.Poses.FirstOrDefault(p => p.Name == "Idle");
            if (idle is not null)
            {
                var asg = new PoseAssignment();
                foreach (var (dir, nm) in new[] { (SpriteDirection.South, lookSouth), (SpriteDirection.North, lookNorth), (SpriteDirection.East, lookEast), (SpriteDirection.West, lookWest) })
                    if (nm.Length > 0) asg.Directions[dir] = new PoseSpriteLink { SpriteGroup = folder, SpriteName = nm };
                c.PoseSprites[idle.Id] = asg;
            }
            _characters.Characters.Add(c);
            return c;
        }
        var looks = new KitTrailLooks();
        KitLooks.Fill(_sprites, looks, folder);
        var body = Make("Silver Serpent Body", looks.StraightVertical.SpriteName, looks.StraightVertical.SpriteName, looks.StraightHorizontal.SpriteName, looks.StraightHorizontal.SpriteName);
        var head = Make("Silver Serpent", looks.HeadSouth.SpriteName, looks.HeadNorth.SpriteName, looks.HeadEast.SpriteName, looks.HeadWest.SpriteName);
        head.Kit = new CharacterKitSettings { Enabled = true, TrailLength = 6, TrailCharacterId = body.Id, TrailLooks = looks, Ai = KitAi.Engine, HeadSeeks = true, NoReverse = true, DamageToLeader = 100, PartsCanBeHit = true, PartsBlock = true, LeaderDeathEndsAll = true };
        return head;
    }
}

/// <summary>The trail's pictures from a folder, for the Character Kit window and the Character Editor's tab: heads and bites by their
/// names (up/north, right/east, down/south, left/west), corners, straights and tails by the pictures themselves - which edges their ink
/// touches (the user's "top_left_curve" joins up and right: names differ from artist to artist).</summary>
public static class KitLooks
{
    public static int Fill(SpriteDatabase sprites, KitTrailLooks L, string groupName)
    {
        var group = sprites.Groups.FirstOrDefault(g => g.Name == groupName);
        if (group is null) return 0;
        int found = 0;
        foreach (var s in group.Sprites)
        {
            string n = s.Name.ToLowerInvariant().Replace("-", "_").Replace(" ", "_");
            bool Has(params string[] w) => w.Any(n.Contains);
            int dir = Has("up", "north") ? 0 : Has("right", "east") ? 1 : Has("down", "south") ? 2 : Has("left", "west") ? 3 : -1;
            SpriteLink? target = null;
            if (Has("bite", "attack", "strike")) target = dir switch { 1 => L.AttackEast, 2 => L.AttackSouth, 3 => L.AttackWest, _ => L.AttackNorth };
            else if (Has("head")) target = dir switch { 1 => L.HeadEast, 2 => L.HeadSouth, 3 => L.HeadWest, _ => L.HeadNorth };
            else if (Has("tail", "curve", "corner", "turn", "extension", "straight", "body", "segment") && EdgesOf(s) is { } e)
            {
                var sides = new[] { ("N", e.Top), ("S", e.Bottom), ("W", e.Left), ("E", e.Right) }.OrderByDescending(x => x.Item2).ToList();
                if (Has("tail")) target = sides[0].Item1 switch { "E" => L.TailEast, "S" => L.TailSouth, "W" => L.TailWest, _ => L.TailNorth };
                else if (sides[1].Item2 >= 3 && !(sides[0].Item1 + sides[1].Item1 is "NS" or "SN" or "EW" or "WE"))
                {
                    string pair = string.Concat(new[] { sides[0].Item1, sides[1].Item1 }.OrderBy(c => "NSEW".IndexOf(c)));
                    target = pair switch { "NE" => L.CornerNorthEast, "NW" => L.CornerNorthWest, "SE" => L.CornerSouthEast, _ => L.CornerSouthWest };
                }
                else target = sides[0].Item1 is "N" or "S" ? L.StraightVertical : L.StraightHorizontal;
            }
            if (target is null) continue;
            target.SpriteGroup = group.Name; target.SpriteName = s.Name; found++;
        }
        return found;
    }

    /// <summary>The picture of trail segment c, given the piece before it (toward the head) and after it (null: it's the tail) - as the game picks it.</summary>
    public static SpriteLink PieceFor(KitTrailLooks L, (int X, int Y) prev, (int X, int Y) c, (int X, int Y)? next)
    {
        static char Side((int X, int Y) a, (int X, int Y) b) => b.X > a.X ? 'E' : b.X < a.X ? 'W' : b.Y > a.Y ? 'S' : 'N';
        char toPrev = Side(c, prev);
        if (next is null) return toPrev switch { 'N' => L.TailNorth, 'E' => L.TailEast, 'W' => L.TailWest, _ => L.TailSouth };
        char toNext = Side(c, next.Value);
        string pair = string.Concat(new[] { toPrev, toNext }.OrderBy(ch => "NSEW".IndexOf(ch)));
        return pair switch { "NS" => L.StraightVertical, "EW" => L.StraightHorizontal, "NE" => L.CornerNorthEast, "NW" => L.CornerNorthWest, "SE" => L.CornerSouthEast, "SW" => L.CornerSouthWest, _ => L.StraightVertical };
    }

    public static (int Top, int Bottom, int Left, int Right)? EdgesOf(SpriteEntry sprite)
    {
        string? file = sprite.Frames.FirstOrDefault()?.FilePath ?? sprite.FilePath;
        if (string.IsNullOrEmpty(file) || !System.IO.File.Exists(file)) return null;
        try
        {
            var img = new BitmapImage();
            img.BeginInit(); img.CacheOption = BitmapCacheOption.OnLoad; img.UriSource = new Uri(System.IO.Path.GetFullPath(file)); img.EndInit();
            var conv = new FormatConvertedBitmap(img, PixelFormats.Bgra32, null, 0);
            int w = conv.PixelWidth, h = conv.PixelHeight;
            var px = new byte[w * h * 4];
            conv.CopyPixels(px, w * 4, 0);
            bool Ink(int x, int y) => px[(y * w + x) * 4 + 3] > 100;
            int t = 0, b = 0, l = 0, r = 0;
            for (int i = w / 4; i < w - w / 4; i++) { if (Ink(i, 0) || Ink(i, 1)) t++; if (Ink(i, h - 1) || Ink(i, h - 2)) b++; }
            for (int i = h / 4; i < h - h / 4; i++) { if (Ink(0, i) || Ink(1, i)) l++; if (Ink(w - 1, i) || Ink(w - 2, i)) r++; }
            return (t, b, l, r);
        }
        catch { return null; }
    }
}
