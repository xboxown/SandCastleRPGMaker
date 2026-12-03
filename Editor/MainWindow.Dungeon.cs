using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 5's 3D dungeon levels in the Map Editor (ultima5.txt items 29-30; issues.odt - Dungeon Craft's idea, our own editor): a map
/// is made a 3D dungeon level in the Maps tab (right-click); Mode > Dungeon Walls puts the walls on the squares' sides, drawn here as
/// coloured lines (the slot's kind's colour), with the Dungeon Walls window for the slots, the level's look and a first-person
/// preview. The floor is the map's own tiles; characters, objects and events are put as on any map. Ultima 5 projects only.
/// </summary>
public partial class MainWindow
{
    private MenuItem? _dungeonModeItem;
    private DungeonWallsWindow? _dungeonWindow;
    private readonly List<UIElement> _dungeonMarkers = new();
    private (int X, int Y, string Side)? _lastDungeonEdge;

    /// <summary>The Maps tab's right-click menu, Ultima 5: 3D dungeon level.</summary>
    private void AddDungeonWorldMenu(ContextMenu menu, Func<MapData?> picked)
    {
        var item = new MenuItem { Header = "3D dungeon level (first-person)", IsCheckable = true, ToolTip = "Played from the party's eyes; its walls on the squares' sides: Mode > Dungeon Walls" };
        item.Click += (_, _) =>
        {
            if (picked() is not { } world) return;
            world.IsDungeon3D = !world.IsDungeon3D;
            RefreshWorldList();
            StatusText.Text = world.IsDungeon3D ? $"\"{world.MapName}\" is a 3D dungeon level: put its walls with Mode > Dungeon Walls; paint its floor with tiles." : $"\"{world.MapName}\" is no longer a 3D dungeon level.";
            _dungeonWindow?.MapChanged(true);
            DrawDungeonWalls();
        };
        menu.Items.Add(item);
        var minutes = new MenuItem { Header = "Minutes a turn (Ultima 5)", ToolTip = "The game minutes each turn takes here - Ultima 5: 1 in towns and dungeons, 2 on the overworld and the underworld" };
        menu.Items.Add(minutes);
        menu.Opened += (_, _) =>
        {
            item.Visibility = minutes.Visibility = IsUltima5 ? Visibility.Visible : Visibility.Collapsed;
            if (picked() is not { } world) return;
            item.IsChecked = world.IsDungeon3D;
            minutes.Items.Clear();
            foreach (var (n, words) in new[] { (1, "1 (a town, a dungeon)"), (2, "2 (the overworld)"), (3, "3"), (4, "4"), (5, "5"), (6, "6"), (10, "10"), (15, "15") })
            {
                var choice = new MenuItem { Header = words, IsCheckable = true, IsChecked = world.U5MinutesPerTurn == n };
                choice.Click += (_, _) => { world.U5MinutesPerTurn = n; StatusText.Text = $"\"{world.MapName}\": a turn is {n} minute{(n == 1 ? "" : "s")}."; };
                minutes.Items.Add(choice);
            }
        };
    }

    /// <summary>Mode > Dungeon Walls (Ultima 5).</summary>
    private void AddDungeonMode()
    {
        if (_dungeonModeItem is not null) return;
        _dungeonModeItem = new MenuItem { Header = "Dungeon Walls (3D dungeon levels)", IsCheckable = true, ToolTip = "Ultima 5: the walls of a first-person dungeon level, on the squares' sides" };
        _dungeonModeItem.Click += (_, _) => EnterDungeonMode();
        ModeMenu.Items.Add(_dungeonModeItem);
    }

    private void EnterDungeonMode()
    {
        _editMode = EditMode.DungeonWalls;
        ClearModeChecks();
        if (_dungeonModeItem is not null) _dungeonModeItem.IsChecked = true;
        if (_dungeonWindow is null || !_dungeonWindow.IsLoaded)
        {
            _dungeonWindow = new DungeonWallsWindow(_systemSettings.Ultima6, _spriteDatabase, TileSource, () => _map, () => { DrawDungeonWalls(); })
                { Owner = this };
            if (_map is { } m && m.StartX >= 0) { _dungeonWindow.PreviewX = m.StartX; _dungeonWindow.PreviewY = m.StartY; }
            _dungeonWindow.Closed += (_, _) => _dungeonWindow = null;
            _dungeonWindow.Show();
            _dungeonWindow.MapChanged(true);
        }
        else _dungeonWindow.Activate();
        StatusText.Text = _map is { IsDungeon3D: true }
            ? "Dungeon Walls: click near a square's side to put the picked slot there (drag to draw along); right-click a side to take its wall away; Shift+click: the preview looks from that square."
            : "Dungeon Walls: this map isn't a 3D dungeon level - Maps tab, right-click it > 3D dungeon level.";
        DrawDungeonWalls();
    }

