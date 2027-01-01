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
public partial class U8GameWindow
{
    private sealed class CreatureBody
    {
        public required MapCharacter Leader;
        public (int X, int Y) Head;
        public int Length; // how long it is now (grows to it as it moves; Grow / Shorten commands change it)
        public readonly List<(int X, int Y)> Cells = new();
        public readonly List<Image> Images = new();
        /// <summary>Its glued parts on the map (each a character of its own: wings, pods, tentacles) and their kinds.</summary>
        public readonly List<(MapCharacter Mc, KitPartKind Kind)> Parts = new();
        public SpriteDirection LaidFacing;
        public double GrowMs;
        public Image? HeadImage;
        public double StrikeMs;
    }

    private readonly List<CreatureBody> _creatureBodies = new();

    /// <summary>Each kit leader on the map: its body laid out behind it (the way it faces), its pictures put on the map.</summary>
    private void BuildCreatureBodies()
    {
        foreach (var kb in _creatureBodies) { foreach (var im in kb.Images) GameCanvas.Children.Remove(im); if (kb.HeadImage is not null) GameCanvas.Children.Remove(kb.HeadImage); if (kb.Leader.Visual is not null) kb.Leader.Visual.Opacity = 1; }
        _creatureBodies.Clear();
        foreach (var mc in _mapCharacters.ToList()) BuildCreatureBodyFor(mc); // (its parts join the list as it goes)
    }

    /// <summary>One kit creature glued together on the map - at the start, or placed in play (Place Character: it comes with its body and parts - b1161).</summary>
    private void BuildCreatureBodyFor(MapCharacter mc)
    {
        if (_creatureBodies.Any(b => b.Leader == mc) || _kitPartOf.ContainsKey(mc.Character)) return;
        var kit = mc.Character.Kit;
        if (kit is null || !kit.Enabled || IsDead(mc.Character)) return;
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
        kb.LaidFacing = mc.Facing;
        foreach (var kind in kit.PartKinds.Where(p => p.Movement != KitPartMovement.FollowsTrail)) AddKitPart(kb, kind, null);
        if (HitsStat() is { } hitsStat && CreaturePartsAdd(mc.Character, hitsStat.Id) is int more and > 0 && GetHp(mc.Character) is int hpNow && hpNow > 0 && !_kitStartedWhole.Contains(mc.Character))
        { mc.Character.StatValues[hitsStat.Id] = (hpNow + more).ToString(); _kitStartedWhole.Add(mc.Character); } // Combined: it starts with every part's hit points (head 20 + tail 40... = one monster)
        KitFire(mc.Character, KitTrigger.Create);
        DrawCreature(kb);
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
                    foreach (var (pm, _) in kb.Parts.ToList()) { KitFire(pm.Character, KitTrigger.OnLeaderDestroyed); if (!IsDead(pm.Character)) Die(pm.Character, "its leader's death"); }
                    kb.Parts.Clear();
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
                // More than one square since last time (a fast step, a turn): the squares between filled in too, so the neck never leaves a gap (issues.odt 2026-12-31)
                var at = kb.Head;
                while (Math.Abs(now.X - at.X) + Math.Abs(now.Y - at.Y) > 1 && Math.Abs(now.X - at.X) + Math.Abs(now.Y - at.Y) < 8)
                {
                    kb.Cells.Insert(0, at);
                    at = at.X != now.X ? (at.X + Math.Sign(now.X - at.X), at.Y) : (at.X, at.Y + Math.Sign(now.Y - at.Y));
                }
                kb.Cells.Insert(0, at);
                while (kb.Images.Count < Math.Min(kb.Length, kb.Cells.Count)) { var im = new Image { Width = _tileWidth, Height = _tileHeight, IsHitTestVisible = false }; RenderOptions.SetBitmapScalingMode(im, BitmapScalingMode.NearestNeighbor); im.Effect = kb.Images.Count > 0 ? kb.Images[0].Effect : kb.HeadImage?.Effect; GameCanvas.Children.Add(im); kb.Images.Add(im); } // (grown: laid shorter, or Grow Part - tinted as the rest)
                while (kb.Cells.Count > kb.Length) kb.Cells.RemoveAt(kb.Cells.Count - 1);
                while (kb.Images.Count > kb.Cells.Count) { GameCanvas.Children.Remove(kb.Images[^1]); kb.Images.RemoveAt(kb.Images.Count - 1); }
                kb.Head = now;
            }
            UpdateKitParts(kb, elapsedMs);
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
            if (kb.Leader.Visual is { } plain && plain.Opacity != 0) plain.Opacity = 0; // the leader's own picture stays hidden (a strike or a pose rebuilds it: it stood off-centre, a second head poking out - issues.odt 2026-12-31)
            var (hcx, hcy) = CellOf(kb.Leader.Character); // (on its square, as the body is - not half way along a step, a square away from its neck)
            U8ProjectionCanvas.SetPlacement(kb.HeadImage, U8Placement.Character);
            Canvas.SetLeft(kb.HeadImage, hcx * _tileWidth);
            Canvas.SetTop(kb.HeadImage, hcy * _tileHeight);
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
            U8ProjectionCanvas.SetPlacement(im, U8Placement.Character); // (Ultima 8: projected into the diamond view as a character is)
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

