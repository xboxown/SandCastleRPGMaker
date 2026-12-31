using System.Diagnostics;
using System.Text;
using LLama;
using LLama.Common;
using LLama.Sampling;
using LLama.Transformers;
using Microsoft.Win32;
using Whisper.net;

namespace SandcastleRpgMaker.AI;

/// <summary>How clever the editor's AIs may be on this PC - by the video card's own memory (the user, 2026-12-31): a stronger card a
/// smarter AI, a weaker one simpler and more limited; under 4 GB (or no usable card) no AI at all - it is hidden and a red notice
/// says why. The most it ever uses: "25% of Claude" (the Full tier) - one job needs no more. The same rule for the art AI.</summary>
public enum AiTier { Disabled, Low, Good, Full }

public sealed record AiModel(string Name, string FileName, string Url, long ApproxBytes, string Level);

public static class AiCard
{
    /// <summary>The video card with the most memory of its own: its name and megabytes (Windows' driver record - right for any make
    /// of card; the WMI number stops at 4 GB). (null, 0): none found.</summary>
    public static (string? Name, long Megabytes) Best()
    {
        string? bestName = null; long best = 0;
        try
        {
            using var cls = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}");
            if (cls is not null)
                foreach (var sub in cls.GetSubKeyNames().Where(n => n.All(char.IsDigit)))
                {
                    using var k = cls.OpenSubKey(sub);
                    if (k is null) continue;
                    long bytes = k.GetValue("HardwareInformation.qwMemorySize") switch { long l => l, byte[] b when b.Length >= 8 => BitConverter.ToInt64(b, 0), _ => 0 };
                    if (bytes == 0 && k.GetValue("HardwareInformation.MemorySize") is int i) bytes = (uint)i;
                    if (bytes > best) { best = bytes; bestName = k.GetValue("DriverDesc") as string; }
                }
        }
        catch { }
        if (best == 0) // (an NVIDIA card's own tool, if the registry said nothing)
            try
            {
                var p = Process.Start(new ProcessStartInfo("nvidia-smi", "--query-gpu=name,memory.total --format=csv,noheader,nounits") { RedirectStandardOutput = true, UseShellExecute = false, CreateNoWindow = true });
                var line = p?.StandardOutput.ReadLine(); p?.WaitForExit(3000);
                if (line?.Split(',') is [var n, var m] && long.TryParse(m.Trim(), out long mb)) return (n.Trim(), mb);
            }
            catch { }
        return (bestName, best / (1024 * 1024));
    }

    public static AiTier TierOf(long megabytes) => megabytes switch { < 3900 => AiTier.Disabled, < 7800 => AiTier.Low, < 11800 => AiTier.Good, _ => AiTier.Full };

    /// <summary>The words for the red notice: the card, its level, the AI's.</summary>
    public static string Notice(string? card, long megabytes, AiTier tier) => tier switch
    {
        AiTier.Disabled => $"AI DISABLED: {(card ?? "no video card found")} has {megabytes / 1024.0:0.#} GB of its own memory - the AI needs at least 4 GB on the video card. A basic AI on less would be useless, so it is turned off.",
        AiTier.Low => $"Your video card: {card} ({megabytes / 1024.0:0.#} GB) - LOW level. The AI is simpler and more limited: short answers, fewer ideas. A card with 8 GB or more makes it smarter.",
        AiTier.Good => $"Your video card: {card} ({megabytes / 1024.0:0.#} GB) - GOOD level. The AI understands detailed requests; close to the highest level (a 12 GB card reaches the top).",
        _ => $"Your video card: {card} ({megabytes / 1024.0:0.#} GB) - FULL level: the AI at its highest (the cap - a bigger card adds no more)."
    };

    /// <summary>Each tier's brain: a GGUF model, downloaded once (then all offline).</summary>
    public static AiModel? ModelFor(AiTier tier) => tier switch
    {
        AiTier.Low => new("Qwen2.5 3B Instruct", "Qwen2.5-3B-Instruct-Q4_K_M.gguf", "https://huggingface.co/bartowski/Qwen2.5-3B-Instruct-GGUF/resolve/main/Qwen2.5-3B-Instruct-Q4_K_M.gguf", 1_930_000_000, "low"),
        AiTier.Good => new("Qwen2.5 7B Instruct", "Qwen2.5-7B-Instruct-Q4_K_M.gguf", "https://huggingface.co/bartowski/Qwen2.5-7B-Instruct-GGUF/resolve/main/Qwen2.5-7B-Instruct-Q4_K_M.gguf", 4_680_000_000, "good"),
        AiTier.Full => new("Qwen2.5 14B Instruct", "Qwen2.5-14B-Instruct-Q4_K_M.gguf", "https://huggingface.co/bartowski/Qwen2.5-14B-Instruct-GGUF/resolve/main/Qwen2.5-14B-Instruct-Q4_K_M.gguf", 8_990_000_000, "full"),
        _ => null
    };

    /// <summary>The ears (speech to words): whisper.cpp's base English model, downloaded once.</summary>
    public static readonly AiModel Ears = new("Whisper base (English)", "ggml-base.en.bin", "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin", 148_000_000, "");

    /// <summary>Where the models live: the folder chosen before (remembered), else a drive's \SandcastleAI\sound that has them already,
    /// else the drive with the most free space (a full drive can't take a brain of gigabytes - b1149).</summary>
    public static string Folder
    {
        get => _folder ??= PickFolder();
        set { _folder = value; try { Directory.CreateDirectory(System.IO.Path.GetDirectoryName(Remembered)!); File.WriteAllText(Remembered, value); } catch { } }
    }
    private static string? _folder;
    private static string Remembered => System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "SandcastleRpgMaker", "ai-sound-folder.txt");
    private static string PickFolder()
    {
        try { if (File.Exists(Remembered) && File.ReadAllText(Remembered).Trim() is { Length: > 0 } r) return r; } catch { }
        var drives = DriveInfo.GetDrives().Where(d => d.IsReady && d.DriveType is DriveType.Fixed).ToList();
        foreach (var d in drives)
        {
            string f = System.IO.Path.Combine(d.RootDirectory.FullName, "SandcastleAI", "sound");
            if (Directory.Exists(f) && Directory.EnumerateFiles(f, "*.gguf").Any()) return f;
        }
        var roomiest = drives.OrderByDescending(d => d.AvailableFreeSpace).FirstOrDefault();
        return System.IO.Path.Combine(roomiest?.RootDirectory.FullName ?? @"C:\", "SandcastleAI", "sound");
    }
    /// <summary>Free bytes where the models go.</summary>
    public static long FreeBytes() { try { return new DriveInfo(System.IO.Path.GetPathRoot(Folder)!).AvailableFreeSpace; } catch { return long.MaxValue; } }

    public static string PathOf(AiModel m) => System.IO.Path.Combine(Folder, m.FileName);
    public static bool Have(AiModel m) => File.Exists(PathOf(m));

    /// <summary>Downloads a model once (resumes a broken download), reporting 0-1.</summary>
    public static async Task DownloadAsync(AiModel m, IProgress<double> progress, CancellationToken cancel)
    {
        Directory.CreateDirectory(Folder);
        string part = PathOf(m) + ".part";
        using var http = new HttpClient { Timeout = TimeSpan.FromHours(6) };
        http.DefaultRequestHeaders.UserAgent.ParseAdd("SandcastleRpgMaker/1.0");
        long have = File.Exists(part) ? new FileInfo(part).Length : 0;
        using var req = new HttpRequestMessage(HttpMethod.Get, m.Url);
        if (have > 0) req.Headers.Range = new System.Net.Http.Headers.RangeHeaderValue(have, null);
        using var resp = await http.SendAsync(req, HttpCompletionOption.ResponseHeadersRead, cancel);
        resp.EnsureSuccessStatusCode();
        if (resp.StatusCode != System.Net.HttpStatusCode.PartialContent) have = 0; // (the server sent it all again)
        long total = have + (resp.Content.Headers.ContentLength ?? m.ApproxBytes);
        await using (var src = await resp.Content.ReadAsStreamAsync(cancel))
        await using (var dst = new FileStream(part, have > 0 ? FileMode.Append : FileMode.Create, FileAccess.Write, FileShare.None, 1 << 20))
        {
            var buf = new byte[1 << 20]; int n; long done = have;
            while ((n = await src.ReadAsync(buf, cancel)) > 0)
            {
                await dst.WriteAsync(buf.AsMemory(0, n), cancel);
                done += n; progress.Report(Math.Min(1, done / (double)total));
            }
        }
        File.Move(part, PathOf(m), true);
    }
}

