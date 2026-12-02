// Ultima 6 engine (U6GameWindow) - Ultima 6 projects only.
using System.Windows;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 6 mode's vehicles (Object Editor > Vehicle, list item 64 - the user): a ship, a skiff, a raft, a balloon, a horse -
/// one object. Use it beside it: (with its deed, if it needs one) the party boards it - you stand where it stood, shown in its
/// Boarded look for the way you face (its Moving look while you go), the party out of sight with you. Land goes where one can
/// walk, Ocean over water only, Flight anywhere on the map. Use on yourself: you get off beside it (an Ocean one: onto land
/// next to it) and it stays there, facing the way it went. Boarded, the object is flagged (its "open" state, kept in saves)
/// and hidden; a game loaded while riding is riding again.
/// </summary>
public partial class U6GameWindow
{
    private (ObjectInstance Instance, WorldObject Obj)? _ride;

    private void BoardVehicle(ObjectInstance vehicle, WorldObject obj)
    {
        if (_player is null || _ride is not null) return;
        if (FireObjectEvent(vehicle, obj, BookTriggerConditionBased.ByUseItem)) return;
        var r = obj.Ride;
        if (r.DeedObjectId >= 0 && !PartyItems().Any(p => p.Item.Category == ReferencedItemCategory.Object && p.Item.ItemId == r.DeedObjectId))
        {
            U6Say(r.NeedDeedText);
            return;
        }
        PlaySoundAt(r.BoardSoundResourceId, vehicle);
        TeleportCommand(WhoChoice.Player, vehicle.X, vehicle.Y);
        _playerFacing = vehicle.Facing;
        StartRide(vehicle, obj);
    }

    /// <summary>Aboard: the object hidden, the party out of sight, your look its Boarded one.</summary>
    private void StartRide(ObjectInstance vehicle, WorldObject obj)
    {
        _ride = (vehicle, obj);
        vehicle.IsOpenRuntime = true;
        if (_objectVisuals.TryGetValue(vehicle, out var visual)) visual.Visibility = Visibility.Collapsed;
        foreach (var member in _followers.Keys.Where(f => f.Character.IsInParty))
        {
            StopWalking(member);
            if (VisualOf(member) is { } mv) mv.Visibility = Visibility.Collapsed;
        }
        ApplyPoseSprite(_idlePose);
    }

    /// <summary>Use on yourself while riding: off, beside it.</summary>
    private void LeaveVehicle()
    {
        if (_ride is not { } ride || _player is null) return;
        var (vehicle, obj) = ride;
        (int X, int Y)? off = null;
        foreach (var (dx, dy) in new[] { (0, 1), (1, 0), (-1, 0), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1) })
        {
            int x = _playerX + dx, y = _playerY + dy;
            if (x < 0 || y < 0 || x >= _map.Width || y >= _map.Height) continue;
            if (TileIsWater(x, y)) continue;
            if (!TryStepActor(PlayerFootprintAt(CellCenterX(x), CellCenterY(y)), _playerZ, _playerSize.Z, out _, out _, explain: false)) continue;
            off = (x, y);
            break;
        }
        if (off is not { } cell) { U6Say(obj.Ride.Kind == MovementKind.Sea ? "No land nearby." : W("NotPossible")); return; }
        // It stays where you got off, facing the way it went.
        vehicle.X = _playerX;
        vehicle.Y = _playerY;
        vehicle.Facing = Cardinal(_playerFacing);
        vehicle.IsOpenRuntime = false;
        _ride = null;
        RefreshObjectLook(vehicle);
        if (_objectVisuals.TryGetValue(vehicle, out var visual)) visual.Visibility = Visibility.Visible;
        PlaySoundAt(obj.Ride.LeaveSoundResourceId, vehicle);
        TeleportCommand(WhoChoice.Player, cell.X, cell.Y);
        foreach (var member in _followers.Keys.Where(f => f.Character.IsInParty))
        {
            Teleport(member, cell);
            if (VisualOf(member) is { } mv) mv.Visibility = Visibility.Visible;
        }
        ApplyPoseSprite(_idlePose);
    }

    /// <summary>Riding: your look - Moving while you go (if it has one), else Boarded; unset: its empty look, its own sprite.</summary>
    private SpriteEntry? RideSprite(bool moving)
    {
        if (_ride is not { } ride) return null;
        var r = ride.Obj.Ride;
        int k = RideSettings.Index(_playerFacing);
        foreach (var link in moving ? new[] { r.Moving[k], r.Mounted[k], r.Idle[k] } : new[] { r.Mounted[k], r.Idle[k] })
            if (link.IsSet && ObjectLooks.Find(_sprites, link.SpriteGroup, link.SpriteName) is { } s) return s;
        return ObjectLooks.Find(_sprites, ride.Obj.SpriteGroup, ride.Obj.SpriteName);
    }

    /// <summary>Riding: may it go onto cell X, Y? Ocean: water only; Flight: anywhere on the map; Land: null - walking's own rules.</summary>
    private bool? RideAllows(int x, int y)
    {
        if (_ride is not { } ride) return null;
        return ride.Obj.Ride.Kind switch
        {
            MovementKind.Sea => TileIsWater(x, y) && !_mapCharacters.Any(m => m.Placement.X == x && m.Placement.Y == y && !IsDead(m.Character) && !m.Character.IsInParty),
            MovementKind.Air => true,
            _ => null
        };
    }

    private bool TileIsWater(int x, int y)
    {
        int tile = _map.Layers[0].GetTile(x, y, _map.Width);
        return tile >= 0 && TilePropertiesOf(tile).IsWater;
    }

    /// <summary>A game loaded while riding: riding again (the vehicle flagged boarded - brought to where you are).</summary>
    private void ResumeRide()
    {
        _ride = null;
        foreach (var o in _map.Objects.Where(o => o.ContainerInstanceId < 0 && o.IsOpenRuntime == true))
            if (DefinitionOf(o) is { Type: ObjectType.Vehicle } def)
            {
                o.X = _playerX;
                o.Y = _playerY;
                StartRide(o, def);
                break;
            }
    }
}
