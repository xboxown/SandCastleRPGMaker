using System.IO;
using System.Windows;
using System.Windows.Controls;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 5 Commodore 64 mode (File > New Project > Style: Ultima 5 Commodore 64; ultima5.txt C1-C6): an Ultima 5 project whose game
/// runs on a real Commodore 64 with a 1581 drive, on its own 6502 player (Player/c64), from a D81 only. The same editor, kept inside
/// the C64 (Commodore64Limits): the Sprite Editor paints with the C64's 16 colours only, maps up to 128 x 128, 16 x 16 tiles, no
/// videos, SID sound. Tools > Commodore 64 Check lists what doesn't fit; Build makes the D81; Test runs it in VICE (x64sc, the
/// 1581 emulated in full - the game runs code in the drive).
/// </summary>
public partial class MainWindow
{
    private bool IsCommodore64 => IsUltima5 && _projectMachine == GameMachine.Commodore64;
    private MenuItem? _c64CheckMenuItem, _c64EmulatorMenuItem, _c64BootMenuItem, _c64SidMenuItem;
    private Separator? _c64Separator;

    private void ApplyCommodore64Tools()
    {
        if (_c64CheckMenuItem is null)
        {
            _c64Separator = new Separator();
            _c64CheckMenuItem = new MenuItem { Header = "Commodore 64 Check...", ToolTip = "Everything in the project the Commodore 64 can't hold: map sizes, tiles, colours per cell, sprite sizes, sounds" };
            _c64CheckMenuItem.Click += (_, _) => ShowCommodore64Check(onlyIfProblems: false);
            _c64EmulatorMenuItem = new MenuItem { Header = "Commodore 64 Emulator (VICE)...", ToolTip = "Where VICE's x64sc.exe is - Test the Engine runs the D81 in it, the 1581 drive emulated in full" };
            _c64EmulatorMenuItem.Click += (_, _) => PickViceEmulator(force: true);
            _c64BootMenuItem = new MenuItem { Header = "Commodore 64 Boot Screen...", ToolTip = "The words of the C64's first screen (inside the green * frame) and the key wait" };
            _c64BootMenuItem.Click += (_, _) => EditCommodore64BootScreen();
            ToolsMenu.Items.Insert(0, _c64BootMenuItem);
            _c64SidMenuItem = new MenuItem { Header = "SID Composer...", ToolTip = "Music and sound effects for the C64's SID: a tracker, every SID control on knobs, .SID import, and a composer you ask in your own words" };
            _c64SidMenuItem.Click += (_, _) => OpenSidComposer();
            ToolsMenu.Items.Insert(0, _c64SidMenuItem);
            ToolsMenu.Items.Insert(0, _c64Separator);
            ToolsMenu.Items.Insert(0, _c64EmulatorMenuItem);
            ToolsMenu.Items.Insert(0, _c64CheckMenuItem);
        }
        var show = IsCommodore64 ? Visibility.Visible : Visibility.Collapsed;
        _c64CheckMenuItem.Visibility = _c64EmulatorMenuItem!.Visibility = _c64Separator!.Visibility = _c64BootMenuItem!.Visibility = _c64SidMenuItem!.Visibility = show;
    }

    /// <summary>Tools > SID Composer (Commodore 64 mode): saved songs go into the Sound Editor's list.</summary>
    private void OpenSidComposer(ResourceEntry? entry = null)
    {
        var window = new SidComposerWindow(_resourceDatabase, entry) { Owner = this };
        window.Show();
    }

    // ---- The check ------------------------------------------------------------------------------------------------

