// Ultima 6 engine (U6GameWindow) - Ultima 6 projects only.
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Enter Cave (Ultima 6 tab, b770) - Nuvie's U6UseCode::enter_dungeon: only the party's leader goes in by stepping on the cave
/// mouth (anyone else walks over it); not in solo mode ("Not in solo mode."); not aboard a ship or a balloon; off a horse first;
/// the cave's name said (by a party member, as Shamino says "dungeon Deceit" - only if they are in the party and alive), then
/// the whole party is at the destination, round the leader (Change Map, no fade - as Nuvie). The way back: the same command on
/// a cell inside, or a ladder.
/// </summary>
public partial class U6GameWindow
{
    private bool EnterCaveCommand(EventCommand c, Action<bool> done)
    {
        if (_activatedByCharacterStep && _activator is not null) { done(true); return true; } // someone else walked over it
        if (ControllingMember) { U6Say(W("NotInSolo")); done(false); return true; }
        if (_ride is { } riding)
        {
            if (riding.Obj.Ride.Kind != MovementKind.Land) { done(false); return true; } // a ship, a balloon: not in
            LeaveVehicle(); // off the horse (Nuvie: dismount_from_horses), it stays outside
            if (_ride is not null) { done(false); return true; }
        }
        string words = c.Get("Name").Trim();
        if (words.Length > 0)
        {
            if (c.Get("BySomeone") != "True") U6Say(words);
            else if (CharacterDefinitionFor(c.Get("Speaker")) is { } who && (who == Avatar || who.IsInParty) && !IsDead(who))
                U6Say($"{who.Name}: \"{words}\"");
        }
        var go = new EventCommand { Type = EventCommandType.ChangeMap };
        foreach (var k in new[] { "World", "X", "Y", "Floor" }) go.Parameters[k] = c.Get(k);
        go.Parameters["Fade"] = "False";
        return ChangeMapCommand(go, done);
    }
}
