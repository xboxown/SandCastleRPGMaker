namespace SandcastleRpgMaker.Engine;

/// <summary>
/// A generic interactive object definition (a "type", not a placed instance).
/// This is the Ultima-7-style building block: nearly everything in the world
/// - items, food, containers, NPCs, furniture - is one of these, described by
/// behavior flags rather than being a hardcoded special case or a scripted
/// map tile. There is no fixed catalog size; ObjectDatabase holds however
/// many definitions you create.
/// </summary>
public class WorldObject
{
    /// <summary>Stable unique ID. Referenced by ObjectInstance and, later, by events/dialogue.</summary>
    public int Id { get; set; }

    /// <summary>The final edition: a Container object's settings (contents, locks, its kind of body...) - what the Container Editor held.</summary>
    public ContainerData? Container { get; set; }
    /// <summary>The final edition: a Book object's pages and words - what the Book Editor held.</summary>
    public BookData? Book { get; set; }
    /// <summary>The final edition: where an upgraded project's object came from ("Container:12", "Book:3") - for the upgrade's report and checks.</summary>
    public string? UpgradedFrom { get; set; }
    /// <summary>A piece that belongs to one Object Kit (that kit's id; 0: a free object) - the kit's own copy, shared with no other
    /// kit (the user, 2026-12-26: "they all need to be independent of each other" - Engine/ObjectKitModel.cs KitOwnership).</summary>
    public int OwnerKitId { get; set; }

    public string Name { get; set; } = "New Object";
    public string Description { get; set; } = string.Empty;

    /// <summary>Path to this object's icon/sprite image.</summary>
    public string IconPath { get; set; } = string.Empty;

    /// <summary>Can this object be picked up and carried?</summary>
    public bool IsPortable { get; set; } = true;

    /// <summary>
    /// Real, confirmed fix, per spec - closes the honest gap flagged
    /// earlier ("WorldObject has no real Volume field yet"). Confirmed
    /// directly against real Exult forum discussion of its own actual
    /// container mechanics - a real per-item Volume number is exactly
    /// what real Exult sums against a container's own capacity to decide
    /// what fits, the same real concept Book/Container already have via
    /// PlaceableItemBase's own Volume. Without this, a WorldObject always
    /// counted as taking up zero space in a container's own Starting
    /// Contents, so any number of them could be added there with no real
    /// limit ever applying at all - the real, concrete cause of items
    /// piling up far past a container's own stated Max Volume before the
    /// check ever caught anything. Same real default (0) as
    /// PlaceableItemBase's own Volume, for the same real reason - a
    /// newly-created one shouldn't silently claim space the designer
    /// never actually gave it.
    /// </summary>
    public double Volume { get; set; } = 0;

    /// <summary>Can multiple copies combine into one inventory slot (e.g. gold, arrows, food)?</summary>
    public bool IsStackable { get; set; } = false;

    /// <summary>Max stack size when IsStackable is true. 0 = unlimited.</summary>
    public int MaxStackSize { get; set; } = 0;

    /// <summary>Can this object hold other objects (bags, chests, barrels)?</summary>
    public bool IsContainer { get; set; } = false;

    /// <summary>Does clicking/using this object trigger interaction (open, talk, read, eat...)?</summary>
    public bool IsInteractable { get; set; } = true;

    /// <summary>Is this object a living NPC (has schedule/dialogue) rather than an inert item?</summary>
    public bool IsNpc { get; set; } = false;

    /// <summary>
    /// Can another object/item share this one's map cell at all - a key
    /// under a vase, a book on a book. Deliberately named differently from
    /// the existing IsStackable above (which is about inventory-slot
    /// combining, a completely different concept) to avoid the two silently
    /// colliding under one name. Engine-side only, same as PlaceableItemBase's
    /// own IsStackable/AllowElevation (Books, Weapons, Armor, Items) - the
    /// Map Editor and every other preview keep showing one object per cell.
    /// </summary>
    public bool IsCellStackable { get; set; } = false;

