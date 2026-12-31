using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using NAudio.Wave;
using SandcastleRpgMaker.AI;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Sound Composer's REAL AI (b1149): a local language model on the video card you talk with - typed or spoken (the 🎤 button,
/// offline speech recognition) - that answers, asks questions and has a personality, and whose only job is sound: it writes the
/// effect or the music for the window's machine (SID, Apple IIgs, MEGA65, Paula...) and the window takes it. Its level follows the
/// video card (a red notice says which); under 4 GB it is hidden and the notice says why. Everything runs offline after the
/// one-time downloads (H:\SandcastleAI\sound).
/// </summary>
public sealed class SoundAiPanel : StackPanel
{
    private static LocalBrain? _brain;          // (one brain at a time: the video card's memory)
    private static string _brainKey = "";
    private static LocalEars? _ears;

    private readonly Func<string> _platform;
    private readonly Action<ComposerSong> _made;
    private readonly AiTier _tier;
    private readonly AiModel? _model;
    private readonly TextBox _log = new() { IsReadOnly = true, TextWrapping = TextWrapping.Wrap, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Height = 190, Margin = new Thickness(0, 4, 0, 4) };
    private readonly TextBox _ask = new() { TextWrapping = TextWrapping.Wrap, AcceptsReturn = false, MinHeight = 24 };
    private readonly Button _send = new() { Content = "Send", Width = 70, Margin = new Thickness(4, 0, 0, 0) };
    private readonly Button _mic = new() { Content = "🎤 Speak", Width = 90, Margin = new Thickness(4, 0, 0, 0), ToolTip = "Click, speak, click again: your words go to the AI" };
    private readonly Button _download = new() { Margin = new Thickness(0, 4, 0, 0) };
    private readonly ProgressBar _progress = new() { Height = 10, Visibility = Visibility.Collapsed, Maximum = 1 };
    private readonly StackPanel _chat = new();
    private readonly MelodyAnimation _cartoon = new();   // (waking up / composing, with its progress bar - b1150)
    private static double _lastWakeSeconds = 25;
    private readonly StackPanel _where = new();
    private readonly TextBlock _whereText = new() { TextWrapping = TextWrapping.Wrap, Foreground = Brushes.DimGray };
    private WaveInEvent? _wave;
    private readonly List<float> _heard = new();
    private bool _busy;

    public SoundAiPanel(Func<string> platform, Action<ComposerSong> made)
    {
        _platform = platform; _made = made;
        var (card, mb) = AiCard.Best();
        _tier = AiCard.TierOf(mb);
        _model = AiCard.ModelFor(_tier);
        Children.Add(new TextBlock { Text = AiCard.Notice(card, mb, _tier), Foreground = Brushes.Red, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 2, 0, 4) });
        if (_tier == AiTier.Disabled || _model is null) return; // (the AI hidden - the notice says why)

