namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Ultima 5 template's character creation (ultima5.txt item 21, Q19 - the user: "NO FIXED. This is an editor. scene commands
/// and hud editor nothing is fixed"): a title made in the HUD Editor (System Settings > Title Screen > HUD: "Ultima 5: Title") whose
/// Create New Character button runs the Common Event "Ultima 5: The Gypsy" - Begin Scene, Scene Text, Scene Type Text (the name),
/// Scene Choice (male or female, then the gypsy's questions), Change Stat by the answers, End Scene - then starts the game. Every
/// piece is the maker's: words, pictures, questions, stats - change them, add more, or delete it all and make another.
/// The questions are our own words, not Ultima's.
/// </summary>
public static class U5TemplateCreation
{
    private static EventCommand C(EventCommandType type, int indent, params (string Key, string Value)[] p)
    {
        var c = new EventCommand { Type = type, IndentLevel = indent };
        foreach (var (k, v) in p) c.Parameters[k] = v;
        return c;
    }

    private static EventCommand IfAnswer(string variable, int answer, int indent)
    {
        var c = C(EventCommandType.AdvancedIf, indent);
        GameConditions.ToCommand(c, new GameCondition { Kind = GameConditionKind.Variable, VariableName = variable, Comparison = ConditionComparisonOperator.Equal, Value = answer.ToString() });
        return c;
    }

    // The new project's stats (StatDatabase.CreateDefault): STR 1, DEX 2, INT 3.
    private static EventCommand Raise(string statId, int by, int indent) =>
        C(EventCommandType.ChangeStat, indent, ("Who", "Player"), ("StatId", statId), ("Operation", "Add"), ("Value", by.ToString()));

    public static void Apply(SystemSettings settings, Func<int> nextCommonId)
    {
        var gypsy = new List<EventCommand>
        {
            C(EventCommandType.U6SceneBegin, 0, ("Area", "The whole screen"), ("Colour", "#000000")),
            C(EventCommandType.U6SceneText, 0, ("Text", "A painted wagon stands by the road. Inside, an old woman lays a deck of cards upon the table and beckons thee to sit."), ("Where", "On the scene"), ("X", "16"), ("Y", "16"), ("Width", "288"), ("Name", "Words")),
            C(EventCommandType.U6SceneTypeText, 0, ("Prompt", "\"What name dost thou bear?\" "), ("Letters", "12"), ("Start", "\"\""), ("X", "16"), ("Y", "80"), ("Variable", "HeroName")),
            C(EventCommandType.ChangeName, 0, ("Who", "Player"), ("Value", "HeroName"), ("ValueMode", "Formula")),
            C(EventCommandType.U6SceneRemove, 0, ("Name", "")),
            C(EventCommandType.U6SceneChoice, 0, ("Question", "\"And art thou a man or a woman?\""), ("Choices", "Man\nWoman"), ("X", "16"), ("Y", "40"), ("Variable", "Gender")),
            C(EventCommandType.U6SetGender, 0, ("Who", "Player"), ("Gender", "By the variable (1 male, 2 female)"), ("Variable", "Gender")),
        };
        // Three cards, three questions: each answer makes the hero stronger, quicker or wiser.
        foreach (var (question, a, b, statA, statB) in new[]
        {
            ("The first card: a merchant drops his purse and does not see it. Dost thou\n(A) run after him with it, or\n(B) watch the road for thieves while he searches?", "A - run after him", "B - watch the road", "2", "1"),
            ("The second card: a bridge has fallen and travellers wait. Dost thou\n(A) study how it was built, or\n(B) carry the stones to mend it?", "A - study it", "B - carry the stones", "3", "1"),
            ("The third card: a wolf circles a shepherd's flock at night. Dost thou\n(A) lead the sheep away quietly, or\n(B) think of a trap for the wolf?", "A - lead them away", "B - set a trap", "2", "3"),
        })
        {
            gypsy.Add(C(EventCommandType.U6SceneRemove, 0, ("Name", "")));
            gypsy.Add(C(EventCommandType.U6SceneChoice, 0, ("Question", question), ("Choices", a + "\n" + b), ("X", "16"), ("Y", "24"), ("Variable", "Answer")));
            gypsy.Add(IfAnswer("Answer", 1, 0));
            gypsy.Add(Raise(statA, 2, 1));
            gypsy.Add(C(EventCommandType.Else, 0));
            gypsy.Add(Raise(statB, 2, 1));
            gypsy.Add(C(EventCommandType.EndBranch, 0));
        }
        gypsy.Add(C(EventCommandType.U6SceneRemove, 0, ("Name", "")));
        gypsy.Add(C(EventCommandType.U6SceneWaitKey, 0, ("Prompt", "The gypsy gathers her cards. \"Go, {HeroName}. Thy road begins.\""), ("Where", "On the scene"), ("X", "16"), ("Y", "80")));
        gypsy.Add(C(EventCommandType.U6SceneEnd, 0));
        int gypsyId = nextCommonId();
        settings.CommonEvents.Add(new CommonEventDefinition { Id = gypsyId, Name = "Ultima 5: The Gypsy (character creation)", Commands = gypsy });

        // The title, made in the HUD Editor (HUD Editor > the HUD list: "Ultima 5: Title"): a name, three buttons - the keys pick one,
        // Enter presses it (no mouse in Ultima 5). Give the buttons pictures, add an animated picture, move them: it is a HUD.
        const string titleName = "Ultima 5: Title";
        if (settings.Ultima6.OtherHuds.Any(h => h.Name == titleName)) return;
        var title = new HudDesign { Name = titleName, Width = 320, Height = 200 };
        int id = 1;
        title.Pieces.Add(new HudPiece { Id = id++, Kind = HudPieceKind.Label, Name = "Game Name", X = 96, Y = 48, Width = 160, Height = 16, Text = "MY ULTIMA 5 GAME" });
        void Button(string name, int y, params EventCommand[] commands)
        {
            var piece = new HudPiece { Id = id++, Kind = HudPieceKind.CustomButton, Name = name, X = 112, Y = y, Width = 120, Height = 10 };
            piece.EventPages.Add(new BookEventPage
            {
                Conditions = new BookEventConditions { TriggerConditionBased = BookTriggerConditionBased.Always, CycleCondition = CycleConditionType.Once },
                Commands = commands.ToList()
            });
            title.Pieces.Add(piece);
        }
        Button("Journey Onward", 110, C(EventCommandType.U6TitleAction, 0, ("Action", "Journey Onward (the saved game)")));
        Button("Create New Character", 124, C(EventCommandType.CallCommonEvent, 0, ("CommonEventId", gypsyId.ToString()), ("Args", "")),
            C(EventCommandType.U6TitleAction, 0, ("Action", "Start the game")));
        Button("Acknowledgments", 138, C(EventCommandType.U6TitleAction, 0, ("Action", "Acknowledgments")));
        settings.Ultima6.OtherHuds.Add(title);
        if (settings.Ultima6.TitleHud.Trim().Length == 0) settings.Ultima6.TitleHud = titleName;
    }
}