    /// <summary>Only meaningful when IsCellStackable is also true: does stacking raise this object's visual height (Z) above what is underneath it? A key under a vase is cell-stackable but NOT elevated. Objects piled on objects (crates, say) ARE elevated - each one added sits visibly higher than the one below it.</summary>
    public bool AllowCellElevation { get; set; } = false;

    /// <summary>Real, logical footprint and height in world units (8px each) - same principle as PlaceableItemBase's own SizeX/Y/Z, never derived from IconPath's own rendered pixel dimensions. SizeZ is what something resting on top of this object actually rests on top of.</summary>
    public int SizeX { get; set; } = 1;
    public int SizeY { get; set; } = 1;
    public int SizeZ { get; set; } = 1;

    /// <summary>Where the solid box sits relative to the sprite, in 8px world units (Exult tiles): 0,0 = centered under the sprite's bottom edge (the default anchor). Set by dragging the box in the size editor, or by Automated, so the box can line up with where the art actually stands.</summary>
    public int SolidOffsetX { get; set; }
    public int SolidOffsetY { get; set; }

    /// <summary>Real line-of-sight blocking, confirmed directly from Exult's own occlude.dat: a per-shape authored flag (walls, tall furniture, closed doors) that blocks visibility THROUGH it, independent of walkability - a locked gate can occlude sight without blocking movement, and vice versa.</summary>
    public bool Occludes { get; set; } = false;
    /// <summary>Sound passes through it though sight doesn't (a thin wall, a curtain, a hedge) - characters that hear (Character Editor).</summary>
    public bool SoundPasses { get; set; }

    /// <summary>Real collision, confirmed directly from Exult's own shape data as a genuinely separate flag from Occludes (is_solid(), distinct from occludes_flag) - blocks an actor from walking ONTO this object's tile at all, independent of whether it blocks sight. A locked gate can occlude sight without being solid, and a low hedge can be solid (blocking movement) without occluding sight.</summary>
    public bool IsSolid { get; set; } = false;

    /// <summary>A Tile that is part of the floor itself (Exult's terrain: painted before every object): always lies at its floor's own height, is drawn under everything on that floor - walls included - and never holds anything up or blocks anyone.</summary>
    public bool IsFloorTile { get; set; } = false;

    /// <summary>Real two-handed requirement, confirmed directly from Exult's own real ChangeLog ("make sure non-party members equip a shield if they have one and aren't using a two handed weapon") plus forum-documented ranged-weapon behavior (a sling needs a free hand to reload, so it's two-handed too, even though it isn't melee). When equipped in RightHand, this makes LeftHand unavailable while it's worn - see PaperdollWindow, not a separate "both hands" slot pretending to be two slots.</summary>
    public bool IsTwoHanded { get; set; } = false;

    /// <summary>How heavy one of it is (Exult stones). Counts toward what a party member can carry: 2 x Strength.</summary>
    public double Weight { get; set; } = 0;

    /// <summary>Older projects' Key/Lockpick setting - now part of Type (kept so they load; see ObjectDatabase.Upgrade).</summary>
    public ObjectUse UseAs { get; set; } = ObjectUse.Nothing;

    // ---------- Object Editor ----------

    /// <summary>What it is - chosen once in the Object Editor, then fixed (ObjectTypes.cs).</summary>
    public ObjectType Type { get; set; } = ObjectType.Junk;
    /// <summary>False only for a brand-new object whose type hasn't been picked yet.</summary>
    public bool TypeChosen { get; set; } = true;

    /// <summary>Its look, from the Sprite Editor (for a door: closed; for a light: unlit; for ammo/money: a single one). Older objects without one show IconPath.</summary>
    public string SpriteGroup { get; set; } = string.Empty;
    public string SpriteName { get; set; } = string.Empty;

    public int Price { get; set; }
    /// <summary>The character it belongs to (-1 = nobody): they and their faction react to its theft or destruction.</summary>
    public int BelongToId { get; set; } = -1;
    public int FactionId { get; set; } = -1;

