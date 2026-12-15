// Ultima 6's Wizard Eye (the spell, a crystal ball, a map object set to it, the Wizard Eye command): the view leaves the party and
// becomes an eye the player moves with the walking keys - through walls and doors, everyone and everything seen even in the dark
// (Move Camera's hold: a cutscene's full light, U6GameWindow.Lighting.cs / .U6Sight.cs) - at most Range squares from where it
// started, Moves steps; Escape or the last step brings the view back. The user, issues.odt 2026-12-14 (Nuvie's WizardEye).
using System.Windows.Input;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class U6GameWindow
{
    private sealed class WizardEyeState
    {
        public int X, Y, FromX, FromY, Range, Moves;
        public Action<bool>? Done;
    }

    private WizardEyeState? _wizardEye;

    /// <summary>The Wizard Eye command: the commands after it wait till the eye is gone.</summary>
    private bool WizardEyeCommand(EventCommand c, Action<bool> done)
    {
        int range = Math.Max(1, (int)Math.Round(FormulaNumber(c, "Range"))), moves = Math.Max(1, (int)Math.Round(FormulaNumber(c, "Moves")));
        if (!StartWizardEye(range, moves, done)) return false;
        return true;
    }

    /// <summary>The eye opens over the party. False: there is no one to see from.</summary>
    private bool StartWizardEye(int range = 20, int moves = 25, Action<bool>? done = null)
    {
        if (_player is null) return false;
        if (_wizardEye is { } old) EndWizardEye(old, true);
        _wizardEye = new WizardEyeState { X = _playerX, Y = _playerY, FromX = _playerX, FromY = _playerY, Range = range, Moves = moves, Done = done };
        _heldDirectionKeys.Clear();
        PlaceEye();
        return true;
    }

    private void PlaceEye()
    {
        if (_wizardEye is not { } eye) return;
        _cameraHold = (CellCenterX(eye.X), CellCenterY(eye.Y)); // (a hold: lit and all seen, as a cutscene)
        UpdateCamera();
    }

    /// <summary>A key while the eye is open: a step (walking keys), or Escape - the eye closes. True: taken (every key is).</summary>
    private bool WizardEyeKey(Key key)
    {
        if (_wizardEye is not { } eye) return false;
        if (KeyIs(key, "Cancel")) { EndWizardEye(eye, true); return true; }
        (int dx, int dy) = KeyIs(key, "Up") ? (0, -1) : KeyIs(key, "Down") ? (0, 1) : KeyIs(key, "Left") ? (-1, 0) : KeyIs(key, "Right") ? (1, 0)
            : KeyIs(key, "UpLeft") ? (-1, -1) : KeyIs(key, "UpRight") ? (1, -1) : KeyIs(key, "DownLeft") ? (-1, 1) : KeyIs(key, "DownRight") ? (1, 1) : (0, 0);
        if (dx == 0 && dy == 0) return true;
        int nx = Math.Clamp(eye.X + dx, Math.Max(0, eye.FromX - eye.Range), Math.Min(_map.Width - 1, eye.FromX + eye.Range));
        int ny = Math.Clamp(eye.Y + dy, Math.Max(0, eye.FromY - eye.Range), Math.Min(_map.Height - 1, eye.FromY + eye.Range));
        if ((nx, ny) == (eye.X, eye.Y)) return true; // at its reach: no step, no move used
        (eye.X, eye.Y) = (nx, ny);
        eye.Moves--;
        PlaceEye();
        if (eye.Moves <= 0) EndWizardEye(eye, true);
        return true;
    }

    private void EndWizardEye(WizardEyeState eye, bool ok)
    {
        if (!ReferenceEquals(_wizardEye, eye)) return;
        _wizardEye = null;
        _cameraHold = null;
        UpdateCamera();
        eye.Done?.Invoke(ok);
    }
}
