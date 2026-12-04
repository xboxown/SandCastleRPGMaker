using System.Text.Json;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// Tools > Restore Template (the user, 2026-12-03): the templates a mode's new project starts with - Ultima 5's commands, its title
/// and creation, leveling, magic; Ultima 6's leveling and spell systems - can be brought back into any project of that mode, piece
/// by piece. The rules (agreed with the user): only what is missing is added - a piece you have (matched by its name) is never
/// touched, even changed; your keys, party size and the systems in use stay yours; a piece is put back to the template's own only
/// when you ask for that one (Reset). Each template is built whole in an empty scratch project, and the pieces picked are copied
/// over with their links (Common Events, objects) rewired to the project's own.
/// </summary>
public static class ProjectTemplates
{
    /// <summary>One thing a template has: a Common Event (and its key), an object, a HUD, a leveling or spell system, a wall slot.</summary>
    public sealed class Piece
    {
        public string Name { get; init; } = "";
        public string What { get; init; } = "";
        public Func<Project, bool> Have { get; init; } = _ => false;
        public Action<Copier> Restore { get; init; } = _ => { };
        /// <summary>Put back to the template's own (null: can't - delete it and restore it).</summary>
        public Action<Copier>? Reset { get; init; }
    }

    public sealed class Template
    {
        public string Name { get; init; } = "";
        public string Description { get; init; } = "";
        public List<Piece> Pieces { get; init; } = new();
    }

    /// <summary>A project's parts a template goes into.</summary>
    public sealed record Project(SystemSettings Settings, ObjectDatabase Objects);

    /// <summary>The templates of a project's mode (Ultima 7 and 8 have none yet).</summary>
    public static List<Template> For(string style)
    {
        if (style == GameStyle.Ultima5) return Ultima5();
        if (style == GameStyle.Ultima6) return Ultima6();
        return new();
    }

    // ---------------- copying ----------------

    private static T Clone<T>(T value) => JsonSerializer.Deserialize<T>(JsonSerializer.Serialize(value))!;

    /// <summary>Copies template pieces from the scratch project into the real one, links rewired; a piece it needs comes too.</summary>
    public sealed class Copier
    {
        public Project Target { get; }
        public Project Scratch { get; }
        public List<string> Added { get; } = new();
        public Copier(Project target, Project scratch) { Target = target; Scratch = scratch; }

        private int NextCommonId() => Target.Settings.CommonEvents.Count == 0 ? 1 : Target.Settings.CommonEvents.Max(c => c.Id) + 1;
        private int NextObjectId() => Target.Objects.Objects.Count == 0 ? 1 : Target.Objects.Objects.Max(o => o.Id) + 1;

        /// <summary>The project's Common Event for the scratch one (by name) - added if missing.</summary>
        public int CommonId(int scratchId)
        {
            var from = Scratch.Settings.CommonEvents.FirstOrDefault(c => c.Id == scratchId);
            if (from is null) return scratchId;
            if (Target.Settings.CommonEvents.FirstOrDefault(c => c.Name == from.Name) is { } have) return have.Id;
            var copy = Clone(from);
            copy.Id = NextCommonId();
            Target.Settings.CommonEvents.Add(copy); // added first: a link back to itself finds it
            Rewire(copy.Commands);
            Added.Add("Common Event \"" + copy.Name + "\"");
            return copy.Id;
        }

        /// <summary>The project's object for the scratch one (by name and type) - added if missing.</summary>
        public int ObjectId(int scratchId)
        {
            var from = Scratch.Objects.Objects.FirstOrDefault(o => o.Id == scratchId);
            if (from is null) return scratchId;
            if (Target.Objects.Objects.FirstOrDefault(o => o.Name == from.Name && o.Type == from.Type) is { } have) return have.Id;
            var copy = Clone(from);
            copy.Id = NextObjectId();
            Target.Objects.Objects.Add(copy);
            RewireObject(copy);
            Added.Add("Object \"" + copy.Name + "\"");
            return copy.Id;
        }

