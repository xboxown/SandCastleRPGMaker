namespace SandcastleRpgMaker.Engine;

/// <summary>
/// What an object is. Chosen once in the Object Editor, then fixed - it
/// decides which settings the object has and what double-clicking it does.
/// (To change it, delete the object and make a new one.)
/// </summary>
public enum ObjectType
{
    /// <summary>Picked up, carried, identified - does nothing when used, unless its events do.</summary>
    Junk,
    /// <summary>Flat, no gravity (it stays at its height). Not solid: on the floor, no collision; its events fire when someone steps on it, uses it, or drops something on it. Solid: a floor or a ceiling - walked on, and over someone's head it counts as being inside (Exult).</summary>
    Tile,
    /// <summary>Always solid, can't be moved; drawn in front of or behind whoever walks by it exactly as Exult does.</summary>
    Wall,
    /// <summary>Opens and closes; can be locked (key, lockpick); NPCs open unlocked doors in their way and close them behind them.</summary>
    Door,
    /// <summary>Lit and put out by double-clicking; lights up the night; can burn out ("Spent ...").</summary>
    LightSource,
    /// <summary>Stacks of up to 100, drawn by how many there are (Exult's quantity frames).</summary>
    Ammo,
    /// <summary>Stacks of up to 100, drawn by how many there are; worth its currency's value.</summary>
    Money,
    /// <summary>Somewhere to sit: one or more seats, facing the chair's direction.</summary>
    Chair,
    /// <summary>Somewhere to sleep: one or more places to lie, with a cover drawn over the sleeper.</summary>
    Bed,
    /// <summary>Hurts (and can poison, sleep or paralyze) whoever steps on it.</summary>
    Trap,
    /// <summary>Locks and unlocks the containers and doors it is the key of.</summary>
    Key,
    /// <summary>Tries to pick a lock; breaks when it fails.</summary>
    Lockpick,

    // ---- Added in build 248 (appended, so saved projects keep their numbers) ----

    /// <summary>Solid like a wall, but you can see through it; may have shutters that open, and glass that breaks.</summary>
    Window,
    /// <summary>Grows through its stage pictures with the game clock; ripe, it can be harvested for produce.</summary>
    Plant,
    /// <summary>Exult's keyring: holds keys and opens whatever any of them fits.</summary>
    Keychain,
    /// <summary>Tells where you are in degrees (Exult's coordinates), and lets a map show your position.</summary>
    Sextant,
    /// <summary>Double-click to look at it: its picture fills the screen (with your position, if the party has a sextant).</summary>
    Map,
    /// <summary>Eaten by whoever you click (Exult's food): fills them up by its nutrition.</summary>
    Food,
    /// <summary>Drunk by whoever you click: heals, cures, poisons, puts to sleep... (its effects).</summary>
    Potion,
    /// <summary>Glass, vases, bottles: shatters when struck (or dropped), leaving shards if you like.</summary>
    BreakableGlass,
    /// <summary>A book of spells, by circle: cast with mana and reagents (Exult's spellbook).</summary>
    Spellbook,
    /// <summary>Runs its events and effects when used - magic scrolls, wands, one-off items; can have charges.</summary>
    UseableObject,
    /// <summary>A lever, switch or button: flips on and off, and works the doors, lights and other things it's linked to.</summary>
    Lever,
    /// <summary>Stairs you walk up a step at a time, or a ladder that takes you up or down to another spot.</summary>
    Stairs,
    /// <summary>No longer used (build 263): a solid Tile is a floor or a roof, and anything solid overhead counts as being inside, as Exult. Kept only so older projects load - such objects become solid Tiles.</summary>
    Roof,
    /// <summary>Double-click to see the time (Exult's pocketwatch); a sundial only by day.</summary>
    Clock,
    /// <summary>A hammer, scythe, shears...: used on plants and crafting stations that need it.</summary>
    Tool,
    /// <summary>An anvil, millstone, loom, oven...: turns ingredients into something new (its recipes).</summary>
    CraftingStation,
    /// <summary>A lute, harp, harpsichord: double-click to play a tune.</summary>
    MusicalInstrument,
    /// <summary>A powder keg: lit or struck, it blows up, hurting and breaking what's around it.</summary>
    Explosive,
    /// <summary>Laid out to sleep the night through: the party rests, heals and gets hungry.</summary>
    Bedroll,
    /// <summary>Spell ingredients (black pearl, garlic...): stack up to 100; spells use them up.</summary>
    Reagent,
    /// <summary>A table, counter, shelf or altar: solid, and things put on it rest on top.</summary>
    Table,
    /// <summary>A bucket, bottle or cauldron: filled at a source (a well, a trough) and drunk, poured or emptied.</summary>
    LiquidContainer,
    /// <summary>A fireball, a lightning bolt, a dart: a real object flying across the map (shot by a trap) - it hurts whoever it hits; too heavy to pick up.</summary>
    Projectile,

