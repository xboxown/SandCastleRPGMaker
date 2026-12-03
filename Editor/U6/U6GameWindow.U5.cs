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

    /// <summary>Ultima 5's command keys (System Settings > Ultima 5 Command Keys; ultima5.txt C7): the key's Common Event runs as the
    /// main character, its name said first (as Ultima 5's "Search..."); it is a turn. True when the key was one.</summary>
    private bool U5CommandKeyTook(Key key)
    {
        if (!ProjectSession.IsUltima5) return false;
        var now = Keyboard.Modifiers;
        foreach (var ck in _systemSettings.Ultima6.U5CommandKeys)
        {
            if (ck.Key.Trim().Length == 0) continue;
            var (bound, held) = U8KeyCapture.Parse(ck.Key.Trim());
            if (bound != key || (held != ModifierKeys.None ? (now & held) != held : now != ModifierKeys.None && now != ModifierKeys.Shift)) continue;
            if (ck.Name.Trim().Length > 0) U6Say(ck.Name.Trim());
            if (_systemSettings.CommonEvents.FirstOrDefault(c => c.Id == ck.CommonEventId) is { } common)
            {
                PassTurnIfFighting(); // its turn: the world moves on
                RunHudButtonCommands(common.Commands, () => { });
            }
            return true;
        }
        return false;
    }
}
