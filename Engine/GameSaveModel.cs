using System.Text.Json;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// One saved game - everything a game in progress has changed from the
/// project: the map as it is now (what's where, doors, objects' own states,
/// the main character's spot as its Start Position), every character
/// (inventory, stats, party), containers, factions, the clock, variables,
/// hunger and ailments, and which event pages have already fired (so a
/// once-only cutscene stays done). Loading builds the game from it the way
/// a new game is built from the project. What's under way the instant it's
/// saved - a walk, a fight, a script - isn't kept; Exult likewise refuses to
/// save mid-script.
/// </summary>
public class GameSaveData
{
    public const int CurrentFormat = 1;

    public int Format { get; set; } = CurrentFormat;
    public MapData Map { get; set; } = new();
    public CharacterDatabase Characters { get; set; } = new();
    public ContainerDatabase Containers { get; set; } = new();
    public FactionDatabase Factions { get; set; } = new();

    public int Day { get; set; }
    public int Hour { get; set; }
    public int Minute { get; set; }
    public int Ticks { get; set; }

    /// <summary>The main character's exact spot and facing (the map's Start Position holds the cell and floor).</summary>
    public double PlayerPixelX { get; set; }
    public double PlayerPixelY { get; set; }
    public int PlayerLift { get; set; }
    public SpriteDirection PlayerFacing { get; set; } = SpriteDirection.South;
    public bool CombatMode { get; set; }
    /// <summary>Ultima 5: on a combat map - where the party goes back to and the foes' homes (U6GameWindow.U5Combat.cs).</summary>
    public U5CombatReturn? CombatReturn { get; set; }
    /// <summary>Ultima 5: after an escape, the turns before the foe can start the fight again.</summary>
    public int FleeGrace { get; set; }
    /// <summary>Ultima 5's 3D dungeons: which way the party looks (0 north, 1 east, 2 south, 3 west).</summary>
    public int DungeonFacing { get; set; }
    /// <summary>Set Wind: the wind set (null: its own) and the game hour it lasts till.</summary>
    public string? WindSet { get; set; }
    public long WindSetUntilHour { get; set; }
    /// <summary>Ultima 8: the character the player controls (its place in the game's character list), -1: the main character. The save itself is written as if the main character were controlled.</summary>
    public int ControlledCharacterIndex { get; set; } = -1;
    public bool ControlLocked { get; set; }
    /// <summary>Ultima 6: the HUD's frame changed by Change HUD Frame (null: the HUD Editor's own).</summary>
    public SpriteLink? U6HudFrame { get; set; }
    /// <summary>Ultima 6: the HUD's pieces as the HUD commands left them (shown, place, picture, words, a panel's key).</summary>
    public List<U6HudPieceState>? U6HudPieces { get; set; }
    /// <summary>Ultima 6: the Conversation Style in use (null: Ultima 6's).</summary>
    public U6TalkStyle? U6TalkStyle { get; set; }

    /// <summary>Variables and switches, as the running game holds them (by name).</summary>
    public Dictionary<string, double> Variables { get; set; } = new();
    /// <summary>Text variables, arrays, grids and self switches (script commands). Older saves have none.</summary>
    public SavedScriptData? Script { get; set; }
    /// <summary>Change Book Content: (book, page, frame) -> text.</summary>
    public List<SavedBookContent> BookContents { get; set; } = new();
    /// <summary>Change Book Settings: (book, field) -> value.</summary>
    public List<SavedBookSetting> BookSettings { get; set; } = new();
    /// <summary>Books read at least once (By After Read Item, "has been read").</summary>
    public List<int> ReadBooks { get; set; } = new();

    public List<SavedVitals> Vitals { get; set; } = new();
    public List<SavedFiredPage> FiredPages { get; set; } = new();
    /// <summary>The other worlds visited, as they were left (by world id) - Map is the world the party is in. Older saves have none.</summary>
    public Dictionary<int, MapData> WorldStates { get; set; } = new();
    public WeatherSettings? Weather { get; set; }
}

public class SavedBookContent
{
    public int BookId { get; set; }
    public int PageIndex { get; set; }
    public int FrameId { get; set; }
    public string Text { get; set; } = string.Empty;
}

public class SavedBookSetting
{
    public int BookId { get; set; }
    public string Field { get; set; } = string.Empty;
    public string Value { get; set; } = string.Empty;
}

/// <summary>A character's hunger, ailments and the time left on them.</summary>
public class SavedVitals
{
    /// <summary>How cold and how hot it is, 0-63 (Exult's temperature).</summary>
    public int Cold { get; set; }
    public int Heat { get; set; }
    public int CharacterId { get; set; }
    /// <summary>Which of the save's characters (a copy of a character placed more than once has its own); -1 = the first with CharacterId.</summary>
    public int CharacterIndex { get; set; } = -1;
    public int Food { get; set; }
    public int Ailments { get; set; }
    public double PoisonRemainingMs { get; set; }
    public double SleepRemainingMs { get; set; }
    public double ParalyzeRemainingMs { get; set; }
    public double CharmRemainingMs { get; set; }
    public double CurseRemainingMs { get; set; }
    public double InvisibleRemainingMs { get; set; }
    public double ProtectedRemainingMs { get; set; }
    public double FeignRemainingMs { get; set; }
    public int BuiltStrength { get; set; }
    public int BuiltDexterity { get; set; }
    public int BuiltIntelligence { get; set; }
    public int U8Hunger { get; set; }
    public double HealClockMs { get; set; }
    public int FeignSoundId { get; set; } = -1;
    /// <summary>Dead, and rising after this long (Getting back up).</summary>
    public double RiseRemainingMs { get; set; }
    public bool Dead { get; set; }
    public bool Unconscious { get; set; }
}

