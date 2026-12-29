using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Hearing (Character Editor > Health > It hears its enemies; the user, 2026-12-21): besides who it sees, a character notices an enemy it
/// hears - one that walked or fought in the last 2 seconds, within its hearing (tiles of 8px, the larger axis, as a trap's sight), nothing in
/// between that stops sound: what blocks sight does, unless "Sound can pass through" is ticked. Someone standing still is silent; the
/// invisible are heard. Noticed, it is fought as one seen: followed round the walls till one is dead.
/// </summary>
public partial class U6GameWindow
{
    private const double NoiseMs = 2000;
    private readonly Dictionary<CharacterDefinition, (double X, double Y, double Ms)> _noise = new(ReferenceEqualityComparer.Instance);

    /// <summary>Each frame (UpdateCombat): who moved or fights is making noise.</summary>
    private void UpdateNoise(double elapsedMs)
    {
        if (!AllLivingCharacters().Any(c => c.CanHear)) return;
        foreach (var who in AllLivingCharacters())
        {
            var (x, y) = PixelOf(who);
            if (double.IsNaN(x)) continue;
            bool known = _noise.TryGetValue(who, out var was);
            bool loud = known && (Math.Abs(was.X - x) + Math.Abs(was.Y - y) > 0.01 || TargetOf(who) is not null);
            _noise[who] = (x, y, loud ? NoiseMs : Math.Max(0, was.Ms - elapsedMs));
        }
    }

    private bool Hears(CharacterDefinition me, CharacterDefinition other)
    {
        if (!me.CanHear || !_noise.TryGetValue(other, out var noise) || noise.Ms <= 0 || !SameFloor(me, other)) return false;
        // Worn weapons and armour clank (Object Editor > Noise, b1095): heard that many tiles further off.
        int clank = EquippedItems(other).Sum(i => i.Category == ReferencedItemCategory.Object && ObjectDef(i.ItemId) is { } d ? Math.Max(0, d.NoiseTiles) : 0);
        if (TilesBetween(me, other) > Math.Max(1, me.HearingTiles) + clank) return false;
        var (mx, my) = CellOf(me);
        var (ox, oy) = CellOf(other);
        if (CellsApart((mx, my), (ox, oy)) == Math.Max(Math.Abs(mx - ox), Math.Abs(my - oy))) return SightLineClear(ox, oy, mx, my, sound: true); // square by square, as on the Apple IIgs
        var (px, py) = PixelOf(me);
        var (qx, qy) = PixelOf(other);
        (qx, qy) = NearestImage(px, py, qx, qy); // over the seam of a map that wraps around
        return HasLineOfSight(px, py, LiftOf(me), qx, qy, sound: true);
    }

    private bool LetsSoundThrough(object entity) => entity switch
    {
        ObjectInstance o => DefinitionOf(o)?.SoundPasses == true,
        PlacedItemInstance { Category: ReferencedItemCategory.Container } c => ContainerDef(c.ItemId)?.SoundPasses == true,
        PlacedItemInstance { Category: ReferencedItemCategory.Book } b => BookDef(b.ItemId)?.SoundPasses == true,
        _ => false
    };
}
