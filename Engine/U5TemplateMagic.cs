namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Ultima 5 template's magic (ultima5.txt items 26-27 - the user: the Ingredient objects and the Spell Editor we have, as a
/// template filled with Ultima 5's spells and reagents, yours to change or delete; not limited to 8 circles). A new Ultima 5
/// project gets the eight reagents as Reagent objects, a Spellbook object "Spells (Ultima 5)" with Ultima 5's 48 spells (their
/// circles, words of power and reagents - the Ultima Codex's list), and the spell system "Ultima 5 - spellbook and words of power"
/// (Tools > Spell Editor), in use. A spell costs its circle in mana. Spells whose effect is the game's own story (Wind Change,
/// Peer, Gate Travel...) have no effect yet: give them one in the Object Editor - an effect "Common Event" runs your commands.
/// </summary>
public static class U5TemplateMagic
{
    public const string BookName = "Spells (Ultima 5)", SystemName = "Ultima 5 - spellbook and words of power";

    private static readonly string[] ReagentNames = { "Sulfurous Ash", "Ginseng", "Garlic", "Spider Silk", "Blood Moss", "Black Pearl", "Nightshade", "Mandrake Root" };

    private static MagicEffect E(MagicEffectKind kind, int min = 1, int max = 1, double seconds = 60) => new() { Kind = kind, Min = min, Max = max, Seconds = seconds };