    /// <summary>Exult object hit points (0 = can't be destroyed, like most of Exult's objects).</summary>
    public int HitPoints { get; set; }
    /// <summary>Each blow is reduced by 1 to this much (not in Exult).</summary>
    public int Defense { get; set; }
    /// <summary>A steel door, an iron grate...: blows never hurt it, whatever its hit points.</summary>
    public bool CannotBeDestroyed { get; set; }
    /// <summary>A weapon or armour's noise (the user, 2026-12-29): worn or held, its wearer walking is heard this many tiles further
    /// off by anyone who hears (Character Editor > It hears). 0: silent. Ultima 6, 7 and 8.</summary>
    public int NoiseTiles { get; set; }
    /// <summary>Things on it (the user, 2026-12-29 - a hook with meat on it, a rack with swords): spots on its picture where other things
    /// sit; Get takes the top one off, Drop / Use puts one on a spot that takes it. Any object type. Empty: nothing sits on it.</summary>
    public List<ThingSpot> ThingSpots { get; set; } = new();
    /// <summary>A pressure plate: Advance IF > Weight on an object lists only these.</summary>
    public bool IsPressurePlate { get; set; }
    public int DestroyedSoundResourceId { get; set; } = -1;

    /// <summary>Junk only: its frames are states, not an animation (a bed cover: frame 1 made, frame 2 turned down).</summary>
    public bool FramesAreStates { get; set; }

    public DoorSettings Door { get; set; } = new();
    public LightSettings Light { get; set; } = new();
    public BundleSettings Bundle { get; set; } = new();
    public AmmoSettings Ammo { get; set; } = new();
    public WeaponSettings Weapon { get; set; } = new();
    public ArmorSettings Armor { get; set; } = new();
    /// <summary>A weapon's or armor's magic while worn or held (Object Editor > Weapon / Armor > Magic).</summary>
    public MagicSettings Magic { get; set; } = new();
    public MoneySettings Money { get; set; } = new();
    public FurnitureSettings Furniture { get; set; } = new();
    /// <summary>A piece of a vehicle (Object Editor > Vehicle part): what it's for in it.</summary>
    public VehiclePartRole VehicleRole { get; set; }
    /// <summary>Its look facing each way, as a vehicle turns (Exult's rotated frames); built facing South. Facing East or West it's turned a quarter: its width and depth swap.</summary>
    public Dictionary<SpriteDirection, SpriteLink> TurnLooks { get; set; } = new();
    /// <summary>A wheel's or draft animal's look while the vehicle moves (an animation).</summary>
    public SpriteLink MovingLook { get; set; } = new();
    public TrapSettings Trap { get; set; } = new();
    public WindowSettings Window { get; set; } = new();
    /// <summary>Ultima 6 mode's Vehicle type (list item 64).</summary>
    public RideSettings Ride { get; set; } = new();
    public PlantSettings Plant { get; set; } = new();
    public KeychainSettings Keychain { get; set; } = new();
    public SextantSettings Sextant { get; set; } = new();
    public MapSettings MapPicture { get; set; } = new();
    public FoodSettings Food { get; set; } = new();
    public PotionSettings Potion { get; set; } = new();
    public GlassSettings Glass { get; set; } = new();
    public SpellbookSettings Spellbook { get; set; } = new();
    public UseableSettings Useable { get; set; } = new();
    public LeverSettings Lever { get; set; } = new();
    public StairsSettings Stairs { get; set; } = new();
    public WallSettings Wall { get; set; } = new();
    public RoofSettings Roof { get; set; } = new();
    public ClockSettings Clock { get; set; } = new();
    public ToolSettings Tool { get; set; } = new();
    public CraftingSettings Crafting { get; set; } = new();
    public InstrumentSettings Instrument { get; set; } = new();
    public KiteSettings Kite { get; set; } = new();
    public ExplosiveSettings Explosive { get; set; } = new();
    /// <summary>A projectile's flight (a fireball, a dart).</summary>
    public ProjectileSettings Projectile { get; set; } = new();
    public BedrollSettings Bedroll { get; set; } = new();
    public LiquidContainerSettings Liquid { get; set; } = new();
    /// <summary>Type Custom: its Object Kit - the pieces, tiles, events and spawn points glued into it (Engine/ObjectKitModel.cs).</summary>
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingNull)]
    public ObjectKitSettings? Kit { get; set; }

    /// <summary>A liquid source (Exult's well, water trough): a liquid container used on it is filled with this liquid (a liquid Food's id). -1 = not a source.</summary>
    public int LiquidSourceId { get; set; } = -1;

    /// <summary>The paperdoll it opens when double-clicked (PaperDoll Editor; -1 = none), as Exult's objects open their gumps.</summary>
    public int DollDesignId { get; set; } = -1;

    /// <summary>The Object Editor folder it's kept in (-1 = none) - for finding it only; it works the same anywhere.</summary>
    public int FolderId { get; set; } = -1;
    /// <summary>Worn on a Serpent Isle-style paperdoll: its picture on the body (Object Editor > Worn on the body).</summary>
    public WornLookSettings Worn { get; set; } = new();

    /// <summary>Its events (Object Editor > Event), as books and containers have.</summary>
    public List<BookEventPage> EventPages { get; set; } = new();
    public List<VariableDefinition> LocalVariables { get; set; } = new();
    private int _nextLocalVariableId = 1;
    public int GetNextLocalVariableId() => _nextLocalVariableId++;
    public void SyncLocalVariableIdAfterLoad() => _nextLocalVariableId = LocalVariables.Count == 0 ? 1 : LocalVariables.Max(v => v.Id) + 1;

    /// <summary>The name it goes by in play: a burnt-out light is "Spent ..." (as Ultima VII's "spent torch").</summary>
    public string DisplayName(bool spent = false) => !spent ? Name : Type switch
    {
        ObjectType.LightSource => $"Spent {Name.ToLowerInvariant()}",
        ObjectType.Window => $"Broken {Name.ToLowerInvariant()}",
        ObjectType.UseableObject => $"Used {Name.ToLowerInvariant()}",
        _ => Name
    };
}

