// A key's own event (System Settings > Ultima 6 > The keyboard: "then run" a Common Event; issues.odt 2026-12-04): the key does
// its action, and when that action has wholly finished - its target picked, the talk over, the box closed - the Common Event runs.
using System.Windows.Input;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class U6GameWindow
{
    private int _keyEventPending = -1;
    private int _keyEventFrames;

    /// <summary>A key pressed: if one of the actions it is has a "then run" event, it waits for the action to finish.</summary>
    private void NoteKeyEvent(Key key, bool repeat)
    {
        if (repeat || _keyEventPending >= 0 || _systemSettings.Ultima6.KeyEvents.Count == 0) return;
        foreach (var action in U6Keys.Actions)
            if (_systemSettings.Ultima6.KeyEvents.TryGetValue(action.Id, out int id) && KeyIs(key, action.Id))
            {
                _keyEventPending = id;
                _keyEventFrames = 0;
                return;
            }
    }

    /// <summary>Each frame: the waiting key event runs once nothing of the action is going on any more.</summary>
    private void RunPendingKeyEvent()
    {
        if (_keyEventPending < 0) return;
        if (++_keyEventFrames < 2) return; // the action itself first (it starts this frame)
        bool busy = _hudVerb is not null || _casting is not null || IsShowingMessage || _hudTalker is not null || _restingNow || _dirAsk is not null || _turnRunMs > 0;
        if (busy) return;
        int id = _keyEventPending;
        _keyEventPending = -1;
        if (_systemSettings.CommonEvents.FirstOrDefault(c => c.Id == id) is { Commands.Count: > 0 } ce && _player is not null) RunCommandsOn(ce.Commands, HudMember ?? _player); // the member shown (F2: member 2) is the Activator (issues.odt 2026-12-08)
    }
}
