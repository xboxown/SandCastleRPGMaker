namespace SandcastleRpgMaker.Engine;

/// <summary>
/// Ultima 6 / 5: things stand on whole squares - a placed thing's nudge (Map Editor, 8 pixels at a time) is left out of the game on Windows and on
/// the Apple IIgs. But a thing lying on another (a deed on a table) keeps lying on it: both nudged half a square towards each other, each losing
/// its nudge by itself put the deed on the wall beside the table (the user, issues.odt 2026-12-21). It goes where it lies on the other one.
/// </summary>
public static class U6Squares
{
    /// <summary>The squares of the things that lie on another one, by thing (ObjectInstance or PlacedItemInstance): only those that change.</summary>
    public static Dictionary<object, (int X, int Y)> OnTheirSupport(MapData map, Func<int, WorldObject?> objectOf, int unitsPerSquare = 2)
    {
        var moved = new Dictionary<object, (int, int)>(ReferenceEqualityComparer.Instance);
        int u = Math.Max(1, unitsPerSquare);
        var supports = map.Objects.Where(o => o.ContainerInstanceId < 0 && objectOf(o.ObjectId) is { AllowCellElevation: true }).ToList();
        if (supports.Count == 0) return moved;
        void Settle(object thing, int x, int y, int offsetX, int offsetY, int z)
        {
            if (z <= 0 || offsetX == 0 && offsetY == 0 && supports.All(s => s.OffsetX == 0 && s.OffsetY == 0)) return;
            int ux = x * u + offsetX, uy = y * u + offsetY; // where it really lies, in 8-pixel units
            foreach (var s in supports)
            {
                if (ReferenceEquals(s, thing) || MapFloors.FloorOfLift(s.Z) != MapFloors.FloorOfLift(z) || s.Z >= z || objectOf(s.ObjectId) is not { } def) continue;
                int sx = s.X * u + s.OffsetX, sy = s.Y * u + s.OffsetY; // the support's own square, and what its size covers up and left of it
                int dx = ux - sx, dy = uy - sy;
                if (dx > u - 1 || dy > u - 1 || dx <= -Math.Max(u, def.SizeX) || dy <= -Math.Max(u, def.SizeY)) continue;
                var at = (s.X + (int)Math.Round(dx / (double)u, MidpointRounding.AwayFromZero), s.Y + (int)Math.Round(dy / (double)u, MidpointRounding.AwayFromZero));
                if (at != (x, y)) moved[thing] = at;
                return;
            }
        }
        foreach (var o in map.Objects.Where(o => o.ContainerInstanceId < 0 && !o.HangsOnWall)) Settle(o, o.X, o.Y, o.OffsetX, o.OffsetY, o.Z);
        foreach (var i in map.Items.Where(i => !i.HangsOnWall)) Settle(i, i.X, i.Y, i.OffsetX, i.OffsetY, i.Z);
        return moved;
    }
}