        public void Rewire(List<EventCommand> commands)
        {
            foreach (var c in commands)
            {
                if (c.Type == EventCommandType.CallCommonEvent && int.TryParse(c.Get("CommonEventId"), out int ce)) c.Parameters["CommonEventId"] = CommonId(ce).ToString();
                if (c.Type == EventCommandType.U6FireMissile && c.Get("Category") == nameof(ReferencedItemCategory.Object) && int.TryParse(c.Get("ItemId"), out int obj)) c.Parameters["ItemId"] = ObjectId(obj).ToString();
            }
        }

        public void RewireObject(WorldObject obj)
        {
            foreach (var spell in obj.Spellbook.Spells)
            {
                foreach (var r in spell.Reagents) r.ObjectId = ObjectId(r.ObjectId);
                spell.ReagentObjectIds = spell.ReagentObjectIds.Select(ObjectId).ToList();
            }
        }

        /// <summary>A Common Event's commands put back to the template's (its id, name and key kept).</summary>
        public void ResetCommon(string name)
        {
            var from = Scratch.Settings.CommonEvents.First(c => c.Name == name);
            if (Target.Settings.CommonEvents.FirstOrDefault(c => c.Name == name) is not { } have) { CommonId(from.Id); return; }
            have.Commands = Clone(from.Commands);
            have.Parameters = new List<string>(from.Parameters);
            Rewire(have.Commands);
        }

        /// <summary>An object put back to the template's (its id and its look kept: the sprite you gave it).</summary>
        public void ResetObject(string name, ObjectType type)
        {
            var from = Scratch.Objects.Objects.First(o => o.Name == name && o.Type == type);
            int at = Target.Objects.Objects.FindIndex(o => o.Name == name && o.Type == type);
            if (at < 0) { ObjectId(from.Id); return; }
            var have = Target.Objects.Objects[at];
            var copy = Clone(from);
            copy.Id = have.Id;
            copy.SpriteGroup = have.SpriteGroup;
            copy.SpriteName = have.SpriteName;
            copy.IconPath = have.IconPath;
            RewireObject(copy);
            Target.Objects.Objects[at] = copy;
        }
    }

    private static Piece CommonPiece(string name, string? key = null) => new()
    {
        Name = name + (key is null ? "" : $"  (key {key})"), What = "Common Event",
        Have = p => p.Settings.CommonEvents.Any(c => c.Name == name),
        Restore = c =>
        {
            int id = c.CommonId(c.Scratch.Settings.CommonEvents.First(x => x.Name == name).Id);
            // Its key, if the key is free and it has none (a key you gave something else stays yours).
            if (key is not null && c.Target.Settings.Ultima6.U5CommandKeys.All(k => !string.Equals(k.Key.Trim(), key, StringComparison.OrdinalIgnoreCase) && k.CommonEventId != id))
            {
                var scratchKey = c.Scratch.Settings.Ultima6.U5CommandKeys.First(k => k.Key == key);
                c.Target.Settings.Ultima6.U5CommandKeys.Add(new U5CommandKey { Key = key, Name = scratchKey.Name, CommonEventId = id });
            }
        },
        Reset = c => c.ResetCommon(name)
    };

    private static Piece ObjectPiece(string name, ObjectType type) => new()
    {
        Name = name, What = "Object (" + type + ")",
        Have = p => p.Objects.Objects.Any(o => o.Name == name && o.Type == type),
        Restore = c => c.ObjectId(c.Scratch.Objects.Objects.First(o => o.Name == name && o.Type == type).Id),
        Reset = c => c.ResetObject(name, type)
    };

    private static Piece LevelSystemPiece(string name) => new()
    {
        Name = name, What = "Leveling system (Leveling Editor)",
        Have = p => p.Settings.Ultima6.LevelSystems.Any(s => s.Name == name),
        Restore = c => { c.Target.Settings.Ultima6.LevelSystems.Add(Clone(c.Scratch.Settings.Ultima6.LevelSystems.First(s => s.Name == name))); c.Added.Add("Leveling system \"" + name + "\""); },
        Reset = c =>
        {
            var list = c.Target.Settings.Ultima6.LevelSystems;
            int at = list.FindIndex(s => s.Name == name);
            var fresh = Clone(c.Scratch.Settings.Ultima6.LevelSystems.First(s => s.Name == name));
            if (at < 0) list.Add(fresh); else list[at] = fresh;
        }
    };

