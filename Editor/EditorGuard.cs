using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The editor's guard (b902, the user 2026-12-22): it watches for trouble - an error the editor didn't expect, Windows'
/// handles running out (every window, picture and animated tile uses some; a program gets 10,000), memory running out.
/// First it fights it off: tile animations pause, memory is cleared up, the error is caught and the editor goes on, and it
/// says so. If the trouble keeps coming, a countdown: Save my work (a backup of the last save is kept first) and the
/// editor closes; no answer by the end - it closes without saving. Every problem is written to EditorGuard.log beside the
/// editor, so the cause can be found. (A FailFast from inside .NET can't be caught by any program - those are cured at
/// their cause, as SafeTextAutomation.)
/// </summary>
internal static class EditorGuard
{
    [DllImport("user32.dll")] private static extern uint GetGuiResources(IntPtr hProcess, uint uiFlags);

    private static readonly List<DateTime> RecentErrors = new();
    private static DispatcherTimer? _watch;
    private static bool _warned, _countingDown, _pausedByGuard;
    private static Window? _banner;

    public static string LogPath => Path.Combine(AppContext.BaseDirectory, "EditorGuard.log");

    public static void Install(Application app)
    {
        AppDomain.CurrentDomain.UnhandledException += (_, e) =>
        {
            Log("Fatal (another thread)", e.ExceptionObject as Exception);
            // The program is going down: the last chance to save, if the screen still answers.
            try { app.Dispatcher.Invoke(() => Countdown("A fatal error happened outside the editor's windows. It cannot be stopped.", allowKeepGoing: false), TimeSpan.FromSeconds(40)); } catch { }
        };
        TaskScheduler.UnobservedTaskException += (_, e) => { Log("Background task", e.Exception); e.SetObserved(); };
        // Errors the editor caught itself: a sudden flood of them is a tremor before the quake.
        AppDomain.CurrentDomain.FirstChanceException += (_, _) => Interlocked.Increment(ref _firstChance);
        _watch = new DispatcherTimer(DispatcherPriority.Background) { Interval = TimeSpan.FromSeconds(2) };
        _watch.Tick += (_, _) => Check();
        _watch.Start();
        // The UI's heartbeat, felt from another thread: a frozen editor can't watch itself.
        var ui = app.Dispatcher;
        var heart = new Thread(() => Heartbeat(ui)) { IsBackground = true, Name = "Editor guard heartbeat" };
        heart.Start();
        EventManager.RegisterClassHandler(typeof(MainWindow), FrameworkElement.LoadedEvent, new RoutedEventHandler((w, _) => AddMenu(w as MainWindow)));
    }

    // ---------- What is watched (every 2 seconds, the last 2 minutes kept) ----------
    public sealed record Sample(DateTime At, int Gdi, int User, int Handles, long Memory, long Available, int Threads, double UiMs, int Caught);
    private static readonly List<Sample> History = new();
    private static int _firstChance, _lastFirstChance;
    private static double _uiMs; // the UI thread's last answer time (Heartbeat)
    private static long _lastBeat = Environment.TickCount64;
    private static bool _frozenWarned;
    public static string Level { get; private set; } = "Calm";
    public static string Forecast { get; private set; } = "";
    public static IReadOnlyList<Sample> Samples => History;
    public static event Action? Updated;

    // Windows' limits for one program.
    private const int GdiLimit = 10000, UserLimit = 10000, HandleLimit = 100000, ThreadLimit = 1000;

    private static void Heartbeat(Dispatcher ui)
    {
        while (true)
        {
            Thread.Sleep(1000);
            var sw = Stopwatch.StartNew();
            var op = ui.BeginInvoke(DispatcherPriority.Send, new Action(() => { }));
            if (op.Wait(TimeSpan.FromSeconds(1)) == DispatcherOperationStatus.Completed) { _uiMs = sw.Elapsed.TotalMilliseconds; _lastBeat = Environment.TickCount64; _frozenWarned = false; continue; }
            op.Wait(); // it answers late (or never)
            _uiMs = sw.Elapsed.TotalMilliseconds;
            if (_uiMs > 3000) Log($"The editor did not answer for {_uiMs / 1000:0.0} seconds", null);
            if (_uiMs > 8000 && !_frozenWarned && ui.Invoke(() => MainEditor() is not null))
            {
                _frozenWarned = true;
                ui.BeginInvoke(() => Warn($"The editor froze for {_uiMs / 1000:0} seconds. Tile animations are paused to lighten its load. Save your work (File > Save) - if it freezes again it may not come back."));
                ui.BeginInvoke(Defend);
            }
        }
    }