    // ---- Added in build 308 ----

    /// <summary>Wielded to fight (Exult's Weapon_info): hand to hand, thrown or ranged; ammo, charges (a magic staff) or itself thrown; damage, damage type and powers.</summary>
    Weapon,
    /// <summary>Worn in its slot (Exult's Armor_info): armor points that soften every blow, and damage types it makes its wearer immune to.</summary>
    Armor,
    /// <summary>A kite: double-clicked it really goes up, floors above the ground and out of reach, stays up a while and comes down.</summary>
    Kite,

    // ---- Added in build 766 ----

    /// <summary>Ultima 6 mode (list item 64): a ship, a skiff, a raft, a balloon, a horse - one object boarded with Use: it carries the party on land, water or through the air, its looks turning the way it goes.</summary>
    Vehicle,

    // ---- Added in build 887 ----

    /// <summary>Ultima 6, 7 and 8: an object built in its Object Kit from other objects glued together freely - one body with its own name, price, weight, look and events (Engine/ObjectKitModel.cs).</summary>
    Custom,

    // ---- The final edition (2026-12-25): Containers and Books are objects - FINAL-EDITION-PLAN.md ----

    /// <summary>A container (a chest, a bag, a barrel, a body): its settings in WorldObject.Container (what was the Container Editor's).</summary>
    Container,
    /// <summary>A book (a scroll, a sign, a note): its pages in WorldObject.Book (what was the Book Editor's).</summary>
    Book
}

public static class ObjectTypes
{
    /// <summary>Every type, in the order the Object Editor lists them.</summary>
    public static readonly ObjectType[] All =
    {
        ObjectType.Junk, ObjectType.Tile, ObjectType.Wall, ObjectType.Door, ObjectType.LightSource, ObjectType.Ammo,
        ObjectType.Money, ObjectType.Chair, ObjectType.Bed, ObjectType.Trap, ObjectType.Key, ObjectType.Lockpick,
        ObjectType.Window, ObjectType.Plant, ObjectType.Keychain, ObjectType.Sextant, ObjectType.Map, ObjectType.Food,
        ObjectType.Potion, ObjectType.BreakableGlass, ObjectType.Spellbook, ObjectType.UseableObject, ObjectType.Lever,
        ObjectType.Stairs, ObjectType.Clock, ObjectType.Tool, ObjectType.CraftingStation,
        ObjectType.MusicalInstrument, ObjectType.Explosive, ObjectType.Bedroll, ObjectType.Reagent, ObjectType.Table,
        ObjectType.LiquidContainer, ObjectType.Projectile, ObjectType.Weapon, ObjectType.Armor, ObjectType.Kite, ObjectType.Vehicle, ObjectType.Custom,
        ObjectType.Container, ObjectType.Book
    };

    public static string Name(ObjectType type) => type switch
    {
        ObjectType.LightSource => "Light Source",
        ObjectType.Lockpick => "Picklock",
        ObjectType.BreakableGlass => "Breakable Glass",
        ObjectType.UseableObject => "Useable Object",
        ObjectType.Lever => "Lever / Switch / Button",
        ObjectType.Stairs => "Stairs / Ladder",
        ObjectType.CraftingStation => "Crafting Station",
        ObjectType.MusicalInstrument => "Musical Instrument",
        ObjectType.Table => "Table / Surface",
        ObjectType.LiquidContainer => "Liquid Container",
        ObjectType.Custom => "Custom (Object Kit)",
        _ => type.ToString()
    };

