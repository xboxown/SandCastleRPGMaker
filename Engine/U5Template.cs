namespace SandcastleRpgMaker.Engine;

/// <summary>
/// What a new Ultima 5 project starts with (ultima5.txt C7 / C8 / D5, the user): Ultima 5's commands made of event commands - a
/// tutorial of what the commands can do - as Common Events on Command Keys: Search (S), Look (L), Get (G), Jimmy (J). Each asks
/// a direction (Ask For Direction, the thing there into Found), then acts on it. All yours to change, rename or delete. The
/// rest (Push, Klimb, Enter, Hole up, Yell, Ztats) depend on a game's own maps and HUD - recipes in CommandList.docx.
/// </summary>
public static class U5Template
{
    /// <summary>The template's command keys (Tools > Restore Template; Fire, F, comes with the magic template's Cannon Ball).</summary>
    public static readonly (string Key, string Name)[] KeyNames =
        { ("S", "Search"), ("L", "Look"), ("G", "Get"), ("Z", "Ztats"), ("E", "Enter"), ("K", "Klimb"), ("P", "Push"), ("Y", "Yell"), ("V", "View"), ("H", "Hole up"), ("J", "Jimmy") };

    public static void Apply(SystemSettings settings)
    {
        int next = settings.CommonEvents.Count == 0 ? 1 : settings.CommonEvents.Max(c => c.Id) + 1;
        void Add(string name, string key, List<EventCommand> commands)
        {
            var common = new CommonEventDefinition { Id = next++, Name = "Ultima 5: " + name, Commands = commands };
            settings.CommonEvents.Add(common);
            settings.Ultima6.U5CommandKeys.Add(new U5CommandKey { Key = key, Name = name, CommonEventId = common.Id });
        }
        static EventCommand C(EventCommandType type, int indent, params (string Key, string Value)[] p)
        {
            var c = new EventCommand { Type = type, IndentLevel = indent };
            foreach (var (k, v) in p) c.Parameters[k] = v;
            return c;
        }
        static EventCommand Ask(string prompt) => C(EventCommandType.U6AskDirection, 0, ("Prompt", prompt), ("XVariable", "TargetX"), ("YVariable", "TargetY"),
            ("DirVariable", "TargetDir"), ("ThingVariable", "Found"), ("NeedThing", "True"));
        static EventCommand IfDone()
        {
            var c = C(EventCommandType.AdvancedIf, 0);
            GameConditions.ToCommand(c, new GameCondition { Kind = GameConditionKind.LastCommandSucceeded });
            return c;
        }
        static EventCommand Say(string words) => C(EventCommandType.U6SayText, 1, ("Text", words)); // into the text area, the game going on (no Enter to press)
        static EventCommand Say0(string words) => C(EventCommandType.U6SayText, 0, ("Text", words));
        List<EventCommand> Push()
        {
            var list = new List<EventCommand>
            {
                Ask("Push-"), IfDone(),
                C(EventCommandType.GetGameData, 1, ("Variable", "PX"), ("Who", "Player"), ("What", "X (cell)")),
                C(EventCommandType.GetGameData, 1, ("Variable", "PY"), ("Who", "Player"), ("What", "Y (cell)")),
                C(EventCommandType.MoveObject, 1, ("Thing", "Var:Found"), ("FormulaX", "2 * TargetX - PX"), ("FormulaY", "2 * TargetY - PY"), ("OnlyIfFree", "True")),
            };
            var moved = C(EventCommandType.AdvancedIf, 1);
            GameConditions.ToCommand(moved, new GameCondition { Kind = GameConditionKind.LastCommandSucceeded });
            list.AddRange(new[] { moved, C(EventCommandType.U6SayText, 2, ("Text", "Pushed!")), C(EventCommandType.Else, 1), C(EventCommandType.U6SayText, 2, ("Text", "Won't budge!")), C(EventCommandType.EndBranch, 1),
                C(EventCommandType.Else, 0), Say("Nothing there."), C(EventCommandType.EndBranch, 0) });
            return list;
        }
        List<EventCommand> RunHere(string nothing)
        {
            var run = C(EventCommandType.U6RunEventHere, 0, ("Where", "The party's square"));
            var notRun = C(EventCommandType.AdvancedIf, 0);
            GameConditions.ToCommand(notRun, new GameCondition { Kind = GameConditionKind.LastCommandSucceeded, Not = true });
            return new() { run, notRun, Say(nothing), C(EventCommandType.EndBranch, 0) };
        }
        List<EventCommand> AskThen(string prompt, List<EventCommand> found, string nothing) =>
            new List<EventCommand> { Ask(prompt), IfDone() }.Concat(found).Concat(new[] { C(EventCommandType.Else, 0), Say(nothing), C(EventCommandType.EndBranch, 0) }).ToList();

        Add("Search", "S", AskThen("Search-", new() { C(EventCommandType.ThingInfo, 1, ("Value", "Found"), ("NameVariable", "FoundName")), Say("You find {FoundName}.") }, "Nothing."));
        Add("Look", "L", AskThen("Look-", new() { C(EventCommandType.ThingInfo, 1, ("Value", "Found"), ("NameVariable", "FoundName")), Say("Thou dost see {FoundName}.") }, "Nothing of note."));
        Add("Get", "G", AskThen("Get-", new() { C(EventCommandType.PickupItem, 1, ("Who", "Player"), ("Thing", "Var:Found")) }, "Nothing to get."));
        Add("Ztats", "Z", new() { C(EventCommandType.U6ShowHidePanel, 0, ("Piece", "Ztats"), ("Value", "Toggled")) }); // the Ultima 5 starter layout's Ztats panel (HUD Editor)
        settings.Ultima6.PartySize = 10;          // Ultima 5: a party of up to 10 (ultima5.txt Q15)
        // The 3D dungeons' first wall slots (Mode > Dungeon Walls): flat colours, as Ultima 5's - give them pictures when the art is made.
        if (settings.Ultima6.DungeonWallSlots.Count == 0)
        {
            settings.Ultima6.DungeonWallSlots.Add(new DungeonWallSlot { Slot = 1, Name = "Wall", Kind = DungeonObstruction.Blocked, Colour = "#808090" });
            settings.Ultima6.DungeonWallSlots.Add(new DungeonWallSlot { Slot = 2, Name = "Secret passage", Kind = DungeonObstruction.OpenSecret, Colour = "#808090" });
            settings.Ultima6.DungeonWallSlots.Add(new DungeonWallSlot { Slot = 3, Name = "Locked door", Kind = DungeonObstruction.Locked, Colour = "#8A5A20" });
            settings.Ultima6.DungeonWallSlots.Add(new DungeonWallSlot { Slot = 4, Name = "False door", Kind = DungeonObstruction.FalseDoor, Colour = "#8A5A20" });
        }
        Add("Enter", "E", RunHere("Enter what?"));   // the town's square: a page By Run Event Here with Change Map (ultima5.txt item 7)
        Add("Klimb", "K", RunHere("What?"));         // a ladder's square: a page By Run Event Here with Teleport (a floor up or down)
        Add("Push", "P", Push());
        Add("Yell", "Y", new()
        {
            C(EventCommandType.U6SceneTypeText, 0, ("Prompt", "Yell: "), ("Letters", "20"), ("Start", "\"\""), ("X", "8"), ("Y", "8"), ("Variable", "Yelled")),
            C(EventCommandType.Calculate, 0, ("Variable", "Yelled"), ("Formula", "upper(trim(Yelled))")),
            Say0("\"{Yelled}!\""), // events can check Yelled (a drawbridge's password)
        });
        Add("View", "V", new() { C(EventCommandType.U6ShowMapView, 0, ("MarkParty", "True")) }); // a gem: put Advanced If the party has a gem / Remove Item before it
        Add("Hole up", "H", new() { C(EventCommandType.U6DoVerb, 0, ("Verb", "Rest")) }); // camp: Rest's hours, the guard
        U5TemplateCreation.Apply(settings, () => next++);
        U5TemplateLevels.Apply(settings, () => next++); // leveling (Tools > Leveling Editor) and the shrines' Common Event // the title (a HUD) and the gypsy's character creation (Scene commands)
        Add("Jimmy", "J", AskThen("Jimmy-", new() { C(EventCommandType.PicklockDoor, 1, ("Who", "Player"), ("Thing", "Var:Found")) }, "Nothing to jimmy."));
    }
}
