using System.IO;
using System.Reflection;
using System.Windows;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The final edition (FINAL-EDITION-PLAN.md stage 5): a project made with an older editor (it still has containers or books of the
/// old kind) is upgraded as it opens - by Dr. Sandcastle (MigrationHelperWindow): a copy of the project folder kept first, the
/// containers and books made objects and every reference re-pointed (Engine/ProjectUpgrader.cs), checked, then saved. If the
/// check finds anything, nothing is saved and the project opens as it was. Built games (IsGameHost) never do it.
/// </summary>
public partial class MainWindow
{
    private bool _migrating;

    /// <summary>Everything the project saves that may point at a container or book (besides objects, containers, books, maps).</summary>
    private List<object> UpgradeRoots()
    {
        var roots = new List<object>();
        var skip = new HashSet<string> { nameof(_objectDatabase), nameof(_containerDatabase), nameof(_bookDatabase), nameof(_worlds), nameof(_map) };
        foreach (var f in typeof(MainWindow).GetFields(BindingFlags.NonPublic | BindingFlags.Instance))
        {
            if (skip.Contains(f.Name)) continue;
            var ft = f.FieldType;
            bool engine = (ft.Namespace ?? "").StartsWith("SandcastleRpgMaker.Engine") || (ft.IsGenericType && ft.GetGenericArguments().Any(g => (g.Namespace ?? "").StartsWith("SandcastleRpgMaker.Engine")));
            if (engine && f.GetValue(this) is { } v) roots.Add(v);
        }
        return roots;
    }

    private List<MapData> UpgradeMaps()
    {
        var maps = _worlds.ToList();
        if (_map is not null && !maps.Contains(_map)) maps.Add(_map);
        return maps;
    }

    /// <summary>After a project opens: the upgrade if it needs it (Dr. Sandcastle).</summary>
    private void MigrateIfNeeded()
    {
        if (_migrating || IsGameHost || !ProjectUpgrader.Needed(_containerDatabase, _bookDatabase) || _currentProjectFolder is null) return;
        _migrating = true; // (once: set before it is queued)
        Dispatcher.BeginInvoke(async () =>
        {
            if (!ProjectUpgrader.Needed(_containerDatabase, _bookDatabase)) { _migrating = false; return; }
            string name = _currentProjectName is { Length: > 0 } n ? n : "your project";
            var doc = new MigrationHelperWindow(name) { Owner = this };
            doc.Show();
            async Task Beat(int ms = 600) => await Task.Delay(ms);
            try
            {
                await Beat(900);
                doc.Say($"Found {_containerDatabase.Containers.Count} container(s) and {_bookDatabase.Books.Count} book(s) of the old kind.");
                doc.Progress(0.05);
                await Beat();
                // 1. the copy kept first
                string folder = _currentProjectFolder!.TrimEnd('\\', '/');
                string backup = folder + " (before the final edition)";
                if (Directory.Exists(backup)) backup += " " + DateTime.Now.ToString("yyyy-MM-dd HH-mm-ss");
                doc.Say("First, a copy of the whole project, just in case: " + Path.GetFileName(backup));
                await Task.Run(() => CopyFolder(folder, backup));
                doc.Progress(0.15);
                await Beat();
                // 2. the operation
                doc.Say("Now the operation - containers and books become objects...");
                ProjectUpgrader.Report? report = null;
                string lastStep = "";
                report = ProjectUpgrader.Upgrade(_objectDatabase, _containerDatabase, _bookDatabase, UpgradeMaps(), UpgradeRoots(), (f, what) =>
                {
                    doc.Progress(0.15 + f * 0.7);
                    if (what != lastStep) { lastStep = what; doc.Say(what + "..."); }
                });
                await Beat();
                foreach (var step in report.Steps) { doc.Say(step); await Beat(450); }
                if (!report.Ok)
                {
                    foreach (var p in report.Problems.Take(8)) doc.Say("Hmm: " + p);
                    doc.Say("I won't save anything - your project opens exactly as it was (and the copy is there too). Please send this list to the editor's maker.");
                    doc.Finished(false);
                    _migrating = true; // (the reopening below must not start me again)
                    string path = _currentProjectFilePath!;
                    LoadProjectFromPath(path);
                    _migrating = false;
                    return;
                }
                // 3. saved
                doc.Say("All stitched up. Saving...");
                bool saved = SaveProject();
                doc.Progress(0.95);
                await Beat();
                doc.Say(saved ? $"Done! {report.Containers} container(s) and {report.Books} book(s) are objects now - find them in the Object Editor (folder \"Containers and Books (upgraded)\"). The copy from before is beside your project." : "The repair worked, but saving didn't - use File > Save Project.");
                ShowMapInEditor();
                doc.Finished(true);
            }
            catch (Exception ex)
            {
                doc.Say("Oh dear - something went wrong: " + ex.Message + ". Nothing was saved; the copy from before is safe.");
                doc.Finished(false);
            }
            finally { _migrating = false; }
        }, System.Windows.Threading.DispatcherPriority.ApplicationIdle);
    }

    private static void CopyFolder(string from, string to)
    {
        Directory.CreateDirectory(to);
        foreach (var dir in Directory.GetDirectories(from, "*", SearchOption.AllDirectories))
            Directory.CreateDirectory(dir.Replace(from, to));
        foreach (var file in Directory.GetFiles(from, "*", SearchOption.AllDirectories))
            File.Copy(file, file.Replace(from, to), overwrite: true);
    }
}