    /// <summary>Everything the Commodore 64 can't hold; empty = the game fits. "Note:" lines don't stop the Build.</summary>
    private List<string> Commodore64Problems()
    {
        var problems = new List<string>();
        var maps = _worlds.Count > 0 ? _worlds : _map is null ? new List<MapData>() : new List<MapData> { _map };
        if (maps.Count == 0) problems.Add("There is no map yet (Maps tab > Add Map).");
        if (maps.Count > Commodore64Limits.MaxMaps) problems.Add($"{maps.Count} maps: the Commodore 64 game holds {Commodore64Limits.MaxMaps} at most.");
        foreach (var m in maps)
        {
            if (m.Width > Commodore64Limits.MaxMapWidth || m.Height > Commodore64Limits.MaxMapHeight)
                problems.Add($"Map \"{m.MapName}\" is {m.Width} x {m.Height}: at most {Commodore64Limits.MaxMapWidth} x {Commodore64Limits.MaxMapHeight} (Maps tab > Resize).");
            if (m.Tileset.TileWidth != Commodore64Limits.TileSize || m.Tileset.TileHeight != Commodore64Limits.TileSize)
                problems.Add($"Map \"{m.MapName}\": its tiles are {m.Tileset.TileWidth} x {m.Tileset.TileHeight} - the Commodore 64's are 16 x 16.");
            if (m.Characters.Count > Commodore64Limits.MaxCharactersPerMap) problems.Add($"Map \"{m.MapName}\" has {m.Characters.Count} characters: {Commodore64Limits.MaxCharactersPerMap} at most.");
            if (m.Objects.Count > Commodore64Limits.MaxObjectsPerMap) problems.Add($"Map \"{m.MapName}\" has {m.Objects.Count} objects: {Commodore64Limits.MaxObjectsPerMap} at most.");
        }
        if (_videoDatabase.Videos.Count > 0) problems.Add($"Note: the project has {_videoDatabase.Videos.Count} video(s): the Commodore 64 plays none - they are left out.");
        problems.AddRange(Commodore64EventNotes());
        int samples = _resourceDatabase.Entries.Count(r => r.Kind is ResourceKind.Sound or ResourceKind.Music && r.SidSong is null);
        if (samples > 0) problems.Add($"Note: {samples} sound(s) and music not made in the SID Composer: the Commodore 64 plays only SID songs (Tools > SID Composer) - they are left out.");
        try
        {
            var tiles = new HashSet<string>();
            foreach (var m in maps) foreach (var key in CellKeys(m)) tiles.Add(key);
            if (tiles.Count > Commodore64Limits.MaxTiles) problems.Add($"The maps use {tiles.Count} different tiles: the Commodore 64 game holds {Commodore64Limits.MaxTiles}.");
            // Colours: only the C64's 16; each 8 x 8 quarter of a tile at most 4 (multicolour: 3 and the background).
            int offPalette = 0, crowded = 0;
            foreach (var key in tiles.Take(400))
                foreach (var part in key.Length == 0 ? Array.Empty<string>() : key.Split('|'))
                {
                    int colon = part.LastIndexOf(':');
                    if (TilePixels(part[..colon], int.Parse(part[(colon + 1)..])) is not { } px) continue;
                    if (px.Any(c => (c >> 24) >= 128 && !Commodore64Limits.IsPaletteColour((byte)(c >> 16), (byte)(c >> 8), (byte)c))) offPalette++;
                    for (int q = 0; q < 4; q++)
                    {
                        var cell = new HashSet<uint>();
                        for (int y = 0; y < 8; y++) for (int x = 0; x < 8; x++) { uint c = px[(q / 2 * 8 + y) * 16 + q % 2 * 8 + x]; if ((c >> 24) >= 128) cell.Add(c & 0xFFFFFF); }
                        if (cell.Count > Commodore64Limits.ColoursPerCell - 1) { crowded++; break; }
                    }
                }
            if (offPalette > 0) problems.Add($"{offPalette} tile(s) use colours that aren't the C64's 16 - open the tilesheet in the Sprite Editor and save it (it turns them into the C64's).");
            if (crowded > 0) problems.Add($"Note: {crowded} tile(s) have an 8 x 8 quarter with more than 3 colours besides the background - the C64 draws the 3 most used there.");
        }
        catch (Exception ex) { problems.Add("Note: the tiles couldn't all be read (" + ex.Message + ")."); }
        // Characters' and objects' pictures: one tile each, 16 x 16.
        int big = 0;
        foreach (var group in _spriteDatabase.Groups.Where(g => g.Identity is SpriteFolderIdentity.Character or SpriteFolderIdentity.Object))
            foreach (var sprite in group.Sprites)
                if (sprite.Frames.FirstOrDefault() is { } f && FrameCache.Get(f.FilePath) is { } pic && (pic.PixelWidth > Commodore64Limits.MaxSpriteWidth || pic.PixelHeight > Commodore64Limits.MaxSpriteHeight)) big++;
        if (big > 0) problems.Add($"{big} character / object sprite(s) are bigger than {Commodore64Limits.MaxSpriteWidth} x {Commodore64Limits.MaxSpriteHeight}: the Commodore 64 draws them as one tile.");
        return problems;
    }

    private bool ShowCommodore64Check(bool onlyIfProblems)
    {
        var problems = Commodore64Problems();
        bool blocking = problems.Any(p => !p.StartsWith("Note:"));
        if (problems.Count == 0)
        {
            if (!onlyIfProblems) MessageBox.Show(this, "Everything fits the Commodore 64.", "Commodore 64 Check", MessageBoxButton.OK, MessageBoxImage.Information);
            return true;
        }
        string text = string.Join("\n", problems.Take(25).Select(p => "- " + p)) + (problems.Count > 25 ? $"\n...and {problems.Count - 25} more." : "");
        MessageBox.Show(this, (blocking ? "The Commodore 64 can't hold this yet:\n\n" : "Note:\n\n") + text, "Commodore 64 Check", MessageBoxButton.OK, blocking ? MessageBoxImage.Warning : MessageBoxImage.Information);
        return !blocking;
    }