    private static Sample Measure()
    {
        var me = Process.GetCurrentProcess();
        int caught = _firstChance - _lastFirstChance; _lastFirstChance = _firstChance;
        return new Sample(DateTime.Now, (int)GetGuiResources(me.Handle, 0), (int)GetGuiResources(me.Handle, 1), me.HandleCount, me.PrivateMemorySize64,
            GC.GetGCMemoryInfo().TotalAvailableMemoryBytes, me.Threads.Count, _uiMs, caught);
    }

    /// <summary>Seconds until a value reaches its limit at the rate of the last minute (a straight line through it); null: not rising.</summary>
    private static double? SecondsToLimit(Func<Sample, double> value, double limit)
    {
        var last = History.Where(h => (DateTime.Now - h.At).TotalSeconds <= 60).ToList();
        if (last.Count < 8) return null;
        double t0 = last[0].At.Ticks / 1e7, n = last.Count, sx = 0, sy = 0, sxx = 0, sxy = 0;
        foreach (var h in last) { double x = h.At.Ticks / 1e7 - t0, y = value(h); sx += x; sy += y; sxx += x * x; sxy += x * y; }
        double den = n * sxx - sx * sx;
        if (den <= 0) return null;
        double slope = (n * sxy - sx * sy) / den;
        if (slope <= 0.0001) return null;
        double now = value(last[^1]);
        return now >= limit ? 0 : (limit - now) / slope;
    }

    private static void Check()
    {
        if (_countingDown || MainEditor() is null) return; // the editor only - a shipped game is not watched
        try
        {
            var s = Measure();
            History.Add(s);
            History.RemoveAll(h => (DateTime.Now - h.At).TotalSeconds > 120);
            long memLimit = s.Available > 0 ? s.Available * 85 / 100 : long.MaxValue;
            // How full each one is now, and when it would be full at this rate.
            var gauges = new (string Name, double Now, double Limit, Func<Sample, double> Get)[]
            {
                ("pictures (GDI)", s.Gdi, GdiLimit, h => h.Gdi),
                ("windows (USER)", s.User, UserLimit, h => h.User),
                ("handles", s.Handles, HandleLimit, h => h.Handles),
                ("memory", s.Memory, memLimit, h => h.Memory),
                ("threads", s.Threads, ThreadLimit, h => h.Threads),
            };
            double fullest = gauges.Max(g => g.Now / g.Limit);
            var soonest = gauges.Select(g => (g.Name, Secs: SecondsToLimit(g.Get, g.Limit))).Where(g => g.Secs is not null).OrderBy(g => g.Secs).FirstOrDefault();
            int caughtLast10 = History.Where(h => (DateTime.Now - h.At).TotalSeconds <= 10).Sum(h => h.Caught);
            bool tremors = caughtLast10 >= 200; // a flood of errors caught inside the editor
            bool slow = s.UiMs > 1500;
            Forecast = soonest.Name is null ? "Steady - nothing is climbing." : $"At this rate the {soonest.Name} run out in about {Human(soonest.Secs!.Value)}.";

            string level = fullest >= 0.93 || soonest.Secs is < 30 ? "Danger" : fullest >= 0.75 || soonest.Secs is < 180 || tremors || slow ? "Strain" : "Calm";
            if (level != Level) Log($"Guard level {Level} -> {level}: GDI {s.Gdi}, USER {s.User}, handles {s.Handles}, memory {s.Memory >> 20} MB of {s.Available >> 20} MB, threads {s.Threads}, UI {s.UiMs:0} ms, errors caught in 10 s {caughtLast10}. {Forecast}", null);
            Level = level;
            Updated?.Invoke();
            if (level == "Danger")
            {
                Defend(hard: true);
                var again = Measure();
                if (again.Gdi >= GdiLimit * 0.93 || again.User >= UserLimit * 0.93 || again.Memory >= memLimit * 0.93 || soonest.Secs is < 30)
                    Countdown($"The editor is about to run out of room. {Forecast}\n(pictures {again.Gdi}, windows {again.User} of 10,000; memory {again.Memory >> 20} MB.)", allowKeepGoing: true);
                return;
            }
            if (level == "Strain")
            {
                Defend(hard: false);
                if (!_warned)
                {
                    string why = tremors ? $"the editor is catching a flood of errors ({caughtLast10} in 10 seconds)" : slow ? $"the editor is slow to answer ({s.UiMs / 1000:0.0} s)" : Forecast;
                    Warn($"Early warning: {why}\n\nThe guard is easing the load (tile animations paused, memory cleared). Close windows you don't need, and save your work (File > Save) so you are ready if it gets worse.");
                }
                return;
            }
            if (_warned) // calm again
            {
                _warned = false;
                CloseBanner();
                if (_pausedByGuard) { AnimationClock.Off = false; _pausedByGuard = false; Log("Calm again: tile animations back on", null); }
            }
        }
        catch { }
    }

