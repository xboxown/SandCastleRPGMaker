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
/// Tools > SID Composer (Commodore 64 mode; the user, 2026-12-09): music and sound effects for the C64's SID - the three voices as a
/// tracker (play notes in with the keyboard like a piano), every instrument's waveforms, ring, sync, envelope and pulse width on
/// knobs and switches, the filter's cutoff, resonance, modes and volume; a .SID tune imported; the composer asked in your own words
/// ("a sad dungeon theme, slow, in D minor", "a laser sound"). Played here as the C64 plays it (SidPlayer, SidSynth); Save puts it
/// in the Sound Editor's list - a sound the game uses like any other, kept in the project.
/// </summary>
public sealed class SidComposerWindow : Window
{
    private readonly ResourceDatabase _resources;
    private ResourceEntry? _entry;
    private SidSong _song = new();
    private SidSong? _undo;
    private int _row, _voice, _octave = 4, _instrument;
    private readonly TrackerView _tracker;
    private readonly ScrollViewer _trackerScroll;
    private readonly ListBox _instrumentList = new() { Height = 120 };
    private readonly StackPanel _instrumentPanel = new();
    private readonly TextBox _name = new() { Width = 220, VerticalAlignment = VerticalAlignment.Center };
    private readonly RadioButton _music = new() { Content = "Music", GroupName = "kind", Margin = new Thickness(8, 0, 4, 0), VerticalAlignment = VerticalAlignment.Center }, _effect = new() { Content = "Sound effect", GroupName = "kind", VerticalAlignment = VerticalAlignment.Center };
    private readonly CheckBox _loop = new() { Content = "Loops", Margin = new Thickness(8, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBox _rows = new() { Width = 50, VerticalAlignment = VerticalAlignment.Center };
    private readonly Knob _speed = new("Speed", 1, 24, 6), _cutoff = new("Cutoff", 0, 2047, 1024), _resonance = new("Resonance", 0, 15, 4), _volume = new("Volume", 0, 15, 15);
    private readonly ToggleButton _lp = Toggle("Low pass"), _bp = Toggle("Band pass"), _hp = Toggle("High pass");
    private readonly TextBlock _bpm = new() { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(6, 0, 0, 0) };
    private readonly TextBox _ask = new() { AcceptsReturn = true, TextWrapping = TextWrapping.Wrap, Height = 54, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
    private readonly ProgressBar _busy = new() { Height = 10, IsIndeterminate = false, Visibility = Visibility.Hidden };
    private readonly TextBlock _answer = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 0) };
    private readonly TextBlock _cellInfo = new() { Margin = new Thickness(0, 6, 0, 0) };
    private readonly TextBox _slide = new() { Width = 50 }, _cellCutoff = new() { Width = 50 };
    private readonly CheckBox _legato = new() { Content = "Legato", Margin = new Thickness(8, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
    private WaveOutEvent? _out;
    private bool _loading;

    /// <summary>Saved: the entry in the Sound Editor's list (new or changed).</summary>
    public event Action<ResourceEntry>? Saved;

    private static string Folder => Path.Combine(Path.GetTempPath(), "SandcastleRpgMaker", "sid");

    public SidComposerWindow(ResourceDatabase resources, ResourceEntry? entry = null)
    {
        _resources = resources;
        _entry = entry;
        if (entry?.SidSong is { } json && SidSong.FromJson(json) is { } s) _song = s;
        Title = "SID Composer - Commodore 64 music and sound effects";
        Width = 1240; Height = 860;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        _tracker = new TrackerView(this);
        _trackerScroll = new ScrollViewer { Content = _tracker, VerticalScrollBarVisibility = ScrollBarVisibility.Visible, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = false };
        _trackerScroll.ScrollChanged += (_, _) => _tracker.InvalidateVisual(); // (only the rows in view are drawn)

        var root = new DockPanel { Margin = new Thickness(8) };
        // the top: the song
        var top = new WrapPanel { Margin = new Thickness(0, 0, 0, 6) };
        top.Children.Add(Label("Name:")); top.Children.Add(_name);
        top.Children.Add(_music); top.Children.Add(_effect); top.Children.Add(_loop);
        top.Children.Add(Label("  Rows:")); top.Children.Add(_rows);
        top.Children.Add(_speed); top.Children.Add(_bpm);
        foreach (var (text, act, tip) in new (string, Action, string)[]
        {
            ("Play", () => Play(0), "Play the whole song (as the C64 plays it)"), ("Play from cursor", () => Play(_row), "From the row the cursor is on"), ("Stop", Stop, "Stop playing"),
            ("New", NewSong, "An empty song"), ("Open...", OpenExisting, "A SID song or effect from the Sound Editor's list"), ("Import .SID...", ImportSid, "A tune from a .SID file (HVSC) - its player run and made into notes you can edit"),
            ("Save to Sound Editor", Save, "Into the Sound Editor's list - the game plays it like any sound; kept in the project")
        })
        {
            var b = new Button { Content = text, Margin = new Thickness(6, 0, 0, 0), Padding = new Thickness(8, 2, 8, 2), ToolTip = tip, VerticalAlignment = VerticalAlignment.Center };
            b.Click += (_, _) => act();
            top.Children.Add(b);
        }
        DockPanel.SetDock(top, Dock.Top);
        root.Children.Add(top);

        // the bottom: the composer to talk to
        var ai = new StackPanel { Margin = new Thickness(0, 6, 0, 0) };
        ai.Children.Add(new TextBlock { Text = "Ask the composer - in your own words (\"a heroic overworld theme, fast, with drums\", \"a sad lament in D minor, 8 bars\", \"a laser sound\", \"a coin pickup\"):", FontWeight = FontWeights.SemiBold });
        var askRow = new DockPanel();
        var compose = new Button { Content = "Compose", Padding = new Thickness(12, 4, 12, 4), Margin = new Thickness(6, 0, 0, 0), VerticalAlignment = VerticalAlignment.Top };
        compose.Click += async (_, _) => await AskComposer();
        var undo = new Button { Content = "Undo", Padding = new Thickness(8, 4, 8, 4), Margin = new Thickness(6, 0, 0, 0), VerticalAlignment = VerticalAlignment.Top, ToolTip = "The song before the composer's" };
        undo.Click += (_, _) => { if (_undo is not null) { _song = _undo; _undo = null; SongToControls(); } };
        DockPanel.SetDock(undo, Dock.Right); DockPanel.SetDock(compose, Dock.Right);
        askRow.Children.Add(undo); askRow.Children.Add(compose); askRow.Children.Add(_ask);
        ai.Children.Add(askRow);
        ai.Children.Add(_busy);
        ai.Children.Add(_answer);
        DockPanel.SetDock(ai, Dock.Bottom);
        root.Children.Add(ai);

        // the left: the instruments
        var left = new StackPanel { Width = 300, Margin = new Thickness(0, 0, 8, 0) };
        left.Children.Add(new TextBlock { Text = "Instruments", FontWeight = FontWeights.SemiBold });
        left.Children.Add(_instrumentList);
        var ib = new WrapPanel();
        foreach (var (text, act) in new (string, Action)[] { ("Add", AddInstrument), ("Copy", CopyInstrument), ("Delete", DeleteInstrument), ("Hear it", TestInstrument) })
        { var b = new Button { Content = text, Margin = new Thickness(0, 2, 4, 2), Padding = new Thickness(6, 1, 6, 1) }; b.Click += (_, _) => act(); ib.Children.Add(b); }
        left.Children.Add(ib);
        left.Children.Add(_instrumentPanel);
        _instrumentList.SelectionChanged += (_, _) => { if (_instrumentList.SelectedIndex >= 0) { _instrument = _instrumentList.SelectedIndex; ShowInstrument(); } };
        // the filter
        left.Children.Add(new TextBlock { Text = "The filter (the whole song)", FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 10, 0, 2) });
        var fk = new WrapPanel(); fk.Children.Add(_cutoff); fk.Children.Add(_resonance); fk.Children.Add(_volume);
        left.Children.Add(fk);
        var fm = new WrapPanel(); fm.Children.Add(_lp); fm.Children.Add(_bp); fm.Children.Add(_hp);
        left.Children.Add(fm);
        // the cell
        left.Children.Add(new TextBlock { Text = "The cell under the cursor", FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 10, 0, 2) });
        left.Children.Add(_cellInfo);
        var cr = new WrapPanel();
        cr.Children.Add(Label("Slide:")); cr.Children.Add(_slide); cr.Children.Add(Label(" Cutoff:")); cr.Children.Add(_cellCutoff); cr.Children.Add(_legato);
        left.Children.Add(cr);
        left.Children.Add(new TextBlock { TextWrapping = TextWrapping.Wrap, Opacity = 0.75, FontSize = 11, Margin = new Thickness(0, 8, 0, 0),
            Text = "Keys in the rows: Z S X D C V G B H N J M - a piano (C to B), Q 2 W 3 E R 5 T 6 Y 7 U the octave above; 1 a note off; Delete clears; " +
                   "Page Up / Down the octave; arrows, Tab the next voice; the instrument picked goes with each note. Slide: the pitch bends a little each frame (minus: down). Legato: only the pitch changes." });
        var leftScroll = new ScrollViewer { Content = left, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        DockPanel.SetDock(leftScroll, Dock.Left);
        root.Children.Add(leftScroll);
        root.Children.Add(_trackerScroll);
        Content = root;

        // the song's controls
        _name.TextChanged += (_, _) => { if (!_loading) _song.Name = _name.Text; };
        _music.Checked += (_, _) => { if (!_loading) { _song.IsEffect = false; _loop.IsEnabled = true; } };
        _effect.Checked += (_, _) => { if (!_loading) { _song.IsEffect = true; _loop.IsEnabled = false; } };
        _loop.Checked += (_, _) => { if (!_loading) _song.Loop = true; };
        _loop.Unchecked += (_, _) => { if (!_loading) _song.Loop = false; };
        _rows.LostFocus += (_, _) => { if (int.TryParse(_rows.Text, out int r)) { _song.Rows = Math.Clamp(r, 1, 4000); _tracker.Refresh(); } _rows.Text = _song.Rows.ToString(); };
        _speed.ValueChanged += v => { if (!_loading) { _song.FramesPerRow = (int)v; ShowBpm(); } };
        _cutoff.ValueChanged += v => { if (!_loading) _song.Cutoff = (int)v; };
        _resonance.ValueChanged += v => { if (!_loading) _song.Resonance = (int)v; };
        _volume.ValueChanged += v => { if (!_loading) _song.Volume = (int)v; };
        _lp.Click += (_, _) => _song.LowPass = _lp.IsChecked == true;
        _bp.Click += (_, _) => _song.BandPass = _bp.IsChecked == true;
        _hp.Click += (_, _) => _song.HighPass = _hp.IsChecked == true;
        _slide.LostFocus += (_, _) => { if (int.TryParse(_slide.Text, out int v)) _song.Cell(_voice, _row).Slide = Math.Clamp(v, -128, 127); _tracker.Refresh(); };
        _cellCutoff.LostFocus += (_, _) => { _song.Cell(_voice, _row).Cutoff = int.TryParse(_cellCutoff.Text, out int v) ? Math.Clamp(v, 0, 2047) : -1; _tracker.Refresh(); };
        _legato.Click += (_, _) => { _song.Cell(_voice, _row).Legato = _legato.IsChecked == true; _tracker.Refresh(); };
        PreviewKeyDown += OnKey;
        Closed += (_, _) => Stop();
        SongToControls();
        Loaded += (_, _) => _tracker.Focus();
    }

    private static TextBlock Label(string text) => new() { Text = text, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 4, 0) };
    private static ToggleButton Toggle(string text) => new() { Content = text, Margin = new Thickness(0, 2, 4, 2), Padding = new Thickness(6, 2, 6, 2) };

    private void ShowBpm() => _bpm.Text = $"{_song.FramesPerRow} frames a row = {750.0 / Math.Max(1, _song.FramesPerRow):0} beats a minute (rows as sixteenths)";

    private void SongToControls()
    {
        _loading = true;
        _name.Text = _song.Name;
        (_song.IsEffect ? _effect : _music).IsChecked = true;
        _loop.IsChecked = _song.Loop; _loop.IsEnabled = !_song.IsEffect;
        _rows.Text = _song.Rows.ToString();
        _speed.Value = _song.FramesPerRow; _cutoff.Value = _song.Cutoff; _resonance.Value = _song.Resonance; _volume.Value = _song.Volume;
        _lp.IsChecked = _song.LowPass; _bp.IsChecked = _song.BandPass; _hp.IsChecked = _song.HighPass;
        _answer.Text = _song.Notes;
        _loading = false;
        ShowBpm();
        RefreshInstruments();
        _row = Math.Min(_row, _song.Rows - 1);
        _tracker.Refresh();
        ShowCell();
    }

    // ---------------- the instruments ----------------
    private void RefreshInstruments()
    {
        _instrumentList.Items.Clear();
        for (int i = 0; i < _song.Instruments.Count; i++) _instrumentList.Items.Add($"{i:X}  {_song.Instruments[i].Name}");
        _instrument = Math.Clamp(_instrument, 0, Math.Max(0, _song.Instruments.Count - 1));
        if (_song.Instruments.Count > 0) _instrumentList.SelectedIndex = _instrument;
        ShowInstrument();
    }

    private void ShowInstrument()
    {
        _instrumentPanel.Children.Clear();
        if (_instrument >= _song.Instruments.Count) return;
        var ins = _song.Instruments[_instrument];
        var name = new TextBox { Text = ins.Name, Margin = new Thickness(0, 4, 0, 4) };
        name.LostFocus += (_, _) => { ins.Name = name.Text; _instrumentList.Items[_instrument] = $"{_instrument:X}  {ins.Name}"; };
        _instrumentPanel.Children.Add(name);
        var waves = new WrapPanel();
        void Switch(string text, Func<bool> get, Action<bool> set, string tip)
        {
            var t = Toggle(text); t.IsChecked = get(); t.ToolTip = tip;
            t.Click += (_, _) => set(t.IsChecked == true);
            waves.Children.Add(t);
        }
        Switch("Triangle", () => ins.Triangle, v => ins.Triangle = v, "Soft, flute-like");
        Switch("Sawtooth", () => ins.Saw, v => ins.Saw = v, "Bright, brassy");
        Switch("Pulse", () => ins.Pulse, v => ins.Pulse = v, "Hollow to thin - the pulse width knob");
        Switch("Noise", () => ins.Noise, v => ins.Noise = v, "Drums, explosions, wind");
        Switch("Ring", () => ins.Ring, v => ins.Ring = v, "Ring modulation with the voice before (with Triangle): bells, metal");
        Switch("Sync", () => ins.Sync, v => ins.Sync = v, "Hard sync to the voice before: a hard, tearing tone");
        Switch("Filtered", () => ins.Filter, v => ins.Filter = v, "Through the filter (its knobs below)");
        _instrumentPanel.Children.Add(waves);
        var knobs = new WrapPanel();
        Knob K(string label, int max, Func<int> get, Action<int> set) { var k = new Knob(label, 0, max, get()); k.ValueChanged += v => set((int)v); knobs.Children.Add(k); return k; }
        K("Attack", 15, () => ins.Attack, v => ins.Attack = v);
        K("Decay", 15, () => ins.Decay, v => ins.Decay = v);
        K("Sustain", 15, () => ins.Sustain, v => ins.Sustain = v);
        K("Release", 15, () => ins.Release, v => ins.Release = v);
        K("Pulse width", 4095, () => ins.PulseWidth, v => ins.PulseWidth = v);
        _instrumentPanel.Children.Add(knobs);
    }

    private void AddInstrument() { if (_song.Instruments.Count >= 16) return; _song.Instruments.Add(SidInstrument.Lead()); _instrument = _song.Instruments.Count - 1; RefreshInstruments(); }
    private void CopyInstrument() { if (_song.Instruments.Count >= 16 || _instrument >= _song.Instruments.Count) return; var c = _song.Instruments[_instrument].Clone(); c.Name += " copy"; _song.Instruments.Add(c); _instrument = _song.Instruments.Count - 1; RefreshInstruments(); }
    private void DeleteInstrument()
    {
        if (_song.Instruments.Count <= 1) return;
        _song.Instruments.RemoveAt(_instrument);
        foreach (var v in _song.Voices) foreach (var c in v) { if (c.Instrument == _instrument) c.Instrument = 0; else if (c.Instrument > _instrument) c.Instrument--; }
        RefreshInstruments(); _tracker.Refresh();
    }
    private void TestInstrument()
    {
        var test = new SidSong { IsEffect = false, Loop = false, FramesPerRow = 25, Rows = 3, Instruments = new() { _song.Instruments[_instrument].Clone() }, Cutoff = _song.Cutoff, Resonance = _song.Resonance, LowPass = _song.LowPass, BandPass = _song.BandPass, HighPass = _song.HighPass, Volume = _song.Volume };
        test.Cell(0, 0).Note = _octave * 12; test.Cell(0, 0).Instrument = 0; test.Cell(0, 2).Note = SidSong.NoteOff;
        PlaySong(test, 0);
    }

    // ---------------- playing ----------------
    private void Play(int fromRow) => PlaySong(_song, fromRow);

    private void PlaySong(SidSong song, int fromRow)
    {
        Stop();
        var s = song;
        if (fromRow > 0)
        {
            s = SidSong.FromJson(song.ToJson())!;
            foreach (var v in s.Voices) { if (v.Count > fromRow) v.RemoveRange(0, fromRow); else v.Clear(); }
            s.Rows = Math.Max(1, song.Rows - fromRow);
        }
        int ticket = ++_playTicket;
        var copy = SidSong.FromJson(s.ToJson())!;
        Task.Run(() => SidPlayer.Render(copy, 300)).ContinueWith(t =>
        {
            if (ticket != _playTicket || t.Result is not { } pcm) return; // (stopped, or another play asked for, meanwhile)
            var bytes = new byte[pcm.Length * 2];
            Buffer.BlockCopy(pcm, 0, bytes, 0, bytes.Length);
            var stream = new RawSourceWaveStream(new MemoryStream(bytes), new WaveFormat(44100, 16, 1));
            _out = new WaveOutEvent();
            _out.Init(stream);
            _out.Play();
        }, TaskScheduler.FromCurrentSynchronizationContext());
    }
    private int _playTicket;

    private void Stop() { _playTicket++; try { _out?.Stop(); _out?.Dispose(); } catch { } _out = null; }

    // ---------------- the rows ----------------
    private static readonly string Low = "ZSXDCVGBHNJM", High = "Q2W3ER5T6Y7U";

    private void OnKey(object sender, KeyEventArgs e)
    {
        if (Keyboard.FocusedElement is TextBox) return;
        var key = e.Key;
        int moveRow = key switch { Key.Up => -1, Key.Down => 1, Key.PageUp when Keyboard.Modifiers == ModifierKeys.Shift => -16, Key.PageDown when Keyboard.Modifiers == ModifierKeys.Shift => 16, _ => 0 };
        if (moveRow != 0) { MoveCursor(moveRow, 0); e.Handled = true; return; }
        if (key == Key.Left) { MoveCursor(0, -1); e.Handled = true; return; }
        if (key is Key.Right or Key.Tab) { MoveCursor(0, 1); e.Handled = true; return; }
        if (key == Key.PageUp) { _octave = Math.Min(7, _octave + 1); ShowCell(); e.Handled = true; return; }
        if (key == Key.PageDown) { _octave = Math.Max(0, _octave - 1); ShowCell(); e.Handled = true; return; }
        if (key == Key.Delete) { var c = _song.Cell(_voice, _row); c.Note = SidSong.Empty; c.Instrument = -1; c.Slide = 0; c.Cutoff = -1; c.Legato = false; MoveCursor(1, 0); e.Handled = true; return; }
        if (key is Key.D1 or Key.NumPad1) { _song.Cell(_voice, _row).Note = SidSong.NoteOff; MoveCursor(1, 0); e.Handled = true; return; }
        if (key == Key.Space) { if (_out is not null) Stop(); else Play(0); e.Handled = true; return; }
        string k = key.ToString();
        if (k.Length == 2 && k[0] == 'D') k = k[1..];
        if (k.Length == 1)
        {
            int at = Low.IndexOf(k[0]), off = 0;
            if (at < 0) { at = High.IndexOf(k[0]); off = 12; }
            if (at >= 0)
            {
                int note = Math.Clamp(_octave * 12 + at + off, 0, 95);
                var c = _song.Cell(_voice, _row);
                c.Note = note; c.Instrument = _instrument;
                HearNote(note);
                MoveCursor(1, 0);
                e.Handled = true;
            }
        }
    }

    private void HearNote(int note)
    {
        if (_instrument >= _song.Instruments.Count) return;
        var test = new SidSong { Loop = false, FramesPerRow = 10, Rows = 2, Instruments = new() { _song.Instruments[_instrument].Clone() }, Cutoff = _song.Cutoff, Resonance = _song.Resonance, LowPass = _song.LowPass, BandPass = _song.BandPass, HighPass = _song.HighPass, Volume = _song.Volume };
        test.Cell(0, 0).Note = note; test.Cell(0, 0).Instrument = 0; test.Cell(0, 1).Note = SidSong.NoteOff;
        PlaySong(test, 0);
    }

    internal void MoveCursor(int rows, int voices)
    {
        _row = Math.Clamp(_row + rows, 0, Math.Max(0, _song.Rows - 1));
        _voice = ((_voice + voices) % 3 + 3) % 3;
        _tracker.Refresh();
        double y = _row * TrackerView.RowHeight;
        if (y < _trackerScroll.VerticalOffset) _trackerScroll.ScrollToVerticalOffset(y);
        else if (y + TrackerView.RowHeight > _trackerScroll.VerticalOffset + _trackerScroll.ViewportHeight) _trackerScroll.ScrollToVerticalOffset(y + TrackerView.RowHeight - _trackerScroll.ViewportHeight);
        ShowCell();
    }

    internal void PickCell(int row, int voice) { _row = Math.Clamp(row, 0, _song.Rows - 1); _voice = Math.Clamp(voice, 0, 2); _tracker.Refresh(); ShowCell(); _tracker.Focus(); }

    private void ShowCell()
    {
        var c = _song.Cell(_voice, _row);
        _cellInfo.Text = $"Row {_row}, voice {_voice + 1}: {SidSong.NoteName(c.Note)}{(c.Instrument >= 0 ? $"  instrument {c.Instrument:X}" : "")}   (keyboard octave {_octave})";
        _slide.Text = c.Slide.ToString();
        _cellCutoff.Text = c.Cutoff >= 0 ? c.Cutoff.ToString() : "";
        _legato.IsChecked = c.Legato;
    }

    internal SidSong Song => _song;
    internal int CursorRow => _row;
    internal int CursorVoice => _voice;

    // ---------------- songs in and out ----------------
    private void NewSong()
    {
        if (MessageBox.Show(this, "Start an empty song? (The one here is lost unless saved.)", Title, MessageBoxButton.YesNo) != MessageBoxResult.Yes) return;
        _song = new SidSong(); _entry = null; _row = 0; SongToControls();
    }

    private void OpenExisting()
    {
        var songs = _resources.Entries.Where(r => r.SidSong is not null).ToList();
        if (songs.Count == 0) { MessageBox.Show(this, "No SID songs in the Sound Editor yet.", Title); return; }
        var menu = new ContextMenu();
        foreach (var r in songs)
        {
            var item = new MenuItem { Header = r.Name };
            item.Click += (_, _) => { if (SidSong.FromJson(r.SidSong!) is { } s) { _song = s; _entry = r; _row = 0; SongToControls(); } };
            menu.Items.Add(item);
        }
        menu.IsOpen = true;
    }

    private void ImportSid()
    {
        var dialog = new OpenFileDialog { Filter = "SID tunes (*.sid)|*.sid|All files|*.*", Title = "Import a .SID tune" };
        if (dialog.ShowDialog(this) != true) return;
        try
        {
            var bytes = File.ReadAllBytes(dialog.FileName);
            var info = SidImport.ReadInfo(bytes);
            string? answer = SimpleInputWindow.Show(this, $"\"{info.Name}\" by {info.Author} - {info.Songs} song(s).\nWhich song, and how many seconds of it? (e.g. \"1 60\")", "Import .SID", $"{info.StartSong} 60");
            if (answer is null) return;
            var parts = answer.Split(new[] { ' ', ',' }, StringSplitOptions.RemoveEmptyEntries);
            int number = parts.Length > 0 && int.TryParse(parts[0], out int n) ? Math.Clamp(n, 1, info.Songs) : info.StartSong;
            double seconds = parts.Length > 1 && double.TryParse(parts[1], out double sec) ? Math.Clamp(sec, 5, 600) : 60;
            _undo = _song;
            _song = SidImport.Import(bytes, number, seconds);
            _entry = null; _row = 0;
            SongToControls();
        }
        catch (Exception ex) { MessageBox.Show(this, "The tune couldn't be imported: " + ex.Message, Title, MessageBoxButton.OK, MessageBoxImage.Warning); }
    }

    private async Task AskComposer()
    {
        string words = _ask.Text.Trim();
        if (words.Length == 0) { _answer.Text = "Tell me what to make - a mood, a place, a speed, a key, or a sound effect."; return; }
        _busy.Visibility = Visibility.Visible; _busy.IsIndeterminate = true;
        _answer.Text = "Composing...";
        try
        {
            var (song, answer) = await Task.Run(() => SidComposerAi.Compose(words));
            _undo = _song;
            _song = song; _entry = null; _row = 0;
            SongToControls();
            _answer.Text = answer;
            Play(0);
        }
        finally { _busy.IsIndeterminate = false; _busy.Visibility = Visibility.Hidden; }
    }

    private void Save()
    {
        if (_song.Name.Trim().Length == 0) { MessageBox.Show(this, "Give it a name first.", Title); return; }
        if (_resources.Entries.Any(r => r != _entry && string.Equals(r.Name, _song.Name.Trim(), StringComparison.OrdinalIgnoreCase)))
        { MessageBox.Show(this, $"There is already a sound called \"{_song.Name.Trim()}\" - give it another name.", Title); return; }
        Directory.CreateDirectory(Folder);
        string path = Path.Combine(Folder, $"{Guid.NewGuid():N}.wav");
        SidPlayer.WriteWav(path, SidPlayer.Render(_song, 300));
        var entry = _entry ?? _resources.CreateNew(_song.IsEffect ? ResourceKind.Sound : ResourceKind.Music);
        entry.Kind = _song.IsEffect ? ResourceKind.Sound : ResourceKind.Music;
        entry.Name = _song.Name.Trim();
        entry.FilePath = path;
        entry.Volume = 1.0;
        entry.ChannelFormat = SoundChannelFormat.Mono;
        entry.SampleRate = 44100;
        entry.BitDepth = 16;
        entry.ConversionMode = "C64 SID";
        entry.IsMix = true; // it lives only in the project
        entry.IsProjectIntegrated = false;
        entry.SidSong = _song.ToJson();
        _entry = entry;
        Saved?.Invoke(entry);
        MessageBox.Show(this, $"\"{entry.Name}\" is in the Sound Editor's list ({(entry.Kind == ResourceKind.Music ? "music" : "a sound")}) - use it as any sound: a map's music (Edit > Map Ambient Sounds), the combat music, Play Sound / Play Music. It goes into the project with the next Save Project.", Title);
    }

    /// <summary>The rows, drawn: row number, then each voice's note, instrument, slide - the cursor's cell lit.</summary>
    private sealed class TrackerView : FrameworkElement
    {
        public const double RowHeight = 18;
        private const double RowNumberWidth = 44, VoiceWidth = 150;
        private readonly SidComposerWindow _w;
        private static readonly Typeface Mono = new("Consolas");

        public TrackerView(SidComposerWindow w) { _w = w; Focusable = true; FocusVisualStyle = null; HorizontalAlignment = HorizontalAlignment.Left; VerticalAlignment = VerticalAlignment.Top; }

        public void Refresh() { Height = Math.Max(1, _w.Song.Rows) * RowHeight; Width = RowNumberWidth + VoiceWidth * 3 + 8; InvalidateVisual(); }

        protected override void OnMouseDown(MouseButtonEventArgs e)
        {
            var p = e.GetPosition(this);
            int row = (int)(p.Y / RowHeight), voice = (int)((p.X - RowNumberWidth) / VoiceWidth);
            if (voice >= 0 && voice < 3) _w.PickCell(row, voice);
        }

        protected override void OnRender(DrawingContext dc)
        {
            var song = _w.Song;
            dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(16, 18, 40)), null, new Rect(0, 0, ActualWidth, ActualHeight));
            double dpi = VisualTreeHelper.GetDpi(this).PixelsPerDip;
            var parent = Parent as ScrollViewer;
            double top = parent?.VerticalOffset ?? 0, bottom = top + (parent?.ViewportHeight ?? ActualHeight);
            int first = Math.Max(0, (int)(top / RowHeight) - 1), last = Math.Min(song.Rows - 1, (int)(bottom / RowHeight) + 1);
            for (int r = first; r <= last; r++)
            {
                double y = r * RowHeight;
                if (r % 16 == 0) dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(30, 34, 70)), null, new Rect(0, y, ActualWidth, RowHeight));
                else if (r % 4 == 0) dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(22, 25, 52)), null, new Rect(0, y, ActualWidth, RowHeight));
                Text(dc, r.ToString("X3"), 6, y, Brushes.SlateGray, dpi);
                for (int v = 0; v < 3; v++)
                {
                    double x = RowNumberWidth + v * VoiceWidth;
                    if (r == _w.CursorRow && v == _w.CursorVoice) dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(90, 70, 20)), new Pen(Brushes.Gold, 1), new Rect(x, y, VoiceWidth - 4, RowHeight));
                    var c = v < song.Voices.Count && r < song.Voices[v].Count ? song.Voices[v][r] : null;
                    string note = c is null ? "---" : SidSong.NoteName(c.Note);
                    string ins = c is null || c.Instrument < 0 ? ".." : c.Instrument.ToString("X2");
                    string fx = c is null ? "" : (c.Slide != 0 ? $"s{c.Slide:+0;-0}" : "") + (c.Cutoff >= 0 ? $" f{c.Cutoff}" : "") + (c.Legato ? " lg" : "");
                    Text(dc, $"{note} {ins} {fx}", x + 6, y, c is null || c.Note == SidSong.Empty ? Brushes.DimGray : c.Note == SidSong.NoteOff ? Brushes.IndianRed : Brushes.LightGreen, dpi);
                }
            }
        }

        private static void Text(DrawingContext dc, string s, double x, double y, Brush b, double dpi) =>
            dc.DrawText(new FormattedText(s, System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, Mono, 13, b, dpi), new Point(x, y + 1));
    }
}

