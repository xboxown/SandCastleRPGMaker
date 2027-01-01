namespace SandcastleRpgMaker.Engine;

/// <summary>What one box of a script command's window holds.</summary>
public enum ScriptFieldKind
{
    /// <summary>A formula (ScriptExpression): a number, "a text", a variable, Items[i], Gold + 5...</summary>
    Formula,
    /// <summary>The name of a variable (number or text) - picked from the project's or typed.</summary>
    Variable,
    /// <summary>Words, used as typed (not a formula).</summary>
    Text,
    /// <summary>Several lines of words.</summary>
    LongText,
    /// <summary>One of Options.</summary>
    Choice,
    /// <summary>Ticked or not: "True" / "False".</summary>
    Check,
    /// <summary>The name of an array.</summary>
    Array,
    /// <summary>The name of a grid.</summary>
    Grid,
    /// <summary>Whoever set the event off, the main player, or a character (key Who).</summary>
    Who,
    /// <summary>An item kind (keys Category, ItemId).</summary>
    Item,
    /// <summary>A thing on the map (keys Thing, ThingName, X, Y).</summary>
    Thing,
    /// <summary>A cell of the map with its floor (keys X, Y, Floor).</summary>
    Spot,
    /// <summary>A PaperDoll Editor paperdoll (keys DesignId, DesignName); "" = the one running the event.</summary>
    Paperdoll,
    /// <summary>A sprite (keys SpriteGroup, SpriteName).</summary>
    Sprite,
    /// <summary>A sound or a piece of music from the Sound list (its id).</summary>
    Sound,
    /// <summary>A Common Event (its id).</summary>
    CommonEvent,
    /// <summary>A condition: a formula, or a game condition (Advance IF) - keys Mode, Formula, Condition, Summary.</summary>
    Condition,
    /// <summary>A pose by name.</summary>
    Pose,
    /// <summary>A faction (its id).</summary>
    Faction,
    /// <summary>Words as typed (no quotes needed) - or, switched to Formula, a formula. Its mode is kept as key + "Mode" ("Words" / "Formula"; none = Formula, as commands made before it).</summary>
    Words,
    /// <summary>A world (Maps tab) - keys World (its id; -1 = the one the party is in), WorldName.</summary>
    World,
    /// <summary>A vehicle (Map Editor > Vehicles tab) - keys Vehicle (its id), VehicleName; in play the copy of it nearest the player.</summary>
    Vehicle,
    /// <summary>A language (System Settings > Languages) - keys Language (its id), LanguageName.</summary>
    Language
}

public sealed record ScriptField(string Key, string Label, ScriptFieldKind Kind, string Default = "", string[]? Options = null, string Help = "");

/// <summary>Where a command stands in a block (a loop or a Select Case).</summary>
public enum ScriptBlockRole { None, Opens, Middle, Closes }

/// <summary>
/// One script command: its name, where its button is (Tab and Group in the
/// command picker), what it does, its boxes, how it reads in the list
/// (Summary: {Key} is that box's value) and the lines added with it (an
/// opener's End...). Commands with no Tab have their own button already.
/// </summary>
public sealed record ScriptCommandSpec(
    EventCommandType Type, string Name, string Tab, string Group, string Help, ScriptField[] Fields, string Summary,
    ScriptBlockRole Role = ScriptBlockRole.None, EventCommandType[]? AddsAfter = null, bool HasWindow = true);

/// <summary>Every script command (CommandList groups 1-12), in picker order.</summary>
public static class ScriptCommands
{
    private const string Data = "Data", Loops = "Loops", Dolls = "Paperdolls", World = "World", Game = "Screen & Game";
    /// <summary>The tab of the commands only an Ultima 8 project has: the picker shows it in no other.</summary>
    public const string Ultima8Tab = "Ultima 8";
    /// <summary>Ultima 8 projects only too: what came from its engine's other games (Crusader).</summary>
    public const string CrusaderTab = "Crusader";
    /// <summary>Areas and rituals: their own tab, so World doesn't grow too long.</summary>
    public const string AreasTab = "Areas";
    /// <summary>Tabs an Ultima 7 project never shows.</summary>
    public static bool IsUltima8Only(string tab) => tab is Ultima8Tab or CrusaderTab;
    /// <summary>The tab of the commands only an Ultima 6 project has.</summary>
    public const string Ultima6Tab = "Ultima 6";
    /// <summary>The Character Kit creatures' commands (b1159).</summary>
    public const string KitTab = "Character Kit";
    public static bool IsUltima6Only(string tab) => tab is Ultima6Tab;
    /// <summary>
    /// Ultima 7 / Serpent Isle commands an Ultima 6 project doesn't offer (the user, 2026-11-24: Ultima 6 mode follows Ultima 6,
    /// The Savage Empire and Martian Dreams, not Ultima 7) - with their Ultima 6 way: barks (none), Set Attack Mode (the Ultima 6
    /// tab's Set Combat Mode), Train (Meditate At Shrine / Rise A Level), feign / withstand death and Changeling (none), curses and
    /// enchantments (none). Ultima 7 and Ultima 8 projects keep them all.
    /// </summary>
    public static readonly HashSet<EventCommandType> NotInUltima6 = new()
    {
        EventCommandType.ShowBark, EventCommandType.SetAttackMode, EventCommandType.Train,
        EventCommandType.FeignDeath, EventCommandType.WithstandDeath, EventCommandType.Changeling,
        EventCommandType.CurseItem, EventCommandType.LiftCurse, EventCommandType.IsItemCursed,
        EventCommandType.EnchantItem, EventCommandType.RemoveEnchantments, EventCommandType.GetMagicBonus,
        EventCommandType.ApplyPaletteColor, // Ultima 7's tinted sky: Ultima 6's darkness is Engine/U6Lighting.cs (the user, 2026-11-25)
        EventCommandType.LearnLanguage, // Ultima 6 has no languages built in: you make your own with event commands (CommandList: Make your own language)
        // Ultima 6 mode has no paperdolls at all (the user, 2026-11-26, list item 34): the HUD (HUD Editor) is the game's screen.
        EventCommandType.OpenPaperdoll, EventCommandType.Paperdoll, EventCommandType.ClosePaperdoll, EventCommandType.ShowHidePart,
        EventCommandType.SetPartLook, EventCommandType.SetPartText, EventCommandType.SetPartValue, EventCommandType.GetPartValue,
        EventCommandType.FillListFromArray, EventCommandType.GetPickedChoice, EventCommandType.EnablePart, EventCommandType.MovePart,
        EventCommandType.PutItemInSlot, EventCommandType.TakeItemFromSlot, EventCommandType.MovePaperdoll, EventCommandType.FocusTextBox,
    };
    /// <summary>Magic weapons and armor: curses, enchantments, what's worn, combining items.</summary>
    public const string EquipmentTab = "Equipment";
    private static readonly string[] SlotNames = Enum.GetNames<EquipmentSlot>();
    private static ScriptField Which(bool everything = true) => everything
        ? Choice("Which", "Which item", "What they wear or hold of the item below", "What is in the slot below", "Everything they wear or hold")
        : Choice("Which", "Which item", "What they wear or hold of the item below", "What is in the slot below");
    private static ScriptField ItemField(string label = "Item (optional - for \"of the item below\")") => new("Category", label, ScriptFieldKind.Item);
    private static ScriptField Slot() => Choice("Slot", "Slot (for \"in the slot below\")", SlotNames);

    private static ScriptField F(string key, string label, ScriptFieldKind kind = ScriptFieldKind.Formula, string def = "", string help = "", params string[] options) =>
        new(key, label, kind, def, options.Length > 0 ? options : null, help);
    private static ScriptField Choice(string key, string label, params string[] options) => new(key, label, ScriptFieldKind.Choice, options[0], options);
    private static ScriptField Var(string key = "Variable", string label = "Into the variable") => new(key, label, ScriptFieldKind.Variable);
    private static ScriptField Arr(string key = "Array", string label = "Array") => new(key, label, ScriptFieldKind.Array);
    private static ScriptField Grd(string key = "Grid", string label = "Grid") => new(key, label, ScriptFieldKind.Grid);
    private static ScriptField Who(string label = "Who") => new("Who", label, ScriptFieldKind.Who);
    private static ScriptField Check(string key, string label, bool on = false) => new(key, label, ScriptFieldKind.Check, on ? "True" : "False");
    private static ScriptField Doll() => new("DesignId", "Paperdoll", ScriptFieldKind.Paperdoll);
    private static ScriptField Part() => new("PartName", "Part (its name in the PaperDoll Editor)", ScriptFieldKind.Text);

