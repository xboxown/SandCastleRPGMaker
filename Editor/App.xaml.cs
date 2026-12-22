using System.Windows;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class App : Application
{
    /// <summary>
    /// The same program is both the editor and every game built with it: if
    /// a project has been merged into this .exe (Game > Build...), it starts
    /// straight into that game; otherwise it's the editor.
    /// </summary>
    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        SafeTextAutomation.Install(); // the crashes of 2026-12-22: text boxes without UI Automation's text ranges (b902)
        EditorGuard.Install(this); // the editor's guard: strain watched, errors fought off, a save countdown (b902)
        DispatcherUnhandledException += (_, args) =>
        {
            // A bug while a game runs: error 900 in the game's error paperdoll, and the game goes on (it can be saved or loaded) - unless it keeps happening.
            // An Ultima 8 game (its own engine): the same handling.
            var u8 = Windows.OfType<U8GameWindow>().FirstOrDefault(w => w.IsActive) ?? Windows.OfType<U8GameWindow>().FirstOrDefault();
            if (u8 is not null && u8.UnexpectedError(args.Exception)) { args.Handled = true; return; }
            if (u8 is { IsShippedGame: false })
            {
                GameDataException.ShowPlain(GameErrors.Unexpected, args.Exception.Message, null, u8.Title);
                args.Handled = true;
                u8.Close();
                return;
            }
            if (u8 is not null) { GameDataException.ShowPlain(GameErrors.Unexpected, args.Exception.Message, null, u8.Title); args.Handled = true; Shutdown(); return; }
            // An Ultima 6 game (its own engine): the same handling.
            var u6 = Windows.OfType<U6GameWindow>().FirstOrDefault(w => w.IsActive) ?? Windows.OfType<U6GameWindow>().FirstOrDefault();
            if (u6 is not null && u6.UnexpectedError(args.Exception)) { args.Handled = true; return; }
            if (u6 is { IsShippedGame: false })
            {
                GameDataException.ShowPlain(GameErrors.Unexpected, args.Exception.Message, null, u6.Title);
                args.Handled = true;
                u6.Close();
                return;
            }
            if (u6 is not null) { GameDataException.ShowPlain(GameErrors.Unexpected, args.Exception.Message, null, u6.Title); args.Handled = true; Shutdown(); return; }
            var game = Windows.OfType<GameTestWindow>().FirstOrDefault(w => w.IsActive) ?? Windows.OfType<GameTestWindow>().FirstOrDefault();
            if (game is not null && game.UnexpectedError(args.Exception)) { args.Handled = true; return; }
            if (game is { IsShippedGame: false })
            {
                // Game Test: the game closes, the editor (and its unsaved work) stays.
                GameDataException.ShowPlain(GameErrors.Unexpected, args.Exception.Message, null, game.Title);
                args.Handled = true;
                game.Close();
                return;
            }
            if (game is not null || Windows.OfType<MainWindow>().All(w => w.IsGameHost))
            {
                GameDataException.ShowPlain(GameErrors.Unexpected, args.Exception.Message, null, game?.Title ?? "Game");
                args.Handled = true;
                Shutdown();
                return;
            }
            EditorGuard.UiError(args); // the editor itself: caught and fought off, a countdown if it keeps coming (b902)
        };
        bool isGame;
        string msrpPath;
        string? dataFolder;
        try { isGame = GameBundle.TryExtractEmbeddedGame(Environment.ProcessPath, out msrpPath, out dataFolder); }
        catch (GameDataException ex)
        {
            GameDataException.ShowPlain(ex.Number, ex.Message, ex.MsrpPath, System.IO.Path.GetFileNameWithoutExtension(Environment.ProcessPath ?? "Game"));
            Shutdown();
            return;
        }
        if (isGame)
        {
            var host = new MainWindow { DataFolderOverride = dataFolder, IsGameHost = true }; // never shown - it only loads the embedded project, exactly like File > Open
            if (!host.RunStandaloneGame(msrpPath)) Shutdown();
            return;
        }
        SplashWindow.ShowWhileLoading(); // the splash screen, on its own thread while the editor loads (SplashWindow.cs)
        var editor = new MainWindow();
        editor.Closed += (_, _) => Shutdown();
        editor.ContentRendered += (_, _) => SplashWindow.CloseWhenEditorShown();
        MainWindow = editor;
        editor.Show();
        // A project named on the command line (or a .msrp double-clicked): opened as File > Open does.
        if (e.Args.FirstOrDefault(a => a.EndsWith(".msrp", StringComparison.OrdinalIgnoreCase) && System.IO.File.Exists(a)) is { } project)
        {
            editor.Dispatcher.BeginInvoke(() => editor.OpenFromCommandLine(project), System.Windows.Threading.DispatcherPriority.ApplicationIdle);
            // Testing only: the player's game data written, then closed (MainWindow.PlayerBuild.cs).
            if (Environment.GetEnvironmentVariable("SANDCASTLE_EXPORT_PLAYER_DATA") is { Length: > 0 } exportTo)
                editor.Dispatcher.BeginInvoke(() => editor.ExportPlayerDataForTesting(exportTo), System.Windows.Threading.DispatcherPriority.ApplicationIdle);
            // Testing only: the PlayStation 3 package Build makes, written, then closed (MainWindow.Ps3Build.cs).
            else if (Environment.GetEnvironmentVariable("SANDCASTLE_BUILD_PS3_PKG") is { Length: > 0 } pkgTo)
                editor.Dispatcher.BeginInvoke(() => editor.BuildPs3PackageForTesting(pkgTo), System.Windows.Threading.DispatcherPriority.ApplicationIdle);
            else if (Environment.GetEnvironmentVariable("SANDCASTLE_BUILD_LINUX_DEB") is { Length: > 0 } debTo) // testing: Ubuntu's .deb (MainWindow.LinuxBuild.cs)
                editor.Dispatcher.BeginInvoke(() => editor.BuildLinuxDebForTesting(debTo), System.Windows.Threading.DispatcherPriority.ApplicationIdle);
        }
    }
}