/// <summary>A knob: drag up / down (or the wheel) to turn it; its value under it.</summary>
public sealed class Knob : FrameworkElement
{
    private readonly string _label;
    private readonly double _min, _max;
    private double _value;
    private Point? _drag;
    private double _dragFrom;
    public event Action<double>? ValueChanged;

    public Knob(string label, double min, double max, double value)
    {
        _label = label; _min = min; _max = max; _value = Math.Clamp(value, min, max);
        Width = 64; Height = 78; Margin = new Thickness(2);
        ToolTip = $"{label}: drag up / down, or the mouse wheel ({min} - {max})";
        Cursor = Cursors.SizeNS;
    }

    public double Value
    {
        get => _value;
        set { double v = Math.Round(Math.Clamp(value, _min, _max)); if (v == _value) { InvalidateVisual(); return; } _value = v; InvalidateVisual(); ValueChanged?.Invoke(v); }
    }

    protected override void OnMouseDown(MouseButtonEventArgs e) { _drag = e.GetPosition(this); _dragFrom = _value; CaptureMouse(); e.Handled = true; }
    protected override void OnMouseUp(MouseButtonEventArgs e) { _drag = null; ReleaseMouseCapture(); }
    protected override void OnMouseMove(MouseEventArgs e)
    {
        if (_drag is not { } start || e.LeftButton != MouseButtonState.Pressed) return;
        double dy = start.Y - e.GetPosition(this).Y;
        Value = _dragFrom + dy / 120.0 * (_max - _min);
    }
    protected override void OnMouseWheel(MouseWheelEventArgs e) { Value = _value + Math.Sign(e.Delta) * Math.Max(1, (_max - _min) / 32); e.Handled = true; }