        Children.Add(new TextBlock { Text = "The composer (AI) - talk to Melody: ask for any sound or music", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 2, 0, 0) });
        _download.Click += async (_, _) => await DownloadBrain();
        Children.Add(_download);
        var where = new Button { Content = "Change folder...", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(0, 2, 0, 0) };
        where.Click += (_, _) =>
        {
            var pick = new Microsoft.Win32.OpenFolderDialog { Title = "Where to keep the AI's brain (a few GB)", InitialDirectory = AiCard.Folder };
            if (pick.ShowDialog(Window.GetWindow(this)) == true) { AiCard.Folder = pick.FolderName; ShowState(); }
        };
        _where.Children.Add(where);
        Children.Add(_where);
        Children.Add(_progress);
        _chat.Children.Add(_cartoon);
        _chat.Children.Add(_log);
        var row = new DockPanel();
        DockPanel.SetDock(_mic, Dock.Right); DockPanel.SetDock(_send, Dock.Right);
        row.Children.Add(_mic); row.Children.Add(_send); row.Children.Add(_ask);
        _chat.Children.Add(row);
        Children.Add(_chat);
        _send.Click += async (_, _) => await Send(_ask.Text);
        _ask.KeyDown += async (_, e) => { if (e.Key == System.Windows.Input.Key.Enter) { e.Handled = true; await Send(_ask.Text); } };
        _mic.Click += async (_, _) => await ToggleMic();
        ShowState();
    }

    private void ShowState()
    {
        bool have = _model is not null && AiCard.Have(_model);
        _download.Visibility = have ? Visibility.Collapsed : Visibility.Visible;
        _download.Content = $"Download the AI's brain ({_model!.Name}, about {_model.ApproxBytes / 1e9:0.#} GB - once; then it works offline)";
        if (!_where.Children.Contains(_whereText)) _where.Children.Insert(0, _whereText);
        _whereText.Text = $"Kept in: {AiCard.Folder}" + (!have && AiCard.FreeBytes() < _model.ApproxBytes + 200_000_000 ? $"  - NOT ENOUGH ROOM there ({AiCard.FreeBytes() / 1e9:0.#} GB free): choose another folder." : "");
        _where.Visibility = have ? Visibility.Collapsed : Visibility.Visible;
        _chat.IsEnabled = have;
        if (have && _log.Text.Length == 0) Say("Melody", $"Hi! I'm Melody, your sound designer. I'm writing for {_platform()} - ask me for any sound effect or music: a dog barking, a door creaking, a spooky dungeon tune...");
    }

    private async Task DownloadBrain()
    {
        _download.IsEnabled = false; _progress.Visibility = Visibility.Visible;
        try
        {
            await AiCard.DownloadAsync(_model!, new Progress<double>(p => _progress.Value = p), CancellationToken.None);
        }
        catch (Exception ex) { MessageBox.Show(Window.GetWindow(this), "The download stopped: " + ex.Message + "\nClick again to carry on from where it stopped.", "Sound Composer AI"); }
        _download.IsEnabled = true; _progress.Visibility = Visibility.Collapsed;
        ShowState();
    }

    private void Say(string who, string words)
    {
        _log.AppendText((_log.Text.Length > 0 ? "\n\n" : "") + who + ": " + words);
        _log.ScrollToEnd();
    }

    private async Task Send(string words)
    {
        words = words.Trim();
        if (words.Length == 0 || _busy) return;
        _busy = true; _send.IsEnabled = false; _ask.Text = "";
        Say("You", words);
        try
        {
            string platform = _platform();
            string key = AiCard.PathOf(_model!) + "|" + platform;
            if (_brain is null || _brainKey != key)
            {
                _brain?.Dispose(); _brain = null;
                string path = AiCard.PathOf(_model!);
                _cartoon.Start(MelodyAnimation.Mode.Wake);
                var woke = DateTime.Now;
                var tick = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(200) };
                tick.Tick += (_, _) => _cartoon.Progress(Math.Min(0.95, (DateTime.Now - woke).TotalSeconds / _lastWakeSeconds));
                tick.Start();
                try { _brain = await Task.Run(() => new LocalBrain(path, ComposerAiSpec.SystemPrompt(platform))); }
                finally { tick.Stop(); _cartoon.Stop(); }
                _lastWakeSeconds = Math.Max(3, (DateTime.Now - woke).TotalSeconds);
                _brainKey = key;
            }
            _log.AppendText("\n\nMelody: ");
            _cartoon.Start(MelodyAnimation.Mode.Compose);
            int pieces = 0;
            string answer;
            try
            {
                answer = await Task.Run(() => _brain.AskAsync(words, piece => Dispatcher.Invoke(() =>
                {
                    pieces++;
                    _cartoon.Progress(Math.Min(0.95, pieces / 420.0)); // (a sound's answer: about 200-450 pieces)
                    if (!piece.Contains('<') && !_inSound) _log.AppendText(piece); else _inSound = true;
                    _log.ScrollToEnd();
                })));
            }
            finally { _cartoon.Stop(); }
            _inSound = false;
            var (song, _) = ComposerAiSpec.Read(answer, platform);
            if (song is not null)
            {
                _made(song);
                _log.AppendText($"\n   [\"{song.Name}\" is in the composer now - {song.Channels.Count} channel(s), {song.Rows} rows. Press play!]");
            }
            else if (answer.Contains("<sound>"))
                _log.AppendText("\n   [I tried to write the sound but got it muddled - ask me again?]");
            _log.ScrollToEnd();
        }
        catch (Exception ex) { Say("Melody", "(I couldn't think just now: " + ex.Message + ")"); _brain?.Dispose(); _brain = null; }
        _busy = false; _send.IsEnabled = true;
    }
    private bool _inSound;

    // ---- speaking: 16 kHz mono from the microphone, then the ears (whisper) ----
    private async Task ToggleMic()
    {
        if (_wave is not null)
        {
            _wave.StopRecording(); _wave.Dispose(); _wave = null;
            _mic.Content = "🎤 Speak";
            var samples = _heard.ToArray(); _heard.Clear();
            if (samples.Length < 8000) return;
            try
            {
                if (!AiCard.Have(AiCard.Ears))
                {
                    Say("Melody", "(fetching my ears - a small one-time download...)");
                    await AiCard.DownloadAsync(AiCard.Ears, new Progress<double>(p => _progress.Value = p), CancellationToken.None);
                }
                _ears ??= await Task.Run(() => new LocalEars(AiCard.PathOf(AiCard.Ears)));
                string words = await Task.Run(() => _ears.HearAsync(samples));
                if (words.Length > 0) await Send(words);
            }
            catch (Exception ex) { Say("Melody", "(I couldn't hear that: " + ex.Message + ")"); }
            return;
        }
        try
        {
            _wave = new WaveInEvent { WaveFormat = new WaveFormat(16000, 16, 1), BufferMilliseconds = 100 };
            _wave.DataAvailable += (_, e) => { for (int i = 0; i + 1 < e.BytesRecorded; i += 2) _heard.Add(BitConverter.ToInt16(e.Buffer, i) / 32768f); };
            _heard.Clear();
            _wave.StartRecording();
            _mic.Content = "⏹ Stop";
        }
        catch (Exception ex) { _wave = null; MessageBox.Show(Window.GetWindow(this), "No microphone: " + ex.Message, "Sound Composer AI"); }
    }
}
