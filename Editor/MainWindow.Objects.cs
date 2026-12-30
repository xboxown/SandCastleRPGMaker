using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Map Editor: placing Object Editor objects. Mode > Objects (or pick one in
/// the Objects palette): the palette has a tab per object type, each listing
/// its objects with their picture. Click a cell to place the picked object;
/// keep the button down and move to place one on every cell you pass, like
/// drawing tiles. Press a placed object and drag it to move it. Right-click
/// it for Facing (chairs, beds), its starting state (doors: open / closed /
/// locked; lights: lit), Quantity (ammo, money), Cut, Copy, Paste and
/// Delete; Ctrl+X, Ctrl+C, Ctrl+V and Delete work on the selected one.
/// </summary>
public partial class MainWindow
{
    private sealed class ObjectPaletteEntry
    {
        public required WorldObject WorldObject { get; init; }
        public string Name => WorldObject.Name;
        public BitmapSource? Icon { get; init; }
    }

    private ObjectInstance? _selectedObjectInstance;
    private ObjectInstance? _draggingObject;
    private bool _paintingObjects;
    private ObjectInstance? _copiedObject;
    private Border? _objectSelectionVisual;

    private void ObjectModeMenuItem_Click(object sender, RoutedEventArgs e) => EnterObjectMode();

    private void EnterObjectMode()
    {
        _editMode = EditMode.Object;
        ClearModeChecks();
        ObjectModeMenuItem.IsChecked = true;
        PaletteTabs.SelectedItem = ObjectsPaletteTab;
        StatusText.Text = "Objects mode: pick an object in the Objects tab and click the map to place it (hold and move to place several). Drag a placed object to move it; right-click it for Facing, starting state, Quantity, Cut, Copy, Paste and Delete.";
    }

    // ---------- Palette ----------

    private static DataTemplate PaletteItemTemplate()
    {
        var panel = new FrameworkElementFactory(typeof(StackPanel));
        panel.SetValue(StackPanel.OrientationProperty, Orientation.Horizontal);
        panel.SetValue(MarginProperty, new Thickness(2));
        var image = new FrameworkElementFactory(typeof(Image));
        image.SetBinding(Image.SourceProperty, new System.Windows.Data.Binding(nameof(ObjectPaletteEntry.Icon)));
        image.SetValue(WidthProperty, 28.0);
        image.SetValue(HeightProperty, 28.0);
        image.SetValue(MarginProperty, new Thickness(0, 0, 8, 0));
        image.SetValue(RenderOptions.BitmapScalingModeProperty, BitmapScalingMode.NearestNeighbor);
        var text = new FrameworkElementFactory(typeof(TextBlock));
        text.SetBinding(TextBlock.TextProperty, new System.Windows.Data.Binding(nameof(ObjectPaletteEntry.Name)));
        text.SetValue(VerticalAlignmentProperty, VerticalAlignment.Center);
        panel.AppendChild(image);
        panel.AppendChild(text);
        return new DataTemplate { VisualTree = panel };
    }

    /// <summary>How an object first looks: its sprite's first frame (for its starting state), or an older object's icon file.</summary>
    private BitmapSource? ObjectIcon(WorldObject obj, ObjectInstance? instance = null)
    {
        var state = instance is null ? ObjectLooks.DefaultState(obj) : ObjectLooks.StartState(obj, instance);
        if (obj.Type == ObjectType.Custom && obj.Kit is not null // an Object Kit: all its pieces, for the way this copy faces (ObjectKitPicture)
            && ObjectKitPicture.Render(obj, state.Facing, _objectDatabase, _spriteDatabase, _bookDatabase, _containerDatabase, _tilesetBitmap, _tileset?.TileWidth ?? 32, _tileset?.TileHeight ?? 32).Bitmap is { } kitPicture)
            return kitPicture;
        if (StairLook.PoseOf(obj, _objectDatabase, state.Facing) is { } stairPose) // a designed staircase: all its steps, for this copy's pose
            return StairLook.Bitmap(stairPose, _spriteDatabase, _tileset?.TileWidth ?? 32, _tileset?.TileHeight ?? 32, landings: false); // landing tiles: drawn with their floor (PlaceLandingVisuals)
        if (WallLook.PoseOf(obj, _objectDatabase, state.Facing) is { } wallPose) // a wall set (Wall Designer): all its pieces, for the way this copy runs
            return WallLook.Bitmap(wallPose, _objectDatabase, _spriteDatabase, _tileset?.TileWidth ?? 32, _tileset?.TileHeight ?? 32);
        var sprite = ObjectLooks.SpriteFor(obj, state, _spriteDatabase);
        if (sprite is not null)
        {
            int frame = obj.Type == ObjectType.Keychain ? Math.Clamp(Math.Min(obj.Keychain.StartingKeyIds.Count, 4), 0, Math.Max(0, sprite.Frames.Count - 1)) // Exult: the keyring's frame is its key count
                : obj.FramesAreStates && instance is not null ? Math.Clamp(instance.FrameRuntime, 0, Math.Max(0, sprite.Frames.Count - 1)) : 0;
            string path = sprite.Frames.Count > 0 ? sprite.Frames[frame].FilePath : sprite.FilePath;
            return LoadStaticFrame(path);
        }
        return !string.IsNullOrWhiteSpace(obj.IconPath) && File.Exists(obj.IconPath) ? LoadStaticFrame(obj.IconPath) : null;
    }

    // ---------- Mouse ----------

    private ObjectInstance? ObjectAt(int x, int y) =>
        _map?.Objects.Where(o => o.ContainerInstanceId < 0 && o.X == x && o.Y == y && FloorOf(o) == _currentFloor).LastOrDefault();

    /// <summary>Left button in Objects mode: on a placed object, select it and start dragging it; on a cell without the picked object, place it (and keep placing while the button is held).</summary>
    private void ObjectMode_MouseLeftButtonDown(int x, int y)
    {
        if (_map is null) return;
        if (_objectPick is { } pick) { pick(x, y); return; } // linking a lever, setting a ladder's destination
        // On a placed object: select it and drag it (Ctrl+click places another on top of it instead).
        bool onTop = Keyboard.Modifiers.HasFlag(ModifierKeys.Control);
        if (ProjectSession.IsUltima6 && _selectedObjectId >= 0 && ObjectAt(x, y) is { } under && under.ObjectId != _selectedObjectId)
        {
            // Ultima 6 (issues.odt 2026-12-14): the picked thing clicked on a table goes on it by itself; on something that holds
            // nothing up, Ctrl+click is refused - "cannot stack on it".
            if (HoldsThingsUp(under)) onTop = true;
            else if (onTop && !U6MayStackOn(under, _objectDatabase.Objects.FirstOrDefault(o => o.Id == _selectedObjectId)?.Name ?? "it")) return;
        }
        if (ObjectAt(x, y) is { } existing && !onTop)
        {
            SelectObjectInstance(existing);
            _draggingObject = existing;
            return;
        }
        if (_selectedObjectId < 0)
        {
            StatusText.Text = "Pick an object in the Objects tab first.";
            return;
        }
        PlaceNewObject(x, y);
        _paintingObjects = true;
    }

    /// <summary>Holding the button and moving: one of the picked object on each new cell, like drawing tiles.</summary>
    private void ObjectMode_MouseMove(int x, int y, MouseButtonState left)
    {
        if (!_paintingObjects) return;
        if (left != MouseButtonState.Pressed) { _paintingObjects = false; return; }
        if (!IsInsideMap(x, y) || _selectedObjectId < 0) return;
        if (_map!.Objects.Any(o => o.ContainerInstanceId < 0 && o.X == x && o.Y == y && o.ObjectId == _selectedObjectId && FloorOf(o) == _currentFloor)) return;
        PlaceNewObject(x, y);
    }

    private void PlaceNewObject(int x, int y)
    {
        if (_map is null) return;
        var obj = _objectDatabase.Objects.FirstOrDefault(o => o.Id == _selectedObjectId);
        var instance = new ObjectInstance { ObjectId = _selectedObjectId, X = x, Y = y, Z = MapFloors.BaseLift(_currentFloor), Quantity = 1, ContainerInstanceId = -1, InstanceId = _map.GetNextInstanceId() };
        _map.Objects.Add(instance);
        RedrawAfterSettle(instance); // comes to rest on what's under it, as the game will start it
        SelectObjectInstance(instance);
        StatusText.Text = $"Placed \"{obj?.Name}\" at ({x}, {y}).";
    }

    private bool ObjectMode_MouseLeftButtonUp(int x, int y)
    {
        _paintingObjects = false;
        if (_draggingObject is not { } dragged) return false;
        _draggingObject = null;
        if ((x, y) == (dragged.X, dragged.Y) || !IsInsideMap(x, y)) return true;
        dragged.X = x;
        dragged.Y = y;
        if (!dragged.HangsOnWall && !dragged.StaysPut) { dragged.Z = MapFloors.BaseLift(FloorOf(dragged)); dragged.LiesUnder = false; } // settles anew on its new spot
        RedrawAfterSettle(dragged);
        SelectObjectInstance(dragged);
        StatusText.Text = $"Moved \"{ObjectName(dragged)}\" to ({x}, {y}).";
        return true;
    }

    private void ObjectMode_MouseRightButtonDown(int x, int y, Point p) => OpenObjectMenu(x, y, p, null);

    private void OpenObjectMenu(int x, int y, Point p, ObjectInstance? chosen)
    {
        // The object whose picture is under the mouse (a tall one is drawn up into the cell above its own), else the one on this cell.
        var here = ThingsAtPoint(p).OfType<ObjectInstance>().Cast<object>().ToList();
        var existing = chosen ?? here.FirstOrDefault() as ObjectInstance ?? ObjectAt(x, y);
        if (existing is not null) SelectObjectInstance(existing);
        var obj = existing is null ? null : _objectDatabase.Objects.FirstOrDefault(o => o.Id == existing.ObjectId);
        var menu = new ContextMenu();
        if (existing is not null && obj is not null)
        {
            menu.Items.Add(new MenuItem { Header = $"{obj.Name} ({ObjectTypes.Name(obj.Type)})" + (existing.HangsOnWall || existing.StaysPut ? $"  ({(existing.HangsOnWall ? "hangs on the wall" : "stays where it's put")}, {RaiseOf(existing.Z)} lift{(RaiseOf(existing.Z) == 1 ? "" : "s")} up)" : ""), IsEnabled = false });
            AddOtherThingsHere(menu, existing, here, t => OpenObjectMenu(x, y, p, (ObjectInstance)t));
            AddObjectStateMenuItems(menu, obj, existing);
            menu.Items.Add(new Separator());
            AddHangingMenuItems(menu, existing);
            menu.Items.Add(new Separator());
        }
        var cut = new MenuItem { Header = "Cut", InputGestureText = "Ctrl+X", IsEnabled = existing is not null };
        cut.Click += (_, _) => { if (existing is not null) CutObjectInstance(existing); };
        var copy = new MenuItem { Header = "Copy", InputGestureText = "Ctrl+C", IsEnabled = existing is not null };
        copy.Click += (_, _) => { if (existing is not null) CopyObjectInstance(existing); };
        var paste = new MenuItem { Header = "Paste", InputGestureText = "Ctrl+V", IsEnabled = _copiedObject is not null };
        paste.Click += (_, _) => PasteObjectInstance(x, y);
        var delete = new MenuItem { Header = "Delete", InputGestureText = "Del", IsEnabled = existing is not null };
        delete.Click += (_, _) => { if (existing is not null) DeleteObjectInstance(existing); };
        menu.Items.Add(cut);
        menu.Items.Add(copy);
        menu.Items.Add(paste);
        menu.Items.Add(new Separator());
        menu.Items.Add(delete);
        menu.PlacementTarget = MapCanvas;
        menu.IsOpen = true;
    }

    /// <summary>A placed object's own starting state in the right-click menu: Facing (chairs, beds), open / closed / locked (doors), lit (lights), each type's own settings, Quantity.</summary>
    private void AddObjectStateMenuItems(ContextMenu menu, WorldObject obj, ObjectInstance existing)
    {
        if (obj.ThingSpots.Count > 0) // Things on it (b1104): what THIS one starts with on each spot - its kind's, or its own
        {
            var onIt = new MenuItem { Header = existing.OnSpots is null ? "Things on this one (its kind's)" : "Things on this one (its own)" };
            var now = existing.SpotsNow(obj);
            for (int i = 0; i < obj.ThingSpots.Count; i++)
            {
                int spot = i;
                var spotDef = obj.ThingSpots[i];
                string NameOf(int id) => id < 0 ? "nothing" : _objectDatabase.Objects.FirstOrDefault(o => o.Id == id)?.Name ?? $"#{id}";
                var spotMenu = new MenuItem { Header = $"Spot {i + 1}: {NameOf(now[i])}" };
                var choices = new List<int> { -1 };
                choices.AddRange(spotDef.Accepts.Count > 0 ? spotDef.Accepts : _objectDatabase.Objects.Where(o => o.Id != obj.Id && o.Type is not (ObjectType.Tile or ObjectType.Roof or ObjectType.Wall)).OrderBy(o => o.Name).Select(o => o.Id));
                foreach (int id in choices)
                {
                    int pick = id;
                    var item = new MenuItem { Header = NameOf(pick), IsCheckable = true, IsChecked = now[spot] == pick };
                    item.Click += (_, _) =>
                    {
                        var own = existing.SpotsNow(obj).ToList();
                        own[spot] = pick;
                        existing.OnSpots = own;
                        RedrawAfterSettle(existing);
                        StatusText.Text = $"This \"{obj.Name}\" starts with {NameOf(pick)} on spot {spot + 1} - its own.";
                    };
                    spotMenu.Items.Add(item);
                }
                onIt.Items.Add(spotMenu);
            }
            if (existing.OnSpots is not null)
            {
                onIt.Items.Add(new Separator());
                var back = new MenuItem { Header = "Back to its kind's" };
                back.Click += (_, _) => { existing.OnSpots = null; RedrawAfterSettle(existing); StatusText.Text = $"This \"{obj.Name}\" starts with its kind's things again."; };
                onIt.Items.Add(back);
            }
            menu.Items.Add(onIt);
        }
        if (obj.Type == ObjectType.Container) // (b1103: in both right-click menus - the Objects layer's and free placement's)
        {
            // Each placed container its own contents, like a Unity prefab: the kind stays one in the Object Editor (issues.odt 2026-12-29, b1096)
            var inside = new MenuItem { Header = existing.OwnContents is null ? "What's inside this one... (Ctrl + double-click)" : $"What's inside this one ({existing.OwnContents.Count} - its own)... (Ctrl + double-click)" };
            inside.Click += (_, _) => EditPlacedContainerContents(existing);
            menu.Items.Add(inside);
            if (existing.OwnContents is not null)
            {
                var back = new MenuItem { Header = "Back to its kind's Starting Contents" };
                back.Click += (_, _) => { existing.OwnContents = null; StatusText.Text = $"This \"{obj.Name}\" starts with its kind's Starting Contents again."; };
                menu.Items.Add(back);
            }
            obj.Container ??= new ContainerData { Id = obj.Id, Name = obj.Name };
            bool lockedNow = existing.IsLockedRuntime ?? obj.Container.IsLocked;
            var startsLocked = new MenuItem { Header = "Starts locked", IsCheckable = true, IsChecked = lockedNow };
            startsLocked.Click += (_, _) => { existing.IsLockedRuntime = !lockedNow; StatusText.Text = $"This \"{obj.Name}\" starts {(!lockedNow ? "locked" : "unlocked")}."; };
            menu.Items.Add(startsLocked);
            AddOwnLockMenuItems(menu, obj.Name, obj.Container, () => existing.OwnKeyItemId, v => existing.OwnKeyItemId = v, () => existing.OwnPickLockDifficulty, v => existing.OwnPickLockDifficulty = v);
        }
        var stairDesign = StairLook.DesignOf(obj, _objectDatabase);
        bool shooter = obj is { Type: ObjectType.Trap, Trap.Kind: TrapKind.Shooting };
        if (obj.Type is ObjectType.Chair or ObjectType.Bed or ObjectType.Bedroll || stairDesign is not null || shooter)
        {
            var facingMenu = new MenuItem { Header = "Facing" };
            foreach (var direction in Enum.GetValues<SpriteDirection>())
            {
                // A designed staircase: its four poses (Staircase Designer); one without steps shows another pose.
                if (stairDesign is not null && direction is not (SpriteDirection.North or SpriteDirection.East or SpriteDirection.South or SpriteDirection.West)) continue;
                bool hasLook = shooter || (stairDesign is not null
                    ? stairDesign.Poses.Any(p => p.Facing == direction && p.Steps.Count > 0)
                    : obj.Furniture.Facings.TryGetValue(direction, out var f) && f.Sprite.IsSet);
                var item = new MenuItem { Header = hasLook ? direction.ToString() : stairDesign is not null ? $"{direction} (no steps)" : $"{direction} (no sprite)", IsCheckable = true, IsChecked = existing.Facing == direction };
                var d = direction;
                item.Click += (_, _) => { existing.Facing = d; PlaceObjectVisual(existing); StatusText.Text = $"\"{obj.Name}\" now faces {d}."; };
                facingMenu.Items.Add(item);
            }
            menu.Items.Add(facingMenu);
        }
        if (WallLook.DesignOf(obj, _objectDatabase) is { } wallDesign)
        {
            var runMenu = new MenuItem { Header = "Runs" };
            foreach (var run in new[] { WallRun.WestEast, WallRun.NorthSouth })
            {
                bool hasPieces = wallDesign.Poses.Any(p => p.Run == run && p.Pieces.Count > 0);
                var item = new MenuItem
                {
                    Header = WallDesign.RunName(run) + (hasPieces ? "" : " (no pieces - shows the other way)"),
                    IsCheckable = true, IsChecked = WallDesign.RunOf(existing.Facing) == run
                };
                var r = run;
                item.Click += (_, _) => { existing.Facing = WallDesign.FacingOf(r); PlaceObjectVisual(existing); StatusText.Text = $"\"{obj.Name}\" now {WallDesign.RunName(r).ToLowerInvariant()}."; };
                runMenu.Items.Add(item);
            }
            menu.Items.Add(runMenu);
        }
        if (obj.Type == ObjectType.Door || WallLook.DesignOf(obj, _objectDatabase)?.Poses.Any(p => p.Pieces.Any(pc => _objectDatabase.Objects.FirstOrDefault(o => o.Id == pc.ObjectId)?.Type == ObjectType.Door)) == true)
        {
            var state = ObjectLooks.StartState(obj, existing);
            AddStateItem(menu, "Starts open", state.Open, () => { existing.StartsOpen = true; existing.StartsLocked = false; }, existing);
            AddStateItem(menu, "Starts closed", !state.Open && !state.Locked, () => { existing.StartsOpen = false; existing.StartsLocked = false; }, existing);
            AddStateItem(menu, "Starts closed and locked", state.Locked, () => { existing.StartsOpen = false; existing.StartsLocked = true; }, existing);
        }
        if (obj.Type == ObjectType.LightSource)
        {
            bool lit = existing.StartsLit ?? obj.Light.StartsLit;
            AddStateItem(menu, "Starts lit", lit, () => existing.StartsLit = !lit, existing);
        }
        AddNewTypeMenuItems(menu, obj, existing);
        AddBelongsToMenu(menu, existing);
        if (ObjectTypes.IsBundle(obj.Type) || obj.IsStackable)
        {
            var quantity = new MenuItem { Header = $"Quantity ({existing.Quantity})..." };
            quantity.Click += (_, _) =>
            {
                var text = SimpleInputWindow.Show(this, $"How many (1 - {ObjectTypes.MaxQuantity}):", "Quantity", existing.Quantity.ToString());
                if (int.TryParse(text, out int n)) { existing.Quantity = Math.Clamp(n, 1, ObjectTypes.MaxQuantity); PlaceObjectVisual(existing); }
            };
            menu.Items.Add(quantity);
        }
    }

    private void AddStateItem(ContextMenu menu, string header, bool isChecked, Action apply, ObjectInstance instance)
    {
        var item = new MenuItem { Header = header, IsCheckable = true, IsChecked = isChecked };
        item.Click += (_, _) => { apply(); PlaceObjectVisual(instance); StatusText.Text = $"\"{ObjectName(instance)}\": {header.ToLowerInvariant()}."; };
        menu.Items.Add(item);
    }

    private bool ObjectMode_KeyDown(KeyEventArgs e)
    {
        bool ctrl = Keyboard.Modifiers.HasFlag(ModifierKeys.Control);
        if (e.Key == Key.Escape && _objectPick is not null) { EndObjectPick("Done."); return true; }
        if (ctrl && e.Key == Key.X && _selectedObjectInstance is { } toCut) { CutObjectInstance(toCut); return true; }
        if (ctrl && e.Key == Key.C && _selectedObjectInstance is { } toCopy) { CopyObjectInstance(toCopy); return true; }
        if (ctrl && e.Key == Key.V && _copiedObject is not null)
        {
            var (x, y) = _lastHoverCell;
            if (!IsInsideMap(x, y)) { StatusText.Text = "Point at a cell to paste there."; return true; }
            PasteObjectInstance(x, y);
            return true;
        }
        if (e.Key == Key.Delete && _selectedObjectInstance is { } toDelete) { DeleteObjectInstance(toDelete); return true; }
        return false;
    }

    // ---------- Clipboard ----------

    private static ObjectInstance CopyOf(ObjectInstance source) => new()
    {
        ObjectId = source.ObjectId, Quantity = source.Quantity, Facing = source.Facing, ContainerInstanceId = -1,
        StartsOpen = source.StartsOpen, StartsLocked = source.StartsLocked, StartsLit = source.StartsLit, OffsetX = source.OffsetX, OffsetY = source.OffsetY,
        StartStage = source.StartStage, StartsFullOfId = source.StartsFullOfId, LinkedInstanceIds = source.LinkedInstanceIds.ToList(),
        DestinationX = source.DestinationX, DestinationY = source.DestinationY, DestinationLift = source.DestinationLift,
        HangsOnWall = source.HangsOnWall, StaysPut = source.StaysPut, BelongsToId = source.BelongsToId,
        // a placed container's own contents and lock go with its copy (b1102)
        IsLockedRuntime = source.IsLockedRuntime, IsMagicLockedRuntime = source.IsMagicLockedRuntime,
        OwnKeyItemId = source.OwnKeyItemId, OwnPickLockDifficulty = source.OwnPickLockDifficulty, OnSpots = source.OnSpots?.ToList(),
        OwnContents = source.OwnContents?.Select(c => new InventoryItemInstance { InstanceId = c.InstanceId, Category = c.Category, ItemId = c.ItemId, Quantity = c.Quantity }).ToList()
    };

    private void CopyObjectInstance(ObjectInstance source)
    {
        _copiedObject = CopyOf(source);
        StatusText.Text = $"Copied \"{ObjectName(source)}\" - Ctrl+V (or right-click > Paste) to place it again.";
    }

    private void CutObjectInstance(ObjectInstance source)
    {
        _copiedObject = CopyOf(source);
        string name = ObjectName(source);
        DeleteObjectInstance(source, announce: false);
        StatusText.Text = $"Cut \"{name}\" - Ctrl+V (or right-click > Paste) to place it.";
    }

    private void PasteObjectInstance(int x, int y)
    {
        if (_map is null || _copiedObject is null || !IsInsideMap(x, y)) return;
        if (_objectDatabase.Objects.All(o => o.Id != _copiedObject.ObjectId)) { StatusText.Text = "That object no longer exists in the Object Editor."; return; }
        var pasted = CopyOf(_copiedObject);
        pasted.X = x;
        pasted.Y = y;
        pasted.Z = MapFloors.BaseLift(_currentFloor);
        pasted.InstanceId = _map.GetNextInstanceId();
        _map.Objects.Add(pasted);
        RedrawAfterSettle(pasted);
        SelectObjectInstance(pasted);
        StatusText.Text = $"Pasted \"{ObjectName(pasted)}\" at ({x}, {y}).";
    }

    private void DeleteObjectInstance(ObjectInstance target, bool announce = true)
    {
        if (_map is null) return;
        _map.Objects.Remove(target);
        if (_mapObjectVisuals.Remove(target.InstanceId, out var visual)) MapCanvas.Children.Remove(visual);
        RemoveLandingVisuals(target.InstanceId);
        if (_selectedObjectInstance == target) SelectObjectInstance(null);
        if (announce) StatusText.Text = $"Deleted \"{ObjectName(target)}\" from the map.";
    }

    private string ObjectName(ObjectInstance instance) =>
        _objectDatabase.Objects.FirstOrDefault(o => o.Id == instance.ObjectId)?.Name ?? $"Object #{instance.ObjectId}";

    // ---------- Visuals ----------

    /// <summary>Draws (or redraws) a placed object as it will start in the game: its sprite for its type, state, facing and quantity, anchored on its cell.</summary>
    private void PlaceObjectVisual(ObjectInstance instance)
    {
        if (_tileset is null) return;
        if (_mapObjectVisuals.Remove(instance.InstanceId, out var old)) MapCanvas.Children.Remove(old);
        RemoveLandingVisuals(instance.InstanceId);
        var obj = _objectDatabase.Objects.FirstOrDefault(o => o.Id == instance.ObjectId);
        if (obj is not null) PlaceLandingVisuals(instance, obj);
        var source = obj is null ? DeletedObjectPicture() : ObjectIcon(obj, instance);
        (int w, int h) = source is not null ? SpriteSizing.Quantize(source.PixelWidth, source.PixelHeight) : (_tileset.TileWidth, _tileset.TileHeight);
        string tip = obj is null ? $"Object #{instance.ObjectId} - deleted in the Object Editor. It's left out of the game: right-click > Delete to remove it." : $"{obj.Name} ({ObjectTypes.Name(obj.Type)})" + (instance.Quantity > 1 ? $" x{instance.Quantity}" : "");
        var image = new Image { Source = source, Width = w, Height = h, IsHitTestVisible = false, ToolTip = tip, Stretch = Stretch.Uniform };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        PositionPlacedVisual(image, instance.X, instance.Y, w, h, instance.OffsetX, instance.OffsetY, instance.Z);
        if (obj is { Type: ObjectType.Door } door && ObjectLooks.StartState(door, instance).Open)
        {
            // An open door hangs from its hinge (Object Editor > Open sprite position). One that slides away or fades out is
            // shown faint where it stands instead - in the game it's gone, but here it must still be found and picked.
            if (door.Door.Opening is DoorOpening.Slide or DoorOpening.Fade) image.Opacity = 0.35;
            else
            {
                Canvas.SetLeft(image, Canvas.GetLeft(image) + door.Door.OpenOffsetX);
                Canvas.SetTop(image, Canvas.GetTop(image) + door.Door.OpenOffsetY);
            }
        }
        // Flat things (tiles, traps) under everything; the rest above the tiles, ordered by position.
        Panel.SetZIndex(image, obj?.Type is ObjectType.Tile or ObjectType.Trap ? 9 : 10);
        if (FitToFloor(image, FloorOf(instance)) is null) return; // on a floor above the picked one
        MapCanvas.Children.Add(image);
        _mapObjectVisuals[instance.InstanceId] = image;
        if (FloorOf(instance) == _currentFloor) ApplyFreeDrawOrder();
        if (_selectedObjectInstance == instance) UpdateObjectSelectionVisual();
        if (ReferenceEquals(_freeSelected, instance)) UpdateFreeSelectionVisual();
    }

    /// <summary>Each placed staircase's landing tiles (Staircase Designer), drawn apart from it on their own floor.</summary>
    private readonly Dictionary<int, List<Image>> _landingVisuals = new();

    private void RemoveLandingVisuals(int instanceId)
    {
        if (!_landingVisuals.Remove(instanceId, out var images)) return;
        foreach (var image in images) MapCanvas.Children.Remove(image);
    }

    /// <summary>
    /// A staircase's landing tiles belong to the floor above (the floor whose
    /// walkers stand on them), as its own tiles do: shown lined up with that
    /// floor's grid when it is picked, dimmed under any floor picked above it,
    /// and not at all while a floor below it is picked - so on floor 1 only the
    /// steps show, as in the game under the roof.
    /// </summary>
    private void PlaceLandingVisuals(ObjectInstance instance, WorldObject obj)
    {
        if (_tileset is null || StairLook.PoseOf(obj, _objectDatabase, ObjectLooks.StartState(obj, instance).Facing) is not { } pose) return;
        var images = new List<Image>();
        foreach (var landing in pose.Steps.Where(s => s.IsLanding))
        {
            int floor = StairLook.LandingFloor(landing, instance.Z);
            if (StairLook.LandingImage(landing, _spriteDatabase) is not { } image) continue;
            // The game's spot for it (anchor cell + picture offset, which carries its lift, - the staircase's lift), seen from its own floor.
            int shift = (MapFloors.BaseLift(floor) - instance.Z) * 4;
            Canvas.SetLeft(image, instance.X * CellW + instance.OffsetX * SpriteSizing.BaseUnit + landing.PictureX + shift);
            Canvas.SetTop(image, instance.Y * CellH + instance.OffsetY * SpriteSizing.BaseUnit + landing.PictureY + shift);
            Panel.SetZIndex(image, 9); // a floor tile: under everything standing on its floor
            if (FitToFloor(image, floor) is null) continue; // a floor above the picked one
            MapCanvas.Children.Add(image);
            images.Add(image);
        }
        if (images.Count > 0) _landingVisuals[instance.InstanceId] = images;
    }

    private static BitmapSource? _deletedObjectPicture;

    /// <summary>A placed copy of a deleted object: a red "?" so it can be seen and deleted (it used to be drawn as nothing at all).</summary>
    private static BitmapSource DeletedObjectPicture()
    {
        if (_deletedObjectPicture is not null) return _deletedObjectPicture;
        var box = new Border
        {
            Width = 32, Height = 32, Background = new SolidColorBrush(Color.FromArgb(210, 200, 0, 0)), BorderBrush = Brushes.White, BorderThickness = new Thickness(1),
            Child = new TextBlock { Text = "?", Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 22, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }
        };
        box.Measure(new Size(32, 32));
        box.Arrange(new Rect(0, 0, 32, 32));
        var bitmap = new RenderTargetBitmap(32, 32, 96, 96, PixelFormats.Pbgra32);
        bitmap.Render(box);
        bitmap.Freeze();
        return _deletedObjectPicture = bitmap;
    }

    /// <summary>After the Object Editor closes: every placed object redrawn with its (maybe new) look.</summary>
    private void RefreshAllObjectVisuals()
    {
        if (_map is null) return;
        foreach (var instance in _map.Objects.Where(o => o.ContainerInstanceId < 0).ToList()) PlaceObjectVisual(instance);
    }

    private void SelectObjectInstance(ObjectInstance? instance)
    {
        _selectedObjectInstance = instance;
        UpdateObjectSelectionVisual();
    }

    /// <summary>A yellow outline around the selected object.</summary>
    private void UpdateObjectSelectionVisual()
    {
        if (_objectSelectionVisual is not null) MapCanvas.Children.Remove(_objectSelectionVisual);
        _objectSelectionVisual = null;
        ClearLinkVisuals();
        if (_selectedObjectInstance is not { } selected || !_mapObjectVisuals.TryGetValue(selected.InstanceId, out var visual)) return;
        _objectSelectionVisual = new Border { BorderBrush = Brushes.Yellow, BorderThickness = new Thickness(1.5), IsHitTestVisible = false, Width = visual.Width + 4, Height = visual.Height + 4 };
        PlaceOutline(_objectSelectionVisual, visual, 2); // round it wherever it's drawn (MainWindow.U8.cs)
        Panel.SetZIndex(_objectSelectionVisual, SelectionZIndex);
        MapCanvas.Children.Add(_objectSelectionVisual);
        ShowLinksOf(selected);
    }
}
