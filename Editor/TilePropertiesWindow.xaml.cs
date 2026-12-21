using System.Collections.ObjectModel;
using System.Windows;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Properties (Page 1) plus a real Event tab (Page 2), sharing the exact
/// same EventEditorControl/BookEventConditionsControl every other event
/// editor in the project uses - not a copy. "By After Read Item" is
/// removed from this tab's own trigger dropdown specifically (a tile
/// isn't a readable book), via BookEventConditionsControl.
/// ExcludeTriggerTypes - Book/Map events never call that, so their own
/// dropdowns are unaffected.
/// </summary>
public partial class TilePropertiesWindow : Window
{
    private System.Windows.Controls.CheckBox? _sound; // Sound can pass through (hearing)
    private readonly TileTypeProperties _target;
    private readonly List<WorldObject> _availableObjects;
    private readonly List<CustomTileEffect> _workingEffects;
    private EventEditorControl? _eventEditorControl;
    private readonly ResourceDatabase _resources;
    private readonly StatDatabase _stats;

    public TilePropertiesWindow(TileTypeProperties target, List<WorldObject> availableObjects,
        ResourceDatabase resources, VariableDatabase variables, BookDatabase books, ObjectDatabase objects, SpriteDatabase sprites, StatDatabase stats, ContainerDatabase containers)
    {
        _resources = resources;
        _stats = stats;
        InitializeComponent();
        _target = target;
        _availableObjects = availableObjects;

        TileIndexLabel.Text = $"Tile #{target.TileIndex}";
        TerrainLabelBox.Text = target.TerrainLabel;
        WalkableCheck.IsChecked = target.Walkable;
        WaterCheck.IsChecked = target.IsWater;
        if (ProjectSession.IsUltima6 && WaterCheck.Parent is System.Windows.Controls.Panel rampPanel)
        {
            // Ultima 6 / 5: a ramp or stairs between ground heights (Ultima6tile.txt T2)
            _ramp = new System.Windows.Controls.CheckBox { Content = "Ramp / stairs: walk up or down one ground height here (else a height change is a cliff)", IsChecked = target.Ramp, Margin = new Thickness(0, 0, 0, 10) };
            rampPanel.Children.Insert(rampPanel.Children.IndexOf(WaterCheck) + 1, _ramp);
            // T5: sight, missiles, slow ground (Ultima6tile.txt)
            _sight = new System.Windows.Controls.ComboBox { Margin = new Thickness(0, 0, 0, 6), ItemsSource = new[] { "Sight: as it is (unwalkable ground that isn't water blocks it)", "Sight: always blocks (a forest, a thicket)", "Sight: never blocks (bars, a fence, a window)" }, SelectedIndex = Math.Clamp(target.Sight, 0, 2) };
            rampPanel.Children.Insert(rampPanel.Children.IndexOf(_ramp) + 1, _sight);
            _missiles = new System.Windows.Controls.CheckBox { Content = "Stops arrows, bolts and spells (bars, a high wall)", IsChecked = target.BlocksMissiles, Margin = new Thickness(0, 0, 0, 6) };
            rampPanel.Children.Insert(rampPanel.Children.IndexOf(_sight) + 1, _missiles);
            _sound = new System.Windows.Controls.CheckBox { Content = "Sound can pass through (though sight is blocked) - for characters that hear", IsChecked = target.SoundPasses, Margin = new Thickness(0, 0, 0, 6) };
            rampPanel.Children.Insert(rampPanel.Children.IndexOf(_sight) + 1, _sound);
            var slowRow = new System.Windows.Controls.StackPanel { Orientation = System.Windows.Controls.Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 10) };
            slowRow.Children.Add(new System.Windows.Controls.TextBlock { Text = "Slow ground: ", VerticalAlignment = VerticalAlignment.Center });
            _slow = new System.Windows.Controls.TextBox { Width = 40, Text = target.SlowMinutes.ToString(), ToolTip = "Ultima 5: so many more minutes a turn on it (brush 2, forest and hills 4). Ultima 6: anything above 0 - walking at half speed. 0: not slow." };
            slowRow.Children.Add(_slow);
            slowRow.Children.Add(new System.Windows.Controls.TextBlock { Text = " more minutes a turn (Ultima 5); above 0: half speed (Ultima 6)", VerticalAlignment = VerticalAlignment.Center, Opacity = 0.7 });
            rampPanel.Children.Insert(rampPanel.Children.IndexOf(_missiles) + 1, slowRow);
            // T6: its variants - painted by hand, one of them (or itself) by the square's place
            var varRow = new System.Windows.Controls.StackPanel { Margin = new Thickness(0, 0, 0, 10) };
            varRow.Children.Add(new System.Windows.Controls.TextBlock { Text = "Variants (other tiles of this sheet, their numbers, comma between - painted by hand, one of them or this one by the square's place):", TextWrapping = TextWrapping.Wrap });
            _variants = new System.Windows.Controls.TextBox { Text = string.Join(", ", target.Variants), ToolTip = "e.g. 12, 13, 14 - grass 2, 3 and 4 beside this grass 1" };
            varRow.Children.Add(_variants);
            rampPanel.Children.Insert(rampPanel.Children.IndexOf(slowRow) + 1, varRow);
            // T7: its animation (right-click the tile > Animation) in step with every square's, or at each square's own pace
            _ownPace = new System.Windows.Controls.CheckBox { Content = "Its animation at each square's own pace (fires flickering apart; off: all squares in step - the sea moving together)", IsChecked = target.AnimationOwnPace, Margin = new Thickness(0, 0, 0, 10) };
            rampPanel.Children.Insert(rampPanel.Children.IndexOf(varRow) + 1, _ownPace);
        }
        if (ProjectSession.IsUltima8 && WaterCheck.Parent is System.Windows.Controls.Panel panel)
        {
            // Ultima 8: real water and lava, for everyone (U8GameWindow.U8Liquids.cs)
            _u8Liquid = new System.Windows.Controls.ComboBox { Margin = new Thickness(0, 0, 0, 10), ItemsSource = new[] { "Ordinary ground", "Real water: anyone in it drowns, things sink and are lost", "Lava: anyone in it burns, things burn away" }, SelectedIndex = (int)target.U8Liquid };
            panel.Children.Insert(panel.Children.IndexOf(WaterCheck) + 1, new System.Windows.Controls.TextBlock { Text = "Ultima 8: at the ground (lift 0)", FontWeight = FontWeights.Bold });
            panel.Children.Insert(panel.Children.IndexOf(WaterCheck) + 2, _u8Liquid);
        }