    // ---- VICE ---------------------------------------------------------------------------------------------------------

    private static string ViceSettingFile => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "SandcastleRpgMaker", "vice.txt");

    /// <summary>VICE's x64sc.exe: the one picked before, else asked for (once).</summary>
    private string? PickViceEmulator(bool force = false)
    {
        try { if (!force && File.Exists(ViceSettingFile) && File.ReadAllText(ViceSettingFile).Trim() is { Length: > 0 } saved && File.Exists(saved)) return saved; } catch { }
        var dialog = new Microsoft.Win32.OpenFileDialog { Title = "Where is VICE's x64sc.exe? (the Commodore 64 emulator)", Filter = "x64sc.exe|x64sc.exe|Programs|*.exe" };
        if (dialog.ShowDialog(this) != true) return null;
        try { Directory.CreateDirectory(Path.GetDirectoryName(ViceSettingFile)!); File.WriteAllText(ViceSettingFile, dialog.FileName); } catch { }
        return dialog.FileName;
    }
}

public partial class MainWindow
{
    private static string C64RuntimeFolder => Path.Combine(AppContext.BaseDirectory, "Runtimes", "C64");

    /// <summary>The game's D81 into a file: the boot program (the words, the 1581 marriage) and the player, hidden and scrambled.</summary>
    private bool WriteCommodore64Disk(string path)
    {
        string boot = Path.Combine(C64RuntimeFolder, "boot.prg"), game = Path.Combine(C64RuntimeFolder, "game.prg");
        if (!File.Exists(boot) || !File.Exists(game))
        {
            MessageBox.Show(this, "The Commodore 64 player is missing beside the editor (Runtimes\\C64\\boot.prg, game.prg) - reinstall the editor.", "Build", MessageBoxButton.OK, MessageBoxImage.Warning);
            return false;
        }
        var player = File.ReadAllBytes(game);
        string extraPath = Path.Combine(C64RuntimeFolder, "extra.bin"); // the player's second part ($0400: the event commands past main.s's)
        byte[]? extra = File.Exists(extraPath) ? File.ReadAllBytes(extraPath) : null;
        string extra2Path = Path.Combine(C64RuntimeFolder, "extra2.bin"); // its third part ($D000 under the I/O: the 3D dungeons)
        byte[]? extra2 = File.Exists(extra2Path) ? File.ReadAllBytes(extra2Path) : null;
        string extra3Path = Path.Combine(C64RuntimeFolder, "extra3.bin"); // its fourth part ($6800: the Command Keys, the later event commands)
        byte[]? extra3 = File.Exists(extra3Path) ? File.ReadAllBytes(extra3Path) : null;
        string extra4Path = Path.Combine(C64RuntimeFolder, "extra4.bin"); // its fifth part ($B900: doors, Push, Jimmy, Yell, View, Fire)
        byte[]? extra4 = File.Exists(extra4Path) ? File.ReadAllBytes(extra4Path) : null;
        _c64MoreDisks.Clear();
        var bytes = Commodore64Build.BuildD81(_currentProjectName ?? "GAME", _systemSettings.Commodore64, File.ReadAllBytes(boot),
            (disk, key) => Commodore64Game(disk, key, player, extra, extra2, extra3, extra4), // the maps hidden first, then the player and the game's base (MainWindow.Commodore64Pack.cs)
            Commodore64Build.KeyFor(_currentProjectId ?? Guid.Empty));
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        File.WriteAllBytes(path, bytes);
        for (int i = 0; i < _c64MoreDisks.Count; i++) File.WriteAllBytes(Commodore64DiskPath(path, i + 2), _c64MoreDisks[i].Build()); // disk 2, 3 ...
        foreach (int n in Enumerable.Range(_c64MoreDisks.Count + 2, 8)) if (File.Exists(Commodore64DiskPath(path, n))) File.Delete(Commodore64DiskPath(path, n)); // (an older, bigger build's)
        return true;
    }

    /// <summary>Build: the D81 in the project's Build folder.</summary>
    /// <summary>(The final edition's bridge: the build reads the project in the old shape - MainWindow.LegacyView.cs.)</summary>
    private void BuildCommodore64Game()
    {
        using var view = BeginLegacyView();
        BuildCommodore64GameCore();
    }