    private static string Human(double secs) => secs < 90 ? $"{secs:0} seconds" : $"{secs / 60:0} minutes";

    [DllImport("psapi.dll")] private static extern bool EmptyWorkingSet(IntPtr hProcess);

    /// <summary>Everything that can be done to keep going, step by step: tile animations paused, memory given back; hard - the big
    /// pictures' memory compacted, the working set handed back to Windows, closed windows' leftovers cleared.</summary>
    private static void Defend() => Defend(hard: false);
    private static void Defend(bool hard)
    {
        if (!AnimationClock.Off) { AnimationClock.Off = true; _pausedByGuard = true; Log("Defence: tile animations paused", null); }
        try
        {
            if (hard) System.Runtime.GCSettings.LargeObjectHeapCompactionMode = System.Runtime.GCLargeObjectHeapCompactionMode.CompactOnce;
            GC.Collect(); GC.WaitForPendingFinalizers(); GC.Collect();
            if (hard) { EmptyWorkingSet(Process.GetCurrentProcess().Handle); Log("Defence: memory compacted and handed back", null); }
        }
        catch { }
    }

    // ---------- Tools > Editor Guard: the gauges, live ----------
    private static void AddMenu(MainWindow? main)
    {
        if (main is null || main.IsGameHost || main.ToolsMenu.Items.OfType<MenuItem>().Any(m => (string?)m.Tag == "guard")) return;
        var item = new MenuItem { Header = "Editor Guard...", Tag = "guard", ToolTip = "The editor's health, live: what it uses of Windows' limits, how fast it answers, and the forecast." };
        item.Click += (_, _) => ShowGauges(main);
        main.ToolsMenu.Items.Add(new Separator());
        main.ToolsMenu.Items.Add(item);
    }

