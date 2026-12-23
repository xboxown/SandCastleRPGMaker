using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The databases of the project open in the Map Editor, for windows that
/// need to reach across editors (the event-command dialogs listing factions
/// and characters, the Faction Editor opening the Character Editor) without
/// every host window having to pass each database along. MainWindow binds
/// it once; each read returns whatever the project holds right now, so a
/// database replaced by loading a project is never stale here.
/// </summary>
internal static class ProjectSession
{
    private static Func<FactionDatabase>? _factions;
    private static Func<CharacterDatabase>? _characters;
    private static Func<SpriteDatabase>? _sprites;
    private static Action<System.Windows.Window, int>? _openCharacterEditor;

    public static void Bind(Func<FactionDatabase> factions, Func<CharacterDatabase> characters, Func<SpriteDatabase> sprites,
        Action<System.Windows.Window, int> openCharacterEditor)
    {
        _factions = factions;
        _characters = characters;
        _sprites = sprites;
        _openCharacterEditor = openCharacterEditor;
    }

    /// <summary>The project's style (GameStyle): an Ultima 8 project's editors show what Ultima 8 adds. MainWindow sets it.</summary>
    public static Func<string>? StyleProvider;
    /// <summary>The Object Kit whose events are being edited now (its own pages, or an event in its Object Kit window): commands' Thing
    /// can be one of its pieces - "the first Mirror of this copy", wherever the copy is placed (b905). Null: none.</summary>
    public static WorldObject? EditingKit;
    public static bool IsUltima8 => StyleProvider?.Invoke() == GameStyle.Ultima8;
    /// <summary>An Ultima 6 project (Savage Empire, Martian Dreams): its HUD Editor, its own engine (Editor/U6).</summary>
    /// <summary>The Ultima 6 engine runs this project: an Ultima 6 project - or an Ultima 5 one, built on it (ultima5.txt item 2).</summary>
    public static bool IsUltima6 => StyleProvider?.Invoke() is GameStyle.Ultima6 or GameStyle.Ultima5;
    /// <summary>An Ultima 5 project (on the Ultima 6 engine, with Ultima 5's own rules on top).</summary>
    public static bool IsUltima5 => StyleProvider?.Invoke() == GameStyle.Ultima5;
    /// <summary>The project's machine (GameMachine): Ultima 6 Apple IIgs mode keeps everything inside the IIgs's limits. MainWindow sets it.</summary>
    public static Func<string>? MachineProvider;
    public static bool IsAppleIIgs => MachineProvider?.Invoke() == GameMachine.AppleIIgs;
    /// <summary>Ultima 5 Commodore 64 mode: the C64's 16 colours, its sizes (Commodore64Limits).</summary>
    public static bool IsCommodore64 => MachineProvider?.Invoke() == GameMachine.Commodore64;
    public static bool IsMega65 => MachineProvider?.Invoke() == GameMachine.Mega65;

