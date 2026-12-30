// File > Make a Copy for Windows / for the Apple IIgs: an Ultima 6 project carried between the two machines (the user,
// issues.odt 2026-12-19: "I don't want to have to rewrite an Ultima 6 project to test the Windows mode").
using System.IO;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class MainWindow
{
    /// <summary>File > Make a Copy: there only while a project it applies to is open (the user, 2026-12-20).</summary>
    private void ApplyMachineCopyMenu()
    {
        // Ultima 6: Windows and the Apple IIgs; Ultima 5: the Commodore 64 too - each of the machines this project isn't for.
        var targets = _currentProjectFilePath is null ? new List<string>()
            : _projectStyle == GameStyle.Ultima6 ? new List<string> { GameMachine.Any, GameMachine.AppleIIgs, GameMachine.Mega65 }
            : _projectStyle == GameStyle.Ultima5 ? new List<string> { GameMachine.Any, GameMachine.AppleIIgs, GameMachine.Commodore64 } : new List<string>();
        targets.Remove(_projectMachine);
        foreach (var (item, i) in new[] { (MakeMachineCopyMenuItem, 0), (MakeMachineCopyMenuItem2, 1) })
        {
            item.Visibility = i < targets.Count ? Visibility.Visible : Visibility.Collapsed;
            if (i >= targets.Count) continue;
            item.Tag = targets[i];
            item.Header = targets[i] == GameMachine.Any ? "Make a Copy for Windows..." : $"Make a Copy for the {MachineCopyName(targets[i])}...";
            // custom stats can't go to the Apple IIgs / MEGA65 (the user, 2026-12-30): the copy is off till they're removed
            bool blocked = CustomStatsBlock(targets[i]) is not null;
            item.IsEnabled = !blocked;
            item.ToolTip = blocked ? CustomStatsBlock(targets[i]) : null;
            ToolTipService.SetShowOnDisabled(item, true);
            if (item.Parent is MenuItem parent && parent.Tag as string != "copyRefresh") { parent.Tag = "copyRefresh"; parent.SubmenuOpened += (_, _) => ApplyMachineCopyMenu(); }
        }
    }

    /// <summary>Why a copy for this machine is off: an Ultima 6 project with custom stats (no built-in kind) can't go to the Apple
    /// IIgs or MEGA65 - no room in their character record (the user, 2026-12-30). Null: it can go.</summary>
    private string? CustomStatsBlock(string target)
    {
        if (_projectStyle != GameStyle.Ultima6 || target is not (GameMachine.AppleIIgs or GameMachine.Mega65)) return null;
        var custom = _statDatabase.Stats.Where(s => s.Kind == BuiltInStatKind.None).Select(s => s.Name).ToList();
        return custom.Count == 0 ? null
            : $"Custom stats are for Windows only - remove them (Stat Editor) to make a {MachineCopyName(target)} copy: {string.Join(", ", custom)}.";
    }

    private static string MachineCopyName(string machine) => machine == GameMachine.AppleIIgs ? "Apple IIgs" : machine == GameMachine.Commodore64 ? "Commodore 64" : machine == GameMachine.Mega65 ? "MEGA65" : "Windows";

    /// <summary>
    /// The project saved, then written whole into a new folder as a new project for the other machine - Ultima 6 Windows becomes
    /// Ultima 6 Apple IIgs, and the other way round. Everything comes along (maps, objects, characters, events, sprites, sounds,
    /// settings, the files beside it); the copy gets its own project id, so the two never mix. The project open now is not changed.
    /// Going to the Apple IIgs, its limits apply to the copy: Game > Apple IIgs > Check lists what doesn't fit.
    /// </summary>
    private void MakeMachineCopyMenuItem_Click(object sender, RoutedEventArgs e)
    {
        if (_currentProjectFilePath is null || _currentProjectFolder is null || _currentProjectId is null) return;
        if (_projectStyle is not (GameStyle.Ultima6 or GameStyle.Ultima5) || (sender as FrameworkElement)?.Tag is not string target)
        {
            MessageBox.Show(this, "A copy for another machine is made for Ultima 5 and Ultima 6 projects.",
                "Make a Copy for Another Machine", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }
        if (CustomStatsBlock(target) is { } why) { MessageBox.Show(this, why, "Make a Copy", MessageBoxButton.OK, MessageBoxImage.Information); return; }
        string targetName = MachineCopyName(target), styleName = _projectStyle == GameStyle.Ultima5 ? "Ultima 5" : "Ultima 6";
        if (MessageBox.Show(this, $"This project is saved first, then copied whole into a new folder as an {styleName} {targetName} project - "
                + "maps, objects, characters, events, sprites, sounds and settings. This project stays as it is.\n\nGo on?",
                $"Make a Copy for {targetName}", MessageBoxButton.OKCancel, MessageBoxImage.Question) != MessageBoxResult.OK) return;
        if (!SaveProject()) return;

        string name = $"{_currentProjectName} ({targetName})";
        var pick = new SaveFileDialog
        {
            Title = $"The {targetName} copy - put it in a new, empty folder",
            Filter = "Sandcastle Project (*.msrp)|*.msrp",
            FileName = name + ".msrp",
            InitialDirectory = Path.GetDirectoryName(_currentProjectFolder.TrimEnd('\\', '/')) ?? _currentProjectFolder
        };
        if (pick.ShowDialog(this) != true) return;
        string folder = Path.GetDirectoryName(pick.FileName) ?? "";
        if (string.Equals(Path.GetFullPath(folder).TrimEnd('\\'), Path.GetFullPath(_currentProjectFolder).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase))
        {
            MessageBox.Show(this, "Pick another folder: a project's files (shapes.sdbx, objects.sdbx...) live beside it, so two projects can't share one.",
                $"Make a Copy for {targetName}", MessageBoxButton.OK, MessageBoxImage.Warning);
            return;
        }
        if (Directory.GetFiles(folder, "*.msrp").Length > 0 || File.Exists(Path.Combine(folder, "shapes.sdbx")))
        {
            MessageBox.Show(this, "That folder already holds a project. Pick a new, empty folder (Save dialog: right-click > New > Folder).",
                $"Make a Copy for {targetName}", MessageBoxButton.OK, MessageBoxImage.Warning);
            return;
        }
        try
        {
            WriteMachineCopy(pick.FileName, _currentProjectName ?? name, target); // the same name: it is the game's title (only the file says which machine)
        }
        catch (Exception ex)
        {
            MessageBox.Show(this, $"The copy could not be made: {ex.Message}", $"Make a Copy for {targetName}", MessageBoxButton.OK, MessageBoxImage.Error);
            return;
        }
        string limits = target == GameMachine.AppleIIgs
            ? "\n\nThe Apple IIgs has its own limits (16 colours, tiles 16 x 16, sizes): open the copy and use Game > Apple IIgs > Check to see anything that doesn't fit."
            : target == GameMachine.Mega65
            ? "\n\nThe MEGA65 has its own limits (16 x 16 tiles, maps of at most 256 x 256): open the copy and use Game > MEGA65 Check to see anything that doesn't fit."
            : target == GameMachine.Commodore64
            ? "\n\nThe Commodore 64 has its own limits (its 16 colours, 16 x 16 tiles, maps of 128 x 128): open the copy and use Tools > Commodore 64 Check to see anything that doesn't fit."
            : "";
        if (MessageBox.Show(this, $"Made: {pick.FileName}{limits}\n\nOpen the {targetName} copy now? (This project is closed - it was saved.)",
                $"Make a Copy for {targetName}", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        if (!CloseCurrentProject("opening the copy")) return;
        LoadProjectFromPath(pick.FileName);
    }

    /// <summary>The project as it is in the editor, written into msrpPath's folder as a new project (its own id) for machine.</summary>
    private void WriteMachineCopy(string msrpPath, string name, string machine)
    {
        string folder = Path.GetDirectoryName(msrpPath) ?? "";
        var newId = Guid.NewGuid();
        ProjectFiles.SaveShapeSdbx(Path.Combine(folder, "shapes.sdbx"), newId, _spriteDatabase);
        ProjectFiles.SaveObjectsSdbx(Path.Combine(folder, "objects.sdbx"), newId, _bookDatabase);
        ProjectFiles.SaveAudiosSdbx(Path.Combine(folder, "audios.sdbx"), newId, _resourceDatabase);
        VideoStore.Save(Path.Combine(folder, "videos.sdbx"), newId, _videoDatabase);
        var payload = CurrentPayload();
        payload.Manifest = new ProjectManifest
        {
            ProjectId = newId, ProjectName = name, Platform = _currentProjectPlatform ?? "Windows", CreatedAtUtc = DateTime.UtcNow,
            Style = _projectStyle, Machine = machine
        };
        ProjectFiles.SaveManifest(msrpPath, payload);
        // The maker's own files beside the project (pictures, notes) come along too.
        if (_currentProjectFolder is null) return;
        foreach (var file in Directory.GetFiles(_currentProjectFolder))
        {
            string ext = Path.GetExtension(file).ToLowerInvariant();
            if (ext is ".msrp" or ".sdbx" or ".tmp" || Path.GetFileName(file).StartsWith("~$")) continue;
            string to = Path.Combine(folder, Path.GetFileName(file));
            if (!File.Exists(to)) File.Copy(file, to);
        }
    }
}