    /// <summary>Whether the type stacks into quantities with bundle pictures (Ammo, Money).</summary>
    public static bool IsBundle(ObjectType type) => type is ObjectType.Ammo or ObjectType.Money or ObjectType.Lockpick;

    /// <summary>Things that can't be broken by blows (no Durability): plants, food, potions, reagents, keys...</summary>
    public static bool CanBeBroken(ObjectType type) => type is not (ObjectType.Plant or ObjectType.Food or ObjectType.Potion or ObjectType.Reagent
        or ObjectType.Key or ObjectType.Lockpick or ObjectType.Keychain or ObjectType.Ammo or ObjectType.Money or ObjectType.Tile or ObjectType.Wall
        or ObjectType.Roof or ObjectType.Stairs or ObjectType.Sextant or ObjectType.Map or ObjectType.Spellbook or ObjectType.Projectile);

    /// <summary>Always solid and drawn by Exult's wall rule (Game_object::compare): walls, doors and windows.</summary>
    public static bool IsWallLike(ObjectType type) => type is ObjectType.Wall or ObjectType.Door or ObjectType.Window;

    /// <summary>Types that stack into quantities (up to 100) without bundle pictures: reagents (and food, as Ultima VII's garlic).</summary>
    public static bool StacksByDefault(ObjectType type) => type is ObjectType.Reagent;

    /// <summary>
    /// Exult's quantity frames (objs.cc modify_quantity, "Verified"): 1 to 6
    /// each have their own picture, 7-12 share one, 13 and up share the last.
    /// Returns the bundle level 0-7 for a quantity.
    /// </summary>
    public static int BundleLevel(int quantity) => quantity > 12 ? 7 : quantity > 6 ? 6 : Math.Max(0, quantity - 1);

    /// <summary>What each bundle level stands for, for editors and guides.</summary>
    public static readonly string[] BundleLevelNames = { "1", "2", "3", "4", "5", "6", "7 - 12", "13 or more" };

    /// <summary>Exult's MAX_QUANTITY: the most one stack can hold.</summary>
    public const int MaxQuantity = 100;