/// <summary>What double-clicking an object does in play.</summary>
public enum ObjectUse
{
    Nothing,
    /// <summary>Locks or unlocks a container whose Required Key it is.</summary>
    Key,
    /// <summary>Tries to pick a locked container's lock; breaks on a failure.</summary>
    Lockpick
}

/// <summary>
/// A placed occurrence of a WorldObject on the map (or inside a container).
/// Keeping the definition (WorldObject) separate from the placement
/// (ObjectInstance) is what lets one "torch" or "goblin" definition be
/// placed hundreds of times without duplicating its data.
/// </summary>
/// <summary>A circle of spells added after Exult's nine: its number (9 and up), name, and the Level needed to cast from it.</summary>
public class SpellCircle
{
    public int Number { get; set; } = 9;
    public string Name { get; set; } = "Ninth Circle";
    public int LevelNeeded { get; set; } = 9;
}

public class ObjectInstance : IHasDollState
{
    public int ObjectId { get; set; }

    /// <summary>Map tile position. Ignored if ContainerInstanceId is set (i.e. it's inside something).</summary>
    public int X { get; set; }
    public int Y { get; set; }

    /// <summary>How many (for stackable objects). 1 for non-stackable.</summary>
    public int Quantity { get; set; } = 1;

    /// <summary>If this instance is sitting inside a container instance, this holds that instance's InstanceId. -1 = on the map, not in a container.</summary>
    public int ContainerInstanceId { get; set; } = -1;

    /// <summary>Unique id for this specific placed instance, so containers can reference their contents.</summary>
    public int InstanceId { get; set; }

    /// <summary>
    /// Real, logical elevation/lift level - Ultima 7-style, per spec: NOT
    /// derived from sprite pixel height, NOT recomputed fresh every
    /// render from list order. Genuine, persistent world state - set once
    /// on placement/drop based on what it's landing on and whether it
    /// allows elevation, and only ever changed again by a real settle
    /// pass when whatever was supporting it is removed. 0 is ground level.
    /// </summary>
    public int Z { get; set; } = 0;

