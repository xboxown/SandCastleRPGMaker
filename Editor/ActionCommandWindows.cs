using System.Windows;
using System.Windows.Controls;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// A thing placed on the map, picked in a command window: a cell picked on
/// the map picture, then which of the things on it (only the kinds the
/// command can use). Saved as Thing (its key), ThingName, X and Y.
/// </summary>
internal sealed class MapThingField
{
    private sealed record ThingChoice(string Key, string Name)
    {
        public override string ToString() => Name;
    }

    private readonly Window _owner;
    private readonly Func<string, bool> _accepts;
    private readonly ComboBox _things = new() { Width = 220, Margin = new Thickness(6, 0, 0, 0) };
    private readonly TextBlock _cellText = new() { Width = 90, VerticalAlignment = VerticalAlignment.Center };
    private readonly string _what;
    private (int X, int Y)? _cell;
    /// <summary>From a variable: the thing whose handle a variable holds (Find Thing) - a body, something dropped or made during play.</summary>
    private readonly ComboBox _variable = new() { Width = 180, IsEditable = true, Margin = new Thickness(6, 0, 0, 0), ToolTip = "A variable Find Thing put a thing's handle into. Empty: the thing picked on the map above." };
    /// <summary>This object (Object Kit): the very copy whose own event page this is - it goes where the object goes, every copy its own.</summary>
    private readonly CheckBox _self = new() { Content = "This object (the one whose own event this is)", Margin = new Thickness(0, 3, 0, 0),
        ToolTip = "On an object's own event page (Object Editor > Events): the very copy whose event is running - wherever it is placed, however many copies there are. No map pick needed, nothing to change when it is moved." };
    /// <summary>The item used on it (b1064): on a page fired by something used on / combined with this thing, that very item's copy.</summary>
    private readonly CheckBox _used = new() { Content = "The item used on it (the very copy used - carried or on the map)", Margin = new Thickness(0, 3, 0, 0),
        ToolTip = "On the page of a thing something was used on (By Tool Used On It, By Combine Item...): the very copy of that item - one of several alike lying side by side, or the one carried. No fixed square. Delete Object removes it from wherever it is." };

    /// <summary>A piece of the Object Kit whose events these are (b905): found in the copy whose event runs - wherever it is placed.</summary>
    private readonly ComboBox _piece = new() { Width = 300, Margin = new Thickness(6, 0, 0, 0), ToolTip = "One of this Object Kit's own pieces: in play, that piece of the very copy whose event is running - wherever the copy is placed, however many copies there are. No map pick needed." };
    private sealed record PieceChoice(string Key, string Name, string Folder) { public override string ToString() => Name; }