    // circle, words, name, reagents (initials: A ash, G ginseng, R garlic, S silk, B blood moss, P pearl, N nightshade, M mandrake), targeted, reach, effects
    private static readonly (int Circle, string Words, string Name, string Reagents, bool Target, int Reach, MagicEffect[] Effects)[] Spells =
    {
        (1, "An Nox", "Cure", "GR", true, 0, new[] { E(MagicEffectKind.CurePoison) }),
        (1, "An Ylem", "Vanish", "RB", true, 0, Array.Empty<MagicEffect>()),
        (1, "An Zu", "Awaken", "GR", true, 0, new[] { E(MagicEffectKind.Awaken) }),
        (1, "Grav Por", "Magic Missile", "AP", true, 0, new[] { E(MagicEffectKind.Damage, 3, 10) }),
        (1, "In Lor", "Light", "A", false, 0, new[] { E(MagicEffectKind.Light, 60, 90) }),
        (1, "Mani", "Heal", "GS", true, 0, new[] { E(MagicEffectKind.Heal, 8, 16) }),
        (2, "An Sanct", "Open", "AB", true, 0, new[] { E(MagicEffectKind.MagicUnlock) }),
        (2, "An Xen Corp", "Repel Undead", "RA", false, 4, new[] { E(MagicEffectKind.Fear, 1, 1, 30) }),
        (2, "In Wis", "Locate", "N", false, 0, new[] { E(MagicEffectKind.Locate) }),
        (2, "In Xen Mani", "Create Food", "GRM", false, 0, Array.Empty<MagicEffect>()),
        (2, "Kal Xen", "Conjure", "SM", false, 0, Array.Empty<MagicEffect>()),
        (2, "Rel Hur", "Wind Change", "AB", false, 0, Array.Empty<MagicEffect>()),
        (3, "In Flam Grav", "Fire Field", "SPA", true, 0, Array.Empty<MagicEffect>()),
        (3, "In Nox Grav", "Poison Field", "SPN", true, 0, Array.Empty<MagicEffect>()),
        (3, "In Por", "Blink", "SB", true, 0, new[] { E(MagicEffectKind.Teleport) }),
        (3, "In Zu Grav", "Sleep Field", "SPG", true, 0, Array.Empty<MagicEffect>()),
        (3, "Vas Flam", "Fireball", "AP", true, 0, new[] { E(MagicEffectKind.Damage, 8, 20) }),
        (3, "Vas Lor", "Great Light", "AM", false, 0, new[] { E(MagicEffectKind.Light, 180, 240) }),
        (4, "An Grav", "Dispel Field", "AP", true, 1, new[] { E(MagicEffectKind.DestroyField) }),
        (4, "Des Por", "Descend", "SB", false, 0, Array.Empty<MagicEffect>()),
        (4, "In Sanct", "Protection", "AGR", false, 0, new[] { E(MagicEffectKind.Protection) }),
        (4, "In Sanct Grav", "Energy Field", "SPM", true, 0, Array.Empty<MagicEffect>()),
        (4, "Uus Por", "Ascend", "SB", false, 0, Array.Empty<MagicEffect>()),
        (4, "Wis Quas", "Reveal", "SN", false, 5, new[] { E(MagicEffectKind.RevealInvisible) }),
        (5, "An Ex Por", "Magic Lock", "ARB", true, 0, new[] { E(MagicEffectKind.MagicLock) }),
        (5, "In Bet Xen", "Swarm", "ASB", false, 0, Array.Empty<MagicEffect>()),
        (5, "In Ex Por", "Unlock Magic", "AB", true, 0, new[] { E(MagicEffectKind.MagicUnlock) }),
        (5, "In Zu", "Sleep", "GSN", false, 4, new[] { E(MagicEffectKind.Sleep) }),
        (5, "Rel Tym", "Quickness", "ABM", false, 0, Array.Empty<MagicEffect>()),
        (5, "Vas Mani", "Great Heal", "GSM", true, 0, new[] { E(MagicEffectKind.Heal, 25, 50) }),
        (6, "An Xen Ex", "Charm", "SPN", true, 0, new[] { E(MagicEffectKind.Charm) }),
        (6, "In An", "Negate Magic", "ARM", false, 0, Array.Empty<MagicEffect>()),
        (6, "In Vas Por Ylem", "Tremor", "ABM", false, 5, new[] { E(MagicEffectKind.Tremor, 2, 4), E(MagicEffectKind.Damage, 5, 15) }),
        (6, "Quas An Wis", "Mass Charm", "MN", false, 4, new[] { E(MagicEffectKind.Charm) }),
        (6, "Rel Xen Bet", "Rel Xen Bet", "ASMN", true, 0, Array.Empty<MagicEffect>()),
        (6, "Wis An Ylem", "X-Ray", "AM", false, 0, Array.Empty<MagicEffect>()),
        (7, "In Nox Hur", "Poison Wind", "ABN", false, 4, new[] { E(MagicEffectKind.Poison) }),
        (7, "In Quas Corp", "Cause Fear", "RMN", false, 5, new[] { E(MagicEffectKind.Fear, 1, 1, 40) }),
        (7, "In Quas Wis", "Peer", "MN", false, 0, Array.Empty<MagicEffect>()),
        (7, "In Quas Xen", "Clone", "AGSBMN", true, 0, new[] { E(MagicEffectKind.Clone, 1, 1, 90) }),
        (7, "Sanct Lor", "Invisibility", "BMN", false, 0, new[] { E(MagicEffectKind.Invisibility) }),
        (7, "Xen Corp", "Kill", "PN", true, 0, new[] { E(MagicEffectKind.Damage, 40, 80) }),
        (8, "An Tym", "Time Stop", "RBM", false, 0, new[] { E(MagicEffectKind.TimeStop, 1, 1, 15) }),
        (8, "In Flam Hur", "Flame Wind", "ABM", false, 4, new[] { E(MagicEffectKind.Damage, 20, 40) }),
        (8, "In Mani Corp", "Resurrect", "AGRSBM", true, 0, new[] { E(MagicEffectKind.Resurrect) }),
        (8, "In Vas Grav Corp", "In Vas Grav Corp", "AMN", false, 5, new[] { E(MagicEffectKind.Damage, 30, 50) }),
        (8, "Kal Xen Corp", "Summon", "RSBM", false, 0, Array.Empty<MagicEffect>()),
        (8, "Vas Rel Por", "Gate Travel", "APM", false, 0, Array.Empty<MagicEffect>()),
    };

