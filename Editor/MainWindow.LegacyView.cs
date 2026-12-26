using System.Text.Json;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The final edition's bridge (FINAL-EDITION-PLAN.md stages 3-4): the project's Container / Book objects are given to the game
/// engines and the platforms' builds in the shape they always read - a COPY of the project, its containers and books made
/// containers and books again (ProjectUpgrader.Downgrade). While a game window is made or a build runs, the editor's databases
/// are swapped for that copy, then given back. A project with no Container / Book objects goes through untouched.
/// </summary>
public partial class MainWindow
{
    private sealed class LegacyView : IDisposable
    {
        private readonly Action? _restore;
        private readonly Dictionary<MapData, MapData> _maps;
        public CharacterDatabase? ExtraCharacters { get; }
        public List<MapData>? ExtraWorlds { get; }
        public LegacyView(Action? restore, Dictionary<MapData, MapData> maps, CharacterDatabase? chars, List<MapData>? worlds)
        { _restore = restore; _maps = maps; ExtraCharacters = chars; ExtraWorlds = worlds; }
        public MapData Map(MapData m) => _maps.TryGetValue(m, out var c) ? c : m;
        public void Dispose() => _restore?.Invoke();
    }

    private bool _legacyActive;

    private static T CloneJson<T>(T value) where T : class => JsonSerializer.Deserialize<T>(JsonSerializer.Serialize(value))!;

    /// <summary>The editor's databases swapped for a copy in the old shape until the result is disposed (a no-op when there are no
    /// Container / Book objects, or a view is already on). characters / worlds: a scenario's own (copied and turned back too).</summary>
    private LegacyView BeginLegacyView(CharacterDatabase? characters = null, List<MapData>? worlds = null)
    {
        var none = new LegacyView(null, new Dictionary<MapData, MapData>(), characters, worlds);
        if (_legacyActive || !ProjectUpgrader.HasNewKinds(_objectDatabase)) return none;
        var (objects, containers, books, chars, settings, worldsNow, mapNow) = (_objectDatabase, _containerDatabase, _bookDatabase, _characterDatabase, _systemSettings, _worlds, _map);
        try
        {
            var mapCopies = new Dictionary<MapData, MapData>(ReferenceEqualityComparer.Instance);
            MapData CopyMap(MapData m) { if (!mapCopies.TryGetValue(m, out var c)) mapCopies[m] = c = CloneJson(m); return c; }
            var newWorlds = worldsNow.Select(CopyMap).ToList();
            var newMap = mapNow is null ? null : CopyMap(mapNow);
            var extraWorlds = worlds?.Select(CopyMap).ToList();
            var newObjects = CloneJson(objects);
            var newContainers = CloneJson(containers);
            var newBooks = CloneJson(books);
            var newChars = CloneJson(chars);
            var extraChars = characters is null ? null : ReferenceEquals(characters, chars) ? newChars : CloneJson(characters);
            SystemSettings newSettings;
            try { newSettings = CloneJson(settings); } catch { newSettings = settings; }
            var roots = new List<object> { newChars, newSettings };
            if (extraChars is not null && !ReferenceEquals(extraChars, newChars)) roots.Add(extraChars);
            ProjectUpgrader.Downgrade(newObjects, newContainers, newBooks, mapCopies.Values.Distinct(), roots);
            _objectDatabase = newObjects; _containerDatabase = newContainers; _bookDatabase = newBooks; _characterDatabase = newChars;
            _systemSettings = newSettings; _worlds = newWorlds; _map = newMap;
            _legacyActive = true;
            return new LegacyView(() =>
            {
                (_objectDatabase, _containerDatabase, _bookDatabase, _characterDatabase, _systemSettings, _worlds, _map) = (objects, containers, books, chars, settings, worldsNow, mapNow);
                _legacyActive = false;
            }, mapCopies, extraChars, extraWorlds);
        }
        catch (Exception ex)
        {
            (_objectDatabase, _containerDatabase, _bookDatabase, _characterDatabase, _systemSettings, _worlds, _map) = (objects, containers, books, chars, settings, worldsNow, mapNow);
            _legacyActive = false;
            StatusText.Text = "The game copy could not be made in the old shape: " + ex.Message;
            return none;
        }
    }
}