    public static readonly ScriptCommandSpec[] All =
    {
        // ---- 1. The buttons that were greyed out (their buttons are on Page 1) ----
        new(EventCommandType.InputNumber, "Input Number", "", "", "The player types a number; it goes into a variable. The game waits for it.",
            new[] { Var(), F("Digits", "Longest (digits)", def: "4"), F("Prompt", "Words above the box", ScriptFieldKind.Text, "How many?") }, "{Variable} (up to {Digits} digits)"),
        new(EventCommandType.SelectItem, "Select Item", "", "", "The player clicks an item they carry; its name goes into a text variable, its Object Editor id into another (\"\" / -1 if they press Escape). The game waits for it.",
            new[] { Var("Variable", "Its name into"), Var("IdVariable", "Its id into (optional)"), F("Prompt", "Words to show", ScriptFieldKind.Text, "Which item?") }, "{Variable}"),
        new(EventCommandType.ControlSelfSwitch, "Control Self Switch", "", "", "Switches A, B, C and D that belong to this event alone (each placed thing has its own) - a chest that stays opened, without using a global switch. Test it with a formula: self(\"A\").",
            new[] { Choice("Letter", "Self switch", "A", "B", "C", "D"), Choice("Value", "Turn it", "On", "Off") }, "{Letter} = {Value}"),
        new(EventCommandType.RemoveItem, "Remove Item", "", "", "Takes an item (some of a stack) away from a character - or from anyone in the party who has it. Not enough: as many as they have are taken, and Advance IF > Last command succeeded is false.",
            new[] { Who(), new("Category", "Item", ScriptFieldKind.Item), F("Quantity", "How many (formula)", def: "1"), Check("FromParty", "From anyone in the party") }, "{Quantity} x {Category} from {Who}"),
        new(EventCommandType.ChangeHp, "Change HP", "", "", "Adds to or takes from a character's health, or sets it. Taking can knock them out - or kill them only if \"Can kill\" is ticked (as Exult: dead below -(Strength / 3)).",
            new[] { Who(), Choice("Operation", "Operation", "Add", "Subtract", "Set"), F("Amount", "Amount (formula)", def: "10"), Check("CanKill", "Can kill") }, "{Who} {Operation} {Amount}"),
        new(EventCommandType.ChangeTile, "Change Tile", "", "", "Changes the floor tile of a map cell (its number in the tileset, from 0) - a bridge appears, a wall crumbles.",
            new[] { new("X", "Cell", ScriptFieldKind.Spot), F("TileIndex", "New tile number (formula)", def: "0") }, "{X} -> tile {TileIndex}"),
        new(EventCommandType.ChangeState, "Change State", "", "", "Sets one state on a character at once: asleep, paralyzed, poisoned, charmed, cursed, invisible or protected - on or off.",
            new[] { Who(), Choice("State", "State", "Asleep", "Paralyzed", "Poisoned", "Charmed", "Cursed", "Invisible", "Protected"), Choice("Value", "Turn it", "On", "Off") }, "{Who}: {State} {Value}"),

        // ---- 2. Variables, math and text ----
        new(EventCommandType.Calculate, "Calculate", Data, "Variables & Text", "A variable = any formula: Gold + 5, random(1, 6), max(a, b), round(x), \"Hello \" + Name, Items[i]... It holds a number or a text.",
            new[] { Var("Variable", "Variable"), F("Formula", "= (formula)") }, "{Variable} = {Formula}"),
        new(EventCommandType.InputText, "Input Text", Data, "Variables & Text", "The player types words - the hero's name, a password, a riddle's answer; they go into a text variable. The game waits for it.",
            new[] { Var(), F("Letters", "Longest (letters)", def: "16"), F("Prompt", "Words above the box", ScriptFieldKind.Text, "Your name?"), F("Start", "Starts with (formula)", def: "\"\"") }, "{Variable} (up to {Letters} letters)"),
        new(EventCommandType.TextOperation, "Text Operation", Data, "Variables & Text", "Works on a text: join, length, a part of it, upper / lower case, trim, replace, contains, number to text and back.",
            new[] { Var(), Choice("Operation", "Operation", "Join", "Length", "Part", "Upper case", "Lower case", "Trim", "Replace", "Contains", "Find", "Number to text", "Text to number"),
                    F("A", "Text (formula)"), F("B", "Second value (Join: the other text; Part: start from 0; Replace / Contains / Find: what to look for)"), F("C", "Third value (Part: how many letters; Replace: put instead)") },
            "{Variable} = {Operation} of {A}"),
        new(EventCommandType.GetGameData, "Get Game Data", Data, "Variables & Text", "Puts a fact about the game into a variable.",
            new[] { Var(), Who("Of whom (for a character's facts)"),
                    Choice("What", "What", "X (cell)", "Y (cell)", "Floor", "HP", "Max HP", "Stat", "Gold (all money)", "Item count", "Food level", "Name", "Is dead", "Is in party", "Party size",
                        "Hour", "Minute", "Day", "Map name", "Leader's name", "Facing", "Wind"),
                    F("StatName", "Stat name (for Stat)", ScriptFieldKind.Text), new("Category", "Item (for Item count)", ScriptFieldKind.Item) },
            "{Variable} = {What} of {Who}"),
        new(EventCommandType.SwapVariables, "Swap Variables", Data, "Variables & Text", "Exchanges two variables' values.",
            new[] { Var("A", "Variable"), Var("B", "and variable") }, "{A} <-> {B}"),

        // ---- 3. Arrays ----
        new(EventCommandType.CreateArray, "Create Array", Data, "Arrays (lists)", "A named list. Each element is a number or a text; the first is element 0. Creating it again starts it anew.",
            new[] { Arr("Array", "Name"), F("Size", "How many elements", def: "0"), F("Fill", "Each starts as (formula)", def: "0") }, "{Array}, {Size} x {Fill}"),
        new(EventCommandType.SetElement, "Set Element", Data, "Arrays (lists)", "Array[index] = a value.",
            new[] { Arr(), F("Index", "Index (from 0)"), F("Value", "= (formula)") }, "{Array}[{Index}] = {Value}"),
        new(EventCommandType.GetElement, "Get Element", Data, "Arrays (lists)", "A variable = Array[index].",
            new[] { Arr(), F("Index", "Index (from 0)"), Var() }, "{Variable} = {Array}[{Index}]"),
        new(EventCommandType.AddToArray, "Add To Array", Data, "Arrays (lists)", "Adds a value at the end.",
            new[] { Arr(), F("Value", "Value (formula)") }, "{Array} + {Value}"),
        new(EventCommandType.InsertAt, "Insert At", Data, "Arrays (lists)", "Puts a value in at a position; the ones after it move up one.",
            new[] { Arr(), F("Index", "At index (from 0)"), F("Value", "Value (formula)") }, "{Array}[{Index}] <- {Value}"),
        new(EventCommandType.RemoveAt, "Remove At", Data, "Arrays (lists)", "Takes out the element at a position (or the first one equal to a value); the ones after it move down one.",
            new[] { Arr(), Choice("By", "Remove", "At index", "First equal to"), F("Index", "Index or value (formula)") }, "{Array}: {By} {Index}"),
        new(EventCommandType.ArrayLength, "Array Length", Data, "Arrays (lists)", "How many elements it has, into a variable.",
            new[] { Arr(), Var() }, "{Variable} = length of {Array}"),
        new(EventCommandType.FindInArray, "Find In Array", Data, "Arrays (lists)", "The index of the first element equal to a value, into a variable (-1 = not there).",
            new[] { Arr(), F("Value", "Value (formula)"), Var() }, "{Variable} = where {Value} is in {Array}"),
        new(EventCommandType.ReorderArray, "Sort / Shuffle / Reverse", Data, "Arrays (lists)", "Puts the elements in order: small to big, big to small, random, or backwards.",
            new[] { Arr(), Choice("Order", "Order", "Small to big", "Big to small", "Shuffle", "Reverse") }, "{Array}: {Order}"),
        new(EventCommandType.FillArray, "Fill Array", Data, "Arrays (lists)", "Every element set to one value.",
            new[] { Arr(), F("Value", "Value (formula)") }, "{Array} all = {Value}"),
        new(EventCommandType.ClearArray, "Clear Array", Data, "Arrays (lists)", "Empties it (length 0).",
            new[] { Arr() }, "{Array}"),
        new(EventCommandType.CopyArray, "Copy Array", Data, "Arrays (lists)", "Makes one array the same as another.",
            new[] { Arr("From", "Copy"), Arr("Array", "Into") }, "{From} -> {Array}"),
        new(EventCommandType.ArrayStatistic, "Array Sum / Min / Max", Data, "Arrays (lists)", "The sum, smallest, biggest or average of its numbers, into a variable.",
            new[] { Arr(), Choice("What", "What", "Sum", "Smallest", "Biggest", "Average"), Var() }, "{Variable} = {What} of {Array}"),

        // ---- 4. Grids ----
        new(EventCommandType.CreateGrid, "Create Grid", Data, "Grids (2 dimensions)", "A named grid of columns x rows - a puzzle board, a field, a little map. Cells are Grid[x, y], both from 0.",
            new[] { Grd("Grid", "Name"), F("Columns", "Columns", def: "8"), F("Rows", "Rows", def: "8"), F("Fill", "Each cell starts as (formula)", def: "0") }, "{Grid}, {Columns} x {Rows}"),
        new(EventCommandType.SetCell, "Set Cell", Data, "Grids (2 dimensions)", "Grid[x, y] = a value.",
            new[] { Grd(), F("X", "x (column, from 0)"), F("Y", "y (row, from 0)"), F("Value", "= (formula)") }, "{Grid}[{X}, {Y}] = {Value}"),
        new(EventCommandType.GetCell, "Get Cell", Data, "Grids (2 dimensions)", "A variable = Grid[x, y].",
            new[] { Grd(), F("X", "x (column, from 0)"), F("Y", "y (row, from 0)"), Var() }, "{Variable} = {Grid}[{X}, {Y}]"),
        new(EventCommandType.FillGrid, "Fill Grid / Fill Area", Data, "Grids (2 dimensions)", "Every cell - or a rectangle of cells - set to one value.",
            new[] { Grd(), F("Value", "Value (formula)"), Check("Area", "Only an area"), F("X", "Area: from x", def: "0"), F("Y", "Area: from y", def: "0"), F("Width", "Area: width", def: "1"), F("Height", "Area: height", def: "1") }, "{Grid} = {Value}"),
        new(EventCommandType.GridSize, "Grid Size", Data, "Grids (2 dimensions)", "Its columns and rows, into two variables.",
            new[] { Grd(), Var("Variable", "Columns into"), Var("Variable2", "Rows into") }, "{Variable}, {Variable2} = size of {Grid}"),
        new(EventCommandType.ResizeGrid, "Resize Grid", Data, "Grids (2 dimensions)", "A new size; what fits stays where it was, new cells get the fill value.",
            new[] { Grd(), F("Columns", "Columns"), F("Rows", "Rows"), F("Fill", "New cells (formula)", def: "0") }, "{Grid} to {Columns} x {Rows}"),
        new(EventCommandType.FindInGrid, "Find In Grid", Data, "Grids (2 dimensions)", "The x and y of the first cell equal to a value (row by row), into two variables (-1, -1 = not there).",
            new[] { Grd(), F("Value", "Value (formula)"), Var("Variable", "x into"), Var("Variable2", "y into") }, "{Variable}, {Variable2} = where {Value} is in {Grid}"),
        new(EventCommandType.GridLineToArray, "Row / Column To Array", Data, "Grids (2 dimensions)", "Copies one row or one column of a grid into an array.",
            new[] { Grd(), Choice("Line", "Copy", "Row", "Column"), F("Index", "Which (from 0)"), Arr("Array", "Into the array") }, "{Grid} {Line} {Index} -> {Array}"),
        new(EventCommandType.ArrayToGridLine, "Array To Row / Column", Data, "Grids (2 dimensions)", "Copies an array into one row or column of a grid (as much as fits).",
            new[] { Arr("Array", "Copy the array"), Grd(), Choice("Line", "Into", "Row", "Column"), F("Index", "Which (from 0)") }, "{Array} -> {Grid} {Line} {Index}"),
        new(EventCommandType.GridFromMap, "Grid From Map", Data, "Grids (2 dimensions)", "Copies the tile numbers of an area of the map (a floor's tiles) into a new grid - for puzzles that look at the floor.",
            new[] { Grd(), new("X", "Area's top-left cell", ScriptFieldKind.Spot), F("Width", "Width (cells)", def: "8"), F("Height", "Height (cells)", def: "8") }, "{Grid} from the map"),
        new(EventCommandType.GridToMap, "Grid To Map", Data, "Grids (2 dimensions)", "Draws a grid's tile numbers back onto the map from a cell (-1 or less = leave that cell).",
            new[] { Grd(), new("X", "Top-left cell", ScriptFieldKind.Spot) }, "{Grid} onto the map"),

        // ---- 5. Loops and flow ----
        new(EventCommandType.While, "While ... End While", Loops, "Loops", "Repeats the commands inside while the condition is true (a formula like Count < length(Items), or any Advance IF condition). It's checked before each turn.",
            new[] { new ScriptField("Mode", "While", ScriptFieldKind.Condition) }, "{Mode}", ScriptBlockRole.Opens, new[] { EventCommandType.EndWhile }),
        new(EventCommandType.EndWhile, "End While", "", "", "", Array.Empty<ScriptField>(), "", ScriptBlockRole.Closes, HasWindow: false),
        new(EventCommandType.RepeatTimes, "Repeat N Times ... End Repeat", Loops, "Loops", "Runs the commands inside a number of times; the counter variable (optional) goes 1, 2, 3...",
            new[] { F("Count", "How many times (formula)", def: "3"), Var("Variable", "Counter variable (optional)") }, "{Count} times ({Variable})", ScriptBlockRole.Opens, new[] { EventCommandType.EndRepeat }),
        new(EventCommandType.EndRepeat, "End Repeat", "", "", "", Array.Empty<ScriptField>(), "", ScriptBlockRole.Closes, HasWindow: false),
        new(EventCommandType.ForEach, "For Each ... End For Each", Loops, "Loops", "Runs the commands inside once for every element of an array (its index and value into variables) - or every cell of a grid, row by row (x, y and value).",
            new[] { Choice("Of", "For each", "Element of an array", "Cell of a grid"), new("Array", "Array or grid", ScriptFieldKind.Array), Var("Variable", "Value into"), Var("Index", "Index (array) or x (grid) into"), Var("Index2", "y (grid) into") },
            "{Of} {Array}: {Variable}", ScriptBlockRole.Opens, new[] { EventCommandType.EndForEach }),
        new(EventCommandType.EndForEach, "End For Each", "", "", "", Array.Empty<ScriptField>(), "", ScriptBlockRole.Closes, HasWindow: false),
        new(EventCommandType.BreakLoop, "Break Loop", Loops, "Loops", "Leaves the loop it is in now (While, Repeat or For Each), going on after its End.", Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.NextLoop, "Next Loop", Loops, "Loops", "Skips the rest of this turn of the loop and goes on with its next turn.", Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.SelectCase, "Select Case ... End Select", Loops, "Choosing", "One of many branches by a value: the commands under the first Case whose value matches run (a Case can list several: 1, 2, 3); none - Case Else.",
            new[] { F("Formula", "Value to look at (formula)"), F("Cases", "Cases (one value per line; you can add more with Case later)", ScriptFieldKind.LongText, "1\n2"), Check("WithElse", "With a Case Else", true) },
            "{Formula}", ScriptBlockRole.Opens, new[] { EventCommandType.EndSelect }),
        new(EventCommandType.Case, "Case", Loops, "Choosing", "One more Case of the Select Case it is put in (select a line inside the Select Case first).",
            new[] { F("Formula", "Value(s), comma between (formulas)") }, "{Formula}", ScriptBlockRole.Middle),
        new(EventCommandType.CaseElse, "Case Else", "", "", "", Array.Empty<ScriptField>(), "", ScriptBlockRole.Middle, HasWindow: false),
        new(EventCommandType.EndSelect, "End Select", "", "", "", Array.Empty<ScriptField>(), "", ScriptBlockRole.Closes, HasWindow: false),
        new(EventCommandType.WaitUntil, "Wait Until", Loops, "Flow", "Waits until the condition is true (checked every moment) - a door opened, someone arrived, a variable set elsewhere. Optional longest wait: then it goes on anyway.",
            new[] { new ScriptField("Mode", "Until", ScriptFieldKind.Condition), F("Timeout", "Longest wait in seconds (0 = for ever)", def: "0") }, "{Mode}"),
        new(EventCommandType.CallCommonEvent, "Call Common Event", Loops, "Flow", "Runs a Common Event (Tools > Common Events: a list of commands made once and used from anywhere), then comes back here. Its parameters get these values.",
            new[] { new ScriptField("CommonEventId", "Common Event", ScriptFieldKind.CommonEvent), F("Args", "Parameter values, comma between (formulas)") }, "{CommonEventId}({Args})"),
        new(EventCommandType.ReturnFromCommon, "Return", Loops, "Flow", "Ends the Common Event (or event) here - back to whoever called it. An optional value goes into the variable \"Result\".",
            new[] { F("Value", "Value to give back (optional formula)") }, "{Value}"),
        new(EventCommandType.Comment, "Comment", Loops, "Flow", "A note for you in the command list; it does nothing.",
            new[] { F("Text", "Note", ScriptFieldKind.LongText) }, "{Text}"),

        // ---- 6. Paperdolls ----
        new(EventCommandType.ClosePaperdoll, "Close Paperdoll", Dolls, "Paperdolls", "Closes this paperdoll (the one running the event), one by name, or every one open.",
            new[] { Choice("Which", "Close", "This paperdoll", "One paperdoll", "Every paperdoll"), Doll() }, "{Which} {DesignId}"),
        new(EventCommandType.ShowHidePart, "Show / Hide Part", Dolls, "Parts", "A part of an open paperdoll appears or disappears.",
            new[] { Doll(), Part(), Choice("Value", "Make it", "Shown", "Hidden", "Toggled") }, "{DesignId} {PartName}: {Value}"),
        new(EventCommandType.SetPartLook, "Set Part Look", Dolls, "Parts", "Shows one of a part's looks, by its number (from 1) or its name (a light on, a gem lit).",
            new[] { Doll(), Part(), F("Look", "Look number, or its name in quotes (formula)", def: "1") }, "{DesignId} {PartName} look {Look}"),
        new(EventCommandType.SetPartText, "Set Part Text", Dolls, "Parts", "Changes a Text part's words or a button's caption - from a formula: \"Gold: \" + Gold.",
            new[] { Doll(), Part(), new("Value", "Words", ScriptFieldKind.Words) }, "{DesignId} {PartName} = {Value}"),
        new(EventCommandType.SetPartValue, "Set Part Value", Dolls, "Parts", "Sets a slider, progress bar, check box (0 / 1), radio button (1 = picked), text box, list or drop-down (picked row from 1).",
            new[] { Doll(), Part(), F("Value", "Value (formula)") }, "{DesignId} {PartName} = {Value}"),
        new(EventCommandType.GetPartValue, "Get Part Value", Dolls, "Parts", "Reads a control's value (slider, check box, text box's words, list's picked row) into a variable.",
            new[] { Doll(), Part(), Var() }, "{Variable} = {DesignId} {PartName}"),
        new(EventCommandType.FillListFromArray, "Fill List From Array", Dolls, "Lists", "A list box or drop-down gets its choices from an array.",
            new[] { Doll(), Part(), Arr() }, "{DesignId} {PartName} <- {Array}"),
        new(EventCommandType.GetPickedChoice, "Get Picked Choice", Dolls, "Lists", "The picked row of a list box or drop-down: its number (from 1, 0 = none) and its words into variables.",
            new[] { Doll(), Part(), Var("Variable", "Its number into"), Var("Variable2", "Its words into") }, "{Variable}, {Variable2} = {DesignId} {PartName}"),
        new(EventCommandType.EnablePart, "Enable / Disable Part", Dolls, "Parts", "Disabled: greyed out and can't be clicked, but still shown.",
            new[] { Doll(), Part(), Choice("Value", "Make it", "Enabled", "Disabled") }, "{DesignId} {PartName}: {Value}"),
        new(EventCommandType.MovePart, "Move Part", Dolls, "Parts", "Moves a part to an X / Y on its paperdoll - at once or sliding over a time.",
            new[] { Doll(), Part(), F("X", "X (pixels, formula)"), F("Y", "Y (pixels, formula)"), F("Seconds", "Over how many seconds (0 = at once)", def: "0") }, "{DesignId} {PartName} to ({X}, {Y})"),
        new(EventCommandType.PutItemInSlot, "Put Item In Slot", Dolls, "Items", "Puts an item (a new one) into a paperdoll's slot or item area.",
            new[] { Doll(), Part(), new("Category", "Item", ScriptFieldKind.Item), F("Quantity", "How many", def: "1") }, "{Category} into {DesignId} {PartName}"),
        new(EventCommandType.TakeItemFromSlot, "Take Item From Slot", Dolls, "Items", "Empties a paperdoll's slot or item area - the items go to the main player, or are gone.",
            new[] { Doll(), Part(), Choice("To", "The items", "Go to the main player", "Are gone") }, "{DesignId} {PartName}: {To}"),
        new(EventCommandType.MovePaperdoll, "Move Paperdoll / Bring To Front", Dolls, "Paperdolls", "Where an open paperdoll sits on the screen (pixels from the top-left of the game), and / or puts it on top of the others.",
            new[] { Doll(), Check("Move", "Move it", true), F("X", "X (formula)", def: "0"), F("Y", "Y (formula)", def: "0"), Check("Front", "Bring it to the front", true) }, "{DesignId}"),
        new(EventCommandType.FocusTextBox, "Focus Text Box", Dolls, "Parts", "The player can type into a text box straight away.",
            new[] { Doll(), Part() }, "{DesignId} {PartName}"),

        // ---- 7. Characters and party ----
        new(EventCommandType.JoinParty, "Join / Leave Party", World, "Characters", "A character joins the party, or leaves it (and goes back to its schedule).",
            new[] { Who("Character"), Choice("Value", "They", "Join the party", "Leave the party") }, "{Who}: {Value}"),
        new(EventCommandType.ChangeSchedule, "Change Schedule", World, "Characters", "Gives a character a new activity right where it is, for some game hours (or until its schedule next changes): stand, loiter, wander, sleep, sit, dance, pace, eat at the inn, wait tables - or back to its schedule now.",
            new[] { Who("Character"), Choice("Activity", "Activity", "Stand", "Loiter", "Wander", "Sleep", "Wait", "Sit", "Dance", "Pace east-west", "Pace north-south", "Eat at inn", "Waiter", "Back to its schedule"), F("Hours", "For how many game hours (0 = from now on)", def: "0") }, "{Who}: {Activity}"),
        new(EventCommandType.PlaceCharacter, "Place / Remove Character", World, "Characters", "Puts a character on the map at a spot (coming in from wherever it was), or takes it off the map.",
            new[] { Who("Character"), Choice("Value", "Do", "Place it", "Remove it from the map"), new("X", "At", ScriptFieldKind.Spot) }, "{Who}: {Value}"),
        new(EventCommandType.TurnToFace, "Turn To Face", World, "Characters", "Turns a character to a direction, to the main player, or to another character.",
            new[] { Who(), Choice("Towards", "Face", "North", "South", "East", "West", "The main player", "Another character", "Whoever set it off"), new("Other", "The other character", ScriptFieldKind.Who) }, "{Who} faces {Towards}"),
        new(EventCommandType.FollowCharacter, "Follow / Stop Following", World, "Characters", "A character walks after another one (keeping close), until told to stop.",
            new[] { Who("Who follows"), Choice("Value", "Do", "Follow", "Stop following"), new("Other", "Whom", ScriptFieldKind.Who) }, "{Who} {Value} {Other}"),
        new(EventCommandType.ChangeName, "Change Name", World, "Characters", "A character's name, from a formula (Name is a text variable typed with Input Text, say).",
            new[] { Who(), new("Value", "New name", ScriptFieldKind.Words) }, "{Who} = {Value}"),
        new(EventCommandType.ChangeLook, "Change Look", World, "Characters", "A character looks like another character (its sprites and poses) - a disguise, a transformation; back to its own look with \"Its own\".",
            new[] { Who(), new("Other", "Looks like", ScriptFieldKind.Who), Check("Own", "Back to its own look") }, "{Who} looks like {Other}"),
        new(EventCommandType.SetAttackMode, "Set Attack Mode", World, "Characters", "Exult's combat modes: who it attacks in combat.",
            new[] { Who(), Choice("Mode", "Mode", "Nearest", "Weakest", "Strongest", "Berserk", "Protect", "Defend", "Flank", "Flee", "Random", "Manual") }, "{Who}: {Mode}"),
        new(EventCommandType.Resurrect, "Resurrect / Heal Fully", World, "Characters", "Heals fully (all health, no ailments) - or brings a dead character back to life: any character, the main character too (in its By Death event - as Lord British raises the Avatar: the game goes on). Where its body lies, or at a spot; with all its health, or so many hit points.",
            new[] { Who(), Choice("Value", "Do", "Heal fully", "Resurrect"), Choice("Where", "Where (Resurrect)", "Where its body lies", "At a spot"), new("X", "The spot (At a spot)", ScriptFieldKind.Spot),
                    Choice("Health", "Health (Resurrect)", "All of it", "This many hit points"), F("HP", "Hit points (formula)", def: "10") }, "{Who}: {Value}"),
        new(EventCommandType.LearnLanguage, "Learn / Forget Language", World, "Characters", "A character comes to know a language (System Settings > Languages) - or forgets it. While someone in the party knows it, words written in it (a Show Text, a book) read plainly; else they show in its font, as Serpent Isle's runes.",
            new[] { Who(), new("Language", "Language", ScriptFieldKind.Language), Choice("Value", "Do", "Learn", "Forget") }, "{Who}: {Value} {LanguageName}"),
        new(EventCommandType.ShowBark, "Show Bark", World, "Characters", "Words floating over a character's head for a moment (Exult's item_say) - not a dialog box. The event doesn't wait. Language: the words are in it - they show in its font (System Settings > Languages) unless someone in the party knows it (Learn / Forget Language).",
            new[] { Who(), new("Value", "Words", ScriptFieldKind.Words, "Hello!"), F("Seconds", "For how many seconds", def: "3"), new("Language", "Language (optional)", ScriptFieldKind.Language) }, "{Who}: {Value}"),

        // ---- 8. Objects and the map ----
        new(EventCommandType.CreateObject, "Create Object", World, "Objects & Map", "Puts a new object (or item) on the map at a spot.",
            new[] { new("Category", "Object or item", ScriptFieldKind.Item), new("X", "At", ScriptFieldKind.Spot), F("Quantity", "How many (a stack)", def: "1") }, "{Category}"),
        new(EventCommandType.DeleteObject, "Delete Object", World, "Objects & Map", "Takes a thing off the map for good.",
            new ScriptField[] { new("Thing", "Thing", ScriptFieldKind.Thing) }, "{Thing}"),
        new(EventCommandType.DeleteObjectSelf, "Delete Object Self", World, "Objects & Map", "Takes this object off the map for good: the very copy whose event this is, wherever it was placed. On an object's own page (a fire's By After Put Out). Nothing happens if the object is carried.",
            Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.MoveObject, "Move Object", World, "Objects & Map", "Moves a thing on the map to another spot (and floor). Or to a spot worked out in play: X and Y as formulas (Ultima 5's Push: 2 * TargetX - PX - one square beyond, away from the pusher). Only if free: nothing solid there (a wall, a crate, someone) - else nothing moves and \"last command succeeded\" is false (\"Won't budge!\").",
            new ScriptField[] { new("Thing", "Thing", ScriptFieldKind.Thing), new("ToX", "To", ScriptFieldKind.Spot), F("FormulaX", "Or X as a formula (empty: the spot above)"), F("FormulaY", "Or Y as a formula"), Check("OnlyIfFree", "Only if nothing solid is there") }, "{Thing}"),
        new(EventCommandType.ChangeObjectLook, "Change Object Look", World, "Objects & Map", "Shows a thing with another sprite (a torch lit, a lever pulled) - or back to its own.",
            new[] { new("Thing", "Thing", ScriptFieldKind.Thing), new("SpriteGroup", "New look", ScriptFieldKind.Sprite), Check("Own", "Back to its own look") }, "{Thing}"),
        new(EventCommandType.SetDoorState, "Lock / Unlock / Close Door", World, "Objects & Map", "Locks, unlocks, opens or closes a door (or a chest) at once - no key needed.",
            new[] { new("Thing", "Door or chest", ScriptFieldKind.Thing), Choice("Value", "Make it", "Locked", "Unlocked", "Closed", "Open") }, "{Thing}: {Value}"),
        new(EventCommandType.LightSource, "Light Source", World, "Objects & Map", "Lights, puts out, burns out or makes fresh a Light Source object - placed or carried - or sets / reads how long it has left. This object: the one whose event runs (its own By Light / Put Out, By Burnt Out, or a part of its paperdoll). A flashlight: its By Light / Put Out page checks its batteries and cover and lights it here - or opens its paperdoll (Paperdoll... > Open this object's own paperdoll).",
            new ScriptField[] { Choice("Which", "The light", "This object", "A thing on the map (below)"), new("Thing", "Thing (for a thing on the map)", ScriptFieldKind.Thing),
                Choice("Do", "Do", "Light it", "Put it out", "Light or put out (switch)", "Burn it out (spent: can't be lit)", "Make it fresh (can be lit, full time)", "Set its minutes left", "Read its minutes left", "Read: lit (1) or not (0)", "Read: burnt out (1) or not (0)"),
                F("Minutes", "Minutes (for Set: game minutes, formula)", def: "60"), Var("Variable", "Into the variable (for Read)") }, "{Do}: {Which}"),
        new(EventCommandType.CountItems, "Count Items", World, "Objects & Map", "How many of an item someone carries (or the whole party, or a container on the map) - into a variable.",
            new[] { new("Category", "Item", ScriptFieldKind.Item), Choice("Where", "Carried by", "Who (below)", "The whole party", "A container on the map"), Who(), new("Thing", "Container (for a container)", ScriptFieldKind.Thing), Var() }, "{Variable} = {Category} of {Where}"),
        new(EventCommandType.FindThing, "Find Thing", World, "Objects & Map", "Finds a thing on the map - a character's body, the nearest of an item to someone or a spot, or the thing at a spot - and puts its handle (a number; -1: none found) into a variable. Then any Thing field (Pickup Item, Use Item, Delete Object, Move Object, Lock / Unlock, Light Source...) can say From a variable. Advance IF > Last command succeeded: something was found.",
            new[] { Choice("Find", "Find", "The body of a character", "The nearest of an item to someone", "The nearest of an item to a spot", "The thing at a spot (the one on top)"),
                Who("Whose body / near whom"), new("Category", "Item (for the nearest, optional)", ScriptFieldKind.Item), new("AtX", "The spot (for a spot, optional)", ScriptFieldKind.Spot), Var("Variable", "Its handle into the variable") }, "{Variable} = {Find}"),
        new(EventCommandType.ThingInfo, "Thing Info", World, "Objects & Map", "Where a thing found with Find Thing is (X, Y, floor) and what it is (its name), into variables: -1 and an empty name when it isn't on the map any more (picked up, broken). Advance IF > Last command succeeded: it is there.",
            new[] { F("Value", "The thing's handle (a variable, formula)", def: "Thing"), Var("XVariable", "X into (optional)"), Var("YVariable", "Y into (optional)"), Var("FloorVariable", "Floor into (optional)"), Var("NameVariable", "Its name into (optional)") }, "{Value}"),
        new(EventCommandType.SetContainerContents, "Set Container Contents", World, "Objects & Map", "Puts items into a container on the map - or empties it first.",
            new[] { new("Thing", "Container", ScriptFieldKind.Thing), Check("Empty", "Empty it first"), new("Category", "Item to put in (optional)", ScriptFieldKind.Item), F("Quantity", "How many", def: "1") }, "{Thing}"),

        // ---- 9. Screen, camera and time ----
        new(EventCommandType.FadeScreen, "Fade Out / Fade In", Game, "Screen & Camera", "To black (or a color) over a time, and back. The commands after it wait till it's done.",
            new[] { Choice("Value", "Fade", "Out", "In"), F("Seconds", "Over how many seconds", def: "1"), F("Color", "Color (#RRGGBB)", ScriptFieldKind.Text, "#000000") }, "{Value} over {Seconds} s"),
        new(EventCommandType.FlashScreen, "Flash Screen", Game, "Screen & Camera", "A quick color flash over the game (lightning, a spell).",
            new[] { F("Color", "Color (#RRGGBB)", ScriptFieldKind.Text, "#FFFFFF"), F("Seconds", "For how many seconds", def: "0.3") }, "{Color}"),
        new(EventCommandType.Earthquake, "Earthquake", Game, "Screen & Camera", "Exult's earthquake: the view shakes (a few pixels each way, every tenth of a second) for a while, with its sound once. As in Ultima VII's quakes, the main character and the party stop where they are and fall and get up again, over and over, till it's over (they can't be moved meanwhile); characters the game controls aren't thrown.",
            new[] { F("Seconds", "How long (seconds)", def: "3"), new("SoundId", "Sound (once, as it starts)", ScriptFieldKind.Sound), Check("Falls", "The party falls and gets up again", true), Check("Wait", "The commands after it wait till it's over", true) }, "{Seconds} s"),
        new(EventCommandType.MoveCamera, "Move Camera", Game, "Screen & Camera", "Slides the view to a spot (the player stays where they are); \"Back to the player\" returns it. The commands after it wait till it arrives.",
            new[] { Choice("Value", "Move", "To a spot", "Back to the player"), new("X", "Spot", ScriptFieldKind.Spot), F("Seconds", "Over how many seconds", def: "1") }, "{Value}"),
        new(EventCommandType.CameraFollow, "Camera Follows", Game, "Screen & Camera", "The view follows a character other than the player, until it's back on the player.",
            new[] { Who("Character (Main Player = back to normal)") }, "{Who}"),
        new(EventCommandType.ShowPicture, "Show Picture", Game, "Screen & Camera", "A sprite shown over the game (a title card, a map, a portrait) at a position, numbered so it can be erased.",
            new[] { F("Number", "Picture number (1-50)", def: "1"), new("SpriteGroup", "Sprite", ScriptFieldKind.Sprite), F("X", "X (pixels from the left, formula)", def: "0"), F("Y", "Y (pixels from the top, formula)", def: "0"), F("Opacity", "Opacity (0-100)", def: "100") }, "#{Number}"),
        new(EventCommandType.ErasePicture, "Erase Picture", Game, "Screen & Camera", "Takes a shown picture away (0 = every picture).",
            new[] { F("Number", "Picture number (0 = all)", def: "1") }, "#{Number}"),
        new(EventCommandType.SetTime, "Set Time / Advance Time", Game, "Time", "Jumps the game clock to an hour, or forward by minutes or hours.",
            new[] { Choice("Value", "Do", "Set the time to", "Advance by minutes", "Advance by hours"), F("Hour", "Hour (0-23) or how many", def: "8"), F("Minute", "Minute (for Set)", def: "0") }, "{Value} {Hour}"),
        new(EventCommandType.ChangeMap, "Change Map", Game, "Time", "Takes the party to a spot of this world, or to another world (Maps tab: one map is one world - a portal to a dark world, say). Another world without a spot: its Start Position. The world left is remembered as it was. Commands after going to another world don't run - put them in that world's events.",
            new[] { new("World", "World", ScriptFieldKind.World), new("X", "To (empty = the world's Start Position)", ScriptFieldKind.Spot), Check("Fade", "Fade out and in", true) }, "{WorldName} ({X}, {Y})"),

        // ---- 10. Sound and music ----
        new(EventCommandType.StopMusic, "Stop / Fade Music", Game, "Sound & Music", "Stops the music (Play Music) - at once or fading out over a time.",
            new[] { F("Seconds", "Fade over how many seconds (0 = at once)", def: "0") }, "{Seconds} s"),
        new(EventCommandType.FadeMusicIn, "Fade Music In", Game, "Sound & Music", "Starts a piece of music quietly and fades it up.",
            new[] { new("SoundId", "Music", ScriptFieldKind.Sound), F("Seconds", "Over how many seconds", def: "2"), Check("Loop", "Loops", true) }, "{SoundId}"),
        new(EventCommandType.SetVolume, "Set Volume", Game, "Sound & Music", "The game's music and sound volume (for a cutscene, say), 0-100.",
            new[] { F("Music", "Music (0-100, formula)", def: "100"), F("Sounds", "Sounds (0-100, formula)", def: "100") }, "music {Music}, sounds {Sounds}"),
        new(EventCommandType.ResumeMapMusic, "Resume Map Music", Game, "Sound & Music", "Stops event music and goes back to the map's own sound (ambient, combat music).", Array.Empty<ScriptField>(), "", HasWindow: false),

        // ---- 11. The game itself ----
        new(EventCommandType.SaveGame, "Save Game", Game, "The Game", "Saves the game into a slot (a number), with a name.",
            new[] { F("Slot", "Slot number (formula)", def: "1"), F("Name", "Save name (formula)", def: "\"Autosave\"") }, "slot {Slot}"),
        new(EventCommandType.LoadGame, "Load Game", Game, "The Game", "Loads the save in a slot (nothing happens if it's empty).",
            new[] { F("Slot", "Slot number (formula)", def: "1") }, "slot {Slot}"),
        new(EventCommandType.OpenSaveLoadScreen, "Open Save/Load Screen", Game, "The Game", "The same as pressing S.", Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.AllowSaving, "Allow / Forbid Saving", Game, "The Game", "No saving in a dungeon or during a cutscene - until allowed again.",
            new[] { Choice("Value", "Saving is", "Forbidden", "Allowed") }, "{Value}"),
        new(EventCommandType.AllowControls, "Allow / Forbid Controls", Game, "The Game", "Combat mode (C), the keys (inventory, Save/Load...) or the whole player control, for a scripted scene - until allowed again.",
            new[] { Choice("What", "What", "Combat mode", "Keys", "Player control"), Choice("Value", "Is", "Forbidden", "Allowed") }, "{What} {Value}"),
        new(EventCommandType.GameOver, "Game Over", Game, "The Game", "The game ends: the death music (System Settings > Combat), and only loading a save or quitting is left.", Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.ReturnToTitle, "Return To Title", Game, "The Game", "Back to the Title Screen (Tools > Title Screen).", Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.ShowError, "Show Error", Game, "The Game", "Shows an error by its number in the error paperdoll (System Settings > Errors): the engine's numbers, or your own added there. Detail fills %errdetail (and the words of a number not in the list). The event goes on once it's closed.",
            new[] { F("Number", "Error number (formula)", def: "1000"), new("Detail", "Detail (fills %errdetail)", ScriptFieldKind.Words) }, "#{Number} {Detail}"),
        new(EventCommandType.QuitGame, "Quit Game", Game, "The Game", "Closes the game at once (no question - use the Quit paperdoll for that).", Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.LearnSpell, "Learn Spell", Game, "The Game", "Puts a spell into a character's spellbook (the spellbook item they carry): the spell's name as written in the book.",
            new[] { Who(), F("Value", "Spell name (formula)", def: "\"\"") }, "{Who}: {Value}"),
        new(EventCommandType.CastSpell, "Cast Spell", Game, "The Game", "A character casts a spell from its spellbook (reagents and mana as the book says) - at a target if the spell needs one.",
            new[] { Who("Caster"), F("Value", "Spell name (formula)", def: "\"\""), new("Other", "At (target, optional)", ScriptFieldKind.Who) }, "{Who}: {Value}"),

        // ---- From Ultima 8, for every game (build 511) ----
        new(EventCommandType.FeignDeath, "Feign Death", World, "Characters", "They fall and get up again (the Die or Body pose, then Stand Up, if they have them). For the seconds after that, characters marked Fooled by Feign Death (Character Editor > Health) leave them be. Ultima 8's Mask of Death; there it fools undead and demons, for 30 seconds.",
            new[] { Who(), F("Seconds", "How long (seconds)", def: "30"), new("SoundId", "Sound when it ends", ScriptFieldKind.Sound) }, "{Who} for {Seconds} s"),
        new(EventCommandType.WithstandDeath, "Withstand Death", World, "Characters", "The next blow that would kill them restores their full health instead, once. It lasts until it is used. Ultima 8's Withstand Death.",
            new[] { Who(), Choice("Value", "Do", "Give it", "Take it away") }, "{Who}: {Value}"),
        new(EventCommandType.Changeling, "Changeling", World, "Characters", "They look like another character (a tree: a character whose poses show a tree) and stand waiting, after the event has gone on. When an enemy comes within reach, or they are hurt, they look like themselves again. Ultima 8's changelings. Not the main character.",
            new[] { Who(), new("Other", "Looks like", ScriptFieldKind.Who), F("Cells", "An enemy within (map cells)", def: "5"), Check("Attacks", "Then attacks it", true) }, "{Who} looks like {Other}, within {Cells}"),
        new(EventCommandType.CallCharacter, "Call Character", World, "Pets", "A whistle, a bell: the character comes to the main character - from off the screen if it's far away, walking in from the side it is on - and follows, if ticked, without joining the party. The event waits till it arrives.",
            new[] { Who("Who comes"), new("SoundId", "Sound (the whistle, the bell)", ScriptFieldKind.Sound), F("Value", "It says (optional)", ScriptFieldKind.Text), Check("Follows", "Then follows the main character", true) }, "{Who}"),
        new(EventCommandType.OrderOnTarget, "Order On A Target", World, "Pets", "The player clicks someone or something, and the character does it: Attack (a character - or a door, a chair, a chest), Fetch (picks a thing up), Go to. Escape: no order. On a pet's Talk replies. Last command succeeded says whether it could.",
            new[] { Who("Who obeys"), Choice("Order", "Order", "Attack", "Fetch", "Go to"), F("Prompt", "Words while choosing (optional)", ScriptFieldKind.Text) }, "{Who}: {Order}"),
        new(EventCommandType.SniffAndLead, "Sniff And Lead", World, "Pets", "The character follows a scent and leads the main character there: to a character, to where an object lies (the nearest copy), or to an object's owner (its Belongs To). It waits when the main character falls behind. The event waits till it gets there; Last command succeeded says whether it found it.",
            new[] { Who("Who sniffs"), Choice("Find", "Follows the scent of", "Where the object lies (below)", "The owner of the object (below)", "A character (below)"), new("Category", "Object", ScriptFieldKind.Item), new("Other", "Character", ScriptFieldKind.Who),
                    F("WaitCells", "Waits when you are this many cells behind", def: "6"), F("Seconds", "Gives up after (seconds)", def: "120"), F("Lost", "It says when there's no scent (optional)", ScriptFieldKind.Text) }, "{Who}: {Find}"),
        new(EventCommandType.FindObjectsInArea, "Find Objects In Area", AreasTab, "Areas & Rituals", "How many of an object lie around someone, a spot or this object, on that floor - into a variable. A ritual: are the reagents in their circles, are the candles lit?",
            new[] { Choice("Around", "Around", "Who (below)", "A spot (below)", "This object"), Who(), new("X", "Spot", ScriptFieldKind.Spot), F("Cells", "Within (map cells; 0: that cell)", def: "0"), new("Category", "Object or item (optional: anything)", ScriptFieldKind.Item), Check("OnlyLit", "Lit ones only"), Var() }, "{Variable} = {Category} around {Around}, {Cells} cells"),
        new(EventCommandType.DeleteObjectsInArea, "Delete Objects In Area", AreasTab, "Areas & Rituals", "Takes things off the map for good, around someone, a spot or this object, on that floor: the reagents a ritual uses up, the wreck of a blast.",
            new[] { Choice("Around", "Around", "Who (below)", "A spot (below)", "This object"), Who(), new("X", "Spot", ScriptFieldKind.Spot), F("Cells", "Within (map cells; 0: that cell)", def: "0"), new("Category", "Object or item (optional: anything)", ScriptFieldKind.Item), Check("OnlyLit", "Lit ones only"), F("Most", "At most (0: all)", def: "0") }, "{Category} around {Around}, {Cells} cells"),
        new(EventCommandType.ItemsInside, "Items Inside", AreasTab, "Areas & Rituals", "How many of an item are in a bag someone carries - into a variable, and taken away if asked. A ritual: the right reagents in the bag, used up as the focus is made.",
            new[] { Who("Who carries it"), F("BagName", "The bag (its name in its editor)", ScriptFieldKind.Text), new("Category", "Item (optional: anything)", ScriptFieldKind.Item), Var(), Check("Remove", "Take them away") }, "{Variable} = {Category} in {BagName} of {Who}"),
        new(EventCommandType.ItemCharges, "Item Charges", AreasTab, "Areas & Rituals", "Reads or changes the charges of an item someone carries: a focus, a wand, a charged book.",
            new[] { Who("Who carries it"), new("Category", "Item", ScriptFieldKind.Item), Choice("Operation", "Do", "Read", "Set", "Add"), F("Amount", "Amount (formula)", def: "1"), Var("Variable", "Into the variable (optional)") }, "{Operation} {Category} of {Who}"),
        new(EventCommandType.HurtInArea, "Hurt In Area", AreasTab, "Areas & Rituals", "Everyone chosen around someone, a spot or this object takes this damage, of this type, by their own rules for it (Character Editor > Health). Grant Peace: Undead, only those with a rule for it. Who is the one doing it: never hurt, and gets the experience for a kill.",
            new[] { Choice("Around", "Around", "Who (below)", "A spot (below)", "This object"), Who("Who does it"), new("X", "Spot", ScriptFieldKind.Spot), F("Cells", "Within (map cells)", def: "5"), F("Amount", "Damage (formula)", def: "10"), Choice("DamageType", "Damage type", Enum.GetNames<DamageType>()), Choice("Affects", "Who it strikes", "Everyone else", "Enemies of Who", "Only those with a rule for this type") }, "{Amount} {DamageType} within {Cells}"),

        // ---- Magic weapons and armor (Object Editor > Weapon / Armor > Magic; Engine/MagicItems.cs) ----
        new(EventCommandType.CurseItem, "Curse Item", EquipmentTab, "Curses", "Curses what someone wears or holds: it won't come off (dragged, unequipped, dropped) until Lift Curse. A trap that curses the sword in your hand, a witch's revenge. Only that copy is cursed.",
            new[] { Who(), Which(), ItemField(), Slot() }, "{Which} of {Who}"),
        new(EventCommandType.LiftCurse, "Lift Curse", EquipmentTab, "Curses", "Lifts the curse from what someone wears or holds - it can come off again. A Remove Curse spell, a healer's paid service (take the gold first with Remove Item), a quest done. Last command succeeded: something was cursed.",
            new[] { Who(), Which(), ItemField(), Slot(), Check("Unequip", "Take it off too (into the pack)") }, "{Which} of {Who}"),
        new(EventCommandType.IsItemCursed, "Is Item Cursed", EquipmentTab, "Curses", "Whether what someone wears or holds is cursed (1) or not (0) - Everything: how many cursed things they wear - into a variable. For a healer: \"Thou art cursed! 100 gold to lift it.\"",
            new[] { Who(), Which(), ItemField(), Slot(), Var() }, "{Variable} = cursed: {Which} of {Who}"),
        new(EventCommandType.EnchantItem, "Enchant Item", EquipmentTab, "Enchantments", "Puts a bonus on one copy someone wears or holds, on top of its own magic: a stat (+ or -, any stat, custom ones too), defense, damage, reach (cells) or light. It works while the item is worn and goes wherever the copy goes. A blacksmith's sharpening, an enchanter's shop, a blessing.",
            new[] { Who(), Which(false), ItemField(), Slot(), Choice("Kind", "Bonus", "Stat (below)", "Defense", "Damage", "Reach", "Light"),
                    F("StatName", "Stat (its name in the Stat Editor)", ScriptFieldKind.Text, "Strength"), F("Amount", "Amount (formula; below 0 takes away)", def: "2") }, "{Kind} {Amount} on {Which} of {Who}"),
        new(EventCommandType.RemoveEnchantments, "Remove Enchantments", EquipmentTab, "Enchantments", "Takes away every Enchant Item bonus from what someone wears or holds (the item's own magic stays). A disenchanting trap, a dispel.",
            new[] { Who(), Which(), ItemField(), Slot() }, "{Which} of {Who}"),
        new(EventCommandType.GetMagicBonus, "Get Magic Bonus", EquipmentTab, "Enchantments", "The total bonus everything someone wears gives - a stat, defense, damage, reach or light - into a variable. Custom stats: read it in a common event and do anything with it.",
            new[] { Who(), Choice("Kind", "Bonus", "Stat (below)", "Defense", "Damage", "Reach", "Light"), F("StatName", "Stat (its name in the Stat Editor)", ScriptFieldKind.Text, "Strength"), Var() }, "{Variable} = {Kind} of {Who}"),
        new(EventCommandType.GetEquippedItem, "Get Equipped Item", EquipmentTab, "What's Worn", "What someone has in a slot: its Object Editor id into a variable (-1: nothing there), and its name into another (optional).",
            new[] { Who(), Choice("Slot", "Slot", SlotNames), Var("Variable", "Its id into"), Var("NameVariable", "Its name into (optional)") }, "{Variable} = {Slot} of {Who}"),
        new(EventCommandType.CombineItems, "Combine Items", EquipmentTab, "What's Worn", "Two items someone carries become a third: the hilt and the blade become a sword, a gem set into a ring. Both must be there (anywhere they carry them) or nothing happens and Last command succeeded is false.",
            new[] { Who(), new("Category", "First item", ScriptFieldKind.Item), F("Quantity", "How many of it", def: "1"), new("Category2", "Second item", ScriptFieldKind.Item), F("Quantity2", "How many of it", def: "1"),
                    new("Category3", "Makes", ScriptFieldKind.Item), F("Quantity3", "How many", def: "1"), F("Missing", "Said when something is missing (optional)", ScriptFieldKind.Text) }, "{Category} + {Category2} -> {Category3}"),

        // ---- Ultima 6 projects only: the keyboard (Engine/U6Keys.cs) ----
        new(EventCommandType.U6AskKey, "Ask For Key", Ultima6Tab, "Keyboard", "The event waits for the player to press a key (the text area says so), and that key does this action from now on - kept for good, through new games and loads. A key can be held with Ctrl, Shift or Alt. The Cancel key: no change (\"last command succeeded\" is false).",
            new[] { Choice("Action", "The action", U6Keys.ActionNames), Choice("IfUsed", "If another action has that key", "Swap", "Fail") }, "{Action}"),
        new(EventCommandType.U6SetKey, "Set Key", Ultima6Tab, "Keyboard", "This key does this action from now on - kept for good, through new games and loads.",
            new[] { Choice("Action", "The action", U6Keys.ActionNames), Choice("Key", "The key", U8Keys.BindableWords), Choice("With", "Held with", new[] { "Nothing" }.Concat(U8Keys.HeldWith).ToArray()), Choice("IfUsed", "If another action has that key", "Swap", "Fail") }, "{Action}: {Key}"),
        new(EventCommandType.U6GetKeyName, "Get Key Name", Ultima6Tab, "Keyboard", "The name of an action's key, as words, into a variable (for a Show Text: \"Press B to begin combat\").",
            new[] { Choice("Action", "The action", U6Keys.ActionNames), Var() }, "{Action} into {Variable}"),
        new(EventCommandType.U6ResetKeys, "Reset Keys", Ultima6Tab, "Keyboard", "Forgets what the player changed: an action, or every key, is back to the keys in System Settings > Ultima 6.",
            new[] { Choice("Action", "Which", new[] { "Every key" }.Concat(U6Keys.ActionNames).ToArray()) }, "{Action}"),

        new(EventCommandType.U6ShowHidePiece, "Show / Hide HUD Piece", Ultima6Tab, "Screen", "Any piece of the HUD (HUD Editor) shown, hidden or toggled from now on - a button, a picture, a label, the panel's pieces. Hidden buttons can't be clicked. Kept in saves.",
            new[] { new ScriptField("Piece", "The piece (its name in the HUD Editor)", ScriptFieldKind.Text), Choice("Value", "Make it", "Shown", "Hidden", "Toggled") }, "{Piece}: {Value}"),
        new(EventCommandType.U6SetPiecePicture, "Set HUD Piece Picture", Ultima6Tab, "Screen", "A HUD piece's picture (a picture, a button, a panel, the compass...) is this sprite from now on - or a character's look: the party member the panel shows (F1, F2...), the main character, or someone - in a pose (Idle) facing a way (South), animated as their sprite is. Own picture: the HUD Editor's again. Kept in saves. Put it in a key's \"then run\" event (System Settings > Ultima 6 > The keyboard): Show member 1 - its picture follows.",
            new[] { new ScriptField("Piece", "The piece (its name in the HUD Editor)", ScriptFieldKind.Text), Choice("From", "The picture", "This sprite", "The member the panel shows - their look", "The main character's look", "Who's look (below)"), new ScriptField("Sprite", "The sprite", ScriptFieldKind.Sprite), Who("Who (for Who's look)"), new ScriptField("Pose", "Pose (a character's look)", ScriptFieldKind.Text, "Idle"), Choice("Facing", "Facing", "South", "North", "East", "West"), new ScriptField("Own", "Back to its own picture instead", ScriptFieldKind.Check, "False") }, "{Piece}: {From}"),
        new(EventCommandType.U6SetPieceText, "Set HUD Piece Text", Ultima6Tab, "Screen", "A Label's words from now on ({Name} puts a variable's value in, any formula in braces - worked out now). Kept in saves.",
            new[] { new ScriptField("Piece", "The label (its name in the HUD Editor)", ScriptFieldKind.Text), new ScriptField("Text", "Words", ScriptFieldKind.LongText) }, "{Piece} = {Text}"),
        new(EventCommandType.U6MovePiece, "Move HUD Piece", Ultima6Tab, "Screen", "A HUD piece goes to X, Y on the screen (pixels of the 320 x 200 screen; formulas). Back: to where the HUD Editor put it. Kept in saves.",
            new[] { new ScriptField("Piece", "The piece (its name in the HUD Editor)", ScriptFieldKind.Text), F("X", "X (formula)", def: "0"), F("Y", "Y (formula)", def: "0"), new ScriptField("Back", "Back to its own place instead", ScriptFieldKind.Check, "False") }, "{Piece} to ({X}, {Y})"),
        new(EventCommandType.U6HudPanel, "HUD Panel", Ultima6Tab, "Screen", "The main panel, as Savage Empire's and Martian Dreams' character picture does it: the open bag closed (back to the member's things), else the portrait and stats; or a view, a member, a carried bag opened by name. For a Character Sprite's On Activate (HUD Editor), a key's then-run event, a button.",
            new[] { Choice("Action", "Do", "Close the open bag, else switch inventory / stats", "Show the inventory", "Show the portrait and stats", "Switch inventory / stats", "Close the open bag", "Open a carried bag", "Show a member"),
                    Who("Who (Show a member; Open a carried bag: who carries it)"), F("Bag", "The bag's name (Open a carried bag)", ScriptFieldKind.Text) }, "{Action}"),
        new(EventCommandType.U6ShowHidePanel, "Show / Hide HUD Panel", Ultima6Tab, "Screen", "A custom panel (HUD Editor: any panel after the first) opened, closed or toggled - with every piece in it - as its key does. Kept in saves.",
            new[] { new ScriptField("Piece", "The panel (its name in the HUD Editor)", ScriptFieldKind.Text), Choice("Value", "Make it", "Open", "Closed", "Toggled") }, "{Piece}: {Value}"),
        new(EventCommandType.U6EnablePanelKey, "Enable Panel Key", Ultima6Tab, "Screen", "A custom panel's key (HUD Editor) opens and closes it again. Kept in saves.",
            new[] { new ScriptField("Piece", "The panel (its name in the HUD Editor)", ScriptFieldKind.Text) }, "{Piece}"),
        new(EventCommandType.U6DisablePanelKey, "Disable Panel Key", Ultima6Tab, "Screen", "A custom panel's key (HUD Editor) does nothing from now on (events can still open the panel) - till Enable Panel Key. Kept in saves.",
            new[] { new ScriptField("Piece", "The panel (its name in the HUD Editor)", ScriptFieldKind.Text) }, "{Piece}"),
        new(EventCommandType.U6ChangeHudFrame, "Change HUD Frame", Ultima6Tab, "Screen", "The HUD's frame (HUD Editor) is this sprite from now on - a dungeon's frame, a ship's. The pieces stay where they are. Kept in saves. None: the HUD Editor's own frame again.",
            new[] { new ScriptField("Sprite", "The frame", ScriptFieldKind.Sprite) }, "{SpriteName}"),
        new(EventCommandType.U6SceneBegin, "Begin Scene", Ultima6Tab, "Scenes", "A cutscene, as Ultima 6's introduction or Savage Empire's and Martian Dreams' scenes: the whole screen (the HUD hidden) or only the Game View (the HUD and its text area kept) turns this colour - black as it starts - and the world waits till End Scene. Then Scene Picture, Scene Text, Scene Wait For Key, Scene Choice, Wait.",
            new[] { Choice("Area", "Covering", "The whole screen", "The Game View"), new ScriptField("Colour", "Colour (#RRGGBB; empty: black)", ScriptFieldKind.Text) }, "{Area}"),
        new(EventCommandType.U6ScenePicture, "Scene Picture", Ultima6Tab, "Scenes", "A picture on the scene (any sprite; its frames play). X, Y from the scene's top left, in the screen's pixels; Width / Height 0: its own size. Fill: the whole scene. A name: a later Scene Picture with the same name replaces it, Scene Remove takes it away.",
            new[] { new ScriptField("Sprite", "Picture", ScriptFieldKind.Sprite), F("X", "X", def: "0"), F("Y", "Y", def: "0"), F("Width", "Width (0: its own)", def: "0"), F("Height", "Height (0: its own)", def: "0"), new ScriptField("Fill", "Fill the scene", ScriptFieldKind.Check, "False"), new ScriptField("Name", "Name (optional)", ScriptFieldKind.Text) }, "{SpriteName} at {X},{Y}"),
        new(EventCommandType.U6SceneText, "Scene Text", Ultima6Tab, "Scenes", "Words on the scene at X, Y (wrapped to the width; 0: to the edge), in a font and colour - or in the HUD's text area. {Name} puts a variable's value in (any formula in braces). A name: the same name again replaces them.",
            new[] { new ScriptField("Text", "Words", ScriptFieldKind.LongText), Choice("Where", "Where", "On the scene", "In the text area"), F("X", "X", def: "8"), F("Y", "Y", def: "8"), F("Width", "Width (0: to the edge)", def: "0"), new ScriptField("Font", "Font (empty: the game's)", ScriptFieldKind.Text), new ScriptField("Colour", "Colour (#RRGGBB; empty: the font's)", ScriptFieldKind.Text), new ScriptField("Name", "Name (optional)", ScriptFieldKind.Text) }, "{Text}"),
        new(EventCommandType.U6TitleAction, "Title Menu Action", Ultima6Tab, "Scenes", "What the title menu's choices do, for a title made as a HUD (System Settings > Title Screen > HUD): put it in a button's event. Start the game (from the title: the game begins - after the button's own scene, if it has one; in play: a fresh game), Journey Onward (the saved game; nothing if there is none), Acknowledgments (System Settings' words over the title), Introduction (the intro video).",
            new[] { Choice("Action", "Do", "Start the game", "Journey Onward (the saved game)", "Acknowledgments", "Introduction (the intro video)") }, "{Action}"),
        new(EventCommandType.U6SceneWaitKey, "Scene Wait For Key", Ultima6Tab, "Scenes", "The scene waits for any key or a click. The words (optional) first - in the text area, or on the scene at X, Y (Place on the scene... shows it), gone when the key is pressed.",
            new[] { new ScriptField("Prompt", "Words first (optional)", ScriptFieldKind.Text), Choice("Where", "Where", "In the text area", "On the scene"), F("X", "X", def: "8"), F("Y", "Y", def: "160"), new ScriptField("Font", "Font (empty: the game's)", ScriptFieldKind.Text), new ScriptField("Colour", "Colour (#RRGGBB; empty: the font's)", ScriptFieldKind.Text) }, "{Prompt}"),
        new(EventCommandType.U6SceneChoice, "Scene Choice", Ultima6Tab, "Scenes", "A question and its answers on the scene (one answer a line, as the gypsy's in Ultima 6's introduction). The player presses an answer's first letter or its number, or clicks it; its number (1, 2...) goes into the variable - then If on it.",
            new[] { new ScriptField("Question", "Question", ScriptFieldKind.LongText), new ScriptField("Choices", "Answers (one a line)", ScriptFieldKind.LongText), F("X", "X", def: "8"), F("Y", "Y", def: "120"), Var() }, "{Question}"),
        new(EventCommandType.U6SceneTypeText, "Scene Type Text", Ultima6Tab, "Scenes", "The player types words - a name - on the scene at X, Y (or in the text area with no scene up); Backspace takes a letter back, Enter keeps them in the variable. Then Change Name, say.",
            new[] { new ScriptField("Prompt", "Asking (\"Thy name: \")", ScriptFieldKind.Text), F("Letters", "Most letters", def: "16"), F("Start", "Starts as (formula)", def: "\"\""), F("X", "X", def: "8"), F("Y", "Y", def: "100"), Var() }, "{Prompt}"),
        new(EventCommandType.U6ScenePickPicture, "Scene Pick Picture", Ultima6Tab, "Scenes", "The pictures of a sprite group (a Portraits group, say) one at a time at X, Y: Left / Right to look, Enter or a click to pick. Its number (1, 2...) goes into the variable; Portrait ticked: it is Who's portrait at once.",
            new[] { new ScriptField("Group", "Sprite group", ScriptFieldKind.Text), new ScriptField("Prompt", "Words under it", ScriptFieldKind.Text), F("X", "X", def: "120"), F("Y", "Y", def: "40"), F("Width", "Width (0: its own)", def: "0"), F("Height", "Height (0: its own)", def: "0"), F("Start", "First shown (1...)", def: "1"), Var(), new ScriptField("Portrait", "Make it Who's portrait", ScriptFieldKind.Check, "True"), Who("Who") }, "{Group}"),
        new(EventCommandType.U6SceneDistributePoints, "Scene Distribute Points", Ultima6Tab, "Scenes", "Points to spread over stats (their names, one a line: Strength, Dexterity, Intelligence, or your own): Up / Down a stat, Left / Right take or give a point, each between its least and most; Enter when done (with All spent ticked: only when none are left). The stats are Who's from then on; the points left go into a variable if given. Points is a formula - a global variable like StartPoints.",
            new[] { Who("Who"), F("Points", "Points (formula: StartPoints, 20...)", def: "20"), new ScriptField("Stats", "Stats (one a line)", ScriptFieldKind.LongText, "Strength\nDexterity\nIntelligence"), F("Least", "Least each", def: "1"), F("Most", "Most each (0: no limit)", def: "30"), new ScriptField("SpendAll", "All must be spent", ScriptFieldKind.Check, "True"), new ScriptField("Prompt", "Title (optional)", ScriptFieldKind.Text), F("X", "X", def: "8"), F("Y", "Y", def: "100"), new ScriptField("LeftVariable", "Points left into (optional)", ScriptFieldKind.Variable) }, "{Points} over {Stats}"),
        new(EventCommandType.U6SetGender, "Set Gender", Ultima6Tab, "Party", "Someone is male or female from now on (Character Editor's Gender) - or by a variable: 1 male, 2 female (a Scene Choice's answer).",
            new[] { Who("Who"), Choice("Gender", "Gender", "Male", "Female", "By the variable (1 male, 2 female)"), Var("Variable", "The variable") }, "{Who}: {Gender}"),
        new(EventCommandType.U6SceneRemove, "Scene Remove", Ultima6Tab, "Scenes", "Takes a picture or words away by their name; no name: everything (the scene's colour stays).",
            new[] { new ScriptField("Name", "Name (empty: everything)", ScriptFieldKind.Text) }, "{Name}"),
        new(EventCommandType.U6SceneEnd, "End Scene", Ultima6Tab, "Scenes", "The scene goes, the HUD and the world come back.", Array.Empty<ScriptField>(), ""),
        new(EventCommandType.U6ChangePortrait, "Change Portrait", Ultima6Tab, "Party", "Someone's portrait (their Face) is this sprite from now on - an injury, a disguise, growing older. The HUD's Portrait shows it, and talking. Kept in saves. Back to its own: the Face from the Character Editor again.",
            new[] { Who("Who"), new ScriptField("Sprite", "The new portrait", ScriptFieldKind.Sprite), new ScriptField("Own", "Back to its own instead", ScriptFieldKind.Check, "False") }, "{Who}: {SpriteName}"),
        new(EventCommandType.U6ConversationStyle, "Conversation Style", Ultima6Tab, "Conversations", "How conversations look and work from now on (kept in saves) - Ultima 6's to start with. Answers typed (Ultima 6), picked from a list (arrows, 1-9, a click) or either; keywords coloured or not, in any colour (#RRGGBB; empty: System Settings'); the portrait in the HUD's Portrait, inside the words' box, or none; the words in the HUD's text area or in a box of their own over the screen - its place and size (the screen's pixels), colour, picture, font and colour. With Back to Ultima 6's, as it starts. At the start of the game for every conversation, or at the top of one character's Talk event (and back at its end) for theirs only - with the HUD Editor and the Scene commands: Savage Empire's, Martian Dreams' or your own way.",
            new[] { Choice("Set", "Do", "Set this style", "Back to Ultima 6's"), Choice("Answers", "Answers", U6TalkStyle.Typed, U6TalkStyle.List, U6TalkStyle.Both), new ScriptField("MarkKeywords", "Colour the keywords in what they say", ScriptFieldKind.Check, "True"), new ScriptField("KeywordColour", "Keywords' colour (#RRGGBB; empty: System Settings')", ScriptFieldKind.Text),
                Choice("Portrait", "Portrait", U6TalkStyle.PortraitHud, U6TalkStyle.PortraitBox, U6TalkStyle.PortraitNone), Choice("Words", "The words", U6TalkStyle.WordsTextArea, U6TalkStyle.WordsBox),
                F("BoxX", "Box X", def: "8"), F("BoxY", "Box Y", def: "120"), F("BoxWidth", "Box width", def: "304"), F("BoxHeight", "Box height", def: "72"), new ScriptField("BoxColour", "Box colour (#RRGGBB; empty: black)", ScriptFieldKind.Text), new ScriptField("Sprite", "Box picture (optional)", ScriptFieldKind.Sprite),
                new ScriptField("Font", "Font (empty: the game's)", ScriptFieldKind.Text), new ScriptField("TextColour", "Words' colour (#RRGGBB; empty: the font's)", ScriptFieldKind.Text) }, "{Set}: {Answers}, {Words}"),
        new(EventCommandType.U6AskDirection, "Ask For Direction", Ultima6Tab, "Keyboard", "The event waits for the player to press a direction (the walking keys), as Ultima 5's Search, Push, Jimmy, Look ask \"which way?\" - the words first in the text area (\"Search-\"), then the direction's name. The square that way from the main character goes into the X and Y variables (and \"North\", \"South\", \"East\", \"West\" into the direction variable). The thing on top in that square (its handle, as Find Thing's) into the thing variable - then Thing Info, Pickup Item, Move Object, Lock / Unlock... From a variable. Succeeds only if something is there: \"last command succeeded\" is false when the square is empty. The Cancel key (Escape): nothing - \"last command succeeded\" is false.",
            new[] { new ScriptField("Prompt", "Words first (\"Search-\")", ScriptFieldKind.Text), Var("XVariable", "The square's X into"), Var("YVariable", "The square's Y into"), Var("DirVariable", "The direction into (optional)"), Var("ThingVariable", "The thing there - its handle (-1: none) into (optional)"), Check("NeedThing", "Succeeds only if something is there") }, "{XVariable}, {YVariable}"),
        new(EventCommandType.U6DungeonWall, "Dungeon Wall", Ultima6Tab, "Places", "Ultima 5's 3D dungeons: the wall on an edge between two squares - put a wall slot there (Mode > Dungeon Walls' slots: 1 to 48; 0 takes the wall away) or read which slot is there into a variable (0: none; \"last command succeeded\" is false). Which edge: between the party and the square X, Y (after Ask For Direction: TargetX, TargetY - the wall ahead of you), or a side of the square X, Y. Unlock a door: Jimmy asks the direction, Dungeon Wall reads the slot; if it is the locked door's, put the open door's slot there. A lever that opens a secret passage, a wall that closes behind you. Kept in saves.",
            new[] { Choice("Do", "Do", "Put this slot there", "Read the slot there"), F("X", "Square X", def: "TargetX"), F("Y", "Square Y", def: "TargetY"), Choice("Side", "Which edge", "Between the party and X, Y", "North of X, Y", "South of X, Y", "East of X, Y", "West of X, Y"), F("Slot", "The slot (0: no wall)", def: "0"), Var("Variable", "The slot there into (Read)") }, "{Do}: {X}, {Y} {Side}"),
        new(EventCommandType.U6SayText, "Say In Text Area", Ultima6Tab, "Keyboard", "Words into the HUD's text area, under what is there, and the event goes on at once - no box, no waiting for Enter: the game never stops (Ultima 5's \"Search-North. You find a key.\"). {Variable} and {formula} in the words are their values. Show Text instead when the player must read and press a key.",
            new[] { new ScriptField("Text", "The words ({FoundName}, {Gold + 5}...)", ScriptFieldKind.LongText) }, "{Text}"),
        new(EventCommandType.U6SetWind, "Set Wind", Ultima6Tab, "Places", "The wind blows from this way (or is calm) for so many game hours, then turns on its own again - Ultima 5's Wind Change spell (Rel Hur), a storm, a calm sea. Shown with the date (Wind:N). Ships with sails (Object Editor > Vehicle > Sails) never sail into the wind, nor at all while calm. Get Game Data Wind reads it (N ... NW, C calm).",
            new[] { Choice("Wind", "The wind", "N", "NE", "E", "SE", "S", "SW", "W", "NW", "Calm", "Its own again"), F("Hours", "For how many game hours", def: "3") }, "{Wind}"),
        new(EventCommandType.U6FireMissile, "Fire Missile", Ultima6Tab, "Places", "A Projectile object (Object Editor > Projectile: its damage, speed, range, explosion) fired from someone toward a square - straight that way, hitting the first thing in its path. Ultima 5's frigate cannons (Fire: Ask For Direction, then Fire Missile the cannon ball toward TargetX, TargetY), an arrow trap, a catapult on a wall. A cannon on the map: its By Use page - Ask For Direction, then Fire Missile from This object, the way the player chose: the ball leaves the cannon that way and hurts the first one in its path, the player too.",
            new[] { new ScriptField("Category", "The missile (a Projectile object)", ScriptFieldKind.Item),
                Choice("From", "It flies from", "Someone (Fired by, below)", "This object (a cannon, a statue - on an object's own page)"), Who("Fired by"),
                Choice("Aim", "Which way", "Toward the square X, Y", "The way the player chose (Ask For Direction just before)"),
                F("X", "Toward square X", def: "TargetX"), F("Y", "Toward square Y", def: "TargetY") }, "{Category} toward {X}, {Y} - {From}, {Aim}"),
        new(EventCommandType.U6ShowMapView, "Show Map View", Ultima6Tab, "Places", "The map the party is on, drawn small from its own tiles (each square its tile shrunk), the whole map on the screen, the party marked with a red cross - Ultima 5's gem (View), a crystal ball. Enter, Space or Escape puts it away. A map object (Object Editor > Map) shows a picture you drew instead.",
            new[] { Check("MarkParty", "Mark where the party is", true), Choice("Area", "What it shows", "The whole map", "Around the party (Peer)"),
                F("Size", "Around the party: squares across", def: "64", help: "Ultima 6's Peer: the land around the party, a square of this many squares across, centred on them") }, "Map View {Area}"),
        new(EventCommandType.ChangeMovement, "Change Movement", World, "Characters", "How a character gets about, changed in play: walks (Land), swims (Sea), flies (Air - over trees, walls and water, up in the air), stays put (Stationary) or drifts through everything (Ghost). It keeps its health, its things - and a Character Kit creature its body and parts. A dragon stuck in a corridor: Change Movement to Air, Step Toward a square, Change Movement back to Land.",
            new[] { Who("Character"), Choice("Movement", "Moves by", "Land", "Sea", "Air", "Stationary", "Ghost") }, "{Who}: {Movement}"),
        new(EventCommandType.KitGrow, "Grow", KitTab, "The body", "The Character Kit creature running this event grows: its trail body longer by Amount segments (it fills in as it moves - it ate something), or Amount more of one of its parts (by the part's name in its kit) on free squares near it. On Part Grown runs.",
            new[] { Choice("What", "What grows", "Body segments", "A part"), F("Amount", "How many", def: "1"), F("Part", "The part's name (A part)", ScriptFieldKind.Text) }, "Grow {Amount} {What} {Part}"),
        new(EventCommandType.KitShorten, "Shorten", KitTab, "The body", "The creature running this event loses Amount trail segments from its tail, or Amount of one of its parts (by name; none given: any).",
            new[] { Choice("What", "What goes", "Body segments", "A part"), F("Amount", "How many", def: "1"), F("Part", "The part's name (A part)", ScriptFieldKind.Text) }, "Shorten {Amount} {What} {Part}"),
        new(EventCommandType.KitSetLength, "Set Length", KitTab, "The body", "The creature's trail body is now this many segments (longer: it fills in as it moves; shorter: the tail goes at once).",
            new[] { F("Length", "Segments", def: "6") }, "Length {Length}"),
        new(EventCommandType.KitStepToward, "Step Toward", KitTab, "Moving", "The creature walks toward a target - the main character, the nearest character with a name (food, prey), or a square - a number of steps (0: all the way, beside it). Its body follows. Seek food: Step Toward the nearest \"Rat\".",
            new[] { Choice("Target", "Toward", "The main character", "The nearest character named", "The square X, Y"), F("Name", "Its name (nearest character named)", ScriptFieldKind.Text), F("X", "Square X", def: "0"), F("Y", "Square Y", def: "0"), F("Steps", "Steps (0: all the way)", def: "0") }, "Step toward {Target} {Name}"),
        new(EventCommandType.KitStepAway, "Step Away", KitTab, "Moving", "The creature moves away from a target a number of steps (flees, keeps its distance).",
            new[] { Choice("Target", "Away from", "The main character", "The nearest character named", "The square X, Y"), F("Name", "Its name (nearest character named)", ScriptFieldKind.Text), F("X", "Square X", def: "0"), F("Y", "Square Y", def: "0"), F("Steps", "Steps", def: "3") }, "Step away from {Target} {Name}"),
        new(EventCommandType.KitFaceTarget, "Turn To Face", KitTab, "Moving", "The creature turns to face the main character (its glued parts turn with it, where they fit).",
            Array.Empty<ScriptField>(), "Turn to face the main character"),
        new(EventCommandType.KitStrike, "Attack With Part", KitTab, "Fighting", "The creature - or one of its parts, by name - strikes the main character now if in reach (a claw, a tail swipe). Nothing in reach: the last command fails (Advanced If > Last command succeeded).",
            new[] { F("Part", "The part's name (none: the leader)", ScriptFieldKind.Text) }, "Attack with {Part}"),
        new(EventCommandType.KitPullPush, "Pull / Push Target", KitTab, "Fighting", "The main character is dragged toward the creature (a tentacle, a vine) or thrown back from it, square by square while the squares are free.",
            new[] { Choice("Way", "Which way", "Pull toward it", "Push away"), F("Cells", "Squares", def: "1") }, "{Way} {Cells}"),
        new(EventCommandType.KitHidePart, "Hide Part", KitTab, "The body", "One of the creature's parts (by name; none given: every part) hides - unseen, it doesn't strike (a tentacle under the waves, a root in the ground).",
            new[] { F("Part", "The part's name (none: all)", ScriptFieldKind.Text) }, "Hide {Part}"),
        new(EventCommandType.KitShowPart, "Show Part", KitTab, "The body", "One of the creature's hidden parts (by name; none given: every part) comes out. On Part Emerges runs.",
            new[] { F("Part", "The part's name (none: all)", ScriptFieldKind.Text) }, "Show {Part}"),
        new(EventCommandType.KitSetAi, "Set AI", KitTab, "Fighting", "Who runs the creature from now on: the engine's AI (with its kit's rules), mixed (the engine, with its events stepping in), or its events alone (Each Turn runs it).",
            new[] { Choice("Ai", "AI", "Engine", "Mixed", "Events") }, "AI: {Ai}"),
        new(EventCommandType.KitTint, "Tint Creature", KitTab, "Looks", "The whole creature (head, body, parts) takes a colour - red with rage, pale, see-through - or flashes it a moment; Reset brings its own colours back.",
            new[] { Choice("How", "How", "Tint", "Flash", "See-through", "Reset"), F("Color", "Colour (#RRGGBB)", ScriptFieldKind.Text, def: "#FF4040"), F("Ms", "Flash: how long (ms)", def: "400") }, "{How} {Color}"),
        new(EventCommandType.U6WizardEye, "Wizard Eye", Ultima6Tab, "Places", "Ultima 6's Wizard Eye (a crystal ball): the view leaves the party and becomes an eye the player moves with the walking keys - through walls, doors and water, seeing everyone and everything, even in the dark - never further than Range squares from where it started; each step is a move, and after Moves (or Escape) the view comes back to the party. The commands after it wait till then. Built from the same pieces you can use yourself: Move Camera holds the view (and lights it, as a cutscene), Ask For Direction gives a step - see the tutorial.",
            new[] { F("Range", "How far it may go (squares from the party)", def: "20"), F("Moves", "How many moves", def: "25") }, "Wizard Eye {Range} squares, {Moves} moves"),
        new(EventCommandType.U6RunEventHere, "Run Event Here", Ultima6Tab, "Places", "Sets off the map event on a square - its pages whose trigger is By Run Event Here (and Always pages), with the main character as who set it off. Walking onto such a square does nothing: only this command does it - Ultima 5's Enter (E on a town's square: its page Change Map to the town), Klimb (K on a ladder: Teleport a floor up), a lever pulled from beside it. Which square: the party's own, or X, Y (after Ask For Direction: TargetX, TargetY). No event there, or none of its pages could run: \"last command succeeded\" is false (\"Not here.\").",
            new[] { Choice("Where", "Which square", "The party's square", "The square X, Y"), F("X", "Square X", def: "TargetX"), F("Y", "Square Y", def: "TargetY") }, "{Where}"),
        new(EventCommandType.U6DoVerb, "Do Verb", Ultima6Tab, "Keyboard", "Starts one of the game's verbs, as its key or its HUD button does: Rest (Ultima 5's Hole up: the hours asked, the party camps), Talk, Look, Attack, Get, Drop, Move, Use (each asks its direction or thing), Cast (the spellbook), Combat (combat on / off). The event goes on at once.",
            new[] { Choice("Verb", "The verb", "Rest", "Talk", "Look", "Attack", "Get", "Drop", "Move", "Use", "Cast", "Combat") }, "{Verb}"),
        new(EventCommandType.U6PlayAnimScene, "Play Animation Scene", Ultima6Tab, "Scenes", "A cutscene made of pictures (Tools > Animation Scenes: a picture a frame, each with how long it shows and a sound) over the whole screen or the Game View; the event goes on when it ends. A key or a click skips it, if ticked. Over a scene already up (Begin Scene) it plays on it and the scene stays; otherwise the screen comes back after it. The Apple IIgs plays the same, read from the disk (only what changes from frame to frame is kept).",
            new[] { new ScriptField("Sprite", "The scene (Tools > Animation Scenes)", ScriptFieldKind.Sprite), Choice("Area", "Where", "The whole screen", "The Game View"), Check("Skip", "A key or a click skips it", true) }, "{SpriteName}"),
        new(EventCommandType.U6EnterCave, "Enter Cave", Ultima6Tab, "Places", "A cave mouth, as Ultima 6's caves and dungeons (Nuvie's enter_dungeon): put it on the mouth's cell in a By Enter event (the Map Editor does it for you: double-click the cave mouth's flashing ?). Only the party's leader goes in - anyone else walks over it. Not in solo mode (\"Not in solo mode.\"); not aboard a ship or a balloon; off a horse first (it stays outside). Its name is said (by a party member, as Shamino says \"dungeon Deceit\" - only if they are in the party and alive; or the words alone), then the whole party is at the destination, round the leader. The way out: Enter Cave on a cell inside, leading back - or a ladder.",
            new[] { new("World", "Into the map (empty: this map)", ScriptFieldKind.World), new("X", "Where you arrive", ScriptFieldKind.Spot), new("Name", "Its name, said as you go in (empty: nothing said)", ScriptFieldKind.Text), Check("BySomeone", "Said by a party member"), new("Speaker", "Who says it", ScriptFieldKind.Who) }, "{WorldName} ({X}, {Y})"),
        new(EventCommandType.U6SetCombatMode, "Set Combat Mode", Ultima6Tab, "Party", "A party member's combat mode, as clicking it in the panel: Command (the player moves them on their own turn in turn-by-turn combat), Front, Rear, Flank, Berserk, Retreat, Assault. The avatar is always Command (anything else: \"last command succeeded\" is false).",
            new[] { Who("Who"), Choice("Mode", "Mode", "Command", "Front", "Rear", "Flank", "Berserk", "Retreat", "Assault") }, "{Who}: {Mode}"),
        new(EventCommandType.U6RiseLevel, "Rise A Level", Ultima6Tab, "Levels", "Your leveling, your way: someone (or every party member) goes up a level - with these stat points (formulas: 0, 3, Random(1,3)...) and these hit points back. Only if earned: nothing happens unless they have the experience (\"last command succeeded\" is false - a crystal that stays dark). Tell: the text area says the Words' New level / Gains. Never past the highest level or the stat limit (System Settings > Ultima 6 > Levels). Use it in When someone earns a level, a crystal's or a shrine's event, a dream on Rest - anywhere.",
            new[] { Who("Who"), new ScriptField("Party", "Every party member instead", ScriptFieldKind.Check, "False"), new ScriptField("OnlyIfEarned", "Only if earned", ScriptFieldKind.Check, "True"), F("Str", "Strength +", def: "0"), F("Dex", "Dexterity +", def: "0"), F("Int", "Intelligence +", def: "0"), F("Hits", "Hit points back (empty: a level's)", def: ""), new ScriptField("Tell", "Tell it in the text area", ScriptFieldKind.Check, "True"), new ScriptField("NotReady", "Words when no one is ready (empty: nothing)", ScriptFieldKind.Text) }, "{Who}"),
        new(EventCommandType.U6RunLevelEvent, "Run Leveling Event", Ultima6Tab, "Levels", "Runs one of the Leveling Editor's events by its name (a shrine's, a crystal's; {Variable} in the name: its value - \"Shrine of {Virtue}\"), with whoever set this event off as its Self - then this event goes on.",
            new[] { new ScriptField("Name", "The leveling event's name", ScriptFieldKind.Text) }, "{Name}"),
        new(EventCommandType.U6Meditate, "Meditate At Shrine", Ultima6Tab, "Levels", "A shortcut for Ultima 6's own way (Rise A Level does the same, any way you like) - to rise a level (put it on a shrine's event, after its mantra is said): every party member who has earned a level (more experience than 100, 200, 400 ... 6400) rises one, gets 30 more hit points at most, and the virtue's points (Honesty 3 intelligence, Compassion 3 dexterity, Valor 3 strength, Justice 1 intelligence 1 dexterity, Sacrifice 1 strength 1 dexterity, Honor 1 strength 1 intelligence, Spirituality 1 of each, Humility none - or your own numbers). Never past level 8 or a stat of 30. No one ready: \"last command succeeded\" is false. Not used when System Settings > Ultima 6 has Ultima 7 leveling on.",
            new[] { Choice("Virtue", "The shrine's virtue", U6Leveling.Shrines.Select(s => s.Virtue).Append("My own (below)").ToArray()), F("Str", "My own: strength", def: "0"), F("Dex", "My own: dexterity", def: "0"), F("Int", "My own: intelligence", def: "0") }, "{Virtue}"),

        // ---- Ultima 8 projects only: the keyboard (Engine/U8Keys.cs) ----
        new(EventCommandType.U8AskKey, "Ask For Key", Ultima8Tab, "Keyboard", "The event waits for the player to press a key, and that key does this action from now on - kept for good, through new games and loads. %key... on a paperdoll shows the waiting words meanwhile. A key can be held with Ctrl, Shift or Alt. The Cancel key: no change (\"last command succeeded\" is false).",
            new[] { Choice("Action", "The action", U8Keys.ActionNames), Choice("IfUsed", "If another action has that key", "Swap", "Fail") }, "{Action}"),
        new(EventCommandType.U8SetKey, "Set Key", Ultima8Tab, "Keyboard", "This key does this action from now on - kept for good, through new games and loads.",
            new[] { Choice("Action", "The action", U8Keys.ActionNames), Choice("Key", "The key", U8Keys.BindableWords), Choice("With", "Held with", new[] { "Nothing" }.Concat(U8Keys.HeldWith).ToArray()), Choice("IfUsed", "If another action has that key", "Swap", "Fail") }, "{Action}: {Key}"),
        new(EventCommandType.U8GetKeyName, "Get Key Name", Ultima8Tab, "Keyboard", "The name of an action's key, as words, into a variable (for a Show Text: \"Press Space to jump\").",
            new[] { Choice("Action", "The action", U8Keys.ActionNames), Var() }, "{Action} into {Variable}"),
        new(EventCommandType.U8ResetKeys, "Reset Keys", Ultima8Tab, "Keyboard", "Forgets what the player changed: an action, or every key, is back to the keys in System Settings > Ultima 8.",
            new[] { Choice("Action", "Which", new[] { "Every key" }.Concat(U8Keys.ActionNames).ToArray()) }, "{Action}"),

        new(EventCommandType.U8BuildUpStat, "Build Up Stat", Ultima8Tab, "Stats", "Adds points toward a stat, when System Settings > Ultima 8 has Stats grow by use on: each time a chance of a gain, certain at the points set there. In Ultima 8 Intelligence grows only this way: reading, a teacher, a spell learned.",
            new[] { Who(), Choice("Stat", "Stat", "Intelligence", "Strength", "Dexterity"), F("Points", "Points (formula)", def: "5") }, "{Who}: {Points} toward {Stat}"),

        new(EventCommandType.U8MovePlatform, "Move Platform", Ultima8Tab, "World", "A placed thing goes up or down, carrying whatever is on it - things and people. Below 0 goes down.",
            new[] { new("Thing", "Platform", ScriptFieldKind.Thing), F("Lifts", "Lifts (below 0: down)", def: "4"), F("Seconds", "Over (seconds)", def: "2"), Check("Wait", "The event waits till it stops", true) }, "{Thing} by {Lifts}"),
        new(EventCommandType.U8WeightOn, "Weight On", Ultima8Tab, "World", "How much lies on a placed thing, into a variable: objects, containers and whoever stands on it (their Body weight). A pressure plate. Advance IF has it too: Weight on an object.",
            new[] { new("Thing", "Thing", ScriptFieldKind.Thing), Var() }, "{Variable} = weight on {Thing}"),
        new(EventCommandType.U8FlipScreen, "Flip Screen", Ultima8Tab, "Screen", "The world turns upside down over a time, or back (Ultima 8's inverter). The event waits for it.",
            new[] { Choice("Value", "Turn it", "The other way", "Upside down", "Right way up"), F("Seconds", "Over (seconds)", def: "1") }, "{Value}"),
        new(EventCommandType.U8Speak, "Speak", Ultima8Tab, "Screen", "Words over a character's head with their voice: a sound from the Sound list, for as long as you say.",
            new[] { Who(), F("Value", "Words", ScriptFieldKind.Words), new("SoundId", "Voice (a sound)", ScriptFieldKind.Sound), F("Seconds", "Stays (seconds)", def: "3"), Check("Wait", "The event waits") }, "{Who}: {Value}"),
        new(EventCommandType.U8ReadingScreen, "Reading Screen", Ultima8Tab, "Screen", "A picture with words on it in the middle of the screen: a scroll, a plaque, a gravestone. A click or a key closes it; the event waits, the world goes on.",
            new[] { new("SpriteGroup", "Picture", ScriptFieldKind.Sprite), F("Value", "Words", ScriptFieldKind.Words) }, "{Value}"),
        new(EventCommandType.U8Keypad, "Keypad", CrusaderTab, "Crusader", "A keypad: the player presses digits and OK. The code matched: Last command succeeded is true. The event waits.",
            new[] { F("Code", "The code (formula)", def: "1234"), F("Prompt", "Words above it", ScriptFieldKind.Text), Var("Variable", "What was typed, into (optional)") }, "code {Code}"),
        new(EventCommandType.U8Computer, "Computer", CrusaderTab, "Crusader", "Words typed out on a computer screen, a letter at a time. A click shows them all, the next goes on. The event waits.",
            new[] { F("Value", "Words", ScriptFieldKind.Words), F("MsPerLetter", "Milliseconds a letter", def: "30") }, "{Value}"),
        new(EventCommandType.U8Recharge, "Recharge", CrusaderTab, "Crusader", "Health or Mana fills up over time, until full or the seconds run out: a charger, a healing station. The event waits; the character stands there.",
            new[] { Who(), Choice("Stat", "What", "Mana", "Health"), F("PerSecond", "A second", def: "5"), F("Seconds", "At most (seconds)", def: "20") }, "{Who}: {Stat}"),
        new(EventCommandType.U8ControlCharacter, "Control Character", CrusaderTab, "Crusader", "The player controls another character - any, a party member or not (a robot, a guard taken over): the keys and the mouse move it, it fights, it opens its inventory. The main character stays where they stood. Return Control gives the main character back.",
            new[] { Who("Who the player controls"), Check("Lock", "The player can't switch away with the keys (only Return Control)", true) }, "{Who}"),
        new(EventCommandType.U8ReturnControl, "Return Control", CrusaderTab, "Crusader", "The player controls the main character again; the one controlled stays where it is and goes back to its own day (or follows, if in the party).", Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.U8Alarm, "Alarm", CrusaderTab, "Crusader", "Everyone of a faction within reach goes for someone. Those who surrendered don't.",
            new[] { new("Faction", "Faction", ScriptFieldKind.Faction), Who("Goes for"), F("Cells", "Within (map cells)", def: "30") }, "{Faction} go for {Who}"),

        // ---- Vehicles (Map Editor > Vehicles tab) ----
        new(EventCommandType.DriveVehicle, "Drive Vehicle", World, "Vehicles", "Puts the main player at the controls of a vehicle (the copy of it nearest them): the direction keys drive it, as if they had taken the controls themselves - no deed asked. A flying one takes off.",
            new[] { new ScriptField("Vehicle", "Vehicle", ScriptFieldKind.Vehicle) }, "{VehicleName}"),
        new(EventCommandType.StopDriving, "Stop Driving", World, "Vehicles", "Takes the controls from the player. A flying vehicle comes down - if the ground under it is clear and level; otherwise it stays up.", Array.Empty<ScriptField>(), "", HasWindow: false),
        new(EventCommandType.TravelVehicle, "Travel Vehicle", World, "Vehicles", "The vehicle goes to a spot by itself (Final Fantasy's airship): everyone aboard can walk about it, talk and open things on the way. A flying one takes off, flies over everything and lands there if it can. Blocked on the way, it stops.",
            new[] { new ScriptField("Vehicle", "Vehicle", ScriptFieldKind.Vehicle), new("X", "To (its middle there)", ScriptFieldKind.Spot), Check("Wait", "The event waits till it gets there", true) }, "{VehicleName} to ({X}, {Y})"),
        new(EventCommandType.SetVehicleSpeed, "Set Vehicle Speed", World, "Vehicles", "How fast a vehicle goes from now on, in map cells a second (walking is about 3) - a dashboard's gas pedal or gear buttons. 0 = its own speed (Vehicles tab > Settings).",
            new[] { new ScriptField("Vehicle", "Vehicle", ScriptFieldKind.Vehicle), F("Speed", "Speed (map cells a second, formula)", def: "5") }, "{VehicleName}: {Speed}"),

        // ---- 12. Testing helpers ----
        new(EventCommandType.DebugLog, "Debug Log", Loops, "Testing", "Writes a line into the Game Test log (F9 shows it) - with values: \"i = \" + i. A built game ignores it.",
            new[] { F("Value", "Line (formula)", def: "\"Here\"") }, "{Value}"),
        new(EventCommandType.PauseHere, "Pause Here", Loops, "Testing", "Stops the event here in Game Test and shows every variable, text, array and grid; Continue goes on. A built game ignores it.",
            Array.Empty<ScriptField>(), "", HasWindow: false),
    };