    public static void Apply(SystemSettings settings, ObjectDatabase objects)
    {
        int NextObjectId() => objects.Objects.Count == 0 ? 1 : objects.Objects.Max(o => o.Id) + 1;
        var reagentIds = new Dictionary<char, int>();
        foreach (var (name, letter) in ReagentNames.Zip("AGRSBPNM"))
        {
            var reagent = objects.Objects.FirstOrDefault(o => o.Name == name && o.Type == ObjectType.Reagent);
            if (reagent is null)
            {
                reagent = new WorldObject { Id = NextObjectId(), Name = name, Type = ObjectType.Reagent, Description = "A reagent (Ultima 5 template)." };
                objects.Objects.Add(reagent);
            }
            reagentIds[letter] = reagent.Id;
        }
        if (objects.Objects.All(o => o.Name != BookName))
        {
            var book = new WorldObject { Id = NextObjectId(), Name = BookName, Type = ObjectType.Spellbook, Description = "Ultima 5's 48 spells (template)." };
            book.Spellbook.StartsWithAllSpells = true;
            foreach (var s in Spells)
            {
                var spell = new SpellDefinition
                {
                    Name = s.Name, Circle = s.Circle, ManaCost = -1, Words = s.Words, NeedsTarget = s.Target, RadiusTiles = s.Reach,
                    Affects = s.Reach > 0 && s.Effects.Any(e => e.Kind is MagicEffectKind.Damage or MagicEffectKind.Poison or MagicEffectKind.Sleep or MagicEffectKind.Fear or MagicEffectKind.Charm) ? SpellAffects.Foes : SpellAffects.Everyone,
                    Effects = s.Effects.ToList()
                };
                foreach (char r in s.Reagents) spell.Reagents.Add(new RecipeInput { ObjectId = reagentIds[r], Quantity = 1 });
                book.Spellbook.Spells.Add(spell);
            }
            objects.Objects.Add(book);
        }
        // The frigate's cannons (Fire, F): a Cannon Ball (a Projectile object) and the Common Event that fires it.
        var ball = objects.Objects.FirstOrDefault(o => o.Name == "Cannon Ball" && o.Type == ObjectType.Projectile);
        if (ball is null)
        {
            ball = new WorldObject { Id = NextObjectId(), Name = "Cannon Ball", Type = ObjectType.Projectile, Description = "A frigate's shot (Ultima 5 template)." };
            ball.Projectile.DamageMin = 8; ball.Projectile.DamageMax = 24; ball.Projectile.RangeTiles = 8; ball.Projectile.SpeedTiles = 16;
            objects.Objects.Add(ball);
        }
        if (settings.CommonEvents.All(c => c.Name != "Ultima 5: Fire"))
        {
            int next = settings.CommonEvents.Count == 0 ? 1 : settings.CommonEvents.Max(c => c.Id) + 1;
            EventCommand Cmd(EventCommandType t, int indent, params (string K, string V)[] p) { var c = new EventCommand { Type = t, IndentLevel = indent }; foreach (var (k, v) in p) c.Parameters[k] = v; return c; }
            var ok = Cmd(EventCommandType.AdvancedIf, 0);
            GameConditions.ToCommand(ok, new GameCondition { Kind = GameConditionKind.LastCommandSucceeded });
            var fire = new List<EventCommand>
            {
                Cmd(EventCommandType.U6AskDirection, 0, ("Prompt", "Fire-"), ("XVariable", "TargetX"), ("YVariable", "TargetY"), ("DirVariable", "TargetDir"), ("ThingVariable", ""), ("NeedThing", "False")),
                ok,
                Cmd(EventCommandType.U6FireMissile, 1, ("Category", nameof(ReferencedItemCategory.Object)), ("ItemId", ball.Id.ToString()), ("Who", "Player"), ("X", "TargetX"), ("Y", "TargetY")),
                Cmd(EventCommandType.U6SayText, 1, ("Text", "Boom!")),
                Cmd(EventCommandType.EndBranch, 0),
            };
            settings.CommonEvents.Add(new CommonEventDefinition { Id = next, Name = "Ultima 5: Fire", Commands = fire });
            settings.Ultima6.U5CommandKeys.Add(new U5CommandKey { Key = "F", Name = "Fire", CommonEventId = next });
        }
        var spells = settings.Ultima6.SpellSystems;
        if (spells.Systems.All(x => x.Name != SystemName))
        {
            int id = spells.Systems.Count == 0 ? 1 : spells.Systems.Max(x => x.Id) + 1;
            spells.Systems.Add(new SpellSystem { Id = id, Name = SystemName, Style = SpellCastStyle.SpellbookWords });
            spells.ActiveId = id;
        }
    }
}
