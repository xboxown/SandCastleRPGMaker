// Ultima 6 engine (U6GameWindow): combat turn by turn once the combat key is pressed, and every blow told in the text area.
using SandcastleRpgMaker.Engine;
using System.Windows.Input;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 6 combat: turn by turn whenever a fight is on (the user, 2026-11-26: "it is a turn based system" - as Nuvie): combat
/// mode (B), or someone fighting or fleeing within 8 cells; otherwise the world is live. In a turn every character steps by
/// Nuvie's movement points (actor.lua advance_time / actor_update_all): its Dexterity each round against the avatar's - the
/// same Dexterity one cell a round, twice it two, half of it one round in two; a runner steps and waits like anyone. Then the world waits for the avatar: a step, a
/// verb (Attack, Use...), or Pass (Space) plays one round - the party and the foes act in it - and the world waits again,
/// "Andrew:" in the text area. Every blow in sight is told there, as Ultima 6: "Rat attacks Peter.", "Missed!", "Peter lightly
/// wounded." The words are in System Settings > Ultima 6 > Words.
/// </summary>
public partial class U6GameWindow
{
    /// <summary>What's left of the round being played, in ms; 0 or less: the world waits for the avatar's turn.</summary>
    private double _turnRunMs;
    /// <summary>A step's round: the cell it started from - the step ends at the next cell.</summary>
    private (int X, int Y)? _turnStepFrom;
    private const double RoundMs = 700, AttackRoundMs = 1100, StepRoundMs = 600;
    /// <summary>This round is an Attack turn: the avatar may strike in it (otherwise it doesn't, as Ultima 6's Command mode).</summary>
    private bool _turnIsAttack;

    /// <summary>Turn by turn: in combat mode with the HUD's screen (an Ultima 6 game).</summary>
    private bool TurnByTurn => (ProjectSession.IsUltima5 || _combatMode || FightOn) && Hud.First(HudPieceKind.GameView) is not null; // Ultima 5: always (ultima5.txt item 4)

    /// <summary>Ultima 5 out of a fight (ultima5.txt item 4): a step's or a verb's round as long as a step at Windows' walking pace
    /// (4.5 squares a second) - time passes only as you act; in a fight, Ultima 6's rounds.</summary>
    private bool U5Peaceful => ProjectSession.IsUltima5 && !_combatMode && !FightOn;
    private const double U5RoundMs = 1000 / 4.5;

    /// <summary>A fight on within 8 cells of the avatar: someone fighting (hostile, or two at each other) or fleeing - worked out once a frame.</summary>
    private bool FightOn
    {
        get
        {
            if (_fightOnFrame == _frameNumber) return _fightOn;
            _fightOnFrame = _frameNumber;
            return _fightOn = _mapCharacters.Any(mc => mc.Npc.InCombat && !IsDead(mc.Character) && mc.Character != _player && TileDistance(mc, (_playerX, _playerY)) <= 8);
        }
    }
    private bool _fightOn;
    private long _fightOnFrame = -1, _frameNumber;
    private bool _wasTurnByTurn;

    /// <summary>The game loop's question each frame: true while the world waits for the avatar's turn (nothing in it moves).</summary>
    private bool TurnFrozenFrame(double elapsedMs)
    {
        _frameNumber++;
        if (!TurnByTurn) { _turnRunMs = 0; _turnStepFrom = null; _wasTurnByTurn = false; return false; }
        if (!_wasTurnByTurn) { _wasTurnByTurn = true; if (_turnRunMs <= 0) AskTurn(); } // a fight began: the world waits for the avatar's turn
        if (_turnRunMs <= 0 && _player is not null && !_gameOver && IsIncapacitated(_player) && !IsDead(_player)) StartRound(RoundMs); // knocked out, asleep: the others go on without it, as on the Apple IIgs (issues.odt 2026-12-21)
        if (_turnRunMs <= 0)
        {
            SettleOnSquares(elapsedMs);
            UpdateScriptEffects(elapsedMs); // a hit's spark plays to its end, no key needed (the user, issues.odt 2026-12-21)
            return true;
        }
        if (_turnStepFrom is { } from && (_playerX, _playerY) != from)
        {
            _heldDirectionKeys.Clear(); _turnStepFrom = null; // one cell a step
            if (ProjectSession.IsUltima5) { _playerPixelX = CellCenterX(_playerX); _playerPixelY = CellCenterY(_playerY); SnapPlayerPosition(); } // Ultima 5: in the square's middle
        }
        _turnRunMs -= elapsedMs;
        if (_turnRunMs <= 0) EndRound();
        return false;
    }