    /// <summary>Sub-tile placement, in 8px world units, purely additive on top of X/Y - see PlacedItemInstance's own OffsetX/Y for the full rationale (never a reinterpretation of X/Y, so existing saved maps are unaffected).</summary>
    public int OffsetX { get; set; } = 0;
    public int OffsetY { get; set; } = 0;

    /// <summary>Put underneath (Map Editor, Free Placement): it lies on the floor under whatever is over it (under a table), holds nothing up, and is drawn below what it's under. Picked up and put down again in play, it's an ordinary thing again.</summary>
    public bool LiesUnder { get; set; }

    /// <summary>
    /// Hangs on the wall (Map Editor, Free Placement - this placed copy only, off
    /// by default): a shield, a painting, a wall torch. It stays exactly where it
    /// was put, at its height, never falls, holds nothing up and doesn't block the
    /// way - as in Exult, where things stay at the lift they were placed at. It's
    /// still the same object: picked up, a hung shield is a shield to wear, and
    /// put down again it's an ordinary thing.
    /// </summary>
    public bool HangsOnWall { get; set; }

    /// <summary>
    /// Stays where it's put (Map Editor, Free Placement - this placed copy only, off by default): a potion on top of a
    /// cabinet, a dagger on a shelf. It acts exactly as a thing hung on the wall - stuck where it was put, at its height,
    /// drawn over what it's on, in nobody's way, holding nothing up - except that the player reaches it over whatever it's
    /// stuck in or on, so it can be used and picked up (put down again by hand, it's an ordinary thing).
    /// </summary>
    public bool StaysPut { get; set; }

    /// <summary>A piece of a wall set (Wall Designer), split from it when the game starts: it stays at the height it was designed at (never falls), and is otherwise its own object - a wall, a window, a door.</summary>
    public bool WallSetPiece { get; set; }

