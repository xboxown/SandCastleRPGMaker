// Ultima 6 engine (U6GameWindow) running an Ultima 5 project (ultima5.txt item 22, Q5 / C10): combat maps.
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 5's combat maps (the combat kit): on a map whose fights use a combat map (Maps tab > Fights here use; a zone's own
/// choice first), a foe coming next to the party moves the fight there - the party on the combat map's party starts, that foe and
/// the foes near it (4 squares) on its foe starts - and it is fought turn by turn. When no foe is left standing, or the party
/// steps off the combat map's edge (flees), everyone goes back where they were: the foes killed are gone for good, those left
/// (a flight) stand where they stood. A combat map is built fresh for each fight.
/// </summary>
public partial class U6GameWindow
{
    private U5CombatReturn? _combatReturn;

    /// <summary>The combat map a fight here moves to: the zone's (the avatar's square) or the map's; null: the fight stays here.</summary>
    private MapData? CombatMapHere()
    {
        if (!ProjectSession.IsUltima5 || _map.IsCombatMap || _combatReturn is not null) return null;
        int id = _map.Zones.FirstOrDefault(z => z.CombatMapId > 0 && _playerX >= z.X && _playerY >= z.Y && _playerX < z.X + z.Width && _playerY < z.Y + z.Height)?.CombatMapId ?? _map.CombatMapId;
        return id > 0 ? Worlds.FirstOrDefault(w => w.Id == id && w.IsCombatMap) : null;
    }

    /// <summary>The avatar's turn begins (turn by turn): a foe next to the party on a map with a combat map - the fight moves there.</summary>
    private bool U5CombatBegins()
    {
        if (CombatMapHere() is not { } combat) return false;
        bool Foe(MapCharacter mc) => mc.Npc.InCombat && !IsDead(mc.Character) && !mc.Character.IsInParty && mc.Character != _player;
        if (!_mapCharacters.Any(mc => Foe(mc) && TileDistance(mc, (_playerX, _playerY)) <= 1)) return false;
        var foes = _mapCharacters.Where(mc => Foe(mc) && TileDistance(mc, (_playerX, _playerY)) <= 4).ToList();
        int home = _map.Id > 0 ? _map.Id : Worlds.FirstOrDefault()?.Id ?? 1;
        var back = new U5CombatReturn { WorldId = home, X = _playerX, Y = _playerY };
        foreach (var f in foes) back.Foes.Add(new U5FoeHome { PlacementId = f.Placement.Id, CharacterId = f.Character.Id, X = f.Placement.X, Y = f.Placement.Y, Floor = f.Placement.Floor });
        U6Say("Combat!");
        Dispatcher.BeginInvoke(() => TravelToCombat(combat, back));
        return true;
    }

    /// <summary>Turn by turn on a combat map: no foe left - the fight is won, everyone goes back.</summary>
    private bool U5CombatWon()
    {
        if (_combatReturn is null || !_map.IsCombatMap) return false;
        if (_mapCharacters.Any(mc => !IsDead(mc.Character) && !mc.Character.IsInParty && mc.Character != _player && _combatReturn.Foes.Any(f => f.CharacterId == mc.Character.Id))) return false;
        Dispatcher.BeginInvoke(() => LeaveCombat(fled: false));
        return true;
    }

    /// <summary>A step off a combat map's edge: the party flees, back where it was.</summary>
    private bool U5CombatFlee()
    {
        if (_combatReturn is null || !_map.IsCombatMap) return false;
        Dispatcher.BeginInvoke(() => LeaveCombat(fled: true));
        return true;
    }

    private void TravelToCombat(MapData combat, U5CombatReturn back)
    {
        // The foes leave this map (kept in back), the party goes to the combat map - built fresh (a fight's dead never stay).
        _worldStates.Remove(combat.Id);
        var partyStart = combat.CombatStarts.FirstOrDefault(s => !s.Foe);
        _pendingCombat = back;
        Travel(combat, partyStart is null ? null : (partyStart.X, partyStart.Y, 1));
    }

    private void LeaveCombat(bool fled)
    {
        if (_combatReturn is not { } back) return;
        var survivors = fled
            ? _mapCharacters.Where(mc => !IsDead(mc.Character) && back.Foes.Any(f => f.CharacterId == mc.Character.Id)).Select(mc => mc.Character.Id).ToHashSet()
            : new HashSet<int>();
        back.Survivors = survivors.ToList();
        _pendingLeave = back;
        var home = Worlds.FirstOrDefault(w => w.Id == back.WorldId);
        if (home is null) { _combatReturn = null; return; }
        Travel(home, (back.X, back.Y, 1));
    }

    /// <summary>Set by TravelToCombat / LeaveCombat for Travel (U6GameWindow.Worlds.cs): the foes moved, the return carried.</summary>
    private U5CombatReturn? _pendingCombat, _pendingLeave;

    /// <summary>Travel's part (U6GameWindow.Worlds.cs): the foes out of the world left and onto the combat map's foe starts - or, back
    /// from a fight, the foes still standing (a flight) back where they were, the rest gone; the party on the party starts.</summary>
    private void MoveCombatants(MapData leaving, MapData arriving, GameSaveData data, List<PlacedCharacter> partyPlacements)
    {
        if (_pendingCombat is { } going)
        {
            var foeStarts = arriving.CombatStarts.Where(s => s.Foe).ToList();
            int i = 0;
            foreach (var home in going.Foes)
            {
                var placed = leaving.Characters.FirstOrDefault(p => p.Id == home.PlacementId);
                if (placed is null) continue;
                leaving.Characters.Remove(placed);
                var copy = JsonCopy(placed);
                copy.Id = arriving.GetNextCharacterPlacementId();
                var at = foeStarts.Count > 0 ? foeStarts[i % foeStarts.Count] : new CombatStart { X = arriving.Width / 2, Y = 1, Foe = true };
                (copy.X, copy.Y, copy.Floor) = (at.X, at.Y, 1);
                copy.PixelXRuntime = null; copy.PixelYRuntime = null; copy.LiftRuntime = null;
                arriving.Characters.Add(copy);
                i++;
            }
            var partyStarts = arriving.CombatStarts.Where(s => !s.Foe).ToList();
            for (int p = 0; p < partyPlacements.Count && partyStarts.Count > 1; p++)
            {
                var at = partyStarts[(p + 1) % partyStarts.Count];
                (partyPlacements[p].X, partyPlacements[p].Y) = (at.X, at.Y);
            }
            data.CombatReturn = going;
            data.CombatMode = true;
            _pendingCombat = null;
            return;
        }
        if (_pendingLeave is { } back)
        {
            foreach (var home in back.Foes.Where(f => back.Survivors.Contains(f.CharacterId)))
                arriving.Characters.Add(new PlacedCharacter { Id = arriving.GetNextCharacterPlacementId(), CharacterId = home.CharacterId, X = home.X, Y = home.Y, Floor = home.Floor });
            data.CombatReturn = null;
            _pendingLeave = null;
        }
    }
}
