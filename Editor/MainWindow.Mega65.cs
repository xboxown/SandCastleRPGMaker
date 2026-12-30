// Ultima 6 MEGA65 mode (b909, the user 2026-12-22): Game > MEGA65 Check / Build Disk / Test on the MEGA65 Emulator / MEGA65
// Emulator. The disk: Engine/Mega65.cs (an encrypted D81 booted by BASIC65); the player: Player/mega65 (Editor/Runtimes/Mega65).
using System.Diagnostics;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class MainWindow
{
    private bool IsMega65 => IsUltima6 && _projectMachine == GameMachine.Mega65;
    private readonly List<object> _mega65Items = new();
    private static string Mega65RuntimeFolder => Path.Combine(AppContext.BaseDirectory, "Runtimes", "Mega65");

    private void ApplyMega65Tools()
    {
        if (_mega65Items.Count == 0)
        {
            var check = new MenuItem { Header = "MEGA65 Check...", ToolTip = "Everything in the project the MEGA65 Ultima 6 player can't hold: tile sizes, map sizes" };
            check.Click += (_, _) => ShowMega65Check(onlyIfProblems: false);
            var build = new MenuItem { Header = "MEGA65 Build Disk...", ToolTip = "Writes the game's D81: only its BASIC65 boot program shows in the directory; the player and the game are encrypted (a new key every build)" };
            build.Click += (_, _) => BuildMega65Disk(null);
            var emulator = new MenuItem { Header = "MEGA65 Emulator...", ToolTip = "Which MEGA65 emulator to use (xemu's xmega65.exe)" };
            emulator.Click += (_, _) => PickMega65Emulator();
            _mega65Items.AddRange(new object[] { new Separator(), check, build, emulator }); // (testing: Test the Engine, F5 - the user, 2026-12-24)
            foreach (var item in _mega65Items) GameMenu.Items.Add(item);
        }
        foreach (var item in _mega65Items.OfType<Control>()) item.Visibility = IsMega65 ? Visibility.Visible : Visibility.Collapsed;
    }

    /// <summary>What doesn't fit the MEGA65 player; true: nothing (or the user goes on anyway).</summary>
    private bool ShowMega65Check(bool onlyIfProblems)
    {
        var problems = new List<string>();
        if (_tileset is { } ts && (ts.TileWidth != Mega65Limits.TileSize || ts.TileHeight != Mega65Limits.TileSize))
            problems.Add($"The tiles are {ts.TileWidth} x {ts.TileHeight}: the MEGA65 player draws Ultima 6's 16 x 16 tiles.");
        foreach (var w in _worlds.Count > 0 ? _worlds : (_map is null ? new List<MapData>() : new List<MapData> { _map }))
            if (w.Width > Mega65Limits.MaxMapSide || w.Height > Mega65Limits.MaxMapSide)
                problems.Add($"The map \"{w.MapName}\" is {w.Width} x {w.Height}: at most {Mega65Limits.MaxMapSide} x {Mega65Limits.MaxMapSide} on the MEGA65.");
        if (problems.Count == 0)
        {
            if (!onlyIfProblems) MessageBox.Show(this, "Everything fits the MEGA65.", "MEGA65 Check", MessageBoxButton.OK, MessageBoxImage.Information);
            return true;
        }
        return MessageBox.Show(this, "The MEGA65 can't hold these:\n\n- " + string.Join("\n- ", problems) + (onlyIfProblems ? "\n\nGo on anyway?" : ""),
            "MEGA65 Check", onlyIfProblems ? MessageBoxButton.YesNo : MessageBoxButton.OK, MessageBoxImage.Warning) == MessageBoxResult.Yes;
    }

    /// <summary>The D81 written (asked where, or to path); null: not made.</summary>
    /// <summary>(The final edition's bridge: the build reads the project in the old shape - MainWindow.LegacyView.cs.)</summary>
    private string? BuildMega65Disk(string? path)
    {
        using var view = BeginLegacyView();
        return BuildMega65DiskCore(path);
    }

    private string? BuildMega65DiskCore(string? path)
    {
        string loaderFile = Path.Combine(Mega65RuntimeFolder, "loader.prg"), playerFile = Path.Combine(Mega65RuntimeFolder, "player.bin");
        if (!File.Exists(loaderFile) || !File.Exists(playerFile))
        {
            MessageBox.Show(this, $"The MEGA65 player isn't beside the editor ({Mega65RuntimeFolder}).", "MEGA65 Build Disk", MessageBoxButton.OK, MessageBoxImage.Error);
            return null;
        }
        if (!ShowMega65Check(onlyIfProblems: true)) return null;
        if (path is null)
        {
            var pick = new SaveFileDialog { Title = "The MEGA65 game disk", Filter = "MEGA65 disk image (*.d81)|*.d81", FileName = (_currentProjectName ?? "game") + ".d81" };
            if (pick.ShowDialog(this) != true) return null;
            path = pick.FileName;
        }
        try
        {
            string title = _currentProjectName ?? "SANDCASTLE";
            var problems = new List<string>();
            var data = Mega65Stream(MakeMega65Data(problems)); // (b913: the IIgs's own game data + the 256-colour pictures)
            // (a test run: SANDCASTLE_M65_KEYS - PETSCII codes, comma-separated - typed by the player before the keyboard; 32 a pause
            // only - 255 - and SP a real Space, Pass: b996)
            byte[]? keys = Environment.GetEnvironmentVariable("SANDCASTLE_M65_KEYS") is { Length: > 0 } k ? k.Split(',').Select(t => t == "SP" ? (byte)32 : t == "32" ? (byte)255 : byte.Parse(t)).ToArray() : null;
            var disks = Mega65Disk.BuildSet(File.ReadAllBytes(loaderFile), File.ReadAllBytes(playerFile), title, title, data, keys);
            File.WriteAllBytes(path, disks[0]);
            // More disks (b934): beside the first, "<name> 2.d81" ... - the player asks for each as it loads (the Disk Swap words).
            for (int i = 1; i < disks.Count; i++)
                File.WriteAllBytes(Path.Combine(Path.GetDirectoryName(path) ?? "", Path.GetFileNameWithoutExtension(path) + " " + (i + 1) + ".d81"), disks[i]);

            if (problems.Count > 0) MessageBox.Show(this, "The disk was made, but:\n\n- " + string.Join("\n- ", problems), "MEGA65 Build Disk", MessageBoxButton.OK, MessageBoxImage.Warning);
            StatusText.Text = disks.Count > 1 ? $"MEGA65 disks written: {path} boots, then {disks.Count - 1} more beside it (the player asks for each as it loads)."
                : $"MEGA65 disk written: {path}";
            return path;
        }
        catch (Exception ex)
        {
            MessageBox.Show(this, $"The disk could not be made: {ex.Message}", "MEGA65 Build Disk", MessageBoxButton.OK, MessageBoxImage.Error);
            return null;
        }
    }

    private void TestOnMega65()
    {
        var settings = Mega65EmulatorSettings.Load();
        if (!File.Exists(settings.EmulatorPath)) { PickMega65Emulator(); settings = Mega65EmulatorSettings.Load(); if (!File.Exists(settings.EmulatorPath)) return; }
        // A fresh file each time (an emulator still open holds the last one: the user, 2026-12-22 - "being used by another process");
        // the old ones not in use are cleared away.
        foreach (var old in Directory.GetFiles(Path.GetTempPath(), "SandcastleMega65Test*.d81")) { try { File.Delete(old); } catch { } }
        string disk = Path.Combine(Path.GetTempPath(), $"SandcastleMega65Test_{DateTime.Now:HHmmss}.d81");
        if (WithDiskScenario(() => BuildMega65Disk(disk)) is null) return; // (a scenario's copy, if F5 starts one - MainWindow.Scenarios.cs)
        try
        {
            var emu = Process.Start(new ProcessStartInfo(settings.EmulatorPath) { ArgumentList = { "-8", disk, "-fastboot" }, UseShellExecute = false, WorkingDirectory = Path.GetDirectoryName(settings.EmulatorPath)! });
            if (emu is not null) { emu.EnableRaisingEvents = true; emu.Exited += (_, _) => Dispatcher.Invoke(AfterU6Test); } // (the Floating Text tab - b1137)
        }
        catch (Exception ex) { MessageBox.Show(this, $"The emulator could not be started: {ex.Message}", "Test on the MEGA65 Emulator", MessageBoxButton.OK, MessageBoxImage.Error); }
    }

    private void PickMega65Emulator()
    {
        var settings = Mega65EmulatorSettings.Load();
        var pick = new OpenFileDialog { Title = "The MEGA65 emulator (xemu's xmega65.exe)", Filter = "MEGA65 emulator (xmega65.exe)|xmega65*.exe|Programs (*.exe)|*.exe",
            FileName = Path.GetFileName(settings.EmulatorPath), InitialDirectory = File.Exists(settings.EmulatorPath) ? Path.GetDirectoryName(settings.EmulatorPath) : null };
        if (pick.ShowDialog(this) != true) return;
        settings.EmulatorPath = pick.FileName;
        settings.Save();
        StatusText.Text = $"MEGA65 emulator: {pick.FileName}";
    }
}

/// <summary>Game > MEGA65 Emulator...: kept for this Windows user (not in the project).</summary>
public sealed class Mega65EmulatorSettings
{
    public string EmulatorPath { get; set; } = "";
    private static string FilePath => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "SandcastleRpgMaker", "mega65-emulator.json");
    public static Mega65EmulatorSettings Load()
    {
        try { if (File.Exists(FilePath)) return System.Text.Json.JsonSerializer.Deserialize<Mega65EmulatorSettings>(File.ReadAllText(FilePath)) ?? new(); }
        catch { }
        return new();
    }
    public void Save()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(FilePath)!);
        File.WriteAllText(FilePath, System.Text.Json.JsonSerializer.Serialize(this, new System.Text.Json.JsonSerializerOptions { WriteIndented = true }));
    }
}
