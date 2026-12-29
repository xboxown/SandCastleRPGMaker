using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Object Editor's panels for the types added in build 248: windows,
/// plants, keychains, sextants, maps, food, potions, glass, spellbooks,
/// useable objects, levers, stairs and ladders, roofs, clocks, tools,
/// crafting stations, instruments, explosives, bedrolls, reagents, tables
/// and liquid containers. What each does in play is in the GameTestWindow
/// partial files, ported from Exult's own item usecode where it has one.
/// </summary>
public partial class ObjectEditorWindow
{
    /// <summary>The type's own settings panel (types added in build 248). False if the type has none here.</summary>
    private bool BuildNewTypePanel(WorldObject obj)
    {
        switch (obj.Type)
        {
            case ObjectType.Window: BuildWindow(obj); return true;
            case ObjectType.Plant: BuildPlant(obj); return true;
            case ObjectType.Keychain: BuildKeychain(obj); return true;
            case ObjectType.Sextant: BuildSextant(obj); return true;
            case ObjectType.Map: BuildMap(obj); return true;
            case ObjectType.Food: BuildFood(obj); return true;
            case ObjectType.Potion: BuildPotion(obj); return true;
            case ObjectType.BreakableGlass: BuildGlass(obj); return true;
            case ObjectType.Spellbook: BuildSpellbook(obj); return true;
            case ObjectType.UseableObject: BuildUseable(obj); return true;
            case ObjectType.Lever: BuildLever(obj); return true;
            case ObjectType.Stairs: BuildStairs(obj); return true;
            case ObjectType.Wall: BuildWall(obj); return true;
            case ObjectType.Roof: BuildRoof(obj); return true;
            case ObjectType.Clock: BuildClock(obj); return true;
            case ObjectType.Tool: BuildTool(obj); return true;
            case ObjectType.CraftingStation: BuildCrafting(obj); return true;
            case ObjectType.MusicalInstrument: BuildInstrument(obj); return true;
            case ObjectType.Kite: BuildKite(obj); return true;
            case ObjectType.Custom: BuildObjectKit(obj); return true;
            case ObjectType.Container: BuildContainerKind(obj); return true;
            case ObjectType.Book: BuildBookKind(obj); return true;
            case ObjectType.Vehicle: BuildRide(obj); return true;
            case ObjectType.Explosive: BuildExplosive(obj); return true;
            case ObjectType.Bedroll: BuildBedroll(obj); return true;
            case ObjectType.Projectile: BuildProjectile(obj); return true;
            case ObjectType.Reagent: BuildReagent(obj); return true;
            case ObjectType.Table: BuildTable(obj); return true;
            case ObjectType.LiquidContainer: BuildLiquid(obj); return true;
        }
        return false;
    }

    /// <summary>Which types have hit points to lose (the Durability box).</summary>
    private static bool HasDurability(ObjectType type) => ObjectTypes.CanBeBroken(type) && type is ObjectType.Door or ObjectType.Junk or ObjectType.Chair
        or ObjectType.Bed or ObjectType.LightSource or ObjectType.Trap or ObjectType.Window or ObjectType.BreakableGlass
        or ObjectType.UseableObject or ObjectType.Lever or ObjectType.CraftingStation or ObjectType.MusicalInstrument
        or ObjectType.Explosive or ObjectType.Table or ObjectType.LiquidContainer or ObjectType.Clock or ObjectType.Tool or ObjectType.Bedroll;

    private static string NewTypeDescription(ObjectType type) => type switch
    {
        ObjectType.Window => "Solid like a wall (and drawn by the same Exult rule), but you can see through it. It can have shutters (double-click opens and closes them; closed, they block sight) and glass that breaks when struck - leaving a broken window if you give it a Broken sprite.",
        ObjectType.Plant => "Grows through its stage pictures as game hours pass. Ripe, double-click it (or use its tool on it, a scythe on wheat) to harvest its produce; it then goes back to a stage you choose - or is taken whole.",
        ObjectType.Keychain => "Exult's keyring. Double-click it, then click: yourself - every key the party carries goes onto it (\"Added 3 keys\"); a door or container - it opens whatever any of its keys fits (\"We don't have that key.\"). Its frames show how many keys it holds: 0, 1, 2, 3, 4 or more.",
        ObjectType.Sextant => "Double-click to read your position: \"34 South, 12 East\" (Exult's coordinates, 10 tiles a degree). Indoors, under a roof, it can't see the sky. With one in the party, maps show where you are.",
        ObjectType.Map => "Double-click to look at it: its picture fills the screen until you click. With a sextant in the party, outdoors, a cross marks where you are (Exult's display_map).",
        ObjectType.Food => "Solid food: double-click it, then click who eats it (Exult's food) - a party member, awake. At food 25 or more they say \"No, thank thee.\"; otherwise it's eaten and they say how they feel (\"Ah yes, much better.\"). Liquid food (milk, water, wine): what buckets and bottles hold - drunk from them.",
        ObjectType.Potion => "Double-click it, then click who drinks it: its effects (heal, cure poison, sleep, protection, invisibility...) go on them, and it's used up - leaving an empty bottle if you like.",
        ObjectType.BreakableGlass => "Glass, a vase, a bottle: one blow shatters it (its hit points), and so can dropping it from a height. It can leave shards behind. Owned glass broken in front of its owner's side is a crime.",
        ObjectType.Spellbook => "Double-click to open it: its spells by circle. Casting one needs mana (its circle, as Exult), Level at least its circle, and one of each of its reagents carried; targeted spells then ask you to click who or what.",
        ObjectType.UseableObject => "Double-click to use: its effects (on you, or on someone you click - a magic scroll) and its By Use events. It can have charges: used up, it's gone, or shows its Used-up sprite (a spent wand).",
        ObjectType.Lever => "Double-click to pull (a switch: flip; a button: press - it springs back). Each placed one works the things it's linked to in the Map Editor (right-click > Link): doors open and close, lights go on and off, explosives are lit, other levers flip, anything else gets its By Use event.",
        ObjectType.Stairs => "Stairs: walked up and down a step at a time - each step a lift higher, Exult's walking rule (make the footprint at least as long as the height). A ladder: double-click to climb to its destination (Map Editor, right-click > Ladder destination).",
        ObjectType.Roof => "Sits on top of a building at its height. While the player is under it, every roof (and anything up there) vanishes, so you can see inside - Exult's roofs (skip_above).",
        ObjectType.Clock => "Double-click to see the time over it, \" 3:05pm\" (Exult's pocketwatch). A sundial tells the time only by daylight, outdoors.",
        ObjectType.Tool => "Double-click it, then click what to use it on: a plant that needs this tool to harvest, a crafting station whose recipe needs it, or anything whose By Tool Used event wants it (Ultima VII's hammer on an anvil, scythe on wheat).",
        ObjectType.CraftingStation => "An anvil, a millstone, a spinning wheel, an oven. Double-click it (or use a tool on it) and it makes the first recipe the party has the ingredients for: they're used up, the work plays out, and what it makes appears on the station (Exult's millstone).",
        ObjectType.MusicalInstrument => "Double-click to play: one of its tunes plays and notes float up. Carried ones (a lute) can be played from the backpack. Or tick Music box: it opens and plays until it's closed.",
        ObjectType.Custom => "Ultima 6, 7 and 8: build it in its Object Kit from other objects glued together freely - with floor tiles, books, containers, other Object Kits, events and spawn points. One body: its pieces keep their own nature (a door opens, a chest is filled) but never come apart; its hit points, defense and weight are its own plus every piece's, its own Too Heavy rules them all; picked up it is one thing in the pack.",
        ObjectType.Container => "A chest, a bag, a barrel, a body: it holds things (what it starts with, its lock and key, its look open and shut) - its Settings.",
        ObjectType.Book => "A book, a scroll, a sign, a note: it is read (its pages, words and pictures) - its Settings.",
        ObjectType.Kite => "Double-click it outdoors: it really goes up, floors above the ground and out of reach from there, stays up for its time and comes back down.",
        ObjectType.Projectile => "A fireball, a lightning bolt, a dart: shot by a trap, it flies across the map as a real object and hurts the first one it meets (it can explode). Too heavy to pick up.",
        ObjectType.Weapon => "A sword, a bow, a magic staff: wielded in its slot (or a hand) to fight, as Exult's weapons - hand to hand, thrown or ranged; firing ammo, using up charges, or thrown itself; with a damage type, powers (sleep, poison...) and the way its wielder strikes.",
        ObjectType.Armor => "A helm, a breastplate, a shield, a ring: worn in its slot, its armor points soften every blow, and it can make its wearer immune to a damage type (Exult's armor).",
        ObjectType.Explosive => "A powder keg. Lit (double-click), it blows up when its fuse burns down; struck, at once. Everyone within its reach is hurt, breakable things are struck, and other explosives go off too.",
        ObjectType.Bedroll => "Double-click to sleep: the party rests for the night (Exult's advanceTimeDueToRest) - time passes, health and mana come back, ailments wear off, everyone gets hungrier, lights burn down. Not with enemies about.",
        ObjectType.Reagent => "Spell ingredients: stack up to 100. A spell uses one of each of its reagents (Exult).",
        ObjectType.Table => "Solid: you can't walk through it, but things put on it rest on top, at its height - food on a table, a book on a shelf, an altar's offering. You can reach over it to take things.",
        ObjectType.LiquidContainer => "Exult's bucket. It holds the liquids on its list (liquid Food objects), each with its own look. Double-click it, then click: a well or trough - it fills; a cow - it's milked; yourself - you drink it (\"Ahhh, how refreshing.\"); someone else - they're doused (\"Hey, stop that!\"); a lit light - water puts it out; the floor - it's spilt.",
        _ => ""
    };

    // ================= Windows =================

    private void BuildWindow(WorldObject obj)
    {
        var w = obj.Window;
        var body = Group("Window");
        body.Children.Add(Check("Has shutters (double-click opens and closes them)", () => w.HasShutters, v => { w.HasShutters = v; ShowCurrent(); }));
        if (w.HasShutters)
        {
            body.Children.Add(SpritePicker("Open sprite", () => (w.OpenSprite.SpriteGroup, w.OpenSprite.SpriteName), (g, n) => { w.OpenSprite.SpriteGroup = g; w.OpenSprite.SpriteName = n; }));
            var row = new WrapPanel();
            row.Children.Add(Check("Starts open", () => w.StartsOpen, v => w.StartsOpen = v));
            row.Children.Add(Check("Closed shutters block sight", () => w.ClosedBlocksSight, v => w.ClosedBlocksSight = v));
            body.Children.Add(row);
            var sounds = new WrapPanel();
            sounds.Children.Add(SoundPicker("Open sound", () => w.OpenSoundResourceId, v => w.OpenSoundResourceId = v));
            sounds.Children.Add(SoundPicker("Close sound", () => w.CloseSoundResourceId, v => w.CloseSoundResourceId = v));
            body.Children.Add(sounds);
        }
        body.Children.Add(SpritePicker("Broken sprite (optional - its look once the glass is broken)", () => (w.BrokenSprite.SpriteGroup, w.BrokenSprite.SpriteName), (g, n) => { w.BrokenSprite.SpriteGroup = g; w.BrokenSprite.SpriteName = n; }));
        body.Children.Add(Note("Give it hit points (Durability, below) to make its glass breakable; its Destroyed sound is the glass shattering. Broken, it shows the Broken sprite and stays (still solid); without one it's gone."));
    }

    // ================= Vehicles (Ultima 6 mode, list item 64) =================

