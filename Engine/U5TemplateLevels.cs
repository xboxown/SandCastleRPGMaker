namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Ultima 5 template's leveling and shrines (ultima5.txt items 25 and 28 - the user: the Leveling Editor moved over from
/// Ultima 6, a template as Ultima 6's; shrines are objects with events, nothing hard-coded). A leveling system "Ultima 5 - levels
/// (template)" (Tools > Leveling Editor): the table (more than 100, 200 ... 6400 experience), 30 hit points a level, stats to 50;
/// a level earned is told, and taken at an audience with the king (Run Leveling Event "An audience with the king" - put it in
/// the king's conversation) or at a shrine. The Common Event "Ultima 5: Shrine" asks the mantra and, said right, runs the
/// shrine's leveling event: a shrine object's event is one Call Common Event with its virtue and mantra ("Valor", "RA").
/// </summary>
public static class U5TemplateLevels
{
    public const string SystemName = "Ultima 5 - levels (template)";

    private static EventCommand C(EventCommandType type, int indent, params (string Key, string Value)[] p)
    {
        var c = new EventCommand { Type = type, IndentLevel = indent };
        foreach (var (k, v) in p) c.Parameters[k] = v;
        return c;
    }

    private static EventCommand Say(string words, int indent = 0) => C(EventCommandType.U6SayText, indent, ("Text", words));

    private static EventCommand Rise(string str, string dex, string intel, string notReady) =>
        C(EventCommandType.U6RiseLevel, 0, ("Who", "Player"), ("Party", "True"), ("OnlyIfEarned", "True"), ("Str", str), ("Dex", dex), ("Int", intel), ("Hits", ""), ("Tell", "True"), ("NotReady", notReady));

    public static void Apply(SystemSettings settings, Func<int> nextCommonId)
    {
        var u6 = settings.Ultima6;
        if (!u6.LevelSystems.Any(s => s.Name == SystemName))
        {
            var system = new U6LevelSystem { Name = SystemName, HitsPerLevel = 30, MostHits = 240, StatCap = 50, RiseByThemselves = false };
            system.Events.Add(new U6LevelEvent
            {
                Name = "A level is earned", Trigger = U6LevelEvent.WhenEarned,
                Commands = { Say("{LevelWho} hath earned a new level! Seek an audience with the king, or a shrine.") }
            });
            system.Events.Add(new U6LevelEvent
            {
                Name = "An audience with the king", Trigger = U6LevelEvent.WhenCalled,
                Commands = { Say("The king lays his hand upon thy shoulder."), Rise("0", "0", "0", "\"Thou art not yet ready, my friend.\"") }
            });
            foreach (var shrine in U6Leveling.Shrines)
                system.Events.Add(new U6LevelEvent
                {
                    Name = "Shrine of " + shrine.Virtue, Trigger = U6LevelEvent.WhenCalled,
                    Commands = { Say("Thou dost meditate upon " + shrine.Virtue + "..."), Rise(shrine.Str.ToString(), shrine.Dex.ToString(), shrine.Int.ToString(), "Thou art not yet ready.") }
                });
            u6.LevelSystems.Add(system);
            u6.ActiveLevelSystem = SystemName;
        }

        // The shrine: Call Common Event "Ultima 5: Shrine" with its virtue and mantra - e.g. Args: "Valor", "RA".
        var shrineCommands = new List<EventCommand>
        {
            Say("Thou art at the Shrine of {Virtue}."),
            C(EventCommandType.U6SceneTypeText, 0, ("Prompt", "Mantra: "), ("Letters", "10"), ("Start", "\"\""), ("X", "8"), ("Y", "8"), ("Variable", "Said")),
            C(EventCommandType.Calculate, 0, ("Variable", "Right"), ("Formula", "upper(trim(Said)) == upper(Mantra)")),
        };
        var right = C(EventCommandType.AdvancedIf, 0);
        GameConditions.ToCommand(right, new GameCondition { Kind = GameConditionKind.Variable, VariableName = "Right", Comparison = ConditionComparisonOperator.Equal, Value = "1" });
        shrineCommands.Add(right);
        shrineCommands.Add(C(EventCommandType.U6RunLevelEvent, 1, ("Name", "Shrine of {Virtue}")));
        shrineCommands.Add(C(EventCommandType.Else, 0));
        shrineCommands.Add(Say("Thou art not focused.", 1));
        shrineCommands.Add(C(EventCommandType.EndBranch, 0));
        settings.CommonEvents.Add(new CommonEventDefinition { Id = nextCommonId(), Name = "Ultima 5: Shrine", Parameters = { "Virtue", "Mantra" }, Commands = shrineCommands });
    }
}
