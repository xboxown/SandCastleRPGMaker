using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 6 walks a whole square a step (the user, issues.odt 2026-12-21: the Apple IIgs is the reference for the mechanics - its main.s
/// TryMove): the square ahead is asked first, the avatar in the middle of its own; free - the step goes on to its middle even if the key is
/// let go; taken - no step at all. Before, Windows slid part of the way in and could stand between two squares (and see round a forest's
/// edge, or shoot along no row). The walking itself, its pace and what happens on the squares are StepPlayerContinuous's, as before.
/// </summary>
public partial class U6GameWindow
{
    private double _u6StepLeft;     // pixels to the middle of the next square (0: not walking)
    /// <summary>Seconds before the next step (b1055 - the user, 2026-12-24: step by step as Ultima 6 / Savage Empire, not sliding; in
    /// combat a slower beat, turn by turn, the key held or not).</summary>
    private double _u6StepWait;
    private int _u6StepDx, _u6StepDy;
    private bool U6WholeSquares => ProjectSession.IsUltima6 && !ProjectSession.IsUltima5; // (Ultima 5: its turns' own - U5SquareFree)

    private void U6StartStep(int dx, int dy, double seconds)
    {
        if (dx == 0 && dy == 0) return;
        if (PlayerSeated) { StandUp(_player!); return; }
        int tx = _playerX + dx, ty = _playerY + dy;
        _playerPixelX = CellCenterX(_playerX);
        _playerPixelY = CellCenterY(_playerY);
        SnapPlayerPosition();
        if (InsideMap(tx, ty) && _ride is null && !PlayerLevitating
            && !TryStepActor(PlayerFootprintAt(CellCenterX(tx), CellCenterY(ty)), _playerZ, _playerSize.Z, out _, out string why))
        {
            var facing = (dx, dy) switch { (-1, 0) => SpriteDirection.West, (1, 0) => SpriteDirection.East, (0, -1) => SpriteDirection.North, _ => SpriteDirection.South };
            if (facing != _playerFacing || _currentAppliedPose != _idlePose) { _playerFacing = facing; ApplyPoseSprite(_idlePose); } // it only turns
            StatusText.Text = why; // (Game Test's status bar)
            if (CharacterInTheWay(PlayerFootprintAt(CellCenterX(tx), CellCenterY(ty)), _playerZ, _playerSize.Z, null) is { } blocker) MoveAside(blocker, dx, dy, walker: null);
            return;
        }
        (_u6StepDx, _u6StepDy) = (dx, dy);
        _u6StepLeft = dx != 0 ? _tileWidth : _tileHeight;
        // The whole square at once (no sliding), then the beat before the next: a step's time - twice that in combat (turn by turn).
        double stepTime = 1.0 / Math.Max(0.5, PlayerTilesPerSecond);
        _u6StepWait = TurnByTurn ? stepTime * 2 : stepTime;
        U6StepOn(stepTime);
    }

    private void U6StepOn(double seconds)
    {
        double wasX = _playerPixelX, wasY = _playerPixelY;
        var map = _map;
        StepPlayerContinuous(_u6StepDx, _u6StepDy, seconds);
        if (!ReferenceEquals(map, _map)) { _u6StepLeft = 0; return; } // an event took the avatar to another map
        double moved = Math.Abs(_playerPixelX - wasX) + Math.Abs(_playerPixelY - wasY);
        if (moved <= 0.0001 || moved > Math.Max(_tileWidth, _tileHeight) && !Wraps) // stopped on the way (someone stepped in, an edge) - or moved elsewhere by an event
        {
            _u6StepLeft = 0;
        }
        else if (moved > Math.Max(_tileWidth, _tileHeight)) moved = PlayerTilesPerSecond * _tileWidth * seconds; // over the seam of a map that wraps around
        if (_u6StepLeft > 0 && (_u6StepLeft -= moved) > 0.01) return;
        double over = -_u6StepLeft;
        _u6StepLeft = 0;
        _playerPixelX = CellCenterX(_playerX);
        _playerPixelY = CellCenterY(_playerY);
        SnapPlayerPosition();
        UpdateCamera(); // (the view on whole squares again)
        // (The key still held: the next step after the beat - _u6StepWait, the frame loop.)
    }

    /// <summary>Things stand in the middle of their squares, as on the Apple IIgs, whose map has only squares: a placed thing's nudge
    /// (Map Editor) is left out of the game. A nudged cannon stood half on the next square, blocked it, and shot from between two.
    /// (The game's own copy of the map: the project keeps its nudges.)</summary>
    private static void U6OnWholeSquares(MapData map)
    {
        if (!ProjectSession.IsUltima6) return;
        var objects = ProjectSession.ObjectsProvider?.Invoke()?.Objects;
        foreach (var (thing, at) in U6Squares.OnTheirSupport(map, id => objects?.FirstOrDefault(d => d.Id == id))) // a deed on a table stays on it
            if (thing is ObjectInstance ob) (ob.X, ob.Y) = at;
            else if (thing is PlacedItemInstance it) (it.X, it.Y) = at;
        foreach (var o in map.Objects.Where(o => o.ContainerInstanceId < 0 && !o.HangsOnWall)) (o.OffsetX, o.OffsetY) = (0, 0);
        foreach (var i in map.Items.Where(i => !i.HangsOnWall)) (i.OffsetX, i.OffsetY) = (0, 0);
    }

    /// <summary>On a map (the game starting, Change Map): its events' Always pages run once, as on the Apple IIgs (events.s ArriveEvents).</summary>
    private void U6ArriveEvents()
    {
        foreach (var gameEvent in _map.Events.Where(ev => ev.EventPages.Any(p => p.Conditions.TriggerConditionBased == BookTriggerConditionBased.Always && p.Commands.Count > 0)).ToList())
            TryFireEventPages(gameEvent, gameEvent.EventPages, BookTriggerConditionBased.Always, selfBookId: -1, $"\"{gameEvent.Name}\" fired (Always)");
    }

    /// <summary>The Game View's whole squares (null: no HUD Game View, a 3D dungeon).</summary>
    private (int Columns, int Rows)? U6ViewCells => Hud.First(HudPieceKind.GameView) is null || InDungeon3D ? null
        : (Math.Max(1, (int)(ViewportWidth / _tileWidth)), Math.Max(1, (int)(ViewportHeight / _tileHeight)));
}