        RequiredObjectsListBox.ItemsSource = _availableObjects;
        foreach (var obj in _availableObjects.Where(o => target.RequiredObjectIds.Contains(o.Id)))
            RequiredObjectsListBox.SelectedItems.Add(obj);

        _workingEffects = target.CustomEffects.Select(CloneEffect).ToList();
        RefreshEffectsList();

        TileConditionsControl.SetDatabases(books, objects, containers, sprites, variables, stats);
        TileConditionsControl.ExcludeTriggerTypes(BookTriggerConditionBased.ByAfterReadItem);

        if (_target.EventPages.Count == 0)
            _target.EventPages.Add(new BookEventPage());

        var enginePages = new ObservableCollection<EventCommandPage>(
            _target.EventPages.Select((p, i) => new EventCommandPage { Label = (i + 1).ToString(), Commands = p.Commands }));

        _eventEditorControl = new EventEditorControl
        {
            ResourceDatabase = resources,
            Variables = variables,
            CurrentBookLocalVariables = new List<VariableDefinition>(), // a tile has no "book" to scope local variables to - global variables only, for now
            Books = books,
            Objects = objects,
            Sprites = sprites,
            CurrentBook = null // no self-book context for a tile either
        };
        _eventEditorControl.PageSelected += OnEventPageSelected;
        _eventEditorControl.PageInserted += OnEventPageInserted;
        _eventEditorControl.PageRemoved += OnEventPageRemoved;
        _eventEditorControl.ContentChanged += OnEventContentChanged;
        _eventEditorControl.Pages = enginePages;
        TileEventEnginePlaceholder.Content = _eventEditorControl;

