using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 6 scenes (issues.odt 2026-11-30): where a scene's words go, picked on a preview - the scene as the commands above build it
/// (Begin Scene's colour and size, every Scene Picture since it, in order, at its X, Y and size), the words drawn where they are now.
/// Drag them, or type X and Y; OK gives them back to the command's window.
/// </summary>
public sealed class ScenePlaceWindow : Window
{
    public int X { get; private set; }
    public int Y { get; private set; }

    private const double Zoom = 3;
    private readonly Canvas _canvas;
    private readonly Border _words;
    private readonly TextBox _xBox, _yBox;
    private bool _syncing;

    public ScenePlaceWindow(IReadOnlyList<EventCommand> before, string words, int x, int y)
    {
        Title = "Place the words on the scene";
        SizeToContent = SizeToContent.WidthAndHeight;
        ResizeMode = ResizeMode.NoResize;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        X = x; Y = y;

        var settings = ProjectSession.SettingsProvider?.Invoke();
        var hud = settings?.Ultima6.Hud;
        double screenW = Math.Max(160, hud?.Width ?? 320), screenH = Math.Max(100, hud?.Height ?? 200);
        // The scene: the last Begin Scene above (the whole screen, or the Game View), its colour; its pictures after it.
        int begin = -1;
        for (int i = before.Count - 1; i >= 0 && begin < 0; i--) if (before[i].Type == EventCommandType.U6SceneBegin) begin = i;
        double w = screenW, h = screenH;
        Brush back = Brushes.Black;
        if (begin >= 0)
        {
            var b = before[begin];
            if (b.Get("Area") == "The Game View" && hud?.First(HudPieceKind.GameView) is { } view) { w = view.Width; h = view.Height; }
            if (b.Get("Colour") is { Length: > 0 } col && ColorConverter.ConvertFromString(col.StartsWith('#') ? col : "#" + col) is Color c) back = new SolidColorBrush(c);
        }
        _canvas = new Canvas { Width = w * Zoom, Height = h * Zoom, Background = back, ClipToBounds = true };
        var sprites = ProjectSession.Sprites;
        var named = new Dictionary<string, UIElement>();
        for (int i = Math.Max(0, begin + 1); i < before.Count; i++)
        {
            var cmd = before[i];
            if (cmd.Type == EventCommandType.U6SceneRemove)
            {
                string gone = cmd.Get("Name");
                if (gone.Length == 0) { _canvas.Children.Clear(); named.Clear(); }
                else if (named.Remove(gone, out var el)) _canvas.Children.Remove(el);
                continue;
            }
            if (cmd.Type != EventCommandType.U6ScenePicture) continue;
            if (ObjectLooks.Find(sprites, cmd.Get("SpriteGroup"), cmd.Get("SpriteName"))?.Frames.FirstOrDefault()?.FilePath is not { } file || !System.IO.File.Exists(file)) continue;
            var bmp = new System.Windows.Media.Imaging.BitmapImage();
            bmp.BeginInit(); bmp.CacheOption = System.Windows.Media.Imaging.BitmapCacheOption.OnLoad; bmp.UriSource = new Uri(System.IO.Path.GetFullPath(file)); bmp.EndInit();
            double Num(string key, double fallback) => double.TryParse(cmd.Get(key), out double v) ? v : fallback; // a formula: 0 here
            double px = Num("X", 0), py = Num("Y", 0), pw = Num("Width", 0), ph = Num("Height", 0);
            bool fill = cmd.Get("Fill") == "True";
            if (fill) { px = 0; py = 0; pw = w; ph = h; }
            if (pw <= 0) pw = bmp.PixelWidth;
            if (ph <= 0) ph = bmp.PixelHeight;
            var img = new Image { Source = bmp, Width = pw * Zoom, Height = ph * Zoom, Stretch = fill ? Stretch.Uniform : Stretch.Fill };
            RenderOptions.SetBitmapScalingMode(img, BitmapScalingMode.NearestNeighbor);
            Canvas.SetLeft(img, px * Zoom); Canvas.SetTop(img, py * Zoom);
            string name = cmd.Get("Name");
            if (name.Length > 0 && named.Remove(name, out var old)) _canvas.Children.Remove(old);
            if (name.Length > 0) named[name] = img;
            _canvas.Children.Add(img);
        }
        // The words: drag them.
        _words = new Border
        {
            BorderBrush = Brushes.Yellow, BorderThickness = new Thickness(1), Background = new SolidColorBrush(Color.FromArgb(60, 255, 255, 0)), Cursor = Cursors.SizeAll,
            Child = new TextBlock { Text = words.Length == 0 ? "(the words)" : words, Foreground = Brushes.White, FontSize = 8 * Zoom, FontFamily = new FontFamily("Consolas"), TextWrapping = TextWrapping.Wrap, MaxWidth = Math.Max(40, (w - x) * Zoom) }
        };
        _canvas.Children.Add(_words);
        Point? grab = null;
        _words.MouseLeftButtonDown += (_, e) => { grab = e.GetPosition(_words); _words.CaptureMouse(); e.Handled = true; };
        _words.MouseMove += (_, e) =>
        {
            if (grab is not { } g || e.LeftButton != MouseButtonState.Pressed) return;
            var p = e.GetPosition(_canvas);
            X = (int)Math.Clamp(Math.Round((p.X - g.X) / Zoom), 0, w - 1);
            Y = (int)Math.Clamp(Math.Round((p.Y - g.Y) / Zoom), 0, h - 1);
            Place();
        };
        _words.MouseLeftButtonUp += (_, _) => { grab = null; _words.ReleaseMouseCapture(); };

        var root = new StackPanel { Margin = new Thickness(10) };
        root.Children.Add(new TextBlock { Text = begin < 0 ? "No Begin Scene above this line: the whole screen, black." : "The scene as the commands above make it (a formula's X, Y or size counts as 0 here). Drag the words, or type X and Y.", TextWrapping = TextWrapping.Wrap, MaxWidth = Math.Max(300, w * Zoom), Margin = new Thickness(0, 0, 0, 6) });
        root.Children.Add(new Border { BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Child = _canvas, HorizontalAlignment = HorizontalAlignment.Left });
        var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 8, 0, 0) };
        row.Children.Add(new TextBlock { Text = "X", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 4, 0) });
        _xBox = new TextBox { Width = 50 };
        row.Children.Add(_xBox);
        row.Children.Add(new TextBlock { Text = "Y", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(12, 0, 4, 0) });
        _yBox = new TextBox { Width = 50 };
        row.Children.Add(_yBox);
        _xBox.TextChanged += (_, _) => { if (!_syncing && int.TryParse(_xBox.Text, out int v)) { X = v; Place(); } };
        _yBox.TextChanged += (_, _) => { if (!_syncing && int.TryParse(_yBox.Text, out int v)) { Y = v; Place(); } };
        root.Children.Add(row);
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 10, 0, 0) };
        var ok = new Button { Content = "OK", Width = 80, IsDefault = true, Margin = new Thickness(0, 0, 6, 0) };
        ok.Click += (_, _) => DialogResult = true;
        buttons.Children.Add(ok);
        buttons.Children.Add(new Button { Content = "Cancel", Width = 80, IsCancel = true });
        root.Children.Add(buttons);
        Content = root;
        Place();
    }

    private void Place()
    {
        Canvas.SetLeft(_words, X * Zoom);
        Canvas.SetTop(_words, Y * Zoom);
        _syncing = true;
        if (_xBox.Text != X.ToString()) _xBox.Text = X.ToString();
        if (_yBox.Text != Y.ToString()) _yBox.Text = Y.ToString();
        _syncing = false;
    }
}
