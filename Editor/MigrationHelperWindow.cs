using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The final edition's migration helper (the user, 2026-12-25: "a mini AI version of you who will fix their projects ... a funny
/// cartoon of an ambulance animating as it is driving, with a progress bar as it slowly repairs it bit by bit"): shown only when
/// a project made with an older editor is opened - "Dr. Sandcastle" says what it does, step by step, while the ambulance drives;
/// the work itself is the caller's (MainWindow.Migration.cs). New projects never see it.
/// </summary>
public sealed class MigrationHelperWindow : Window
{
    private readonly Canvas _scene = new() { Width = 560, Height = 150, ClipToBounds = true, Background = new SolidColorBrush(Color.FromRgb(196, 228, 255)) };
    private readonly ProgressBar _bar = new() { Height = 22, Minimum = 0, Maximum = 100, Margin = new Thickness(0, 8, 0, 4) };
    private readonly TextBlock _percent = new() { HorizontalAlignment = HorizontalAlignment.Center, FontWeight = FontWeights.Bold };
    private readonly ListBox _log = new() { Height = 160, Margin = new Thickness(0, 6, 0, 0) };
    private readonly Button _close = new() { Content = "Thanks, Doc!", Padding = new Thickness(14, 4, 14, 4), HorizontalAlignment = HorizontalAlignment.Right, IsEnabled = false, Margin = new Thickness(0, 8, 0, 0) };
    private readonly Canvas _ambulance = new() { Width = 150, Height = 80 };
    private readonly RotateTransform _wheel1 = new(), _wheel2 = new();
    private readonly Ellipse _siren = new() { Width = 14, Height = 10, Fill = Brushes.Red };
    private readonly List<Rectangle> _dashes = new();
    private readonly DispatcherTimer _timer = new() { Interval = TimeSpan.FromMilliseconds(40) };
    private double _x = -160, _t;
    private bool _done;

