using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Tile Kit's guide (issues.odt's last page, the user - as the Mountain Kit's): every slot of a kit with a drawing of which
/// sides it is for and the tiles put in it; a needed slot still empty is red, so you know which tiles are still to draw. It
/// stays open (beside the Tile Kits window or the Map Editor) and shows each tile as it goes in.
/// </summary>
public class TileKitGuideWindow : Window
{
    private static TileKitGuideWindow? _open;
    private readonly Func<TileKit?> _kit;
    private readonly Func<int, BitmapSource?> _tileSource;
    private readonly StackPanel _body = new();

    private TileKitGuideWindow(Func<TileKit?> kit, Func<int, BitmapSource?> tileSource)
    {
        _kit = kit;
        _tileSource = tileSource;
        Title = "Tile Kit Guide";
        Width = 760;
        Height = 760;
        ShowInTaskbar = false;
        ShowActivated = false;
        var root = new DockPanel { Margin = new Thickness(10) };
        var intro = new TextBlock
        {
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 8),
            Text = "Each slot of the tile kit: the drawing shows the cell in the middle and its neighbours - an edge or cliff kit: brown is this terrain, green the ground round it; " +
                   "a road: grey where it joins. Red slots are needed and still empty. This guide stays open: put tiles in the slots (Tools > Tile Kits) and it shows them here."
        };
        DockPanel.SetDock(intro, Dock.Top);
        root.Children.Add(intro);
        root.Children.Add(new ScrollViewer { Content = _body, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        Content = root;
        Closed += (_, _) => { if (ReferenceEquals(_open, this)) _open = null; };
        Refresh();
    }

    public static void ShowFor(Window owner, Func<TileKit?> kit, Func<int, BitmapSource?> tileSource)
    {
        if (_open is { IsLoaded: true }) { _open.Activate(); _open.Refresh(); return; }
        var main = Application.Current?.MainWindow is { } m && !ReferenceEquals(m, owner) ? m : owner;
        _open = new TileKitGuideWindow(kit, tileSource) { Owner = main, Left = owner.Left + Math.Max(0, owner.ActualWidth - 200), Top = owner.Top + 30 };
        _open.Show();
    }

    public static void RefreshOpen() => _open?.Refresh();

    private void Refresh()
    {
        _body.Children.Clear();
        var kit = _kit();
        if (kit is null) { _body.Children.Add(new TextBlock { Text = "No kit picked: make one in Tools > Tile Kits." }); return; }
        Title = $"Tile Kit Guide - {kit.Name}";
        int missing = kit.NeededShapes.Count(s => kit.Pieces.FirstOrDefault(p => p.Shape == s) is not { Tiles.Count: > 0 });
        _body.Children.Add(new TextBlock
        {
            Text = (kit.Kind switch { TileKitKind.Road => "A road or path: 16 slots, by which of the 4 sides join.", TileKitKind.Cliff => "A cliff: the painted side is the high side.", _ => "A terrain and its edges." }) +
                   (kit.Kind != TileKitKind.Road ? kit.Layout == TileKitLayout.Full47 ? " The full set: 47 slots (the 13 basic ones needed)." : " The simple set: 13 slots." : "") +
                   (missing > 0 ? $" Still to draw: {missing}." : " Every needed slot has a tile."),
            FontWeight = FontWeights.Bold, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 6)
        });
        if (kit.Kind == TileKitKind.Cliff && ProjectSession.IsUltima6)
            _body.Children.Add(new TextBlock
            {
                TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 8), FontSize = 11,
                Text = "Ultima 6 / 5 cliffs (Ultima6tile.txt): what you paint with this kit is HIGH ground (its height: the Tile Kits tab, 1-3). " +
                       "Each slot's tile is how the high ground looks at that spot: the middle (all high round it) is the top of the cliff; an edge slot " +
                       "(say: the ground round it to the south) is high ground whose south side is the cliff's face, dropping to the plain; outer corners " +
                       "turn round the cliff's end, inner corners where the plain cuts into it. Draw the faces with see-through parts and tick Draw over the " +
                       "ground (Tools > Tile Kits) - they lie over any ground. In play the whole square is walkable: the party walks to the very edge, and only " +
                       "the step over it is refused (A cliff!) - except where a ramp or stairs tile is (Tile Properties > Ramp)."
            });
        var wrap = new WrapPanel();
        foreach (int shape in kit.Shapes)
        {
            var tiles = kit.Pieces.FirstOrDefault(p => p.Shape == shape)?.Tiles ?? new List<int>();
            wrap.Children.Add(Cell(kit.Kind, shape, tiles, kit.NeededShapes.Contains(shape)));
        }
        _body.Children.Add(wrap);
    }

    private FrameworkElement Cell(TileKitKind kind, int shape, List<int> tiles, bool needed)
    {
        var stack = new StackPanel { Width = 136, Margin = new Thickness(3) };
        var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
        row.Children.Add(TileKitWindow.ShapeDrawing(kind, shape));
        foreach (int t in tiles.Take(3))
        {
            var image = new Image { Width = 30, Height = 30, Margin = new Thickness(3, 0, 0, 0), Source = _tileSource(t) };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            row.Children.Add(image);
        }
        stack.Children.Add(row);
        stack.Children.Add(new TextBlock { Text = TileKit.ShapeName(kind, shape) + (tiles.Count > 3 ? $" (+{tiles.Count - 3})" : ""), TextWrapping = TextWrapping.Wrap, FontSize = 10, TextAlignment = TextAlignment.Center });
        bool empty = tiles.Count == 0;
        return new Border
        {
            Child = stack, Padding = new Thickness(2), Margin = new Thickness(0, 0, 4, 4), BorderThickness = new Thickness(2),
            BorderBrush = needed && empty ? Brushes.IndianRed : Brushes.DimGray,
            Background = needed && empty ? new SolidColorBrush(Color.FromRgb(0x50, 0x18, 0x18)) : Brushes.Transparent
        };
    }
}