    public MapThingField(Window owner, StackPanel rows, EventCommand? existing, string what, Func<string, bool> accepts)
    {
        _owner = owner;
        _accepts = accepts;
        _what = what;
        if (int.TryParse(existing?.Get("X"), out int x) && int.TryParse(existing?.Get("Y"), out int y)) _cell = (x, y);
        var row = new StackPanel { Orientation = Orientation.Horizontal };
        var pick = new Button { Content = "Pick on Map...", Padding = new Thickness(8, 1, 8, 1) };
        pick.Click += (_, _) => Pick();
        row.Children.Add(_cellText);
        row.Children.Add(pick);
        row.Children.Add(_things);
        rows.Children.Add(row);
        var fromVariable = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 3, 0, 0) };
        fromVariable.Children.Add(new TextBlock { Text = "or From a variable:", VerticalAlignment = VerticalAlignment.Center, Width = 120 });
        _variable.ItemsSource = ProjectSession.VariablesProvider?.Invoke()?.Variables.Select(v => v.Name).Distinct().OrderBy(n => n).ToList() ?? new List<string>();
        fromVariable.Children.Add(_variable);
        rows.Children.Add(fromVariable);
        rows.Children.Add(_self);
        rows.Children.Add(_used);
        _self.Checked += (_, _) => _used.IsChecked = false;
        _used.Checked += (_, _) => _self.IsChecked = false;
        string saved = existing?.Get("Thing") ?? "";
        if (ProjectSession.EditingKit is { } kit && ProjectSession.ObjectsProvider?.Invoke() is { } db)
        {
            var folders = db.Folders.ToDictionary(f => f.Id, f => f.Name);
            var keys = ObjectKitBuilder.PieceKeys(kit, db);
            var choices = new List<PieceChoice>();
            foreach (var (key, kind, id, nth) in keys.Where(p => accepts(p.Key)))
            {
                string name, folder;
                if (kind == KitPieceKind.Object && db.Objects.FirstOrDefault(o => o.Id == id) is { } od) { name = od.Name; folder = folders.TryGetValue(od.FolderId, out var fn) ? fn : "(no folder)"; }
                else if (kind == KitPieceKind.Book) { name = ProjectSession.BooksProvider?.Invoke()?.Books.FirstOrDefault(b => b.Id == id)?.Name ?? $"Book {id}"; folder = "Books"; }
                else { name = ProjectSession.ContainersProvider?.Invoke()?.Containers.FirstOrDefault(c => c.Id == id)?.Name ?? $"Container {id}"; folder = "Containers"; }
                int ofKind = keys.Count(p => p.Kind == kind && p.Id == id);
                choices.Add(new PieceChoice(key, $"{folder}  >  {name}{(ofKind > 1 ? $"  (#{nth + 1} of {ofKind})" : "")}", folder));
            }
            choices = choices.OrderBy(c => c.Folder).ThenBy(c => c.Name).ToList();
            choices.Insert(0, new PieceChoice("", "(not a piece of this kit)", ""));
            _piece.ItemsSource = choices;
            var pieceRow = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 3, 0, 0) };
            pieceRow.Children.Add(new TextBlock { Text = "or A piece of this kit:", VerticalAlignment = VerticalAlignment.Center, Width = 120 });
            pieceRow.Children.Add(_piece);
            rows.Children.Add(pieceRow);
            _piece.SelectedItem = choices.FirstOrDefault(c => c.Key.Length > 0 && c.Key == saved) ?? choices[0];
            if (saved.StartsWith("KitPiece:")) saved = "";
        }
        if (saved == "Self") { _self.IsChecked = true; saved = ""; }
        if (saved == "UsedItem") { _used.IsChecked = true; saved = ""; }
        if (saved.StartsWith("Var:")) { _variable.Text = saved[4..]; saved = ""; }
        Fill(saved, existing?.Get("ThingName"));
    }

    private void Pick()
    {
        if (ProjectSession.MapSnapshotProvider?.Invoke() is not { } map)
        {
            MessageBox.Show(_owner, "Open or create a map in the Map Editor first.", _owner.Title, MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        var picker = new MapCellPickerWindow(map.Picture, map.TileWidth, map.TileHeight, map.Columns, map.Rows, _cell, null, _accepts) { Owner = _owner };
        if (picker.ShowDialog() != true || picker.Picked is not { } cell) return;
        _cell = cell;
        Fill(picker.PickedThingKey, null); // the very thing clicked on
        if (_things.Items.Count == 0) MessageBox.Show(_owner, $"There's no {_what} on that cell - pick the cell the {_what} stands on.", _owner.Title, MessageBoxButton.OK, MessageBoxImage.Information);
    }

    private void Fill(string? selectedKey, string? savedName)
    {
        _cellText.Text = _cell is { } c ? $"cell ({c.X}, {c.Y})" : "(none picked)";
        var choices = _cell is { } cell
            ? (ProjectSession.MapThingsProvider?.Invoke(cell.X, cell.Y) ?? new List<(string Key, string Name)>()).Where(t => _accepts(t.Key)).Select(t => new ThingChoice(t.Key, t.Name)).ToList()
            : new List<ThingChoice>();
        // Saved with a map that isn't open now: keep what was chosen.
        if (selectedKey is { Length: > 0 } && choices.All(t => t.Key != selectedKey)) choices.Insert(0, new ThingChoice(selectedKey, savedName ?? _what));
        _things.ItemsSource = choices;
        _things.SelectedItem = choices.FirstOrDefault(t => t.Key == selectedKey) ?? choices.FirstOrDefault();
    }

    public bool Validate()
    {
        if (_self.IsChecked == true || _used.IsChecked == true || _variable.Text.Trim().Length > 0 || _piece.SelectedItem is PieceChoice { Key.Length: > 0 }) return true;
        if (_cell is not null && _things.SelectedItem is ThingChoice) return true;
        MessageBox.Show(_owner, $"Pick the {_what} on the map.", _owner.Title, MessageBoxButton.OK, MessageBoxImage.Information);
        return false;
    }

    public void Save(EventCommand command)
    {
        if (_piece.SelectedItem is PieceChoice { Key.Length: > 0 } piece)
        {
            command.Parameters["Thing"] = piece.Key;
            command.Parameters["ThingName"] = piece.Name.Split("  >  ").Last() + " (this kit)";
            command.Parameters["X"] = "";
            command.Parameters["Y"] = "";
            return;
        }
        if (_used.IsChecked == true)
        {
            command.Parameters["Thing"] = "UsedItem";
            command.Parameters["ThingName"] = "the item used on it";
            command.Parameters["X"] = "";
            command.Parameters["Y"] = "";
            return;
        }
        if (_self.IsChecked == true)
        {
            command.Parameters["Thing"] = "Self";
            command.Parameters["ThingName"] = "this object";
            command.Parameters["X"] = "";
            command.Parameters["Y"] = "";
            return;
        }
        if (_variable.Text.Trim() is { Length: > 0 } variable)
        {
            command.Parameters["Thing"] = "Var:" + variable;
            command.Parameters["ThingName"] = $"the thing in {variable}";
            command.Parameters["X"] = "";
            command.Parameters["Y"] = "";
            return;
        }
        if (_things.SelectedItem is not ThingChoice thing || _cell is not { } cell) return;
        command.Parameters["Thing"] = thing.Key;
        command.Parameters["ThingName"] = thing.Name;
        command.Parameters["X"] = cell.X.ToString();
        command.Parameters["Y"] = cell.Y.ToString();
    }

    // ---- What the keys say ----

    /// <summary>The Object Editor entry of an "Object:{instance}:{object id}" key, or null.</summary>
    public static WorldObject? ObjectOf(string key)
    {
        var parts = key.Split(':');
        return parts.Length == 3 && parts[0] == "Object" && int.TryParse(parts[2], out int id) ? ProjectSession.ObjectsProvider?.Invoke()?.Objects.FirstOrDefault(o => o.Id == id) : null;
    }

    public static bool IsObjectOfType(string key, params ObjectType[] types) => ObjectOf(key) is { } obj && types.Contains(obj.Type);
    public static bool IsContainer(string key) => key.StartsWith("Item:Container:");
    public static bool IsAnyThing(string key) => true;

    public static string Describe(EventCommand command) =>
        command.Get("Thing") == "Self" ? "this object"
        : command.Get("Thing") == "UsedItem" ? "the item used on it"
        : command.Get("Thing").StartsWith("KitPiece:") ? command.Get("ThingName")
        : command.Get("Thing").StartsWith("Var:") ? $"the thing in {command.Get("Thing")[4..]}"
            : $"{(command.Get("ThingName") is { Length: > 0 } n ? n : "?")} at ({command.Get("X")}, {command.Get("Y")})";
}

/// <summary>A map cell picked in a command window (Walk To Location, Drop Item's spot, Play Animation's spot).</summary>
internal sealed class MapCellField
{
    private readonly Window _owner;
    private readonly TextBlock _text = new() { Width = 150, VerticalAlignment = VerticalAlignment.Center };
    private readonly bool _withFloor;
    private readonly ComboBox _map = new() { Width = 170, DisplayMemberPath = "Value", ToolTip = "The map Pick on Map shows, and the X, Y typed are checked against" };
    private readonly TextBox _x = new() { Width = 46, Margin = new Thickness(4, 0, 0, 0), ToolTip = "X (column)" };
    private readonly TextBox _y = new() { Width = 46, Margin = new Thickness(4, 0, 0, 0), ToolTip = "Y (row)" };
    private readonly TextBox _floor = new() { Width = 30, Margin = new Thickness(4, 0, 0, 0), ToolTip = "Floor (1 the ground)" };
    private bool _typing;
    public (int X, int Y)? Cell { get; private set; }
    /// <summary>The floor it was picked on (saved only when the field keeps a floor).</summary>
    public int Floor { get; private set; } = 1;
    public StackPanel Row { get; } = new() { Orientation = Orientation.Horizontal };

    /// <param name="withFloor">Also keeps the floor the spot was picked on, saved as Floor.</param>
    public MapCellField(Window owner, StackPanel rows, EventCommand? existing, string prefix = "", bool withFloor = false)
    {
        _owner = owner;
        _withFloor = withFloor;
        if (int.TryParse(existing?.Get(prefix + "X"), out int x) && int.TryParse(existing?.Get(prefix + "Y"), out int y)) Cell = (x, y);
        if (int.TryParse(existing?.Get(prefix + "Floor"), out int floor)) Floor = Math.Clamp(floor, 1, MapFloors.MaxFloors);
        var pick = new Button { Content = "Pick on Map...", Padding = new Thickness(8, 1, 8, 1) };
        pick.Click += (_, _) =>
        {
            var worldId = SelectedWorld();
            MapPickerPicture? other = worldId is int wid ? ProjectSession.WorldFloorPictureProvider?.Invoke(wid, _withFloor && Cell is not null ? Floor : 1, false) : null;
            if (worldId is int && other is not null)
            {
                int wid2 = worldId.Value;
                var picker2 = new MapCellPickerWindow(other.Picture, other.TileWidth, other.TileHeight, other.Columns, other.Rows, Cell, null, startFloor: _withFloor && Cell is not null ? Floor : null,
                    floorPictures: (f, inside) => ProjectSession.WorldFloorPictureProvider?.Invoke(wid2, f, inside)) { Owner = _owner };
                if (picker2.ShowDialog() == true && picker2.Picked is { } cell2) { Cell = cell2; Floor = picker2.PickedFloor; Show(); }
                return;
            }
            if (ProjectSession.MapSnapshotProvider?.Invoke() is not { } map)
            {
                MessageBox.Show(_owner, "Open or create a map in the Map Editor first.", _owner.Title, MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            var picker = new MapCellPickerWindow(map.Picture, map.TileWidth, map.TileHeight, map.Columns, map.Rows, Cell, null, startFloor: _withFloor && Cell is not null ? Floor : null) { Owner = _owner };
            if (picker.ShowDialog() == true && picker.Picked is { } cell) { Cell = cell; Floor = picker.PickedFloor; Show(); }
        };
        Row.Children.Add(_text);
        Row.Children.Add(pick);
        rows.Children.Add(Row);

        // Or typed: a map from the list (the one open in the Map Editor first), then X, Y (and the floor).
        var typed = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 4, 0, 0) };
        var worlds = ProjectSession.WorldsProvider?.Invoke() ?? new List<MapData>();
        var choices = new List<KeyValuePair<int, string>> { new(-1, "(The map open in the Map Editor)") };
        choices.AddRange(worlds.Select(w => new KeyValuePair<int, string>(w.Id, w.MapName)));
        _map.ItemsSource = choices;
        _map.SelectedIndex = 0;
        typed.Children.Add(new TextBlock { Text = "Map:", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 4, 0) });
        typed.Children.Add(_map);
        typed.Children.Add(new TextBlock { Text = "X:", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(8, 0, 0, 0) });
        typed.Children.Add(_x);
        typed.Children.Add(new TextBlock { Text = "Y:", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(8, 0, 0, 0) });
        typed.Children.Add(_y);
        if (_withFloor)
        {
            typed.Children.Add(new TextBlock { Text = "Floor:", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(8, 0, 0, 0) });
            typed.Children.Add(_floor);
        }
        foreach (var box in new[] { _x, _y, _floor }) box.TextChanged += (_, _) => Typed();
        rows.Children.Add(typed);
        Show();
    }

    private int? SelectedWorld() => _map.SelectedItem is KeyValuePair<int, string> w && w.Key >= 0 ? w.Key : null;

    /// <summary>X, Y (and the floor) typed: the spot, when they are numbers.</summary>
    private void Typed()
    {
        if (_typing) return;
        if (int.TryParse(_x.Text.Trim(), out int x) && int.TryParse(_y.Text.Trim(), out int y) && x >= 0 && y >= 0)
        {
            Cell = (x, y);
            if (_withFloor && int.TryParse(_floor.Text.Trim(), out int f)) Floor = Math.Clamp(f, 1, MapFloors.MaxFloors);
            _text.Text = _withFloor ? $"floor {Floor}, cell ({x}, {y})" : $"cell ({x}, {y})";
        }
    }

    private void Show()
    {
        _text.Text = Cell is not { } c ? "(no spot chosen)" : _withFloor ? $"floor {Floor}, cell ({c.X}, {c.Y})" : $"cell ({c.X}, {c.Y})";
        _typing = true;
        _x.Text = Cell is { } c2 ? c2.X.ToString() : "";
        _y.Text = Cell is { } c3 ? c3.Y.ToString() : "";
        _floor.Text = Floor.ToString();
        _typing = false;
    }

    public bool Validate()
    {
        if (Cell is not { } cell)
        {
            MessageBox.Show(_owner, "Pick the spot on the map, or type its X and Y.", _owner.Title, MessageBoxButton.OK, MessageBoxImage.Information);
            return false;
        }
        // Typed past the map's edge: said so (the map picked in the list, else the one open).
        var size = SelectedWorld() is int wid && (ProjectSession.WorldsProvider?.Invoke() ?? new List<MapData>()).FirstOrDefault(w => w.Id == wid) is { } world
            ? (world.Width, world.Height) : ProjectSession.MapSnapshotProvider?.Invoke() is { } open ? (open.Columns, open.Rows) : (int.MaxValue, int.MaxValue);
        if (cell.X >= size.Item1 || cell.Y >= size.Item2)
        {
            MessageBox.Show(_owner, $"({cell.X}, {cell.Y}) is outside the map - it is {size.Item1} x {size.Item2} (X 0-{size.Item1 - 1}, Y 0-{size.Item2 - 1}).", _owner.Title, MessageBoxButton.OK, MessageBoxImage.Information);
            return false;
        }
        return true;
    }

    public void Save(EventCommand command, string prefix = "")
    {
        if (Cell is not { } cell) return;
        command.Parameters[prefix + "X"] = cell.X.ToString();
        command.Parameters[prefix + "Y"] = cell.Y.ToString();
        if (_withFloor) command.Parameters[prefix + "Floor"] = Floor.ToString();
    }
}