    protected override void OnRender(DrawingContext dc)
    {
        double dpi = VisualTreeHelper.GetDpi(this).PixelsPerDip;
        var centre = new Point(32, 30);
        dc.DrawEllipse(new RadialGradientBrush(Color.FromRgb(120, 120, 130), Color.FromRgb(40, 40, 48)), new Pen(Brushes.Black, 1.5), centre, 22, 22);
        double t = (_max - _min) <= 0 ? 0 : (_value - _min) / (_max - _min);
        double angle = (-135 + 270 * t) * Math.PI / 180;
        for (int i = 0; i <= 10; i++)
        {
            double a = (-135 + 27 * i) * Math.PI / 180;
            dc.DrawLine(new Pen(Brushes.Gray, 1), new Point(centre.X + Math.Sin(a) * 24, centre.Y - Math.Cos(a) * 24), new Point(centre.X + Math.Sin(a) * 27, centre.Y - Math.Cos(a) * 27));
        }
        dc.DrawLine(new Pen(Brushes.Orange, 3), centre, new Point(centre.X + Math.Sin(angle) * 18, centre.Y - Math.Cos(angle) * 18));
        var label = new FormattedText(_label, System.Globalization.CultureInfo.CurrentCulture, FlowDirection.LeftToRight, new Typeface("Segoe UI"), 10, Brushes.Black, dpi);
        dc.DrawText(label, new Point(32 - label.Width / 2, 56));
        var value = new FormattedText(_value.ToString("0"), System.Globalization.CultureInfo.CurrentCulture, FlowDirection.LeftToRight, new Typeface("Segoe UI"), 10, Brushes.DarkBlue, dpi);
        dc.DrawText(value, new Point(32 - value.Width / 2, 67));
    }
}