    private static readonly Dictionary<EventCommandType, ScriptCommandSpec> ByType = All.ToDictionary(s => s.Type);

    public static ScriptCommandSpec? Of(EventCommandType type) => ByType.TryGetValue(type, out var spec) ? spec : null;

    public static bool IsScript(EventCommandType type) => ByType.ContainsKey(type);

    public static ScriptBlockRole RoleOf(EventCommandType type) => ByType.TryGetValue(type, out var spec) ? spec.Role : ScriptBlockRole.None;

    public static bool IsLoopOpener(EventCommandType type) => type is EventCommandType.While or EventCommandType.RepeatTimes or EventCommandType.ForEach;

    /// <summary>The End line that closes an opener.</summary>
    public static EventCommandType? CloserOf(EventCommandType type) => type switch
    {
        EventCommandType.While => EventCommandType.EndWhile,
        EventCommandType.RepeatTimes => EventCommandType.EndRepeat,
        EventCommandType.ForEach => EventCommandType.EndForEach,
        EventCommandType.SelectCase => EventCommandType.EndSelect,
        _ => null
    };

    public static EventCommandType? OpenerOf(EventCommandType type) => type switch
    {
        EventCommandType.EndWhile => EventCommandType.While,
        EventCommandType.EndRepeat => EventCommandType.RepeatTimes,
        EventCommandType.EndForEach => EventCommandType.ForEach,
        EventCommandType.EndSelect => EventCommandType.SelectCase,
        _ => null
    };
}
