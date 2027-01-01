namespace SandcastleRpgMaker.Engine;

public enum CharacterGender { Male, Female }

/// <summary>When a monster touches another: it multiplies (another appears) or fuses (both go, a new monster stands there).</summary>
public class JoinRule
{
    /// <summary>The kind it joins with; -1: its own kind.</summary>
    public int PartnerCharacterId { get; set; } = -1;
    /// <summary>The kind that appears.</summary>
    public int ResultCharacterId { get; set; } = -1;
    /// <summary>True: both go and the result stands there. False: both stay and the result appears beside them.</summary>
    public bool Fuses { get; set; }
    public int ChancePercent { get; set; } = 25;
    /// <summary>Seconds before the same two can try again.</summary>
    public int CooldownSeconds { get; set; } = 10;
    /// <summary>How near counts as touching, in tiles of 8 pixels.</summary>
    public int ReachTiles { get; set; } = 3;
    /// <summary>No more than this many of the result on the map; 0: no limit.</summary>
    public int MaxOnMap { get; set; }
    public int SoundResourceId { get; set; } = -1;
}

/// <summary>What makes a new monster (Character Editor > Health > Joining). Saved as a number: add new ones at the end.</summary>
public enum JoinGrowth
{
    /// <summary>Its "multiplies" rules: near its own kind.</summary>
    OurEngine = 0,
    /// <summary>Exult's Actor::reduce_health: a hit it survives splits it, 1 chance in 2; its "multiplies" rules do nothing.</summary>
    Ultima7 = 1,
    /// <summary>A hit and its "multiplies" rules.</summary>
    Both = 2
}

/// <summary>Monsters joining up (Character Editor > Health > Joining): any monster, as Ultima 7's slimes.</summary>
public class JoiningSettings
{
    public JoinGrowth Growth { get; set; } = JoinGrowth.OurEngine;
    /// <summary>Hits of these kinds never split it (Exult: the damage a monster is vulnerable to).</summary>
    public List<DamageType> NoSplitFrom { get; set; } = new();
    /// <summary>A sprite in the Slime Trail group: as it walks, 1 step in 6 leaves a puddle (Exult's Slime_actor::step). Empty: no trail.</summary>
    public string TrailSpriteName { get; set; } = string.Empty;
    /// <summary>Its puddles hurt whoever steps on them, except its own kind.</summary>
    public bool TrailHurts { get; set; }
    public int TrailDamage { get; set; } = 1;
    /// <summary>A sprite in the Joined Monsters group: its frame shows which sides touch its own kind (Exult's Slime_actor). Not set: its ordinary poses.</summary>
    public SpriteLink JoinedSprite { get; set; } = new();
    public List<JoinRule> Rules { get; set; } = new();
    public bool IsSet => JoinedSprite.SpriteName.Length > 0 || Rules.Count > 0 || Growth != JoinGrowth.OurEngine || TrailSpriteName.Length > 0;
}

/// <summary>
/// Basic character sheet, shared shape for PC and NPC (the doc only
/// details the PC Editor today, but nothing here is PC-specific - an NPC
/// editor later can reuse this same class rather than a parallel one).
/// Deliberately minimal per spec ("we are only doing the basics for
/// now... just the stat base itself") - no inventory, no poses wiring
/// yet, no real Class system (ClassName is a free string, "(None)" by
/// default, until a real Class editor exists).
/// </summary>
public class CharacterDefinition
{
    public int Id { get; set; }
    public string Name { get; set; } = "New Character";
    public int Age { get; set; } = 18;
    public CharacterGender Gender { get; set; } = CharacterGender.Male;

    /// <summary>Free string, not a real Class database reference - no Class system exists yet. "(None)" means unset.</summary>
    public string ClassName { get; set; } = "(None)";

    /// <summary>Which faction this character belongs to (FactionDatabase id), -1 = none. Decides how it treats everyone else and how they treat it.</summary>
    public int FactionId { get; set; } = -1;

    /// <summary>Which sprite group the Face sprite was picked from - empty means "search every group" (Filter unchecked).</summary>
    public string FaceSpriteGroup { get; set; } = string.Empty;
    public string FaceSpriteName { get; set; } = string.Empty;
    /// <summary>Ultima 6's Change Portrait: its own Face (group/name) kept while another is shown, so Back to its own can return it. Empty: never changed.</summary>
    public string U6OwnFace { get; set; } = string.Empty;

    /// <summary>Ultima 8 projects: the colour of its words over its head ("#RRGGBB"); empty: the font's own.</summary>
    public string BarkColor { get; set; } = string.Empty;
    /// <summary>Ultima 8 projects: the font of its words over its head (a font in Sprite Editor > Fonts); empty: InGameFont.</summary>
    public string BarkFont { get; set; } = string.Empty;

