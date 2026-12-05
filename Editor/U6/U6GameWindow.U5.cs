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

    private (Action<bool> Done, (Func<double, bool?> Tick, Action<bool> Done) Wait, EventCommand Command)? _dirAsk;

    /// <summary>Ask For Direction (b778): the words said, then the event waits for a walking key (Escape: cancelled).</summary>
    private bool AskDirectionCommand(EventCommand c, Action<bool> done)
    {
        if (_dirAsk is { } old) { _scriptWaits.Remove(old.Wait); _dirAsk = null; old.Done(false); }
        if (c.Get("Prompt").Trim() is { Length: > 0 } words) U6Say(words);
        (Func<double, bool?> Tick, Action<bool> Done) wait = (_ => null, done);
        _scriptWaits.Add(wait);
        _dirAsk = (done, wait, c);
        _heldDirectionKeys.Clear();
        return true;
    }

    /// <summary>Ask For Direction takes the key press first: a direction (the square that way into the variables), or Cancel.</summary>
    private bool DirAskTook(KeyEventArgs e)
    {
        if (_dirAsk is not { } ask) return false;
        e.Handled = true;
        if (e.IsRepeat) return true;
        var key = U8KeyCapture.RealKey(e);
        (int Dx, int Dy, string Name)? way = KeyIs(key, "Up") ? (0, -1, "North") : KeyIs(key, "Down") ? (0, 1, "South")
            : KeyIs(key, "Left") ? (-1, 0, "West") : KeyIs(key, "Right") ? (1, 0, "East") : null;
        bool cancel = KeyIs(key, "Cancel") || key == Key.Escape;
        if (way is null && !cancel) return true;
        _scriptWaits.Remove(ask.Wait);
        _dirAsk = null;
        if (way is not { } d) { ask.Done(false); return true; }
        d = DungeonRelative(d.Dx, d.Dy, d.Name); // a 3D dungeon: Up is ahead (U6GameWindow.Dungeon3D.cs)
        U6Say(d.Name);
        var c = ask.Command;
        if (c.Get("XVariable").Trim() is { Length: > 0 } xv) SetScriptVariable(xv, (double)(_playerX + d.Dx));
        if (c.Get("YVariable").Trim() is { Length: > 0 } yv) SetScriptVariable(yv, (double)(_playerY + d.Dy));
        if (c.Get("DirVariable").Trim() is { Length: > 0 } dv) SetScriptVariable(dv, d.Name);
        bool ok = true;
        if (c.Get("ThingVariable").Trim() is { Length: > 0 } tv)
        {
            int tx = _playerX + d.Dx, ty = _playerY + d.Dy, floor = MapFloors.FloorOfLift(_playerZ);
            var found = _map.Objects.Where(o => o.ContainerInstanceId < 0).Cast<object>().Concat(_map.Items)
                .Where(t => WhereIsThing(t).X == tx && WhereIsThing(t).Y == ty && MapFloors.FloorOfLift(WhereIsThing(t).Z) == floor)
                .Where(t => t is not ObjectInstance o || ObjectDef(o.ObjectId)?.Type is not (ObjectType.Tile or ObjectType.Roof))
                .OrderByDescending(t => WhereIsThing(t).Z).FirstOrDefault(); // the one on top, as Find Thing's "the thing at a spot"
            SetScriptVariable(tv, (double)(found is null ? -1 : HandleOf(found)));
            if (found is null && c.Get("NeedThing") == "True") ok = false;
        }
        ask.Done(ok);
        return true;
    }

    /// <summary>Ultima 5's command keys (System Settings > Ultima 5 Command Keys; ultima5.txt C7): the key's Common Event runs as the
    /// main character, its name said first (as Ultima 5's "Search..."); it is a turn. True when the key was one.</summary>
    private bool U5CommandKeyTook(Key key)
    {
        var now = Keyboard.Modifiers; // (Ultima 5 and Ultima 6: System Settings > Command Keys)
        foreach (var ck in _systemSettings.Ultima6.U5CommandKeys)
        {
            if (ck.Key.Trim().Length == 0) continue;
            var (bound, held) = U8KeyCapture.Parse(ck.Key.Trim());
            if (bound != key || (held != ModifierKeys.None ? (now & held) != held : now != ModifierKeys.None && now != ModifierKeys.Shift)) continue;
            var common = _systemSettings.CommonEvents.FirstOrDefault(c => c.Id == ck.CommonEventId);
            bool asksWithWords = common?.Commands.FirstOrDefault() is { Type: EventCommandType.U6AskDirection } first && first.Get("Prompt").Trim().Length > 0;
            if (ck.Name.Trim().Length > 0 && !asksWithWords) U6Say(ck.Name.Trim()); // (a direction asked with its own words says them)
            if (common is not null)
            {
                PassTurnIfFighting(); // its turn: the world moves on
                RunHudButtonCommands(common.Commands, () => { });
            }
            return true;
        }
        return false;
    }
}
