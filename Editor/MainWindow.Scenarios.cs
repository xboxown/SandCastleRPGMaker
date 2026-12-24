using System.Windows;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>Game > Scenario Developer, and starting a Game Test from a scenario: on a copy of the project with the scenario applied (ScenarioRules).</summary>
public partial class MainWindow
{
    private void ScenarioDeveloperMenuItem_Click(object sender, RoutedEventArgs e)
    {
        if (_worlds.Count == 0)
        {
            MessageBox.Show("Create or load a map first.", "Scenario Developer", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        new ScenarioDeveloperWindow(_systemSettings.Scenarios, _worlds, _characterDatabase, _variableDatabase, _statDatabase, _bookDatabase, _objectDatabase, _containerDatabase, _spriteDatabase) { Owner = this }.ShowDialog();
    }

    /// <summary>The scenario a disk is being made for (Apple IIgs, Commodore 64, MEGA65 test disks), or none.</summary>
    private Scenario? _diskScenario;

    /// <summary>A variable's starting value on a disk: a scenario's (a number, or true / false as 1 / 0), else 0.</summary>
    private int ScenarioStartValue(string name)
    {
        if (_diskScenario?.Variables.FirstOrDefault(v => string.Equals(v.Name, name, StringComparison.OrdinalIgnoreCase)) is not { } sv) return 0;
        return ScenarioRules.ValueOf(sv.Value) switch { bool b => b ? 1 : 0, int n => n, double d => (int)d, _ => 0 };
    }

    /// <summary>The C64's starting values (its variables' numbers): only a scenario's, only those the game uses.</summary>
    private List<(int Variable, int Value)>? ScenarioStartValues(Dictionary<string, int> variables) =>
        _diskScenario is null ? null : variables.Select(kv => (kv.Value, ScenarioStartValue(kv.Key))).Where(v => v.Item2 != 0).ToList();

    /// <summary>A test disk for the Apple IIgs, the Commodore 64 or the MEGA65 with the Scenario Developer's scenario (the one F5 starts)
    /// applied: made from copies - its start, who is in the party, their stats and things, the variables - the project untouched. The disk
    /// is the test's own, in the hidden temporary folder, with the game's own name (issues.odt 2026-12-24).</summary>
    private T WithDiskScenario<T>(Func<T> build)
    {
        if (_systemSettings.Scenarios.StartScenario is not { } scenario) return build();
        var (worlds, characters) = (_worlds, _characterDatabase);
        var prepared = ScenarioRules.Prepare(scenario, _worlds, _characterDatabase);
        // What each carries (the game hands them over as it starts on Windows): carried from the start here.
        int nextInstance = prepared.Characters.Characters.SelectMany(c => c.Inventory).Select(i => i.InstanceId).DefaultIfEmpty(0).Max() + 1;
        foreach (var rule in scenario.Characters.Where(r => !r.Dead))
        {
            if (prepared.Characters.Characters.FirstOrDefault(c => c.Id == rule.CharacterId) is not { } character) continue;
            foreach (var item in rule.Items.Where(i => i.ItemId >= 0))
                character.Inventory.Add(new InventoryItemInstance { InstanceId = nextInstance++, Category = item.Category, ItemId = item.ItemId, Quantity = Math.Clamp(item.Quantity, 1, ObjectTypes.MaxQuantity) });
        }
        // The disk starts on its first map: the scenario's first.
        var list = prepared.Worlds.ToList();
        list.Remove(prepared.Start);
        list.Insert(0, prepared.Start);
        _worlds = list;
        _characterDatabase = prepared.Characters;
        _diskScenario = scenario;
        try { return build(); }
        finally { _worlds = worlds; _characterDatabase = characters; _diskScenario = null; }
    }

    private GameTestWindow ScenarioGameWindow(Scenario scenario)
    {
        var prepared = ScenarioRules.Prepare(scenario, _worlds, _characterDatabase);
        var game = NewGameWindow(prepared.Start, atTitle: false, shipped: false, prepared.Characters, prepared.Worlds);
        game.PlayingScenario = scenario;
        game.Title += $" - {scenario.Name}";
        return game;
    }

    private U6GameWindow ScenarioU6GameWindow(Scenario scenario)
    {
        var prepared = ScenarioRules.Prepare(scenario, _worlds, _characterDatabase);
        var game = NewU6GameWindow(prepared.Start, atTitle: false, shipped: false, prepared.Characters, prepared.Worlds);
        game.PlayingScenario = scenario;
        game.Title += $" - {scenario.Name}";
        return game;
    }

    private U8GameWindow ScenarioU8GameWindow(Scenario scenario)
    {
        var prepared = ScenarioRules.Prepare(scenario, _worlds, _characterDatabase);
        var game = NewU8GameWindow(prepared.Start, atTitle: false, shipped: false, prepared.Characters, prepared.Worlds);
        game.PlayingScenario = scenario;
        game.Title += $" - {scenario.Name}";
        return game;
    }
}