    /// <summary>Keyed by StatDefinition.Id, not name - a stat can be renamed without orphaning every character's value for it. Stored as a string regardless of the stat's own Integer/String type, matching how EventCommand.Parameters already stores everything as text.</summary>
    public Dictionary<int, string> StatValues { get; set; } = new();

    /// <summary>Keyed by PoseDefinition.Id, same reasoning as StatValues - a pose can be renamed (if custom) without breaking every character's sprite link to it. Each pose now holds up to 8 directional sprite links plus its own mute flag, not a single sprite - per spec, the engine supports 8-directional facing.</summary>
    public Dictionary<int, PoseAssignment> PoseSprites { get; set; } = new();

    /// <summary>
    /// Milking (Exult's milking.uc): an empty liquid container used on this
    /// character is filled with this liquid (a liquid Food's id) - a cow
    /// gives milk. -1 = gives nothing (a full container used on it douses it).
    /// </summary>
    public int GivesLiquidFoodId { get; set; } = -1;
    /// <summary>What it says while giving it (Exult's cow: "MoooOOOoooo").</summary>
    public string GivesLiquidBark { get; set; } = "MoooOOOoooo";
    /// <summary>The sound while it's milked (Exult's SOUND_MILKING, three times).</summary>
    public int GivesLiquidSoundResourceId { get; set; } = -1;

    /// <summary>A Waiter's menu (Food objects): what it brings its customers, one picked each time.</summary>
    public List<int> WaiterServesFoodIds { get; set; } = new();

    /// <summary>
    /// Humans: it locks its house door. Only for a door whose key (Object
    /// Editor > Door > Required key) belongs to this character and that it
    /// carries: it unlocks it to get through, locks it behind itself when it
    /// leaves (out from under the roof), and locks it again when it goes to
    /// sleep. Without such a key, nothing of this happens.
    /// </summary>
    public bool LocksHouseDoor { get; set; }

    /// <summary>Which character the Internal Engine test controls - only one can be true at a time, same "only one" rule as Start Position. Toggled from the PC Editor.</summary>
    public bool IsTestPlayer { get; set; }

    /// <summary>
    /// Exult-style daily schedule (Schedule_change list): at the start of each
    /// 3-hour period with an entry, the character goes to that entry's spot
    /// and does its activity. Always empty for the main player, who is
    /// controlled by the person playing, not by AI.
    /// </summary>
    public List<ScheduleEntry> Schedules { get; set; } = new();
    /// <summary>When... rules (Character Editor > Schedule): needs that take it away from its timetable while they hold - "when hungry, eat at the nearest Pub".</summary>
    public List<ScheduleRule> ScheduleRules { get; set; } = new();

    /// <summary>What happens when the player double-clicks this character (Exult: Actor::activate runs its conversation) - event commands, usually Show Text lines spoken by Self.</summary>
    public List<EventCommand> TalkCommands { get; set; } = new();

    /// <summary>Food, poison and ailment immunities (Character Editor > Health).</summary>
    public SurvivalSettings Survival { get; set; } = new();
    /// <summary>Human (Exult's sentient, can speak): opens doors, sits on chairs, sleeps in beds, and says its Verbose lines. Not human (a rat, a bear): none of that - doors it can't open stop it, unless its faction would break them down.</summary>
    public bool IsHuman { get; set; } = true;
    /// <summary>Not human: what may be found in its body when it dies - each object with how many and its chance (Character Editor > Verbose > When it dies).</summary>
    public List<DeathDrop> DeathDrops { get; set; } = new();
    /// <summary>Breaks down closed doors of a side it's hostile to even when they aren't locked (instead of opening them).</summary>
    public bool BreaksClosedDoors { get; set; }
    /// <summary>What it says in each situation (Character Editor > Verbose).</summary>
    public VerboseLines Verbose { get; set; } = new();
    /// <summary>A Character Kit: this character the leader of a creature of parts (the snake's head - b1153).</summary>
    public CharacterKitSettings Kit { get; set; } = new();

    /// <summary>Can be hurt and knocked out, but never killed (Character Editor > Health). Weapon and spell requirements don't apply to it.</summary>
    public bool Immortal { get; set; }
    /// <summary>Only a blow with this weapon equipped hurts it (Character Editor > Health). With RequiresSpell too: either one.</summary>
    public bool RequiresWeapon { get; set; }
    public int RequiredWeaponId { get; set; } = -1;
    /// <summary>Only this spell hurts it (Character Editor > Health).</summary>
    public bool RequiresSpell { get; set; }
    public string RequiredSpellName { get; set; } = string.Empty;

