using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using Microsoft.Win32;
using NAudio.Wave;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Tools > Sound Composer (Task E, the user 2026-12-23): music and sound effects for every platform, ONE song format (ComposerSong).
/// A tracker (channels of rows - the keyboard plays notes in like a piano), a mixing desk (each channel's fader, pan, mute, solo,
/// reverb send), the instruments (waves or recorded samples, envelopes, vibrato), and a tab per machine with that machine's own
/// gadgets: Paula (stereo / mono, separation, the power-LED filter, A500 filter, PAL), the Vampire's SAGA, MorphOS, AmigaOS 4, the
/// IIgs's Ensoniq, the MEGA65's audio DMA and SIDs, the PS2's SPU2 and its reverb rooms, the PS3, and a full mixing desk (EQ,
/// reverb, compressor, limiter) for Windows / Linux / Mac. The tab chosen is how Play sounds (ComposerSynth: as that machine plays
/// it). An Ultima 6 Apple IIgs or MEGA65 project has its own machine's tab only. The AI composes from your words (ComposerAi).
/// </summary>
public sealed class SoundComposerWindow : Window
{
    private readonly ResourceDatabase _resources;
    private ResourceEntry? _entry;
    private ComposerSong _song = new();
    private ComposerSong? _undo;
    private int _row, _channel, _octave = 4, _instrument;
    private readonly string[] _platforms;
    private readonly TrackerGrid _tracker;
    private readonly ScrollViewer _trackerScroll;
    private readonly TabControl _tabs = new() { Margin = new Thickness(0, 6, 0, 0) };
    private readonly StackPanel _mixer = new() { Orientation = Orientation.Horizontal };
    private readonly ListBox _instrumentList = new() { Height = 110 };
    private readonly StackPanel _instrumentPanel = new();
    private readonly TextBox _name = new() { Width = 220, VerticalAlignment = VerticalAlignment.Center };
    private readonly RadioButton _music = new() { Content = "Music", GroupName = "ckind", Margin = new Thickness(8, 0, 4, 0), VerticalAlignment = VerticalAlignment.Center },
        _effect = new() { Content = "Sound effect", GroupName = "ckind", VerticalAlignment = VerticalAlignment.Center };
    private readonly CheckBox _loop = new() { Content = "Loops", Margin = new Thickness(8, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBox _rows = new() { Width = 50, VerticalAlignment = VerticalAlignment.Center };
    private readonly Knob _bpm = new("BPM", 40, 240, 120), _rpb = new("Rows/beat", 1, 8, 4);
    private readonly TextBox _ask = new() { AcceptsReturn = true, TextWrapping = TextWrapping.Wrap, Height = 54, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
    private readonly TextBlock _answer = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 0) };
    private readonly TextBlock _cellInfo = new() { Margin = new Thickness(0, 6, 0, 0) };
    private readonly TextBlock _limits = new() { TextWrapping = TextWrapping.Wrap, Foreground = Brushes.DarkRed, Margin = new Thickness(0, 4, 0, 0) };
    private readonly ComboBox _cellEffect = new() { Width = 110, ItemsSource = Enum.GetValues<ComposerEffect>() };
    private readonly TextBox _cellEffectValue = new() { Width = 46 }, _cellVolume = new() { Width = 46 };
    private WaveOutEvent? _out;
    private bool _loading;

    public event Action<ResourceEntry>? Saved;
    private static string Folder => Path.Combine(Path.GetTempPath(), "SandcastleRpgMaker", "composer");
    private string Platform => _tabs.SelectedItem is TabItem { Tag: string p } ? p : _song.Platform;

    /// <param name="platforms">The tabs offered: every platform, or only the project's own machine (IIgs / MEGA65).</param>
    /// <param name="startPlatform">The tab chosen at first (the Build's platform).</param>
    public SoundComposerWindow(ResourceDatabase resources, ResourceEntry? entry, string[] platforms, string startPlatform)
    {
        _resources = resources;
        _entry = entry;
        _platforms = platforms;
        if (entry?.ComposerSong is { } json && ComposerSong.FromJson(json) is { } s) _song = s;
        else _song.Platform = startPlatform;
        if (!_platforms.Contains(_song.Platform)) _song.Platform = _platforms[0];
        ComposerSynth.SampleLoader ??= LoadSample;
        Title = _platforms.Length == 1 ? $"{_platforms[0]} Sound Composer - music and sound effects" : "Sound Composer - music and sound effects for every platform";
        Width = 1400; Height = 900;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        _tracker = new TrackerGrid(this);

        var root = new DockPanel { Margin = new Thickness(8) };
        // ---- top: the song ----
        var top = new WrapPanel { Margin = new Thickness(0, 0, 0, 6) };
        top.Children.Add(Label("Name")); top.Children.Add(_name); top.Children.Add(_music); top.Children.Add(_effect); top.Children.Add(_loop);
        top.Children.Add(Label("   Rows")); top.Children.Add(_rows);
        top.Children.Add(_bpm); top.Children.Add(_rpb);
        top.Children.Add(Button("▶ Play", () => Play(0)));
        top.Children.Add(Button("▶ From the cursor", () => Play(_row)));
        top.Children.Add(Button("■ Stop", Stop));
        top.Children.Add(Button("+ Channel", AddChannel));
        top.Children.Add(Button("- Channel", RemoveChannel));
        top.Children.Add(Button("Undo", Undo));
        top.Children.Add(Button("Import a C64 SID song", ImportSid));
        top.Children.Add(Button("Export WAV...", ExportWav));
        top.Children.Add(Button("Save to the Sound Editor", Save));
        DockPanel.SetDock(top, Dock.Top);
        root.Children.Add(top);

        // ---- right: platform tabs, instruments, the AI ----
        var right = new StackPanel { Width = 470, Margin = new Thickness(8, 0, 0, 0) };
        foreach (var p in _platforms) _tabs.Items.Add(new TabItem { Header = p, Tag = p, Content = new ScrollViewer { Content = PlatformPanel(p), MaxHeight = 330, VerticalScrollBarVisibility = ScrollBarVisibility.Auto } });
        _tabs.SelectionChanged += (_, e) => { if (e.Source == _tabs && !_loading) { _song.Platform = Platform; ShowLimits(); } };
        right.Children.Add(Header(_platforms.Length == 1 ? $"{_platforms[0]} - its sound chip" : "The platform (each song is for one - saved in its own format, played only there)"));
        if (_platforms.Length == 1) _tabs.ItemContainerStyle = new Style(typeof(TabItem)) { Setters = { new Setter(UIElement.VisibilityProperty, Visibility.Collapsed) } }; // one machine: no tabs (as the C64's)
        right.Children.Add(_tabs);
        right.Children.Add(_limits);
        right.Children.Add(Header("Instruments"));
        var instButtons = new WrapPanel();
        instButtons.Children.Add(Button("+ Instrument", () => { _song.Instruments.Add(new ComposerInstrument { Name = $"Instrument {_song.Instruments.Count + 1}" }); ShowInstruments(); _instrumentList.SelectedIndex = _song.Instruments.Count - 1; }));
        instButtons.Children.Add(Button("- Instrument", () => { if (_song.Instruments.Count > 1 && _instrumentList.SelectedIndex >= 0) { _song.Instruments.RemoveAt(_instrumentList.SelectedIndex); ShowInstruments(); } }));
        right.Children.Add(instButtons);
        right.Children.Add(_instrumentList);
        right.Children.Add(new ScrollViewer { Content = _instrumentPanel, MaxHeight = 210, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        // the REAL AI (b1149): a local model on the video card - talked to, typed or spoken; hidden under 4 GB (its red notice says why)
        right.Children.Add(new SoundAiPanel(() => Platform, song =>
        {
            Remember();
            song.Name = song.Name is { Length: > 0 } ? song.Name : _song.Name;
            _song = song;
            _row = 0; _channel = 0;
            SongToControls();
        }));
        DockPanel.SetDock(right, Dock.Right);
        root.Children.Add(right);

        // ---- bottom: the mixing desk and the cell ----
        var bottom = new StackPanel();
        bottom.Children.Add(Header("Mixing desk (each channel)"));
        bottom.Children.Add(new ScrollViewer { Content = _mixer, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Disabled });
        var cell = new WrapPanel { Margin = new Thickness(0, 4, 0, 0) };
        cell.Children.Add(Label("This cell:  volume (0-64, empty = the instrument's)")); cell.Children.Add(_cellVolume);
        cell.Children.Add(Label("   effect")); cell.Children.Add(_cellEffect); cell.Children.Add(Label(" value")); cell.Children.Add(_cellEffectValue);
        bottom.Children.Add(cell);
        bottom.Children.Add(_cellInfo);
        bottom.Children.Add(new TextBlock { Foreground = Brushes.DimGray, TextWrapping = TextWrapping.Wrap, Text = "Keys: Z S X D C V G B H N J M = the lower octave, Q 2 W 3 E R 5 T 6 Y 7 U = the upper; 1 = note off; Delete = empty; arrows move; Tab = next channel; Page Up / Down = octave; 0-9 on the number pad = the instrument. Slide: cents per tick. Arpeggio: two semitone steps (as hex, 0x37 = +3 +7). Volume slide: per row." });
        DockPanel.SetDock(bottom, Dock.Bottom);
        root.Children.Add(bottom);

        _trackerScroll = new ScrollViewer { Content = _tracker, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Background = new SolidColorBrush(Color.FromRgb(20, 22, 30)) };
        root.Children.Add(_trackerScroll);
        Content = root;

        _name.TextChanged += (_, _) => { if (!_loading) _song.Name = _name.Text; };
        _music.Checked += (_, _) => { if (!_loading) _song.IsEffect = false; };
        _effect.Checked += (_, _) => { if (!_loading) _song.IsEffect = true; };
        _loop.Click += (_, _) => _song.Loop = _loop.IsChecked == true;
        _rows.LostFocus += (_, _) => { if (int.TryParse(_rows.Text, out int r)) { _song.Rows = Math.Clamp(r, 1, 4096); _tracker.Refresh(); } _rows.Text = _song.Rows.ToString(); };
        _bpm.ValueChanged += v => { if (!_loading) _song.Bpm = (int)v; };
        _rpb.ValueChanged += v => { if (!_loading) _song.RowsPerBeat = (int)v; };
        _instrumentList.SelectionChanged += (_, _) => { if (_instrumentList.SelectedIndex >= 0) { _instrument = _instrumentList.SelectedIndex; ShowInstrument(); } };
        _cellVolume.LostFocus += (_, _) => { Remember(); _song.Cell(_channel, _row).Volume = int.TryParse(_cellVolume.Text, out int v) ? Math.Clamp(v, 0, 64) : -1; _tracker.Refresh(); };
        _cellEffect.SelectionChanged += (_, _) => { if (_loading || _cellEffect.SelectedItem is not ComposerEffect e) return; _song.Cell(_channel, _row).Effect = e; _tracker.Refresh(); };
        _cellEffectValue.LostFocus += (_, _) => { if (TryNumber(_cellEffectValue.Text, out int v)) _song.Cell(_channel, _row).EffectValue = v; _tracker.Refresh(); };
        PreviewKeyDown += OnKey;
        Closed += (_, _) => Stop();
        SongToControls();
        Loaded += (_, _) => _tracker.Focus();
    }

    private static bool TryNumber(string t, out int v)
    {
        t = t.Trim();
        if (t.StartsWith("0x", StringComparison.OrdinalIgnoreCase)) return int.TryParse(t[2..], System.Globalization.NumberStyles.HexNumber, null, out v);
        return int.TryParse(t, out v);
    }

    private static TextBlock Label(string text) => new() { Text = text, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 4, 0) };
    private static TextBlock Header(string text) => new() { Text = text, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 8, 0, 2) };
    private static Button Button(string text, Action click)
    {
        var b = new Button { Content = text, Margin = new Thickness(4, 2, 0, 2), Padding = new Thickness(8, 2, 8, 2), VerticalAlignment = VerticalAlignment.Center };
        b.Click += (_, _) => click();
        return b;
    }

    // ---------------- the platforms' gadgets ----------------

    private UIElement PlatformPanel(string p)
    {
        var panel = new StackPanel { Margin = new Thickness(4) };
        var knobs = new WrapPanel();
        void K(string label, double min, double max, Func<double> get, Action<double> set, string tip)
        {
            var k = new Knob(label, min, max, get()) { ToolTip = tip };
            k.ValueChanged += v => { if (!_loading) set(v); };
            knobs.Children.Add(k);
            _refreshers.Add(() => k.Value = get());
        }
        void C(string label, Func<bool> get, Action<bool> set, string tip)
        {
            var c = new CheckBox { Content = label, ToolTip = tip, Margin = new Thickness(0, 3, 0, 0), IsChecked = get() };
            c.Click += (_, _) => set(c.IsChecked == true);
            panel.Children.Add(c);
            _refreshers.Add(() => c.IsChecked = get());
        }
        void L(string label, string[] items, Func<string> get, Action<string> set, string tip)
        {
            var row = new WrapPanel { Margin = new Thickness(0, 3, 0, 0) };
            var box = new ComboBox { Width = 160, ItemsSource = items, SelectedItem = get(), ToolTip = tip };
            box.SelectionChanged += (_, _) => { if (!_loading && box.SelectedItem is string s) set(s); };
            row.Children.Add(Label(label)); row.Children.Add(box);
            panel.Children.Add(row);
            _refreshers.Add(() => box.SelectedItem = get());
        }
        void Note(string text) => panel.Children.Add(new TextBlock { Text = text, TextWrapping = TextWrapping.Wrap, Foreground = Brushes.DimGray, Margin = new Thickness(0, 2, 0, 4) });
        var s = () => _song;
        switch (p)
        {
            case ComposerPlatform.Amiga68k:
                Note("Paula: 4 DMA channels of 8-bit samples - channels 1 and 4 on the left, 2 and 3 on the right. Played here as the Amiga plays it.");
                C("Stereo (off: mono, every channel in both speakers)", () => s().Paula.Stereo, v => s().Paula.Stereo = v, "Paula's hard left / right, or mono");
                C("Power-LED filter ON (the LED bright) - the 3.3 kHz low-pass; OFF = the LED dim", () => s().Paula.LedFilter, v => s().Paula.LedFilter = v, "The audio filter switched with the power LED (CIA-A PRA bit 1)");
                C("The A500's fixed output filter (4.4 kHz)", () => s().Paula.A500Filter, v => s().Paula.A500Filter = v, "The always-on low-pass of the A500 / A2000; off = an A1200's 28 kHz");
                C("PAL timing (off: NTSC)", () => s().Paula.Pal, v => s().Paula.Pal = v, "Paula's clock: 3546895 Hz PAL, 3579545 Hz NTSC");
                C("Volume ramp on channel changes (fewer clicks)", () => s().Paula.ChannelVolumeRamp, v => s().Paula.ChannelVolumeRamp = v, "The driver eases each channel's volume");
                K("Separation %", 0, 100, () => s().Paula.StereoSeparation, v => s().Paula.StereoSeparation = (int)v, "0 = mono, 100 = the real Amiga's hard panning");
                K("Sample kHz", 4, 28, () => s().Paula.SampleRate / 1000.0, v => s().Paula.SampleRate = (int)(v * 1000), "The rate the samples are stored at (Paula's period)");
                break;
            case ComposerPlatform.Vampire:
                Note("The Vampire V4's PAMELA (SAGA audio): 8 channels ($DFF400 + n x $10; channels 1-4 are also Paula's), 8 or 16-bit samples from Chip or Fast RAM, each channel its own left and right volume (0-128), one-shot or looping, stereo samples, the period on Paula's clock. Only the Vampire V4 build plays this song (saved as an 8-channel module).");
                C("16-bit samples (off: 8-bit, as Paula's) - CTL bit 0", () => s().Pamela.Bits16, v => s().Pamela.Bits16 = v, "SAUDnCTL bit 0");
                C("Sound effects one-shot (music loops) - CTL bit 1", () => s().Pamela.OneShotEffects, v => s().Pamela.OneShotEffects = v, "SAUDnCTL bit 1");
                C("Stereo samples - CTL bit 2", () => s().Pamela.StereoSamples, v => s().Pamela.StereoSamples = v, "SAUDnCTL bit 2: left / right in one sample");
                C("Channels 1-4 hard left / right as Paula's", () => s().Pamela.PaulaVoicesFirst, v => s().Pamela.PaulaVoicesFirst = v, "Off: PAMELA's own left / right volumes (SAUDnVOL) for every channel - the mixer's pan");
                C("Stereo (off: mono, every channel in both speakers)", () => s().Pamela.Stereo, v => s().Pamela.Stereo = v, "PAMELA's stereo out, or mono");
                C("Power LED on = the filter on (the 3.3 kHz low-pass); off = the LED dim, no filter", () => s().Pamela.LedFilter, v => s().Pamela.LedFilter = v, "Paula's audio filter, switched with the power LED (CIA-A $BFE001 bit 1) - set by the game as the song starts");
                K("Separation %", 0, 100, () => s().Pamela.StereoSeparation, v => s().Pamela.StereoSeparation = (int)v, "0 = mono .. 100 = the channels' full width");
                C("PAL clock (off: NTSC)", () => s().Pamela.Pal, v => s().Pamela.Pal = v, "3546895 / 3579545 Hz: the period = clock / rate");
                K("Channels", 4, 8, () => s().Pamela.Channels, v => s().Pamela.Channels = (int)v, "PAMELA's 8 (DMACON AUD0-3 + DMACON2 AUD4-7)");
                K("Sample kHz", 8, 56, () => s().Pamela.SampleRate / 1000.0, v => s().Pamela.SampleRate = (int)(v * 1000), "The rate the samples are stored at");
                K("Master", 0, 128, () => s().Pamela.MasterVolume, v => s().Pamela.MasterVolume = (int)v, "Scales every channel's left / right volume (no master register)");
                break;
            case ComposerPlatform.MorphOs:
                Note("MorphOS: AHI - any sound card, 16 channels or more, mixed in software.");
                L("Output", new[] { "AHI", "AHI (high quality)", "AHI (fast)" }, () => s().MorphOs.Output, v => s().MorphOs.Output = v, "The AHI mode");
                C("Reverb (AHI's echo)", () => s().MorphOs.Reverb, v => s().MorphOs.Reverb = v, "AHI's echo / reverb");
                K("Channels", 4, 32, () => s().MorphOs.Channels, v => s().MorphOs.Channels = (int)v, "AHI channels");
                K("Sample kHz", 8, 48, () => s().MorphOs.SampleRate / 1000.0, v => s().MorphOs.SampleRate = (int)(v * 1000), "The mixing rate");
                K("Master", 0, 100, () => s().MorphOs.MasterVolume, v => s().MorphOs.MasterVolume = (int)v, "Master volume");
                break;
            case ComposerPlatform.AmigaOs4:
                Note("AmigaOS 4: AHI on the Sam / X1000 / X5000 sound chips, mixed in software.");
                L("Output", new[] { "AHI", "AHI (high quality)" }, () => s().AmigaOs4.Output, v => s().AmigaOs4.Output = v, "The AHI mode");
                K("Channels", 4, 32, () => s().AmigaOs4.Channels, v => s().AmigaOs4.Channels = (int)v, "AHI channels");
                K("Sample kHz", 8, 48, () => s().AmigaOs4.SampleRate / 1000.0, v => s().AmigaOs4.SampleRate = (int)(v * 1000), "The mixing rate");
                K("Master", 0, 100, () => s().AmigaOs4.MasterVolume, v => s().AmigaOs4.MasterVolume = (int)v, "Master volume");
                break;
            case ComposerPlatform.Iigs:
                Note("The Apple IIgs's Ensoniq DOC: 32 oscillators (in pairs), 8-bit wavetables in 64 KB of sound RAM. Mono, unless a stereo card is fitted.");
                C("A stereo card (oscillators sent left / right)", () => s().Iigs.StereoCard, v => s().Iigs.StereoCard = v, "Without one the IIgs is mono");
                K("Oscillators", 2, 32, () => s().Iigs.Oscillators, v => s().Iigs.Oscillators = (int)v, "How many the music uses (the system keeps two)");
                L("Wave size", new[] { "256", "512", "1024", "2048", "4096", "8192", "16384", "32768" }, () => s().Iigs.WaveSize.ToString(), v => s().Iigs.WaveSize = int.Parse(v), "Each wavetable's bytes");
                K("Volume", 0, 15, () => s().Iigs.MasterVolume, v => s().Iigs.MasterVolume = (int)v, "The DOC's master volume (the Control Panel's)");
                K("Sound RAM KB", 16, 64, () => s().Iigs.SoundRamKb, v => s().Iigs.SoundRamKb = (int)v, "The samples' room");
                break;
            case ComposerPlatform.Mega65:
                Note("The MEGA65: the song plays note by note (the player's music driver): channels 1-2 on the audio DMA (8-bit samples of each instrument, its envelope stepped each frame), channels 3-5 on SID 1's three voices (their own envelopes). The game's sounds keep the DMA's other two channels.");
                C("Use the 4 audio DMA channels", () => s().Mega65.UseDmaChannels, v => s().Mega65.UseDmaChannels = v, "$D720-$D75F");
                C("16-bit DMA samples", () => s().Mega65.Use16Bit, v => s().Mega65.Use16Bit = v, "8-bit saves room");
                C("The SIDs play the channels past the DMA's four", () => s().Mega65.SidsForExtraChannels, v => s().Mega65.SidsForExtraChannels = v, "SID voices as extra channels");
                K("SIDs", 0, 4, () => s().Mega65.Sids, v => s().Mega65.Sids = (int)v, "How many SIDs the music uses");
                K("Sample kHz", 8, 44, () => s().Mega65.SampleRate / 1000.0, v => s().Mega65.SampleRate = (int)(v * 1000), "The DMA channels' rate");
                K("Master", 0, 255, () => s().Mega65.MasterVolume, v => s().Mega65.MasterVolume = (int)v, "The mixer's master");
                K("L/R mix %", 0, 100, () => s().Mega65.LeftRightMix, v => s().Mega65.LeftRightMix = (int)v, "How far channels are spread");
                break;
            case ComposerPlatform.Ps2:
                Note("The PlayStation 2's SPU2: 48 voices of ADPCM samples, ADSR in hardware, and its reverb rooms.");
                L("Reverb room", new[] { "Off", "Room", "Studio Small", "Studio Medium", "Studio Large", "Hall", "Space", "Echo" }, () => s().Ps2.Reverb, v => s().Ps2.Reverb = v, "The SPU2's reverb presets");
                C("ADPCM samples (off: raw PCM streams)", () => s().Ps2.Adpcm, v => s().Ps2.Adpcm = v, "The SPU2's own compression");
                K("Voices", 2, 48, () => s().Ps2.Voices, v => s().Ps2.Voices = (int)v, "How many voices the music uses");
                K("Reverb depth", 0, 100, () => s().Ps2.ReverbDepth, v => s().Ps2.ReverbDepth = (int)v, "How much reverb");
                K("Master", 0, 100, () => s().Ps2.MasterVolume, v => s().Ps2.MasterVolume = (int)v, "The SPU2's master");
                break;
            case ComposerPlatform.Ps3:
                Note("The PlayStation 3: mixed on the Cell (32 voices), stereo or 5.1 / 7.1 out.");
                L("Output", new[] { "Stereo", "5.1", "7.1" }, () => s().Ps3.Output, v => s().Ps3.Output = v, "The speakers");
                K("Voices", 2, 64, () => s().Ps3.Voices, v => s().Ps3.Voices = (int)v, "Voices");
                K("Sample kHz", 32, 48, () => s().Ps3.SampleRate / 1000.0, v => s().Ps3.SampleRate = (int)(v * 1000), "The rate");
                K("Reverb", 0, 100, () => s().Ps3.ReverbDepth, v => s().Ps3.ReverbDepth = (int)v, "Reverb depth");
                K("Master", 0, 100, () => s().Ps3.MasterVolume, v => s().Ps3.MasterVolume = (int)v, "Master");
                break;
            default:
                Note($"{p}: a full mixing desk - the faders below, plus the master section: a 3-band EQ, reverb, a compressor and a limiter.");
                K("Master %", 0, 100, () => s().Mixer.Master * 100, v => s().Mixer.Master = v / 100, "The master fader");
                K("Low dB", -12, 12, () => s().Mixer.EqLowDb, v => s().Mixer.EqLowDb = v, "Below 250 Hz");
                K("Mid dB", -12, 12, () => s().Mixer.EqMidDb, v => s().Mixer.EqMidDb = v, "250 Hz - 4 kHz");
                K("High dB", -12, 12, () => s().Mixer.EqHighDb, v => s().Mixer.EqHighDb = v, "Above 4 kHz");
                K("Reverb size", 0, 100, () => s().Mixer.ReverbSize * 100, v => s().Mixer.ReverbSize = v / 100, "The room");
                K("Reverb mix", 0, 100, () => s().Mixer.ReverbMix * 100, v => s().Mixer.ReverbMix = v / 100, "How much of it");
                K("Comp. thresh", -40, 0, () => s().Mixer.CompressorThresholdDb, v => s().Mixer.CompressorThresholdDb = v, "Compressor threshold (dB)");
                K("Comp. ratio", 1, 20, () => s().Mixer.CompressorRatio, v => s().Mixer.CompressorRatio = v, "Compressor ratio");
                C("Limiter (never clips)", () => s().Mixer.Limiter, v => s().Mixer.Limiter = v, "A soft limiter on the master");
                break;
        }
        panel.Children.Add(knobs);
        return panel;
    }
    private readonly List<Action> _refreshers = new();

    private void ShowLimits()
    {
        int max = ComposerPlatform.MaxChannels(Platform);
        _limits.Text = _song.Channels.Count > max ? $"{Platform} plays {max} channels at once - channels past {max} are not heard there." : "";
    }

    // ---------------- the song on the screen ----------------

    private void SongToControls()
    {
        _loading = true;
        _name.Text = _song.Name;
        (_song.IsEffect ? _effect : _music).IsChecked = true;
        _loop.IsChecked = _song.Loop;
        _rows.Text = _song.Rows.ToString();
        _bpm.Value = _song.Bpm;
        _rpb.Value = _song.RowsPerBeat;
        foreach (TabItem t in _tabs.Items) if (t.Tag as string == _song.Platform) _tabs.SelectedItem = t;
        foreach (var r in _refreshers) r();
        _loading = false;
        ShowInstruments();
        ShowMixer();
        ShowLimits();
        _tracker.Refresh();
        ShowCell();
    }

    private void ShowMixer()
    {
        _mixer.Children.Clear();
        for (int i = 0; i < _song.Channels.Count; i++)
        {
            var ch = _song.Channels[i];
            int index = i;
            var strip = new StackPanel { Width = 92, Margin = new Thickness(0, 0, 4, 0), Background = new SolidColorBrush(Color.FromRgb(236, 238, 244)) };
            var name = new TextBox { Text = ch.Name, Margin = new Thickness(2) };
            name.TextChanged += (_, _) => { ch.Name = name.Text; _tracker.Refresh(); };
            strip.Children.Add(name);
            var fader = new Slider { Orientation = Orientation.Vertical, Height = 90, Minimum = 0, Maximum = 1, Value = ch.Volume, HorizontalAlignment = HorizontalAlignment.Center, ToolTip = "Fader" };
            fader.ValueChanged += (_, e) => ch.Volume = e.NewValue;
            strip.Children.Add(fader);
            var pan = new Knob("Pan", -100, 100, ch.Pan * 100);
            pan.ValueChanged += v => ch.Pan = v / 100;
            strip.Children.Add(pan);
            var send = new Knob("Reverb", 0, 100, ch.ReverbSend * 100);
            send.ValueChanged += v => ch.ReverbSend = v / 100;
            strip.Children.Add(send);
            var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
            var mute = new ToggleButton { Content = "M", Width = 26, IsChecked = ch.Mute, ToolTip = "Mute" };
            mute.Click += (_, _) => ch.Mute = mute.IsChecked == true;
            var solo = new ToggleButton { Content = "S", Width = 26, IsChecked = ch.Solo, ToolTip = "Solo", Margin = new Thickness(4, 0, 0, 0) };
            solo.Click += (_, _) => ch.Solo = solo.IsChecked == true;
            buttons.Children.Add(mute); buttons.Children.Add(solo);
            strip.Children.Add(buttons);
            strip.Children.Add(new TextBlock { Text = $"Channel {index + 1}", HorizontalAlignment = HorizontalAlignment.Center, FontSize = 10 });
            _mixer.Children.Add(strip);
        }
    }

    private void ShowInstruments()
    {
        int keep = Math.Clamp(_instrument, 0, Math.Max(0, _song.Instruments.Count - 1));
        _instrumentList.ItemsSource = _song.Instruments.Select((i, n) => $"{n}: {i.Name} ({i.Wave})").ToList();
        _instrumentList.SelectedIndex = keep;
        ShowInstrument();
    }

    private void ShowInstrument()
    {
        _instrumentPanel.Children.Clear();
        if (_instrument < 0 || _instrument >= _song.Instruments.Count) return;
        var inst = _song.Instruments[_instrument];
        var name = new TextBox { Text = inst.Name, Width = 200 };
        name.LostFocus += (_, _) => { inst.Name = name.Text; ShowInstruments(); };
        var row = new WrapPanel();
        row.Children.Add(Label("Name")); row.Children.Add(name);
        var wave = new ComboBox { Width = 100, ItemsSource = Enum.GetValues<ComposerWave>(), SelectedItem = inst.Wave, Margin = new Thickness(6, 0, 0, 0) };
        wave.SelectionChanged += (_, _) => { if (wave.SelectedItem is ComposerWave w) { inst.Wave = w; ShowInstruments(); } };
        row.Children.Add(wave);
        // (b1150) its kind: pitched notes, non-pitched noise (its own controls), or a named drum (each machine's own recipe)
        var kind = new ComboBox { Width = 100, ItemsSource = Enum.GetValues<ComposerKind>(), SelectedItem = inst.Kind, Margin = new Thickness(6, 0, 0, 0), ToolTip = "Pitched: notes. Noise: hiss, wind, rain, explosions - no notes, its own controls. Percussion: a named drum, made for each machine's chip." };
        kind.SelectionChanged += (_, _) => { if (kind.SelectedItem is ComposerKind k) { inst.Kind = k; if (k == ComposerKind.Noise) inst.Wave = ComposerWave.Noise; ShowInstrument(); ShowInstruments(); } };
        row.Children.Add(Label("  Kind")); row.Children.Add(kind);
        if (inst.Kind == ComposerKind.Percussion)
        {
            var drum = new ComboBox { Width = 100, ItemsSource = Enum.GetValues<ComposerDrum>(), SelectedItem = inst.DrumType, Margin = new Thickness(6, 0, 0, 0) };
            drum.SelectionChanged += (_, _) => { if (drum.SelectedItem is ComposerDrum d) { inst.DrumType = d; ShowInstruments(); } };
            row.Children.Add(Label("  Drum")); row.Children.Add(drum);
        }
        _instrumentPanel.Children.Add(row);
        if (inst.Kind == ComposerKind.Percussion)
            _instrumentPanel.Children.Add(new TextBlock { Foreground = Brushes.DimGray, TextWrapping = TextWrapping.Wrap, Text = "A drum is made for each machine's own chip (the SID: pulse and triangle drops with its noise; the IIgs, MEGA65 and Amiga: sine drops and filtered noise). Type any note key: it writes a hit." });
        if (inst.Kind == ComposerKind.Noise || inst.Wave == ComposerWave.Noise)
        {
            // noise's own controls - not borrowed from pitch
            var nrow = new WrapPanel { Margin = new Thickness(0, 3, 0, 0) };
            var filter = new ComboBox { Width = 90, ItemsSource = Enum.GetValues<NoiseFilter>(), SelectedItem = inst.Filter };
            filter.SelectionChanged += (_, _) => { if (filter.SelectedItem is NoiseFilter f) inst.Filter = f; };
            nrow.Children.Add(Label("Noise filter")); nrow.Children.Add(filter);
            _instrumentPanel.Children.Add(nrow);
            var nk = new WrapPanel();
            void NK(string label, double min, double max, double value, Action<double> set) { var k = new Knob(label, min, max, value); k.ValueChanged += v => set(v); nk.Children.Add(k); }
            NK("Brightness %", 0, 100, inst.Brightness * 100, v => inst.Brightness = v / 100);
            NK("Length ms", 0, 5000, inst.NoiseLengthMs, v => inst.NoiseLengthMs = v);
            NK("Cutoff %", 0, 100, inst.FilterCutoff * 100, v => inst.FilterCutoff = v / 100);
            NK("Emphasis %", 0, 100, inst.FilterEmphasis * 100, v => inst.FilterEmphasis = v / 100);
            NK("Mod rate Hz", 0, 30, inst.NoiseModRate, v => inst.NoiseModRate = v);
            NK("Mod depth %", 0, 100, inst.NoiseModDepth * 100, v => inst.NoiseModDepth = v / 100);
            _instrumentPanel.Children.Add(nk);
        }
        if (inst.Wave == ComposerWave.Sample)
        {
            var srow = new WrapPanel { Margin = new Thickness(0, 3, 0, 0) };
            srow.Children.Add(Label(inst.SamplePath is { Length: > 0 } sp ? Path.GetFileName(sp) : "(no sample - its pitch is C-4)"));
            srow.Children.Add(Button("Choose a WAV...", () =>
            {
                var d = new OpenFileDialog { Filter = "Sounds (*.wav;*.mp3;*.ogg;*.aiff)|*.wav;*.mp3;*.ogg;*.aiff;*.aif|All files|*.*" };
                if (d.ShowDialog(this) == true) { inst.SamplePath = d.FileName; ShowInstrument(); }
            }));
            _instrumentPanel.Children.Add(srow);
        }
        var knobs = new WrapPanel();
        void K(string label, double min, double max, double value, Action<double> set) { var k = new Knob(label, min, max, value); k.ValueChanged += v => set(v); knobs.Children.Add(k); }
        K("Attack ms", 0, 3000, inst.AttackMs, v => inst.AttackMs = v);
        K("Decay ms", 1, 5000, inst.DecayMs, v => inst.DecayMs = v);
        K("Sustain %", 0, 100, inst.Sustain * 100, v => inst.Sustain = v / 100);
        K("Release ms", 1, 5000, inst.ReleaseMs, v => inst.ReleaseMs = v);
        K("Volume %", 0, 100, inst.Volume * 100, v => inst.Volume = v / 100);
        K("Pulse %", 1, 99, inst.PulseWidth * 100, v => inst.PulseWidth = v / 100);
        K("Transpose", -24, 24, inst.Transpose, v => inst.Transpose = (int)v);
        K("Detune ¢", -50, 50, inst.Detune, v => inst.Detune = v);
        K("Vibrato ¢", 0, 100, inst.VibratoDepth, v => inst.VibratoDepth = v);
        K("Vib. rate", 1, 12, inst.VibratoRate, v => inst.VibratoRate = v);
        _instrumentPanel.Children.Add(knobs);
        _instrumentPanel.Children.Add(Button("Hear it (C-4)", () => { var test = new ComposerSong { Platform = Platform, Rows = 8, Loop = false, IsEffect = true, Instruments = new() { inst }, Channels = new() { new() { Cells = { new() { Note = 48, Instrument = 0 }, new(), new(), new(), new() { Note = ComposerSong.NoteOff } } } } }; PlayPcm(ComposerSynth.Render(test, Platform, 4)); }));
    }

    private void ShowCell()
    {
        var c = _song.Cell(_channel, _row);
        _loading = true;
        _cellVolume.Text = c.Volume >= 0 ? c.Volume.ToString() : "";
        _cellEffect.SelectedItem = c.Effect;
        _cellEffectValue.Text = c.EffectValue.ToString();
        _loading = false;
        _cellInfo.Text = $"Row {_row}, channel {_channel + 1} ({_song.Channels[_channel].Name}) - octave {_octave}, instrument {_instrument}: {(_instrument < _song.Instruments.Count ? _song.Instruments[_instrument].Name : "?")}";
    }

    // ---------------- editing ----------------

    private void Remember() => _undo = ComposerSong.FromJson(_song.ToJson());
    private void Undo() { if (_undo is null) return; var now = _song; _song = _undo; _undo = now; SongToControls(); }

    private void AddChannel()
    {
        Remember();
        _song.Channels.Add(new ComposerChannel { Name = $"Channel {_song.Channels.Count + 1}" });
        ShowMixer(); ShowLimits(); _tracker.Refresh();
    }
    private void RemoveChannel()
    {
        if (_song.Channels.Count <= 1) return;
        Remember();
        _song.Channels.RemoveAt(_song.Channels.Count - 1);
        _channel = Math.Min(_channel, _song.Channels.Count - 1);
        ShowMixer(); ShowLimits(); _tracker.Refresh(); ShowCell();
    }

    private static readonly string Lower = "ZSXDCVGBHNJM", Upper = "Q2W3ER5T6Y7U";

    private void OnKey(object sender, KeyEventArgs e)
    {
        if (Keyboard.FocusedElement is TextBox) return;
        var k = e.Key == Key.System ? e.SystemKey : e.Key;
        switch (k)
        {
            case Key.Up: _row = Math.Max(0, _row - 1); break;
            case Key.Down: _row = Math.Min(_song.Rows - 1, _row + 1); break;
            case Key.Left: _channel = Math.Max(0, _channel - 1); break;
            case Key.Right: case Key.Tab: _channel = (_channel + 1) % _song.Channels.Count; break;
            case Key.PageUp: _octave = Math.Min(8, _octave + 1); break;
            case Key.PageDown: _octave = Math.Max(0, _octave - 1); break;
            case Key.Delete: case Key.Back: Remember(); _song.Cell(_channel, _row).Note = ComposerSong.Empty; _song.Cell(_channel, _row).Instrument = -1; _song.Cell(_channel, _row).Volume = -1; _song.Cell(_channel, _row).Effect = ComposerEffect.None; Step(); break;
            case Key.D1: Remember(); _song.Cell(_channel, _row).Note = ComposerSong.NoteOff; Step(); break;
            case >= Key.NumPad0 and <= Key.NumPad9: _instrument = Math.Min(_song.Instruments.Count - 1, k - Key.NumPad0); _instrumentList.SelectedIndex = _instrument; break;
            case Key.Space: if (_out is null) Play(_row); else Stop(); break;
            default:
            {
                string key = k switch { >= Key.A and <= Key.Z => ((char)('A' + (k - Key.A))).ToString(), >= Key.D2 and <= Key.D9 => ((char)('2' + (k - Key.D2))).ToString(), _ => "" };
                if (key.Length == 0) return;
                int lo = Lower.IndexOf(key, StringComparison.Ordinal), hi = Upper.IndexOf(key, StringComparison.Ordinal);
                if (lo < 0 && hi < 0) return;
                int note = Math.Clamp((_octave + (hi >= 0 ? 1 : 0)) * 12 + (hi >= 0 ? hi : lo), 0, 107);
                Remember();
                var cell = _song.Cell(_channel, _row);
                // (b1150) a noise or percussion instrument: a hit (no note needed - its drum or its brightness sets the sound)
                bool hit = _instrument >= 0 && _instrument < _song.Instruments.Count && _song.Instruments[_instrument].Kind != ComposerKind.Pitched;
                cell.Note = hit ? ComposerSong.Hit : note; cell.Instrument = _instrument;
                PreviewNote(note);
                Step();
                break;
            }
        }
        e.Handled = true;
        _tracker.Refresh();
        _tracker.Reveal(_trackerScroll, _row, _channel);
        ShowCell();
    }
    private void Step() => _row = Math.Min(_song.Rows - 1, _row + 1);

    private void PreviewNote(int note)
    {
        if (_instrument >= _song.Instruments.Count) return;
        var test = new ComposerSong { Platform = Platform, Rows = 6, IsEffect = true, Loop = false, Bpm = _song.Bpm, RowsPerBeat = _song.RowsPerBeat, Instruments = new() { _song.Instruments[_instrument] },
            Channels = new() { new() { Cells = { new() { Note = note, Instrument = 0 }, new(), new(), new() { Note = ComposerSong.NoteOff } } } } };
        PlayPcm(ComposerSynth.Render(test, Platform, 2));
    }

    // ---------------- playing ----------------

    private void Play(int fromRow)
    {
        Stop();
        var copy = ComposerSong.FromJson(_song.ToJson())!;
        if (fromRow > 0) foreach (var ch in copy.Channels) ch.Cells = ch.Cells.Skip(fromRow).ToList();
        copy.Rows = Math.Max(1, copy.Rows - fromRow);
        string platform = Platform;
        Task.Run(() => ComposerSynth.Render(copy, platform, 300)).ContinueWith(t => { if (t.Result is { } pcm) PlayPcm(pcm); }, TaskScheduler.FromCurrentSynchronizationContext());
    }

    private void PlayPcm(short[] pcm)
    {
        Stop();
        var bytes = new byte[pcm.Length * 2];
        Buffer.BlockCopy(pcm, 0, bytes, 0, bytes.Length);
        var provider = new RawSourceWaveStream(new MemoryStream(bytes), new WaveFormat(ComposerSynth.Rate, 16, 2));
        _out = new WaveOutEvent();
        _out.Init(provider);
        _out.PlaybackStopped += (_, _) => { };
        _out.Play();
    }

    private void Stop()
    {
        try { _out?.Stop(); _out?.Dispose(); } catch { }
        _out = null;
    }

    private static float[]? LoadSample(string path)
    {
        using var reader = new AudioFileReader(path);
        int chs = reader.WaveFormat.Channels;
        var all = new List<float>();
        var buf = new float[reader.WaveFormat.SampleRate * chs];
        int n;
        while ((n = reader.Read(buf, 0, buf.Length)) > 0)
            for (int i = 0; i + chs - 1 < n; i += chs) { float s = 0; for (int k = 0; k < chs; k++) s += buf[i + k]; all.Add(s / chs); }
        double step = reader.WaveFormat.SampleRate / (double)ComposerSynth.Rate;
        var mono = new List<float>();
        for (double pos = 0; pos < all.Count; pos += step) mono.Add(all[(int)pos]);
        return mono.ToArray();
    }

    // ---------------- the AI, import, export, save ----------------

    private void Compose()
    {
        Remember();
        var (song, answer) = ComposerAi.Compose(_ask.Text, Platform);
        song.Name = _song.Name is { Length: > 0 } n && n != "New song" ? n : song.Name;
        _song = song;
        _answer.Text = answer;
        _row = 0; _channel = 0;
        SongToControls();
    }

    private void ImportSid()
    {
        var sids = _resources.Entries.Where(e => e.SidSong is not null).ToList();
        if (sids.Count == 0) { MessageBox.Show(this, "There is no SID Composer song in this project's Sound Editor list.", Title); return; }
        var pick = new ComboBox { ItemsSource = sids.Select(e => e.Name).ToList(), SelectedIndex = 0, Width = 300, Margin = new Thickness(8) };
        var ok = new Button { Content = "Import", Width = 90, Margin = new Thickness(8), IsDefault = true };
        var dialog = new Window { Title = "Import a C64 SID song", SizeToContent = SizeToContent.WidthAndHeight, Owner = this, WindowStartupLocation = WindowStartupLocation.CenterOwner, Content = new StackPanel { Children = { pick, ok } } };
        ok.Click += (_, _) => dialog.DialogResult = true;
        if (dialog.ShowDialog() != true || pick.SelectedIndex < 0 || SidSong.FromJson(sids[pick.SelectedIndex].SidSong!) is not { } sid) return;
        Remember();
        _song = ComposerSong.FromSid(sid);
        _song.Platform = Platform;
        SongToControls();
    }

    private void ExportWav()
    {
        var d = new SaveFileDialog { Filter = "WAV|*.wav", FileName = (_song.Name.Trim().Length > 0 ? _song.Name.Trim() : "song") + ".wav" };
        if (d.ShowDialog(this) != true) return;
        ComposerSynth.WriteWav(d.FileName, ComposerSynth.Render(_song, Platform, 600));
    }

    private void Save()
    {
        if (_song.Name.Trim().Length == 0) { MessageBox.Show(this, "Give it a name first.", Title); return; }
        if (_resources.Entries.Any(r => r != _entry && string.Equals(r.Name, _song.Name.Trim(), StringComparison.OrdinalIgnoreCase)))
        { MessageBox.Show(this, $"There is already a sound called \"{_song.Name.Trim()}\" - give it another name.", Title); return; }
        Directory.CreateDirectory(Folder);
        string path = Path.Combine(Folder, $"{Guid.NewGuid():N}.wav");
        _song.Platform = Platform;
        // the preview (the Sound Editor plays it) - whole: the IIgs and the MEGA65 play the song itself, note by note (b1072)
        bool eightBit = false;
        int rate8 = ComposerSynth.Rate;
        ComposerSynth.WriteWav(path, ComposerSynth.Render(_song, Platform, 600));
        var entry = _entry ?? _resources.CreateNew(_song.IsEffect ? ResourceKind.Sound : ResourceKind.Music);
        entry.Kind = _song.IsEffect ? ResourceKind.Sound : ResourceKind.Music;
        entry.Name = _song.Name.Trim();
        entry.FilePath = path;
        entry.Volume = 1.0;
        entry.ChannelFormat = eightBit ? SoundChannelFormat.Mono : SoundChannelFormat.Stereo;
        entry.SampleRate = eightBit ? rate8 : ComposerSynth.Rate;
        entry.BitDepth = eightBit ? 8 : 16;
        entry.ConversionMode = "Sound Composer (" + Platform + ")";
        entry.IsMix = true;
        entry.IsProjectIntegrated = false;
        entry.ComposerSong = _song.ToJson();
        entry.ComposerPlatform = Platform;
        entry.ComposerNativePath = ComposerExport.Write(_song, Platform, Path.Combine(Folder, $"{Guid.NewGuid():N}"));
        _entry = entry;
        Saved?.Invoke(entry);
        MessageBox.Show(this, $"\"{entry.Name}\" is in the Sound Editor's list ({(entry.Kind == ResourceKind.Music ? "music" : "a sound")}) - for {Platform} only, saved as {Path.GetFileName(entry.ComposerNativePath)} (that machine's own format); the other platforms' builds leave it out. Use it as any sound: a map's music, Play Music, Play Sound.", Title);
    }

    // ---------------- the tracker ----------------

    private sealed class TrackerGrid : FrameworkElement
    {
        public const double RowHeight = 18, RowNumberWidth = 44, ChannelWidth = 170;
        private readonly SoundComposerWindow _w;
        private static readonly Typeface Mono = new("Consolas");
        public TrackerGrid(SoundComposerWindow w) { _w = w; Focusable = true; }
        public void Refresh() { Width = RowNumberWidth + ChannelWidth * _w._song.Channels.Count; Height = RowHeight * (_w._song.Rows + 1); InvalidateVisual(); }
        public void Reveal(ScrollViewer sv, int row, int channel)
        {
            double y = RowHeight * (row + 1), x = RowNumberWidth + ChannelWidth * channel;
            if (y < sv.VerticalOffset + RowHeight) sv.ScrollToVerticalOffset(Math.Max(0, y - RowHeight * 2));
            else if (y > sv.VerticalOffset + sv.ViewportHeight - RowHeight * 2) sv.ScrollToVerticalOffset(y - sv.ViewportHeight + RowHeight * 3);
            if (x < sv.HorizontalOffset) sv.ScrollToHorizontalOffset(x);
            else if (x + ChannelWidth > sv.HorizontalOffset + sv.ViewportWidth) sv.ScrollToHorizontalOffset(x + ChannelWidth - sv.ViewportWidth);
        }
        protected override void OnMouseDown(MouseButtonEventArgs e)
        {
            var p = e.GetPosition(this);
            int row = (int)(p.Y / RowHeight) - 1, ch = (int)((p.X - RowNumberWidth) / ChannelWidth);
            if (row >= 0 && row < _w._song.Rows && ch >= 0 && ch < _w._song.Channels.Count) { _w._row = row; _w._channel = ch; _w.ShowCell(); InvalidateVisual(); }
            Focus();
        }
        protected override void OnRender(DrawingContext dc)
        {
            var song = _w._song;
            double dpi = VisualTreeHelper.GetDpi(this).PixelsPerDip;
            int max = ComposerPlatform.MaxChannels(_w.Platform);
            dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(20, 22, 30)), null, new Rect(0, 0, ActualWidth, ActualHeight));
            for (int c = 0; c < song.Channels.Count; c++)
            {
                var head = new FormattedText($"{c + 1}: {song.Channels[c].Name}", System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, Mono, 12, c < max ? Brushes.Gold : Brushes.Gray, dpi);
                dc.DrawText(head, new Point(RowNumberWidth + ChannelWidth * c + 4, 1));
            }
            for (int r = 0; r < song.Rows; r++)
            {
                double y = RowHeight * (r + 1);
                if (r % (song.RowsPerBeat * 4) == 0) dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(38, 42, 58)), null, new Rect(0, y, ActualWidth, RowHeight));
                else if (r % song.RowsPerBeat == 0) dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(28, 31, 44)), null, new Rect(0, y, ActualWidth, RowHeight));
                dc.DrawText(new FormattedText(r.ToString("000"), System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, Mono, 12, Brushes.SlateGray, dpi), new Point(4, y + 1));
                for (int c = 0; c < song.Channels.Count; c++)
                {
                    var cells = song.Channels[c].Cells;
                    var cell = r < cells.Count ? cells[r] : null;
                    double x = RowNumberWidth + ChannelWidth * c;
                    if (r == _w._row && c == _w._channel) dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(70, 90, 160)), null, new Rect(x, y, ChannelWidth - 2, RowHeight));
                    string text = cell is null ? "--- -- -- ----" : $"{(cell.Note == ComposerSong.Hit ? ComposerSong.HitName(cell.Instrument >= 0 && cell.Instrument < song.Instruments.Count ? song.Instruments[cell.Instrument] : null) : ComposerSong.NoteName(cell.Note))} {(cell.Instrument >= 0 ? cell.Instrument.ToString("00") : "--")} {(cell.Volume >= 0 ? cell.Volume.ToString("00") : "--")} {EffectText(cell)}";
                    dc.DrawText(new FormattedText(text, System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, Mono, 12, c < max ? Brushes.WhiteSmoke : Brushes.DimGray, dpi), new Point(x + 4, y + 1));
                }
            }
        }
        private static string EffectText(ComposerCell c) => c.Effect switch
        {
            ComposerEffect.Slide => $"S{c.EffectValue:+0;-0}", ComposerEffect.Vibrato => $"V{c.EffectValue}", ComposerEffect.Arpeggio => $"A{c.EffectValue:X2}",
            ComposerEffect.VolumeSlide => $"L{c.EffectValue:+0;-0}", ComposerEffect.Cut => "CUT", _ => "----"
        };
    }
}