    public MigrationHelperWindow(string projectName)
    {
        Title = "Dr. Sandcastle - project repair";
        Width = 620; SizeToContent = SizeToContent.Height;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        ResizeMode = ResizeMode.NoResize;
        var root = new StackPanel { Margin = new Thickness(14) };
        root.Children.Add(new TextBlock
        {
            Text = $"Hello! I'm Dr. Sandcastle, the editor's little repair helper. \"{projectName}\" was made with an older Sandcastle RPG Maker, where Containers and Books lived in their own editors. In this edition they are objects, in the Object Editor. I'll move them over for you, bit by bit - nothing is lost, and I keep a copy of the project as it was first.",
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 10)
        });
        BuildScene();
        root.Children.Add(new Border { Child = _scene, BorderBrush = Brushes.SteelBlue, BorderThickness = new Thickness(2), CornerRadius = new CornerRadius(4) });
        root.Children.Add(_bar);
        root.Children.Add(_percent);
        root.Children.Add(_log);
        root.Children.Add(_close);
        Content = root;
        _close.Click += (_, _) => Close();
        _timer.Tick += (_, _) => Animate();
        Loaded += (_, _) => _timer.Start();
        Closing += (_, e) => { if (!_done) e.Cancel = true; }; // (not while it works)
        Closed += (_, _) => _timer.Stop();
        Say("On my way!");
    }

    /// <summary>A line from the doctor.</summary>
    public void Say(string text)
    {
        _log.Items.Add("\U0001FA7A " + text);
        _log.ScrollIntoView(_log.Items[^1]);
    }

    public void Progress(double fraction)
    {
        _bar.Value = Math.Clamp(fraction * 100, 0, 100);
        _percent.Text = $"{_bar.Value:0}% repaired";
    }

    public void Finished(bool ok)
    {
        _done = true;
        _close.IsEnabled = true;
        _close.Content = ok ? "Thanks, Doc!" : "Close";
        Progress(1);
    }

    private void BuildScene()
    {
        // the sky's sun and a cloud; the road and its dashes
        _scene.Children.Add(Place(new Ellipse { Width = 36, Height = 36, Fill = Brushes.Gold }, 500, 10));
        _scene.Children.Add(Place(new Ellipse { Width = 70, Height = 24, Fill = Brushes.White, Opacity = 0.9 }, 120, 18));
        _scene.Children.Add(Place(new Ellipse { Width = 46, Height = 22, Fill = Brushes.White, Opacity = 0.9 }, 150, 8));
        _scene.Children.Add(Place(new Rectangle { Width = 560, Height = 40, Fill = new SolidColorBrush(Color.FromRgb(70, 70, 78)) }, 0, 110));
        _scene.Children.Add(Place(new Rectangle { Width = 560, Height = 8, Fill = new SolidColorBrush(Color.FromRgb(90, 170, 70)) }, 0, 102));
        for (int i = 0; i < 8; i++)
        {
            var dash = new Rectangle { Width = 34, Height = 4, Fill = Brushes.White };
            _dashes.Add(dash);
            _scene.Children.Add(Place(dash, i * 76, 128));
        }
        // the ambulance: body, cab, windows, the red cross, the siren, two wheels
        var body = new Rectangle { Width = 100, Height = 48, Fill = Brushes.White, Stroke = Brushes.Black, StrokeThickness = 2, RadiusX = 6, RadiusY = 6 };
        _ambulance.Children.Add(Place(body, 0, 14));
        var cab = new Path { Data = Geometry.Parse("M 100,24 L 128,24 L 146,44 L 146,62 L 100,62 Z"), Fill = Brushes.White, Stroke = Brushes.Black, StrokeThickness = 2 };
        _ambulance.Children.Add(cab);
        _ambulance.Children.Add(new Path { Data = Geometry.Parse("M 106,30 L 126,30 L 138,44 L 106,44 Z"), Fill = new SolidColorBrush(Color.FromRgb(150, 210, 255)), Stroke = Brushes.Black, StrokeThickness = 1.5 });
        _ambulance.Children.Add(Place(new Rectangle { Width = 8, Height = 24, Fill = Brushes.Red }, 38, 24));
        _ambulance.Children.Add(Place(new Rectangle { Width = 24, Height = 8, Fill = Brushes.Red }, 30, 32));
        _ambulance.Children.Add(Place(new Rectangle { Width = 96, Height = 5, Fill = Brushes.Red }, 2, 50));
        _ambulance.Children.Add(Place(_siren, 112, 16));
        _ambulance.Children.Add(Place(new TextBlock { Text = "PROJECT ER", FontSize = 9, FontWeight = FontWeights.Bold, Foreground = Brushes.Red }, 54, 30));
        _ambulance.Children.Add(Wheel(14, _wheel1));
        _ambulance.Children.Add(Wheel(108, _wheel2));
        _scene.Children.Add(Place(_ambulance, _x, 44));
    }

    private static UIElement Wheel(double left, RotateTransform spin)
    {
        var g = new Canvas { Width = 28, Height = 28, RenderTransform = spin, RenderTransformOrigin = new Point(0.5, 0.5) };
        g.Children.Add(new Ellipse { Width = 28, Height = 28, Fill = Brushes.Black });
        g.Children.Add(Place(new Ellipse { Width = 14, Height = 14, Fill = Brushes.Silver }, 7, 7));
        g.Children.Add(Place(new Rectangle { Width = 2, Height = 14, Fill = Brushes.Black }, 13, 7));
        Canvas.SetLeft(g, left);
        Canvas.SetTop(g, 52);
        return g;
    }

    private static UIElement Place(UIElement e, double x, double y) { Canvas.SetLeft(e, x); Canvas.SetTop(e, y); return e; }

    private void Animate()
    {
        _t += 0.04;
        // it drives across, bobbing, and comes round again; the road runs back under it
        _x += _done ? 9 : 4;
        if (_x > 580) _x = -160;
        Canvas.SetLeft(_ambulance, _x);
        Canvas.SetTop(_ambulance, 44 + Math.Sin(_t * 18) * 1.5);
        _wheel1.Angle = _wheel2.Angle = (_wheel1.Angle + 18) % 360;
        _siren.Fill = ((int)(_t * 6) % 2 == 0) ? Brushes.Red : Brushes.DodgerBlue;
        foreach (var d in _dashes)
        {
            double left = Canvas.GetLeft(d) - 6;
            if (left < -40) left += 8 * 76;
            Canvas.SetLeft(d, left);
        }
    }
}
