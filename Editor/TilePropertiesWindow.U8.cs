using System.Windows.Controls;

namespace SandcastleRpgMaker.Editor;

/// <summary>Tile Properties in an Ultima 8 project: real water and lava.</summary>
public partial class TilePropertiesWindow
{
    private ComboBox? _u8Liquid;
    private CheckBox? _ramp; // Ultima 6 / 5: a ramp between ground heights
}