    /// <summary>Map Editor only: the wall kit (Mode > Wall Plot) this piece was drawn with - 0 = none. In play it is an ordinary object.</summary>
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingDefault)]
    public int WallKitId { get; set; }
    /// <summary>Map Editor only: a door, window or wall set put into a drawn wall (Wall Plot) - it stays when the pieces round it change.</summary>
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingDefault)]
    public bool WallKitFixed { get; set; }

    /// <summary>A wall-kit wall cell that faces north / west (the straight's other face - a room's bottom or right wall).</summary>
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingDefault)]
    public bool WallKitReverse { get; set; }

    /// <summary>Which way it faces (chairs, beds) - set in the Map Editor.</summary>
    public SpriteDirection Facing { get; set; } = SpriteDirection.South;
    /// <summary>In play: the vehicle (VehicleState.Id) this is a piece of; 0 = none.</summary>
    public int VehicleStateId { get; set; }
    /// <summary>In play: a piece of an Object Kit's body - the InstanceId of the Custom object it is part of (0: none). It acts with the whole (ObjectKitBuilder).</summary>
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingDefault)]
    public int KitBodyId { get; set; }
    /// <summary>In play: the piece's place in its body (ObjectKitBuilder) - its state is kept by it while the body is carried.</summary>
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingDefault)]
    public int KitIndex { get; set; }
    /// <summary>Pixels past OffsetX / OffsetY (0-7): an Object Kit's pieces sit exactly where they were glued.</summary>
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingDefault)]
    public int FineX { get; set; }
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingDefault)]
    public int FineY { get; set; }
    /// <summary>A Custom object (Object Kit) taken off the map: its pieces' states (open, locked, lit, contents, hit points), to build it again as it was.</summary>
    [System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingNull)]
    public string? KitStateRuntime { get; set; }

    /// <summary>Map Editor overrides of the object's starting state (null = as the Object Editor says).</summary>
    public bool? StartsOpen { get; set; }
    public bool? StartsLocked { get; set; }
    public bool? StartsLit { get; set; }

    // ---------- Live state in play (the game's own copy of the map; null/0 until something changes it) ----------
    public bool? IsOpenRuntime { get; set; }
    public bool? IsLockedRuntime { get; set; }
    public bool? IsLitRuntime { get; set; }
    /// <summary>Change Object Look: the sprite it shows now ("group/name"), null = its own.</summary>
    public string? LookOverrideRuntime { get; set; }
    /// <summary>Game minutes of burning left (light sources), -1 = not started counting.</summary>
    public double BurnLeftRuntime { get; set; } = -1;
    public bool IsSpentRuntime { get; set; }
    /// <summary>Hit points left once struck (-1 = untouched).</summary>
    public int HitPointsRuntime { get; set; } = -1;

    // ---- The final edition: what a placed container or book kept on the map (PlacedItemInstance's) ----
    /// <summary>A placed Container's things (null: not a container, or none placed in it).</summary>
    public List<InventoryItemInstance>? Contents { get; set; }

    public bool? IsMagicLockedRuntime { get; set; }
    /// <summary>A placed container's own things kept apart (PlacedItemInstance.OwnContents).</summary>
    public List<InventoryItemInstance>? OwnContents { get; set; }
    /// <summary>This placed container's own lock (the user, 2026-12-29 - Map Editor > right-click; Ultima 5 to 8): the key that opens
    /// it (an object's id; -1 none fits) and how hard it is to pick (0: it can't be picked). Null: as its kind in the Object Editor.</summary>
    public int? OwnKeyItemId { get; set; }
    public int? OwnPickLockDifficulty { get; set; }
    /// <summary>What sits on each of its kind's spots now (an object's id; -1 nothing) - this placed one's own (Map Editor, then play).
    /// Null: as its kind starts (each spot's Starts With).</summary>
    public List<int>? OnSpots { get; set; }
    /// <summary>Each spot's thing now: its own, else its kind's starting ones.</summary>
    public List<int> SpotsNow(WorldObject kind) => OnSpots is { } own && own.Count == kind.ThingSpots.Count ? own : kind.ThingSpots.Select(s => s.StartsWith).ToList();

    /// <summary>Frame shown, for objects whose frames are states (a bed cover).</summary>
    public int FrameRuntime { get; set; }
    /// <summary>A trap that has gone off (one-shot), or is revealed.</summary>
    public bool TrapSprungRuntime { get; set; }

    // ---------- Build 248 types: set in the Map Editor ----------
    /// <summary>A plant's starting growth stage (null = the first).</summary>
    public int? StartStage { get; set; }
    /// <summary>A liquid container's starting liquid (a liquid Food's id; null = as the Object Editor says; -1 = empty).</summary>
    public int? StartsFullOfId { get; set; }
    /// <summary>A lever's links: the InstanceIds of the placed objects it works.</summary>
    public List<int> LinkedInstanceIds { get; set; } = new();
    /// <summary>A ladder's destination cell and lift (-1 = none set).</summary>
    public int DestinationX { get; set; } = -1;
    public int DestinationY { get; set; } = -1;
    public int DestinationLift { get; set; }

    // ---------- Build 248 types: live state in play ----------
    /// <summary>Game minutes a plant has grown since its last stage.</summary>
    public double GrowMinutesRuntime { get; set; }
    /// <summary>A keychain's keys (Key object ids); null until play starts (then its Starting Keys).</summary>
    public List<int>? KeyIdsRuntime { get; set; }
    /// <summary>Uses left (-1 = not counting yet: as many as its Charges).</summary>
    public int ChargesRuntime { get; set; } = -1;
    /// <summary>What a liquid container holds now (a liquid Food's id; -1 = empty; null = not set yet).</summary>
    public int? LiquidIdRuntime { get; set; }
    /// <summary>Its own paperdoll as it is now (PaperDoll Editor; null = never opened) - every placed copy keeps its own, and it goes with it when carried.</summary>
    public DollState? DollRuntime { get; set; }
    /// <summary>Seconds left on a lit fuse (-1 = not lit).</summary>
    public double FuseRuntime { get; set; } = -1;
    /// <summary>Who this one belongs to in play, over its Object Editor Belong To (a dish a waiter served: the customer's). -1 = as the Object Editor says.</summary>
    public int OwnerIdRuntime { get; set; } = -1;
    /// <summary>A weapon's or armor's curse and enchantments, carried with it when it's put down (see InventoryItemInstance).</summary>
    public bool? CursedRuntime { get; set; }
    public List<MagicBonus>? EnchantsRuntime { get; set; }
    /// <summary>Who this placed copy belongs to (Map Editor, right-click > Belongs to): Mary's loom, Tom's shears. Over the Object Editor's Belong To; -1 = as the Object Editor says. Workers use their own things first.</summary>
    public int BelongsToId { get; set; } = -1;
}