    /// <summary>Sensible starting settings for a type the moment it is chosen (the designer can change them).</summary>
    public static void ApplyDefaults(WorldObject obj)
    {
        switch (obj.Type)
        {
            case ObjectType.Tile:
                obj.IsPortable = false;      // "Too heavy" ticked by default
                obj.IsSolid = false;         // no collision at all
                obj.Occludes = false;
                obj.SizeZ = 0;               // flat, at floor level
                break;
            case ObjectType.Wall:
                obj.IsPortable = false;
                obj.IsSolid = true;          // always an obstacle
                obj.Occludes = true;
                obj.SizeZ = Math.Max(obj.SizeZ, 5); // a storey high (Exult: 5 lifts a floor)
                break;
            case ObjectType.Door:
                obj.IsPortable = false;
                obj.IsSolid = true;          // while closed
                obj.Occludes = true;
                obj.SizeZ = Math.Max(obj.SizeZ, 5);
                obj.HitPoints = 6;           // Exult: a door without a key has 6 HP
                break;
            case ObjectType.Bed:
                obj.IsPortable = false;
                obj.IsSolid = true;
                break;
            case ObjectType.Chair:
                obj.IsSolid = true;
                break;
            case ObjectType.Ammo:
            case ObjectType.Money:
            case ObjectType.Lockpick:
                obj.IsStackable = true;
                obj.MaxStackSize = MaxQuantity;
                break;
            case ObjectType.Trap:
                obj.IsSolid = false;
                obj.SizeZ = 0;
                break;
            case ObjectType.Projectile:
                obj.IsPortable = false; // flying: too heavy to pick up
                obj.IsSolid = false;
                obj.SizeZ = 1;
                break;
            case ObjectType.Window:
                obj.IsPortable = false;
                obj.IsSolid = true;          // you can't climb through it
                obj.Occludes = false;        // but you can see through it
                obj.SizeZ = Math.Max(obj.SizeZ, 5);
                break;
            case ObjectType.Plant:
                obj.IsPortable = false;
                obj.IsSolid = false;
                break;
            case ObjectType.Keychain:
                obj.FramesAreStates = true;  // Exult: the keyring's frame shows how many keys (0-4)
                break;
            case ObjectType.BreakableGlass:
                obj.HitPoints = 1;           // one blow shatters it
                break;
            case ObjectType.Lever:
                obj.IsPortable = false;
                break;
            case ObjectType.Stairs:
                obj.IsPortable = false;
                obj.IsSolid = true;
                obj.SizeY = Math.Max(obj.SizeY, 4);
                obj.SizeZ = Math.Max(obj.SizeZ, 4); // four steps of 1 lift - Exult's stairs rise a lift a step
                break;
            case ObjectType.Roof:
                obj.IsPortable = false;
                obj.IsSolid = true;          // you can walk on a roof (stairs up to it)
                obj.SizeZ = 1;
                break;
            case ObjectType.CraftingStation:
                obj.IsPortable = false;
                obj.IsSolid = true;
                obj.SizeZ = Math.Max(obj.SizeZ, 2);
                break;
            case ObjectType.Explosive:
                obj.HitPoints = 1;
                obj.IsSolid = true;
                break;
            case ObjectType.Reagent:
                obj.IsStackable = true;
                obj.MaxStackSize = MaxQuantity;
                break;
            case ObjectType.Table:
                obj.IsPortable = false;
                obj.IsSolid = true;
                obj.AllowCellElevation = true; // things put on it rest on top
                obj.IsCellStackable = true;
                obj.SizeZ = Math.Max(obj.SizeZ, 2);
                break;
        }
    }
}

/// <summary>A sprite chosen from the Sprite Editor (group + name). Empty name = none.</summary>
/// <summary>
/// How a thing looks worn on a Serpent Isle-style paperdoll (Exult's paperdoll info, SI): its picture drawn on
/// the body itself - the armour on the chest, the sword in the fist - instead of its icon in the slot.
/// The picture is placed over the body's picture at its offset (the body picture's own pixels).
/// </summary>
public class WornLookSettings
{
    public SpriteLink Look { get; set; } = new();
    /// <summary>In the left hand (a sword drawn the other way), if it looks different there.</summary>
    public SpriteLink LeftHand { get; set; } = new();
    /// <summary>On a female character (Exult's gender frames), if it looks different.</summary>
    public SpriteLink Female { get; set; } = new();
    public int OffsetX { get; set; }
    public int OffsetY { get; set; }
}

public class SpriteLink
{
    public string SpriteGroup { get; set; } = string.Empty;
    public string SpriteName { get; set; } = string.Empty;
    public bool IsSet => !string.IsNullOrEmpty(SpriteName);
}

/// <summary>
/// How a door opens. Swing: Ultima VII's - the open sprite at its hinge, at once. Animation: an opening animation (a double
/// door, a void door, anything drawn), then the open sprite. Slide: the door glides away (a sliding door, a portcullis).
/// Fade: it fades out (a laser, a force field) - the open sprite, if any, is what stays.
/// </summary>
public enum DoorOpening { Swing, Animation, Slide, Fade }

/// <summary>Door settings (Ultima VII / Exult doors, and other kinds of door: DoorOpening).</summary>
public class DoorSettings
{
    /// <summary>How it looks open. (The object's own sprite is how it looks closed.)</summary>
    public SpriteLink OpenSprite { get; set; } = new();
    /// <summary>Where the open sprite is drawn, in pixels from where the closed one is (so it swings on its hinge, not its middle).</summary>
    public int OpenOffsetX { get; set; }
    public int OpenOffsetY { get; set; }
    /// <summary>Apple IIgs (b773, an option - off: as before): the open door hangs from its hinge as on Windows (its open picture
    /// made with the offset in it). Off: the open picture in the door's own square.</summary>
    public bool IIgsHinge { get; set; }
    /// <summary>How it looks closed and locked (optional - empty: like closed).</summary>
    public SpriteLink LockedSprite { get; set; } = new();

