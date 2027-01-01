// Ultima 6 engine (U6GameWindow): the Character Kit's creatures (b1153).
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Character Kit in the Ultima 6 engine (b1153 - the user's plan, issues.odt 2026-12-29): a kit leader's body that follows its
/// trail, as the Snake game - each segment steps into the cell the one ahead of it left, and shows the picture its neighbours ask for
/// (straight, corner, the tail joining back). The segments are solid bodies belonging to the leader (CharacterBodies), so they block
/// everyone and a blow to any of them is a blow to the leader (the Silver Serpent's one 200 HP pool); the leader's own path counts its
/// body as walls (never back into its neck, never across itself), so to reach someone beside its tail it circles round in a wide arc,
/// and its head comes beside its target before it bites. The leader destroyed: the body goes with it.
/// </summary>
public partial class U6GameWindow
{
    private sealed class CreatureBody
    {
        public required MapCharacter Leader;
        public (int X, int Y) Head;
        public int Length; // how long it is now (grows to it as it moves; Grow / Shorten commands change it)
        public readonly List<(int X, int Y)> Cells = new();
        public readonly List<Image> Images = new();
        public Image? HeadImage;
        public double StrikeMs;
    }

    private readonly List<CreatureBody> _creatureBodies = new();

    /// <summary>Each kit leader on the map: its body laid out behind it (the way it faces), its pictures put on the map.</summary>
    private void BuildCreatureBodies()
    {
        foreach (var kb in _creatureBodies) { foreach (var im in kb.Images) GameCanvas.Children.Remove(im); if (kb.HeadImage is not null) GameCanvas.Children.Remove(kb.HeadImage); if (kb.Leader.Visual is not null) kb.Leader.Visual.Opacity = 1; }
        _creatureBodies.Clear();
        foreach (var mc in _mapCharacters)
        {
            var kit = mc.Character.Kit;
            if (kit is null || !kit.Enabled || IsDead(mc.Character)) continue;
            var kb = new CreatureBody { Leader = mc, Head = CellOf(mc.Character) };
            var (bx, by) = mc.Facing switch { SpriteDirection.North => (0, 1), SpriteDirection.East => (-1, 0), SpriteDirection.West => (1, 0), _ => (0, -1) }; // behind it
            kb.Cells.AddRange(LayTrail(mc, kb.Head, (bx, by), kit.TrailLength)); // (free squares only, curling round - the rest grows as it moves)
            kb.Length = kit.TrailLength;
            for (int i = 0; i < kb.Cells.Count; i++) { var im = new Image { Width = _tileWidth, Height = _tileHeight, IsHitTestVisible = false }; RenderOptions.SetBitmapScalingMode(im, BitmapScalingMode.NearestNeighbor); kb.Images.Add(im); GameCanvas.Children.Add(im); }
            if (HasTrailHead(kit))
            {
                kb.HeadImage = new Image { Width = _tileWidth, Height = _tileHeight, IsHitTestVisible = false };
                RenderOptions.SetBitmapScalingMode(kb.HeadImage, BitmapScalingMode.NearestNeighbor);
                GameCanvas.Children.Add(kb.HeadImage);
                if (mc.Visual is not null) mc.Visual.Opacity = 0; // (the head picture shows instead - the character stays, clickable)
            }
            _creatureBodies.Add(kb);
            KitFire(mc.Character, KitTrigger.Create);
            DrawCreature(kb);
        }
    }

    private static bool HasTrailHead(CharacterKitSettings kit) => kit.TrailLooks.HeadNorth.SpriteName.Length > 0 || kit.TrailLooks.HeadEast.SpriteName.Length > 0;

    /// <summary>Each frame: a leader that reached another cell pulls its body along; the pictures follow; a dead leader's body goes.</summary>
    private void UpdateCreatureBodies(double elapsedMs)
    {
        if (_creatureBodies.Count == 0) return;
        foreach (var kb in _creatureBodies.ToList())
        {
            var kit = kb.Leader.Character.Kit;
            KitEveryTurn(kb, elapsedMs);
            if (IsDead(kb.Leader.Character) || !_mapCharacters.Contains(kb.Leader) || (GetHp(kb.Leader.Character) ?? 1) <= 0) // (slain: 0 hit points - knocked out first, as Ultima 6 tells it)
            {
                if (kit.LeaderDeathEndsAll || !_mapCharacters.Contains(kb.Leader))
                {
                    foreach (var im in kb.Images) GameCanvas.Children.Remove(im);
                    if (kb.HeadImage is not null) GameCanvas.Children.Remove(kb.HeadImage);
                    if (kb.Leader.Visual is not null) kb.Leader.Visual.Opacity = 1;
                    _creatureBodies.Remove(kb);
                }
                continue;
            }
            var now = CellOf(kb.Leader.Character);
            if (now != kb.Head)
            {
                kb.Cells.Insert(0, kb.Head);
                while (kb.Images.Count < Math.Min(kb.Length, kb.Cells.Count)) { var im = new Image { Width = _tileWidth, Height = _tileHeight, IsHitTestVisible = false }; RenderOptions.SetBitmapScalingMode(im, BitmapScalingMode.NearestNeighbor); GameCanvas.Children.Add(im); kb.Images.Add(im); } // (grown: laid shorter, or Grow Part)
                while (kb.Cells.Count > kb.Length) kb.Cells.RemoveAt(kb.Cells.Count - 1);
                while (kb.Images.Count > kb.Cells.Count) { GameCanvas.Children.Remove(kb.Images[^1]); kb.Images.RemoveAt(kb.Images.Count - 1); }
                kb.Head = now;
            }
            if (kb.StrikeMs > 0) kb.StrikeMs -= elapsedMs;
            DrawCreature(kb);
        }
    }

    /// <summary>A kit leader strikes: its bite picture a moment (Ultima 6 has no attack pose of its own).</summary>
    private void CreatureStruck(MapCharacter leader)
    {
        KitFire(leader.Character, KitTrigger.OnStrikes);
        foreach (var kb in _creatureBodies) if (kb.Leader == leader) kb.StrikeMs = 450;
    }

    private void DrawCreature(CreatureBody kb)
    {
        var L = kb.Leader.Character.Kit.TrailLooks;
        if (kb.HeadImage is not null)
        {
            // the head faces AWAY from its neck (issues.odt 2026-12-31: facing its target while its neck came from the side, the head didn't
            // join the body) - so its picture always meets the segment behind it; no neck yet: its own facing.
            var face = kb.Leader.Facing;
            if (kb.Cells.Count > 0)
            {
                var (hx, hy) = CellOf(kb.Leader.Character); var (nx, ny) = kb.Cells[0];
                if (hx != nx || hy != ny) face = Math.Abs(hx - nx) >= Math.Abs(hy - ny) ? (hx > nx ? SpriteDirection.East : SpriteDirection.West) : (hy > ny ? SpriteDirection.South : SpriteDirection.North);
            }
            var link = kb.StrikeMs > 0
                ? face switch { SpriteDirection.North => L.AttackNorth, SpriteDirection.East => L.AttackEast, SpriteDirection.West => L.AttackWest, _ => L.AttackSouth }
                : face switch { SpriteDirection.North => L.HeadNorth, SpriteDirection.East => L.HeadEast, SpriteDirection.West => L.HeadWest, _ => L.HeadSouth };
            if (link.SpriteName.Length == 0) link = face switch { SpriteDirection.North => L.HeadNorth, SpriteDirection.East => L.HeadEast, SpriteDirection.West => L.HeadWest, _ => L.HeadSouth };
            kb.HeadImage.Source = CreaturePicture(link);
            Canvas.SetLeft(kb.HeadImage, kb.Leader.PixelX - _tileWidth / 2.0);
            Canvas.SetTop(kb.HeadImage, kb.Leader.PixelY + _tileHeight / 2.0 - _tileHeight);
            Panel.SetZIndex(kb.HeadImage, ComputeDepthZIndex(kb.Leader.PixelX / _tileWidth, kb.Leader.PixelY / _tileHeight, 0) + 1);
        }
        for (int i = 0; i < kb.Images.Count; i++)
        {
            var im = kb.Images[i];
            if (i >= kb.Cells.Count) { im.Visibility = System.Windows.Visibility.Collapsed; continue; }
            im.Visibility = System.Windows.Visibility.Visible;
            var c = kb.Cells[i];
            var prev = i == 0 ? kb.Head : kb.Cells[i - 1];
            (int X, int Y)? next = i + 1 < kb.Cells.Count ? kb.Cells[i + 1] : null;
            char toPrev = Side(c, prev);
            SpriteLink link;
            if (next is null) link = toPrev switch { 'N' => L.TailNorth, 'E' => L.TailEast, 'W' => L.TailWest, _ => L.TailSouth }; // the tail, joining back
            else
            {
                char toNext = Side(c, next.Value);
                string pair = string.Concat(new[] { toPrev, toNext }.OrderBy(s => "NSEW".IndexOf(s)));
                link = pair switch
                {
                    "NS" => L.StraightVertical, "EW" => L.StraightHorizontal,
                    "NE" => L.CornerNorthEast, "NW" => L.CornerNorthWest, "SE" => L.CornerSouthEast, "SW" => L.CornerSouthWest,
                    _ => L.StraightVertical
                };
            }
            im.Source = CreaturePicture(link);
            Canvas.SetLeft(im, c.X * _tileWidth);
            Canvas.SetTop(im, c.Y * _tileHeight);
            Panel.SetZIndex(im, ComputeDepthZIndex(c.X + 0.5, c.Y + 0.5, 0));
        }
    }

    // which side of cell a the cell b is (N, S, E, W - a map that wraps: the near way)
    private static char Side((int X, int Y) a, (int X, int Y) b)
    {
        int dx = b.X - a.X, dy = b.Y - a.Y;
        if (Math.Abs(dx) >= Math.Abs(dy)) return dx > 0 ? (Math.Abs(dx) > 1 ? 'W' : 'E') : (Math.Abs(dx) > 1 ? 'E' : 'W');
        return dy > 0 ? (Math.Abs(dy) > 1 ? 'N' : 'S') : (Math.Abs(dy) > 1 ? 'S' : 'N');
    }

    private readonly Dictionary<string, ImageSource?> _creaturePictures = new();
    private ImageSource? CreaturePicture(SpriteLink link)
    {
        string key = link.SpriteGroup + "/" + link.SpriteName;
        if (_creaturePictures.TryGetValue(key, out var pic)) return pic;
        var sprite = _sprites.Groups.FirstOrDefault(g => g.Name == link.SpriteGroup)?.Sprites.FirstOrDefault(s => s.Name == link.SpriteName)
                     ?? _sprites.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == link.SpriteName);
        pic = sprite is null ? null : FirstFrameOf(sprite);
        _creaturePictures[key] = pic;
        return pic;
    }

    /// <summary>Every kit body's segments as solid bodies belonging to their leader: they block everyone, and a blow to one reaches
    /// the leader (its owner).</summary>
    private IEnumerable<Body> CreatureSegmentBodies()
    {
        foreach (var kb in _creatureBodies)
        {
            if (!kb.Leader.Character.Kit.PartsBlock || IsDead(kb.Leader.Character)) continue;
            int ux = Math.Max(1, _tileWidth / SpriteSizing.BaseUnit), uy = Math.Max(1, _tileHeight / SpriteSizing.BaseUnit);
            foreach (var c in kb.Cells) yield return new Body(kb.Leader.Placement, c.X * ux, c.Y * uy, ux, uy, kb.Leader.Lift, kb.Leader.Size.Z, Solid: true, Elevates: false, Stackable: false);
        }
    }

    /// <summary>The leader's own path: its body is a wall (never back into its neck, never across itself) - only the tail's cell,
    /// which moves on as it steps, is free.</summary>
    private bool CreatureOwnBodyBlocks(MapCharacter walker, (int X, int Y) cell)
    {
        foreach (var kb in _creatureBodies)
            if (kb.Leader == walker && kb.Leader.Character.Kit.NoReverse)
            {
                for (int i = 0; i < kb.Cells.Count - 1; i++) if (kb.Cells[i] == cell) return true;
                return false;
            }
        return false;
    }

    /// <summary>The trail laid square by square like the Snake game (issues 2026-12-31): each segment on a free square (one it could stand on:
    /// no wall, tree, solid thing, other character or its own body) beside the one before - straight behind first, else turning, backing up
    /// from dead ends; not enough room: as many as fit (it grows the rest as it moves).</summary>
    private List<(int X, int Y)> LayTrail(MapCharacter mc, (int X, int Y) head, (int X, int Y) behind, int length)
    {
        var world = WorldBodiesForPathing(mc);
        var best = new List<(int X, int Y)>();
        var path = new List<(int X, int Y)>();
        var used = new HashSet<(int X, int Y)> { head };
        int tries = 0;
        bool Free((int X, int Y) c) => InsideMap(c.X, c.Y) && !used.Contains(c)
            && !_mapCharacters.Any(o => o != mc && !IsDead(o.Character) && CellOf(o.Character) == c)
            && CanStandAt(mc, c, mc.Lift, world, out _);
        void Go((int X, int Y) from, (int X, int Y) dir)
        {
            if (path.Count > best.Count) best = path.ToList();
            if (path.Count >= length || ++tries > 4000) return;
            foreach (var d in new[] { dir, (dir.Y, -dir.X), (-dir.Y, dir.X) }) // straight on, then either side (never back into itself)
            {
                var c = (from.X + d.Item1, from.Y + d.Item2);
                if (!Free(c)) continue;
                used.Add(c); path.Add(c);
                Go(c, d);
                if (best.Count >= length) return;
                path.RemoveAt(path.Count - 1); used.Remove(c);
            }
        }
        Go(head, behind);
        if (best.Count < length) { var first = best.Count; foreach (var d in new[] { (0, 1), (1, 0), (-1, 0), (0, -1) }) { if (best.Count >= length) break; path.Clear(); used.Clear(); used.Add(head); tries = 0; var keep = best; best = new(); Go(head, d); if (best.Count <= keep.Count) best = keep; } }
        return best;
    }

    // ---------------- its event pages (b1154) ----------------

    private int _kitFiring; // (an event page's commands hurting it again: no endless chain)

    /// <summary>Runs the creature's event pages for this trigger (as the creature - its commands' "self").</summary>
    private void KitFire(CharacterDefinition who, KitTrigger trigger, Ailment ailment = Ailment.None, int part = -1)
    {
        var kit = who.Kit;
        if (kit is null || !kit.Enabled || kit.Events.Count == 0 || _kitFiring > 4) return;
        var mc = _mapCharacters.FirstOrDefault(m => m.Character == who);
        if (mc is null) return;
        foreach (var page in kit.Events.Where(p => p.Trigger == trigger && (p.Part == -1 || p.Part == part) && (p.Ailment == Ailment.None || p.Ailment == ailment)).ToList())
        {
            if (page.Commands.Count == 0) continue;
            _kitFiring++;
            try { SoakLog($"kit: {who.Name} {trigger}{(ailment != Ailment.None ? " " + ailment : "")}"); RunCommandsAs(mc, page.Commands, byStepping: false); }
            finally { _kitFiring--; }
        }
    }

    private readonly Dictionary<CreatureBody, (double Ms, int Turns, bool Sees)> _kitClock = new();

    /// <summary>Each Turn (every second of play, or Value turns), and On Sees / Loses Target (the player within Value cells, in sight).</summary>
    private void KitEveryTurn(CreatureBody kb, double elapsedMs)
    {
        var who = kb.Leader.Character;
        if (who.Kit.Events.Count == 0 || IsDead(who)) return;
        var c = _kitClock.GetValueOrDefault(kb);
        c.Ms += elapsedMs;
        while (c.Ms >= 1000)
        {
            c.Ms -= 1000; c.Turns++;
            foreach (var page in who.Kit.Events.Where(p => p.Trigger == KitTrigger.EachTurn))
                if (page.Value <= 1 || c.Turns % page.Value == 0) { var mc = kb.Leader; _kitFiring++; try { RunCommandsAs(mc, page.Commands, byStepping: false); } finally { _kitFiring--; } }
        }
        int range = who.Kit.Events.FirstOrDefault(p => p.Trigger is KitTrigger.OnSeesTarget or KitTrigger.OnLosesTarget)?.Value ?? 0;
        if (range > 0)
        {
            var (px, py) = CellOf(_player); var (hx, hy) = CellOf(who);
            bool sees = CellsApart((px, py), (hx, hy)) <= range && SquareSeen(hx, hy);
            if (sees != c.Sees) { c.Sees = sees; _kitClock[kb] = c; KitFire(who, sees ? KitTrigger.OnSeesTarget : KitTrigger.OnLosesTarget); }
        }
        _kitClock[kb] = c;
    }

    /// <summary>Its hit points changed (Damage, healing): On Hit, On Health Below, On Healed.</summary>
    private void KitHpChanged(CharacterDefinition who, int before, int after)
    {
        if (who.Kit is not { Enabled: true } kit || kit.Events.Count == 0) return;
        if (after < before)
        {
            KitFire(who, KitTrigger.OnHit);
            int max = Math.Max(1, MaxHp(who));
            foreach (var page in kit.Events.Where(p => p.Trigger == KitTrigger.OnHealthBelow).ToList())
                if (before * 100 / max >= page.Value && after * 100 / max < page.Value && page.Commands.Count > 0) { _kitFiring++; try { RunCommandsAs(_mapCharacters.First(m => m.Character == who), page.Commands, false); } finally { _kitFiring--; } }
        }
        else if (after > before) KitFire(who, KitTrigger.OnHealed);
    }

    /// <summary>A Character Kit leader whose parts combine (the user: head 20 HP + tail 40 + feet 30 + body 10 = one 100 HP monster): what its
    /// parts add to this stat - the trail's character once, each glued part's character (unless that part keeps its own).</summary>
    private int CreaturePartsAdd(CharacterDefinition leader, int statId)
    {
        var kit = leader.Kit;
        if (kit is null || !kit.Enabled) return 0;
        int Of(int id) => id >= 0 && id != leader.Id && _characters?.Characters.FirstOrDefault(c => c.Id == id) is { } c && c.StatValues.TryGetValue(statId, out var t) && int.TryParse(t, out int v) ? v : 0;
        int sum = 0;
        if (kit.StatRule == KitStatRule.Combined && kit.TrailLength > 0) sum += Of(kit.TrailCharacterId);
        foreach (var p in kit.PartKinds)
            if ((p.StatRule == KitStatRule.AsCreature ? kit.StatRule : p.StatRule) == KitStatRule.Combined) sum += Of(p.CharacterId);
        return sum;
    }

    /// <summary>The cells of a creature's body (its leader given; none for anyone else).</summary>
    private IEnumerable<(int X, int Y)> CreatureCellsOf(CharacterDefinition leader)
    {
        foreach (var kb in _creatureBodies) if (kb.Leader.Character == leader && leader.Kit.PartsCanBeHit) return kb.Cells;
        return Array.Empty<(int X, int Y)>();
    }

    /// <summary>A kit leader's segment at this cell: its leader (a blow there is a blow to it).</summary>
    private MapCharacter? CreatureLeaderAt(int x, int y)
    {
        foreach (var kb in _creatureBodies)
            if (kb.Leader.Character.Kit.PartsCanBeHit && !IsDead(kb.Leader.Character) && kb.Cells.Contains((x, y))) return kb.Leader;
        return null;
    }
}
