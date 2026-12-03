using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Cave mouths on the map (Ultima 6 mode, b770 - the user): every cell whose tile is a Mountain Kit's cave mouth (painted now
/// or before) gets a marker - a flashing red "?" while it leads nowhere; double-clicked (Event mode, or the Mountain Plot's
/// Cave mouth tool) it opens the Enter Cave command's own window (not the Event Editor) and makes the By Enter event on that
/// cell. Then a flashing orange "!" while the map it leads into has no way back here (no Enter Cave or Change Map to this
/// map), a gold "▼" once there is one.
/// </summary>
public partial class MainWindow
{
    private readonly List<UIElement> _caveMarkers = new();

    private HashSet<int> CaveMouthTiles() => _objectDatabase.MountainKits.SelectMany(k => k.MouthSouth.Concat(k.MouthEast).Concat(k.MouthWest)).ToHashSet();

    private bool IsCaveMouth(int x, int y) => ProjectSession.IsUltima6 && _map is not null && IsInsideMap(x, y) && CaveMouthTiles().Contains(CurrentFloorLayer.GetTile(x, y, _map.Width));

    private static EventCommand? EnterCaveOf(GameEvent ev) => ev.EventPages.SelectMany(p => p.Commands).FirstOrDefault(c => c.Type == EventCommandType.U6EnterCave);

    private GameEvent? CaveEventAt(int x, int y) => _map?.Events.FirstOrDefault(ev => ev.X == x && ev.Y == y && ev.Floor == _currentFloor && EnterCaveOf(ev) is not null);

    /// <summary>Does the map a cave leads into have a way back to this one (an Enter Cave or a Change Map to it)?</summary>
    private bool HasWayBack(EventCommand enter)
    {
        if (_map is null) return false;
        int to = int.TryParse(enter.Get("World"), out int w) && w > 0 ? w : _map.Id;
        var inside = _worlds.FirstOrDefault(m => m.Id == to) ?? (to == _map.Id ? _map : null);
        if (inside is null) return false;
        bool Back(EventCommand c) => c.Type is EventCommandType.U6EnterCave or EventCommandType.ChangeMap
            && (int.TryParse(c.Get("World"), out int cw) && cw > 0 ? cw : inside.Id) == _map.Id && !ReferenceEquals(c, enter);
        return inside.Events.Any(ev => ev.EventPages.Any(p => p.Commands.Any(Back)));
    }

    private void DrawCaveMarkers()
    {
        foreach (var m in _caveMarkers) MapCanvas.Children.Remove(m);
        _caveMarkers.Clear();
        DrawUltima5Unsupported();
        if (!ProjectSession.IsUltima6 || _map is null || _tileset is null) return;
        var mouths = CaveMouthTiles();
        if (mouths.Count == 0) return;
        var layer = CurrentFloorLayer;
        for (int y = 0; y < _map.Height; y++)
            for (int x = 0; x < _map.Width; x++)
            {
                if (!mouths.Contains(layer.GetTile(x, y, _map.Width))) continue;
                var enter = CaveEventAt(x, y) is { } ev ? EnterCaveOf(ev) : null;
                string text, tip;
                Brush fill, edge;
                if (enter is null)
                {
                    text = "?"; fill = PulseBrush(Color.FromArgb(150, 150, 0, 0), Color.FromArgb(235, 255, 40, 40)); edge = Brushes.Red;
                    tip = "Cave mouth leading nowhere yet - double-click it (Event mode) to set where it goes.";
                }
                else
                {
                    string where = $"{(int.TryParse(enter.Get("World"), out int w) && w > 0 ? _worlds.FirstOrDefault(m => m.Id == w)?.MapName ?? "?" : "this map")} ({enter.Get("X")}, {enter.Get("Y")})";
                    if (!HasWayBack(enter))
                    {
                        text = "!"; fill = PulseBrush(Color.FromArgb(150, 170, 80, 0), Color.FromArgb(235, 255, 150, 0)); edge = Brushes.Orange;
                        tip = $"Cave into {where} - but nothing in there leads back here yet (an Enter Cave or Change Map to this map, or a ladder).";
                    }
                    else
                    {
                        text = "▼"; fill = new LinearGradientBrush(Color.FromArgb(230, 255, 215, 80), Color.FromArgb(230, 120, 70, 0), 90); edge = Brushes.Gold;
                        tip = $"Cave into {where}, with a way back. Double-click to change it.";
                    }
                }
                var marker = new Border
                {
                    Width = CellW, Height = CellH, Background = fill, BorderBrush = edge, BorderThickness = new Thickness(1), IsHitTestVisible = false, ToolTip = tip,
                    Child = new TextBlock { Text = text, Foreground = Brushes.White, FontWeight = FontWeights.Bold, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }
                };
                FlatOnMap(marker);
                Canvas.SetLeft(marker, x * CellW);
                Canvas.SetTop(marker, y * CellH);
                Panel.SetZIndex(marker, MarkerZIndex + 1); // over the cell's own "E"
                MapCanvas.Children.Add(marker);
                _caveMarkers.Add(marker);
            }
    }

