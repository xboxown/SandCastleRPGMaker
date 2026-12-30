using System.Windows;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// An Ultima 6 project (File > New Project > Style: Ultima 6 - also Savage Empire and Martian Dreams): its games run in
/// their own engine, U6GameWindow (Editor/U6: copied from the Ultima 7 engine at build 523 and changed there only).
/// Ultima 7 and Ultima 8 are untouched by it. These are the Ultima 6 engine's doors: Game Test and a built game.
/// </summary>
public partial class MainWindow
{
    /// <summary>The Ultima 6 engine: an Ultima 6 project, or an Ultima 5 one (built on it - ultima5.txt item 2).</summary>
    private bool IsUltima6 => _projectStyle is GameStyle.Ultima6 or GameStyle.Ultima5;
    private bool IsUltima5 => _projectStyle == GameStyle.Ultima5;

    /// <summary>Ultima 5 (the user, 2026-12-03 - older platforms): no Mountain Kits (Tools, Mode > Mountain Plot, its tab), Staircase
    /// Designer, Video Library or Animation Scenes - hidden, never an error: what a project already has of them stays, the game passes
    /// over it. Ultima 6, 7 and 8 keep them all.</summary>
    private void ApplyUltima5Tools()
    {
        // The Staircase Designer (Ultima 7's stairs - each step a real height): hidden in Ultima 5, Ultima 6 and its Apple IIgs mode -
        // their stairs and ladders take you up or down at once (the user, 2026-12-04). Mountain Kits, Video Library, Animation
        // Scenes: hidden in Ultima 5 only.
        var stairs = IsUltima6 ? Visibility.Collapsed : Visibility.Visible;
        var u5 = IsUltima5 ? Visibility.Collapsed : Visibility.Visible;
        if (_mountainPlotModeItem is not null) _mountainPlotModeItem.Visibility = u5;
        if (_mountainKitsTab is not null) _mountainKitsTab.Visibility = u5;
        if (IsUltima5 && _editMode == EditMode.MountainPlot) _editMode = EditMode.Map;
        foreach (var item in ToolsMenu.Items.OfType<System.Windows.Controls.MenuItem>())
        {
            if (item.Header as string == "Staircase Designer...") item.Visibility = stairs;
            if (item.Header as string == "Mountain Kits...") item.Visibility = u5;
            if (item.Header as string == "Object Kits...") item.Visibility = u5; // (Ultima 5: no Object Kits)
        }
        if (_toolButtons.TryGetValue("Staircase Designer", out var sb)) sb.Visibility = stairs;
        if (_toolButtons.TryGetValue("Mountain Kits", out var mb)) mb.Visibility = u5;
        if (_toolButtons.TryGetValue("Object Kits", out var ob)) ob.Visibility = u5;
        // Ultima 5 (every machine; the user, issues.odt 2026-12-21): no Houses tab, no Tile Kits, no Free Placement - Mode: no Houses, no
        // Tile Plot, no Free Placement (Zones stay). Ultima 6, 7 and 8 keep them. What a project already has stays.
        foreach (var hidden in new System.Windows.UIElement?[] { _housesTab, _tileKitsTab, _houseModeItem, _tilePlotModeItem, FreeModeMenuItem, _onMapHousesTab })
            if (hidden is not null) hidden.Visibility = u5;
        foreach (var item in ToolsMenu.Items.OfType<System.Windows.Controls.MenuItem>().Where(m => m.Header as string == "Tile Kits...")) item.Visibility = u5;
        if (_toolButtons.TryGetValue("Tile Kits", out var tkb)) tkb.Visibility = u5;
        if (IsUltima5 && _editMode is EditMode.House or EditMode.TilePlot or EditMode.Free) MapModeMenuItem_Click(this, new RoutedEventArgs());
        if (IsUltima5 && (ReferenceEquals(PaletteTabs.SelectedItem, _housesTab) || ReferenceEquals(PaletteTabs.SelectedItem, _tileKitsTab))) PaletteTabs.SelectedItem = PaletteTabs.Items.OfType<System.Windows.Controls.TabItem>().FirstOrDefault(t => t.Header as string == "Tileset");
        if (!IsUltima5) return;
        VideoLibraryMenuItem.Visibility = Visibility.Collapsed;
        if (_animScenesMenuItem is not null) _animScenesMenuItem.Visibility = Visibility.Collapsed;
        if (_toolButtons.TryGetValue("Video Library", out var vb)) vb.Visibility = Visibility.Collapsed;
    }