    public bool StartsOpen { get; set; }
    public bool StartsLocked { get; set; }
    /// <summary>The Key object that locks and unlocks it (-1 = none: only a lockpick or force opens it).</summary>
    public int RequiredKeyItemId { get; set; } = -1;
    public int PickLockDifficulty { get; set; } = 10;
    /// <summary>Exult's magically locked doors (frame % 4 == 3): no key or lockpick opens them, and they can't be broken.</summary>
    public bool MagicallyLocked { get; set; }

    /// <summary>How it opens: swings (Ultima VII: the open sprite, at its hinge), plays an animation, slides away, or fades.</summary>
    public DoorOpening Opening { get; set; } = DoorOpening.Swing;
    /// <summary>Animation: played once as it opens, then the open sprite shows (drawn where the closed door is).</summary>
    public SpriteLink OpeningSprite { get; set; } = new();
    /// <summary>Animation: played once as it closes (empty: the opening animation backwards).</summary>
    public SpriteLink ClosingSprite { get; set; } = new();
    /// <summary>Slide: how far the door moves to open, in pixels (sideways for a sliding door, up for a portcullis).</summary>
    public int SlideX { get; set; }
    public int SlideY { get; set; }
    /// <summary>Slide: what slides past where the closed door is drawn is hidden - into the wall, or the ceiling.</summary>
    public bool SlideHidden { get; set; } = true;
    /// <summary>Slide and Fade: how long opening (and closing) takes, in milliseconds.</summary>
    public int MotionMs { get; set; } = 600;
    /// <summary>Not opened by hand (a double-click, people walking through): only a lever, a button, an event (Open Door, Set Door State) or opening by itself. A sliding door never is.</summary>
    public bool NotByHand { get; set; }
    /// <summary>A double door: it opens and closes with the double doors right next to it.</summary>
    public bool OpensWithNeighbours { get; set; }
    /// <summary>Opens by itself when anyone comes within OpensWithinCells cells (a sci-fi door), and closes StaysOpenMs after they've gone.</summary>
    public bool OpensByItself { get; set; }
    public int OpensWithinCells { get; set; } = 1;
    public int StaysOpenMs { get; set; } = 1500;

    public int OpenSoundResourceId { get; set; } = -1;
    public int CloseSoundResourceId { get; set; } = -1;
    public int UnlockSoundResourceId { get; set; } = -1;
    public int LockSoundResourceId { get; set; } = -1;
    public int WrongKeySoundResourceId { get; set; } = -1;
    public int LockpickBrokeSoundResourceId { get; set; } = -1;
    public int LockedRattleSoundResourceId { get; set; } = -1;
}

/// <summary>Light source settings: lit and spent looks, how bright, how long it burns.</summary>
public class LightSettings
{
    /// <summary>How it looks lit (usually an animation). The object's own sprite is how it looks unlit.</summary>
    public SpriteLink LitSprite { get; set; } = new();
    /// <summary>How it looks burnt out. Empty: like unlit.</summary>
    public SpriteLink SpentSprite { get; set; } = new();
    public bool StartsLit { get; set; }
    /// <summary>Exult light_data brightness: a candle is 1, a sconce 5, a lamp 7.</summary>
    public int Brightness { get; set; } = 5;
    /// <summary>What it does in the dark: Exult's light levels, the dusk look, or full daylight.</summary>
    public LightGives Gives { get; set; } = LightGives.ExultLevels;
    /// <summary>Game minutes it burns before it's spent; 0 = never burns out.</summary>
    public int BurnMinutes { get; set; }
    public int LitSoundResourceId { get; set; } = -1;
    public int OffSoundResourceId { get; set; } = -1;
    public int SpentSoundResourceId { get; set; } = -1;
    /// <summary>A fire (a campfire, a wall of flames): whoever steps into it while it's lit is burnt, and again every second they stay (Exult's fire field). Put out or spent, it's harmless.</summary>
    public bool BurnsWhenLit { get; set; }
    public int BurnDamageMin { get; set; } = 2;
    public int BurnDamageMax { get; set; } = 6;
    /// <summary>With Solid ticked: it blocks walking only while lit - walkable once put out or spent.</summary>
    public bool SolidOnlyWhileLit { get; set; }
}

