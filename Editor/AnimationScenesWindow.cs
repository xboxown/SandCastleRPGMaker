using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Tools > Animation Scenes (Ultima 6 mode, IIgs list item 69 - the user): cutscenes as the 1980s IIgs cartoon programs made
/// them - a picture a frame, each with how long it shows and a sound (SND on the IIgs, 64 KB at most). A scene is a sprite in the
/// sprite group "Animation Scenes": its frames are added, deleted and moved one by one, each with its duration and sound, in the
/// Sprite Frame Editor (Edit Frames...) - kept in the project as every sprite. Play Animation Scene (Ultima 6 tab) plays one,
/// on Windows and the Apple IIgs (there only what changes from frame to frame is kept, read from the disk).
/// </summary>
public class AnimationScenesWindow : Window
{
    public const string GroupName = "Animation Scenes";
    private readonly SpriteDatabase _sprites;
    private readonly ResourceDatabase _resources;
    private readonly ListBox _list = new() { Width = 220, Margin = new Thickness(0, 0, 8, 0) };
    private readonly Image _preview = new() { Width = 320, Height = 200, Stretch = Stretch.Uniform };
    private readonly TextBlock _info = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 6, 0, 0), Width = 320 };
    private DispatcherTimer? _timer;

    public AnimationScenesWindow(SpriteDatabase sprites, ResourceDatabase resources)
    {
        _sprites = sprites;
        _resources = resources;
        Title = "Animation Scenes";
        SizeToContent = SizeToContent.WidthAndHeight;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        ResizeMode = ResizeMode.NoResize;
        var root = new StackPanel { Margin = new Thickness(12) };
        root.Children.Add(new TextBlock { Text = "Cutscenes made of pictures, one a frame - each with how long it shows and a sound. Play one with Play Animation Scene (Ultima 6 tab). Pictures are fitted to the screen (320 x 200) or the Game View.", TextWrapping = TextWrapping.Wrap, Width = 560, Margin = new Thickness(0, 0, 0, 8) });
        var row = new StackPanel { Orientation = Orientation.Horizontal };
        var left = new StackPanel();
        _list.Height = 220;
        _list.SelectionChanged += (_, _) => ShowPicked();
        _list.MouseDoubleClick += (_, _) => EditFrames();
        left.Children.Add(_list);
        var buttons = new WrapPanel { Width = 220, Margin = new Thickness(0, 6, 0, 0) };
        Button B(string text, Action act) { var b = new Button { Content = text, Margin = new Thickness(0, 0, 4, 4), Padding = new Thickness(6, 2, 6, 2) }; b.Click += (_, _) => act(); buttons.Children.Add(b); return b; }
        B("New", NewScene);
        B("Edit Frames...", EditFrames);
        B("Rename", Rename);
        B("Delete", Delete);
        B("Play", Play);
        left.Children.Add(buttons);
        row.Children.Add(left);
        var right = new StackPanel();
        right.Children.Add(new Border { BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Background = Brushes.Black, Child = _preview });
        right.Children.Add(_info);
        row.Children.Add(right);
        root.Children.Add(row);
        var close = new Button { Content = "Close", Width = 80, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 8, 0, 0), IsCancel = true };
        close.Click += (_, _) => Close();
        root.Children.Add(close);
        Content = root;
        Closed += (_, _) => _timer?.Stop();
        Refresh();
    }

    private SpriteGroup Group()
    {
        var g = _sprites.Groups.FirstOrDefault(x => x.Name == GroupName);
        if (g is null) { g = new SpriteGroup { Name = GroupName }; _sprites.Groups.Add(g); }
        return g;
    }

    private SpriteEntry? Picked => _list.SelectedItem is ListBoxItem { Tag: SpriteEntry s } ? s : null;

    private void Refresh(SpriteEntry? select = null)
    {
        _list.Items.Clear();
        foreach (var s in _sprites.Groups.FirstOrDefault(x => x.Name == GroupName)?.Sprites ?? new List<SpriteEntry>())
        {
            var item = new ListBoxItem { Content = $"{s.Name}  ({s.Frames.Count} frame{(s.Frames.Count == 1 ? "" : "s")})", Tag = s };
            _list.Items.Add(item);
            if (s == select) _list.SelectedItem = item;
        }
        if (_list.SelectedItem is null && _list.Items.Count > 0) _list.SelectedIndex = 0;
        ShowPicked();
    }

    private void ShowPicked()
    {
        _timer?.Stop();
        var s = Picked;
        _preview.Source = s?.Frames.FirstOrDefault() is { } f ? Load(f.FilePath) : null;
        if (s is null) { _info.Text = "No scene yet: New, then Edit Frames... to add its pictures."; return; }
        int ms = s.Frames.Sum(f => Math.Max(1, f.DurationMs));
        int sounds = s.Frames.Count(f => f.SoundResourceId >= 0);
        var tooBig = s.Frames.Where(f => f.SoundResourceId >= 0).Select(f => _resources.Entries.FirstOrDefault(r => r.Id == f.SoundResourceId))
            .Where(r => r is not null && File.Exists(r.FilePath) && new FileInfo(r.FilePath).Length > 65536).Select(r => r!.Name).Distinct().ToList();
        _info.Text = $"{s.Frames.Count} frames, {ms / 1000.0:0.0} seconds, {sounds} sound{(sounds == 1 ? "" : "s")}." +
            (tooBig.Count > 0 ? $"\nApple IIgs: a sound is at most 64 KB - too big: {string.Join(", ", tooBig)}." : "") +
            "\nApple IIgs: only what changes from frame to frame is kept, read from the disk as it plays.";
    }

    private static BitmapImage? Load(string path)
    {
        if (!File.Exists(path)) return null;
        try { var b = new BitmapImage(); b.BeginInit(); b.CacheOption = BitmapCacheOption.OnLoad; b.UriSource = new Uri(Path.GetFullPath(path)); b.EndInit(); return b; }
        catch { return null; }
    }

    private string? AskName(string start)
    {
        var box = new TextBox { Text = start, Width = 260, Margin = new Thickness(12) };
        var w = new Window { Title = "Scene name", SizeToContent = SizeToContent.WidthAndHeight, Owner = this, WindowStartupLocation = WindowStartupLocation.CenterOwner, ResizeMode = ResizeMode.NoResize };
        var ok = new Button { Content = "OK", IsDefault = true, Width = 70, Margin = new Thickness(12, 0, 12, 12), HorizontalAlignment = HorizontalAlignment.Right };
        ok.Click += (_, _) => w.DialogResult = true;
        w.Content = new StackPanel { Children = { box, ok } };
        box.Loaded += (_, _) => { box.Focus(); box.SelectAll(); };
        if (w.ShowDialog() != true) return null;
        string name = box.Text.Trim();
        if (name.Length == 0) return null;
        if (Group().Sprites.Any(s => s.Name == name && s != Picked)) { MessageBox.Show(this, $"There is already a scene called \"{name}\".", Title); return null; }
        return name;
    }

    private void NewScene()
    {
        int n = 1;
        while (Group().Sprites.Any(s => s.Name == $"Scene {n}")) n++;
        if (AskName($"Scene {n}") is not { } name) return;
        var s = new SpriteEntry { Name = name, Fps = 6, Loop = false };
        Group().Sprites.Add(s);
        Refresh(s);
        EditFrames();
    }

    private void EditFrames()
    {
        if (Picked is not { } s) return;
        _timer?.Stop();
        new SpriteFrameEditorWindow(s, _resources) { Owner = this }.ShowDialog();
        Refresh(s);
    }

    private void Rename()
    {
        if (Picked is not { } s || AskName(s.Name) is not { } name) return;
        s.Name = name;
        Refresh(s);
    }

    private void Delete()
    {
        if (Picked is not { } s) return;
        if (MessageBox.Show(this, $"Delete the scene \"{s.Name}\"? (Play Animation Scene commands that play it will play nothing.)", Title, MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        Group().Sprites.Remove(s);
        Refresh();
    }

    private void Play()
    {
        if (Picked is not { Frames.Count: > 0 } s) return;
        _timer?.Stop();
        int i = 0;
        void Show()
        {
            var f = s.Frames[i];
            _preview.Source = Load(f.FilePath);
            if (f.SoundResourceId >= 0) SoundPlayback.TryPlayFor(this, _resources, f.SoundResourceId, false, null);
            _timer!.Interval = TimeSpan.FromMilliseconds(Math.Max(15, f.DurationMs));
        }
        _timer = new DispatcherTimer();
        _timer.Tick += (_, _) => { if (++i >= s.Frames.Count) { _timer.Stop(); return; } Show(); };
        Show();
        _timer.Start();
    }
}
