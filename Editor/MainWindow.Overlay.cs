using System.Windows;
using System.Windows.Controls;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>Draw > Paint on the overlay (Ultima 6 / 5 - Ultima6tile.txt T4, Q1): the pencil, shapes and eraser paint the map's overlay,
/// tiles lying over the ground's (MapData.OverlayLayer).</summary>
public partial class MainWindow
{
    private MenuItem? _overlayMenuItem;

    /// <summary>The tile a hand-painted square gets (Ultima 6 / 5 - Ultima6tile.txt T6): one of the tile's variants (Tile Properties >
    /// Variants) or itself, picked by the square's place - the same square always the same one, a big field not looking tiled.</summary>
    private int VariantOf(int tile, int x, int y)
    {
        if (tile < 0 || !IsUltima6 || _map is null) return tile;
        var sheet = _map.Tileset.SheetNameOf(tile);
        var props = _tilePropertiesDatabase.ByTileKey.GetValueOrDefault($"{(sheet.Length > 0 ? sheet : _tilesetSpriteNameForVariants)}:{TileSheets.Local(tile)}");
        if (props is not { Variants.Count: > 0 }) return tile;
        int slot = TileSheets.Slot(tile);
        var all = props.Variants.Select(v => TileSheets.Make(slot, v)).Prepend(tile).ToList();
        uint h = (uint)(x * 73856093 ^ y * 19349663);
        return all[(int)(h % (uint)all.Count)];
    }

    private string _tilesetSpriteNameForVariants => _map?.Tileset.TilesetSpriteName ?? "";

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