    private void ApplyDungeonVisibility()
    {
        if (_dungeonModeItem is not null) _dungeonModeItem.Visibility = IsUltima5 ? Visibility.Visible : Visibility.Collapsed;
        if (!IsUltima5 && _editMode == EditMode.DungeonWalls) _editMode = EditMode.Map;
        if (!IsUltima5) _dungeonWindow?.Close();
    }

    /// <summary>The side of the square under the mouse that it is nearest to.</summary>
    private (int X, int Y, string Side)? DungeonEdgeAtMouse()
    {
        if (_map is null || _tileset is null) return null;
        var p = Mouse.GetPosition(MapCanvas);
        int x = (int)Math.Floor(p.X / CellW), y = (int)Math.Floor(p.Y / CellH);
        if (x < 0 || y < 0 || x >= _map.Width || y >= _map.Height) return null;
        double lx = p.X - x * CellW, ly = p.Y - y * CellH;
        var sides = new[] { (D: ly, S: "N"), (D: CellH - ly, S: "S"), (D: lx, S: "W"), (D: CellW - lx, S: "E") };
        return DungeonWalls.Canonical(x, y, sides.OrderBy(s => s.D).First().S);
    }

    private void DungeonMode_Click(bool erase)
    {
        if (_map is null) return;
        if (!_map.IsDungeon3D) { StatusText.Text = "This map isn't a 3D dungeon level - Maps tab, right-click it > 3D dungeon level."; return; }
        if (Keyboard.Modifiers.HasFlag(ModifierKeys.Shift) && !erase && _dungeonWindow is not null)
        {
            var p = Mouse.GetPosition(MapCanvas);
            _dungeonWindow.PreviewX = (int)Math.Floor(p.X / CellW);
            _dungeonWindow.PreviewY = (int)Math.Floor(p.Y / CellH);
            _dungeonWindow.MapChanged(false);
            return;
        }
        _lastDungeonEdge = null;
        PutDungeonEdge(erase);
    }

    private void DungeonMode_MouseMove(MouseEventArgs e)
    {
        if (_map is not { IsDungeon3D: true }) return;
        if (e.LeftButton == MouseButtonState.Pressed && !Keyboard.Modifiers.HasFlag(ModifierKeys.Shift)) PutDungeonEdge(false);
        else if (e.RightButton == MouseButtonState.Pressed) PutDungeonEdge(true);
        else _lastDungeonEdge = null;
    }

    private void PutDungeonEdge(bool erase)
    {
        if (_map is null || DungeonEdgeAtMouse() is not { } edge || edge == _lastDungeonEdge) return;
        _lastDungeonEdge = edge;
        int slot = erase ? 0 : _dungeonWindow?.CurrentSlot ?? 1;
        DungeonWalls.Set(_map, edge.X, edge.Y, edge.Side, slot);
        StatusText.Text = slot == 0 ? $"Wall taken away ({edge.X}, {edge.Y} {(edge.Side == "N" ? "north" : "west")} side)." : $"Slot {slot} on the {(edge.Side == "N" ? "north" : "west")} side of ({edge.X}, {edge.Y}).";
        DrawDungeonWalls();
        _dungeonWindow?.RefreshPreview();
    }

    /// <summary>The walls as lines on the squares' sides, in their slot's kind's colour (Ultima 5, a 3D dungeon level).</summary>
    private void DrawDungeonWalls()
    {
        foreach (var m in _dungeonMarkers) MapCanvas.Children.Remove(m);
        _dungeonMarkers.Clear();
        if (!IsUltima5 || _map is not { IsDungeon3D: true } || _tileset is null) return;
        var brushes = new Dictionary<int, Brush>();
        Brush BrushOf(int slot)
        {
            if (brushes.TryGetValue(slot, out var b)) return b;
            var s = _systemSettings.Ultima6.DungeonWallSlots.FirstOrDefault(x => x.Slot == slot);
            b = new SolidColorBrush((Color)ColorConverter.ConvertFromString(s is null ? "#FF00FF" : DungeonWallSlot.ColourOf(s.Kind)));
            b.Freeze();
            return brushes[slot] = b;
        }
        const double thick = 3;
        foreach (var e in _map.DungeonWalls.Where(e => e.Slot > 0))
        {
            bool north = e.Side == "N";
            var line = new Rectangle
            {
                Width = north ? CellW : thick, Height = north ? thick : CellH, Fill = BrushOf(e.Slot), IsHitTestVisible = false,
                Stroke = Brushes.Black, StrokeThickness = 0.5
            };
            Canvas.SetLeft(line, e.X * CellW - (north ? 0 : thick / 2));
            Canvas.SetTop(line, e.Y * CellH - (north ? thick / 2 : 0));
            Panel.SetZIndex(line, MarkerZIndex);
            MapCanvas.Children.Add(line);
            _dungeonMarkers.Add(line);
        }
    }
}