/// <summary>An item kind (Book / Container / Object) picked with Select Item: saved as Category and ItemId.</summary>
internal sealed class ItemKindField
{
    private readonly Window _owner;
    private readonly Button _button = new() { Padding = new Thickness(8, 2, 8, 2), MinWidth = 200, HorizontalContentAlignment = HorizontalAlignment.Left, HorizontalAlignment = HorizontalAlignment.Left };
    private readonly string? _anyText;
    public ItemReference? Item { get; private set; }

    /// <summary>Its keys: "Category" + suffix and "ItemId" + suffix (a second item: suffix "2").</summary>
    private readonly string _suffix;

    public ItemKindField(Window owner, Panel parent, EventCommand? existing, string? anyText = null, string suffix = "")
    {
        _owner = owner;
        _anyText = anyText;
        _suffix = suffix;
        if (existing is not null && int.TryParse(existing.Get("ItemId" + suffix), out int id) && id >= 0 && Enum.TryParse<ReferencedItemCategory>(existing.Get("Category" + suffix), out var category))
            Item = new ItemReference { Category = category, ItemId = id, DisplayName = CommandFields.ItemName(existing, suffix) };
        _button.Click += (_, _) =>
        {
            var picker = new SelectItemPickerWindow(ProjectSession.BooksProvider?.Invoke() ?? new BookDatabase(), ProjectSession.ObjectsProvider?.Invoke() ?? new ObjectDatabase(),
                ProjectSession.ContainersProvider?.Invoke() ?? new ContainerDatabase(), ProjectSession.Sprites, Item) { Owner = _owner };
            if (picker.ShowDialog() == true) Item = picker.Result is { ItemId: >= 0 } r ? new ItemReference { Category = r.Category, ItemId = r.ItemId, DisplayName = r.DisplayName } : null;
            Show();
        };
        parent.Children.Add(_button);
        if (anyText is not null)
        {
            var any = new Button { Content = anyText, Padding = new Thickness(6, 2, 6, 2), Margin = new Thickness(6, 0, 0, 0) };
            any.Click += (_, _) => { Item = null; Show(); };
            parent.Children.Add(any);
        }
        Show();
    }

