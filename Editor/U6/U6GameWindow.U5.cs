// Ultima 6 engine (U6GameWindow) running an Ultima 5 project (ultima5.txt) - Ultima 5's own rules.
using System.Windows.Input;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class U6GameWindow
{
    /// <summary>Ultima 5 (ultima5.txt C6, the user: "there is no mouse period for Ultima 5, for all platforms"): the mouse does
    /// nothing and no pointer shows - these handlers come first and take every press, move and wheel before the game's own.</summary>
    private void NoMouse()
    {
        Cursor = Cursors.None;
        PreviewMouseDown += (_, e) => e.Handled = true;
        PreviewMouseUp += (_, e) => e.Handled = true;
        PreviewMouseMove += (_, e) => e.Handled = true;
        PreviewMouseWheel += (_, e) => e.Handled = true;
    }
}
