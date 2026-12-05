using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>System Settings > Ultima 6: only an Ultima 6 project's engine uses these (Engine/Ultima6Model.cs).</summary>
public partial class SystemSettingsWindow
{
    private UIElement BuildUltima6Tab()
    {
        var u6 = _settings.Ultima6;
        var panel = new StackPanel { Margin = new Thickness(10) };
        panel.Children.Add(new TextBlock { Text = "Only this Ultima 6 project's engine uses these (Ultima 6, Savage Empire, Martian Dreams). Its screen is made in the HUD Editor (Tools).", TextWrapping = TextWrapping.Wrap, Opacity = 0.75, Margin = new Thickness(0, 0, 0, 10) });

        panel.Children.Add(new TextBlock { Text = "The party", FontWeight = FontWeights.Bold });
        var party = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 4, 0, 2) };
        party.Children.Add(new TextBlock { Text = "Most who can join (with the main character):", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 6, 0) });
        int most = ProjectSession.IsUltima5 ? Ultima6Settings.MaxPartyMembersUltima5 : Ultima6Settings.MaxPartyMembers; // Ultima 5: 10
        if (u6.PartySize > most) u6.PartySize = most;
        var partyBox = new TextBox { Width = 40, Text = u6.PartySize.ToString(), ToolTip = $"0 to {most}" };
        partyBox.LostFocus += (_, _) => { if (int.TryParse(partyBox.Text, out int n)) u6.PartySize = Math.Clamp(n, 0, most); partyBox.Text = u6.PartySize.ToString(); };
        party.Children.Add(partyBox);
        party.Children.Add(new TextBlock { Text = ProjectSession.IsUltima5 ? "  0 to 10 (Ultima 5)" : "  0 to 9 (more: back to 9, as Ultima 6)", VerticalAlignment = VerticalAlignment.Center, Opacity = 0.7 });
        panel.Children.Add(party);
        panel.Children.Add(new TextBlock { Text = "One member shows in the HUD's panel at a time - the player picks them with 1 to 9. A character asked to join a full party says its Party is full words (Character Editor > Verbose).", TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11, Margin = new Thickness(0, 0, 0, 10) });

        panel.Children.Add(new TextBlock { Text = "Conversations", FontWeight = FontWeights.Bold });
        panel.Children.Add(new TextBlock { Text = "As Ultima 6: the character's portrait and words in the text area; the player types a word to ask about (name, job, bye...). No clicking.", TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11 });
        var keyRow = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 4, 0, 4) };
        keyRow.Children.Add(new TextBlock { Text = "Keywords in what they say, in this colour:", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 6, 0) });
        var swatch = new Button { Width = 44, Height = 20 };
        void ShowSwatch() => swatch.Background = ColorConverter.ConvertFromString(u6.KeywordColor) is Color c ? new SolidColorBrush(c) : Brushes.Gold;
        swatch.Click += (_, _) =>
        {
            var start = ColorConverter.ConvertFromString(u6.KeywordColor) is Color c ? c : Colors.Gold;
            var picker = new ColorPickerWindow(start) { Owner = this };
            if (picker.ShowDialog() != true) return;
            u6.KeywordColor = $"#{picker.Result.R:X2}{picker.Result.G:X2}{picker.Result.B:X2}";
            ShowSwatch();
        };
        ShowSwatch();
        keyRow.Children.Add(swatch);
        panel.Children.Add(keyRow);

        var none = new ResourceEntry { Id = -1, Name = "(none - the map's music goes on)" };
        var tunes = new List<ResourceEntry> { none };
        tunes.AddRange(_resources.Entries.Where(r => r.Kind is ResourceKind.Music or ResourceKind.Sound));
        var music = new ComboBox { Width = 260, ItemsSource = tunes, DisplayMemberPath = "Name", SelectedItem = tunes.FirstOrDefault(t => t.Id == u6.ConversationMusicId) ?? none };
        var after = new ComboBox { Width = 260, ItemsSource = new[] { Ultima6Settings.AfterTalkRestart, Ultima6Settings.AfterTalkRandom }, SelectedItem = u6.AfterTalkMusic == Ultima6Settings.AfterTalkRandom ? Ultima6Settings.AfterTalkRandom : Ultima6Settings.AfterTalkRestart };
        music.SelectionChanged += (_, _) => { u6.ConversationMusicId = (music.SelectedItem as ResourceEntry)?.Id ?? -1; after.IsEnabled = u6.ConversationMusicId >= 0; };
        after.SelectionChanged += (_, _) => { if (after.SelectedItem is string s) u6.AfterTalkMusic = s; };
        after.IsEnabled = u6.ConversationMusicId >= 0;
        var musicRow = new WrapPanel { Margin = new Thickness(0, 2, 0, 2) };
        musicRow.Children.Add(new TextBlock { Text = "Music while talking:", Width = 170, VerticalAlignment = VerticalAlignment.Center });
        musicRow.Children.Add(music);
        panel.Children.Add(musicRow);
        var afterRow = new WrapPanel { Margin = new Thickness(0, 2, 0, 2) };
        afterRow.Children.Add(new TextBlock { Text = "When the talk ends:", Width = 170, VerticalAlignment = VerticalAlignment.Center });
        afterRow.Children.Add(after);
        panel.Children.Add(afterRow);
        panel.Children.Add(new TextBlock { Text = "As Nuvie: talking stops the map's music; when it ends the map's music starts again from the beginning, or a random song of the map's plays.", TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11 });
        panel.Children.Add(new TextBlock { Text = "World view", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 12, 0, 0) });
        var sight = new CheckBox { Content = "What the avatar can't see is black (walls, closed doors and Occludes objects stop sight) - as Ultima 6", IsChecked = u6.LineOfSight, Margin = new Thickness(0, 2, 0, 2) };
        sight.Checked += (_, _) => u6.LineOfSight = true;
        sight.Unchecked += (_, _) => u6.LineOfSight = false;
        panel.Children.Add(sight);
        panel.Children.Add(new TextBlock { Text = "Ultima 6 has no roofs and no upper floors: buildings are one floor, the inside of a house is hidden by this black until you walk in. Going up or down a ladder is another map (Maps tab, Change Map).", TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11 });
        panel.Children.Add(new TextBlock { Text = "Food", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 12, 0, 0) });
        var food = new CheckBox { Content = "Inherit Ultima 7's food system (hunger, starving, eating on the hour, healing by the hour)", IsChecked = u6.UseUltima7Food, Margin = new Thickness(0, 2, 0, 2), Visibility = Visibility.Collapsed }; // gone: Ultima 6 has no hunger (Ultima6Model)
        food.Checked += (_, _) => u6.UseUltima7Food = true;
        food.Unchecked += (_, _) => u6.UseUltima7Food = false;
        panel.Children.Add(food);
        panel.Children.Add(new TextBlock { Text = "Unticked, as Ultima 6: nobody gets hungry or starves and nobody heals by the hour. Food is for camping: at Rest's mealtime each member eats one food (their own or anyone's in the party), and only those who ate heal when they wake. Ticked: the Ultima 7 engine's food, and the Character Editor's Health tab shows Hunger again.", TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11 });
        panel.Children.Add(BuildU6LevelsSection(u6)); // (the title menu's picture and words: the Title Screen tab)
        panel.Children.Add(BuildU6WordsSection(u6));
        panel.Children.Add(BuildU6NotesSection(u6));
        panel.Children.Add(BuildU6KeysSection(u6));
        return new ScrollViewer { Content = panel, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
    }

    /// <summary>The words the text area says (Engine/U6Words): each verb as it shows and each message, Ultima 6's until changed.</summary>
    private UIElement BuildU6WordsSection(Ultima6Settings u6)
    {
        var section = new StackPanel();
        section.Children.Add(new TextBlock { Text = "Words (the verbs and what the text area says)", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 12, 0, 0) });
        section.Children.Add(new TextBlock { Text = "Everything the game tells is written in the HUD's text area, as Ultima 6: \"Look-wall\", \"You see a wall.\", \"Chicken attacks rat.\". Change any of the words here. {0} is the thing, {1} the one doing it. Empty: Ultima 6's words.", TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11, Margin = new Thickness(0, 0, 0, 4) });
        foreach (var (id, def, what) in U6Words.All)
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 1, 0, 1) };
            row.Children.Add(new TextBlock { Text = what + ":", Width = 270, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis, ToolTip = what });
            var box = new TextBox { Width = 260, Text = u6.Words.TryGetValue(id, out var w) ? w : def };
            string wordId = id, standard = def;
            box.TextChanged += (_, _) =>
            {
                if (box.Text.Length == 0 || box.Text == standard) u6.Words.Remove(wordId);
                else u6.Words[wordId] = box.Text;
            };
            row.Children.Add(box);
            section.Children.Add(row);
        }
        return section;
    }

    /// <summary>System Settings > Conversations, Ultima 6: the keywords' colour (the conversation is typed in the text area).</summary>
    private UIElement BuildU6ConversationTab(StackPanel panel)
    {
        var u6 = _settings.Ultima6;
        panel.Children.Add(new TextBlock { Text = "As Ultima 6: the character's portrait in the panel, their words in the text area, and the player types a word to ask about - the keywords in what they say, in this colour:", TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 8) });
        var swatch = new Button { Width = 60, Height = 24, HorizontalAlignment = HorizontalAlignment.Left };
        void ShowSwatch() => swatch.Background = ColorConverter.ConvertFromString(u6.KeywordColor) is Color c ? new SolidColorBrush(c) : Brushes.Gold;
        swatch.Click += (_, _) =>
        {
            var start = ColorConverter.ConvertFromString(u6.KeywordColor) is Color c ? c : Colors.Gold;
            var picker = new ColorPickerWindow(start) { Owner = this };
            if (picker.ShowDialog() != true) return;
            u6.KeywordColor = $"#{picker.Result.R:X2}{picker.Result.G:X2}{picker.Result.B:X2}";
            ShowSwatch();
        };
        ShowSwatch();
        panel.Children.Add(swatch);
        panel.Children.Add(new TextBlock { Text = "Music while talking and the words (\"you say:\", \"bye\"...): System Settings > Ultima 6.", TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11, Margin = new Thickness(0, 8, 0, 0) });
        return panel;
    }

    /// <summary>The title menu (Ultima 6's own, not a paperdoll): its picture and the acknowledgments' words.</summary>
    private UIElement BuildU6TitleSection(Ultima6Settings u6)
    {
        var section = new StackPanel();
        section.Children.Add(new TextBlock { Text = "Title menu", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 12, 0, 0) });
        section.Children.Add(new TextBlock
        {
            Text = "As Ultima 6: the intro video (System Settings > Title Screen > Intro video, with its music), then Introduction, Create New Character, Acknowledgments and Journey Onward over this picture. "
                + "There is no Save/Load screen: Ctrl+S saves the one game and Ctrl+R restores it (the keys below); Journey Onward continues it. The menu's words are in Words below.",
            TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11
        });
        var sprites = new List<string> { "(none - black)" };
        sprites.AddRange(_sprites.Groups.SelectMany(g => g.Sprites.Select(s => g.Name + " / " + s.Name)));
        string current = u6.TitleSprite.IsSet ? u6.TitleSprite.SpriteGroup + " / " + u6.TitleSprite.SpriteName : sprites[0];
        var pick = new ComboBox { Width = 300, ItemsSource = sprites, SelectedItem = sprites.Contains(current) ? current : sprites[0] };
        pick.SelectionChanged += (_, _) =>
        {
            if (pick.SelectedItem is not string s || s == sprites[0]) { u6.TitleSprite = new SpriteLink(); return; }
            int cut = s.IndexOf(" / ", StringComparison.Ordinal);
            u6.TitleSprite = new SpriteLink { SpriteGroup = s[..cut], SpriteName = s[(cut + 3)..] };
        };
        // The title made as a HUD (issues.odt 2026-11-30): any HUD but the default one; none - Ultima 6's own menu over the picture.
        const string OwnMenu = "(none - Ultima 6's own menu, over the picture below)";
        var huds = new List<string> { OwnMenu };
        huds.AddRange(u6.OtherHuds.Select(h => h.Name));
        var hudPick = new ComboBox { Width = 300, ItemsSource = huds, SelectedItem = u6.TitleHudDesign is { } th ? th.Name : OwnMenu };
        var hudRow = new WrapPanel { Margin = new Thickness(0, 4, 0, 2) };
        hudRow.Children.Add(new TextBlock { Text = "HUD:", Width = 170, VerticalAlignment = VerticalAlignment.Center });
        hudRow.Children.Add(hudPick);
        section.Children.Add(hudRow);
        section.Children.Add(new TextBlock
        {
            Text = "A HUD made in the HUD Editor (New HUD): its frame, pictures, words and buttons are the title screen; each button's event does what it does (Title Menu Action: start the game, Journey Onward...). The default HUD isn't listed - it is the game's.",
            TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11
        });
        var row = new WrapPanel { Margin = new Thickness(0, 4, 0, 2) };
        row.Children.Add(new TextBlock { Text = "Picture:", Width = 170, VerticalAlignment = VerticalAlignment.Center });
        row.Children.Add(pick);
        section.Children.Add(row);
        void HudChosen()
        {
            u6.TitleHud = hudPick.SelectedItem is string s && s != OwnMenu ? s : "";
            row.IsEnabled = u6.TitleHud.Length == 0; // the picture is only for Ultima 6's own menu
        }
        hudPick.SelectionChanged += (_, _) => HudChosen();
        HudChosen();
        section.Children.Add(new TextBlock { Text = "Acknowledgments:", Margin = new Thickness(0, 4, 0, 2) });
        var acks = new TextBox { Text = u6.Acknowledgments, AcceptsReturn = true, TextWrapping = TextWrapping.Wrap, Height = 70, Width = 470, HorizontalAlignment = HorizontalAlignment.Left, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        acks.TextChanged += (_, _) => u6.Acknowledgments = acks.Text;
        section.Children.Add(acks);
        return section;
    }

    /// <summary>
    /// Levels: Ultima 6's (U6Leveling) - how a level earned is taken, a shrine or a dream. Ultima 7 leveling is off and stays off
    /// unless the maker unlocks it on purpose: a warning, and its words typed in full.
    /// </summary>
    private UIElement BuildU6LevelsSection(Ultima6Settings u6)
    {
        const string Unlock = "USE ULTIMA 7 LEVELING";
        var section = new StackPanel();
        section.Children.Add(new TextBlock { Text = "Levels", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 12, 0, 0) });
        var u6Part = new StackPanel();
        u6Part.Children.Add(new TextBlock
        {
            Text = "Your game's leveling is made in Tools > Leveling Editor: leveling systems of your own (the level table, and events made of event commands - when someone earns a level, "
                + "after Rest, or called by a shrine's or a crystal's event). It starts with templates - Ultima 6's shrines, Savage Empire's and Martian Dreams' dreams - to learn from and delete. One system is used at a time.",
            TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11
        });
        section.Children.Add(u6Part);

        var state = new TextBlock { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 4) };
        var toggle = new Button { HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 1, 8, 1) };
        void Show()
        {
            u6Part.IsEnabled = !u6.UseUltima7Leveling;
            state.Text = u6.UseUltima7Leveling
                ? "Ultima 7 leveling is ON: levels rise by themselves with training points, by each character's curve (Character Editor > Level). Ultima 6's levels above are not used."
                : "Ultima 7 leveling: OFF (Ultima 6's levels).";
            state.Foreground = u6.UseUltima7Leveling ? Brushes.IndianRed : Brushes.Gray;
            toggle.Content = u6.UseUltima7Leveling ? "Back to Ultima 6's levels" : "Unlock Ultima 7 leveling...";
        }
        toggle.Click += (_, _) =>
        {
            if (u6.UseUltima7Leveling) { u6.UseUltima7Leveling = false; Show(); return; }
            // On purpose only: a warning, and the words typed in full.
            var box = new TextBox { Margin = new Thickness(0, 6, 0, 6) };
            var ok = new Button { Content = "Turn it on", IsDefault = true, IsEnabled = false, Padding = new Thickness(10, 2, 10, 2), Margin = new Thickness(0, 0, 6, 0) };
            var cancel = new Button { Content = "Keep Ultima 6's levels", IsCancel = true, Padding = new Thickness(10, 2, 10, 2) };
            var body = new StackPanel { Margin = new Thickness(12) };
            body.Children.Add(new TextBlock
            {
                Text = "This is an Ultima 6 game. Ultima 7 leveling is NOT how Ultima 6, Savage Empire or Martian Dreams work: levels would rise by themselves, give training points, "
                    + "and follow each character's own curve - shrines and dreams would raise nothing.\n\nTo turn it on anyway, type exactly:\n" + Unlock,
                TextWrapping = TextWrapping.Wrap, Width = 420
            });
            body.Children.Add(box);
            var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
            buttons.Children.Add(ok);
            buttons.Children.Add(cancel);
            body.Children.Add(buttons);
            var dialog = new Window { Title = "Unlock Ultima 7 leveling", Content = body, SizeToContent = SizeToContent.WidthAndHeight, ResizeMode = ResizeMode.NoResize, Owner = this, WindowStartupLocation = WindowStartupLocation.CenterOwner };
            box.TextChanged += (_, _) => ok.IsEnabled = box.Text.Trim() == Unlock;
            ok.Click += (_, _) => dialog.DialogResult = true;
            box.Focus();
            if (dialog.ShowDialog() == true && box.Text.Trim() == Unlock) u6.UseUltima7Leveling = true;
            Show();
        };
        Show();
        section.Children.Add(state);
        section.Children.Add(toggle);
        return section;
    }

    /// <summary>Text area notes: the engine's other messages changed or removed by rules (Engine/Ultima6Model.cs U6Notes).</summary>
    private UIElement BuildU6NotesSection(Ultima6Settings u6)
    {
        var section = new StackPanel();
        section.Children.Add(new TextBlock { Text = "Text area notes (everything else the game says)", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 12, 0, 0) });
        section.Children.Add(new TextBlock
        {
            Text = "Besides the Words above, the engine has its own notes - a spell's \"Light on Andrew.\", \"\"Chest\" is locked.\", \"That's too heavy to lift.\" and many more. "
                + "Copy a note as the text area shows it into \"When the game says\" and write what to say instead; leave it empty to say nothing. "
                + "* stands for any words, and {1}, {2}... put back the words each * stood for: \"* on *.\" with \"{2} glows.\" makes \"Light on Andrew.\" say \"Andrew glows.\". The first rule that fits is used.",
            TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11, Margin = new Thickness(0, 0, 0, 4)
        });
        var show = new CheckBox { Content = "Notes no rule fits are said as the engine words them (untick: they are not said at all)", IsChecked = u6.ShowOtherNotes, Margin = new Thickness(0, 2, 0, 4) };
        show.Checked += (_, _) => u6.ShowOtherNotes = true;
        show.Unchecked += (_, _) => u6.ShowOtherNotes = false;
        section.Children.Add(show);
        var rows = new StackPanel();
        void Draw()
        {
            rows.Children.Clear();
            var head = new StackPanel { Orientation = Orientation.Horizontal };
            head.Children.Add(new TextBlock { Text = "When the game says", Width = 250, FontWeight = FontWeights.SemiBold });
            head.Children.Add(new TextBlock { Text = "Say instead (empty: nothing)", Width = 250, FontWeight = FontWeights.SemiBold });
            rows.Children.Add(head);
            foreach (var rule in u6.NoteRules.ToList())
            {
                var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 1, 0, 1) };
                var when = new TextBox { Width = 245, Margin = new Thickness(0, 0, 5, 0), Text = rule.When };
                var say = new TextBox { Width = 245, Margin = new Thickness(0, 0, 5, 0), Text = rule.Say };
                when.TextChanged += (_, _) => rule.When = when.Text;
                say.TextChanged += (_, _) => rule.Say = say.Text;
                var remove = new Button { Content = "Remove", Padding = new Thickness(6, 0, 6, 0) };
                remove.Click += (_, _) => { u6.NoteRules.Remove(rule); Draw(); };
                row.Children.Add(when);
                row.Children.Add(say);
                row.Children.Add(remove);
                rows.Children.Add(row);
            }
            var add = new Button { Content = "+ Add a rule", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 1, 8, 1), Margin = new Thickness(0, 4, 0, 0) };
            add.Click += (_, _) => { u6.NoteRules.Add(new U6NoteRule()); Draw(); };
            rows.Children.Add(add);
        }
        Draw();
        section.Children.Add(rows);
        return section;
    }

    /// <summary>
    /// Debugging (Ultima 6 only): Game Test's notes - why a step was refused, a step up or down, the clock skip - each shown in
    /// the text area or not, and its words changed (Engine/U6DebugNotes.cs). A played game never says them.
    /// </summary>
    private UIElement BuildU6DebuggingTab()
    {
        var u6 = _settings.Ultima6;
        var panel = new StackPanel { Margin = new Thickness(10) };
        panel.Children.Add(new TextBlock { Text = "Game Test notes", FontWeight = FontWeights.Bold });
        panel.Children.Add(new TextBlock
        {
            Text = "While you test your game, the engine tells you why something happened - why the avatar couldn't step somewhere, when it stepped up or down, when the test key moved the clock. "
                + "They help you find what's wrong with a map: a tile that isn't walkable, a thing too tall to step onto. They always show in Game Test's status bar; ticked, they are said in the text area too. "
                + "Change the words if you like - {0}, {1}, {2} are blanks the engine fills in (each note says with what). Empty: the standard words. A finished game never says these.",
            TextWrapping = TextWrapping.Wrap, Opacity = 0.75, FontSize = 11, Margin = new Thickness(0, 2, 0, 8)
        });
        var all = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 8) };
        var ticks = new List<CheckBox>();
        var showAll = new Button { Content = "Show all", Padding = new Thickness(8, 1, 8, 1), Margin = new Thickness(0, 0, 6, 0) };
        var hideAll = new Button { Content = "Show none", Padding = new Thickness(8, 1, 8, 1) };
        showAll.Click += (_, _) => { foreach (var t in ticks) t.IsChecked = true; };
        hideAll.Click += (_, _) => { foreach (var t in ticks) t.IsChecked = false; };
        all.Children.Add(showAll);
        all.Children.Add(hideAll);
        panel.Children.Add(all);

        foreach (var note in U6DebugNotes.All)
        {
            var card = new Border { BorderBrush = Brushes.Gray, BorderThickness = new Thickness(0, 0, 0, 1), Padding = new Thickness(0, 4, 0, 6), Margin = new Thickness(0, 0, 0, 4) };
            var body = new StackPanel();
            string id = note.Id;
            var tick = new CheckBox { Content = "Show in the text area: " + note.Meaning, IsChecked = U6DebugNotes.Shown(u6, id), FontWeight = FontWeights.SemiBold };
            tick.Checked += (_, _) => u6.HiddenDebugNotes.Remove(id);
            tick.Unchecked += (_, _) => { if (!u6.HiddenDebugNotes.Contains(id)) u6.HiddenDebugNotes.Add(id); };
            ticks.Add(tick);
            body.Children.Add(tick);

            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(20, 3, 0, 0) };
            row.Children.Add(new TextBlock { Text = "Words:", Width = 50, VerticalAlignment = VerticalAlignment.Center });
            var box = new TextBox { Width = 520, Text = u6.DebugNoteWords.TryGetValue(id, out var own) && own.Length > 0 ? own : note.Default };
            var reset = new Button { Content = "Standard", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(5, 0, 0, 0), ToolTip = note.Default };
            var missing = new TextBlock { Foreground = Brushes.IndianRed, FontSize = 11, Margin = new Thickness(70, 1, 0, 0), TextWrapping = TextWrapping.Wrap };
            void Check()
            {
                var gone = note.Blanks.Where(b => !box.Text.Contains(b.Blank)).Select(b => b.Blank).ToList();
                missing.Text = gone.Count == 0 || box.Text.Length == 0 ? "" : $"Not in your words: {string.Join(", ", gone)} - that part won't be said.";
            }
            box.TextChanged += (_, _) =>
            {
                if (box.Text.Length == 0 || box.Text == note.Default) u6.DebugNoteWords.Remove(id);
                else u6.DebugNoteWords[id] = box.Text;
                Check();
            };
            reset.Click += (_, _) => box.Text = note.Default;
            row.Children.Add(box);
            row.Children.Add(reset);
            body.Children.Add(row);
            body.Children.Add(missing);
            foreach (var (blank, filled) in note.Blanks)
                body.Children.Add(new TextBlock { Text = $"{blank}  =  {filled}", FontSize = 11, Opacity = 0.75, Margin = new Thickness(70, 1, 0, 0) });
            Check();
            card.Child = body;
            panel.Children.Add(card);
        }
        return new ScrollViewer { Content = panel, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
    }

    /// <summary>A key's "then run" Common Event (issues.odt 2026-12-04): the key does its own action first - Talk talks, Show member 1
    /// shows them - and when that has wholly finished, this Common Event runs. (none): nothing more. New: a Common Event of its own,
    /// named after the key, to fill in Tools > Common Events.</summary>
    private FrameworkElement KeyEventPicker(Ultima6Settings u6, U8KeyAction action)
    {
        var panel = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(8, 0, 0, 0) };
        panel.Children.Add(new TextBlock { Text = "then run", VerticalAlignment = VerticalAlignment.Center, Opacity = 0.7, Margin = new Thickness(0, 0, 4, 0) });
        var combo = new ComboBox { Width = 200, DisplayMemberPath = "Name", ToolTip = "A Common Event run after this key's own action has wholly finished" };
        void Fill()
        {
            var list = new List<CommonEventDefinition> { new() { Id = -1, Name = "(none)" } };
            list.AddRange(_settings.CommonEvents);
            combo.ItemsSource = list;
            combo.SelectedItem = list.FirstOrDefault(c => u6.KeyEvents.TryGetValue(action.Id, out int id) && c.Id == id) ?? list[0];
        }
        Fill();
        combo.SelectionChanged += (_, _) =>
        {
            if (combo.SelectedItem is CommonEventDefinition { Id: >= 0 } ce) u6.KeyEvents[action.Id] = ce.Id;
            else u6.KeyEvents.Remove(action.Id);
        };
        var add = new Button { Content = "New", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(4, 0, 0, 0), ToolTip = "A new Common Event for this key (\"Key: " + action.Name + "\") - fill it in Tools > Common Events" };
        add.Click += (_, _) =>
        {
            int id = _settings.CommonEvents.Count == 0 ? 1 : _settings.CommonEvents.Max(c => c.Id) + 1;
            _settings.CommonEvents.Add(new CommonEventDefinition { Id = id, Name = "Key: " + action.Name });
            u6.KeyEvents[action.Id] = id;
            Fill();
        };
        var clear = new Button { Content = "Clear", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(4, 0, 0, 0), ToolTip = "No event for this key" };
        clear.Click += (_, _) => { u6.KeyEvents.Remove(action.Id); Fill(); };
        panel.Children.Add(combo);
        panel.Children.Add(add);
        panel.Children.Add(clear);
        return panel;
    }

    /// <summary>Ultima 6's keys, changeable (Engine/U6Keys.cs) - as the Ultima 8 tab's keyboard.</summary>
    private UIElement BuildU6KeysSection(Ultima6Settings u6)
    {
        var section = new StackPanel();
        section.Children.Add(new TextBlock { Text = "The keyboard", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 12, 0, 0) });
        section.Children.Add(new TextBlock { Text = "Ultima 6's keys to start with. Click a key, then press the new one, alone or held with Ctrl, Shift or Alt (click elsewhere: no change). A key that clashes: they swap. In the game, the Ultima 6 tab's commands change them too: Ask For Key, Set Key, Get Key Name, Reset Keys.", TextWrapping = TextWrapping.Wrap, Opacity = 0.7, FontSize = 11, Margin = new Thickness(0, 0, 0, 4) });
        var keys = U6Keys.MakerKeys(u6);
        var buttons = new Dictionary<string, Button>();
        var refused = new TextBlock { Foreground = Brushes.IndianRed, TextWrapping = TextWrapping.Wrap, FontSize = 11, Margin = new Thickness(0, 4, 0, 4) };
        void ShowKeys()
        {
            foreach (var action in U6Keys.Actions) buttons[action.Id].Content = U8Keys.Display(keys[action.Id]);
        }
        void Store() => u6.Keys = keys.Where(kv => U6Keys.Actions.First(a => a.Id == kv.Key).DefaultKey != kv.Value).ToDictionary(kv => kv.Key, kv => kv.Value);
        foreach (var (group, heading) in new[] { (U8KeyGroup.World, "On the map"), (U8KeyGroup.Everywhere, "Everywhere (no other action can share these keys)"), (U8KeyGroup.Screens, "While typing") })
        {
            section.Children.Add(new TextBlock { Text = heading, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 6, 0, 2) });
            foreach (var action in U6Keys.Actions.Where(a => a.Group == group))
            {
                var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 1, 0, 1) };
                row.Children.Add(new TextBlock { Text = action.Name + ":", Width = 270, VerticalAlignment = VerticalAlignment.Center });
                var button = new Button { Width = 130 };
                buttons[action.Id] = button;
                var capture = new U8KeyCapture();
                bool waiting = false;
                var a = action;
                void Take(string key)
                {
                    waiting = false;
                    bool ok = U6Keys.Assign(keys, a.Id, key, swap: true);
                    refused.Text = ok ? "" : $"{U8Keys.Display(key)} can't go to \"{a.Name}\": the action that has it can't take {U8Keys.Display(keys[a.Id])} in return. Move that one first.";
                    Store();
                    ShowKeys();
                }
                button.Click += (_, _) => { waiting = true; capture.Reset(); refused.Text = ""; button.Content = U6Words.Of(u6, "PressAKey"); };
                button.LostFocus += (_, _) => { waiting = false; ShowKeys(); };
                button.PreviewKeyDown += (_, e) =>
                {
                    if (!waiting) return;
                    var pressed = U8KeyCapture.RealKey(e);
                    if (pressed == System.Windows.Input.Key.F4 && System.Windows.Input.Keyboard.Modifiers.HasFlag(System.Windows.Input.ModifierKeys.Alt)) return;
                    e.Handled = true;
                    if (!e.IsRepeat && capture.Down(pressed, System.Windows.Input.Keyboard.Modifiers) is { } key) Take(key);
                };
                button.PreviewKeyUp += (_, e) =>
                {
                    if (!waiting) return;
                    e.Handled = true;
                    if (capture.Up(U8KeyCapture.RealKey(e)) is { } key) Take(key);
                };
                row.Children.Add(button);
                row.Children.Add(KeyEventPicker(u6, a));
                section.Children.Add(row);
            }
        }
        ShowKeys();
        section.Children.Add(refused);
        var back = new Button { Content = "Back to Ultima 6's keys", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 1, 8, 1), Margin = new Thickness(0, 0, 0, 10) };
        back.Click += (_, _) =>
        {
            foreach (var action in U6Keys.Actions) keys[action.Id] = action.DefaultKey;
            Store();
            ShowKeys();
        };
        section.Children.Add(back);
        if (ProjectSession.ProjectIdProvider?.Invoke() is { } projectId)
        {
            var forget = new Button { Content = "Forget the keys changed while playing", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 1, 8, 1), IsEnabled = U6Keys.HasPlayerKeys(projectId) };
            forget.Click += (_, _) => { U6Keys.ForgetPlayerKeys(projectId); forget.IsEnabled = false; };
            section.Children.Add(forget);
        }
        return section;
    }
}
