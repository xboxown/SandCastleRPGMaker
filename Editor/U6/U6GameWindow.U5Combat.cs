// Ultima 6 engine (U6GameWindow) running an Ultima 5 project (ultima5.txt item 22, Q5 / C10): combat maps.
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 5's combat maps (the combat kit - the user, 2026-12-03: "like Ultima 5, Curse of the Azure Bonds, the Bard's Tale"): on a
/// map whose fights use a combat map (Maps tab > Fights here use; a zone's own choice first), a foe coming next to the party opens
/// that combat map - built fresh, with the monsters the maker put on it (the encounter: bump into a snake, fight a snake and a
/// rat), the party on its party starts. A fight to the death: when none of the combat map's own are left standing, everyone is back
/// where they were and the foe that started it is gone. Or the party escapes off the combat map's edge: back where it was, the foe
/// still there - it chases (as any foe in sight); the party has 3 turns' start, then if it catches them the fight begins again.
/// </summary>
public partial class U6GameWindow
{
    private U5CombatReturn? _combatReturn;
    /// <summary>After an escape: turns before the foe can catch the party again.</summary>
    private int _fleeGrace;

    /// <summary>The combat map a fight here moves to: the zone's (the avatar's square) or the map's; null: the fight stays here.</summary>
    private MapData? CombatMapHere()
    {
        if (!ProjectSession.IsUltima5 || _map.IsCombatMap || _combatReturn is not null) return null;
        int id = _map.Zones.FirstOrDefault(z => z.CombatMapId > 0 && _playerX >= z.X && _playerY >= z.Y && _playerX < z.X + z.Width && _playerY < z.Y + z.Height)?.CombatMapId ?? _map.CombatMapId;
        return id > 0 ? Worlds.FirstOrDefault(w => w.Id == id && w.IsCombatMap) : null;
    }

    /// <summary>A round is over (turn by turn): a foe next to the party on a map with a combat map - the fight moves there.</summary>
    private bool U5CombatBegins()
    {
        if (CombatMapHere() is not { } combat) return false;
        if (_fleeGrace > 0) { _fleeGrace--; return false; }
        var foe = _mapCharacters.FirstOrDefault(mc => mc.Npc.InCombat && !IsDead(mc.Character) && !mc.Character.IsInParty && mc.Character != _player && TileDistance(mc, (_playerX, _playerY)) <= 1);
        if (foe is null) return false;
        int home = _map.Id > 0 ? _map.Id : Worlds.FirstOrDefault()?.Id ?? 1;
        var back = new U5CombatReturn { WorldId = home, X = _playerX, Y = _playerY };
        back.Foes.Add(new U5FoeHome { PlacementId = foe.Placement.Id, CharacterId = foe.Character.Id, X = foe.Placement.X, Y = foe.Placement.Y, Floor = foe.Placement.Floor });
        U6Say("Combat!");
        Dispatcher.BeginInvoke(() =>
        {
            _worldStates.Remove(combat.Id); // built fresh: the encounter as the maker made it
            var start = combat.CombatStarts.FirstOrDefault(s => !s.Foe);
            _pendingCombat = back;
            Travel(combat, start is null ? null : (start.X, start.Y, 1));
        });
        return true;
    }

    /// <summary>A round is over on a combat map: none of its own left standing - won, everyone goes back.</summary>
    private bool U5CombatWon()
    {
        if (_combatReturn is null || !_map.IsCombatMap) return false;
        if (_mapCharacters.Any(mc => !IsDead(mc.Character) && !mc.Character.IsInParty && mc.Character != _player)) return false;
        U6Say("Victory!");
        Dispatcher.BeginInvoke(() => LeaveCombat(fled: false));
        return true;
    }

    /// <summary>A step off a combat map's edge: the party escapes, back where it was.</summary>
    private bool U5CombatFlee()
    {
        if (_combatReturn is null || !_map.IsCombatMap) return false;
        U6Say("Escaped!");
        Dispatcher.BeginInvoke(() => LeaveCombat(fled: true));
        return true;
    }

    private void LeaveCombat(bool fled)
    {
        if (_combatReturn is not { } back) return;
        back.Fled = fled;
        var home = Worlds.FirstOrDefault(w => w.Id == back.WorldId);
        if (home is null) { _combatReturn = null; return; }
        _pendingLeave = back;
        Travel(home, (back.X, back.Y, 1));
    }

    /// <summary>Set for Travel (U6GameWindow.Worlds.cs): going to a fight, or back from one.</summary>
    private U5CombatReturn? _pendingCombat, _pendingLeave;

    /// <summary>Travel's part (U6GameWindow.Worlds.cs): to a fight - the party on the combat map's party starts, the return kept; back -
    /// won: the foe that started it gone; escaped: it stays, and the party has a few turns' start.</summary>
    private void MoveCombatants(MapData leaving, MapData arriving, GameSaveData data, List<PlacedCharacter> partyPlacements)
    {
        if (_pendingCombat is { } going)
        {
            var partyStarts = arriving.CombatStarts.Where(s => !s.Foe).ToList();
            for (int p = 0; p < partyPlacements.Count && partyStarts.Count > 1; p++)
            {
                var at = partyStarts[(p + 1) % partyStarts.Count];
                (partyPlacements[p].X, partyPlacements[p].Y) = (at.X, at.Y);
            }
            data.CombatReturn = going;
            _pendingCombat = null;
            return;
        }
        if (_pendingLeave is { } back)
        {
            if (!back.Fled)
                foreach (var foe in back.Foes) arriving.Characters.RemoveAll(p => p.Id == foe.PlacementId && p.CharacterId == foe.CharacterId);
            data.CombatReturn = null;
            data.FleeGrace = back.Fled ? 3 : 0;
            _pendingLeave = null;
        }
    }
}
