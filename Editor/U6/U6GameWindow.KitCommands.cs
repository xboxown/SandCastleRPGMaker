using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Effects;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Character Kit commands and conditions (b1159): they act on the creature running the event - its leader (a part running one: its
/// leader). Grow / Shorten / Set Length (it ate something), Step Toward / Away (seek food, flee), Turn To Face, Attack With Part, Pull /
/// Push Target, Hide / Show Part, Set AI, Tint Creature; Advanced If: its distance, health %, parts, length, sight, a random chance.
/// </summary>
public partial class U6GameWindow
{
    private void RegisterKitCommands()
    {
        var h = _execContext.GameHandlers;
        h[EventCommandType.KitGrow] = c => KitGrowShorten(c, grow: true);
        h[EventCommandType.KitShorten] = c => KitGrowShorten(c, grow: false);
        h[EventCommandType.KitSetLength] = KitSetLengthCommand;
        h[EventCommandType.KitStepToward] = c => KitStep(c, toward: true);
        h[EventCommandType.KitStepAway] = c => KitStep(c, toward: false);
        h[EventCommandType.KitFaceTarget] = KitFaceCommand;
        h[EventCommandType.KitStrike] = KitStrikeCommand;
        h[EventCommandType.KitPullPush] = KitPullPushCommand;
        h[EventCommandType.KitHidePart] = c => KitHideShow(c, hide: true);
        h[EventCommandType.KitShowPart] = c => KitHideShow(c, hide: false);
        h[EventCommandType.KitSetAi] = KitSetAiCommand;
        h[EventCommandType.KitTint] = KitTintCommand;
        h[EventCommandType.ChangeMovement] = ChangeMovementCommand;
    }

    /// <summary>The creature this event is about: the one running it (or, a part running it, its leader).</summary>
    private CreatureBody? KitOfEvent()
    {
        var who = _activator;
        if (who is null) return null;
        if (IsKitPart(who.Character, out var body, out _)) return body;
        return _creatureBodies.FirstOrDefault(b => b.Leader == who);
    }

    private KitPartKind? KitKindNamed(CreatureBody kb, string name) =>
        string.IsNullOrWhiteSpace(name) ? null : kb.Leader.Character.Kit.PartKinds.FirstOrDefault(p => p.Name.Equals(name.Trim(), StringComparison.OrdinalIgnoreCase));

    private bool KitGrowShorten(EventCommand c, bool grow)
    {
        if (KitOfEvent() is not { } kb) return false;
        int amount = Math.Max(1, (int)FormulaNumber(c, "Amount"));
        var kit = kb.Leader.Character.Kit;
        if (c.Get("What") == "A part")
        {
            var kind = KitKindNamed(kb, c.Get("Part"));
            if (grow)
            {
                kind ??= kit.PartKinds.FirstOrDefault();
                if (kind is null) return false;
                var (hx, hy) = CellOf(kb.Leader.Character);
                int made = 0;
                for (int r = 1; r <= Math.Max(1, kit.Grower.Radius) + 2 && made < amount; r++)
                    for (int dy = -r; dy <= r && made < amount; dy++) for (int dx = -r; dx <= r && made < amount; dx++)
                        if (Math.Max(Math.Abs(dx), Math.Abs(dy)) == r && AddKitPart(kb, kind, (hx + dx, hy + dy)) is not null) { made++; KitFire(kb.Leader.Character, KitTrigger.OnPartGrown, part: kit.PartKinds.IndexOf(kind)); }
                return made > 0;
            }
            int gone = 0;
            foreach (var (pm, k) in kb.Parts.Where(p => kind is null || p.Kind == kind).Take(amount).ToList()) { Die(pm.Character, "shortened"); gone++; }
            return gone > 0;
        }
        kb.Length = Math.Max(0, kb.Length + (grow ? amount : -amount));
        KitTrimBody(kb);
        if (grow) KitFire(kb.Leader.Character, KitTrigger.OnPartGrown);
        return true;
    }

    private bool KitSetLengthCommand(EventCommand c)
    {
        if (KitOfEvent() is not { } kb) return false;
        kb.Length = Math.Max(0, (int)FormulaNumber(c, "Length"));
        KitTrimBody(kb);
        return true;
    }

    /// <summary>Shorter than it lies: the tail goes now (longer: it fills in as it moves).</summary>
    private void KitTrimBody(CreatureBody kb)
    {
        while (kb.Cells.Count > kb.Length) kb.Cells.RemoveAt(kb.Cells.Count - 1);
        while (kb.Images.Count > kb.Cells.Count) { GameCanvas.Children.Remove(kb.Images[^1]); kb.Images.RemoveAt(kb.Images.Count - 1); }
        DrawCreature(kb);
    }

    private (int X, int Y)? KitTargetCell(EventCommand c, CreatureBody kb)
    {
        switch (c.Get("Target"))
        {
            case "The nearest character named":
            {
                string name = c.Get("Name").Trim();
                var (hx, hy) = CellOf(kb.Leader.Character);
                var prey = _mapCharacters.Where(m => m != kb.Leader && !kb.Parts.Any(p => p.Mc == m) && !IsDead(m.Character) && m.Character.Name.Equals(name, StringComparison.OrdinalIgnoreCase))
                    .OrderBy(m => CellsApart((hx, hy), CellOf(m.Character))).FirstOrDefault();
                return prey is null ? null : CellOf(prey.Character);
            }
            case "The square X, Y": return ((int)FormulaNumber(c, "X"), (int)FormulaNumber(c, "Y"));
            default: return (_playerX, _playerY);
        }
    }

    private bool KitStep(EventCommand c, bool toward)
    {
        if (KitOfEvent() is not { } kb || KitTargetCell(c, kb) is not { } goal) return false;
        var mc = kb.Leader;
        int steps = Math.Max(0, (int)FormulaNumber(c, "Steps"));
        var (hx, hy) = CellOf(mc.Character);
        List<(int X, int Y)>? path;
        if (toward) path = FindPath(mc, goal, allowPartial: true, besideOnly: true);
        else
        {
            // away: the free square furthest from the target within Steps, walked to
            var best = (hx, hy); int bestD = CellsApart((hx, hy), goal);
            int n = Math.Max(1, steps);
            for (int dy = -n; dy <= n; dy++) for (int dx = -n; dx <= n; dx++)
            {
                var cand = (hx + dx, hy + dy);
                int d = CellsApart(cand, goal);
                if (d > bestD && KitSquareOpen(mc, cand)) { best = cand; bestD = d; }
            }
            path = best == (hx, hy) ? null : FindPath(mc, best, allowPartial: true);
        }
        if (path is not { Count: > 0 }) return false;
        if (steps > 0 && path.Count > steps) path = path.Take(steps).ToList();
        StartPath(mc, path);
        return true;
    }

    private bool KitFaceCommand(EventCommand c)
    {
        if (KitOfEvent() is not { } kb) return false;
        var (hx, hy) = CellOf(kb.Leader.Character);
        int dx = _playerX - hx, dy = _playerY - hy;
        kb.Leader.Facing = Math.Abs(dx) >= Math.Abs(dy) ? (dx >= 0 ? SpriteDirection.East : SpriteDirection.West) : (dy >= 0 ? SpriteDirection.South : SpriteDirection.North);
        PositionCharacterVisual(kb.Leader);
        return true;
    }

    private bool KitStrikeCommand(EventCommand c)
    {
        if (KitOfEvent() is not { } kb) return false;
        var kind = KitKindNamed(kb, c.Get("Part"));
        var striker = kind is null ? kb.Leader : kb.Parts.FirstOrDefault(p => p.Kind == kind && !IsDead(p.Mc.Character)).Mc;
        if (striker is null || !InReach(striker.Character, _player)) return false;
        if (striker == kb.Leader) CreatureStruck(kb.Leader);
        Strike(striker.Character, _player);
        return true;
    }

    private bool KitPullPushCommand(EventCommand c)
    {
        if (KitOfEvent() is not { } kb) return false;
        int cells = Math.Max(1, (int)FormulaNumber(c, "Cells"));
        bool pull = c.Get("Way") != "Push away";
        var (hx, hy) = CellOf(kb.Leader.Character);
        var at = (X: _playerX, Y: _playerY);
        for (int i = 0; i < cells; i++)
        {
            int dx = Math.Sign(hx - at.X), dy = Math.Sign(hy - at.Y);
            if (!pull) { dx = -dx; dy = -dy; }
            if (dx == 0 && dy == 0) break;
            var next = (at.X + dx, at.Y + dy);
            if (pull && CellsApart(next, (hx, hy)) < 1) break; // (right beside it: no further)
            if (!KitSquareOpen(kb.Leader, next)) break;
            at = next;
        }
        if (at == (_playerX, _playerY)) return false;
        PlacePlayer(at, _playerZ);
        return true;
    }

    private bool KitHideShow(EventCommand c, bool hide)
    {
        if (KitOfEvent() is not { } kb) return false;
        var kind = KitKindNamed(kb, c.Get("Part"));
        bool any = false;
        foreach (var (pm, k) in kb.Parts)
        {
            if (kind is not null && k != kind || pm.Visual is null) continue;
            bool was = pm.Visual.Opacity == 0;
            pm.Visual.Opacity = hide ? 0 : 1;
            _kitHidden.Remove(pm.Character); if (hide) _kitHidden.Add(pm.Character);
            if (!hide && was) KitFire(kb.Leader.Character, KitTrigger.OnPartEmerges, part: kb.Leader.Character.Kit.PartKinds.IndexOf(k));
            any = true;
        }
        return any;
    }

    /// <summary>Parts hidden by Hide Part: they don't strike while hidden.</summary>
    private readonly HashSet<CharacterDefinition> _kitHidden = new(ReferenceEqualityComparer.Instance);

    private bool KitSetAiCommand(EventCommand c)
    {
        if (KitOfEvent() is not { } kb) return false;
        if (Enum.TryParse<KitAi>(c.Get("Ai"), out var ai)) _kitAiNow[kb] = ai;
        return true;
    }

    /// <summary>Set AI changes it for this creature in play only (the project keeps what the Kit says).</summary>
    private readonly Dictionary<CreatureBody, KitAi> _kitAiNow = new();

    private KitAi KitAiOf(CharacterDefinition leader)
    {
        var kb = _creatureBodies.FirstOrDefault(b => b.Leader.Character == leader);
        return kb is not null && _kitAiNow.TryGetValue(kb, out var ai) ? ai : leader.Kit.Ai;
    }

    private bool KitTintCommand(EventCommand c)
    {
        if (KitOfEvent() is not { } kb) return false;
        var all = new List<UIElement>();
        if (kb.Leader.Visual is not null) all.Add(kb.Leader.Visual);
        if (kb.HeadImage is not null) all.Add(kb.HeadImage);
        all.AddRange(kb.Images);
        all.AddRange(kb.Parts.Where(p => p.Mc.Visual is not null).Select(p => (UIElement)p.Mc.Visual!));
        Color color;
        try { color = (Color)ColorConverter.ConvertFromString(c.Get("Color").Length > 0 ? c.Get("Color") : "#FF4040"); } catch { color = Colors.Red; }
        Effect Glow() => new DropShadowEffect { Color = color, ShadowDepth = 0, BlurRadius = 10, Opacity = 1 };
        switch (c.Get("How"))
        {
            case "Reset":
                foreach (var e in all) { e.Effect = null; if (e != kb.Leader.Visual || kb.HeadImage is null) e.Opacity = e.Opacity == 0 ? 0 : 1; }
                break;
            case "See-through":
                foreach (var e in all) if (e.Opacity > 0) e.Opacity = 0.45;
                break;
            case "Flash":
            {
                foreach (var e in all) e.Effect = Glow();
                var t = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(Math.Max(50, FormulaNumber(c, "Ms"))) };
                t.Tick += (_, _) => { t.Stop(); foreach (var e in all) e.Effect = null; };
                t.Start();
                break;
            }
            default:
                foreach (var e in all) e.Effect = Glow();
                break;
        }
        return true;
    }

    /// <summary>Change Movement: a character walks, swims, flies... from now on (its body, parts and health kept); a flier goes up, a lander comes down.</summary>
    private bool ChangeMovementCommand(EventCommand c)
    {
        if (CharacterDefinitionFor(c.Get("Who")) is not { } who || !Enum.TryParse<MovementKind>(c.Get("Movement"), out var kind)) return false;
        who.Movement = kind;
        if (MapCharacterOf(who) is { } mc)
        {
            mc.Lift = kind == MovementKind.Air ? CruiseLift(mc) : StandingLiftOnFloor(CharacterFootprint(mc), mc.Placement.Floor, mc.Placement);
            PositionCharacterVisual(mc);
            if (_creatureBodies.FirstOrDefault(b => b.Leader == mc) is { } kb)
                foreach (var (pm, _) in kb.Parts) { pm.Character.Movement = kind; pm.Lift = mc.Lift; PositionCharacterVisual(pm); } // (its parts fly with it)
        }
        return true;
    }

    /// <summary>Advanced If's creature tests (the creature running the event).</summary>
    private bool KitCondition(GameCondition c)
    {
        if (c.Kind == GameConditionKind.RandomChance) return Rng.Next(100) < Math.Clamp(c.Number, 0, 100);
        if (KitOfEvent() is not { } kb) return false;
        var leader = kb.Leader.Character;
        var (hx, hy) = CellOf(leader);
        switch (c.Kind)
        {
            case GameConditionKind.KitDistance: return GameConditions.Compare(CellsApart((hx, hy), (_playerX, _playerY)), c.Comparison, c.Number);
            case GameConditionKind.KitHealthPercent: return GameConditions.Compare((GetHp(leader) ?? 0) * 100 / Math.Max(1, MaxHp(leader)), c.Comparison, c.Number);
            case GameConditionKind.KitParts: return GameConditions.Compare(kb.Parts.Count(p => !IsDead(p.Mc.Character)), c.Comparison, c.Number);
            case GameConditionKind.KitLength: return GameConditions.Compare(kb.Cells.Count, c.Comparison, c.Number);
            case GameConditionKind.KitSeesTarget: return CellsApart((hx, hy), (_playerX, _playerY)) <= Math.Max(1, c.Number) && SquareSeen(hx, hy);
        }
        return false;
    }
}