    private void Show() => _button.Content = Item is { ItemId: >= 0 } item ? item.DisplayName : _anyText is null ? "(pick an item...)" : _anyText + " - pick...";

    public bool Validate()
    {
        if (Item is not null || _anyText is not null) return true;
        MessageBox.Show(_owner, "Pick the item.", _owner.Title, MessageBoxButton.OK, MessageBoxImage.Information);
        return false;
    }

    public void Save(EventCommand command)
    {
        command.Parameters["Category" + _suffix] = Item?.Category.ToString() ?? "";
        command.Parameters["ItemId" + _suffix] = Item?.ItemId.ToString() ?? "-1";
    }
}

/// <summary>A pose and which way to face, for Play Pose and Change Pose.</summary>
internal sealed class PoseFields
{
    public readonly ComboBox Pose = new(), Facing = new();

    public PoseFields(FactionCommandWindowBase window, StackPanel rows, EventCommand? existing, Action<string, bool> label)
    {
        label("Pose", true);
        var poses = ProjectSession.Poses.Poses.Select(p => p.Name).ToList();
        Pose.ItemsSource = poses;
        Pose.SelectedItem = poses.FirstOrDefault(p => p == existing?.Get("Pose")) ?? poses.FirstOrDefault(p => p == "Picking") ?? poses.FirstOrDefault();
        rows.Children.Add(Pose);
        label("Facing", true);
        Facing.Items.Add("(Keep the way they face)");
        foreach (var direction in Enum.GetValues<SpriteDirection>()) Facing.Items.Add(direction.ToString());
        Facing.SelectedItem = Facing.Items.Cast<string>().FirstOrDefault(f => f == existing?.Get("Facing")) ?? Facing.Items[0];
        rows.Children.Add(Facing);
    }

    public void Save(EventCommand command)
    {
        command.Parameters["Pose"] = Pose.SelectedItem as string ?? "Idle";
        command.Parameters["Facing"] = Facing.SelectedIndex <= 0 ? "" : Facing.SelectedItem as string ?? "";
    }
}