    /// <summary>Ultima 5 (the user, 2026-12-03): a staircase made with the Staircase Designer (hidden in Ultima 5) still on the map gets a
    /// grey "?" - the game passes it over; nothing is broken.</summary>
    private void DrawUltima5Unsupported()
    {
        if (!ProjectSession.IsUltima5 || _map is null || _tileset is null) return;
        foreach (var o in _map.Objects.Where(o => o.ContainerInstanceId < 0))
        {
            if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is not { } def || StairLook.DesignOf(def, _objectDatabase) is null) continue;
            var marker = new Border
            {
                Width = CellW, Height = CellH, Background = new SolidColorBrush(Color.FromArgb(170, 90, 90, 90)), BorderBrush = Brushes.LightGray, BorderThickness = new Thickness(1),
                IsHitTestVisible = false, ToolTip = $"\"{def.Name}\": a Staircase Designer staircase - not in Ultima 5, the game passes it over.",
                Child = new TextBlock { Text = "?", Foreground = Brushes.White, FontWeight = FontWeights.Bold, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }
            };
            Canvas.SetLeft(marker, o.X * CellW);
            Canvas.SetTop(marker, o.Y * CellH);
            Panel.SetZIndex(marker, MarkerZIndex + 1);
            MapCanvas.Children.Add(marker);
            _caveMarkers.Add(marker);
        }
    }

    /// <summary>A double-click on a cave mouth: the Enter Cave window itself; OK makes (or changes) the By Enter event on the cell.</summary>
    private bool EditCaveMouth(int x, int y)
    {
        if (_map is null || !IsCaveMouth(x, y) || ScriptCommands.Of(EventCommandType.U6EnterCave) is not { } spec) return false;
        var ev = CaveEventAt(x, y);
        var existing = ev is null ? null : EnterCaveOf(ev);
        var window = new ScriptCommandWindow(spec, existing) { Owner = this };
        if (window.ShowDialog() != true) return true;
        var made = window.Result;
        made.Type = EventCommandType.U6EnterCave;
        if (ev is not null && existing is not null)
        {
            var page = ev.EventPages.First(p => p.Commands.Contains(existing));
            page.Commands[page.Commands.IndexOf(existing)] = made;
        }
        else
        {
            int id = _map.GetNextEventId();
            ev = new GameEvent { Id = id, Name = "Cave mouth", X = x, Y = y, Floor = _currentFloor };
            var page = new BookEventPage();
            page.Conditions.TriggerConditionBased = BookTriggerConditionBased.ByEnter;
            page.Conditions.SteppedOnBy = "Player";
            page.Commands.Add(made);
            ev.EventPages.Add(page);
            _map.Events.Add(ev);
        }
        PlaceEventVisual(ev);
        DrawCaveMarkers();
        StatusText.Text = $"Cave mouth at ({x}, {y}) leads into {(int.TryParse(made.Get("World"), out int w) && w > 0 ? _worlds.FirstOrDefault(m => m.Id == w)?.MapName ?? "?" : "this map")} ({made.Get("X")}, {made.Get("Y")}).";
        return true;
    }
}