/// <summary>Ammo and money: the eight bundle pictures (Exult's quantity frames), and what each is for.</summary>
public class BundleSettings
{
    /// <summary>Eight pictures, by bundle level: 1, 2, 3, 4, 5, 6, 7-12, 13+ (ObjectTypes.BundleLevel). Empty ones use the nearest smaller one that's set.</summary>
    public List<SpriteLink> Levels { get; set; } = Enumerable.Range(0, 8).Select(_ => new SpriteLink()).ToList();
}

/// <summary>Ammo settings (Exult's ammo info).</summary>
public class AmmoSettings
{
    /// <summary>Ultima 6 / 5 (issues.odt 2026-12-08: the sling never shot its rocks): an ammo's family - its Family, or with none its own
    /// name (as the Object Editor's lists join a weapon and its ammo).</summary>
    public static string FamilyOf(WorldObject ammo) => ammo.Ammo.Family.Trim().Length > 0 ? ammo.Ammo.Family.Trim() : ammo.Name.Trim();

    /// <summary>The paperdoll slot it goes into when picked up (empty: the Backpack/Pouch, then the hands).</summary>
    public EquipmentSlot? PreferredEquipSlot { get; set; }
    public string? PreferredCustomSlotName { get; set; }
    /// <summary>Which weapons can fire it (Exult's ammo family), e.g. "Arrows", "Bolts".</summary>
    public string Family { get; set; } = string.Empty;
    /// <summary>Extra damage it adds to a hit.</summary>
    public int DamageBonus { get; set; }
    public bool Poisons { get; set; }
    public bool Explodes { get; set; }
    /// <summary>The sound it makes when it hits.</summary>
    public int HitSoundResourceId { get; set; } = -1;
    /// <summary>Ultima 6 / 5: its look flying each way when shot (empty: its own look).</summary>
    public SpriteLink FlyNorth { get; set; } = new();
    public SpriteLink FlyEast { get; set; } = new();
    public SpriteLink FlySouth { get; set; } = new();
    public SpriteLink FlyWest { get; set; } = new();
}

/// <summary>Money settings: which currency it is.</summary>
public class MoneySettings
{
    public int CurrencyId { get; set; } = -1;
}

/// <summary>One place to sit or lie on a chair or bed: where the sitter's feet go, in the sprite's own pixels from its top-left.</summary>
public class SeatSpot
{
    public double X { get; set; }
    public double Y { get; set; }
}

/// <summary>The look and the seats of a chair or bed facing one direction.</summary>
public class FurnitureFacing
{
    public SpriteLink Sprite { get; set; } = new();
    public List<SeatSpot> Spots { get; set; } = new();
    /// <summary>
    /// Chair only, optional: the chair's back alone (the rest see-through), laid exactly over the chair and drawn over
    /// whoever sits in it - so the seat is under them and the back covers their back (a chair facing north or west).
    /// The chair itself is always drawn under its sitter.
    /// </summary>
    public SpriteLink BackSprite { get; set; } = new();
    /// <summary>
    /// Bed only, Ultima 6 (optional): the bed's own picture with someone asleep in it - while anyone lies in the bed it is
    /// drawn with this and the sleeper isn't drawn, as Nuvie's U6Actor::wt_sleep (the bed's "person sleeping" frame).
    /// </summary>
    public SpriteLink SleptInSprite { get; set; } = new();
}

/// <summary>Chairs and beds: one look per facing (like a character pose), each with its own seats or sleeping places.</summary>
public class FurnitureSettings
{
    public Dictionary<SpriteDirection, FurnitureFacing> Facings { get; set; } = new();
    /// <summary>Bed only: the Junk object laid over the bed as its cover - frame 1 made, frame 2 turned down over a sleeper.</summary>
    public int CoverObjectId { get; set; } = -1;
    public int SitSoundResourceId { get; set; } = -1;