    /// <summary>The world waiting for the avatar's turn: whoever was stopped half way between two squares goes on to the middle of its own - as
    /// on the Apple IIgs, where everyone is always on a square (two slimes side by side showed a gap; issues.odt 2026-12-21).</summary>
    private void SettleOnSquares(double elapsedMs)
    {
        double by = _tileWidth * elapsedMs / 160;
        foreach (var mc in _mapCharacters)
        {
            if (IsDead(mc.Character) || double.IsNaN(mc.PixelX) || _seats.ContainsKey(mc.Character)) continue;
            double tx = CellCenterX(mc.Placement.X), ty = CellCenterY(mc.Placement.Y), dx = tx - mc.PixelX, dy = ty - mc.PixelY;
            if (Math.Abs(dx) < 0.01 && Math.Abs(dy) < 0.01 || Math.Abs(dx) > _tileWidth || Math.Abs(dy) > _tileHeight) continue;
            mc.PixelX += Math.Clamp(dx, -by, by);
            mc.PixelY += Math.Clamp(dy, -by, by);
            PositionCharacterVisual(mc);
        }
    }

    private void StartRound(double ms, bool attack = false)
    {
        if (!TurnByTurn) return;
        if (ProjectSession.IsUltima5) U5TurnTime(); // Ultima 5: each turn is its minutes of the game's clock
        // Nuvie's movement points: each its Dexterity's worth, a step for each of the avatar's Dexterity in it (the rest kept, none hoarded).
        int avatarDex = Math.Max(1, _player is null ? 10 : Stat(_player, BuiltInStatKind.Dexterity, 10));
        foreach (var mc in _mapCharacters)
        {
            int dex = Math.Max(1, Stat(mc.Character, BuiltInStatKind.Dexterity, 10));
            mc.Npc.TurnPoints = Math.Min(mc.Npc.TurnPoints + dex, dex + avatarDex);
            mc.Npc.TurnSteps = mc.Npc.TurnPoints / avatarDex;
            mc.Npc.TurnPoints -= mc.Npc.TurnSteps * avatarDex;
        }
        _turnRunMs = ms;
        _turnIsAttack = attack;
        SoakLog($"turn: a round of {ms} ms from {_playerX},{_playerY}");
        _hudPrompt = string.Empty;
        RefreshHudText();
    }

    /// <summary>
    /// Ultima 5's time (Ultima Codex, Time in Ultima): the clock moves by the turn, not by the real time spent - a turn is the map's
    /// minutes (Maps tab: 1 in towns and dungeons, 2 outside). Minute by minute: the hour's schedules, hunger, healing as they fall.
    /// </summary>
    private void U5TurnTime()
    {
        int minutes = Math.Clamp(_map.U5MinutesPerTurn, 0, 60);
        if (InsideMap(_playerX, _playerY) && _map.RulesTile(_playerX, _playerY) is int st and >= 0) minutes += Math.Clamp(TilePropertiesOf(st).SlowMinutes, 0, 60); // slow ground: brush, forest (T5)
        for (int i = 0; i < minutes; i++)
        {
            int hourChanges = _clock.AdvanceMinutes(1);
            if (hourChanges > 0) ScheduleNpcs(_clock.Hour);
            UpdateVitals(0, hourChanges);
        }
        ShowClock();
    }

    /// <summary>The round is over: the avatar stops, and its turn is asked for.</summary>
    private void EndRound()
    {
        _turnRunMs = 0;
        _turnIsAttack = false;
        _heldDirectionKeys.Clear();
        _turnStepFrom = null;
        SoakLog($"turn: round over, the avatar at {_playerX},{_playerY}");
        if (_wasMovingLastFrame) { ApplyPoseSprite(_idlePose); _wasMovingLastFrame = false; }
        NextCommander(); // the next Command member's turn (U6GameWindow.U6CombatModes.cs)
        if (U5CombatWon() || U5CombatBegins()) return; // Ultima 5: the fight is over on its combat map / moves to one (U6GameWindow.U5Combat.cs)
        AskTurn();
    }

    private void AskTurn()
    {
        if (!TurnByTurn || _hudVerb is not null) return;
        _hudPrompt = W("TurnOf", "", _player?.Name);
        RefreshHudText();
    }

    /// <summary>A step in turn-by-turn combat: the arrow held for one cell, the round played.</summary>
    private bool TurnStep(Key[] arrows)
    {
        if (!TurnByTurn) return false;
        if (_turnRunMs > 0) return true; // the round is still being played
        if (ProjectSession.IsUltima5 && !U5SquareFree(arrows)) return true; // Ultima 5: the whole square ahead, or no step at all
        foreach (var arrow in arrows) _heldDirectionKeys.Add(arrow);
        _lastDirectionKeyPressed = arrows[^1];
        _turnStepFrom = (_playerX, _playerY);
        StartRound(U5Peaceful ? U5RoundMs : StepRoundMs);
        return true;
    }