    // ---------------- glued parts (b1158) ----------------

    private readonly HashSet<CharacterDefinition> _kitStartedWhole = new(ReferenceEqualityComparer.Instance);
    private readonly Dictionary<CharacterDefinition, (CreatureBody Body, KitPartKind Kind)> _kitPartOf = new(ReferenceEqualityComparer.Instance);

    /// <summary>A glued part onto the map: its own copy of its character (its own health), at its place beside the leader (turned the way
    /// the leader faces) or, grown, on a free square. Its own AI no longer applies (the leader runs it - KitPartHolds).</summary>
    private MapCharacter? AddKitPart(CreatureBody kb, KitPartKind kind, (int X, int Y)? at)
    {
        var def = _characters?.Characters.FirstOrDefault(c => c.Id == kind.CharacterId);
        if (def is null || def.IsTestPlayer) return null;
        int hx = (int)(kb.Leader.PixelX / _tileWidth), hy = (int)(kb.Leader.PixelY / _tileHeight); // (its own spot - at the start the cell lookup isn't ready yet)
        var (ox, oy) = KitRotate(kind.OffsetX, kind.OffsetY, kb.Leader.Facing);
        var cell = at ?? (hx + ox, hy + oy);
        if (!KitSquareOpen(kb.Leader, cell)) return null;
        var copy = CopyOfCharacter(def);
        copy.FactionId = kb.Leader.Character.FactionId; // (one creature: one side)
        copy.Schedules = new(); copy.ScheduleRules = new(); // (its own day no longer applies: the leader runs it)
        var placement = new PlacedCharacter { Id = 800000 + _kitPartOf.Count, CharacterId = def.Id, X = cell.X, Y = cell.Y, Floor = kb.Leader.Placement.Floor, Facing = kb.Leader.Facing };
        var pm = BringOntoMap(copy, placement);
        StopWalking(pm); Teleport(pm, cell); PositionCharacterVisual(pm);
        kb.Parts.Add((pm, kind));
        _kitPartOf[copy] = (kb, kind);
        if (kind.HiddenUntilWithin > 0 && pm.Visual is not null) pm.Visual.Opacity = 0;
        return pm;
    }

    private static (int X, int Y) KitRotate(int ox, int oy, SpriteDirection facing) => facing switch
    {
        SpriteDirection.North => (-ox, -oy), SpriteDirection.East => (-oy, ox), SpriteDirection.West => (oy, -ox), _ => (ox, oy)
    };

    /// <summary>A square a part may go to: inside, one the leader could stand on, nobody else there, not the creature's own body.</summary>
    private bool KitSquareOpen(MapCharacter leader, (int X, int Y) c)
    {
        if (!InsideMap(c.X, c.Y)) return false;
        if (_mapCharacters.Any(o => !IsDead(o.Character) && CellOf(o.Character) == c)) return false;
        if (_creatureBodies.Any(b => b.Cells.Contains(c))) return false;
        return CanStandAt(leader, c, leader.Lift, WorldBodiesForPathing(leader), out _);
    }

    private bool IsKitPart(CharacterDefinition who, out CreatureBody body, out KitPartKind kind)
    {
        if (_kitPartOf.TryGetValue(who, out var v)) { body = v.Body; kind = v.Kind; return true; }
        body = null!; kind = null!; return false;
    }