    // ---------- Bed: sleeping the hours away (Exult's rest: the clock jumps on) ----------
    /// <summary>Bed only: lying down, the player is asked how many hours to sleep (the slider, System Settings > Slider).</summary>
    public bool AsksSleepHours { get; set; } = true;
    public string SleepQuestion { get; set; } = "How many hours wilt thou sleep?";
    /// <summary>The slider's range for this bed (the slider allows at most 999).</summary>
    public int SleepMinHours { get; set; } = 1;
    public int SleepMaxHours { get; set; } = 12;
    public int SleepDefaultHours { get; set; } = 8;
    public int SleepStepHours { get; set; } = 1;
    /// <summary>0 hours on the slider (don't sleep): the sleeper says this and gets up ("" = says nothing).</summary>
    public string CancelSleepLine { get; set; } = "Perhaps later.";
    /// <summary>Its animation sounds in play, as a character pose's: muted, or at this volume (0-100).</summary>
    public bool Muted { get; set; }
    public int Volume { get; set; } = 100;

    /// <summary>Which facing's look and spots are really used for this facing (it, else South, else any with a sprite) - the sitter or sleeper faces that way too, so it lies exactly as shown in the Object Editor for that facing.</summary>
    public SpriteDirection? ResolveDirection(SpriteDirection facing)
    {
        if (Facings.TryGetValue(facing, out var exact) && exact.Sprite.IsSet) return facing;
        if (Facings.TryGetValue(SpriteDirection.South, out var south) && south.Sprite.IsSet) return SpriteDirection.South;
        foreach (var (direction, f) in Facings) if (f.Sprite.IsSet) return direction;
        return null;
    }

    /// <summary>The facing's settings, falling back to the nearest one that has a sprite.</summary>
    public FurnitureFacing? Resolve(SpriteDirection facing)
    {
        if (Facings.TryGetValue(facing, out var exact) && exact.Sprite.IsSet) return exact;
        if (Facings.TryGetValue(SpriteDirection.South, out var south) && south.Sprite.IsSet) return south;
        return Facings.Values.FirstOrDefault(f => f.Sprite.IsSet);
    }
}

public enum TrapAilment { None, Poisoned, Asleep, Paralyzed }

/// <summary>Trap settings: what it does to whoever steps on it.</summary>
/// <summary>What a trap does: hurts whoever steps on it, blows up, or shoots a projectile.</summary>
public enum TrapKind { Ground, Shooting, Explosive }

/// <summary>What sets a shooting trap off.</summary>
public enum TrapTrigger { StepOn, LineOfFire }

public class TrapSettings
{
    public TrapKind Kind { get; set; } = TrapKind.Ground;
    // ---- Shooting ----
    /// <summary>The Projectile object it shoots, the way the placed copy faces.</summary>
    public int ProjectileObjectId { get; set; } = -1;
    public TrapTrigger TriggeredBy { get; set; } = TrapTrigger.StepOn;
    /// <summary>Which way it shoots: -1 the way each placed copy faces (Map Editor > Facing), else a SpriteDirection - North, East,
    /// South, West (Ultima 5, 6 and 7), or any of the eight (Ultima 8). The user, issues.odt 2026-12-19.</summary>
    public int ShootDirection { get; set; } = -1;

    /// <summary>The way a placed copy of this trap shoots: its own setting, else the copy's facing.</summary>
    public SpriteDirection ShootsToward(SpriteDirection placedFacing) => ShootDirection is >= 0 and <= 7 ? (SpriteDirection)ShootDirection : placedFacing;
    /// <summary>Line of fire: how far ahead it sees someone (Exult tiles, 8px).</summary>
    public int RangeTiles { get; set; } = 12;
    // ---- Explosive ----
    /// <summary>How far the blast reaches (Exult tiles, 8px).</summary>
    public int RadiusTiles { get; set; } = 3;
    public SpriteLink ExplosionSprite { get; set; } = new();
    public int ExplosionSoundResourceId { get; set; } = -1;
    /// <summary>Gone once it has blown up.</summary>
    public bool RemovedAfterExplosion { get; set; } = true;

