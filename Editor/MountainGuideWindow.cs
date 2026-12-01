using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Mountain Kit's Frame Guide (Mountkit.txt question 19, the user's answer 2026-12-01): every piece of a kit - each
/// level's shapes and the cave mouths - with a drawing of what it stands for (brown rock, green ground; black: the
/// opening) and the tiles put in it, for reference; a needed piece still empty is red. It stays open (beside the Mountain
/// Kits window or the Map Editor) and shows each tile as it goes in.
/// </summary>
public class MountainGuideWindow : Window
{
    private static MountainGuideWindow? _open;
    private readonly Func<MountainKit?> _kit;
    private readonly Func<int, BitmapSource?> _tileSource;
    private readonly StackPanel _body = new();

    private MountainGuideWindow(Func<MountainKit?> kit, Func<int, BitmapSource?> tileSource)
    {
        _kit = kit;
        _tileSource = tileSource;
        Title = "Mountain Kit Guide";
        Width = 760;
        Height = 820;
        ShowInTaskbar = false;
        ShowActivated = false;
        var root = new DockPanel { Margin = new Thickness(10) };
        var intro = new TextBlock
        {
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 8),
            Text = "Each piece of the mountain kit: the drawing shows the cell in the middle and its 8 neighbours - brown is rock, green is ground. " +
                   "Level 1's 13 basic pieces are needed (red while empty); the others are there if you want them (an empty one uses the nearest). " +
                   "This guide stays open: put tiles in the pieces (Tools > Mountain Kits) and it shows them here."
        };
        DockPanel.SetDock(intro, Dock.Top);
        root.Children.Add(intro);
        root.Children.Add(new ScrollViewer { Content = _body, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        Content = root;
        Closed += (_, _) => { if (ReferenceEquals(_open, this)) _open = null; };
        Refresh();
    }

    /// <summary>Opens the guide (or brings it up), showing whichever kit <paramref name="kit"/> gives each time it is drawn.</summary>
    public static void ShowFor(Window owner, Func<MountainKit?> kit, Func<int, BitmapSource?> tileSource)
    {
        if (_open is { IsLoaded: true }) { _open.Activate(); _open.Refresh(); return; }
        // Owned by the main window, so it stays open after the Mountain Kits window closes.
        var main = Application.Current?.MainWindow is { } m && !ReferenceEquals(m, owner) ? m : owner;
        _open = new MountainGuideWindow(kit, tileSource) { Owner = main, Left = owner.Left + Math.Max(0, owner.ActualWidth - 200), Top = owner.Top + 30 };
        _open.Show();
    }

    /// <summary>The kit changed (a tile in or out, another kit picked): the open guide is drawn again.</summary>
    public static void RefreshOpen() => _open?.Refresh();

    private void Refresh()
    {
        _body.Children.Clear();
        var kit = _kit();
        if (kit is null) { _body.Children.Add(new TextBlock { Text = "No kit picked: make one in Tools > Mountain Kits." }); return; }
        Title = $"Mountain Kit Guide - {kit.Name}";
        for (int level = 1; level <= MountainKit.Levels; level++)
        {
            _body.Children.Add(new TextBlock { Text = MountainKit.LevelName(level) + (level == 1 ? " (the 13 basic pieces are needed)" : " (optional: empty, it uses the level below) - here green is the level below, not ground"), FontWeight = FontWeights.Bold, Margin = new Thickness(0, 8, 0, 4) });
            var wrap = new WrapPanel();
            int lv = level;
            foreach (int shape in MountainKit.AllShapes)
            {
                var tiles = kit.Pieces.FirstOrDefault(p => p.Level == lv && p.Shape == shape)?.Tiles ?? new List<int>();
                bool basic = MountainKit.RequiredShapes.Contains(shape);
                if (!basic && tiles.Count == 0) continue; // the optional shapes: only those used
                wrap.Children.Add(Cell(shape, MountainKit.ShapeName(shape), tiles, needed: lv == 1 && basic));
            }
            _body.Children.Add(wrap);
        }
        _body.Children.Add(new TextBlock { Text = "Cave mouths (put in by hand on the edge; an event on the mouth changes the map)", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 8, 0, 4) });
        var mouths = new WrapPanel();
        mouths.Children.Add(Cell(-1, "Opening south", kit.MouthSouth, false));
        mouths.Children.Add(Cell(-2, "Opening east", kit.MouthEast, false));
        mouths.Children.Add(Cell(-3, "Opening west", kit.MouthWest, false));
        _body.Children.Add(mouths);
    }

    private FrameworkElement Cell(int shape, string name, List<int> tiles, bool needed)
    {
        var stack = new StackPanel { Width = 136, Margin = new Thickness(3) };
        var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
        row.Children.Add(MountainKitWindow.ShapeDrawing(shape));
        foreach (int t in tiles.Take(3))
        {
            var image = new Image { Width = 30, Height = 30, Margin = new Thickness(3, 0, 0, 0), Source = _tileSource(t) };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            row.Children.Add(image);
        }
        stack.Children.Add(row);
        stack.Children.Add(new TextBlock { Text = name + (tiles.Count > 3 ? $" (+{tiles.Count - 3})" : ""), TextWrapping = TextWrapping.Wrap, FontSize = 10, TextAlignment = TextAlignment.Center });
        bool empty = tiles.Count == 0;
        return new Border
        {
            Child = stack, Padding = new Thickness(2), Margin = new Thickness(0, 0, 4, 4), BorderThickness = new Thickness(2),
            BorderBrush = needed && empty ? Brushes.IndianRed : Brushes.DimGray,
            Background = needed && empty ? new SolidColorBrush(Color.FromRgb(0x50, 0x18, 0x18)) : Brushes.Transparent
        };
    }
}