    private static Piece SpellSystemPiece(string name) => new()
    {
        Name = name, What = "Spell system (Spell Editor)",
        Have = p => p.Settings.Ultima6.SpellSystems.Systems.Any(s => s.Name == name),
        Restore = c =>
        {
            var systems = c.Target.Settings.Ultima6.SpellSystems.Systems;
            var copy = Clone(c.Scratch.Settings.Ultima6.SpellSystems.Systems.First(s => s.Name == name));
            copy.Id = systems.Count == 0 ? 1 : systems.Max(s => s.Id) + 1;
            copy.FetishObjectIds = copy.FetishObjectIds.Select(c.ObjectId).ToList();
            foreach (var r in copy.Recipes) if (r.IngredientObjectId >= 0) r.IngredientObjectId = c.ObjectId(r.IngredientObjectId);
            systems.Add(copy); // not made the one in use: that choice is yours (Spell Editor > Use)
            c.Added.Add("Spell system \"" + name + "\"");
        },
        Reset = c =>
        {
            var systems = c.Target.Settings.Ultima6.SpellSystems.Systems;
            int at = systems.FindIndex(s => s.Name == name);
            var fresh = Clone(c.Scratch.Settings.Ultima6.SpellSystems.Systems.First(s => s.Name == name));
            if (at < 0) return;
            fresh.Id = systems[at].Id;
            fresh.FetishObjectIds = fresh.FetishObjectIds.Select(c.ObjectId).ToList();
            foreach (var r in fresh.Recipes) if (r.IngredientObjectId >= 0) r.IngredientObjectId = c.ObjectId(r.IngredientObjectId);
            systems[at] = fresh;
        }
    };

    private static Piece HudPiece(string name) => new()
    {
        Name = name, What = "HUD (HUD Editor)",
        Have = p => p.Settings.Ultima6.OtherHuds.Any(h => h.Name == name) || p.Settings.Ultima6.Hud.Name == name,
        Restore = c =>
        {
            var copy = Clone(c.Scratch.Settings.Ultima6.OtherHuds.First(h => h.Name == name));
            foreach (var piece in copy.Pieces) foreach (var page in piece.EventPages) c.Rewire(page.Commands);
            c.Target.Settings.Ultima6.OtherHuds.Add(copy);
            if (c.Target.Settings.Ultima6.TitleHud.Trim().Length == 0 && name.EndsWith("Title")) c.Target.Settings.Ultima6.TitleHud = name; // no title chosen yet: this one
            c.Added.Add("HUD \"" + name + "\"");
        },
        Reset = c =>
        {
            var huds = c.Target.Settings.Ultima6.OtherHuds;
            int at = huds.FindIndex(h => h.Name == name);
            if (at < 0) return;
            var fresh = Clone(c.Scratch.Settings.Ultima6.OtherHuds.First(h => h.Name == name));
            foreach (var piece in fresh.Pieces) foreach (var page in piece.EventPages) c.Rewire(page.Commands);
            huds[at] = fresh;
        }
    };

    private static Piece WallSlotPiece(int slot, string name) => new()
    {
        Name = $"Slot {slot}: {name}", What = "Dungeon wall slot (Mode > Dungeon Walls)",
        Have = p => p.Settings.Ultima6.DungeonWallSlots.Any(s => s.Slot == slot),
        Restore = c => { c.Target.Settings.Ultima6.DungeonWallSlots.Add(Clone(c.Scratch.Settings.Ultima6.DungeonWallSlots.First(s => s.Slot == slot))); c.Added.Add($"Wall slot {slot}"); },
        Reset = c =>
        {
            var slots = c.Target.Settings.Ultima6.DungeonWallSlots;
            slots.RemoveAll(s => s.Slot == slot);
            slots.Add(Clone(c.Scratch.Settings.Ultima6.DungeonWallSlots.First(s => s.Slot == slot)));
        }
    };

    // ---------------- the modes' templates ----------------