/// <summary>How long something lasts: a number and a unit (real seconds, game minutes / hours, loops, or till its animation has played once).</summary>
internal sealed class DurationFields
{
    private readonly TextBox _amount;
    private readonly ComboBox _unit = new() { Width = 220, Margin = new Thickness(6, 0, 0, 0) };
    private readonly (string Key, string Label)[] _units;

    public DurationFields(StackPanel rows, EventCommand? existing, bool loops)
    {
        _units = loops
            ? new[] { ("Done", "times through (ends on its last frame)"), ("Seconds", "seconds"), ("Minutes", "game minutes"), ("Hours", "game hours") }
            : new[] { ("Done", "until the animation has played once"), ("Seconds", "seconds"), ("Minutes", "game minutes"), ("Hours", "game hours") };
        var row = CommandFields.Row(rows);
        _amount = CommandFields.Number(row, existing?.Get("Duration"), "1", 50);
        foreach (var (_, label) in _units) _unit.Items.Add(label);
        int index = Array.FindIndex(_units, u => u.Key == existing?.Get("Unit"));
        _unit.SelectedIndex = index >= 0 ? index : 0;
        row.Children.Add(_unit);
        void Show() => _amount.IsEnabled = _units[Math.Max(0, _unit.SelectedIndex)].Key != "Done" || loops;
        _unit.SelectionChanged += (_, _) => Show();
        Show();
    }

    public bool Validate(Window owner)
    {
        if (double.TryParse(_amount.Text.Trim(), out double amount) && amount > 0) return true;
        MessageBox.Show(owner, "How long must be a number above 0.", owner.Title, MessageBoxButton.OK, MessageBoxImage.Information);
        return false;
    }

    public void Save(EventCommand command)
    {
        command.Parameters["Duration"] = _amount.Text.Trim();
        command.Parameters["Unit"] = _units[Math.Max(0, _unit.SelectedIndex)].Key;
    }

    public static string Describe(EventCommand command) => command.Get("Unit") switch
    {
        "Done" or "" => command.Get("Duration") is { Length: > 0 } d && d != "1" && command.Type == EventCommandType.PlayAnimation ? $"{d} times through" : "until the animation has played",
        "Loops" => $"{command.Get("Duration")} loops",
        "Seconds" => $"{command.Get("Duration")} s",
        "Minutes" => $"{command.Get("Duration")} game minutes",
        _ => $"{command.Get("Duration")} game hours"
    };
}

/// <summary>The base for the action commands: a Who, then the command's own rows, and a note that the commands after it wait.</summary>
public abstract class ActionCommandWindowBase : FactionCommandWindowBase
{
    protected ComboBox? WhoCombo;

    protected ActionCommandWindowBase(string title, EventCommand? existing, bool withWho = true) : base(title)
    {
        Width = 480;
        if (!withWho) return;
        AddLabel("Who");
        WhoCombo = CommandFields.Who(Rows, existing?.Get("Who"), includePlayer: true);
    }

    protected void AddWaitNote(string text) =>
        AddLabel(text + " The commands after this one wait till it's done; if it can't be done it is cancelled and they go on - Advance IF > Last command succeeded tells which.", bold: false);

    protected EventCommand NewCommand(EventCommandType type)
    {
        var command = new EventCommand { Type = type };
        if (WhoCombo is not null) command.Parameters["Who"] = CommandFields.WhoKey(WhoCombo);
        return command;
    }

    protected static string Who(EventCommand command) => WhoChoice.Describe(command.Get("Who"));
}

public class PickupItemCommandWindow : ActionCommandWindowBase
{
    private readonly MapThingField _thing;

    public PickupItemCommandWindow(EventCommand? existing = null) : base("Pickup Item", existing)
    {
        AddLabel("Picks up");
        _thing = new MapThingField(this, Rows, existing, "thing", MapThingField.IsAnyThing);
        AddWaitNote("They walk to it (round whatever is in the way), play the Picking pose and take it as if it were dragged onto them - its weight, room in their pack or hands. Too heavy, no room, or no way there: cancelled.");
    }

    protected override bool TryBuild()
    {
        if (!_thing.Validate()) return false;
        var command = NewCommand(EventCommandType.PickupItem);
        _thing.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} picks up {MapThingField.Describe(command)}";
}

public class DropItemCommandWindow : ActionCommandWindowBase
{
    private readonly ItemKindField _item;
    private readonly TextBox _quantity;
    private readonly CheckBox _atSpot;
    private readonly MapCellField _spot;

    public DropItemCommandWindow(EventCommand? existing = null) : base("Drop Item", existing)
    {
        AddLabel("Drops (something they carry, wear or hold)");
        var row = CommandFields.Row(Rows);
        _item = new ItemKindField(this, row, existing);
        row.Children.Add(new TextBlock { Text = "   How many", VerticalAlignment = VerticalAlignment.Center });
        _quantity = CommandFields.Number(row, existing?.Get("Quantity"), "1", 45);
        _quantity.Margin = new Thickness(6, 0, 0, 0);
        _atSpot = new CheckBox { Content = "At a spot (not checked: at their feet)", IsChecked = existing?.Get("AtSpot") == "True", Margin = new Thickness(0, 10, 0, 4) };
        Rows.Children.Add(_atSpot);
        _spot = new MapCellField(this, Rows, existing);
        void Show() => _spot.Row.IsEnabled = _atSpot.IsChecked == true;
        _atSpot.Checked += (_, _) => Show();
        _atSpot.Unchecked += (_, _) => Show();
        Show();
        AddWaitNote("At a spot, they walk there first and put it down on it (on a table, it lands on the table). Worn or readied things are taken off first. They haven't got it, or can't get there: cancelled.");
    }