    /// <summary>More of the project, for the schedule and event dialogs. MainWindow sets these once.</summary>
    public static Func<ResourceDatabase>? ResourcesProvider;
    public static Func<VideoDatabase>? VideosProvider;
    /// <summary>The open project's id (saved games are kept per project); null with none open.</summary>
    public static Func<Guid?>? ProjectIdProvider;
    public static VideoDatabase Videos => VideosProvider?.Invoke() ?? new VideoDatabase();
    public static Func<VariableDatabase>? VariablesProvider;
    public static Func<BookDatabase>? BooksProvider;
    public static Func<ObjectDatabase>? ObjectsProvider;
    public static Func<PoseDatabase>? PosesProvider;
    public static PoseDatabase Poses => PosesProvider?.Invoke() ?? PoseDatabase.CreateDefault();
    public static Func<ContainerDatabase>? ContainersProvider;
    /// <summary>The project's houses (Map Editor > Houses): built into each map as a game starts.</summary>
    public static Func<List<HouseTemplate>>? HousesProvider;
    public static List<HouseTemplate> Houses => HousesProvider?.Invoke() ?? new List<HouseTemplate>();
    public static Func<CurrencyDatabase>? CurrenciesProvider;
    public static CurrencyDatabase Currencies => CurrenciesProvider?.Invoke() ?? new CurrencyDatabase();
    public static Func<StatDatabase>? StatsProvider;
    public static Func<CharacterDatabase>? CharactersProvider;
    /// <summary>A picture of the map open in the Map Editor and its cell size, or null when no map is open.</summary>
    public static Func<(System.Windows.Media.Imaging.BitmapSource Picture, int TileWidth, int TileHeight, int Columns, int Rows)?>? MapSnapshotProvider;
    /// <summary>The whole open map on one floor (1-9), optionally seen inside (roofs and what's overhead left out), for the cell pickers.</summary>
    public static Func<int, bool, MapPickerPicture?>? MapFloorPictureProvider;
    /// <summary>A world's floor pictured (its Id, the floor, see inside) - for picking a spot in another world than the one open (Teleport).</summary>
    public static Func<int, int, bool, MapPickerPicture?>? WorldFloorPictureProvider;
    /// <summary>The floor the Map Editor is showing.</summary>
    public static Func<int>? MapEditorFloorProvider;
    /// <summary>The things placed on a cell of the open map (Map Editor): each one's key ("Object:{instance id}" or "Item:{category}:{item id}") and its name. Empty when no map is open.</summary>
    public static Func<int, int, List<(string Key, string Name)>>? MapThingsProvider;
    /// <summary>Where a character (by id) is placed on the open map, or null.</summary>
    public static Func<int, (int X, int Y)?>? PlacedSpotProvider;
    /// <summary>The zones of the open map (Map Editor > Mode > Zones), or null when no map is open.</summary>
    public static Func<List<MapZone>?>? ZonesProvider;
    /// <summary>A painted tile's picture from any of the open map's tilesheets (the game's tiles from a map's second, third... sheet).</summary>
    public static Func<int, System.Windows.Media.Imaging.BitmapSource?>? TileSourceProvider;
    /// <summary>The project's worlds (Maps tab), the starting world first.</summary>
    public static Func<List<MapData>>? WorldsProvider;
    /// <summary>A tile's picture by a given world's tileset (worlds can use different sheets).</summary>
    public static Func<TilesetDefinition, int, System.Windows.Media.Imaging.BitmapSource?>? WorldTileProvider;
    /// <summary>A tilesheet's whole picture and columns, by its name.</summary>
    public static Func<string, (System.Windows.Media.Imaging.BitmapSource Bitmap, int Columns)?>? SheetProvider;
    /// <summary>The names events go by (map events, objects, books, containers, characters) - for "Event executed".</summary>
    public static Func<List<string>>? EventNamesProvider;
    /// <summary>The project's System Settings.</summary>
    public static Func<SystemSettings>? SettingsProvider;
    /// <summary>Saves the open project now (as File > Save Project) - true if it was saved. An integrated sprite's changes kept (SpriteFrameEditorWindow).</summary>
    public static Func<bool>? SaveProjectNow;
    /// <summary>System Settings > Sounds: one opening sound for every paperdoll - each one's own picker is then greyed out.</summary>
    public static bool PaperdollSoundIsGlobal => SettingsProvider?.Invoke()?.Sounds.PaperdollOpenSoundEnabled == true;
    public const string PaperdollSoundIsGlobalTip = "System Settings > Sounds > Paperdoll open sound is ticked: every paperdoll uses that one.";

    public static FactionDatabase Factions => _factions?.Invoke() ?? new FactionDatabase();
    public static CharacterDatabase Characters => _characters?.Invoke() ?? new CharacterDatabase();
    public static SpriteDatabase Sprites => _sprites?.Invoke() ?? new SpriteDatabase();

    /// <summary>Opens the Character Editor (modal, over <paramref name="owner"/>) with that character selected.</summary>
    public static void OpenCharacterEditor(System.Windows.Window owner, int characterId) => _openCharacterEditor?.Invoke(owner, characterId);

    public static SpriteEntry? FindSprite(string group, string name)
    {
        if (string.IsNullOrEmpty(name)) return null;
        var sprites = Sprites;
        return sprites.Groups.FirstOrDefault(g => g.Name == group)?.Sprites.FirstOrDefault(s => s.Name == name)
            ?? sprites.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == name);
    }

    /// <summary>The first frame of a sprite as a still picture (faces, icons), or null.</summary>
    public static System.Windows.Media.Imaging.BitmapImage? FirstFrame(SpriteEntry? sprite)
    {
        if (sprite is null) return null;
        string path = sprite.Frames.Count > 0 ? sprite.Frames[0].FilePath : sprite.FilePath;
        return FrameCache.Get(path); // a frame redrawn in place is decoded again (FrameCache checks the file)
    }
}