    /// <summary>A whole Ultima 5 template, as a new project gets it, in an empty scratch project.</summary>
    public static Project Ultima5Scratch()
    {
        var s = new SystemSettings();
        s.CommonEvents.Clear();
        var o = new ObjectDatabase();
        U5Template.Apply(s);
        U5TemplateMagic.Apply(s, o);
        return new Project(s, o);
    }

    private static List<Template> Ultima5() => new()
    {
        new Template
        {
            Name = "Ultima 5: the command keys", Description = "Ultima 5's commands as Common Events on Command Keys (System Settings > Ultima 5 Command Keys) - each made of event commands.",
            Pieces = U5Template.KeyNames.Select(k => CommonPiece("Ultima 5: " + k.Name, k.Key))
                .Append(CommonPiece("Ultima 5: Fire", "F")).ToList()
        },
        new Template
        {
            Name = "Ultima 5: the title and character creation", Description = "A title made in the HUD Editor and the gypsy's questions (Scene commands).",
            Pieces = { CommonPiece("Ultima 5: The Gypsy (character creation)"), HudPiece("Ultima 5: Title") }
        },
        new Template
        {
            Name = "Ultima 5: leveling and shrines", Description = "The Leveling Editor's Ultima 5 system and the shrines' Common Event.",
            Pieces = { LevelSystemPiece(U5TemplateLevels.SystemName), CommonPiece("Ultima 5: Shrine") }
        },
        new Template
        {
            Name = "Ultima 5: magic", Description = "The eight reagents, the spellbook of 48 spells, the spell system.",
            Pieces = new[] { "Sulfurous Ash", "Ginseng", "Garlic", "Spider Silk", "Blood Moss", "Black Pearl", "Nightshade", "Mandrake Root" }.Select(r => ObjectPiece(r, ObjectType.Reagent))
                .Append(ObjectPiece(U5TemplateMagic.BookName, ObjectType.Spellbook)).Append(SpellSystemPiece(U5TemplateMagic.SystemName)).Append(ObjectPiece("Cannon Ball", ObjectType.Projectile)).ToList()
        },
        new Template
        {
            Name = "Ultima 5: 3D dungeon wall slots", Description = "The first wall slots of the 3D dungeons: flat colours.",
            Pieces = { WallSlotPiece(1, "Wall"), WallSlotPiece(2, "Secret passage"), WallSlotPiece(3, "Locked door"), WallSlotPiece(4, "False door") }
        },
    };

    /// <summary>The Ultima 6 templates (Ultima 6 and its Apple IIgs mode), in an empty scratch project.</summary>
    public static Project Ultima6Scratch()
    {
        var s = new SystemSettings();
        var o = new ObjectDatabase();
        s.Ultima6.LevelSystems = U6LevelSystem.Templates();
        s.Ultima6.SpellSystems.Systems.Add(SpellSystemSettings.UltimaSixTemplate(1));
        var savage = SpellSystemSettings.SavageEmpireTemplate(2);
        var book = SpellSystemSettings.SavageEmpireBook(1);
        o.Objects.Add(book);
        foreach (var spell in book.Spellbook.Spells) savage.Recipes.Add(new SpellRecipe { SpellName = spell.Name });
        s.Ultima6.SpellSystems.Systems.Add(savage);
        return new Project(s, o);
    }

    private static List<Template> Ultima6() => new()
    {
        new Template
        {
            Name = "Ultima 6: leveling", Description = "The Leveling Editor's templates: Ultima 6's shrines, Savage Empire's and Martian Dreams' dreams.",
            Pieces = { LevelSystemPiece(U6LevelSystem.U6TemplateName), LevelSystemPiece(U6LevelSystem.DreamTemplateName) }
        },
        new Template
        {
            Name = "Ultima 6: spell systems", Description = "The Spell Editor's templates: Ultima 6's spellbook and words of power; The Savage Empire's fetish and ingredients (with its example spellbook).",
            Pieces = { SpellSystemPiece("Ultima 6 - spellbook and words of power"), ObjectPiece(SpellSystemSettings.SavageEmpireBookName, ObjectType.Spellbook), SpellSystemPiece("The Savage Empire - fetish and ingredients") }
        },
    };

    public static Project ScratchFor(string style) => style == GameStyle.Ultima5 ? Ultima5Scratch() : Ultima6Scratch();
}
