namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Character Kit (b1153 - the user's plan on issues.odt, 2026-12-29): a creature made of a LEADER (this character) and PARTS -
/// what the Object Kit is to objects, for characters. A general tool, not three hard-coded monsters: its exam is the Silver Serpent
/// (a head and a body that follows its trail, one shared health), the Tangle Vine (a pod that grows vines of several kinds) and the
/// Leviathan (a maw with regrowing tentacles hidden until someone is near). Only the leader is placed on a map; its parts appear as
/// the kit says; each placed creature is its own copy. Ultima 6, 7 and 8.
/// </summary>
public class CharacterKitSettings
{
    /// <summary>This character is a kit's leader.</summary>
    public bool Enabled { get; set; }
    /// <summary>Who runs it: the engine's AI (with the kit's rules), the engine with its events able to step in, or its events alone (On Its Turn).</summary>
    public KitAi Ai { get; set; } = KitAi.Engine;
    /// <summary>How the parts' stats count (the user, 2026-12-31): Combined - every part's hit points, strength, dexterity, intelligence,
    /// immunities and attributes ADD to the leader's, one single monster (head 20 HP + tail 40 + feet 30 + body 10 = 100); Separate - each
    /// part keeps its own (a vine's pods: each its own, the leader's death ends them all); per part: a part's StatRule overrides.</summary>
    public KitStatRule StatRule { get; set; } = KitStatRule.Combined;
    /// <summary>How it takes up room (the user, 2026-12-31): Trail - snake-like, its body follows its path; Solid block - dragon-like, it
    /// moves and turns only where its whole shape fits; Rooted - vine-like, the leader never moves, parts grow only on free squares.</summary>
    public KitRoom Room { get; set; } = KitRoom.Trail;
    /// <summary>Its event pages (GameMaker-style: a trigger, then the commands it runs) - on the whole creature or one part.</summary>
    public List<KitEventPage> Events { get; set; } = new();
    /// <summary>The trail's segments are this character (their picture comes from TrailLooks; their name, stats and events are its - its own AI no longer applies once glued). -1: the leader's own.</summary>
    public int TrailCharacterId { get; set; } = -1;

    // ---- the body that follows the leader's trail (the snake) ----
    /// <summary>How many parts follow the leader's trail, as in the Snake game (0: none).</summary>
    public int TrailLength { get; set; }
    /// <summary>The trail's pictures - each segment shows the one its neighbours ask for (a straight piece, a corner, the tail).</summary>
    public KitTrailLooks TrailLooks { get; set; } = new();
    /// <summary>The leader never steps back into its own neck, nor across its own body (the snake turns round in a wide arc).</summary>
    public bool NoReverse { get; set; } = true;
    /// <summary>Its AI brings the LEADER beside its target before it strikes (the snake's head), not just any part of it.</summary>
    public bool HeadSeeks { get; set; } = true;

    // ---- every part ----
    /// <summary>Of a blow to a part, this many percent go to the leader's hit points (the snake: 100; the Leviathan's tentacles: 0).</summary>
    public int DamageToLeader { get; set; } = 100;
    /// <summary>Parts can be attacked.</summary>
    public bool PartsCanBeHit { get; set; } = true;
    /// <summary>Parts block the way like walls.</summary>
    public bool PartsBlock { get; set; } = true;
    /// <summary>The leader destroyed: every part goes with it (the user: killing the leader is always the goal).</summary>
    public bool LeaderDeathEndsAll { get; set; } = true;

    // ---- other parts (the vine's, the Leviathan's) ----
    public List<KitPartKind> PartKinds { get; set; } = new();
    /// <summary>The grower (optional): a new part every N turns, up to a top number, within a radius of the leader.</summary>
    public KitGrower Grower { get; set; } = new();
}

/// <summary>A trail's pictures (sprite links: group / name). Directions as the screen: North up.</summary>
public class KitTrailLooks
{
    public SpriteLink HeadNorth { get; set; } = new();
    public SpriteLink HeadEast { get; set; } = new();
    public SpriteLink HeadSouth { get; set; } = new();
    public SpriteLink HeadWest { get; set; } = new();
    /// <summary>The leader striking (the snake's bite), each way.</summary>
    public SpriteLink AttackNorth { get; set; } = new();
    public SpriteLink AttackEast { get; set; } = new();
    public SpriteLink AttackSouth { get; set; } = new();
    public SpriteLink AttackWest { get; set; } = new();
    /// <summary>The last segment, by the side it joins the body (TailEast: the body to its east - the snake going east).</summary>
    public SpriteLink TailNorth { get; set; } = new();
    public SpriteLink TailEast { get; set; } = new();
    public SpriteLink TailSouth { get; set; } = new();
    public SpriteLink TailWest { get; set; } = new();
    public SpriteLink StraightVertical { get; set; } = new();
    public SpriteLink StraightHorizontal { get; set; } = new();
    /// <summary>Corners, named by the two sides they join (North-East joins up and right).</summary>
    public SpriteLink CornerNorthEast { get; set; } = new();
    public SpriteLink CornerNorthWest { get; set; } = new();
    public SpriteLink CornerSouthEast { get; set; } = new();
    public SpriteLink CornerSouthWest { get; set; } = new();
}

public enum KitPartMovement { FollowsTrail, StaysBeside, Free, DoesNotMove }

/// <summary>Who runs a kit creature (or one of its parts).</summary>
public enum KitAi { Engine, Mixed, Events }

/// <summary>How a kit creature takes up room.</summary>
public enum KitRoom { Trail, SolidBlock, Rooted }

/// <summary>How a kit's parts count: added into the leader (one monster), each its own, or (on a part) as the creature says.</summary>
public enum KitStatRule { Combined, Separate, AsCreature }

/// <summary>A kind of part (each its own character: sprite, stats, events).</summary>
public class KitPartKind
{
    public string Name { get; set; } = "Part";
    /// <summary>The character it is (its sprite, stats and events) - Character Editor id; -1: the leader's own look.</summary>
    public int CharacterId { get; set; } = -1;
    public KitPartMovement Movement { get; set; } = KitPartMovement.StaysBeside;
    /// <summary>Its own hit points instead of the leader's (DamageToLeader then usually 0).</summary>
    public bool OwnHitPoints { get; set; }
    /// <summary>Free: never further than this from the leader.</summary>
    public int Reach { get; set; } = 3;
    /// <summary>Stays beside: where, from the leader (cells) - turned with the leader.</summary>
    public int OffsetX { get; set; }
    public int OffsetY { get; set; }
    /// <summary>Hidden (cannot be seen or hit) until someone is within this many cells (0: always seen).</summary>
    public int HiddenUntilWithin { get; set; }
    /// <summary>Hides again after this many turns with nobody near (0: never).</summary>
    public int HidesAgainAfter { get; set; }
    /// <summary>The grower picks kinds by these weights.</summary>
    public int GrowWeight { get; set; } = 10;
    /// <summary>It strikes on its own turn (a claw, a tentacle) - else only the leader strikes.</summary>
    public bool AttacksOnOwnTurn { get; set; }
    /// <summary>Who runs this part (Engine: the leader moves it as its movement says).</summary>
    public KitAi Ai { get; set; } = KitAi.Engine;
    /// <summary>A blow to this part: this many percent go to the leader (its own hit points take the rest, if it has them).</summary>
    public int DamageToLeader { get; set; } = 100;
    public bool CanBeHit { get; set; } = true;
    public bool Blocks { get; set; } = true;
    /// <summary>This part's stats: as the creature's rule, added into the leader, or its own.</summary>
    public KitStatRule StatRule { get; set; } = KitStatRule.AsCreature;
    /// <summary>Only these weapons harm it (object ids; empty: any) - "this part can be harmed by this weapon".</summary>
    public List<int> OnlyHurtByWeaponIds { get; set; } = new();
    /// <summary>Only these kinds of damage harm it (empty: any) - fire only, magic only...</summary>
    public List<DamageType> OnlyHurtByDamage { get; set; } = new();
    /// <summary>Destroying it: this event runs on the leader too - and (ticked) the leader dies with it (a Leviathan's heart).</summary>
    public bool LeaderDiesWithIt { get; set; }
}

/// <summary>The leader's grower (the vine's pod, the Leviathan's maw).</summary>
public class KitGrower
{
    public bool Enabled { get; set; }
    public int EveryTurns { get; set; } = 3;
    public int Most { get; set; } = 10;
    public int Radius { get; set; } = 3;
    /// <summary>Only on spot cells put on the map (else any open cell).</summary>
    public bool OnlyOnSpots { get; set; }
}

/// <summary>What sets off one of a kit creature's event pages (the user, 2026-12-31: no alarms; On Killed; ailments gained and cured;
/// healed; protected).</summary>
public enum KitTrigger
{
    // life
    Create, EachTurn, OnKilled, OnLeaderDestroyed, OnPartDestroyed,
    // fighting
    OnHit, OnHealthBelow, OnSeesTarget, OnLosesTarget, OnStrikes, OnCollide, OnStuck,
    // the body
    OnPartGrown, OnPartEmerges,
    // conditions and care
    OnAilmentGained, OnAilmentCured, OnHealed, OnProtected
}

/// <summary>One event page of a kit creature: when Trigger happens (to Part, or -1 the whole creature), its Commands run as the creature.</summary>
public class KitEventPage
{
    public KitTrigger Trigger { get; set; } = KitTrigger.EachTurn;
    /// <summary>-1: the whole creature; else the index of a part kind (PartKinds) - it fires for that part only.</summary>
    public int Part { get; set; } = -1;
    /// <summary>OnAilmentGained / OnAilmentCured / OnProtected: which (None: any).</summary>
    public Ailment Ailment { get; set; } = Ailment.None;
    /// <summary>OnHealthBelow: percent of full health; EachTurn: every this many turns (0/1 every turn); OnSeesTarget: cells.</summary>
    public int Value { get; set; } = 50;
    public string Note { get; set; } = string.Empty;
    public List<EventCommand> Commands { get; set; } = new();
}