    public JoiningSettings Joining { get; set; } = new();
    /// <summary>Its own rules for damage types (Health): immune, half, or adjusted by a number. Any type not listed: as usual.</summary>
    public List<DamageResponse> DamageResponses { get; set; } = new();
    /// <summary>It rises some time after dying (Pentagram: Actor::dieU8, ResurrectionProcess, 5 to 30 seconds), with what is left in its body.</summary>
    public bool GetsBackUp { get; set; }
    public int BackUpMinSeconds { get; set; } = 5;
    public int BackUpMaxSeconds { get; set; } = 30;
    /// <summary>Killed by one of these, it stays dead (Pentagram: fire).</summary>
    public List<DamageType> BackUpNotFrom { get; set; } = new() { DamageType.Fire };
    /// <summary>Ultima 8 only, with Stats grow by use: where each stat stops (MainActor: 25). 0: no limit.</summary>
    public int U8MaxStrength { get; set; } = 25;
    public int U8MaxDexterity { get; set; } = 25;
    public int U8MaxIntelligence { get; set; } = 25;
    /// <summary>Bursting on death: Junk objects thrown out round its body, which stays as always (Pentagram: MonsterInfo's explode).</summary>
    public List<DeathPiece> DeathPieces { get; set; } = new();
    /// <summary>Ultima 8 only: hurt below this % of its health, it gives up (SurrenderProcess). 0: never.</summary>
    public int U8SurrenderPercent { get; set; }
    public string U8SurrenderWords { get; set; } = string.Empty;
    /// <summary>Ultima 8 only: this % of a blow comes off its Mana while it has any (MainActor's shields). 0: none.</summary>
    public int U8ShieldPercent { get; set; }
    /// <summary>Feign Death fools it: it leaves alone anyone feigning (Pentagram: undead and demons).</summary>
    public bool FooledByFeignDeath { get; set; }
    /// <summary>It hears its enemies too (Character Editor > Health; the user, 2026-12-21): one walking or fighting within HearingTiles is noticed
    /// without being seen - round a corner, through whatever lets sound pass (SoundPasses). Ultima 6, 7 and 8.</summary>
    public bool CanHear { get; set; }
    /// <summary>How far it hears, in Exult tiles (8 pixels of the ground), as a trap's "sees this far".</summary>
    public int HearingTiles { get; set; } = 16;
    /// <summary>Blind (Character Editor > Health; the user, 2026-12-29): it sees no one - it only notices what it hears (CanHear),
    /// or nothing at all. Off by default. Ultima 6, 7 and 8.</summary>
    public bool Blind { get; set; }

    /// <summary>Its blood type: a sprite in the Sprite Editor's Blood group, or empty for none (it never bleeds - Exult's cant_bleed).</summary>
    public string BloodSpriteName { get; set; } = string.Empty;

    /// <summary>The body left behind on death (Character Editor > Health): a container holding everything it carried.</summary>
    public BodySettings Body { get; set; } = new();

    /// <summary>This character's own events (Character Editor > Event): By Equip, By UnEquip, By Hit, By Ailment Effect, By Death.</summary>
    public List<BookEventPage> EventPages { get; set; } = new();

    /// <summary>
    /// Exult-style 3D size - the same thing every shape in Exult carries
    /// (Shape_info dims: x/y footprint in tiles, z height in lifts), and the
    /// same SizeX/SizeY/SizeZ books, containers and objects already have.
    /// SizeX/SizeY are the footprint in 8px world units, SizeZ the height in
    /// lifts. The engine uses them for an actor exactly as Exult does: the
    /// whole footprint must be free from the actor's lift up to lift + SizeZ,
    /// so an actor never walks into or under anything lower than it is tall.
    /// 0 means "automatic" - derived from the Idle sprite (see ActorSizing).
    /// </summary>
    public int SizeX { get; set; }
    public int SizeY { get; set; }
    public int SizeZ { get; set; }

    /// <summary>Whether this character is a member of the active party (distinct from IsTestPlayer, which is who you directly walk around as) - confirmed from Exult's own real model, where you can open ANY party member's own inventory/paperdoll (number keys 1-8), not just the one you're controlling.</summary>
    public bool IsInParty { get; set; }
    /// <summary>Can read spellbooks and cast their spells (Exult: mages, the Avatar). Unticked: "can't make sense of the runes".</summary>
    public bool CanCastMagic { get; set; } = true;
    /// <summary>Land (walks), Sea (swims, only on Water tiles) or Air (flies - floor 10 under the open sky, out of reach of blows).</summary>
    public MovementKind Movement { get; set; } = MovementKind.Land;
    /// <summary>The highest level this character can reach (Character Editor > Stats); 0 = the game's Max Level (System Settings > Levels). Monsters too - every character is the same prefab.</summary>
    public int LevelLock { get; set; }
    /// <summary>Its own level curve (Character Editor > Level): its Max Level, the experience each level needs and the training points it gives. Null (a project from before): the one in System Settings, copied in when the character is next edited.</summary>
    public LevelSettings? Levels { get; set; }
    /// <summary>The colour its level graph is drawn in, in the editor only (#RRGGBB).</summary>
    public string LevelGraphColor { get; set; } = "#5AA0E6";
    /// <summary>The languages (System Settings > Languages) it knows: with it in the party, words in them read plainly.</summary>
    public List<int> KnownLanguages { get; set; } = new();