    public int DamageMin { get; set; } = 1;
    public int DamageMax { get; set; } = 5;
    public TrapAilment Ailment { get; set; } = TrapAilment.None;
    /// <summary>Hidden until it goes off (then shown).</summary>
    public bool Hidden { get; set; }
    /// <summary>Goes off once, then does nothing more.</summary>
    public bool OneShot { get; set; }
    /// <summary>Seconds before it can go off again (not one-shot).</summary>
    public double RearmSeconds { get; set; } = 3;
    public int TriggerSoundResourceId { get; set; } = -1;
}

/// <summary>A projectile's flight and what it does to whoever it hits.</summary>
public class ProjectileSettings
{
    /// <summary>Exult tiles (8px) a second.</summary>
    public double SpeedTiles { get; set; } = 24;
    /// <summary>How far it flies before it's gone (Exult tiles).</summary>
    public int RangeTiles { get; set; } = 24;
    public int DamageMin { get; set; } = 2;
    public int DamageMax { get; set; } = 8;
    public TrapAilment Ailment { get; set; } = TrapAilment.None;
    /// <summary>Its picture is turned the way it flies (an arrow, a bolt; drawn pointing down/south).</summary>
    public bool RotatesToDirection { get; set; }
    /// <summary>Blows up when it hits someone (and, if set, at the end of its flight or against a wall).</summary>
    public bool Explodes { get; set; }
    public bool ExplodesAtEnd { get; set; }
    public int RadiusTiles { get; set; } = 2;
    public SpriteLink ExplosionSprite { get; set; } = new();
    public int LaunchSoundResourceId { get; set; } = -1;
    public int HitSoundResourceId { get; set; } = -1;
    public int ExplosionSoundResourceId { get; set; } = -1;
}

/// <summary>A kind of money (Currency Editor): gold coins, silver pieces, gems... worth Value of the base unit each.</summary>
public class Currency
{
    public int Id { get; set; }
    public string Name { get; set; } = "Gold";
    /// <summary>What one is worth in the base unit (the first currency is usually 1).</summary>
    public double Value { get; set; } = 1;
}

/// <summary>What one of a currency buys of another at a money changer (the land's own rate), and the changer's cut.</summary>
public class ExchangeRate
{
    public int FromId { get; set; }
    public int ToId { get; set; }
    /// <summary>How many of the other one 1 of this buys.</summary>
    public double Rate { get; set; } = 1;
    /// <summary>The money changer keeps this much (0-100%).</summary>
    public double CutPercent { get; set; }
}

public class CurrencyDatabase
{
    public List<Currency> Currencies { get; set; } = new();
    /// <summary>Exchange rates between currencies (Currency Editor); a pair with none set changes by the currencies' values.</summary>
    public List<ExchangeRate> Rates { get; set; } = new();
    public int GetNextId() => Currencies.Count == 0 ? 1 : Currencies.Max(c => c.Id) + 1;

    /// <summary>How many of "to" one "from" buys, and the changer's cut: its own rate, else the other way round's, else by value.</summary>
    public (double Rate, double CutPercent) RateOf(int fromId, int toId)
    {
        if (Rates.FirstOrDefault(r => r.FromId == fromId && r.ToId == toId) is { Rate: > 0 } own) return (own.Rate, Math.Clamp(own.CutPercent, 0, 100));
        if (Rates.FirstOrDefault(r => r.FromId == toId && r.ToId == fromId) is { Rate: > 0 } back) return (1 / back.Rate, Math.Clamp(back.CutPercent, 0, 100));
        double from = Currencies.FirstOrDefault(c => c.Id == fromId)?.Value ?? 1, to = Currencies.FirstOrDefault(c => c.Id == toId)?.Value ?? 1;
        return (to > 0 ? from / to : 1, 0);
    }
}