/// <summary>How many times one event page has fired: its owner ("Event:3", "Character:2", "Book:5", "Container:1", "Object:12" - a placed object's instance) and its place in the owner's pages.</summary>
public class SavedFiredPage
{
    public string Owner { get; set; } = string.Empty;
    public int PageIndex { get; set; }
    public int Count { get; set; }
}

/// <summary>A save as the Save/Load screen lists it.</summary>
public class SaveSlotInfo
{
    public string Folder { get; set; } = string.Empty;
    public string Name { get; set; } = string.Empty;
    public DateTime SavedAtUtc { get; set; }
    /// <summary>The game's own time ("Day 3, 9:15 AM").</summary>
    public string GameTime { get; set; } = string.Empty;
    public string PlayerName { get; set; } = string.Empty;
    /// <summary>The Save slot it was saved into (1, 2, 3...), or 0 for one saved from a Save list.</summary>
    public int Slot { get; set; }
    public string ScreenshotPath => Path.Combine(Folder, GameSaveStore.ScreenshotFileName);
}

/// <summary>
/// Saved games on disk: one folder per game (by project id) under the
/// player's own app data, one sub-folder per save - its listing (info.json),
/// the save itself (game.sav, encrypted with the project's key like the
/// project files) and a screenshot (shot.png). As many saves as the player
/// wants, as in Exult.
/// </summary>
public static class GameSaveStore
{
    public const string ScreenshotFileName = "shot.png";
    private const string InfoFileName = "info.json";
    private const string SaveFileName = "game.sav";
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = false };

    public static string GameFolder(Guid projectId) =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SandcastleRpgMaker", "Saves", projectId.ToString("N"));

    /// <summary>Every save of this game, newest first.</summary>
    public static List<SaveSlotInfo> List(Guid projectId)
    {
        var saves = new List<SaveSlotInfo>();
        string root = GameFolder(projectId);
        if (!Directory.Exists(root)) return saves;
        foreach (var folder in Directory.EnumerateDirectories(root))
        {
            try
            {
                string infoPath = Path.Combine(folder, InfoFileName);
                if (!File.Exists(infoPath) || !File.Exists(Path.Combine(folder, SaveFileName))) continue;
                var info = JsonSerializer.Deserialize<SaveSlotInfo>(File.ReadAllText(infoPath), JsonOptions);
                if (info is null) continue;
                info.Folder = folder;
                saves.Add(info);
            }
            catch { /* a broken save is left out of the list */ }
        }
        return saves.OrderByDescending(s => s.SavedAtUtc).ToList();
    }

    /// <summary>Writes a save - into <paramref name="overwrite"/>'s folder, or a new one. The screenshot is PNG bytes (or null).</summary>
    /// <param name="progress">Told how far it is (0 to 1) after each step - the progress paperdoll.</param>
    public static SaveSlotInfo Write(Guid projectId, GameSaveData data, SaveSlotInfo info, byte[]? screenshotPng, SaveSlotInfo? overwrite, Action<double>? progress = null)
    {
        string folder = overwrite?.Folder ?? Path.Combine(GameFolder(projectId), $"save_{DateTime.UtcNow:yyyyMMdd_HHmmss_fff}");
        Directory.CreateDirectory(folder);
        string json = JsonSerializer.Serialize(data, JsonOptions);
        progress?.Invoke(0.35); // put into words
        string temp = Path.Combine(folder, SaveFileName + ".saving");
        ProjectContainer.Save(temp, projectId, json);
        File.Move(temp, Path.Combine(folder, SaveFileName), overwrite: true);
        progress?.Invoke(0.8); // locked and on the disk
        if (screenshotPng is not null) File.WriteAllBytes(Path.Combine(folder, ScreenshotFileName), screenshotPng);
        progress?.Invoke(0.9);
        info.Folder = folder;
        File.WriteAllText(Path.Combine(folder, InfoFileName), JsonSerializer.Serialize(info, JsonOptions));
        progress?.Invoke(1);
        return info;
    }

    /// <param name="progress">Told how far it is (0 to 1) after each step - the progress paperdoll.</param>
    public static GameSaveData Read(Guid projectId, SaveSlotInfo save, Action<double>? progress = null)
    {
        string json = ProjectContainer.Load(Path.Combine(save.Folder, SaveFileName), projectId);
        progress?.Invoke(0.5); // read and unlocked
        var data = JsonSerializer.Deserialize<GameSaveData>(json, JsonOptions)
                   ?? throw new ProjectFileException($"The save \"{save.Name}\" couldn't be read.");
        progress?.Invoke(0.8); // understood - the game itself is set up from it next
        if (data.Format > GameSaveData.CurrentFormat)
            throw new SaveTooNewException($"The save \"{save.Name}\" was made by a newer version of this game.");
        return data;
    }

    public static void Delete(SaveSlotInfo save)
    {
        if (Directory.Exists(save.Folder)) Directory.Delete(save.Folder, recursive: true);
    }
}

/// <summary>Ultima 5's combat map (ultima5.txt item 22): the world and square the party came from, and the foes brought along.</summary>
public class U5CombatReturn
{
    public int WorldId { get; set; }
    public int X { get; set; }
    public int Y { get; set; }
    public List<U5FoeHome> Foes { get; set; } = new();
    /// <summary>Leaving: escaped (the foe stays) or won (it is gone).</summary>
    public bool Fled { get; set; }
}

/// <summary>A foe brought to a combat map: who, and where it stood.</summary>
public class U5FoeHome
{
    public int PlacementId { get; set; }
    public int CharacterId { get; set; }
    public int X { get; set; }
    public int Y { get; set; }
    public int Floor { get; set; } = 1;
}