    /// <summary>The leader runs its parts: beside ones go where it goes, turning with it (the whole shape moving as one); hidden ones
    /// come out when someone is near (On Part Emerges); free ones stay within their reach; the grower adds new ones in time.</summary>
    private void UpdateKitParts(CreatureBody kb, double elapsedMs)
    {
        var kit = kb.Leader.Character.Kit;
        var (hx, hy) = CellOf(kb.Leader.Character);
        // A solid block turns only where the turned shape fits (else it keeps the way it lay - b1159)
        if (kb.Leader.Facing != kb.LaidFacing && (kit.Room != KitRoom.SolidBlock || KitShapeFits(kb, (hx, hy), kb.Leader.Facing))) kb.LaidFacing = kb.Leader.Facing;
        foreach (var (pm, kind) in kb.Parts.ToList())
        {
            if (IsDead(pm.Character) || !_mapCharacters.Contains(pm)) { kb.Parts.Remove((pm, kind)); continue; }
            if (kind.Movement == KitPartMovement.StaysBeside)
            {
                var (ox, oy) = KitRotate(kind.OffsetX, kind.OffsetY, kit.Room == KitRoom.SolidBlock ? kb.LaidFacing : kb.Leader.Facing);
                var want = (hx + ox, hy + oy);
                if (CellOf(pm.Character) != want && (KitSquareOpen(kb.Leader, want) || kit.Room == KitRoom.Trail))
                {
                    StopWalking(pm);
                    Teleport(pm, want);
                    pm.Facing = kb.Leader.Facing;
                    PositionCharacterVisual(pm);
                }
            }
            else if (kind.Movement == KitPartMovement.Free && kind.Reach > 0)
            {
                var (px, py) = CellOf(pm.Character);
                if (Math.Max(Math.Abs(px - hx), Math.Abs(py - hy)) > kind.Reach && pm.Npc.Path is null && FindPath(pm, (hx, hy)) is { Count: > 0 } back) StartPath(pm, back);
            }
            if (kind.HiddenUntilWithin > 0 && pm.Visual is not null)
            {
                var (px, py) = CellOf(pm.Character); var (ax, ay) = CellOf(_player);
                bool near = Math.Max(Math.Abs(px - ax), Math.Abs(py - ay)) <= kind.HiddenUntilWithin;
                if (near && pm.Visual.Opacity == 0) { pm.Visual.Opacity = 1; KitFire(kb.Leader.Character, KitTrigger.OnPartEmerges, part: kit.PartKinds.IndexOf(kind)); }
                else if (!near && pm.Visual.Opacity > 0 && kind.HidesAgainAfter > 0) pm.Visual.Opacity = 0;
            }
        }
        var g = kit.Grower;
        if (g.Enabled && kit.PartKinds.Count > 0)
        {
            kb.GrowMs += elapsedMs;
            if (kb.GrowMs >= Math.Max(1, g.EveryTurns) * 1000)
            {
                kb.GrowMs = 0;
                if (kb.Parts.Count < g.Most)
                {
                    int total = kit.PartKinds.Sum(p => Math.Max(0, p.GrowWeight));
                    var kind = kit.PartKinds[0];
                    if (total > 0) { int r = Rng.Next(total); foreach (var p in kit.PartKinds) { r -= Math.Max(0, p.GrowWeight); if (r < 0) { kind = p; break; } } }
                    var spots = new List<(int X, int Y)>();
                    for (int dy = -g.Radius; dy <= g.Radius; dy++) for (int dx = -g.Radius; dx <= g.Radius; dx++)
                        if ((dx, dy) != (0, 0) && KitSquareOpen(kb.Leader, (hx + dx, hy + dy)) && (!g.OnlyOnSpots || KitGrowSpot((hx + dx, hy + dy)))) spots.Add((hx + dx, hy + dy));
                    if (spots.Count > 0 && AddKitPart(kb, kind, spots[Rng.Next(spots.Count)]) is not null)
                        KitFire(kb.Leader.Character, KitTrigger.OnPartGrown, part: kit.PartKinds.IndexOf(kind));
                }
            }
        }
    }