    /// <summary>
    /// Ultima 5 walks a whole square a step (ultima5.txt): the square ahead is asked first - the avatar standing in its middle - and
    /// a blocked one is no step at all, the avatar kept in the middle of its own square (issues.odt 2026-12-03: walking along a wall
    /// slid part-way into it, then right inside it - the feet are smaller than a square). Off the map's edge goes on as before
    /// (a combat map's escape, a map that wraps).
    /// </summary>
    private bool U5SquareFree(Key[] arrows)
    {
        int dx = 0, dy = 0;
        foreach (var arrow in arrows) { var (x, y) = DirectionFor(arrow); dx += x; dy += y; }
        int tx = _playerX + dx, ty = _playerY + dy;
        _playerPixelX = CellCenterX(_playerX); _playerPixelY = CellCenterY(_playerY); SnapPlayerPosition(); // from the middle of its square
        if (!InsideMap(tx, ty) || (dx == 0 && dy == 0)) return true;
        if (SailsRefuse(dx, dy) is { } no) { U6Say(no); return false; } // a ship with sails: the wind (U6GameWindow.Wind.cs)
        if (CliffStops(_playerX, _playerY, tx, ty) is { } cliff) { U6Say(cliff); return false; } // a cliff's edge (the ground's heights)
        if (_ride is not null) return true; // a horse, a ship: their own rules (RideAllows)
        bool ok = PlayerLevitating
            ? TryFlyStep(PlayerFootprintAt(CellCenterX(tx), CellCenterY(ty)), _playerZ, _playerSize.Z, null, null, out _, out _)
            : TryStepActor(PlayerFootprintAt(CellCenterX(tx), CellCenterY(ty)), _playerZ, _playerSize.Z, out _, out _);
        if (ok) return true;
        if (CharacterInTheWay(PlayerFootprintAt(CellCenterX(tx), CellCenterY(ty)), _playerZ, _playerSize.Z, null) is { } blocker) { MoveAside(blocker, dx, dy, walker: null); return false; }
        U6Say(W("DungeonBlocked"));
        return false;
    }

    /// <summary>A verb done in turn-by-turn combat: its round is played (Attack: long enough for a blow).</summary>
    private void PassTurnIfFighting(bool attack = false)
    {
        if (TurnByTurn && _turnRunMs <= 0) StartRound(attack ? AttackRoundMs : U5Peaceful ? U5RoundMs : RoundMs, attack);
    }

    /// <summary>Pass (Space with no verb): the round goes by.</summary>
    private bool TurnPass()
    {
        if (!TurnByTurn || _turnRunMs > 0) return TurnByTurn;
        U6Say(W("Pass"));
        StartRound(RoundMs);
        return true;
    }

    // ---------- Telling the blows ----------

    /// <summary>On the screen now (a blow there is told; one far away isn't).</summary>
    private bool InView(CharacterDefinition who)
    {
        if (who == _player || who.IsInParty) return true;
        var (x, y) = PixelOf(who);
        return !double.IsNaN(x) && x >= _cameraX && x <= _cameraX + ViewportWidth && y >= _cameraY && y <= _cameraY + ViewportHeight;
    }

    private void TellAttack(CharacterDefinition attacker, CharacterDefinition defender, bool hit)
    {
        if (Hud.First(HudPieceKind.TextArea) is null || (!InView(attacker) && !InView(defender))) return;
        U6Say(W("Attacks", defender.Name, attacker.Name));
        if (!hit) U6Say(W("Missed"));
    }

    /// <summary>How badly it was hurt, as Ultima 6 tells it - by what's left of its hit points.</summary>
    private void TellWound(CharacterDefinition who, int hpLeft, string cause = "")
    {
        if (Hud.First(HudPieceKind.TextArea) is null || !InView(who)) return;
        double left = hpLeft / (double)Math.Max(1, MaxHp(who));
        string id = IsDying(who, hpLeft) ? "Killed" : hpLeft <= 0 ? "KnockedOut" : left >= 0.75 ? "Barely" : left >= 0.5 ? "Lightly" : left >= 0.25 ? "Heavily" : "Critical";
        // A blow: "Rat lightly wounded." Anything else (poison, starvation, fire, a trap...): "Andrew lightly damaged by poison."
        bool blow = cause.Length == 0 || cause.StartsWith("slain by");
        U6Say(blow ? W(id, who.Name) : W(id + "By", who.Name, cause));
    }
}