    private void BuildCommodore64GameCore()
    {
        if (!ShowCommodore64Check(onlyIfProblems: true)) return;
        string path = Path.Combine(_currentProjectFolder!, "Build", "Commodore64", Commodore64Build.DiskFileName(_currentProjectName ?? "GAME").Replace(' ', '_') + ".d81");
        try { if (!WriteCommodore64Disk(path)) return; }
        catch (Exception ex) { MessageBox.Show(this, "The D81 couldn't be made: " + ex.Message, "Build", MessageBoxButton.OK, MessageBoxImage.Warning); return; }
        MessageBox.Show(this, $"The Commodore 64 disk:\n{path}\n\nA D81 for a 1581 drive (only a 1581: the game runs its own code in the drive). Its directory shows the one boot program; the game itself is hidden and scrambled. The player is the start of the Ultima 5 player - it grows build by build.", "Build", MessageBoxButton.OK, MessageBoxImage.Information);
    }

    /// <summary>Disk n of a game whose first disk is path: "GAME.d81", "GAME_2.d81" ...</summary>
    private static string Commodore64DiskPath(string first, int n) => n <= 1 ? first : Path.Combine(Path.GetDirectoryName(first)!, Path.GetFileNameWithoutExtension(first) + "_" + n + ".d81");

    /// <summary>Test the Engine: the D81 in VICE (x64sc), drive 8 a 1581 emulated in full (its CPU runs our code).</summary>
    private void LaunchCommodore64Test()
    {
        if (!ShowCommodore64Check(onlyIfProblems: true)) return;
        if (PickViceEmulator() is not { } vice) return;
        string path = Path.Combine(Path.GetTempPath(), "SandcastleRpgMaker", "c64test.d81");
        try { if (!WithDiskScenario(() => WriteCommodore64Disk(path))) return; } // (a scenario's copy, if F5 starts one - MainWindow.Scenarios.cs)
        catch (Exception ex) { MessageBox.Show(this, "The D81 couldn't be made: " + ex.Message, "Test the Engine", MessageBoxButton.OK, MessageBoxImage.Warning); return; }
        try
        {
            System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo
            {
                FileName = vice, UseShellExecute = false, WorkingDirectory = Path.GetDirectoryName(vice)!,
                Arguments = $"-drive8type 1581 -drive8truedrive -8 \"{path}\" -autostart \"{path}\"" + FlipList(path)
            });
        }
        catch (Exception ex) { MessageBox.Show(this, "VICE couldn't start: " + ex.Message, "Test the Engine", MessageBoxButton.OK, MessageBoxImage.Warning); }
    }

    /// <summary>A game on more than one disk: VICE's flip list of them (Alt+N puts the next disk in drive 8).</summary>
    private string FlipList(string first)
    {
        if (_c64MoreDisks.Count == 0) return "";
        string list = Path.Combine(Path.GetDirectoryName(first)!, "c64test.vfl");
        File.WriteAllText(list, "# Vice fliplist file\n\nUNIT 8\n" + string.Join("\n", Enumerable.Range(1, _c64MoreDisks.Count + 1).Select(n => Commodore64DiskPath(first, n))) + "\n");
        return $" -flipname \"{list}\"";
    }

    /// <summary>Tools > Commodore 64 Boot Screen: the words inside the green * frame, and the key wait.</summary>
    private void EditCommodore64BootScreen()
    {
        var c = _systemSettings.Commodore64;
        var window = new Window { Title = "Commodore 64 Boot Screen", Width = 460, SizeToContent = SizeToContent.Height, ResizeMode = ResizeMode.NoResize, WindowStartupLocation = WindowStartupLocation.CenterOwner, Owner = this, ShowInTaskbar = false };
        var panel = new StackPanel { Margin = new Thickness(10) };
        panel.Children.Add(new TextBlock { TextWrapping = TextWrapping.Wrap, Text = "The C64's first screen: black, a border of * in light green, your words in white (a line each, 38 letters at most, centred). Then the game - always through the 1581's own loader." });
        var text = new TextBox { Text = c.BootText, AcceptsReturn = true, Height = 140, FontFamily = new System.Windows.Media.FontFamily("Consolas"), Margin = new Thickness(0, 8, 0, 8), VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        panel.Children.Add(text);
        var wait = new CheckBox { Content = "Wait for a key, saying:", IsChecked = c.WaitForKey };
        panel.Children.Add(wait);
        var press = new TextBox { Text = c.PressKeyText, Margin = new Thickness(0, 4, 0, 8) };
        panel.Children.Add(press);
        var ok = new Button { Content = "OK", IsDefault = true, Padding = new Thickness(16, 2, 16, 2), HorizontalAlignment = HorizontalAlignment.Right };
        ok.Click += (_, _) => { c.BootText = text.Text; c.WaitForKey = wait.IsChecked == true; c.PressKeyText = press.Text; window.DialogResult = true; };
        panel.Children.Add(ok);
        window.Content = panel;
        window.ShowDialog();
    }
}