    private static void ShowGauges(Window owner)
    {
        var text = new TextBlock { FontFamily = new FontFamily("Consolas"), FontSize = 13, Margin = new Thickness(12) };
        var w = new Window { Title = "Editor Guard", Content = text, SizeToContent = SizeToContent.WidthAndHeight, Owner = owner, ResizeMode = ResizeMode.NoResize };
        void Bar(System.Text.StringBuilder sb, string name, double now, double limit, string shown)
        {
            int filled = (int)Math.Round(Math.Clamp(now / limit, 0, 1) * 30);
            sb.AppendLine($"{name,-16} [{new string('#', filled)}{new string('.', 30 - filled)}] {shown}");
        }
        void Refresh()
        {
            if (History.Count == 0) { text.Text = "Measuring..."; return; }
            var s = History[^1];
            var sb = new System.Text.StringBuilder();
            sb.AppendLine($"Level: {Level}      tile animations: {(AnimationClock.Off ? "paused" : "running")}");
            sb.AppendLine(Forecast);
            sb.AppendLine();
            Bar(sb, "Pictures (GDI)", s.Gdi, GdiLimit, $"{s.Gdi} / {GdiLimit}");
            Bar(sb, "Windows (USER)", s.User, UserLimit, $"{s.User} / {UserLimit}");
            Bar(sb, "Handles", s.Handles, HandleLimit, $"{s.Handles}");
            long ml = s.Available > 0 ? s.Available * 85 / 100 : 1;
            Bar(sb, "Memory", s.Memory, ml, $"{s.Memory >> 20} MB / {ml >> 20} MB");
            Bar(sb, "Threads", s.Threads, ThreadLimit, $"{s.Threads}");
            Bar(sb, "Answer time", Math.Min(s.UiMs, 2000), 2000, $"{s.UiMs:0} ms");
            sb.AppendLine($"Errors caught in the last 10 s: {History.Where(h => (DateTime.Now - h.At).TotalSeconds <= 10).Sum(h => h.Caught)}");
            sb.AppendLine();
            sb.Append($"Log: {LogPath}");
            text.Text = sb.ToString();
        }
        Action handler = () => w.Dispatcher.BeginInvoke(Refresh);
        Updated += handler;
        w.Closed += (_, _) => Updated -= handler;
        Refresh();
        w.Show();
    }

    /// <summary>An error the editor itself didn't expect (not a game's - those have their own handling): caught, and the editor goes on.</summary>
    public static void UiError(DispatcherUnhandledExceptionEventArgs args)
    {
        Log("Editor error", args.Exception);
        args.Handled = true; // fought off: the editor goes on
        var now = DateTime.Now;
        RecentErrors.RemoveAll(t => (now - t).TotalSeconds > 30);
        RecentErrors.Add(now);
        Defend();
        if (RecentErrors.Count >= 3 || args.Exception is OutOfMemoryException or StackOverflowException or InsufficientExecutionStackException)
        {
            Countdown($"The editor keeps hitting errors ({RecentErrors.Count} in 30 seconds) - the last one: {args.Exception.Message}", allowKeepGoing: true);
            return;
        }
        Warn($"The editor caught an error and is fighting it off (animations paused, memory cleared). Save your work soon (File > Save).\n\n{args.Exception.Message}");
    }