    private void BuildRide(WorldObject obj)
    {
        var r = obj.Ride;
        var body = Group("Vehicle (Ultima 6)");
        body.Children.Add(Note("A ship, a skiff, a raft, a balloon, a horse. Use it beside it to board it (your party rides with you, out of sight); Use on yourself to get off - beside it (an Ocean one: onto land next to it). It stays where you left it."));
        var kinds = new[] { MovementKind.Land, MovementKind.Sea, MovementKind.Air };
        var kind = new ComboBox { Width = 200, ItemsSource = new[] { "Land (where one can walk)", "Ocean (over water only)", "Flight (anywhere)" }, SelectedIndex = Math.Max(0, Array.IndexOf(kinds, r.Kind)) };
        kind.SelectionChanged += (_, _) => r.Kind = kinds[Math.Max(0, kind.SelectedIndex)];
        body.Children.Add(Labeled("Goes", kind));
        if (ProjectSession.IsUltima5)
            body.Children.Add(Check("Sails: goes with the wind - never into it, not at all while calm (Ultima 5's frigate; unticked: rowed, as a skiff)", () => r.Sails, v => r.Sails = v));
        string[] facings = { "south", "north", "east", "west" };
        void Looks(string title, SpriteLink[] links, string note)
        {
            body.Children.Add(new TextBlock { Text = title, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 8, 0, 2) });
            body.Children.Add(Note(note));
            var row = new WrapPanel();
            for (int k = 0; k < 4; k++)
            {
                var link = links[k];
                row.Children.Add(SpritePicker("Facing " + facings[k], () => (link.SpriteGroup, link.SpriteName), (g, n) => { link.SpriteGroup = g; link.SpriteName = n; }));
            }
            body.Children.Add(row);
        }
        Looks("Standing empty", r.Idle, "Its look on the map with no one aboard, for the way it faces (an unset one: the object's own sprite).");
        Looks("Boarded", r.Mounted, "Your look while you ride it and stand still - it takes the party's place on the map.");
        Looks("Moving (optional)", r.Moving, "Its animation while it goes (an animated sprite); unset: the boarded look.");
        var deed = new WrapPanel { Margin = new Thickness(0, 8, 0, 0) };
        deed.Children.Add(ObjectPicker("Needs this deed to board (optional)", o => o.Id != obj.Id, () => r.DeedObjectId, v => r.DeedObjectId = v, "(no deed needed)"));
        deed.Children.Add(TextField("Without it", 260, () => r.NeedDeedText, v => r.NeedDeedText = v));
        body.Children.Add(deed);
        var sounds = new WrapPanel();
        sounds.Children.Add(SoundPicker("Boarding sound", () => r.BoardSoundResourceId, v => r.BoardSoundResourceId = v));
        sounds.Children.Add(SoundPicker("Getting off sound", () => r.LeaveSoundResourceId, v => r.LeaveSoundResourceId = v));
        body.Children.Add(sounds);
    }

    // ================= Plants =================

    private void BuildPlant(WorldObject obj)
    {
        var p = obj.Plant;
        var body = Group("Plant: growth and harvest");
        body.Children.Add(Note("Its stages, first (just planted) to last (ripe). An empty stage shows the object's own sprite. Each placed plant can start at any stage (Map Editor, right-click)."));
        var stages = new StackPanel();
        void ShowStages()
        {
            AnimationPreviewButton.StopAll();
            stages.Children.Clear();
            for (int i = 0; i < p.Stages.Count; i++)
            {
                var link = p.Stages[i];
                int index = i;
                var row = new StackPanel { Orientation = Orientation.Horizontal };
                row.Children.Add(SpritePicker(i == p.Stages.Count - 1 ? $"Stage {i + 1} (ripe)" : $"Stage {i + 1}", () => (link.SpriteGroup, link.SpriteName), (g, n) => { link.SpriteGroup = g; link.SpriteName = n; }));
                var remove = new Button { Content = "Remove", Padding = new Thickness(6, 0, 6, 0), VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 8), IsEnabled = p.Stages.Count > 1 };
                remove.Click += (_, _) => { p.Stages.RemoveAt(index); ShowStages(); };
                row.Children.Add(remove);
                stages.Children.Add(row);
            }
            var add = new Button { Content = "Add stage", Padding = new Thickness(8, 1, 8, 1), HorizontalAlignment = HorizontalAlignment.Left };
            add.Click += (_, _) => { p.Stages.Add(new SpriteLink()); ShowStages(); };
            stages.Children.Add(add);
        }
        ShowStages();
        body.Children.Add(stages);
        var growth = new WrapPanel { Margin = new Thickness(0, 8, 0, 0) };
        growth.Children.Add(NumberField("Game hours per stage (0 = never grows)", () => p.HoursPerStage, v => p.HoursPerStage = Math.Max(0, v)));
        body.Children.Add(growth);
        var harvest = new WrapPanel();
        harvest.Children.Add(ObjectPicker("Produce (what harvesting gives)", o => o.Type != ObjectType.Plant, () => p.ProduceObjectId, v => p.ProduceObjectId = v, "(nothing - a decoration)"));
        harvest.Children.Add(NumberField("How many", () => p.ProduceQuantity, v => p.ProduceQuantity = (int)Math.Clamp(v, 1, ObjectTypes.MaxQuantity)));
        harvest.Children.Add(ToolKindPicker("Needs tool to harvest", () => p.HarvestToolKind, v => p.HarvestToolKind = v, "(none - by hand, double-click)"));
        body.Children.Add(harvest);
        var after = new WrapPanel();
        after.Children.Add(Check("Only when ripe (the last stage)", () => p.OnlyWhenRipe, v => p.OnlyWhenRipe = v));
        after.Children.Add(Check("Harvesting takes the whole plant", () => p.RemovedWhenHarvested, v => p.RemovedWhenHarvested = v));
        after.Children.Add(NumberField("Then back to stage", () => p.StageAfterHarvest + 1, v => p.StageAfterHarvest = (int)Math.Max(0, v - 1)));
        after.Children.Add(SoundPicker("Harvest sound", () => p.HarvestSoundResourceId, v => p.HarvestSoundResourceId = v));
        body.Children.Add(after);
        var sowing = new WrapPanel();
        sowing.Children.Add(ObjectPicker("Sown from (seed)", o => o.Type != ObjectType.Plant && o.Id != obj.Id, () => p.SeedObjectId, v => p.SeedObjectId = v, "(not sown)"));
        sowing.Children.Add(ObjectPicker("in (soil)", o => o.Type != ObjectType.Plant && o.Id != obj.Id, () => p.SoilObjectId, v => p.SoilObjectId = v, "(none)"));
        body.Children.Add(sowing);
        body.Children.Add(Note("Sowing: drag the seed onto the soil (or a Farm worker sows it) - the soil becomes this plant at stage 1. With Harvesting takes the whole plant, the harvest leaves the soil behind, ready to sow again."));
    }

    // ================= Keychains =================

    private void BuildKeychain(WorldObject obj)
    {
        var k = obj.Keychain;
        var body = Group("Keychain (Exult's keyring)");
        body.Children.Add(ObjectIdList("Keys it starts with (add as many as you like; click one to take it off)", k.StartingKeyIds, o => o.Type == ObjectType.Key));
        body.Children.Add(SoundPicker("Add key sound", () => k.AddKeySoundResourceId, v => k.AddKeySoundResourceId = v));
        body.Children.Add(Note("In play: double-click it, then click yourself - every key the party carries goes onto it - or click a door or chest to open it with whichever of its keys fits."));
    }

    // ================= Sextants and maps =================

    private void BuildSextant(WorldObject obj)
    {
        var s = obj.Sextant;
        var body = Group("Sextant");
        var row = new WrapPanel();
        row.Children.Add(NumberField("Origin cell X (-1 = map middle)", () => s.OriginCellX, v => s.OriginCellX = (int)Math.Max(-1, v)));
        row.Children.Add(NumberField("Origin cell Y (-1 = map middle)", () => s.OriginCellY, v => s.OriginCellY = (int)Math.Max(-1, v)));
        row.Children.Add(NumberField("Tiles per degree (Exult: 10)", () => s.TilesPerDegree, v => s.TilesPerDegree = (int)Math.Max(1, v)));
        body.Children.Add(row);
        body.Children.Add(Note("Exult's coordinates (cheat_screen.cc): (tile - origin) / 10 of its 8-pixel tiles, \"North\"/\"South\" and \"West\"/\"East\". Ultima VII's origin is Lord British's castle."));
    }

    private void BuildMap(WorldObject obj)
    {
        var m = obj.MapPicture;
        var body = Group("Map");
        if (ProjectSession.IsUltima6) // Ultima 6: a peer gem or a crystal ball is a map that behaves as the spell (issues.odt 2026-12-14)
        {
            var useAs = new ComboBox { Width = 320, ItemsSource = new[] { "Its picture (below)", "Peer - the land around the party, small, through walls", "Wizard Eye - an eye moved through walls (20 squares, 25 moves)" }, SelectedIndex = Math.Clamp(m.UseAs, 0, 2) };
            useAs.SelectionChanged += (_, _) => m.UseAs = useAs.SelectedIndex;
            body.Children.Add(Labeled("When it's used", useAs));
            body.Children.Add(Note("Peer: Ultima 6's spell and peer gem - the land around the party drawn small from its tiles, no one on it, any key ends it (the Show Map View command, Around the party). Wizard Eye: its spell and crystal ball - the arrow keys move an eye through walls and doors, everything seen even in the dark, at most 20 squares from the party and 25 moves; Escape brings the view back (the Wizard Eye command)."));
        }
        body.Children.Add(SpritePicker("Map picture (shown when it's used)", () => (m.Picture.SpriteGroup, m.Picture.SpriteName), (g, n) => { m.Picture.SpriteGroup = g; m.Picture.SpriteName = n; }));
        body.Children.Add(SpritePicker(ProjectSession.IsUltima6 ? "Frame (optional - the parchment the map is shown in)" : "Paperdoll (optional - the parchment or frame the map is shown in)", () => (m.PaperdollSprite.SpriteGroup, m.PaperdollSprite.SpriteName), (g, n) => { m.PaperdollSprite.SpriteGroup = g; m.PaperdollSprite.SpriteName = n; }));
        var inset = new WrapPanel();
        inset.Children.Add(NumberField("Map inside it: left (px)", () => m.PictureLeft, v => m.PictureLeft = (int)Math.Max(0, v)));
        inset.Children.Add(NumberField("top", () => m.PictureTop, v => m.PictureTop = (int)Math.Max(0, v)));
        inset.Children.Add(NumberField("width (0 = automatic)", () => m.PictureWidth, v => m.PictureWidth = (int)Math.Max(0, v)));
        inset.Children.Add(NumberField("height", () => m.PictureHeight, v => m.PictureHeight = (int)Math.Max(0, v)));
        var mapOpen = SoundPicker("Open sound", () => m.OpenSoundResourceId, v => m.OpenSoundResourceId = v);
        mapOpen.IsEnabled = !ProjectSession.PaperdollSoundIsGlobal;
        mapOpen.ToolTip = ProjectSession.PaperdollSoundIsGlobal ? ProjectSession.PaperdollSoundIsGlobalTip : null;
        inset.Children.Add(mapOpen);
        body.Children.Add(inset);
        body.Children.Add(Note("With a paperdoll, the map picture is drawn inside it at the place above, in the paperdoll's own pixels (all 0: a 10% border all round). Without one, the map picture alone fills the screen."));
        var row = new WrapPanel();
        row.Children.Add(Check("Mark where the party is", () => m.ShowLocation, v => m.ShowLocation = v));
        row.Children.Add(Check("...only with a sextant in the party (Exult)", () => m.LocationNeedsSextant, v => m.LocationNeedsSextant = v));
        row.Children.Add(Check("...only outdoors (Exult: none inside a house or a roofed cave)", () => m.OutdoorsOnly, v => m.OutdoorsOnly = v));
        body.Children.Add(row);
        var area = new WrapPanel();
        area.Children.Add(Check("Shows only part of the map (a cave, a maze, a house)", () => m.AreaLeft >= 0, v =>
        {
            if (v) { m.AreaLeft = 0; m.AreaTop = 0; m.AreaRight = 19; m.AreaBottom = 19; }
            else m.AreaLeft = m.AreaTop = m.AreaRight = m.AreaBottom = -1;
            ShowCurrent();
        }));
        body.Children.Add(area);
        if (m.AreaLeft >= 0)
        {
            var cells = new WrapPanel();
            cells.Children.Add(NumberField("From cell X", () => m.AreaLeft, v => m.AreaLeft = (int)Math.Max(0, v)));
            cells.Children.Add(NumberField("Y", () => m.AreaTop, v => m.AreaTop = (int)Math.Max(0, v)));
            cells.Children.Add(NumberField("To cell X", () => m.AreaRight, v => m.AreaRight = (int)Math.Max(0, v)));
            cells.Children.Add(NumberField("Y", () => m.AreaBottom, v => m.AreaBottom = (int)Math.Max(0, v)));
            body.Children.Add(cells);
        }
        body.Children.Add(Note("The picture stands for the whole game map (or just the area above), corner to corner: the mark is placed by where the party is on it. Outside the area there's no mark: \"You can't find where you are on this map.\" " +
                               "To let only someone in particular use it, give it a By Use page in its Event tab with that condition: a page with commands takes over the use."));
    }

    // ================= Food, potions, glass =================

    private void BuildFood(WorldObject obj)
    {
        var f = obj.Food;
        var body = Group("Food");
        var kind = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 6) };
        var solid = new RadioButton { Content = "Solid (eaten: bread, an apple, cheese)", GroupName = "FoodKind" + obj.Id, IsChecked = !f.IsLiquid, Margin = new Thickness(0, 0, 16, 0) };
        var liquid = new RadioButton { Content = "Liquid (drunk: milk, water, wine - held in buckets and bottles)", GroupName = "FoodKind" + obj.Id, IsChecked = f.IsLiquid };
        solid.Checked += (_, _) => { if (f.IsLiquid) { f.IsLiquid = false; ShowCurrent(); } };
        liquid.Checked += (_, _) => { if (!f.IsLiquid) { f.IsLiquid = true; ShowCurrent(); } };
        kind.Children.Add(solid);
        kind.Children.Add(liquid);
        body.Children.Add(kind);
        var row = new WrapPanel();
        if (!U6NoHunger) // (Ultima 6: no hunger - nutrition means nothing there; Ultima 5, 7 and 8 keep it)
            row.Children.Add(NumberField(f.IsLiquid ? "Nutrition when drunk" : "Nutrition (Exult: apple 2, bread 4, ham 24)", () => f.Nutrition, v => f.Nutrition = (int)Math.Clamp(v, 0, SurvivalSettings.MaxFood)));
        row.Children.Add(SoundPicker(f.IsLiquid ? "Drink sound" : "Eat sound", () => f.EatSoundResourceId, v => f.EatSoundResourceId = v));
        if (!f.IsLiquid) row.Children.Add(Check("Stackable (garlic, berries)", () => obj.IsStackable, v => obj.IsStackable = v));
        body.Children.Add(row);
        if (f.IsLiquid)
        {
            var flags = new WrapPanel();
            flags.Children.Add(Check("Puts out fires (water)", () => f.PutsOutFires, v => f.PutsOutFires = v));
            flags.Children.Add(Check("Undrinkable (blood: \"No, thank thee.\")", () => f.Undrinkable, v => f.Undrinkable = v));
            body.Children.Add(flags);
            body.Children.Add(Note("A liquid is what buckets and bottles hold. Here you say what it does; each Liquid Container says how it looks full of it. Wells, troughs and animals (a cow) are set to give it."));
            body.Children.Add(LiquidsHelpButton());
        }
        if (U6NoHunger) body.Children.Add(Note("Ultima 6: nobody gets hungry. Food is eaten with Use (whoever carries it) and at Rest's mealtime (each member eats one - only those fed heal, once every 12 hours, as Nuvie). What it does below happens both ways."));
        body.Children.Add(EffectsEditor(U6NoHunger ? (f.IsLiquid ? "Drinking it does (optional - wine, a poisoned well, a Common Event)" : "Eating it does (optional - poison, sleep, healing, a Common Event)")
            : f.IsLiquid ? "Drinking it also does (optional - wine, a poisoned well)" : "Also does (optional - poisoned food, a healing herb)", f.Effects));
    }

    /// <summary>An Ultima 6 project with Ultima 6's food (no hunger): not Ultima 5 (it gets hungry), not System Settings' Ultima 7 food.</summary>
    private static bool U6NoHunger => ProjectSession.IsUltima6 && !ProjectSession.IsUltima5 && ProjectSession.SettingsProvider?.Invoke()?.Ultima6.UseUltima7Food != true;

    private void BuildPotion(WorldObject obj)
    {
        var p = obj.Potion;
        var body = Group("Potion");
        body.Children.Add(EffectsEditor("What it does to whoever drinks it", p.Effects));
        var row = new WrapPanel();
        row.Children.Add(SoundPicker("Drink sound", () => p.DrinkSoundResourceId, v => p.DrinkSoundResourceId = v));
        row.Children.Add(ObjectPicker("Leaves behind", o => o.Id != obj.Id, () => p.EmptyObjectId, v => p.EmptyObjectId = v, "(nothing)"));
        body.Children.Add(row);
    }

    private void BuildGlass(WorldObject obj)
    {
        var g = obj.Glass;
        var body = Group("Breakable glass");
        var row = new WrapPanel();
        row.Children.Add(NumberField("Shatters when dropped from (lifts; 0 = never)", () => g.BreaksFromLifts, v => g.BreaksFromLifts = (int)Math.Max(0, v)));
        row.Children.Add(ObjectPicker("Leaves behind", o => o.Id != obj.Id, () => g.ShardsObjectId, v => g.ShardsObjectId = v, "(nothing)"));
        body.Children.Add(row);
        body.Children.Add(Note("Its hit points (Durability, below - 1 by default) decide how many blows it takes; its Destroyed sound is the shatter. Dropped onto the floor from a table or a shelf this many lifts up, it shatters too."));
    }

    // ================= Spellbooks =================

    private void BuildSpellbook(WorldObject obj)
    {
        var book = obj.Spellbook;
        var body = Group("Spells");
        body.Children.Add(Note("Exult's rules: casting costs mana equal to the spell's circle (unless you set a cost), needs the caster's Level to be at least its circle, and uses up one of each of its reagents (Reagent objects carried). Linear spells (circle 0) cost nothing."));
        body.Children.Add(Check("Every copy knows all its spells (unticked: only those learned with Learn Spell, as Exult's spellbooks)", () => book.StartsWithAllSpells, v => book.StartsWithAllSpells = v));
        body.Children.Add(CharacterIdList("Who can read it (empty = anyone with Can cast magic ticked, Character Editor)", book.AllowedCharacterIds));
        if (ProjectSession.IsUltima8)
        {
            // An Ultima 8 project: a focus casts its spell when double-clicked (a wand, a rod, a symbol, an amulet).
            var focus = new WrapPanel();
            focus.Children.Add(Check("Ultima 8: a focus - double-clicked, it casts its spell at once", () => book.U8Focus, v => book.U8Focus = v));
            focus.Children.Add(NumberField("Charges (-1 = never runs out)", () => book.U8FocusCharges, v => book.U8FocusCharges = (int)Math.Max(-1, v)));
            body.Children.Add(focus);
        }
        var looks = new WrapPanel();
        looks.Children.Add(SpritePicker("Open book (both pages; optional)", () => (book.OpenBookSprite.SpriteGroup, book.OpenBookSprite.SpriteName), (g, n) => { book.OpenBookSprite.SpriteGroup = g; book.OpenBookSprite.SpriteName = n; }, compact: true));
        looks.Children.Add(SpritePicker("Bookmark (optional)", () => (book.BookmarkSprite.SpriteGroup, book.BookmarkSprite.SpriteName), (g, n) => { book.BookmarkSprite.SpriteGroup = g; book.BookmarkSprite.SpriteName = n; }, compact: true));
        looks.Children.Add(SoundPicker("Page turn sound", () => book.PageTurnSoundResourceId, v => book.PageTurnSoundResourceId = v));
        body.Children.Add(looks);
        body.Children.Add(Note("In play it opens as Exult's spellbook: two pages, a circle a page, each spell's icon with how many times it can be cast now. Click a spell to mark it (the bookmark), double-click to cast; the corners turn the pages. " +
                               (ProjectSession.IsUltima6 ? "In Ultima 6 mode the Spell Editor (Tools) makes how spells are cast." : "Or design your own: pick a paperdoll for it below (Paperdoll) - it opens that instead, and its buttons can run Cast Spell (Who: whoever set it off = the one reading the book).")));
        var list = new StackPanel();
        body.Children.Add(CirclesEditor(() => ShowCurrent()));
        void Show()
        {
            list.Children.Clear();
            foreach (var spell in book.Spells.OrderBy(s => s.Circle).ToList())
            {
                var box = new GroupBox { Header = $"{CircleName(spell.Circle)}: {spell.Name}", Padding = new Thickness(6), Margin = new Thickness(0, 4, 0, 4) };
                var inner = new StackPanel();
                var top = new WrapPanel();
                top.Children.Add(TextField("Name", 160, () => spell.Name, v => { spell.Name = v.Length > 0 ? v : spell.Name; box.Header = $"{CircleName(spell.Circle)}: {spell.Name}"; }));
                var circleNumbers = Enumerable.Range(0, 9).Concat(_db.CustomCircles.OrderBy(c => c.Number).Select(c => c.Number)).ToList();
                var circle = new ComboBox { Width = 140, ItemsSource = circleNumbers.Select(CircleName).ToList(), SelectedIndex = Math.Max(0, circleNumbers.IndexOf(spell.Circle)) };
                circle.SelectionChanged += (_, _) => { spell.Circle = circleNumbers[Math.Max(0, circle.SelectedIndex)]; box.Header = $"{CircleName(spell.Circle)}: {spell.Name}"; };
                top.Children.Add(Labeled("Circle", circle));
                top.Children.Add(NumberField("Mana (-1 = its circle)", () => spell.ManaCost, v => spell.ManaCost = (int)Math.Max(-1, v)));
                top.Children.Add(TextField("Words of power", 120, () => spell.Words, v => spell.Words = v));
                top.Children.Add(Check("Click a target", () => spell.NeedsTarget, v => spell.NeedsTarget = v));
                if (ProjectSession.IsUltima8)
                {
                    var schools = new[] { "", "Necromancy", "Theurgy", "Sorcery", "Thaumaturgy", "Tempestry" };
                    var school = new ComboBox { Width = 120, IsEditable = true, ItemsSource = schools, Text = spell.School };
                    school.LostFocus += (_, _) => spell.School = school.Text.Trim();
                    school.SelectionChanged += (_, _) => { if (school.SelectedItem is string s) spell.School = s; };
                    top.Children.Add(Labeled("Ultima 8 school", school));
                }
                inner.Children.Add(top);
                inner.Children.Add(SpritePicker("Icon (on its page)", () => (spell.Icon.SpriteGroup, spell.Icon.SpriteName), (g, n) => { spell.Icon.SpriteGroup = g; spell.Icon.SpriteName = n; }, compact: true));
                if (spell.Reagents.Count == 0 && spell.ReagentObjectIds.Count > 0)
                {
                    spell.Reagents = spell.ReagentObjectIds.Distinct().Select(id => new RecipeInput { ObjectId = id, Quantity = 1 }).ToList(); // the older one-of-each list, now with amounts
                    spell.ReagentObjectIds.Clear();
                }
                inner.Children.Add(RecipeInputs(spell.Reagents, "Reagents (that many of each used up)", o => o.Type == ObjectType.Reagent, "Add reagent"));
                var delivery = new WrapPanel();
                delivery.Children.Add(ObjectPicker("Missile (flies to the target)", o => o.Type == ObjectType.Projectile, () => spell.MissileObjectId, v => spell.MissileObjectId = v, "(none - straight there)"));
                delivery.Children.Add(NumberField("Reach (tiles, 0 = the one target)", () => spell.RadiusTiles, v => spell.RadiusTiles = (int)Math.Clamp(v, 0, 64)));
                var affects = new ComboBox { Width = 130, ItemsSource = new[] { "Everyone", "Foes only", "Friends only" }, SelectedIndex = (int)spell.Affects };
                affects.SelectionChanged += (_, _) => spell.Affects = (SpellAffects)Math.Max(0, affects.SelectedIndex);
                delivery.Children.Add(Labeled("In its reach", affects));
                delivery.Children.Add(SpritePicker("Animation (over each one)", () => (spell.Animation.SpriteGroup, spell.Animation.SpriteName), (g, n) => { spell.Animation.SpriteGroup = g; spell.Animation.SpriteName = n; }, compact: true));
                inner.Children.Add(delivery);
                inner.Children.Add(EffectsEditor("Effects", spell.Effects));
                var bottom = new WrapPanel();
                bottom.Children.Add(SoundPicker("Cast sound", () => spell.CastSoundResourceId, v => spell.CastSoundResourceId = v));
                var remove = new Button { Content = "Remove spell", Padding = new Thickness(8, 1, 8, 1), VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 8) };
                remove.Click += (_, _) => { book.Spells.Remove(spell); Show(); };
                bottom.Children.Add(remove);
                inner.Children.Add(bottom);
                box.Content = inner;
                list.Children.Add(box);
            }
            var add = new Button { Content = "Add spell", Padding = new Thickness(8, 2, 8, 2), HorizontalAlignment = HorizontalAlignment.Left };
            add.Click += (_, _) => { book.Spells.Add(new SpellDefinition { Effects = { new MagicEffect { Kind = MagicEffectKind.Heal, Min = 5, Max = 10 } } }); Show(); };
            list.Children.Add(add);
        }
        Show();
        body.Children.Add(list);
    }

    private string CircleName(int circle) => _db.CircleName(circle);

    /// <summary>
    /// The circles: Exult's nine (Linear, First to Eighth) are fixed - they can't
    /// be renamed or deleted; yours come after them (9 and up), each with its
    /// name and the Level needed to cast from it. A circle of yours deleted:
    /// its spells (in every spellbook) go to the Eighth Circle.
    /// </summary>
    private FrameworkElement CirclesEditor(Action changed)
    {
        var panel = new StackPanel { Margin = new Thickness(0, 4, 0, 6) };
        void Show()
        {
            panel.Children.Clear();
            panel.Children.Add(new TextBlock { Text = "Circles (every spellbook)", FontWeight = FontWeights.SemiBold });
            panel.Children.Add(new TextBlock { Text = "Linear, First ... Eighth Circle - Exult's nine, fixed (Level needed = the circle).", Opacity = 0.6, FontSize = 11 });
            foreach (var custom in _db.CustomCircles.OrderBy(c => c.Number).ToList())
            {
                var row = new WrapPanel();
                row.Children.Add(new TextBlock { Text = $"{custom.Number}.", VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 6, 10), Width = 24 });
                row.Children.Add(TextField("Name", 160, () => custom.Name, v => { custom.Name = v.Length > 0 ? v : custom.Name; changed(); }));
                row.Children.Add(NumberField("Level needed", () => custom.LevelNeeded, v => custom.LevelNeeded = (int)Math.Clamp(v, 0, LevelSettings.MaxMaxLevel)));
                var remove = new Button { Content = "Delete", Padding = new Thickness(6, 0, 6, 0), VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 8) };
                remove.Click += (_, _) =>
                {
                    var spells = _db.Objects.Where(o => o.Type == ObjectType.Spellbook).SelectMany(o => o.Spellbook.Spells).Where(s => s.Circle == custom.Number).ToList();
                    if (spells.Count > 0 && MessageBox.Show(this, $"{spells.Count} spell{(spells.Count == 1 ? "" : "s")} in \"{custom.Name}\" will go to the Eighth Circle. Delete it?", "Delete circle", MessageBoxButton.YesNo) != MessageBoxResult.Yes) return;
                    foreach (var spell in spells) spell.Circle = 8;
                    _db.CustomCircles.Remove(custom);
                    changed();
                };
                row.Children.Add(remove);
                panel.Children.Add(row);
            }
            var add = new Button { Content = "Add a circle", Padding = new Thickness(6, 1, 6, 1), HorizontalAlignment = HorizontalAlignment.Left };
            add.Click += (_, _) =>
            {
                int number = Math.Max(9, _db.CustomCircles.Count == 0 ? 9 : _db.CustomCircles.Max(c => c.Number) + 1);
                _db.CustomCircles.Add(new SpellCircle { Number = number, Name = number == 9 ? "Ninth Circle" : $"Circle {number}", LevelNeeded = number });
                changed();
            };
            panel.Children.Add(add);
        }
        Show();
        return panel;
    }

    // ================= Useable objects =================

    private void BuildUseable(WorldObject obj)
    {
        var u = obj.Useable;
        var body = Group("Useable object");
        var row = new WrapPanel();
        row.Children.Add(NumberField("Charges (0 = no limit)", () => u.Charges, v => u.Charges = (int)Math.Max(0, v)));
        row.Children.Add(Check("Gone when used up (a scroll)", () => u.RemovedWhenUsedUp, v => u.RemovedWhenUsedUp = v));
        row.Children.Add(Check("Its effects go on a target you click", () => u.AsksForTarget, v => u.AsksForTarget = v));
        row.Children.Add(SoundPicker("Use sound", () => u.UseSoundResourceId, v => u.UseSoundResourceId = v));
        body.Children.Add(row);
        body.Children.Add(SpritePicker("Used-up sprite (when it stays - a spent wand)", () => (u.UsedUpSprite.SpriteGroup, u.UsedUpSprite.SpriteName), (g, n) => { u.UsedUpSprite.SpriteGroup = g; u.UsedUpSprite.SpriteName = n; }));
        body.Children.Add(EffectsEditor("Effects (optional - its events can do the rest)", u.Effects));
        body.Children.Add(Note("Each use: its effects, then its By Use event (Event tab), and one charge is used. Used up, it's \"Used ...\" and does nothing more."));
    }

    // ================= Levers =================

    private void BuildLever(WorldObject obj)
    {
        var l = obj.Lever;
        var body = Group("Lever / switch / button");
        var row = new WrapPanel();
        var kind = new ComboBox { Width = 110, ItemsSource = Enum.GetValues<LeverKind>(), SelectedItem = l.Kind };
        kind.SelectionChanged += (_, _) => { l.Kind = (LeverKind)kind.SelectedItem; ShowCurrent(); };
        row.Children.Add(Labeled("Kind", kind));
        if (l.Kind != LeverKind.Button) row.Children.Add(Check("Starts on", () => l.StartsOn, v => l.StartsOn = v));
        else row.Children.Add(NumberField("Springs back after (seconds)", () => l.ButtonResetSeconds, v => l.ButtonResetSeconds = Math.Max(0.1, v)));
        body.Children.Add(row);
        body.Children.Add(SpritePicker(l.Kind == LeverKind.Button ? "Pressed sprite" : "On sprite", () => (l.OnSprite.SpriteGroup, l.OnSprite.SpriteName), (g, n) => { l.OnSprite.SpriteGroup = g; l.OnSprite.SpriteName = n; }));
        var sounds = new WrapPanel();
        sounds.Children.Add(SoundPicker(l.Kind == LeverKind.Button ? "Press sound" : "On sound", () => l.OnSoundResourceId, v => l.OnSoundResourceId = v));
        sounds.Children.Add(SoundPicker(l.Kind == LeverKind.Button ? "Spring back sound" : "Off sound", () => l.OffSoundResourceId, v => l.OffSoundResourceId = v));
        body.Children.Add(sounds);
        body.Children.Add(Note("What it works is set on each placed one: Map Editor, right-click it > Link to..., then click the doors, lights, explosives, traps or other objects. Each pull toggles them (a door opens or closes - even a locked one, as a portcullis winch does)."));
    }

    // ================= Stairs and ladders =================

    private void BuildStairs(WorldObject obj)
    {
        var s = obj.Stairs;
        var body = Group("Stairs / ladder");
        var row = new WrapPanel();
        var kind = new ComboBox { Width = 110, ItemsSource = Enum.GetValues<StairsKind>(), SelectedItem = s.Kind };
        kind.SelectionChanged += (_, _) => { s.Kind = (StairsKind)kind.SelectedItem; obj.IsSolid = s.Kind == StairsKind.Stairs; ShowCurrent(); };
        row.Children.Add(Labeled("Kind", kind));
        if (s.Kind == StairsKind.Stairs && s.DesignId < 0)
        {
            var dirs = new[] { SpriteDirection.North, SpriteDirection.East, SpriteDirection.South, SpriteDirection.West };
            var toward = new ComboBox { Width = 90, ItemsSource = dirs, SelectedItem = dirs.Contains(s.RisesToward) ? s.RisesToward : SpriteDirection.North };
            toward.SelectionChanged += (_, _) => s.RisesToward = (SpriteDirection)toward.SelectedItem;
            row.Children.Add(Labeled("Goes up toward", toward));
        }
        row.Children.Add(SoundPicker(s.Kind == StairsKind.Ladder ? "Climb sound" : "Step sound", () => s.ClimbSoundResourceId, v => s.ClimbSoundResourceId = v));
        body.Children.Add(row);
        if (s.Kind == StairsKind.Stairs) body.Children.Add(StairDesignPicker(obj));
        body.Children.Add(Note(s.Kind == StairsKind.Stairs
            ? s.DesignId >= 0
                ? "Built from its staircase design: placed on the map as one object, but in play every step is its own piece to stand on, climbed a lift at a time (Exult's walking rule). Its Size and collision below aren't used for walking. Each placed copy picks its pose in the Map Editor (right-click > Facing)."
                : "Its footprint (Size and collision, below) is cut into steps along the way it goes up: its height (Size Z) in lifts, one lift a step, so walkers climb it by Exult's rule (a lift at a time). Make the footprint at least as many tiles long as it is high - 4 lifts high, 4 long. Or build it step by step: Design, above."
            : "A ladder isn't walked on: double-click it and the player climbs to its destination - set on each placed one in the Map Editor (right-click > Ladder destination...)."));
    }

    /// <summary>Stairs: the Staircase Designer design they're built from, a button to open the designer, and the whole staircase as a preview.</summary>
    private FrameworkElement StairDesignPicker(WorldObject obj)
    {
        if (ProjectSession.IsUltima6) // Ultima 5, Ultima 6 and its Apple IIgs mode: no Staircase Designer (the user, 2026-12-04)
            return new TextBlock { Text = "Ultima 5 / 6: stairs take you up or down at once (a ladder's, a stair's event: Klimb, Teleport, Change Map) - no Staircase Designer.", TextWrapping = TextWrapping.Wrap, Opacity = 0.75 };
        var s = obj.Stairs;
        var none = new StairDesign { Id = -1, Name = "(none - its own sprite, cut into steps)" };
        var choices = new List<StairDesign> { none };
        choices.AddRange(_db.StairDesigns);
        var combo = new ComboBox { Width = 260, ItemsSource = choices, DisplayMemberPath = nameof(StairDesign.Name) };
        combo.SelectedItem = choices.FirstOrDefault(d => d.Id == s.DesignId) ?? none;
        combo.SelectionChanged += (_, _) => { s.DesignId = (combo.SelectedItem as StairDesign)?.Id ?? -1; ShowCurrent(); };
        var open = new Button { Content = "Staircase Designer...", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 0, 4), VerticalAlignment = VerticalAlignment.Bottom };
        open.Click += (_, _) =>
        {
            var designer = new StaircaseDesignerWindow(_db, _sprites, _resources, TileWidth, TileHeight, s.DesignId) { Owner = this };
            designer.ShowDialog();
            // Opened from a staircase with no design yet: it takes the one left showing.
            if (s.DesignId < 0 || _db.StairDesigns.All(d => d.Id != s.DesignId)) s.DesignId = designer.SelectedDesignId;
            ShowCurrent();
        };
        var row = new WrapPanel();
        row.Children.Add(Labeled("Design (Staircase Designer)", combo));
        row.Children.Add(open);
        var panel = new StackPanel();
        panel.Children.Add(row);
        if (StairLook.DesignOf(obj, _db) is { } design && design.Resolve(SpriteDirection.North) is { } pose && StairLook.Bitmap(pose, _sprites, TileWidth, TileHeight) is { } picture)
        {
            var image = new Image { Source = picture, Stretch = Stretch.None, LayoutTransform = new ScaleTransform(2, 2) };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            panel.Children.Add(new Border { Background = Brushes.Black, BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Padding = new Thickness(4), HorizontalAlignment = HorizontalAlignment.Left, Child = image });
            panel.Children.Add(Note($"\"{design.Name}\": {pose.Steps.Count} steps, the top one {pose.Steps.Max(st => st.TopLift)} lifts up. Poses: {string.Join(", ", design.Poses.Where(p => p.Steps.Count > 0).Select(p => p.Facing))}."));
        }
        return panel;
    }

    /// <summary>A Wall: plain (its own sprite), or a wall set from the Wall Designer - a wall with a window, a doorway - placed as one wall.</summary>
    private void BuildWall(WorldObject obj)
    {
        var w = obj.Wall;
        var body = Group("Wall");
        if (ProjectSession.IsUltima6)
        {
            // Ultima 6 (list item 56, the user): a wall is its own sprite - a window or a doorway in a wall is its own sprite too,
            // as Ultima 5 / 6 drew them; walls are drawn with the Wall Kit (Map Editor > Wall Kits). No Wall Designer sets.
            body.Children.Add(Note("A wall: its own sprite. In Ultima 6 a wall with a window or a doorway in it is its own sprite (a Window or a Door object), as Ultima 6 drew them. Draw walls on the map with a Wall Kit (Map Editor > Wall Kits)."));
            return;
        }
        var none = new WallDesign { Id = -1, Name = "(none - a plain wall, its own sprite)" };
        var choices = new List<WallDesign> { none };
        choices.AddRange(_db.WallDesigns);
        var combo = new ComboBox { Width = 260, ItemsSource = choices, DisplayMemberPath = nameof(WallDesign.Name) };
        combo.SelectedItem = choices.FirstOrDefault(d => d.Id == w.DesignId) ?? none;
        combo.SelectionChanged += (_, _) => { w.DesignId = (combo.SelectedItem as WallDesign)?.Id ?? -1; ShowCurrent(); };
        var open = new Button { Content = "Wall Designer...", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 0, 4), VerticalAlignment = VerticalAlignment.Bottom };
        open.Click += (_, _) =>
        {
            var designer = new WallDesignerWindow(_db, _sprites, TileWidth, TileHeight, w.DesignId) { Owner = this };
            designer.ShowDialog();
            // Opened from a wall with no set yet: it takes the one left showing.
            if (w.DesignId < 0 || _db.WallDesigns.All(d => d.Id != w.DesignId)) w.DesignId = designer.SelectedDesignId;
            ShowCurrent();
        };
        var row = new WrapPanel();
        row.Children.Add(Labeled("Built from (Wall Designer)", combo));
        row.Children.Add(open);
        body.Children.Add(row);
        if (WallLook.DesignOf(obj, _db) is { } design)
        {
            foreach (var run in new[] { WallRun.WestEast, WallRun.NorthSouth })
            {
                if (design.Poses.FirstOrDefault(p => p.Run == run && p.Pieces.Count > 0) is not { } pose || WallLook.Bitmap(pose, _db, _sprites, TileWidth, TileHeight) is not { } picture) continue;
                var image = new Image { Source = picture, Stretch = Stretch.None, LayoutTransform = new ScaleTransform(2, 2) };
                RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
                body.Children.Add(Note($"{WallDesign.RunName(run)}: {pose.Pieces.Count} pieces"));
                body.Children.Add(new Border { Background = Brushes.Black, BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Padding = new Thickness(4), HorizontalAlignment = HorizontalAlignment.Left, Child = image });
            }
            body.Children.Add(Note("Placed on the map as one wall (right-click > Runs: west-east or north-south); in play every piece is its own object - the wall a wall, the window a window (shutters, glass), the door a door (lock, key). Its own Size and collision below aren't used: each piece has its own."));
        }
        else body.Children.Add(Note("A plain wall: its own sprite and Size. For a wall with a window or a doorway in it, build a set in the Wall Designer and pick it here. A half wall is a plain Wall with a lower Height (Size Z: 5 lifts is a storey)."));
    }

    /// <summary>Any object can open a paperdoll (PaperDoll Editor) when double-clicked in play - a radio, a coffin, a sign, a machine with parts missing.</summary>
    private void BuildPaperdoll(WorldObject obj)
    {
        var body = Group("Paperdoll");
        var none = new DollDesign { Id = -1, Name = "(none)" };
        var choices = new List<DollDesign> { none };
        choices.AddRange(_db.DollDesigns);
        var combo = new ComboBox { Width = 260, ItemsSource = choices, DisplayMemberPath = nameof(DollDesign.Name) };
        combo.SelectedItem = choices.FirstOrDefault(d => d.Id == obj.DollDesignId) ?? none;
        combo.SelectionChanged += (_, _) => obj.DollDesignId = (combo.SelectedItem as DollDesign)?.Id ?? -1;
        var open = new Button { Content = "PaperDoll Editor...", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(0, 0, 0, 4), VerticalAlignment = VerticalAlignment.Bottom };
        open.Click += (_, _) =>
        {
            var editor = new PaperDollEditorWindow(_db, _sprites, _resources, _books, _containers, _variables, _stats, obj.DollDesignId) { Owner = this };
            editor.ShowDialog();
            // Opened from an object with no paperdoll yet: it takes the one left showing.
            if (obj.DollDesignId < 0 || _db.DollDesigns.All(d => d.Id != obj.DollDesignId)) obj.DollDesignId = editor.SelectedDesignId;
            ShowCurrent();
        };
        var row = new WrapPanel();
        row.Children.Add(Labeled("Opens paperdoll", combo));
        row.Children.Add(open);
        body.Children.Add(row);
        body.Children.Add(Note("Double-clicked in play, it opens this paperdoll (its own By Use event, if it has one that runs, goes first). Each placed copy keeps its own: what's in its slots, its lids and switches."));
    }

    // ================= Roofs, clocks, tools =================

    private void BuildRoof(WorldObject obj)
    {
        var r = obj.Roof;
        var body = Group("Roof");
        body.Children.Add(NumberField("Height (lifts; Exult: a storey is 5)", () => r.HeightLifts, v => r.HeightLifts = (int)Math.Max(1, v)));
        body.Children.Add(Note("It sits this many lifts up, over the building. When the player walks in underneath it, it (and every roof at its height or above, and whatever is up there) disappears until they come out - Exult's roofs. Stairs can lead up onto it."));
    }

    private void BuildClock(WorldObject obj)
    {
        var body = Group("Clock");
        body.Children.Add(Check("A sundial (tells the time only by daylight, outdoors)", () => obj.Clock.Sundial, v => obj.Clock.Sundial = v));
    }

    private void BuildTool(WorldObject obj)
    {
        var t = obj.Tool;
        var body = Group("Tool");
        var row = new WrapPanel();
        row.Children.Add(TextField("Kind (Hammer, Scythe, Shears, Saw...)", 160, () => t.ToolKind, v => t.ToolKind = v));
        row.Children.Add(SoundPicker("Use sound", () => t.UseSoundResourceId, v => t.UseSoundResourceId = v));
        body.Children.Add(row);
        body.Children.Add(Note("Plants and crafting recipes name the kind of tool they need. Used on anything else, that thing's By Tool Used event fires (Event tab of the object it's used on)."));
    }

    // ================= Crafting stations =================

    private void BuildCrafting(WorldObject obj)
    {
        var c = obj.Crafting;
        var body = Group("Crafting station: recipes");
        body.Children.Add(SpritePicker("Working sprite (optional - an animation while it works)", () => (c.WorkingSprite.SpriteGroup, c.WorkingSprite.SpriteName), (g, n) => { c.WorkingSprite.SpriteGroup = g; c.WorkingSprite.SpriteName = n; }));
        body.Children.Add(TextField("Hint, when there's nothing to make (Exult: \"Try grinding wheat upon this millstone.\")", 520, () => c.Hint, v => c.Hint = v));
        var list = new StackPanel();
        void Show()
        {
            list.Children.Clear();
            foreach (var recipe in c.Recipes.ToList())
            {
                var box = new GroupBox { Header = recipe.Name, Padding = new Thickness(6), Margin = new Thickness(0, 4, 0, 4) };
                var inner = new StackPanel();
                var top = new WrapPanel();
                top.Children.Add(TextField("Name", 160, () => recipe.Name, v => { recipe.Name = v.Length > 0 ? v : recipe.Name; box.Header = recipe.Name; }));
                top.Children.Add(ToolKindPicker("Needs tool", () => recipe.ToolKind, v => recipe.ToolKind = v, "(none - double-click)"));
                top.Children.Add(NumberField("Work (seconds)", () => recipe.WorkSeconds, v => recipe.WorkSeconds = Math.Max(0, v)));
                top.Children.Add(SoundPicker("Work sound", () => recipe.WorkSoundResourceId, v => recipe.WorkSoundResourceId = v));
                inner.Children.Add(top);
                inner.Children.Add(RecipeInputs(recipe.Inputs));
                var output = new WrapPanel();
                output.Children.Add(ObjectPicker("Makes", _ => true, () => recipe.OutputObjectId, v => recipe.OutputObjectId = v, "(nothing)"));
                output.Children.Add(NumberField("How many", () => recipe.OutputQuantity, v => recipe.OutputQuantity = (int)Math.Clamp(v, 1, ObjectTypes.MaxQuantity)));
                var remove = new Button { Content = "Remove recipe", Padding = new Thickness(8, 1, 8, 1), VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 8) };
                remove.Click += (_, _) => { c.Recipes.Remove(recipe); Show(); };
                output.Children.Add(remove);
                inner.Children.Add(output);
                box.Content = inner;
                list.Children.Add(box);
            }
            var add = new Button { Content = "Add recipe", Padding = new Thickness(8, 2, 8, 2), HorizontalAlignment = HorizontalAlignment.Left };
            add.Click += (_, _) => { c.Recipes.Add(new CraftingRecipe()); Show(); };
            list.Children.Add(add);
        }
        Show();
        body.Children.Add(list);
        body.Children.Add(Note("Ingredients come from what the party carries. The work plays out (the sound, the working sprite, the player at work), then what it makes appears on the station - or beside it - as Exult's millstone makes flour."));
    }

    private FrameworkElement RecipeInputs(List<RecipeInput> inputs, string label = "Ingredients (used up)", Func<WorldObject, bool>? filter = null, string addText = "Add ingredient")
    {
        var panel = new StackPanel { Margin = new Thickness(0, 2, 0, 4) };
        panel.Children.Add(new TextBlock { Text = label });
        void Show()
        {
            while (panel.Children.Count > 1) panel.Children.RemoveAt(1);
            foreach (var input in inputs.ToList())
            {
                var row = new WrapPanel();
                row.Children.Add(ObjectPicker("", filter ?? (_ => true), () => input.ObjectId, v => input.ObjectId = v, "(choose)"));
                row.Children.Add(NumberField("How many", () => input.Quantity, v => input.Quantity = (int)Math.Clamp(v, 1, ObjectTypes.MaxQuantity)));
                var remove = new Button { Content = "Remove", Padding = new Thickness(6, 0, 6, 0), VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 8) };
                remove.Click += (_, _) => { inputs.Remove(input); Show(); };
                row.Children.Add(remove);
                panel.Children.Add(row);
            }
            var add = new Button { Content = addText, Padding = new Thickness(6, 1, 6, 1), HorizontalAlignment = HorizontalAlignment.Left };
            add.Click += (_, _) => { inputs.Add(new RecipeInput()); Show(); };
            panel.Children.Add(add);
        }
        Show();
        return panel;
    }

    // ================= Instruments, explosives, bedrolls =================

    private void BuildInstrument(WorldObject obj)
    {
        var m = obj.Instrument;
        var body = Group("Musical instrument");
        body.Children.Add(SoundList("Tunes (one is played each time)", m.SongSoundIds));
        var poses = new List<string> { "(as they stand)" };
        poses.AddRange(ProjectSession.Poses.Poses.Select(p => p.Name).Distinct());
        var pose = new ComboBox { Width = 180, ItemsSource = poses, SelectedItem = poses.Contains(m.PlayingPose) ? m.PlayingPose : poses[0] };
        pose.SelectionChanged += (_, _) => m.PlayingPose = pose.SelectedIndex <= 0 ? string.Empty : (string)pose.SelectedItem;
        body.Children.Add(Labeled("Player's pose while playing (a Character Editor pose)", pose));
        body.Children.Add(Check("Music box: double-click opens it and its tune plays round and round; double-click again closes it and the music stops", () => m.MusicBox, v => m.MusicBox = v));
        body.Children.Add(SpritePicker("Open look (a music box; its own sprite above is the closed look)", () => (m.OpenSprite.SpriteGroup, m.OpenSprite.SpriteName), (g, n) => { m.OpenSprite.SpriteGroup = g; m.OpenSprite.SpriteName = n; }));
    }

    /// <summary>Custom: the Object Kit (ObjectKitWindow) - its pieces glued freely, its events and spawn points.</summary>
    // ---- The final edition (FINAL-EDITION-PLAN.md stage 2): a Container / Book is an object - its own settings edited here, in
    // the Container / Book editor opened on just this object's (what were the separate Containers / Books windows). ----

    private void BuildContainerKind(WorldObject obj)
    {
        obj.Container ??= new ContainerData { Id = obj.Id, Name = obj.Name, SpriteGroup = obj.SpriteGroup, SpriteName = obj.SpriteName };
        var body = Group("Container");
        var c = obj.Container;
        body.Children.Add(new TextBlock { Text = $"What it holds when the game starts: {c.StartingContents.Count} thing(s). Locked: {(c.IsLocked ? "yes" : "no")}. Everything a container has - its contents, its lock and key, its body kind, its look open and shut - is in its Settings.", TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 6) });
        var open = new Button { Content = "Settings...", Padding = new Thickness(10, 3, 10, 3), HorizontalAlignment = HorizontalAlignment.Left };
        open.Click += (_, _) =>
        {
            SyncIntoSettings(obj, obj.Container!); // (its Settings may hide these - Ultima 6 - so they must hold the object's own)
            var working = new ContainerDatabase { Containers = { obj.Container! } };
            var window = new ContainerEditorWindow(working, _sprites, _books, _db, _resources, _variables, _stats, KitCharacters ?? new CharacterDatabase()) { Owner = this };
            window.Loaded += (_, _) => window.ShowAsSettings(obj.Name); // (just this one - the user, 2026-12-26)
            window.ShowDialog();
            if ((window.Database.Containers.FirstOrDefault(x => x.Id == obj.Container!.Id) ?? window.Database.Containers.FirstOrDefault()) is { } edited)
            {
                obj.Container = edited;
                obj.Name = edited.Name; obj.SpriteGroup = edited.SpriteGroup; obj.SpriteName = edited.SpriteName;
                obj.Weight = edited.Weight; obj.Price = edited.Price; obj.IsSolid = edited.IsSolid; obj.IsPortable = edited.CanBePicked;
                obj.EventPages = edited.EventPages;
            }
            ShowCurrent();
        };
        body.Children.Add(open);
    }

    private void BuildBookKind(WorldObject obj)
    {
        obj.Book ??= new BookData { Id = obj.Id, Name = obj.Name, SpriteGroup = obj.SpriteGroup, SpriteName = obj.SpriteName };
        var body = Group("Book");
        body.Children.Add(new TextBlock { Text = "Its pages, words and pictures - and how it reads - are in its Settings.", TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 6) });
        var open = new Button { Content = "Settings...", Padding = new Thickness(10, 3, 10, 3), HorizontalAlignment = HorizontalAlignment.Left };
        open.Click += (_, _) =>
        {
            SyncIntoSettings(obj, obj.Book!);
            var working = new BookDatabase { Books = { obj.Book! } };
            var window = new BookEditorWindow(working, _sprites, new FactionDatabase(), _resources, _db, _variables, _stats, _containers) { Owner = this };
            window.Loaded += (_, _) => window.ShowAsSettings(obj.Name);
            window.ShowDialog();
            if ((window.Database.Books.FirstOrDefault(x => x.Id == obj.Book!.Id) ?? window.Database.Books.FirstOrDefault()) is { } edited)
            {
                obj.Book = edited;
                obj.Name = edited.Name; obj.SpriteGroup = edited.SpriteGroup; obj.SpriteName = edited.SpriteName;
                obj.Weight = edited.Weight; obj.Price = edited.Price; obj.IsSolid = edited.IsSolid; obj.IsPortable = edited.CanBePicked;
                obj.EventPages = edited.EventPages;
            }
            ShowCurrent();
        };
        body.Children.Add(open);
        if (!ProjectSession.IsUltima6) return;
        // Ultima 6 (the user, 2026-12-29): its looks and sounds here, out of its Settings (which keeps its words and its events).
        var b = obj.Book!;
        body.Children.Add(SpritePicker("Breaking look (being destroyed - optional)", () => (b.ChatteredSpriteGroup, b.ChatteredSpriteName), (g, n) => { b.ChatteredSpriteGroup = g; b.ChatteredSpriteName = n; }));
        body.Children.Add(SpritePicker("Destroyed look (optional)", () => (b.DestroyedSpriteGroup, b.DestroyedSpriteName), (g, n) => { b.DestroyedSpriteGroup = g; b.DestroyedSpriteName = n; }));
        body.Children.Add(SoundPicker("Open sound", () => b.OpenSoundResourceId, v => b.OpenSoundResourceId = v));
        body.Children.Add(SoundPicker("Close sound", () => b.CloseSoundResourceId, v => b.CloseSoundResourceId = v));
        body.Children.Add(SoundPicker("Page flip sound", () => b.PageFlipSoundResourceId, v => b.PageFlipSoundResourceId = v));
    }

    /// <summary>The object's own name, weight, price, look and solidity into its container / book data before its Settings opens
    /// (copied back after - a field the Settings hides must not bring back an old value; b1102).</summary>
    private static void SyncIntoSettings(WorldObject obj, PlaceableItemBase data)
    {
        data.Name = obj.Name; data.Weight = (float)obj.Weight; data.Price = obj.Price;
        data.SpriteGroup = obj.SpriteGroup; data.SpriteName = obj.SpriteName;
        data.IsSolid = obj.IsSolid; data.CanBePicked = obj.IsPortable;
    }

    private void BuildObjectKit(WorldObject obj)
    {
        var body = Group("Object Kit");
        var (w, h, d, n) = ObjectKitWindow.Totals(obj, _db, _books, _containers);
        body.Children.Add(new TextBlock { Text = n == 0 ? "Nothing glued in yet." : $"{n} piece{(n == 1 ? "" : "s")} glued in. The whole body: weight {w:0.##}, hit points {h}, defense {d} (its own numbers above plus every piece's).", TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 6) });
        body.Children.Add(new TextBlock { Text = "Its sprite (above) is what it is called and how it shows in a pack or a shop; on the map you see its pieces. Destroyed, its On Destroy event decides what happens (every container in it spills).", TextWrapping = TextWrapping.Wrap, FontSize = 11, Opacity = 0.75, Margin = new Thickness(0, 0, 0, 6) });
        var open = new Button { Content = "Open Object Kit...", Padding = new Thickness(10, 3, 10, 3), HorizontalAlignment = HorizontalAlignment.Left };
        open.Click += (_, _) =>
        {
            new ObjectKitWindow(obj, _db, _sprites, _books, _containers, _resources, _variables, _stats, KitCharacters, KitPoses, KitTileset, TileWidth, TileHeight) { Owner = this }.ShowDialog();
            ShowCurrent();
        };
        body.Children.Add(open);
    }

    private void BuildKite(WorldObject obj)
    {
        var k = obj.Kite;
        var body = Group("Kite");
        body.Children.Add(new TextBlock { Text = "One sprite holds the whole flight (Sprite section above). Say which frames (counted from 0) go up, stay up and come down. The going up and the coming down take one frame time each frame, while it really climbs its floors.", TextWrapping = TextWrapping.Wrap, FontSize = 11, Opacity = 0.7 });
        var flight = new WrapPanel();
        flight.Children.Add(NumberField("Floors up (5 lifts each)", () => k.FlyFloors, v => k.FlyFloors = (int)Math.Max(1, v)));
        flight.Children.Add(NumberField("Stays up (seconds)", () => k.FlySeconds, v => k.FlySeconds = (int)Math.Max(0, v)));
        flight.Children.Add(NumberField("Frame time (ms)", () => k.FrameMilliseconds, v => k.FrameMilliseconds = (int)Math.Max(20, v)));
        body.Children.Add(flight);
        foreach (var (label, get, set) in new (string, Func<(int, int)>, Action<int, int>)[]
        {
            ("Going up", () => (k.RiseFirstFrame, k.RiseLastFrame), (a, b) => { k.RiseFirstFrame = a; k.RiseLastFrame = b; }),
            ("Staying up", () => (k.FlyFirstFrame, k.FlyLastFrame), (a, b) => { k.FlyFirstFrame = a; k.FlyLastFrame = b; }),
            ("Coming down", () => (k.LandFirstFrame, k.LandLastFrame), (a, b) => { k.LandFirstFrame = a; k.LandLastFrame = b; }),
        })
        {
            var row = new WrapPanel();
            row.Children.Add(NumberField(label + ": first frame", () => get().Item1, v => set((int)Math.Max(0, v), get().Item2)));
            row.Children.Add(NumberField("last frame", () => get().Item2, v => set(get().Item1, (int)Math.Max(0, v))));
            body.Children.Add(row);
        }
        body.Children.Add(Check("Outdoors only (under a roof it refuses, and the character says its Outdoors only line, Character Editor > Verbose)", () => k.OutdoorsOnly, v => k.OutdoorsOnly = v));
        body.Children.Add(SoundPicker("Sound as it takes off", () => k.SoundResourceId, v => k.SoundResourceId = v));
    }

    private void BuildExplosive(WorldObject obj)
    {
        var e = obj.Explosive;
        var body = Group("Explosive");
        var flags = new WrapPanel();
        flags.Children.Add(Check("Lit by double-clicking", () => e.LitByDoubleClick, v => e.LitByDoubleClick = v));
        flags.Children.Add(Check("Goes off when struck", () => e.ExplodesWhenStruck, v => e.ExplodesWhenStruck = v));
        flags.Children.Add(NumberField("Fuse (seconds)", () => e.FuseSeconds, v => e.FuseSeconds = Math.Max(0, v)));
        body.Children.Add(flags);
        var blast = new WrapPanel();
        blast.Children.Add(NumberField("Reach (tiles of 8 px)", () => e.RadiusTiles, v => e.RadiusTiles = (int)Math.Max(1, v)));
        blast.Children.Add(NumberField("Damage from", () => e.DamageMin, v => e.DamageMin = (int)Math.Max(0, v)));
        blast.Children.Add(NumberField("to", () => e.DamageMax, v => e.DamageMax = (int)Math.Max(0, v)));
        body.Children.Add(blast);
        body.Children.Add(SpritePicker("Lit sprite (fuse burning)", () => (e.LitSprite.SpriteGroup, e.LitSprite.SpriteName), (g, n) => { e.LitSprite.SpriteGroup = g; e.LitSprite.SpriteName = n; }));
        body.Children.Add(SpritePicker("Explosion sprite (played once)", () => (e.ExplosionSprite.SpriteGroup, e.ExplosionSprite.SpriteName), (g, n) => { e.ExplosionSprite.SpriteGroup = g; e.ExplosionSprite.SpriteName = n; }));
        var sounds = new WrapPanel();
        sounds.Children.Add(SoundPicker("Fuse sound", () => e.FuseSoundResourceId, v => e.FuseSoundResourceId = v));
        sounds.Children.Add(SoundPicker("Explosion sound", () => e.ExplosionSoundResourceId, v => e.ExplosionSoundResourceId = v));
        body.Children.Add(sounds);
        body.Children.Add(Note("The blast hurts everyone in reach (the player and the party too), strikes breakable things in reach for the same damage, and sets off other explosives. Blowing up what belongs to someone, in sight of their side, is a crime."));
    }

    private void BuildProjectile(WorldObject obj)
    {
        var p = obj.Projectile;
        var body = Group("Projectile");
        var row = new WrapPanel();
        row.Children.Add(NumberField("Speed (tiles of 8px a second)", () => p.SpeedTiles, v => p.SpeedTiles = Math.Clamp(v, 1, 400)));
        row.Children.Add(NumberField("Flies (tiles of 8px)", () => p.RangeTiles, v => p.RangeTiles = (int)Math.Clamp(v, 1, 1000)));
        row.Children.Add(NumberField("Damage from", () => p.DamageMin, v => p.DamageMin = (int)Math.Max(0, v)));
        row.Children.Add(NumberField("to", () => p.DamageMax, v => p.DamageMax = (int)Math.Max(0, v)));
        var ailment = new ComboBox { Width = 120, ItemsSource = Enum.GetValues<TrapAilment>(), SelectedItem = p.Ailment };
        ailment.SelectionChanged += (_, _) => p.Ailment = (TrapAilment)ailment.SelectedItem;
        row.Children.Add(Labeled("Also makes them", ailment));
        body.Children.Add(row);
        body.Children.Add(Check("Its picture turns the way it flies (draw it pointing down)", () => p.RotatesToDirection, v => p.RotatesToDirection = v));
        body.Children.Add(Check("Explodes when it hits someone", () => p.Explodes, v => { p.Explodes = v; ShowCurrent(); }));
        if (p.Explodes)
        {
            body.Children.Add(Check("...and wherever its flight ends (a wall, its range)", () => p.ExplodesAtEnd, v => p.ExplodesAtEnd = v));
            body.Children.Add(NumberField("Blast radius (tiles of 8px)", () => p.RadiusTiles, v => p.RadiusTiles = (int)Math.Clamp(v, 1, 64)));
            body.Children.Add(SpritePicker("Blast (played once)", () => (p.ExplosionSprite.SpriteGroup, p.ExplosionSprite.SpriteName), (g, n) => { p.ExplosionSprite.SpriteGroup = g; p.ExplosionSprite.SpriteName = n; }));
            body.Children.Add(SoundPicker("Blast sound", () => p.ExplosionSoundResourceId, v => p.ExplosionSoundResourceId = v));
        }
        var sounds = new WrapPanel();
        sounds.Children.Add(SoundPicker("Launch sound", () => p.LaunchSoundResourceId, v => p.LaunchSoundResourceId = v));
        sounds.Children.Add(SoundPicker("Hit sound", () => p.HitSoundResourceId, v => p.HitSoundResourceId = v));
        body.Children.Add(sounds);
        body.Children.Add(Note("A real object while it flies, as Ultima VII's fireballs are: pause the game and it hangs in the air - click it to see what it is; it's too heavy to pick up. " +
                               "It hurts the first character it meets and stops at anything solid. Its By Use event runs on whoever it hits. A shooting trap shoots it (Trap > Shooting)."));
    }

    private void BuildBedroll(WorldObject obj)
    {
        var b = obj.Bedroll;
        var body = Group("Bedroll");
        var row = new WrapPanel();
        row.Children.Add(NumberField("Sleep (game hours)", () => b.SleepHours, v => b.SleepHours = (int)Math.Clamp(v, 1, 24)));
        row.Children.Add(Check("Sleep until 6 in the morning instead", () => b.WakeAtDawn, v => b.WakeAtDawn = v));
        body.Children.Add(row);
        body.Children.Add(SpritePicker("Laid-out sprite (optional - while slept on)", () => (b.LaidOutSprite.SpriteGroup, b.LaidOutSprite.SpriteName), (g, n) => { b.LaidOutSprite.SpriteGroup = g; b.LaidOutSprite.SpriteName = n; }));
        body.Children.Add(Note("Carried, it's a bundle: put it down, then double-click it - it's laid out (its looks above, by the way it faces) and the player walks to its sleeping place and lies down, as on a bed. " +
                               "The hours above are used only when \"Ask how many hours\" is unticked. Exult's rest (advanceTimeDueToRest): for each party member not starving (food 10 or more): ailments wear off, health and mana come back by the hours slept, and food goes down by them. Lights burn down. Can't be used with enemies in sight."));
    }

    private void BuildReagent(WorldObject obj)
    {
        var body = Group("Reagent");
        body.Children.Add(Note("Stacks of up to 100 (set how many on each placed one: Map Editor, right-click > Quantity). Spellbook spells list the reagents they need."));
    }

    private void BuildTable(WorldObject obj)
    {
        var body = Group("Table / surface");
        body.Children.Add(Note("Its height (Size Z, below) is where things put on it rest. It's solid, so nobody walks through it - but you can reach over it to take what's on it, or what's behind it within reach (Exult's is_grabable)."));
    }

    // ================= Liquid containers =================

    private void BuildLiquid(WorldObject obj)
    {
        var l = obj.Liquid;
        var body = Group("Liquid container (Exult's bucket)");
        body.Children.Add(Note("Its own sprite (Look, above) is how it looks empty. Below: the liquids it can hold - each a Food object set to Liquid - and how THIS container looks full of each. A liquid not on the list can't go in it."));
        body.Children.Add(LiquidsHelpButton());
        var liquids = LiquidFoods();
        if (liquids.Count == 0)
            body.Children.Add(new TextBlock { Text = "No liquids yet: make a Food object and set it to Liquid (Milk, Water, Wine...), then add it here.", Foreground = Brushes.Firebrick, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 4) });
        var list = new StackPanel();
        void Show()
        {
            AnimationPreviewButton.StopAll();
            list.Children.Clear();
            foreach (var entry in l.Liquids.ToList())
            {
                var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 2) };
                row.Children.Add(ObjectPicker("Holds", o => o.Type == ObjectType.Food && o.Food.IsLiquid, () => entry.FoodId, v => { entry.FoodId = v; }, "(choose a liquid)"));
                row.Children.Add(SpritePicker("Its look full of it", () => (entry.Sprite.SpriteGroup, entry.Sprite.SpriteName), (g, n) => { entry.Sprite.SpriteGroup = g; entry.Sprite.SpriteName = n; }, compact: true));
                var remove = new Button { Content = "Remove", Padding = new Thickness(6, 0, 6, 0), VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 8) };
                remove.Click += (_, _) => { l.Liquids.Remove(entry); if (l.StartsFullOfId == entry.FoodId) l.StartsFullOfId = -1; Show(); };
                row.Children.Add(remove);
                list.Children.Add(row);
            }
            var add = new Button { Content = "Add a liquid it can hold", Padding = new Thickness(8, 2, 8, 2), HorizontalAlignment = HorizontalAlignment.Left, IsEnabled = liquids.Count > 0 };
            add.Click += (_, _) => { l.Liquids.Add(new LiquidDefinition { FoodId = liquids.FirstOrDefault(f => l.Liquids.All(x => x.FoodId != f.Id))?.Id ?? -1 }); Show(); };
            list.Children.Add(add);
        }
        Show();
        body.Children.Add(list);
        var row2 = new WrapPanel { Margin = new Thickness(0, 6, 0, 0) };
        row2.Children.Add(ObjectPicker("Starts full of", o => o.Type == ObjectType.Food && o.Food.IsLiquid, () => l.StartsFullOfId, v => l.StartsFullOfId = v, "(empty)"));
        row2.Children.Add(SoundPicker("Fill sound", () => l.FillSoundResourceId, v => l.FillSoundResourceId = v));
        row2.Children.Add(SoundPicker("Pour sound", () => l.PourSoundResourceId, v => l.PourSoundResourceId = v));
        row2.Children.Add(ObjectPicker("A spill leaves", o => o.Id != obj.Id, () => l.SpillObjectId, v => l.SpillObjectId = v, "(nothing)"));
        body.Children.Add(row2);
        body.Children.Add(Check("Used up when poured into another container (a bottle thrown away)", () => l.UsedUpWhenPouredOut, v => l.UsedUpWhenPouredOut = v));
        body.Children.Add(Note("Pouring: use a full container on an empty one (or an empty one on a full one) and the liquid goes across, if the empty one can hold it. A liquid on its own (a Food set to Liquid, like a bottle of water) used on an empty container, or the container used on it, fills it - and is used up."));
    }

    private List<WorldObject> LiquidFoods() => _db.Objects.Where(o => o.TypeChosen && o.Type == ObjectType.Food && o.Food.IsLiquid).ToList();

    private Button LiquidsHelpButton()
    {
        var help = new Button { Content = "How liquids work (with pictures)...", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 1, 8, 1), Margin = new Thickness(0, 2, 0, 6) };
        help.Click += (_, _) => new LiquidsHelpWindow { Owner = this }.ShowDialog();
        return help;
    }

    /// <summary>A liquid source (Exult's well, water trough, a wine cask): a liquid container used on it fills with its liquid.</summary>
    private void BuildLiquidSource(WorldObject obj)
    {
        if (obj.Type is not (ObjectType.Junk or ObjectType.UseableObject or ObjectType.CraftingStation)) return; // a well, a trough, a wine cask
        var body = Group("Liquid source (a well, a water trough, a wine cask)");
        body.Children.Add(ObjectPicker("Fills liquid containers with", o => o.Type == ObjectType.Food && o.Food.IsLiquid, () => obj.LiquidSourceId, v => obj.LiquidSourceId = v, "(nothing - not a source)"));
        body.Children.Add(Note("Leave it at (nothing) unless a bucket or bottle is filled here (Exult's well). The list shows your liquids: Food objects set to Liquid."));
        body.Children.Add(LiquidsHelpButton());
    }

    // ================= Building blocks =================

    /// <summary>A drop-down of objects (filtered), with a "none" choice.</summary>
    private FrameworkElement ObjectPicker(string label, Func<WorldObject, bool> filter, Func<int> get, Action<int> set, string none)
    {
        var choices = new List<object> { new WorldObject { Id = -1, Name = none } };
        choices.AddRange(_db.Objects.Where(o => o.TypeChosen && filter(o)));
        var combo = new ComboBox { Width = 200, ItemsSource = choices, DisplayMemberPath = "Name" };
        combo.SelectedItem = choices.OfType<WorldObject>().FirstOrDefault(o => o.Id == get()) ?? choices[0];
        combo.SelectionChanged += (_, _) => set(combo.SelectedItem is WorldObject o ? o.Id : -1);
        return label.Length == 0 ? new StackPanel { Margin = new Thickness(0, 14, 16, 6), Children = { combo } } : Labeled(label, combo);
    }

    /// <summary>A list of objects (keys on a keychain, a spell's reagents): each with Remove, and an Add drop-down.</summary>
    private FrameworkElement ObjectIdList(string label, List<int> ids, Func<WorldObject, bool> filter)
    {
        var panel = new StackPanel { Margin = new Thickness(0, 2, 0, 6) };
        void Show()
        {
            panel.Children.Clear();
            panel.Children.Add(new TextBlock { Text = label });
            var row = new WrapPanel();
            foreach (int id in ids.ToList())
            {
                var name = _db.Objects.FirstOrDefault(o => o.Id == id)?.Name ?? $"(missing #{id})";
                var chip = new Button { Content = $"{name}  ✕", Padding = new Thickness(6, 1, 6, 1), Margin = new Thickness(0, 2, 6, 2), ToolTip = "Click to remove" };
                chip.Click += (_, _) => { ids.Remove(id); Show(); };
                row.Children.Add(chip);
            }
            var choices = new List<object> { new WorldObject { Id = -1, Name = "Add..." } };
            choices.AddRange(_db.Objects.Where(o => o.TypeChosen && filter(o)));
            var add = new ComboBox { Width = 160, ItemsSource = choices, DisplayMemberPath = "Name", SelectedIndex = 0, Margin = new Thickness(0, 2, 0, 2), HorizontalAlignment = HorizontalAlignment.Left };
            add.SelectionChanged += (_, _) => { if (add.SelectedItem is WorldObject { Id: >= 0 } o) { ids.Add(o.Id); Show(); } };
            row.Children.Add(add);
            panel.Children.Add(row);
        }
        Show();
        return panel;
    }

    /// <summary>A list of characters (who can read a spellbook).</summary>
    private FrameworkElement CharacterIdList(string label, List<int> ids)
    {
        var characters = ProjectSession.CharactersProvider?.Invoke()?.Characters ?? new List<CharacterDefinition>();
        var panel = new StackPanel { Margin = new Thickness(0, 2, 0, 6) };
        void Show()
        {
            panel.Children.Clear();
            panel.Children.Add(new TextBlock { Text = label });
            var row = new WrapPanel();
            foreach (int id in ids.ToList())
            {
                var name = characters.FirstOrDefault(c => c.Id == id)?.Name ?? $"(missing #{id})";
                var chip = new Button { Content = $"{name}  ✕", Padding = new Thickness(6, 1, 6, 1), Margin = new Thickness(0, 2, 6, 2), ToolTip = "Click to remove" };
                chip.Click += (_, _) => { ids.Remove(id); Show(); };
                row.Children.Add(chip);
            }
            var choices = new List<CharacterDefinition> { new() { Id = -1, Name = "Add..." } };
            choices.AddRange(characters.Where(c => !ids.Contains(c.Id)).OrderBy(c => c.Name));
            var add = new ComboBox { Width = 160, ItemsSource = choices, DisplayMemberPath = "Name", SelectedIndex = 0, Margin = new Thickness(0, 2, 0, 2), HorizontalAlignment = HorizontalAlignment.Left };
            add.SelectionChanged += (_, _) => { if (add.SelectedItem is CharacterDefinition { Id: >= 0 } c) { ids.Add(c.Id); Show(); } };
            row.Children.Add(add);
            panel.Children.Add(row);
        }
        Show();
        return panel;
    }

    /// <summary>A list of sounds (an instrument's tunes).</summary>
    private FrameworkElement SoundList(string label, List<int> ids)
    {
        var panel = new StackPanel { Margin = new Thickness(0, 2, 0, 6) };
        void Show()
        {
            panel.Children.Clear();
            panel.Children.Add(new TextBlock { Text = label });
            var row = new WrapPanel();
            foreach (int id in ids.ToList())
            {
                var name = _resources.Entries.FirstOrDefault(r => r.Id == id)?.Name ?? $"(missing #{id})";
                var chip = new Button { Content = $"{name}  ✕", Padding = new Thickness(6, 1, 6, 1), Margin = new Thickness(0, 2, 6, 2), ToolTip = "Click to remove" };
                chip.Click += (_, _) => { ids.Remove(id); Show(); };
                row.Children.Add(chip);
            }
            var choices = new List<object> { new ResourceEntry { Id = -1, Name = "Add..." } };
            choices.AddRange(_resources.Entries.Where(r => r.Kind is ResourceKind.Sound or ResourceKind.Music));
            var add = new ComboBox { Width = 160, ItemsSource = choices, DisplayMemberPath = "Name", SelectedIndex = 0, Margin = new Thickness(0, 2, 0, 2), HorizontalAlignment = HorizontalAlignment.Left };
            add.SelectionChanged += (_, _) => { if (add.SelectedItem is ResourceEntry { Id: >= 0 } r) { ids.Add(r.Id); Show(); } };
            row.Children.Add(add);
            panel.Children.Add(row);
        }
        Show();
        return panel;
    }

    /// <summary>One choice in an effect's drop-down: a built-in effect, or a custom one (green).</summary>
    private sealed record EffectChoice(MagicEffectKind Kind, CustomEffect? Custom)
    {
        public override string ToString() => Custom is null ? MagicEffect.KindName(Kind) : Custom.Name;
    }

    /// <summary>
    /// A list of effects: each a kind - built in, or a custom one (green) -
    /// and (where it means something) an amount from-to, with Remove; and Add.
    /// "Add Custom Stat..." makes a new custom effect: a name and the event
    /// commands it runs (no conditions). Custom ones can be edited and deleted.
    /// </summary>
    private FrameworkElement EffectsEditor(string label, List<MagicEffect> effects)
    {
        var panel = new StackPanel { Margin = new Thickness(0, 4, 0, 6) };
        void Show()
        {
            panel.Children.Clear();
            panel.Children.Add(new TextBlock { Text = label });
            var choices = Enum.GetValues<MagicEffectKind>().Where(k => k != MagicEffectKind.Custom && !(k == MagicEffectKind.Nourish && U6NoHunger)
                    && !(k is MagicEffectKind.Peer or MagicEffectKind.WizardEye && !ProjectSession.IsUltima6)) /* (Ultima 6's own) */.Select(k => new EffectChoice(k, null)) // (Ultima 6: no Nourish - no hunger)
                .Concat(_db.CustomEffects.Select(c => new EffectChoice(MagicEffectKind.Custom, c))).ToList();
            foreach (var effect in effects.ToList())
            {
                var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 2) };
                var kind = new ComboBox { Width = 170, ItemsSource = choices };
                kind.ItemContainerStyle = CustomEffectStyle();
                kind.SelectedItem = effect.Kind == MagicEffectKind.Custom
                    ? choices.FirstOrDefault(c => c.Custom?.Id == effect.CustomEffectId)
                    : choices.FirstOrDefault(c => c.Custom is null && c.Kind == effect.Kind);
                if (effect.Kind == MagicEffectKind.Custom) kind.Foreground = Brushes.Green;
                kind.SelectionChanged += (_, _) =>
                {
                    if (kind.SelectedItem is not EffectChoice choice) return;
                    effect.Kind = choice.Kind;
                    effect.CustomEffectId = choice.Custom?.Id ?? -1;
                    Show();
                };
                row.Children.Add(kind);
                if (MagicEffect.HasAmount(effect.Kind))
                {
                    row.Children.Add(InlineNumber(() => effect.Min, v => effect.Min = v));
                    row.Children.Add(new TextBlock { Text = "to", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(4, 0, 4, 0) });
                    row.Children.Add(InlineNumber(() => effect.Max, v => effect.Max = v));
                }
                if (MagicEffect.NeedsObject(effect.Kind))
                    row.Children.Add(ObjectPicker("", o => o.Type != ObjectType.Projectile, () => effect.ThingId, v => effect.ThingId = v, "(choose the object)"));
                if (effect.Kind == MagicEffectKind.DestroyField)
                    row.Children.Add(ObjectPicker("", o => o.Type != ObjectType.Projectile, () => effect.ThingId, v => effect.ThingId = v, "(any field a spell made)"));
                if (effect.Kind == MagicEffectKind.CommonEvent)
                {
                    var commons = ProjectSession.SettingsProvider?.Invoke()?.CommonEvents.OrderBy(c => c.Name).ToList() ?? new List<CommonEventDefinition>();
                    var which = new ComboBox { Width = 170, ItemsSource = commons, DisplayMemberPath = "Name", SelectedItem = commons.FirstOrDefault(c => c.Id == effect.CommonEventId), Margin = new Thickness(6, 0, 0, 0),
                        ToolTip = "The Common Event that runs - on whoever the spell (or potion, food, useable) is used on: \"Whoever set it off\" in its commands." };
                    which.SelectionChanged += (_, _) => effect.CommonEventId = (which.SelectedItem as CommonEventDefinition)?.Id ?? -1;
                    row.Children.Add(which);
                }
                if (MagicEffect.NeedsCharacter(effect.Kind))
                {
                    var characters = ProjectSession.CharactersProvider?.Invoke()?.Characters.OrderBy(c => c.Name).ToList() ?? new List<CharacterDefinition>();
                    var who = new ComboBox { Width = 150, ItemsSource = characters, DisplayMemberPath = "Name", SelectedItem = characters.FirstOrDefault(c => c.Id == effect.ThingId), Margin = new Thickness(6, 0, 0, 0), ToolTip = "Who is summoned" };
                    who.SelectionChanged += (_, _) => effect.ThingId = (who.SelectedItem as CharacterDefinition)?.Id ?? -1;
                    row.Children.Add(who);
                }
                if (MagicEffect.HasSeconds(effect.Kind))
                {
                    row.Children.Add(new TextBlock { Text = "for", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(6, 0, 4, 0) });
                    row.Children.Add(InlineNumber(() => (int)effect.Seconds, v => effect.Seconds = Math.Max(1, v)));
                    row.Children.Add(new TextBlock { Text = "s", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(2, 0, 0, 0) });
                }
                if (effect.Kind == MagicEffectKind.Custom && _db.CustomEffects.FirstOrDefault(c => c.Id == effect.CustomEffectId) is { } custom)
                {
                    var editCustom = new Button { Content = "Edit...", Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(6, 0, 0, 0), ToolTip = "Its name and event commands" };
                    editCustom.Click += (_, _) => { EditCustomEffect(custom); Show(); };
                    row.Children.Add(editCustom);
                }
                else row.Children.Add(new TextBlock { Text = MagicEffect.Describe(effect), Opacity = 0.6, FontSize = 11, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(8, 0, 8, 0) });
                var remove = new Button { Content = "✕", Width = 22, ToolTip = "Remove this effect", Margin = new Thickness(6, 0, 0, 0) };
                remove.Click += (_, _) => { effects.Remove(effect); Show(); };
                row.Children.Add(remove);
                panel.Children.Add(row);
            }
            var buttons = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 0) };
            var add = new Button { Content = "Add effect", Padding = new Thickness(6, 1, 6, 1) };
            add.Click += (_, _) => { effects.Add(new MagicEffect()); Show(); };
            var addCustom = new Button { Content = "Add Custom Stat...", Padding = new Thickness(6, 1, 6, 1), Margin = new Thickness(6, 0, 0, 0), Foreground = Brushes.Green,
                ToolTip = "A new effect of your own: a name, and the event commands it runs on whoever it's used on" };
            addCustom.Click += (_, _) =>
            {
                var custom = new CustomEffect { Id = _db.NextCustomEffectId(), Name = "New Custom Stat" };
                if (!EditCustomEffect(custom, isNew: true)) return;
                _db.CustomEffects.Add(custom);
                effects.Add(new MagicEffect { Kind = MagicEffectKind.Custom, CustomEffectId = custom.Id });
                Show();
            };
            var deleteCustom = new Button { Content = "Delete a Custom Stat...", Padding = new Thickness(6, 1, 6, 1), Margin = new Thickness(6, 0, 0, 0), IsEnabled = _db.CustomEffects.Count > 0 };
            deleteCustom.Click += (_, _) =>
            {
                var menu = new ContextMenu();
                foreach (var custom in _db.CustomEffects.ToList())
                {
                    var item = new MenuItem { Header = custom.Name, Foreground = Brushes.Green };
                    item.Click += (_, _) =>
                    {
                        if (MessageBox.Show($"Delete the custom stat \"{custom.Name}\"? Every potion, food, spell and object using it loses it.", "Delete Custom Stat", MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes) return;
                        _db.CustomEffects.Remove(custom);
                        foreach (var list in AllEffectLists()) list.RemoveAll(e => e.Kind == MagicEffectKind.Custom && e.CustomEffectId == custom.Id);
                        ShowCurrent();
                    };
                    menu.Items.Add(item);
                }
                menu.PlacementTarget = deleteCustom;
                menu.IsOpen = true;
            };
            buttons.Children.Add(add);
            buttons.Children.Add(addCustom);
            buttons.Children.Add(deleteCustom);
            panel.Children.Add(buttons);
        }
        Show();
        return panel;
    }

    /// <summary>Custom effects in a drop-down are green; built-in ones black.</summary>
    private static Style CustomEffectStyle()
    {
        var style = new Style(typeof(ComboBoxItem));
        var trigger = new DataTrigger { Binding = new System.Windows.Data.Binding("Custom") { Converter = new IsNotNullConverter() }, Value = true };
        trigger.Setters.Add(new Setter(Control.ForegroundProperty, Brushes.Green));
        style.Triggers.Add(trigger);
        return style;
    }

    private sealed class IsNotNullConverter : System.Windows.Data.IValueConverter
    {
        public object Convert(object? value, Type targetType, object? parameter, System.Globalization.CultureInfo culture) => value is not null;
        public object ConvertBack(object? value, Type targetType, object? parameter, System.Globalization.CultureInfo culture) => throw new NotSupportedException();
    }

    /// <summary>Every list of effects in every object - for removing a deleted custom stat from them all.</summary>
    private IEnumerable<List<MagicEffect>> AllEffectLists()
    {
        foreach (var o in _db.Objects)
        {
            yield return o.Food.Effects;
            yield return o.Potion.Effects;
            yield return o.Useable.Effects;
            foreach (var spell in o.Spellbook.Spells) yield return spell.Effects;
        }
    }

    /// <summary>The custom effect's own window: its name and its event commands (no conditions). True if kept.</summary>
    private bool EditCustomEffect(CustomEffect custom, bool isNew = false)
    {
        var window = new CustomEffectWindow(custom, _resources, _variables, _books, _db, _containers, _sprites, isNew) { Owner = this };
        return window.ShowDialog() == true;
    }

    /// <summary>A drop-down of the Tool objects: the kind of tool needed (any tool of that kind will do).</summary>
    private FrameworkElement ToolKindPicker(string label, Func<string> get, Action<string> set, string none)
    {
        var tools = _db.Objects.Where(o => o.TypeChosen && o.Type == ObjectType.Tool && o.Tool.ToolKind.Trim().Length > 0).ToList();
        var choices = new List<object> { new WorldObject { Id = -1, Name = none } };
        choices.AddRange(tools.Select(t => new WorldObject { Id = t.Id, Name = $"{t.Name}  (any {t.Tool.ToolKind.Trim()})", Tool = t.Tool }));
        string current = get().Trim();
        var combo = new ComboBox { Width = 230, ItemsSource = choices, DisplayMemberPath = "Name" };
        combo.SelectedItem = current.Length == 0 ? choices[0]
            : choices.OfType<WorldObject>().FirstOrDefault(o => o.Id >= 0 && string.Equals(o.Tool.ToolKind.Trim(), current, StringComparison.OrdinalIgnoreCase)) ?? choices[0];
        if (current.Length > 0 && combo.SelectedItem == choices[0])
        {
            // A kind no Tool object has (yet): kept, and shown.
            var orphan = new WorldObject { Id = -2, Name = $"(a {current} - no Tool object of that kind yet)", Tool = new ToolSettings { ToolKind = current } };
            choices.Add(orphan);
            combo.ItemsSource = null;
            combo.ItemsSource = choices;
            combo.SelectedItem = orphan;
        }
        combo.SelectionChanged += (_, _) => set(combo.SelectedItem is WorldObject { Id: not -1 } tool ? tool.Tool.ToolKind.Trim() : string.Empty);
        return Labeled(label, combo);
    }

    /// <summary>A keychain's look: a sprite from the Sprite Editor's Keychain group (frames 1-5 = 0, 1, 2, 3, 4+ keys), with its guide.</summary>
    private void BuildKeychainLook(WorldObject obj)
    {
        var body = Group("Look");
        body.Children.Add(SpritePicker("Sprite (from the Keychain group)", () => (obj.SpriteGroup, obj.SpriteName), (g, n) => { obj.SpriteGroup = g; obj.SpriteName = n; }, onlyGroup: SpriteDatabase.KeychainGroupName));
        var guide = new Button { Content = "How keychain sprites work...", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(8, 1, 8, 1) };
        guide.Click += (_, _) => new FrameStatesGuideWindow(null, FrameStatesGuideWindow.Keychain) { Owner = this }.ShowDialog();
        body.Children.Add(guide);
    }

    private static TextBox InlineNumber(Func<int> get, Action<int> set)
    {
        var box = new TextBox { Width = 44, Text = get().ToString(), VerticalAlignment = VerticalAlignment.Center };
        void Commit() { if (int.TryParse(box.Text.Trim(), out int v)) set(Math.Max(0, v)); box.Text = get().ToString(); }
        box.LostFocus += (_, _) => Commit();
        box.KeyDown += (_, e) => { if (e.Key == System.Windows.Input.Key.Enter) Commit(); };
        return box;
    }
}