/// <summary>
/// The full catalog of object definitions for a project. Dynamic list, no
/// cap on how many object types you can define.
/// </summary>
/// <summary>A folder of the Object Editor's list (and the Map Editor's Objects tab).</summary>
public class ObjectFolder
{
    public int Id { get; set; }
    public string Name { get; set; } = "New Folder";
}

public class ObjectDatabase
{
    public List<WorldObject> Objects { get; set; } = new();
    /// <summary>Folders the objects are kept in (Object Editor > New Folder) - organisation only.</summary>
    public List<ObjectFolder> Folders { get; set; } = new();
    public int NextFolderId() => Folders.Count == 0 ? 1 : Folders.Max(f => f.Id) + 1;
    /// <summary>Custom effects (Object Editor > Add Custom Stat), shared by every potion, food, spell and useable object.</summary>
    public List<CustomEffect> CustomEffects { get; set; } = new();
    public int NextCustomEffectId() => CustomEffects.Count == 0 ? 1 : CustomEffects.Max(c => c.Id) + 1;
    /// <summary>Staircases made in the Staircase Designer; a Stairs object links to one.</summary>
    public List<StairDesign> StairDesigns { get; set; } = new();
    public int NextStairDesignId() => StairDesigns.Count == 0 ? 1 : StairDesigns.Max(s => s.Id) + 1;
    /// <summary>Wall sets made in the Wall Designer (a wall with a window, a doorway); a Wall object links to one.</summary>
    public List<WallDesign> WallDesigns { get; set; } = new();
    public int NextWallDesignId() => WallDesigns.Count == 0 ? 1 : WallDesigns.Max(s => s.Id) + 1;
    /// <summary>Wall kits (Tools > Wall Kits): which piece goes where when walls are drawn in the Map Editor (Mode > Wall Plot).</summary>
    public List<WallKit> WallKits { get; set; } = new();
    public int NextWallKitId() => WallKits.Count == 0 ? 1 : WallKits.Max(k => k.Id) + 1;
    /// <summary>Mountain kits (Tools > Mountain Kits; Mode > Mountain Plot) - tiles, saved with the objects as the wall kits are.</summary>
    public List<MountainKit> MountainKits { get; set; } = new();
    public int NextMountainKitId() => MountainKits.Count == 0 ? 1 : MountainKits.Max(k => k.Id) + 1;
    /// <summary>Tile kits (Tools > Tile Kits; Mode > Tile Plot - Engine/TileKitModel.cs): water and shores, roads, cliffs.</summary>
    public List<TileKit> TileKits { get; set; } = new();
    /// <summary>Circles added after Exult's nine (Linear, First to Eighth - fixed): Ninth, Necromancy... numbered 9 and up.</summary>
    public List<SpellCircle> CustomCircles { get; set; } = new();

    /// <summary>A circle's name: Exult's nine, or one of yours.</summary>
    public string CircleName(int circle) => circle switch
    {
        0 => "Linear", 1 => "First Circle", 2 => "Second Circle", 3 => "Third Circle", 4 => "Fourth Circle",
        5 => "Fifth Circle", 6 => "Sixth Circle", 7 => "Seventh Circle", 8 => "Eighth Circle",
        _ => CustomCircles.FirstOrDefault(c => c.Number == circle)?.Name ?? $"Circle {circle}"
    };

