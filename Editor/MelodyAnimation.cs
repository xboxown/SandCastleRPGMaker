using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Melody, the Sound Composer's AI, as a cartoon (b1150 - the user: "a comical animation of the AI composer waking up, with a progress
/// bar; and when it composes a cartoon of it writing the new notes, and a progress bar"). Wake: sleepy eyes opening, yawns, Z's floating
/// away, sparkles once awake. Compose: looking down at a staff, humming, a quill bobbing along it with notes popping out behind. Drawn in
/// code - nothing to load.
/// </summary>
public sealed class MelodyAnimation : StackPanel
{
    public enum Mode { Wake, Compose }

    private readonly Canvas _stage = new() { Width = 300, Height = 96, ClipToBounds = true, Background = new SolidColorBrush(Color.FromRgb(250, 246, 232)) };
    private readonly ProgressBar _bar = new() { Height = 12, Maximum = 1, Margin = new Thickness(0, 3, 0, 0), Foreground = new SolidColorBrush(Color.FromRgb(120, 70, 200)) };
    private readonly TextBlock _line = new() { FontStyle = FontStyles.Italic, Foreground = Brushes.DimGray, Margin = new Thickness(0, 2, 0, 0) };
    private readonly DispatcherTimer _timer = new() { Interval = TimeSpan.FromMilliseconds(50) };
    private Mode _mode;
    private int _frame;
    private double _target;

    private readonly Ellipse _head = new() { Width = 64, Height = 64, Fill = new SolidColorBrush(Color.FromRgb(255, 214, 170)), Stroke = Brushes.SaddleBrown, StrokeThickness = 2 };
    private readonly Path _hair = new() { Fill = new SolidColorBrush(Color.FromRgb(150, 60, 170)), Data = Geometry.Parse("M 4,30 C 0,0 64,-8 62,30 C 52,14 40,22 34,12 C 26,24 14,14 4,30 Z") };
    private readonly Ellipse _eyeL = new() { Width = 9, Fill = Brushes.Black }, _eyeR = new() { Width = 9, Fill = Brushes.Black };
    private readonly Ellipse _mouth = new() { Width = 12, Fill = new SolidColorBrush(Color.FromRgb(170, 40, 60)) };
    private readonly Ellipse _cheekL = new() { Width = 10, Height = 6, Fill = new SolidColorBrush(Color.FromArgb(90, 255, 80, 80)) }, _cheekR = new() { Width = 10, Height = 6, Fill = new SolidColorBrush(Color.FromArgb(90, 255, 80, 80)) };
    private readonly List<TextBlock> _floaters = new();
    private readonly Canvas _staff = new();
    private int _staffFixed;
    private readonly TextBlock _quill = new() { Text = "✒", FontSize = 26, Foreground = Brushes.Indigo };
    private double _quillX;

    private static readonly string[] WakeLines = { "Waking Melody up...", "*yaaawn* five more minutes...", "Stretching my synthesizers...", "Tuning my ears...", "Finding my glasses...", "Warming up the oscillators...", "Coffee for the sound chip...", "Almost awake!" };
    private static readonly string[] ComposeLines = { "Scribbling notes...", "Humming the melody...", "Checking the bass line...", "Polishing the drums...", "Counting the beats... 1, 2, 3, 4...", "Trying a cheeky slide...", "Adding a sprinkle of noise...", "Nearly done!" };

    public MelodyAnimation()
    {
        Children.Add(new Border { Child = _stage, BorderBrush = Brushes.Tan, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(4), HorizontalAlignment = HorizontalAlignment.Left });
        Children.Add(_bar);
        Children.Add(_line);
        Canvas.SetLeft(_head, 14); Canvas.SetTop(_head, 20);
        Canvas.SetLeft(_hair, 14); Canvas.SetTop(_hair, 12);
        Canvas.SetLeft(_cheekL, 22); Canvas.SetTop(_cheekL, 56); Canvas.SetLeft(_cheekR, 58); Canvas.SetTop(_cheekR, 56);
        foreach (var e in new UIElement[] { _head, _hair, _eyeL, _eyeR, _mouth, _cheekL, _cheekR }) _stage.Children.Add(e);
        for (int i = 0; i < 5; i++) _staff.Children.Add(new Line { X1 = 100, X2 = 292, Y1 = 30 + i * 9, Y2 = 30 + i * 9, Stroke = Brushes.Gray, StrokeThickness = 1 });
        var clef = new TextBlock { Text = "𝄞", FontSize = 40, Foreground = Brushes.DimGray };
        Canvas.SetLeft(clef, 98); Canvas.SetTop(clef, 12);
        _staff.Children.Add(clef);
        _staffFixed = _staff.Children.Count;
        _stage.Children.Add(_staff);
        _stage.Children.Add(_quill);
        _timer.Tick += (_, _) => Step();
        Visibility = Visibility.Collapsed;
    }