    protected override bool TryBuild()
    {
        if (!_item.Validate() || (_atSpot.IsChecked == true && !_spot.Validate())) return false;
        if (!int.TryParse(_quantity.Text.Trim(), out int quantity) || quantity < 1)
        {
            MessageBox.Show(this, "How many must be a whole number, 1 or more.", Title, MessageBoxButton.OK, MessageBoxImage.Information);
            return false;
        }
        var command = NewCommand(EventCommandType.DropItem);
        _item.Save(command);
        command.Parameters["Quantity"] = quantity.ToString();
        command.Parameters["AtSpot"] = _atSpot.IsChecked == true ? "True" : "False";
        _spot.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) =>
        $"{Who(command)} drops {CommandFields.ItemName(command)}{(command.Get("Quantity") is { Length: > 0 } q && q != "1" ? " x" + q : "")} {(command.Get("AtSpot") == "True" ? $"at ({command.Get("X")}, {command.Get("Y")})" : "at their feet")}";
}

public class EquipItemCommandWindow : ActionCommandWindowBase
{
    private readonly ItemKindField _item;

    public EquipItemCommandWindow(EventCommand? existing = null) : base("Equip Equipment", existing)
    {
        AddLabel("Readies (a weapon, armor, ammo... they carry)");
        _item = new ItemKindField(this, Rows, existing);
        AddLabel("It goes in its own slot (Object Editor > Weapon / Armor / Ammo; a container in its Location slot; anything else in a hand). Something already there is taken off and put in their pack - no room there, it's dropped at their feet. They haven't got it: cancelled.", bold: false);
    }

    protected override bool TryBuild()
    {
        if (!_item.Validate()) return false;
        var command = NewCommand(EventCommandType.EquipItem);
        _item.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} readies {CommandFields.ItemName(command)}";
}

public class UnequipItemCommandWindow : ActionCommandWindowBase
{
    private readonly ItemKindField _item;

    public UnequipItemCommandWindow(EventCommand? existing = null) : base("Unequip Equipment", existing)
    {
        AddLabel("Takes off (worn, readied or held)");
        _item = new ItemKindField(this, Rows, existing);
        AddLabel("It goes into their pack (Backpack, then Pouch); no pack or no room - it's dropped at their feet. Not wearing it: cancelled.", bold: false);
    }

    protected override bool TryBuild()
    {
        if (!_item.Validate()) return false;
        var command = NewCommand(EventCommandType.UnequipItem);
        _item.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} takes off {CommandFields.ItemName(command)}";
}

public class PlayPoseCommandWindow : ActionCommandWindowBase
{
    private readonly PoseFields _pose;
    private readonly DurationFields _duration;

    public PlayPoseCommandWindow(EventCommand? existing = null) : base("Play Pose", existing)
    {
        _pose = new PoseFields(this, Rows, existing, AddLabel);
        AddLabel("For");
        _duration = new DurationFields(Rows, existing, loops: false);
        AddWaitNote("The pose (its animation and sounds) plays for that long - or, \"until the animation has played once\", till its last frame has shown. Then they stand (Idle) again.");
    }

    protected override bool TryBuild()
    {
        if (!_duration.Validate(this)) return false;
        var command = NewCommand(EventCommandType.PlayPose);
        _pose.Save(command);
        _duration.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} {command.Get("Pose")}{(command.Get("Facing") is { Length: > 0 } f ? " facing " + f : "")}, {DurationFields.Describe(command)}";
}

public class ChangePoseCommandWindow : ActionCommandWindowBase
{
    private readonly PoseFields _pose;

    public ChangePoseCommandWindow(EventCommand? existing = null) : base("Change Pose", existing)
    {
        _pose = new PoseFields(this, Rows, existing, AddLabel);
        AddLabel("They show this pose (facing that way) and keep it until they move or do something else. At once - the commands after it don't wait.", bold: false);
    }

    protected override bool TryBuild()
    {
        var command = NewCommand(EventCommandType.ChangePose);
        _pose.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} {command.Get("Pose")}{(command.Get("Facing") is { Length: > 0 } f ? " facing " + f : "")}";
}

public class WalkToLocationCommandWindow : ActionCommandWindowBase
{
    private readonly MapCellField _spot;

    public WalkToLocationCommandWindow(EventCommand? existing = null) : base("Walk To Location", existing)
    {
        AddLabel("To");
        _spot = new MapCellField(this, Rows, existing);
        AddWaitNote("They walk there by the walking rules (stairs, doors opened on the way), finding a way round whatever is in the way, leg by leg. Only when there truly is no way (5 tries getting no nearer) is it cancelled. Someone standing on the spot: right beside it will do.");
    }

    protected override bool TryBuild()
    {
        if (!_spot.Validate()) return false;
        var command = NewCommand(EventCommandType.WalkToLocation);
        _spot.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} to ({command.Get("X")}, {command.Get("Y")})";
}

public class WalkToFloorLocationCommandWindow : ActionCommandWindowBase
{
    private readonly MapCellField _spot;

    public WalkToFloorLocationCommandWindow(EventCommand? existing = null) : base("Walk To Floor Location", existing)
    {
        AddLabel("To (pick the floor in the map picker, then the cell)");
        _spot = new MapCellField(this, Rows, existing, withFloor: true);
        AddWaitNote("They walk to that cell on that floor - up or down the stairs to it, doors opened on the way, round whatever is in the way, leg by leg. Only when there truly is no way (5 tries getting no nearer) is it cancelled. Someone standing on the spot: right beside it will do.");
    }

    protected override bool TryBuild()
    {
        if (!_spot.Validate()) return false;
        var command = NewCommand(EventCommandType.WalkToFloorLocation);
        _spot.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} to floor {command.Get("Floor")} ({command.Get("X")}, {command.Get("Y")})";
}

public class AttackObjectCommandWindow : ActionCommandWindowBase
{
    private readonly MapThingField _thing;

