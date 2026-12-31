using System.Diagnostics;
using System.IO;
using System.Text.Json;
using System.Windows;
using System.Windows.Threading;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Security Officer (b1152 - the user: two editors could open the same project at once, "a disaster"). While a project is open
/// the editor holds "ProjectName-SecurityOfficer.msrp.lock" beside it: Windows keeps that file locked for this editor only (no one may
/// delete or rename it meanwhile), and lets it go by itself the moment the editor ends - closed, crashed, killed, a power cut, a reset,
/// a reboot - so a project can never be locked for good. Inside it: which editor holds it (its process and when that started), the
/// computer, when Windows last started, and a heartbeat every 30 seconds. Like a white blood cell (the user): each heartbeat it checks
/// the file is still there and still its own - gone or changed, it makes a new one at once; if it can't, the editor won't save until it
/// can (Guarded). Another editor opening the project finds it locked and is told who has it ("open anyway" offered, and asked outright if
/// that editor seems stuck). The project file itself is never written to for this (a big .msrp is the whole project).
/// </summary>
internal static class SecurityOfficer
{
    private sealed record Holder(int ProcessId, DateTime ProcessStarted, string Machine, string User, DateTime WindowsStarted, DateTime Opened, DateTime Heartbeat);

    private static FileStream? _held;
    private static string? _heldPath;
    private static DispatcherTimer? _beat;
    private static Holder? _me;
    private static bool _open;      // a project is open under the Officer
    private static bool _guarding = true;

    /// <summary>False while the lock could not be made again (the editor then refuses to save).</summary>
    public static bool Guarded => !_open || _guarding;

    public static string LockPathOf(string msrpPath) =>
        Path.Combine(Path.GetDirectoryName(msrpPath) ?? "", Path.GetFileNameWithoutExtension(msrpPath) + "-SecurityOfficer.msrp.lock");

    private static DateTime WindowsStarted() => DateTime.Now - TimeSpan.FromMilliseconds(Environment.TickCount64);

    /// <summary>The project taken for this editor: true - it may open (also when the user chose "open anyway"); false - it stays shut.</summary>
    public static bool TryTake(string msrpPath, Window owner)
    {
        Release();
        string path = LockPathOf(msrpPath);
        try
        {
            Hold(path);
            _open = true; _guarding = true;
            _beat = new DispatcherTimer { Interval = TimeSpan.FromSeconds(30) };
            _beat.Tick += (_, _) => Patrol();
            _beat.Start();
            return true;
        }
        catch (IOException)
        {
            // locked: another editor (alive - Windows would have let it go otherwise) has it open
            var other = Read(path);
            string who = other is null ? "another Sandcastle RPG Maker" : $"another Sandcastle RPG Maker (on {other.Machine}, opened {other.Opened:HH:mm})";
            bool stuck = other is not null && (DateTime.Now - other.Heartbeat > TimeSpan.FromMinutes(2) || other.Machine == Environment.MachineName && !Alive(other));
            string text = stuck
                ? $"This project is held by {who}, but that editor seems stuck - it hasn't answered for {(int)(DateTime.Now - other!.Heartbeat).TotalMinutes} minutes.\n\nOpen it here anyway? (Close the other editor first if you can: two editors saving the same project would spoil it.)"
                : $"This project is already open in {who}.\n\nTwo editors working on the same project would spoil it - close it there first.\n\nOpen it here anyway? (Not recommended.)";
            var answer = MessageBox.Show(owner, text, "Security Officer", MessageBoxButton.YesNo, stuck ? MessageBoxImage.Warning : MessageBoxImage.Stop, MessageBoxResult.No);
            return answer == MessageBoxResult.Yes;
        }
        catch (UnauthorizedAccessException)
        {
            return true; // (a read-only folder - a CD, a shared drive: nothing to guard with, the project opens as before)
        }
    }

    // the file opened for this editor only (others may read who holds it; no one may write, delete or rename it), our details in it
    private static void Hold(string path)
    {
        var stream = new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.Read, 4096, FileOptions.DeleteOnClose);
        // (taken: any old file here was left by an editor that ended without closing - Windows had let it go, so it was stale)
        var me = Process.GetCurrentProcess();
        _me = new Holder(me.Id, me.StartTime, Environment.MachineName, Environment.UserName, WindowsStarted(), _me?.Opened ?? DateTime.Now, DateTime.Now);
        _held = stream; _heldPath = path;
        Write();
    }

    // each heartbeat: still there, still ours? Else a new one at once; can't - no saving until it can.
    private static void Patrol()
    {
        if (_heldPath is null || _me is null) return;
        bool ok = File.Exists(_heldPath) && Read(_heldPath) is { } h && h.ProcessId == _me.ProcessId && h.ProcessStarted == _me.ProcessStarted;
        if (ok) { _me = _me with { Heartbeat = DateTime.Now }; Write(); _guarding = true; return; }
        string path = _heldPath;
        try { _held?.Dispose(); } catch { }
        _held = null;
        try { Hold(path); _guarding = true; }
        catch { _guarding = false; _heldPath = path; } // (tried again next heartbeat)
    }

    /// <summary>The project let go (closed, another opened, the editor ending): the file goes with it.</summary>
    public static void Release()
    {
        _beat?.Stop(); _beat = null;
        try { _held?.Dispose(); } catch { }
        _held = null; _heldPath = null; _me = null; _open = false; _guarding = true;
    }

    /// <summary>The Doctor's "unlock": a lock file nobody holds (left by an editor that ended) taken away. False if an editor holds it.</summary>
    public static bool Unlock(string msrpPath)
    {
        string path = LockPathOf(msrpPath);
        if (!File.Exists(path)) return true;
        if (_heldPath is not null && string.Equals(_heldPath, path, StringComparison.OrdinalIgnoreCase)) return false;
        try { File.Delete(path); return true; } catch { return false; }
    }

    private static bool Alive(Holder h)
    {
        if (Math.Abs((h.WindowsStarted - WindowsStarted()).TotalMinutes) > 2) return false; // Windows started again since: a reboot / power cut
        try { var p = Process.GetProcessById(h.ProcessId); return Math.Abs((p.StartTime - h.ProcessStarted).TotalSeconds) < 2; } // (its number taken by another program: not it)
        catch { return false; }
    }

    private static void Write()
    {
        if (_held is null || _me is null) return;
        try
        {
            var bytes = JsonSerializer.SerializeToUtf8Bytes(_me);
            _held.SetLength(0); _held.Position = 0; _held.Write(bytes); _held.Flush(true);
        }
        catch { }
    }

    private static Holder? Read(string path)
    {
        try
        {
            if (_held is not null && string.Equals(path, _heldPath, StringComparison.OrdinalIgnoreCase))
            {
                _held.Position = 0;
                return JsonSerializer.Deserialize<Holder>(_held);
            }
            using var s = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            return JsonSerializer.Deserialize<Holder>(s);
        }
        catch { return null; }
    }
}