    /// <summary>The toolbar's PaperDoll Editor button (MainWindow.Toolbar.cs) - the HUD Editor's in an Ultima 6 project.</summary>
    private System.Windows.Controls.Button? _paperDollToolButton;

    /// <summary>Ultima 6 projects: the HUD Editor takes the PaperDoll Editor's place, in the Tools menu and on the toolbar.</summary>
    private System.Windows.Controls.MenuItem? _levelingMenuItem;
    private System.Windows.Controls.MenuItem? _animScenesMenuItem; // Tools > Animation Scenes (AnimationScenesWindow.cs)
    /// <summary>Ultima 6 projects: the Spell Editor - the magic as spell systems (SpellEditorWindow.cs).</summary>
    private System.Windows.Controls.MenuItem? _spellMenuItem;

    private void ApplyStyleToTools()
    {
        PaperDollMenuItem.Header = IsUltima6 ? "HUD Editor..." : "PaperDoll Editor...";
        // Ultima 6: the Leveling Editor - the project's own leveling, made of events (LevelingEditorWindow.cs).
        if (_levelingMenuItem is null)
        {
            _levelingMenuItem = new System.Windows.Controls.MenuItem { Header = "Leveling Editor..." };
            _levelingMenuItem.Click += (_, _) => new LevelingEditorWindow(_systemSettings.Ultima6, _spriteDatabase) { Owner = this }.ShowDialog();
            ToolsMenu.Items.Insert(0, _levelingMenuItem);
        }
        _levelingMenuItem.Visibility = IsUltima6 ? Visibility.Visible : Visibility.Collapsed;
        if (_animScenesMenuItem is null)
        {
            _animScenesMenuItem = new System.Windows.Controls.MenuItem { Header = "Animation Scenes...", ToolTip = "Cutscenes made of pictures, each with its time and sound - played by Play Animation Scene (Ultima 6 tab), on Windows and the Apple IIgs" };
            _animScenesMenuItem.Click += (_, _) => new AnimationScenesWindow(_spriteDatabase, _resourceDatabase) { Owner = this }.ShowDialog();
            ToolsMenu.Items.Insert(1, _animScenesMenuItem);
        }
        _animScenesMenuItem.Visibility = IsUltima6 ? Visibility.Visible : Visibility.Collapsed;
        if (_spellMenuItem is null)
        {
            _spellMenuItem = new System.Windows.Controls.MenuItem { Header = "Spell Editor..." };
            _spellMenuItem.Click += (_, _) => new SpellEditorWindow(_systemSettings.Ultima6.SpellSystems, _objectDatabase, _systemSettings.CommonEvents) { Owner = this }.ShowDialog();
            ToolsMenu.Items.Insert(0, _spellMenuItem);
        }
        _spellMenuItem.Visibility = IsUltima6 ? Visibility.Visible : Visibility.Collapsed;
        // Ultima 6 (Windows and Apple IIgs - list item 56, the user): walls are the Wall Kit's only; a wall with a window or a door
        // is its own sprite, as Ultima 5 / 6 - no Wall Designer. Ultima 7 and 8 keep it.
        var wallDesigner = IsUltima6 ? Visibility.Collapsed : Visibility.Visible;
        if (_toolButtons.TryGetValue("Wall Designer", out var wdButton)) wdButton.Visibility = wallDesigner;
        // Ultima 5 (ultima5.txt item 1, the user): no Wall Kit either - walls are tiles, drawn with the pencil (hold the left button). Ultima 6, 7, 8 keep it.
        var wallKit = IsUltima5 ? Visibility.Collapsed : Visibility.Visible;
        if (_wallPlotModeItem is not null) _wallPlotModeItem.Visibility = wallKit;
        if (_wallKitsTab is not null) _wallKitsTab.Visibility = wallKit;
        if (IsUltima5 && _editMode == EditMode.WallPlot) _editMode = EditMode.Map;
        ApplyVehicleTabStyle(); // (Ultima 6: vehicles are objects - list item 64)
        foreach (var wdItem in ToolsMenu.Items.OfType<System.Windows.Controls.MenuItem>().Where(m => m.Header as string == "Wall Designer...")) wdItem.Visibility = wallDesigner;
        // Ultima 6: no upper floors - one floor; going up or down is another map (Maps tab, Change Map).
        FloorCombo.Visibility = IsUltima6 ? Visibility.Collapsed : Visibility.Visible;
        if (MainToolBar.Items.IndexOf(FloorCombo) is int fi && fi > 0 && MainToolBar.Items[fi - 1] is UIElement floorLabel) floorLabel.Visibility = FloorCombo.Visibility;
        if (IsUltima6 && _currentFloor != 1) { _settingFloorCombo = true; FloorCombo.SelectedIndex = 0; _settingFloorCombo = false; _currentFloor = 1; if (_map is not null && _tileset is not null) BuildMapCanvas(); }
        ApplyMachineToTools(); // Ultima 6 Apple IIgs mode: Convert Audio for the Sound Mixer, no Video Library (MainWindow.AppleIIgs.cs)
        ApplyUltima5Tools(); // Ultima 5: no Mountain Kits, Staircase Designer, Video Library, Animation Scenes
        ApplyCombatKitVisibility(); // Ultima 5: Mode > Combat Starts (MainWindow.CombatKit.cs)
        ApplyDungeonVisibility(); // Ultima 5: Mode > Dungeon Walls (MainWindow.Dungeon.cs)
        ApplyOverlayMenu(); // Ultima 6 / 5: Draw > Paint on the overlay (MainWindow.Overlay.cs)
        SortToolsMenu(); // its new name in its A-Z place
        if (_paperDollToolButton is null) return;
        var tip = new System.Windows.Controls.StackPanel { MaxWidth = 280 };
        tip.Children.Add(new System.Windows.Controls.TextBlock { Text = IsUltima6 ? "HUD Editor" : "PaperDoll Editor", FontWeight = FontWeights.Bold });
        tip.Children.Add(new System.Windows.Controls.TextBlock
        {
            Text = IsUltima6 ? "The game's screen, as Ultima 6: its frame, where the world shows, the text area, the inventory and portrait panel, the command buttons."
                : "Paperdolls and every window of the game: inventories, the save screen, the title, prompts.",
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 2, 0, 0)
        });
        _paperDollToolButton.ToolTip = tip;
    }

    private void OpenHudEditor() =>
        new HudEditorWindow(_systemSettings.Ultima6, _spriteDatabase, _statDatabase, _resourceDatabase, _bookDatabase, _objectDatabase, _containerDatabase, _variableDatabase) { Owner = this }.ShowDialog();

    /// <summary>After an F5 test (Windows, the IIgs's or the MEGA65's emulator closed - b1137): the Floating Text tab (System
    /// Settings, Ultima 6) shows if the HUD has no text area - lines float then - and hides again after a test with one.</summary>
    internal static void AfterU6Test() => (Application.Current?.MainWindow as MainWindow)?.FloatingTextTabAfterTest();
    private void FloatingTextTabAfterTest()
    {
        if (!ProjectSession.IsUltima6 || _systemSettings.Ultima6 is not { } u6) return;
        u6.FloatingTextTab = u6.Hud.First(HudPieceKind.TextArea) is null;
    }

    private U6GameWindow NewU6GameWindow(bool atTitle, bool shipped) => NewU6GameWindow(_worlds.FirstOrDefault() ?? _map!, atTitle, shipped);

    /// <summary>(The final edition's bridge: the window gets the project in the old shape - MainWindow.LegacyView.cs.)</summary>
    private U6GameWindow NewU6GameWindow(MapData start, bool atTitle, bool shipped, CharacterDatabase? characters = null, List<MapData>? worlds = null)
    {
        using var view = BeginLegacyView(characters, worlds);
        return NewU6GameWindowCore(view.Map(start), atTitle, shipped, view.ExtraCharacters, view.ExtraWorlds);
    }

    private U6GameWindow NewU6GameWindowCore(MapData start, bool atTitle, bool shipped, CharacterDatabase? characters = null, List<MapData>? worlds = null) =>
        new(start, Sheet(start.Tileset.TilesetSpriteName)?.Bitmap ?? PrimarySheet()?.Bitmap ?? _tilesetBitmap!, start.Tileset.TileWidth, start.Tileset.TileHeight,
            Sheet(start.Tileset.TilesetSpriteName)?.Columns ?? PrimarySheet()?.Columns ?? _paletteColumns,
            start.Tileset.TilesetSpriteName, _resourceDatabase, _spriteDatabase, _bookDatabase, _objectDatabase,
            characters ?? _characterDatabase, _poseDatabase, _tilePropertiesDatabase, _variableDatabase, _statDatabase, _containerDatabase, _systemSettings, _factionDatabase)
        {
            StartAtTitle = atTitle,
            IsShippedGame = shipped,
            Worlds = worlds ?? _worlds,
            Title = shipped ? (_currentProjectName is { Length: > 0 } name ? name : "Game") : "Sandcastle RPG Maker - Game Test (Ultima 6 Engine, Alpha)",
            WindowStartupLocation = shipped ? WindowStartupLocation.CenterScreen : WindowStartupLocation.CenterOwner
        };

    private U6GameWindow? NextU6GameWindow(U6GameWindow closed, bool shipped) =>
        closed.ScenarioRequestedId is int scenarioId && _systemSettings.Scenarios.Find(scenarioId) is { } scenario ? ScenarioU6GameWindow(scenario) :
        closed.ReplacedBy ?? (closed.ReturnToTitleRequested ? NewU6GameWindow(atTitle: true, shipped) : closed.RestartRequested ? NewU6GameWindow(atTitle: false, shipped) : null);

    /// <summary>A built Ultima 6 game's window: closing it ends the program - unless another game window carries on.</summary>
    private void RunStandaloneU6(U6GameWindow game)
    {
        var display = _systemSettings.Display;
        if (display.Mode == GameScreenMode.FullScreen)
        {
            game.WindowStyle = WindowStyle.None;
            game.ResizeMode = ResizeMode.NoResize;
            game.WindowState = WindowState.Maximized;
        }
        else
        {
            int scale = Math.Clamp(display.WindowScale, 2, 6);
            game.SizeToContent = SizeToContent.Manual;
            game.Width = 320 * scale + 16;
            game.Height = 200 * scale + 39;
        }
        game.Closed += (_, _) =>
        {
            if (NextU6GameWindow(game, shipped: true) is { } next) RunStandaloneU6(next);
            else Application.Current.Shutdown();
        };
        Application.Current.MainWindow = game;
        game.Show();
    }

    /// <summary>An Ultima 6 game needs its default HUD (HUD Editor: the one in bold, with a Game View on it) - else an error, nothing built or tested.</summary>
    private bool U6DefaultHudReady(string doing)
    {
        if (!IsUltima6 || _systemSettings.Ultima6.Hud.First(HudPieceKind.GameView) is not null) return true;
        MessageBox.Show(this, "There is no default HUD - the game's screen. Open the HUD Editor, make a HUD with a Game View on it (" + (IsUltima5 ? "Ultima 5" : "Ultima 6") + " starter layout does it) and Make Default it (it shows in bold, with a star).\n\n" + doing + " is cancelled.",
            "No default HUD", MessageBoxButton.OK, MessageBoxImage.Error);
        return false;
    }

    /// <summary>Game Test of an Ultima 6 project: its own engine.</summary>
    private void LaunchU6GameTest(bool atTitle)
    {
        if (!U6DefaultHudReady("Game Test")) return;
        var firstScenario = atTitle ? null : _systemSettings.Scenarios.StartScenario; // the Scenario Developer's choice for F5 (MainWindow.Scenarios.cs)
        for (U6GameWindow? game = firstScenario is not null ? ScenarioU6GameWindow(firstScenario) : NewU6GameWindow(atTitle || _systemSettings.Title.InGameTest, shipped: false); game is not null; game = NextU6GameWindow(game, shipped: false))
        {
            game.Owner = this;
            game.ShowDialog();
        }
    }
}