    public AttackObjectCommandWindow(EventCommand? existing = null) : base("Attack Object", existing)
    {
        AddLabel("Attacks");
        _thing = new MapThingField(this, Rows, existing, "thing", MapThingField.IsAnyThing);
        AddWaitNote("They walk up to it and strike it (Attacking Melee pose) until it breaks, as a blow in combat does. Still standing after a minute of blows (it can't be broken, or is too strong): cancelled.");
    }

    protected override bool TryBuild()
    {
        if (!_thing.Validate()) return false;
        var command = NewCommand(EventCommandType.AttackObject);
        _thing.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} attacks {MapThingField.Describe(command)}";
}

public class PlayAnimationCommandWindow : ActionCommandWindowBase
{
    private readonly ComboBox _group = new(), _sprite = new(), _where = new();
    private readonly ComboBox _over;
    private readonly MapCellField _spot;
    private readonly DurationFields _duration;
    private readonly CheckBox _wait;

    public PlayAnimationCommandWindow(EventCommand? existing = null) : base("Play Animation", existing, withWho: false)
    {
        AddLabel("Sprite (its animation and sounds)");
        var groups = ProjectSession.Sprites.Groups.Select(g => g.Name).ToList();
        _group.ItemsSource = groups;
        _group.SelectionChanged += (_, _) =>
        {
            var sprites = ProjectSession.Sprites.Groups.FirstOrDefault(g => g.Name == _group.SelectedItem as string)?.Sprites.Select(s => s.Name).ToList() ?? new List<string>();
            _sprite.ItemsSource = sprites;
            _sprite.SelectedItem = sprites.FirstOrDefault(s => s == existing?.Get("SpriteName")) ?? sprites.FirstOrDefault();
        };
        _group.SelectedItem = groups.FirstOrDefault(g => g == existing?.Get("SpriteGroup")) ?? groups.FirstOrDefault();
        var spriteRow = CommandFields.Row(Rows);
        _group.Width = 160;
        _sprite.Width = 200;
        _sprite.Margin = new Thickness(6, 0, 0, 0);
        spriteRow.Children.Add(_group);
        spriteRow.Children.Add(_sprite);

        AddLabel("Where");
        _where.Items.Add("At a spot on the map");
        _where.Items.Add("Over a character");
        _where.SelectedIndex = existing?.Get("Where") == "Character" ? 1 : 0;
        Rows.Children.Add(_where);
        _spot = new MapCellField(this, Rows, existing);
        _over = CommandFields.Who(Rows, existing?.Get("Who"), includePlayer: true);
        void Show()
        {
            _spot.Row.Visibility = _where.SelectedIndex == 0 ? Visibility.Visible : Visibility.Collapsed;
            _over.Visibility = _where.SelectedIndex == 1 ? Visibility.Visible : Visibility.Collapsed;
        }
        _where.SelectionChanged += (_, _) => Show();
        Show();

        AddLabel("For");
        _duration = new DurationFields(Rows, existing, loops: true);
        _wait = new CheckBox { Content = "The commands after it wait till it's over", IsChecked = existing?.Get("Wait") != "False", Margin = new Thickness(0, 8, 0, 0) };
        Rows.Children.Add(_wait);
        AddLabel("Drawn in the world at that spot (bottom-centre on the cell, over everything standing there), its frames' sounds playing as they come, then gone.", bold: false);
    }

    protected override bool TryBuild()
    {
        if (_sprite.SelectedItem is not string spriteName || _group.SelectedItem is not string groupName)
        {
            MessageBox.Show(this, "Pick the sprite to play.", Title, MessageBoxButton.OK, MessageBoxImage.Information);
            return false;
        }
        if ((_where.SelectedIndex == 0 && !_spot.Validate()) || !_duration.Validate(this)) return false;
        var command = NewCommand(EventCommandType.PlayAnimation);
        command.Parameters["SpriteGroup"] = groupName;
        command.Parameters["SpriteName"] = spriteName;
        command.Parameters["Where"] = _where.SelectedIndex == 1 ? "Character" : "Spot";
        command.Parameters["Who"] = CommandFields.WhoKey(_over);
        _spot.Save(command);
        _duration.Save(command);
        command.Parameters["Wait"] = _wait.IsChecked == true ? "True" : "False";
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) =>
        $"{command.Get("SpriteName")} {(command.Get("Where") == "Character" ? "over " + Who(command) : $"at ({command.Get("X")}, {command.Get("Y")})")}, {DurationFields.Describe(command)}{(command.Get("Wait") == "False" ? "" : ", waits")}";
}

public class SitCommandWindow : ActionCommandWindowBase
{
    private readonly MapThingField _thing;

    public SitCommandWindow(EventCommand? existing = null) : base("Sit", existing)
    {
        AddLabel("Sits on (a chair)");
        _thing = new MapThingField(this, Rows, existing, "chair", key => MapThingField.IsObjectOfType(key, ObjectType.Chair));
        AddWaitNote("They walk to the chair and sit on its free seat nearest them, as double-clicking it (or the Sit schedule) does. A character with nothing else to do then sits for 10 to 25 seconds before going back to its schedule. No free seat, or no way there: cancelled.");
    }

    protected override bool TryBuild()
    {
        if (!_thing.Validate()) return false;
        var command = NewCommand(EventCommandType.Sit);
        _thing.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} on {MapThingField.Describe(command)}";
}

public class StandCommandWindow : ActionCommandWindowBase
{
    public StandCommandWindow(EventCommand? existing = null) : base("Stand", existing)
    {
        AddLabel("They get up from the chair or bed they're on, back to where they stood (a bed is made again). Not sitting or lying: nothing happens. At once.", bold: false);
    }

    protected override bool TryBuild()
    {
        Result = NewCommand(EventCommandType.Stand);
        return true;
    }

    public static string Describe(EventCommand command) => Who(command);
}

public class OpenDoorCommandWindow : ActionCommandWindowBase
{
    private readonly MapThingField _thing;