    /// <summary>The Level a caster needs for a circle: its number (Exult), or what a circle of yours says.</summary>
    public int LevelForCircle(int circle) => circle <= 8 ? circle : CustomCircles.FirstOrDefault(c => c.Number == circle)?.LevelNeeded ?? circle;

    /// <summary>Paperdolls made in the PaperDoll Editor; an object opens one (WorldObject.DollDesignId).</summary>
    public List<DollDesign> DollDesigns { get; set; } = new();
    public int NextDollDesignId() => DollDesigns.Count == 0 ? 1 : DollDesigns.Max(d => d.Id) + 1;

    private int _nextId = 1;

    public WorldObject CreateNew()
    {
        // (issues.odt 2026-12-29: objects added since the last load - the upgrade, kits' pieces, Paste - took ids past the counter;
        // a new one then shared an id - the crowbar became a cannon. Always above every id there is.)
        if (Objects.Count > 0) _nextId = Math.Max(_nextId, Objects.Max(o => o.Id) + 1);
        var obj = new WorldObject { Id = _nextId++, Name = $"Object {_nextId - 1}" };
        Objects.Add(obj);
        return obj;
    }

    /// <summary>Objects that ended up sharing one id (the bug above, before b1082): every one but the first gets a new id of its own
    /// (what is placed on maps keeps pointing at the first). What was renumbered, for the editor to say.</summary>
    public List<string> RepairSharedIds()
    {
        var done = new List<string>();
        foreach (var g in Objects.GroupBy(o => o.Id).Where(g => g.Count() > 1).ToList())
            foreach (var extra in g.Skip(1))
            {
                int fresh = Objects.Max(o => o.Id) + 1;
                done.Add($"\"{extra.Name}\" shared id {extra.Id} with \"{g.First().Name}\" - now id {fresh}");
                extra.Id = fresh;
                if (extra.Container is { } c) c.Id = fresh;
                if (extra.Book is { } b) b.Id = fresh;
            }
        LastRepairs = done;
        return done;
    }
    [System.Text.Json.Serialization.JsonIgnore] public List<string> LastRepairs { get; private set; } = new();

    /// <summary>Recomputes _nextId after a Load, so newly created objects never collide with loaded ones.</summary>
    public void SyncNextIdAfterLoad()
    {
        RepairSharedIds();
        _nextId = Objects.Count == 0 ? 1 : Objects.Max(o => o.Id) + 1;
        Upgrade();
    }

    /// <summary>Objects saved before types existed: a Key or Lockpick (Use As) becomes that type; everything else is Junk. Local variable counters are re-synced.</summary>
    public void Upgrade()
    {
        foreach (var obj in Objects)
        {
            if (obj.UseAs == ObjectUse.Key) obj.Type = ObjectType.Key;
            else if (obj.UseAs == ObjectUse.Lockpick) obj.Type = ObjectType.Lockpick;
            obj.UseAs = ObjectUse.Nothing; // Type says it now
            if (obj.Type == ObjectType.Roof) { obj.Type = ObjectType.Tile; obj.IsSolid = true; obj.SizeZ = Math.Max(1, obj.SizeZ); } // build 263: a roof is a solid Tile
            obj.SyncLocalVariableIdAfterLoad();
            while (obj.Bundle.Levels.Count < 8) obj.Bundle.Levels.Add(new SpriteLink());
        }
    }
}

/// <summary>A spot on an object where a thing sits (WorldObject.ThingSpots): the thing's picture's top-left on the object's picture (its
/// pixels), what may go there (objects' ids; empty = anything) and what is there when the game starts (-1 nothing).</summary>
public class ThingSpot
{
    public int X { get; set; }
    public int Y { get; set; }
    public List<int> Accepts { get; set; } = new();
    public int StartsWith { get; set; } = -1;
    public bool Takes(int objectId) => objectId >= 0 && (Accepts.Count == 0 || Accepts.Contains(objectId));
}