/// <summary>A local chat brain (llama.cpp through LLamaSharp, on the video card by Vulkan): one conversation, its system words kept.</summary>
public sealed class LocalBrain : IDisposable
{
    private readonly LLamaWeights _weights;
    private readonly LLamaContext _context;
    private readonly ChatSession _session;

    private static bool _native;
    [System.Runtime.InteropServices.DllImport("kernel32", CharSet = System.Runtime.InteropServices.CharSet.Unicode, SetLastError = true)]
    private static extern bool SetDllDirectory(string path);
    /// <summary>llama.cpp's Vulkan build (any make of video card) loaded first, from its folder: the .NET Standard LLamaSharp the editor
    /// uses (.NET 8) only asks Windows for "llama.dll" by name - the one already loaded is then the one it gets.</summary>
    public static void UseVulkan()
    {
        if (_native) return;
        _native = true;
        string dir = System.IO.Path.Combine(AppContext.BaseDirectory, "runtimes", "win-x64", "native", "vulkan");
        if (!File.Exists(System.IO.Path.Combine(dir, "llama.dll"))) return;
        SetDllDirectory(dir);
        System.Runtime.InteropServices.NativeLibrary.Load(System.IO.Path.Combine(dir, "ggml-base.dll"));
        foreach (var cpu in new[] { "avx2", "avx", "noavx" }) // (ggml.dll needs a CPU part too - not in the Vulkan folder)
        {
            string c = System.IO.Path.Combine(AppContext.BaseDirectory, "runtimes", "win-x64", "native", cpu, "ggml-cpu.dll");
            if (File.Exists(c) && System.Runtime.InteropServices.NativeLibrary.TryLoad(c, out _)) break;
        }
        foreach (var dll in new[] { "ggml-base.dll", "ggml-vulkan.dll", "ggml.dll", "llama.dll", "mtmd.dll" })
            if (File.Exists(System.IO.Path.Combine(dir, dll))) System.Runtime.InteropServices.NativeLibrary.Load(System.IO.Path.Combine(dir, dll));
    }