    /// <summary>Starts the cartoon (the bar from 0).</summary>
    public void Start(Mode mode)
    {
        _mode = mode; _frame = 0; _target = 0; _bar.Value = 0; _quillX = 130;
        foreach (var f in _floaters) _stage.Children.Remove(f);
        _floaters.Clear();
        _staff.Visibility = _quill.Visibility = mode == Mode.Compose ? Visibility.Visible : Visibility.Collapsed;
        ClearNotes();
        Visibility = Visibility.Visible;
        _timer.Start();
    }

    /// <summary>How far along (0-1); the bar eases there.</summary>
    public void Progress(double p) => _target = Math.Max(_target, Math.Clamp(p, 0, 1));

    public void Stop()
    {
        _bar.Value = 1;
        _timer.Stop();
        Visibility = Visibility.Collapsed;
    }

    private void ClearNotes() { for (int i = _staff.Children.Count - 1; i >= _staffFixed; i--) _staff.Children.RemoveAt(i); }

    private void Step()
    {
        _frame++;
        _bar.Value += (_target - _bar.Value) * 0.15;
        var lines = _mode == Mode.Wake ? WakeLines : ComposeLines;
        int k = Math.Min(lines.Length - 1, (int)(_bar.Value * lines.Length));
        _line.Text = lines[Math.Max(k, (_frame / 60) % lines.Length == 0 ? k : Math.Min(lines.Length - 2, (_frame / 60) % lines.Length))];
        double t = _frame / 20.0;
        if (_mode == Mode.Wake)
        {
            double open = Math.Clamp(_bar.Value * 1.2, 0.08, 1);
            if (_bar.Value < 0.9 && Math.Sin(t * 0.8) > 0.97) open = 0.08; // (dozing off again)
            SetEyes(open, 0);
            double yawn = Math.Max(0, Math.Sin(t * 0.9)) * (1 - _bar.Value);
            _mouth.Height = 4 + yawn * 14; _mouth.Width = 10 + yawn * 4;
            Canvas.SetLeft(_mouth, 46 - _mouth.Width / 2); Canvas.SetTop(_mouth, 64 - _mouth.Height / 3);
            NodHead(Math.Sin(t * 1.3) * 3 * (1 - _bar.Value));
            if (_frame % 14 == 0 && _bar.Value < 0.95) Float(_frame % 28 == 0 ? "Z" : "z", 70, 18, Brushes.SlateBlue);
            if (_bar.Value >= 0.95 && _frame % 10 == 0) Float("✨", 60 + _frame % 30, 20, Brushes.Goldenrod);
        }
        else
        {
            SetEyes(1, 2 + Math.Sin(t * 2) * 1.5);
            _mouth.Width = 10; _mouth.Height = 4 + Math.Abs(Math.Sin(t * 3)) * 4; // (humming)
            Canvas.SetLeft(_mouth, 41); Canvas.SetTop(_mouth, 63);
            NodHead(Math.Sin(t * 4) * 1.5);
            _quillX += 2.2;
            if (_quillX > 280) { _quillX = 130; ClearNotes(); }
            double qy = 14 + Math.Sin(t * 6) * 8;
            Canvas.SetLeft(_quill, _quillX); Canvas.SetTop(_quill, qy);
            if (_frame % 6 == 0)
            {
                var note = new TextBlock { Text = (_frame / 6 % 3) switch { 0 => "♪", 1 => "♫", _ => "♩" }, FontSize = 18, Foreground = Brushes.Black };
                Canvas.SetLeft(note, _quillX - 10); Canvas.SetTop(note, 22 + (Math.Abs((int)(qy * 3)) % 4) * 6);
                _staff.Children.Add(note);
            }
            if (_frame % 18 == 0) Float("♪", 50, 18, Brushes.MediumPurple);
        }
        foreach (var f in _floaters.ToList())
        {
            Canvas.SetTop(f, Canvas.GetTop(f) - 1.2);
            Canvas.SetLeft(f, Canvas.GetLeft(f) + 0.6);
            f.Opacity -= 0.03;
            if (f.Opacity <= 0) { _stage.Children.Remove(f); _floaters.Remove(f); }
        }
    }

    private void SetEyes(double open, double lookDown)
    {
        _eyeL.Height = _eyeR.Height = Math.Max(1.5, 9 * open);
        Canvas.SetLeft(_eyeL, 32); Canvas.SetLeft(_eyeR, 52);
        double y = 44 - _eyeL.Height / 2 + lookDown;
        Canvas.SetTop(_eyeL, y); Canvas.SetTop(_eyeR, y);
    }

    private void NodHead(double dy)
    {
        var tr = new TranslateTransform(0, dy);
        foreach (var e in new UIElement[] { _head, _hair, _eyeL, _eyeR, _mouth, _cheekL, _cheekR }) e.RenderTransform = tr;
    }

    private void Float(string text, double x, double y, Brush brush)
    {
        var f = new TextBlock { Text = text, FontSize = 16, FontWeight = FontWeights.Bold, Foreground = brush };
        Canvas.SetLeft(f, x); Canvas.SetTop(f, y);
        _stage.Children.Add(f); _floaters.Add(f);
    }
}
