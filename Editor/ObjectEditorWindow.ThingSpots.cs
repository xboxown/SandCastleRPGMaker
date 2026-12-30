// Object Editor: "Things on it" (the user, 2026-12-29 - a hook with meat on it, a rack with swords, a plate on a table): spots on the
// object's picture where other things sit. Any object type. The game: Get takes the top thing off, Drop / Use puts one on a spot that
// takes it (Windows, Apple IIgs, MEGA65, C player alike).
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class ObjectEditorWindow
{
    private int _thingSpotSelected = -1;

    private void BuildThingSpots(WorldObject obj)
    {
        var body = Group("Things on it");
        body.Children.Add(Note("Spots on this object's picture where other things sit - meat on a hook, a sword on a rack, a plate on a table. "
            + "Click the picture to add a spot, drag a spot to move it, right-click it to remove it. For the spot you picked, choose what may go "
            + "there and what is on it when the game starts. In the game, Get takes the top thing off; Drop or Use a thing on it puts it on a spot "
            + "that takes it. Each placed one can start with its own things (Map Editor: right-click it)."));
        const double zoom = 4, pad = 12;
        var canvas = new Canvas { Background = new SolidColorBrush(Color.FromRgb(0x2A, 0x2A, 0x2A)), ClipToBounds = true, HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 4, 0, 4) };
        var frame = SolidSizeEditor.LoadSpriteFrame(_sprites, obj.SpriteGroup, obj.SpriteName);
        double w = frame?.PixelWidth ?? 32, h = frame?.PixelHeight ?? 32;
        canvas.Width = (w + 2 * pad) * zoom;
        canvas.Height = (h + 2 * pad) * zoom;
        if (frame is not null)
        {
            var picture = new Image { Source = frame, Width = w * zoom, Height = h * zoom, IsHitTestVisible = false };
            RenderOptions.SetBitmapScalingMode(picture, BitmapScalingMode.NearestNeighbor);
            Canvas.SetLeft(picture, pad * zoom);
            Canvas.SetTop(picture, pad * zoom);
            canvas.Children.Add(picture);
        }
        var detail = new StackPanel { Margin = new Thickness(0, 4, 0, 0) };
        int dragging = -1;
        Point grab = default;

        System.Windows.Media.Imaging.BitmapSource? LookOf(int objectId) =>
            _db.Objects.FirstOrDefault(o => o.Id == objectId) is { } thing ? SolidSizeEditor.LoadSpriteFrame(_sprites, thing.SpriteGroup, thing.SpriteName) : null;

        void Redraw()
        {
            foreach (var old in canvas.Children.OfType<FrameworkElement>().Where(c => c.Tag is int).ToList()) canvas.Children.Remove(old);
            for (int i = 0; i < obj.ThingSpots.Count; i++)
            {
                var spot = obj.ThingSpots[i];
                int index = i;
                FrameworkElement mark;
                if (LookOf(spot.StartsWith) is { } look)
                {
                    var img = new Image { Source = look, Width = look.PixelWidth * zoom, Height = look.PixelHeight * zoom, Opacity = 0.9 };
                    RenderOptions.SetBitmapScalingMode(img, BitmapScalingMode.NearestNeighbor);
                    mark = new Border { Child = img, BorderThickness = new Thickness(index == _thingSpotSelected ? 2 : 1), BorderBrush = index == _thingSpotSelected ? Brushes.Gold : Brushes.Gray };
                }
                else mark = new Border { Width = 8 * zoom, Height = 8 * zoom, BorderThickness = new Thickness(2), BorderBrush = index == _thingSpotSelected ? Brushes.Gold : Brushes.LightGray, Background = new SolidColorBrush(Color.FromArgb(60, 255, 255, 255)) };
                mark.Tag = i;
                mark.Cursor = Cursors.SizeAll;
                mark.ToolTip = $"Spot {i + 1} - drag to move, right-click to remove";
                Canvas.SetLeft(mark, (pad + spot.X) * zoom);
                Canvas.SetTop(mark, (pad + spot.Y) * zoom);
                mark.MouseLeftButtonDown += (_, e) => { _thingSpotSelected = index; dragging = index; grab = e.GetPosition(mark); mark.CaptureMouse(); ShowDetail(); Redraw(); e.Handled = true; };
                mark.MouseRightButtonDown += (_, e) =>
                {
                    obj.ThingSpots.RemoveAt(index);
                    _thingSpotSelected = -1;
                    ShowDetail(); Redraw(); e.Handled = true;
                };
                canvas.Children.Add(mark);
            }
        }
        canvas.MouseMove += (_, e) =>
        {
            if (dragging < 0 || dragging >= obj.ThingSpots.Count || e.LeftButton != MouseButtonState.Pressed) return;
            var p = e.GetPosition(canvas);
            obj.ThingSpots[dragging].X = (int)Math.Round((p.X - grab.X) / zoom - pad);
            obj.ThingSpots[dragging].Y = (int)Math.Round((p.Y - grab.Y) / zoom - pad);
            Redraw();
        };
        canvas.MouseLeftButtonUp += (_, _) => { dragging = -1; Mouse.Capture(null); };
        canvas.MouseLeftButtonDown += (_, e) =>
        {
            if (e.Handled) return;
            var p = e.GetPosition(canvas);
            obj.ThingSpots.Add(new ThingSpot { X = (int)Math.Round(p.X / zoom - pad - 4), Y = (int)Math.Round(p.Y / zoom - pad - 4) });
            _thingSpotSelected = obj.ThingSpots.Count - 1;
            ShowDetail(); Redraw();
        };

        void ShowDetail()
        {
            detail.Children.Clear();
            if (_thingSpotSelected < 0 || _thingSpotSelected >= obj.ThingSpots.Count)
            {
                detail.Children.Add(Note(obj.ThingSpots.Count == 0 ? "No spots yet - nothing sits on it." : $"{obj.ThingSpots.Count} spot(s). Click one to choose what goes there."));
                return;
            }
            var spot = obj.ThingSpots[_thingSpotSelected];
            var others = _db.Objects.Where(o => o.Id != obj.Id && o.Type is not (ObjectType.Tile or ObjectType.Roof or ObjectType.Wall)).OrderBy(o => o.Name).ToList();
            detail.Children.Add(new TextBlock { Text = $"Spot {_thingSpotSelected + 1}", FontWeight = FontWeights.Bold });
            // What may go here: anything, or only the ones ticked.
            var anything = new CheckBox { Content = "Anything may go here", IsChecked = spot.Accepts.Count == 0, Margin = new Thickness(0, 4, 0, 2) };
            var list = new WrapPanel { MaxWidth = 640 };
            foreach (var o in others)
            {
                var thing = o;
                var tick = new CheckBox { Content = thing.Name, IsChecked = spot.Accepts.Contains(thing.Id), Margin = new Thickness(0, 0, 12, 2), IsEnabled = spot.Accepts.Count > 0 || anything.IsChecked != true };
                tick.Checked += (_, _) => { if (!spot.Accepts.Contains(thing.Id)) spot.Accepts.Add(thing.Id); anything.IsChecked = false; };
                tick.Unchecked += (_, _) => spot.Accepts.Remove(thing.Id);
                list.Children.Add(tick);
            }
            anything.Checked += (_, _) => { spot.Accepts.Clear(); foreach (var t in list.Children.OfType<CheckBox>()) { t.IsChecked = false; t.IsEnabled = false; } };
            anything.Unchecked += (_, _) => { foreach (var t in list.Children.OfType<CheckBox>()) t.IsEnabled = true; };
            detail.Children.Add(anything);
            detail.Children.Add(new TextBlock { Text = "...or only these:", Opacity = 0.7 });
            detail.Children.Add(new ScrollViewer { Content = list, MaxHeight = 140, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
            // What is on it when the game starts.
            var starts = new ComboBox { Width = 240, HorizontalAlignment = HorizontalAlignment.Left, DisplayMemberPath = "Name" };
            var choices = new List<WorldObject> { new() { Id = -1, Name = "(nothing)" } };
            choices.AddRange(others);
            starts.ItemsSource = choices;
            starts.SelectedItem = choices.FirstOrDefault(c => c.Id == spot.StartsWith) ?? choices[0];
            starts.SelectionChanged += (_, _) => { spot.StartsWith = starts.SelectedItem is WorldObject c ? c.Id : -1; Redraw(); };
            detail.Children.Add(Labeled("On it when the game starts", starts));
        }
        body.Children.Add(canvas);
        body.Children.Add(detail);
        Redraw();
        ShowDetail();
    }
}