    private static void Warn(string text)
    {
        _warned = true;
        try
        {
            CloseBanner();
            var main = MainEditor();
            var panel = new StackPanel { Margin = new Thickness(12) };
            panel.Children.Add(new TextBlock { Text = "Editor guard", FontWeight = FontWeights.Bold, FontSize = 15, Margin = new Thickness(0, 0, 0, 6) });
            panel.Children.Add(new TextBlock { Text = text, TextWrapping = TextWrapping.Wrap, Width = 420 });
            var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 10, 0, 0) };
            var save = new Button { Content = "Save now", Padding = new Thickness(10, 3, 10, 3), Margin = new Thickness(0, 0, 6, 0) };
            var ok = new Button { Content = "OK", Padding = new Thickness(10, 3, 10, 3) };
            save.Click += (_, _) => { SaveWork(); CloseBanner(); };
            ok.Click += (_, _) => CloseBanner();
            buttons.Children.Add(save); buttons.Children.Add(ok);
            panel.Children.Add(buttons);
            _banner = new Window { Title = "Editor guard", Content = panel, SizeToContent = SizeToContent.WidthAndHeight, ResizeMode = ResizeMode.NoResize, Topmost = true,
                WindowStartupLocation = main is null ? WindowStartupLocation.CenterScreen : WindowStartupLocation.CenterOwner, Owner = main, ShowActivated = true };
            _banner.Closed += (_, _) => _banner = null;
            _banner.Show();
        }
        catch { }
    }

    private static void CloseBanner() { try { _banner?.Close(); } catch { } _banner = null; }

    /// <summary>The trouble keeps coming: save and close, close, or (if it can) keep going at your own risk - 20 seconds, then it closes without saving.</summary>
    private static void Countdown(string why, bool allowKeepGoing)
    {
        if (_countingDown) return;
        _countingDown = true;
        CloseBanner();
        Defend();
        int left = 20;
        string choice = "";
        var dlg = new Window { Title = "Editor guard - the editor is unstable", SizeToContent = SizeToContent.WidthAndHeight, ResizeMode = ResizeMode.NoResize, Topmost = true, WindowStartupLocation = WindowStartupLocation.CenterScreen };
        var panel = new StackPanel { Margin = new Thickness(14) };
        panel.Children.Add(new TextBlock { Text = "The editor is under attack", FontWeight = FontWeights.Bold, FontSize = 16, Foreground = Brushes.DarkRed, Margin = new Thickness(0, 0, 0, 6) });
        panel.Children.Add(new TextBlock { Text = why + "\n\nIt tried to fight it off (animations paused, memory cleared). Save your work now?", TextWrapping = TextWrapping.Wrap, Width = 460 });
        var clock = new TextBlock { FontSize = 22, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 10, 0, 4), HorizontalAlignment = HorizontalAlignment.Center };
        panel.Children.Add(clock);
        panel.Children.Add(new TextBlock { Text = "No answer by the end: the editor closes without saving.", Foreground = Brushes.DimGray, HorizontalAlignment = HorizontalAlignment.Center });
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 12, 0, 0) };
        Button B(string text, string c) { var b = new Button { Content = text, Padding = new Thickness(12, 4, 12, 4), Margin = new Thickness(4, 0, 4, 0) }; b.Click += (_, _) => { choice = c; dlg.Close(); }; buttons.Children.Add(b); return b; }
        B("Yes - save my work and close", "save");
        B("No - close without saving", "close");
        if (allowKeepGoing) B("Keep working (at my own risk)", "keep");
        panel.Children.Add(buttons);
        dlg.Content = panel;
        var timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        void Show() => clock.Text = $"{left} second{(left == 1 ? "" : "s")}";
        Show();
        timer.Tick += (_, _) => { left--; Show(); if (left <= 0) { choice = "timeout"; dlg.Close(); } };
        timer.Start();
        try { dlg.ShowDialog(); } catch { }
        timer.Stop();
        Log($"Countdown answered: {(choice == "" ? "closed the box" : choice)}", null);
        _countingDown = false;
        if (choice == "keep" || choice == "") { RecentErrors.Clear(); return; } // the box closed by hand: it's up to the user
        if (choice == "save") SaveWork();
        Environment.Exit(1); // the attack goes through: the editor closes
    }

    private static MainWindow? MainEditor() => Application.Current?.Windows.OfType<MainWindow>().FirstOrDefault(w => !w.IsGameHost);

    /// <summary>Saved as File > Save does - the last save's files copied to a GuardBackup folder in the project first, in case this save is damaged.</summary>
    private static void SaveWork()
    {
        try
        {
            var main = MainEditor();
            if (main is null) return;
            if (main.ProjectFolder is { } folder && Directory.Exists(folder))
            {
                string backup = Path.Combine(folder, "GuardBackup_" + DateTime.Now.ToString("yyyyMMdd_HHmmss"));
                Directory.CreateDirectory(backup);
                foreach (var f in Directory.GetFiles(folder).Where(f => f.EndsWith(".msrp", StringComparison.OrdinalIgnoreCase) || f.EndsWith(".sdbx", StringComparison.OrdinalIgnoreCase)))
                    File.Copy(f, Path.Combine(backup, Path.GetFileName(f)), true);
            }
            bool ok = main.GuardSave();
            Log(ok ? "Saved by the guard" : "The guard's save did not go through", null);
        }
        catch (Exception ex) { Log("The guard's save failed", ex); }
    }

    public static void Log(string what, Exception? ex)
    {
        try
        {
            File.AppendAllText(LogPath, $"[{DateTime.Now:yyyy-MM-dd HH:mm:ss}] build {BuildInfo.CurrentBuild} - {what}{(ex is null ? "" : "\n" + ex)}\n\n");
        }
        catch { }
    }
}