    /// <summary>Its beside-parts' squares, the leader at this cell facing this way: all free (or already its own)?</summary>
    private bool KitShapeFits(CreatureBody kb, (int X, int Y) at, SpriteDirection facing)
    {
        foreach (var (pm, kind) in kb.Parts)
        {
            if (kind.Movement != KitPartMovement.StaysBeside || IsDead(pm.Character)) continue;
            var (ox, oy) = KitRotate(kind.OffsetX, kind.OffsetY, facing);
            var c = (at.X + ox, at.Y + oy);
            if (c == CellOf(kb.Leader.Character)) continue;
            var who = _mapCharacters.FirstOrDefault(o => !IsDead(o.Character) && CellOf(o.Character) == c);
            if (who is not null && (who == kb.Leader || kb.Parts.Any(p => p.Mc == who))) continue; // (its own)
            if (who is not null || !InsideMap(c.Item1, c.Item2) || !CanStandAt(kb.Leader, c, kb.Leader.Lift, WorldBodiesForPathing(kb.Leader), out _)) return false;
        }
        return true;
    }

    /// <summary>Path finding for a solid-block creature's leader: a step only where its whole shape fits there (stuck: it keeps looking for a way out).</summary>
    private bool KitBlockStops(MapCharacter walker, (int X, int Y) from, (int X, int Y) to)
    {
        if (walker.Character.Kit is not { Enabled: true, Room: KitRoom.SolidBlock }) return false;
        var kb = _creatureBodies.FirstOrDefault(b => b.Leader == walker);
        if (kb is null || kb.Parts.Count == 0) return false;
        int dx = to.X - from.X, dy = to.Y - from.Y;
        var facing = Math.Abs(dx) >= Math.Abs(dy) ? (dx > 0 ? SpriteDirection.East : SpriteDirection.West) : (dy > 0 ? SpriteDirection.South : SpriteDirection.North);
        return !KitShapeFits(kb, to, facing) && !KitShapeFits(kb, to, kb.LaidFacing);
    }

    /// <summary>"Only on spot cells": a square the author marked - a map event named "grow" (or "spot") standing there.</summary>
    private bool KitGrowSpot((int X, int Y) c) => _map.Events.Any(e => e.X == c.X && e.Y == c.Y && (e.Name.Contains("grow", StringComparison.OrdinalIgnoreCase) || e.Name.Contains("spot", StringComparison.OrdinalIgnoreCase)));

    /// <summary>A blow to a glued part: its share to the leader (On Part Hit); what's left for the part's own hit points (0: none - it has none of its own).</summary>
    private int KitPartWounded(CharacterDefinition part, int amount, string cause)
    {
        if (!IsKitPart(part, out var kb, out var kind)) return amount;
        var leader = kb.Leader.Character;
        if (kind.OnlyHurtByDamage.Count > 0 && !kind.OnlyHurtByDamage.Contains(_hitType)) return 0; // "only hurt by" (fire only, magic only...): this blow does nothing (b1161)
        int toLeader = amount * Math.Clamp(kind.DamageToLeader, 0, 100) / 100;
        KitFire(leader, KitTrigger.OnHit, part: leader.Kit.PartKinds.IndexOf(kind));
        if (toLeader > 0 && !IsDead(leader)) Damage(leader, toLeader, cause);
        var rule = kind.StatRule == KitStatRule.AsCreature ? leader.Kit.StatRule : kind.StatRule;
        return kind.OwnHitPoints || rule == KitStatRule.Separate ? Math.Max(0, amount - toLeader) : 0;
    }

    /// <summary>A glued part destroyed: On Part Destroyed - and the leader with it if that's its rule (a heart).</summary>
    private void KitPartDied(CharacterDefinition part)
    {
        if (!IsKitPart(part, out var kb, out var kind)) return;
        _kitPartOf.Remove(part);
        var leader = kb.Leader.Character;
        KitFire(leader, KitTrigger.OnPartDestroyed, part: leader.Kit.PartKinds.IndexOf(kind));
        if (kind.LeaderDiesWithIt && !IsDead(leader)) Die(leader, "its heart destroyed");
    }

    /// <summary>A glued part's own turn: it never walks after a foe (the leader moves it), and strikes only if it "strikes on its own turn" - and isn't hidden.</summary>
    private bool KitPartHolds(MapCharacter mc, bool inReach)
    {
        if (!IsKitPart(mc.Character, out _, out var kind)) return false;
        if (kind.HiddenUntilWithin > 0 && mc.Visual is { Opacity: 0 }) return true;
        if (!kind.AttacksOnOwnTurn) return true;
        return !inReach && kind.Movement != KitPartMovement.Free;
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
            bool sees = CellsApart((px, py), (hx, hy)) <= range && true;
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
