using System.Windows;
using System.Windows.Controls;

namespace SandcastleRpgMaker.Editor;

/// <summary>Draw > Paint on the overlay (Ultima 6 / 5 - Ultima6tile.txt T4, Q1): the pencil, shapes and eraser paint the map's overlay,
/// tiles lying over the ground's (MapData.OverlayLayer).</summary>
public partial class MainWindow
{
    private MenuItem? _overlayMenuItem;

    private void ApplyOverlayMenu()
    {
        if (_overlayMenuItem is null)
        {
            _overlayMenuItem = new MenuItem { Header = "Paint on the overlay (over the ground)", IsCheckable = true,
                ToolTip = "Ultima 6 / 5: the pencil, shapes and eraser paint tiles that lie over the ground's - a shore over water, flowers over grass; their see-through pixels show the ground. Where the overlay has a tile, its walking and sight rules are the square's." };
            _overlayMenuItem.Click += (_, _) =>
            {
                _paintOnOverlay = _overlayMenuItem.IsChecked;
                StatusText.Text = _paintOnOverlay ? "Painting on the overlay: tiles over the ground (right-click takes an overlay tile away, the ground stays)." : "Painting the ground.";
            };
            DrawMenu.Items.Add(new Separator());
            DrawMenu.Items.Add(_overlayMenuItem);
        }
        _overlayMenuItem.Visibility = IsUltima6 ? Visibility.Visible : Visibility.Collapsed;
        if (!IsUltima6) { _overlayMenuItem.IsChecked = false; _paintOnOverlay = false; }
    }
}