    /// <summary>How it fights (Exult's attack mode - the combat behavior button on its paperdoll).</summary>
    public AttackMode AttackMode { get; set; } = AttackMode.Nearest;
    /// <summary>Ultima 6 projects only: its combat mode in the party (Command, Front, Rear, Flank, Berserk, Retreat, Assault; empty: Front). The avatar is always Command.</summary>
    public string U6CombatMode { get; set; } = string.Empty;
    /// <summary>Ultima 6 projects only: the highest level its When someone earns a level event has run for (so it runs once a level).</summary>
    public int U6LevelNoticed { get; set; }
    /// <summary>Exult's combat_protected (the halo on its paperdoll): the party's Protect fighters go after whoever attacks it. One at a time.</summary>
    public bool CombatProtected { get; set; }

    /// <summary>Real, persistent inventory - items carried, whether currently equipped in a slot or just sitting in the backpack. One list is the single source of truth for both; EquippedSlots below only records which slot (if any) each instance is assigned to.</summary>
    public List<InventoryItemInstance> Inventory { get; set; } = new();

    /// <summary>Maps a slot to the InventoryItemInstance.InstanceId currently equipped there - absent means that slot is empty. The item itself still lives in Inventory above; this is only the slot assignment.</summary>
    public Dictionary<EquipmentSlot, int> EquippedSlots { get; set; } = new();

    /// <summary>Real, confirmed new field - same exact real role as EquippedSlots, for this character's own custom slots instead of the fixed built-in list. Keyed by CustomEquipmentSlot.Id (never by its display Name, which can be renamed freely without orphaning whatever's equipped here).</summary>
    public Dictionary<int, int> CustomEquippedSlots { get; set; } = new();

    /// <summary>In play: the stat changes worn magic items made on this character (taken back exactly as each comes off), and the items whose On Equip has run.</summary>
    public List<AppliedMagic>? MagicAppliedRuntime { get; set; }
    public List<WornMagicItem>? MagicWornRuntime { get; set; }

    private int _nextInventoryInstanceId = 1;
    /// <summary>Never below the highest id already held: the counter isn't serialized, so after a load it would otherwise restart at 1 and hand out an id an item already has (two items then both show as in the same slot).</summary>
    public int GetNextInventoryInstanceId()
    {
        if (Inventory.Count > 0) _nextInventoryInstanceId = Math.Max(_nextInventoryInstanceId, Inventory.Max(i => i.InstanceId) + 1);
        return _nextInventoryInstanceId++;
    }
    public void SyncNextInventoryInstanceIdAfterLoad()
    {
        _nextInventoryInstanceId = Inventory.Count == 0 ? 1 : Inventory.Max(i => i.InstanceId) + 1;
    }

    /// <summary>Real, per-character paperdoll setup - body sprite plus each slot's own authored screen position, confirmed from Exult's own paperdoll.vga/paperdoll_info.txt model.</summary>
    public PaperdollDefinition Paperdoll { get; set; } = new();
}

/// <summary>Every PC defined in the project. Per spec, stored in .msrp, not a separate file.</summary>
/// <summary>How a character gets about: mammals walk, sea creatures swim, birds fly.</summary>
/// <summary>How a character gets about. Stationary: it never moves from where it is placed (a reaper, a tree that shoots lightning) - still a character: it talks, fights from where it stands, has its schedules' activities there.</summary>
public enum MovementKind { Land, Sea, Air, Stationary, Ghost }

public class CharacterDatabase
{
    public List<CharacterDefinition> Characters { get; set; } = new();
    private int _nextId = 1;

    public int GetNextId() => _nextId++;

    public void SyncNextIdAfterLoad()
    {
        _nextId = Characters.Count == 0 ? 1 : Characters.Max(c => c.Id) + 1;
    }
}

/// <summary>Something a creature (not human) may leave in its body: an object, how many, and the chance (0-100) it's there.</summary>
public class DeathPiece
{
    public int ObjectId { get; set; } = -1;
    public int Count { get; set; } = 1;
}

public class DeathDrop
{
    public int ObjectId { get; set; } = -1;
    public int Quantity { get; set; } = 1;
    public int Percent { get; set; } = 50;
}
