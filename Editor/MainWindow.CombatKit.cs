using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 5's combat kit (ultima5.txt item 22, Q5 / C10 - the user): a fight in the open moves to a combat map. Any map (Maps tab,
/// right-click) can be a Combat map - drawn as any map, its party start squares put with Mode > Combat Starts (a click: a party start,
/// again: taken away); its monsters - the encounter, which and how many - are characters put on it as on any map. A map's fights use the combat map picked for it (Maps tab > Fights
/// here use); a zone may pick its own (Zones > the zone > Fights in this zone use). Ultima 5 projects only.
/// </summary>
public partial class MainWindow
{
    private MenuItem? _combatStartsModeItem;
    private readonly List<UIElement> _combatStartMarkers = new();

    /// <summary>The Maps tab's right-click menu, Ultima 5: Combat map, Fights here use.</summary>
    private void AddCombatKitWorldMenu(ContextMenu menu, Func<MapData?> picked)
    {
        var sep = new Separator();
        var isCombat = new MenuItem { Header = "Combat map (fights are played here)", IsCheckable = true, ToolTip = "Its party start squares: Mode > Combat Starts; its monsters: characters put on it" };
        isCombat.Click += (_, _) =>
        {
            if (picked() is not { } world) return;
            world.IsCombatMap = !world.IsCombatMap;
            RefreshWorldList();
            StatusText.Text = world.IsCombatMap ? $"\"{world.MapName}\" is a combat map: put its start squares with Mode > Combat Starts." : $"\"{world.MapName}\" is no longer a combat map.";
        };
        var uses = new MenuItem { Header = "Fights here use", ToolTip = "Which combat map a fight on this map moves to (a zone can pick its own)" };
        menu.Items.Add(sep);
        menu.Items.Add(isCombat);
        menu.Items.Add(uses);
        menu.Opened += (_, _) =>
        {
            bool u5 = IsUltima5;
            sep.Visibility = isCombat.Visibility = uses.Visibility = u5 ? Visibility.Visible : Visibility.Collapsed;
            if (!u5 || picked() is not { } world) return;
            isCombat.IsChecked = world.IsCombatMap;
            uses.Items.Clear();
            void Choice(string header, int id)
            {
                var item = new MenuItem { Header = header, IsCheckable = true, IsChecked = world.CombatMapId == id };
                item.Click += (_, _) => { world.CombatMapId = id; StatusText.Text = $"Fights on \"{world.MapName}\": {header}."; };
                uses.Items.Add(item);
            }
            Choice("(none - the fight stays where it is)", -1);
            foreach (var combat in _worlds.Where(w => w.IsCombatMap && w != world)) Choice(combat.MapName, combat.Id);
        };
    }

    /// <summary>Mode > Combat Starts (Ultima 5).</summary>
    private void AddCombatStartsMode()
    {
        if (_combatStartsModeItem is not null) return;
        _combatStartsModeItem = new MenuItem { Header = "Combat Starts (a combat map's start squares)", IsCheckable = true, ToolTip = "Ultima 5: on a combat map, click a square for a party start; click it again to take it away. The monsters you fight there: put them on it as characters." };
        _combatStartsModeItem.Click += (_, _) =>
        {
            _editMode = EditMode.CombatStarts;
            ClearModeChecks();
            _combatStartsModeItem.IsChecked = true;
            StatusText.Text = _map is { IsCombatMap: true }
                ? "Combat Starts: click a square for a party start (blue P; the first is the avatar's); click one again to take it away. The encounter: put its monsters on this map as characters (Character mode)."
                : "Combat Starts: this map isn't a combat map - Maps tab, right-click it > Combat map.";
        };
        ModeMenu.Items.Add(_combatStartsModeItem);
    }

    private void ApplyCombatKitVisibility()
    {
        if (_combatStartsModeItem is not null) _combatStartsModeItem.Visibility = IsUltima5 ? Visibility.Visible : Visibility.Collapsed;
        if (!IsUltima5 && _editMode == EditMode.CombatStarts) _editMode = EditMode.Map;
    }

    private void CombatStarts_Click(int x, int y, bool foe)
    {
        if (_map is null) return;
        if (!_map.IsCombatMap) { StatusText.Text = "This map isn't a combat map - Maps tab, right-click it > Combat map."; return; }
        var at = _map.CombatStarts.FirstOrDefault(s => s.X == x && s.Y == y);
        if (at is not null) { _map.CombatStarts.Remove(at); StatusText.Text = $"Start square ({x}, {y}) taken away."; }
        else
        {
            _map.CombatStarts.Add(new CombatStart { X = x, Y = y });
            StatusText.Text = $"Party start at ({x}, {y}) - {_map.CombatStarts.Count(s => !s.Foe)} in all.";
        }
        DrawCombatStarts();
    }

    private void DrawCombatStarts()
    {
        foreach (var m in _combatStartMarkers) MapCanvas.Children.Remove(m);
        _combatStartMarkers.Clear();
        if (!IsUltima5 || _map is not { IsCombatMap: true } || _tileset is null) return;
        foreach (var s in _map.CombatStarts)
        {
            var marker = new Border
            {
                Width = CellW, Height = CellH, BorderThickness = new Thickness(1), IsHitTestVisible = false,
                Background = new SolidColorBrush(s.Foe ? Color.FromArgb(150, 200, 30, 30) : Color.FromArgb(150, 30, 80, 220)),
                BorderBrush = s.Foe ? Brushes.Red : Brushes.DodgerBlue,
                Child = new TextBlock { Text = s.Foe ? "F" : "P", Foreground = Brushes.White, FontWeight = FontWeights.Bold, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }
            };
            Canvas.SetLeft(marker, s.X * CellW);
            Canvas.SetTop(marker, s.Y * CellH);
            Panel.SetZIndex(marker, MarkerZIndex);
            MapCanvas.Children.Add(marker);
            _combatStartMarkers.Add(marker);
        }
    }
}