        TileConditionsControl.Conditions = _target.EventPages[0].Conditions;
    }

    private void OnEventPageSelected(int index)
    {
        TileConditionsControl.Conditions = index >= 0 && index < _target.EventPages.Count
            ? _target.EventPages[index].Conditions
            : null;
    }

    private void OnEventPageInserted(int index)
    {
        if (index >= 0 && index <= _target.EventPages.Count)
            _target.EventPages.Insert(index, new BookEventPage());
    }

    private void OnEventPageRemoved(int index)
    {
        if (index >= 0 && index < _target.EventPages.Count)
            _target.EventPages.RemoveAt(index);
    }

    private void OnEventContentChanged()
    {
        if (_eventEditorControl is null) return;
        var enginePages = _eventEditorControl.Pages;
        for (int i = 0; i < enginePages.Count && i < _target.EventPages.Count; i++)
            _target.EventPages[i].Commands = enginePages[i].Commands;
    }

    /// <summary>Same real debug tool every other event editor in the project uses - per spec ("ALL EVENT EDITORS LIKE THE ONE IN THE BOOK EDITOR SHOULD HAVE THE DEBUG FEATURE... PLEASE BE CONSISTENT"), this tab was missing it entirely until now.</summary>
    private void TileEventDebugButton_Click(object sender, RoutedEventArgs e)
    {
        if (TileConditionsControl.Conditions is not { } conditions)
        {
            MessageBox.Show("Select an event page first.", "Debug Event", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        var commands = _eventEditorControl?.CurrentEditingPage?.Commands ?? new List<EventCommand>();

        var dialog = new BookEventDebugWindow(conditions, commands, _resources, _stats, _target.TileIndex) { Owner = this };
        dialog.Show();
    }

    private static CustomTileEffect CloneEffect(CustomTileEffect e) => new()
    {
        Name = e.Name,
        Trigger = e.Trigger,
        TickIntervalSeconds = e.TickIntervalSeconds,
        DamagePerTick = e.DamagePerTick,
        RampingDamage = e.RampingDamage,
        RampIncreasePerTick = e.RampIncreasePerTick,
        MitigatingObjectIds = new List<int>(e.MitigatingObjectIds),
        RecoverySeconds = e.RecoverySeconds,
        Notes = e.Notes
    };

    private void RefreshEffectsList()
    {
        EffectsListBox.ItemsSource = null;
        EffectsListBox.ItemsSource = _workingEffects
            .Select(e => $"{e.Name} [{e.Trigger}, {e.DamagePerTick}/tick{(e.RampingDamage ? " ramping" : "")}]")
            .ToList();
    }

    private void AddEffectButton_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new EditCustomTileEffectWindow(_availableObjects) { Owner = this };
        if (dialog.ShowDialog() == true)
        {
            _workingEffects.Add(dialog.Result);
            RefreshEffectsList();
        }
    }

    private void EditEffectButton_Click(object sender, RoutedEventArgs e)
    {
        int index = EffectsListBox.SelectedIndex;
        if (index < 0) return;

        var dialog = new EditCustomTileEffectWindow(_availableObjects, _workingEffects[index]) { Owner = this };
        if (dialog.ShowDialog() == true)
        {
            _workingEffects[index] = dialog.Result;
            RefreshEffectsList();
        }
    }

    private void RemoveEffectButton_Click(object sender, RoutedEventArgs e)
    {
        int index = EffectsListBox.SelectedIndex;
        if (index < 0) return;

        _workingEffects.RemoveAt(index);
        RefreshEffectsList();
    }

    private void OkButton_Click(object sender, RoutedEventArgs e)
    {
        _target.TerrainLabel = TerrainLabelBox.Text;
        _target.Walkable = WalkableCheck.IsChecked == true;
        _target.IsWater = WaterCheck.IsChecked == true;
        if (_u8Liquid is not null) _target.U8Liquid = (U8Liquid)Math.Max(0, _u8Liquid.SelectedIndex);
        if (_ramp is not null) _target.Ramp = _ramp.IsChecked == true;
        if (_sound is not null) _target.SoundPasses = _sound.IsChecked == true;
        if (_sight is not null) _target.Sight = Math.Max(0, _sight.SelectedIndex);
        if (_missiles is not null) _target.BlocksMissiles = _missiles.IsChecked == true;
        if (_ownPace is not null) _target.AnimationOwnPace = _ownPace.IsChecked == true;
        if (_variants is not null) _target.Variants = _variants.Text.Split(',', ';', ' ').Select(t => int.TryParse(t.Trim(), out int v) ? v : -1).Where(v => v >= 0 && v != _target.TileIndex).Distinct().ToList();
        if (_slow is not null) _target.SlowMinutes = int.TryParse(_slow.Text.Trim(), out int sm) ? Math.Clamp(sm, 0, 60) : 0;
        _target.RequiredObjectIds = RequiredObjectsListBox.SelectedItems.Cast<WorldObject>().Select(o => o.Id).ToList();
        _target.CustomEffects = _workingEffects;
        DialogResult = true;
    }

    private void CancelButton_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
