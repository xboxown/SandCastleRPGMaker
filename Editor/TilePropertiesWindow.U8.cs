using System.Windows.Controls;

namespace SandcastleRpgMaker.Editor;

/// <summary>Tile Properties in an Ultima 8 project: real water and lava.</summary>
public partial class TilePropertiesWindow
{
    private ComboBox? _u8Liquid;
    private CheckBox? _ramp; // Ultima 6 / 5: a ramp between ground heights
    private ComboBox? _sight; // Ultima 6 / 5: T5
    private CheckBox? _missiles;
    private TextBox? _slow;
    private TextBox? _variants; // T6
    private CheckBox? _ownPace; // T7
}