    public LocalBrain(string modelPath, string systemPrompt)
    {
        UseVulkan();
        var p = new ModelParams(modelPath) { ContextSize = 4096, GpuLayerCount = 999 };
        _weights = LLamaWeights.LoadFromFile(p);
        _context = _weights.CreateContext(p);
        var history = new ChatHistory();
        history.AddMessage(AuthorRole.System, systemPrompt);
        _session = new ChatSession(new InteractiveExecutor(_context), history)
            .WithHistoryTransform(new PromptTemplateTransformer(_weights, withAssistant: true));
    }

    /// <summary>The user's words answered: each piece of the answer as it comes, then the whole.</summary>
    public async Task<string> AskAsync(string words, Action<string>? piece = null, CancellationToken cancel = default)
    {
        var sb = new StringBuilder();
        var inference = new InferenceParams { MaxTokens = 3000, AntiPrompts = new List<string> { "<|im_end|>", "<|endoftext|>" }, SamplingPipeline = new DefaultSamplingPipeline { Temperature = 0.7f } };
        await foreach (var t in _session.ChatAsync(new ChatHistory.Message(AuthorRole.User, words), inference, cancel))
        {
            sb.Append(t);
            piece?.Invoke(t);
        }
        return sb.ToString().Replace("<|im_end|>", "").Trim();
    }

    public void Dispose() { _context.Dispose(); _weights.Dispose(); }
}

/// <summary>The ears: 16 kHz mono speech to words (whisper.cpp through Whisper.net), offline.</summary>
public sealed class LocalEars : IDisposable
{
    private readonly WhisperFactory _factory;
    public LocalEars(string modelPath) => _factory = WhisperFactory.FromPath(modelPath);

    public async Task<string> HearAsync(float[] samples16k, CancellationToken cancel = default)
    {
        using var proc = _factory.CreateBuilder().WithLanguage("en").Build();
        var sb = new StringBuilder();
        await foreach (var seg in proc.ProcessAsync(samples16k, cancel)) sb.Append(seg.Text);
        return sb.ToString().Trim();
    }

    public void Dispose() => _factory.Dispose();
}
