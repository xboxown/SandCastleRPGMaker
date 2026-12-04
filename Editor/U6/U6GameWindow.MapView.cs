// Show Map View (Ultima 6 tab > Places): the map the party is on, drawn small from its own tiles - Ultima 5's gem (View), a crystal
// ball, a scroll of the land. Any key puts it away (as a map object's picture).
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class U6GameWindow
{
    private bool ShowMapViewCommand(EventCommand c)
    {
        int w = _map.Width, h = _map.Height;
        if (w <= 0 || h <= 0) return false;
        _dungeonPictures ??= new DungeonPictures(_sprites, TileSource, SlotOf);
        // Each square as its tile shrunk to k x k pixels: as big as fits the Game View (1 to 16), the whole map in view.
        int k = (int)Math.Clamp(Math.Floor(Math.Min(ViewportWidth / w, ViewportHeight / h)), 1, 16);
        int floor = MapFloors.FloorOfLift(_playerZ);
        var layer = _map.LayerForFloor(floor) ?? _map.Layers.FirstOrDefault();
        var ground = _map.Layers.FirstOrDefault();
        var px = new int[w * k * h * k];
        for (int cy = 0; cy < h; cy++)
            for (int cx = 0; cx < w; cx++)
            {
                int tile = layer?.GetTile(cx, cy, w) ?? -1;
                if (tile < 0) tile = ground?.GetTile(cx, cy, w) ?? -1;
                var tex = tile >= 0 ? _dungeonPictures.Tile(tile) : null;
                for (int y = 0; y < k; y++)
                    for (int x = 0; x < k; x++)
                    {
                        int colour = tex is null ? unchecked((int)0xFF000000) : tex.Px[Math.Min(tex.H - 1, y * tex.H / k) * tex.W + Math.Min(tex.W - 1, x * tex.W / k)] | unchecked((int)0xFF000000);
                        px[(cy * k + y) * w * k + cx * k + x] = colour;
                    }
            }
        var bitmap = BitmapSource.Create(w * k, h * k, 96, 96, PixelFormats.Bgra32, null, px, w * k * 4);
        double scale = Math.Min(ViewportWidth / (w * k), ViewportHeight / (h * k));
        if (scale >= 1) scale = Math.Floor(scale);
        var canvas = new Canvas { Width = w * k * scale, Height = h * k * scale, Background = Brushes.Black };
        var image = new Image { Source = bitmap, Width = canvas.Width, Height = canvas.Height, Stretch = Stretch.Fill };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        canvas.Children.Add(image);
        if (c.Get("MarkParty") != "False")
        {
            double x = (_playerX + 0.5) * k * scale, y = (_playerY + 0.5) * k * scale, r = Math.Max(2.5, k * scale / 2);
            canvas.Children.Add(new Line { X1 = x, Y1 = y - r, X2 = x, Y2 = y + r, Stroke = Brushes.Red, StrokeThickness = 1 });
            canvas.Children.Add(new Line { X1 = x - r, Y1 = y, X2 = x + r, Y2 = y, Stroke = Brushes.Red, StrokeThickness = 1 });
        }
        ShowObjectOverlay(canvas, takesClicks: false, scaleLikeViewport: true);
        return true;
    }
}