    public OpenDoorCommandWindow(EventCommand? existing = null) : base("Open Door", existing)
    {
        AddLabel("Opens (a door)");
        _thing = new MapThingField(this, Rows, existing, "door", key => MapThingField.IsObjectOfType(key, ObjectType.Door));
        AddWaitNote("They walk to the door and open it. Locked: if they carry its key (or a keyring holding it) they unlock it as the main character using the key does - the unlock sound, \"Unlocked\" - then open it. Locked with no key, or magically locked: cancelled.");
    }

    protected override bool TryBuild()
    {
        if (!_thing.Validate()) return false;
        var command = NewCommand(EventCommandType.OpenDoor);
        _thing.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} opens {MapThingField.Describe(command)}";
}

public class PicklockDoorCommandWindow : ActionCommandWindowBase
{
    private readonly MapThingField _thing;

    public PicklockDoorCommandWindow(EventCommand? existing = null) : base("Picklock Door", existing)
    {
        AddLabel("Picks the lock of (a door)");
        _thing = new MapThingField(this, Rows, existing, "door", key => MapThingField.IsObjectOfType(key, ObjectType.Door));
        AddWaitNote("They walk to the door and work at the lock with a lockpick they carry - Dexterity against the door's Pick-lock difficulty, as for the main character. A failure breaks that lockpick and they try again with the next. Unlocked: done (the door stays closed). Out of lockpicks and still locked, or magically locked: cancelled.");
    }

    protected override bool TryBuild()
    {
        if (!_thing.Validate()) return false;
        var command = NewCommand(EventCommandType.PicklockDoor);
        _thing.Save(command);
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) => $"{Who(command)} picks {MapThingField.Describe(command)}";
}

public class TakeFromContainerCommandWindow : ActionCommandWindowBase
{
    private readonly MapThingField _thing;
    private readonly ItemKindField _item;
    private readonly TextBox _quantity;

    public TakeFromContainerCommandWindow(EventCommand? existing = null) : base("Pick Item From Container", existing)
    {
        AddLabel("From (a container on the map)");
        _thing = new MapThingField(this, Rows, existing, "container", MapThingField.IsContainer);
        AddLabel("Takes");
        var row = CommandFields.Row(Rows);
        _item = new ItemKindField(this, row, existing, anyText: "(everything)");
        row.Children.Add(new TextBlock { Text = "   How many", VerticalAlignment = VerticalAlignment.Center });
        _quantity = CommandFields.Number(row, existing?.Get("Quantity"), "1", 45);
        _quantity.Margin = new Thickness(6, 0, 0, 0);
        AddWaitNote("They walk to it and take the items out as if dragged onto them (weight, room in their pack or hands). The container must be unlocked - locked or magically locked: cancelled. What they can't carry stays inside; nothing at all taken: cancelled.");
    }

    protected override bool TryBuild()
    {
        if (!_thing.Validate()) return false;
        if (!int.TryParse(_quantity.Text.Trim(), out int quantity) || quantity < 1)
        {
            MessageBox.Show(this, "How many must be a whole number, 1 or more.", Title, MessageBoxButton.OK, MessageBoxImage.Information);
            return false;
        }
        var command = NewCommand(EventCommandType.TakeFromContainer);
        _thing.Save(command);
        _item.Save(command);
        command.Parameters["Quantity"] = quantity.ToString();
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command) =>
        $"{Who(command)} takes {(command.Get("ItemId") is { Length: > 0 } id && id != "-1" ? CommandFields.ItemName(command) + (command.Get("Quantity") is { Length: > 0 } q && q != "1" ? " x" + q : "") : "everything")} from {MapThingField.Describe(command)}";
}

public class WaitCommandWindow : ActionCommandWindowBase
{
    private static readonly (string Key, string Label)[] Units = { ("Seconds", "seconds"), ("Minutes", "game minutes"), ("Hours", "game hours") };
    private readonly TextBox _amount;
    private readonly ComboBox _unit = new() { Width = 160, Margin = new Thickness(6, 0, 0, 0) };

    public WaitCommandWindow(EventCommand? existing = null) : base("Wait", existing, withWho: false)
    {
        AddLabel("Wait for");
        var row = CommandFields.Row(Rows);
        _amount = CommandFields.Number(row, existing?.Get("Duration") is { Length: > 0 } d ? d : existing?.Get("Seconds"), "1");
        foreach (var (_, label) in Units) _unit.Items.Add(label);
        _unit.SelectedIndex = Math.Max(0, Array.FindIndex(Units, u => u.Key == existing?.Get("Unit")));
        row.Children.Add(_unit);
        AddLabel("The commands after this one wait that long (a pause between poses, lines, walks...). Seconds are real seconds; game minutes and hours go by the game clock. The game goes on meanwhile, and the time doesn't count while it is paused.", bold: false);
    }

    protected override bool TryBuild()
    {
        if (!double.TryParse(_amount.Text.Trim(), out double amount) || amount <= 0)
        {
            MessageBox.Show(this, "How long must be a number above 0.", Title, MessageBoxButton.OK, MessageBoxImage.Information);
            return false;
        }
        var command = NewCommand(EventCommandType.Wait);
        command.Parameters["Duration"] = _amount.Text.Trim();
        command.Parameters["Unit"] = Units[Math.Max(0, _unit.SelectedIndex)].Key;
        Result = command;
        return true;
    }

    public static string Describe(EventCommand command)
    {
        string amount = command.Get("Duration") is { Length: > 0 } d ? d : command.Get("Seconds") is { Length: > 0 } s ? s : "1";
        return command.Get("Unit") switch
        {
            "Minutes" => $"{amount} game minute{(amount == "1" ? "" : "s")}",
            "Hours" => $"{amount} game hour{(amount == "1" ? "" : "s")}",
            _ => $"{amount} second{(amount == "1" ? "" : "s")}"
        };
    }
}
