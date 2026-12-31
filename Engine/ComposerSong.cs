using System.Text.Json;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// Task E (the user, 2026-12-23): ONE song format for the Sound Composer - every platform's tab edits the same song; what differs
/// is each machine's own sound hardware, kept in its own settings block (Paula, SAGA, MorphOS, AmigaOS 4, the IIgs's Ensoniq, the
/// MEGA65's audio DMA + SIDs, PS2 SPU2, PS3, and the mixing desk of Windows / Linux / Mac). A tracker: channels of rows, each cell a
/// note, an instrument, a volume and an effect. ComposerSynth plays it as the chosen machine would.
/// </summary>
public class ComposerSong
{
    public string Name { get; set; } = "New song";
    /// <summary>A sound effect (played once) rather than music.</summary>
    public bool IsEffect { get; set; }
    public int Bpm { get; set; } = 120;
    /// <summary>Rows per beat (4 = sixteenth notes).</summary>
    public int RowsPerBeat { get; set; } = 4;
    public int Rows { get; set; } = 64;
    public bool Loop { get; set; } = true;
    /// <summary>The platform whose tab is chosen (ComposerPlatform) - the Build's platform for a normal project.</summary>
    public string Platform { get; set; } = ComposerPlatform.Windows;
    public List<ComposerInstrument> Instruments { get; set; } = new() { ComposerInstrument.Lead(), ComposerInstrument.Bass(), ComposerInstrument.Drum(), ComposerInstrument.Pad() };
    public List<ComposerChannel> Channels { get; set; } = new() { new() { Name = "Lead" }, new() { Name = "Bass", Pan = -0.3 }, new() { Name = "Drums" }, new() { Name = "Pad", Pan = 0.3 } };
    public string Notes { get; set; } = "";

    public PaulaSettings Paula { get; set; } = new();
    public PamelaSettings Pamela { get; set; } = new();
    public MorphOsSettings MorphOs { get; set; } = new();
    public AmigaOs4Settings AmigaOs4 { get; set; } = new();
    public IigsSettings Iigs { get; set; } = new();
    public Mega65AudioSettings Mega65 { get; set; } = new();
    public Ps2Settings Ps2 { get; set; } = new();
    public Ps3Settings Ps3 { get; set; } = new();
    public MixerSettings Mixer { get; set; } = new();

    public ComposerCell Cell(int channel, int row)
    {
        var c = Channels[channel].Cells;
        while (c.Count <= row) c.Add(new ComposerCell());
        return c[row];
    }

    public double SecondsPerRow => 60.0 / Math.Max(20, Bpm) / Math.Max(1, RowsPerBeat);

    public string ToJson() => JsonSerializer.Serialize(this);
    public static ComposerSong? FromJson(string json) { try { return JsonSerializer.Deserialize<ComposerSong>(json); } catch { return null; } }

    public const int NoteOff = -2, Empty = -1;
    /// <summary>A hit with no note (b1150): a percussion instrument's drum, or a noise instrument's sound at its own brightness.</summary>
    public const int Hit = -3;
    public static string NoteName(int n) => SidSong.NoteName(n);
    public static double Frequency(int note) => 440.0 * Math.Pow(2, (note - 57) / 12.0); // 57 = A-4

    /// <summary>A C64 composer's song (or the AI's) as a song of this format: its three voices as the first channels.</summary>
    /// <summary>A song made back into the C64's SID song (b1149 - the AI's sounds in the SID Composer): 3 voices, the nearest SID
    /// waves and envelope steps, slides kept.</summary>
    public SidSong ToSid()
    {
        if (Resolved("Commodore 64 (SID)") is var rs && !ReferenceEquals(rs, this)) return rs.ToSid(); // (noise and drums made concrete first - b1150)
        static int Nearest(double[] table, double ms) { int best = 0; for (int k = 1; k < table.Length; k++) if (Math.Abs(table[k] - ms) < Math.Abs(table[best] - ms)) best = k; return best; }
        var sid = new SidSong { Name = Name, IsEffect = IsEffect, Loop = Loop, Rows = Rows, Instruments = new(), Voices = new() };
        sid.FramesPerRow = Math.Clamp((int)Math.Round(50.0 * 60 / (Math.Max(30, Bpm) * Math.Max(1, RowsPerBeat))), 1, 31);
        foreach (var i in Instruments)
            sid.Instruments.Add(new SidInstrument
            {
                Name = i.Name, Noise = i.Wave == ComposerWave.Noise, Saw = i.Wave == ComposerWave.Saw, Triangle = i.Wave is ComposerWave.Triangle or ComposerWave.Sine,
                Pulse = i.Wave is ComposerWave.Square or ComposerWave.Sample, PulseWidth = Math.Clamp((int)Math.Round(i.PulseWidth * 4096), 64, 4032),
                Attack = Nearest(SidAttackMs, i.AttackMs), Decay = Nearest(SidDecayMs, i.DecayMs), Sustain = Math.Clamp((int)Math.Round(i.Sustain * 15), 0, 15), Release = Nearest(SidDecayMs, i.ReleaseMs)
            });
        for (int k = 0; k < Instruments.Count && k < sid.Instruments.Count; k++) // a noise filter: the SID's own (the chip's one filter - b1150)
            if (Instruments[k].Wave == ComposerWave.Noise && Instruments[k].Filter != NoiseFilter.None)
            {
                sid.Instruments[k].Filter = true;
                sid.Cutoff = (int)Math.Round(Math.Clamp(Instruments[k].FilterCutoff, 0, 1) * 2047); sid.Resonance = (int)Math.Round(Math.Clamp(Instruments[k].FilterEmphasis, 0, 1) * 15);
                sid.LowPass = Instruments[k].Filter == NoiseFilter.LowPass; sid.HighPass = Instruments[k].Filter == NoiseFilter.HighPass; sid.BandPass = Instruments[k].Filter == NoiseFilter.BandPass;
            }
        foreach (var ch in Channels.Take(3))
            sid.Voices.Add(ch.Cells.Select(c => new SidCell { Note = c.Note, Instrument = c.Instrument, Slide = c.Effect == ComposerEffect.Slide ? c.EffectValue : 0 }).ToList());
        while (sid.Voices.Count < 3) sid.Voices.Add(Enumerable.Range(0, Rows).Select(_ => new SidCell()).ToList());
        return sid;
    }

    /// <summary>The tracker's three letters for a hit: the drum's name, or ~~~ for noise.</summary>
    public static string HitName(ComposerInstrument? i) => i?.Kind == ComposerKind.Percussion ? i.DrumType switch
    {
        ComposerDrum.Kick => "KCK", ComposerDrum.Snare => "SNR", ComposerDrum.HiHat => "HHT", ComposerDrum.OpenHat => "OHT", ComposerDrum.Cymbal => "CYM", ComposerDrum.Tom => "TOM", _ => "CLP"
    } : "~~~";

    /// <summary>A copy with every noise and percussion instrument made concrete (b1150): each drum's recipe (its wave, envelope, the pitch
    /// it plays and its slide), each hit given that note - what the synth and every machine's exporter (SID, IIgs, MEGA65, Paula) play,
    /// so all of them sound the same.</summary>
    public ComposerSong Resolved(string? platform = null)
    {
        platform ??= Platform;
        bool sid = platform is "C64" or "Commodore 64 (SID)";
        bool sampled = platform is ComposerPlatform.Iigs or ComposerPlatform.Mega65 or ComposerPlatform.Amiga68k or ComposerPlatform.Vampire;
        if (Instruments.All(i => i.Kind == ComposerKind.Pitched) && Channels.All(c => c.Cells.All(x => x.Note != Hit))) return this;
        var song = FromJson(ToJson()) ?? this;
        var hitNote = new int[song.Instruments.Count];
        var hitFx = new (ComposerEffect Fx, int Value)[song.Instruments.Count];
        for (int k = 0; k < song.Instruments.Count; k++)
        {
            var i = song.Instruments[k];
            hitNote[k] = 48;
            if (i.Kind == ComposerKind.Noise)
            {
                i.Wave = ComposerWave.Noise;
                hitNote[k] = 36 + (int)Math.Round(Math.Clamp(i.Brightness, 0, 1) * 60); // (C-3 rumble .. C-8 hiss)
            }
            else if (i.Kind == ComposerKind.Percussion)
            {
                // each chip's own recipes (b1150): wave, attack/decay/sustain/release (ms), the note hit, its slide, the noise filter
                var r = DrumRecipe(i.DrumType, sid, sampled);
                i.Wave = r.Wave; i.AttackMs = r.A; i.DecayMs = r.D; i.Sustain = r.S; i.ReleaseMs = r.R; i.PulseWidth = r.Pulse;
                i.Filter = r.Filter; i.FilterCutoff = r.Cutoff; i.FilterEmphasis = r.Emphasis;
                hitNote[k] = r.Note; hitFx[k] = (r.Fx, r.FxValue);
            }
            i.Kind = ComposerKind.Pitched; // (concrete now: resolving the copy again changes nothing)
        }
        foreach (var ch in song.Channels)
        {
            int last = 0;
            foreach (var c in ch.Cells)
            {
                if (c.Instrument >= 0) last = c.Instrument;
                if (c.Note != Hit) continue;
                int k = Math.Clamp(c.Instrument >= 0 ? c.Instrument : last, 0, Math.Max(0, song.Instruments.Count - 1));
                c.Note = k < hitNote.Length ? hitNote[k] : 48;
                if (c.Instrument < 0) c.Instrument = k;
                if (c.Effect == ComposerEffect.None && k < hitFx.Length && hitFx[k].Fx != ComposerEffect.None) { c.Effect = hitFx[k].Fx; c.EffectValue = hitFx[k].Value; }
            }
        }
        return song;
    }

    /// <summary>A drum made for a machine (b1150 - percussion is chip-specific): the C64's SID - pulse and triangle drops and its noise
    /// (its filter is the whole chip's); the sampled machines (Apple IIgs, MEGA65, Amiga) - sine drops and filtered noise as samples;
    /// the modern ones - the same, fuller.</summary>
    public static (ComposerWave Wave, double A, double D, double S, double R, double Pulse, int Note, ComposerEffect Fx, int FxValue, NoiseFilter Filter, double Cutoff, double Emphasis)
        DrumRecipe(ComposerDrum drum, bool sid, bool sampled) => (drum, sid) switch
    {
        (ComposerDrum.Kick, true) => (ComposerWave.Square, 0, 90, 0, 30, 0.5, 40, ComposerEffect.Slide, -14, NoiseFilter.None, 0.7, 0.2),
        (ComposerDrum.Snare, true) => (ComposerWave.Noise, 0, 140, 0, 60, 0.5, 72, ComposerEffect.None, 0, NoiseFilter.None, 0.7, 0.2),
        (ComposerDrum.HiHat, true) => (ComposerWave.Noise, 0, 30, 0, 20, 0.5, 100, ComposerEffect.None, 0, NoiseFilter.None, 0.7, 0.2),
        (ComposerDrum.OpenHat, true) => (ComposerWave.Noise, 0, 240, 0.1, 120, 0.5, 100, ComposerEffect.None, 0, NoiseFilter.None, 0.7, 0.2),
        (ComposerDrum.Cymbal, true) => (ComposerWave.Noise, 0, 750, 0.15, 400, 0.5, 104, ComposerEffect.None, 0, NoiseFilter.None, 0.7, 0.2),
        (ComposerDrum.Tom, true) => (ComposerWave.Triangle, 0, 200, 0, 60, 0.5, 45, ComposerEffect.Slide, -7, NoiseFilter.None, 0.7, 0.2),
        (ComposerDrum.Clap, true) => (ComposerWave.Noise, 0, 80, 0, 40, 0.5, 80, ComposerEffect.None, 0, NoiseFilter.None, 0.7, 0.2),
        (ComposerDrum.Kick, false) => (ComposerWave.Sine, 0, sampled ? 130 : 160, 0, 50, 0.5, 38, ComposerEffect.Slide, -16, NoiseFilter.None, 0.7, 0.2),
        (ComposerDrum.Snare, false) => (ComposerWave.Noise, 0, 160, 0, 70, 0.5, 72, ComposerEffect.None, 0, NoiseFilter.BandPass, 0.62, 0.35),
        (ComposerDrum.HiHat, false) => (ComposerWave.Noise, 0, 35, 0, 25, 0.5, 100, ComposerEffect.None, 0, NoiseFilter.HighPass, 0.8, 0.2),
        (ComposerDrum.OpenHat, false) => (ComposerWave.Noise, 0, 280, 0.1, 150, 0.5, 100, ComposerEffect.None, 0, NoiseFilter.HighPass, 0.78, 0.2),
        (ComposerDrum.Cymbal, false) => (ComposerWave.Noise, 0, 1100, 0.2, 700, 0.5, 104, ComposerEffect.None, 0, NoiseFilter.HighPass, 0.72, 0.4),
        (ComposerDrum.Tom, false) => (ComposerWave.Sine, 0, 240, 0, 80, 0.5, 47, ComposerEffect.Slide, -6, NoiseFilter.None, 0.7, 0.2),
        _ => (ComposerWave.Noise, 0, 90, 0, 40, 0.5, 80, ComposerEffect.None, 0, NoiseFilter.BandPass, 0.6, 0.5)
    };

    public static ComposerSong FromSid(SidSong sid)
    {
        var song = new ComposerSong { Name = sid.Name, IsEffect = sid.IsEffect, Loop = sid.Loop, Rows = sid.Rows, Instruments = new(), Channels = new() };
        // the SID's speed: frames (50 a second) per row
        song.RowsPerBeat = 4;
        song.Bpm = Math.Clamp((int)Math.Round(50.0 * 60 / (Math.Max(1, sid.FramesPerRow) * 4)), 40, 240);
        foreach (var i in sid.Instruments)
            song.Instruments.Add(new ComposerInstrument
            {
                Name = i.Name,
                Wave = i.Noise ? ComposerWave.Noise : i.Saw ? ComposerWave.Saw : i.Triangle ? ComposerWave.Triangle : ComposerWave.Square,
                PulseWidth = i.PulseWidth / 4096.0,
                AttackMs = SidAttackMs[Math.Clamp(i.Attack, 0, 15)],
                DecayMs = SidDecayMs[Math.Clamp(i.Decay, 0, 15)],
                Sustain = i.Sustain / 15.0,
                ReleaseMs = SidDecayMs[Math.Clamp(i.Release, 0, 15)]
            });
        string[] names = { "Lead", "Bass", "Rhythm" };
        double[] pans = { 0, -0.3, 0.3 };
        for (int v = 0; v < sid.Voices.Count; v++)
        {
            var ch = new ComposerChannel { Name = v < names.Length ? names[v] : $"Voice {v + 1}", Pan = v < pans.Length ? pans[v] : 0 };
            foreach (var c in sid.Voices[v])
                ch.Cells.Add(new ComposerCell { Note = c.Note, Instrument = c.Instrument, Effect = c.Slide != 0 ? ComposerEffect.Slide : ComposerEffect.None, EffectValue = c.Slide });
            song.Channels.Add(ch);
        }
        if (song.Instruments.Count == 0) song.Instruments.Add(ComposerInstrument.Lead());
        return song;
    }
    private static readonly double[] SidAttackMs = { 2, 8, 16, 24, 38, 56, 68, 80, 100, 250, 500, 800, 1000, 3000, 5000, 8000 };
    private static readonly double[] SidDecayMs = { 6, 24, 48, 72, 114, 168, 204, 240, 300, 750, 1500, 2400, 3000, 9000, 15000, 24000 };
}

public class ComposerChannel
{
    public string Name { get; set; } = "Channel";
    /// <summary>0..1 (the mixing desk's fader).</summary>
    public double Volume { get; set; } = 0.8;
    /// <summary>-1 left .. +1 right.</summary>
    public double Pan { get; set; }
    public bool Mute { get; set; }
    public bool Solo { get; set; }
    /// <summary>The mixing desk's send to the reverb, 0..1.</summary>
    public double ReverbSend { get; set; } = 0.15;
    public List<ComposerCell> Cells { get; set; } = new();
}

public enum ComposerEffect { None, Slide, Vibrato, Arpeggio, VolumeSlide, Cut }

public class ComposerCell
{
    public int Note { get; set; } = ComposerSong.Empty;
    public int Instrument { get; set; } = -1;
    /// <summary>-1: the instrument's own; else 0..64 (as a tracker's).</summary>
    public int Volume { get; set; } = -1;
    public ComposerEffect Effect { get; set; }
    public int EffectValue { get; set; }
    public bool IsEmpty => Note == ComposerSong.Empty && Instrument < 0 && Volume < 0 && Effect == ComposerEffect.None;
}

public enum ComposerWave { Square, Saw, Triangle, Sine, Noise, Sample }

/// <summary>What an instrument is (b1150 - musical notes, non-pitched sounds and percussion kept apart): Pitched plays notes (C4, D4...);
/// Noise is a non-pitched sound (hiss, wind, rain, explosions) - a hit needs no note, its Brightness sets how bright or deep; Percussion
/// is a named drum (its Drum) made for each machine's chip from its recipe.</summary>
public enum ComposerKind { Pitched, Noise, Percussion }
public enum ComposerDrum { Kick, Snare, HiHat, OpenHat, Cymbal, Tom, Clap }
/// <summary>A noise instrument's own filter (b1150).</summary>
public enum NoiseFilter { None, LowPass, HighPass, BandPass }

public class ComposerInstrument
{
    public string Name { get; set; } = "Instrument";
    public ComposerWave Wave { get; set; } = ComposerWave.Square;
    public ComposerKind Kind { get; set; } = ComposerKind.Pitched;
    public ComposerDrum DrumType { get; set; } = ComposerDrum.Kick;
    /// <summary>A noise instrument's brightness, 0 (deep rumble) - 1 (bright hiss).</summary>
    public double Brightness { get; set; } = 0.5;
    // ---- noise's own controls (b1150 - not borrowed from pitch): any instrument whose wave is noise ----
    /// <summary>How long a hit sounds before it fades (ms; 0 - as long as it is held).</summary>
    public double NoiseLengthMs { get; set; }
    public NoiseFilter Filter { get; set; } = NoiseFilter.None;
    /// <summary>The filter's frequency, 0 (100 Hz) - 1 (18 kHz).</summary>
    public double FilterCutoff { get; set; } = 0.7;
    /// <summary>Frequency emphasis (the filter's resonance), 0-1.</summary>
    public double FilterEmphasis { get; set; } = 0.2;
    /// <summary>Modulation: a wobble of the loudness and the filter - its speed (Hz) and depth (0-1).</summary>
    public double NoiseModRate { get; set; } = 4;
    public double NoiseModDepth { get; set; }
    /// <summary>A recorded sound (WAV) when Wave is Sample - a Paula / SAGA / IIgs / MEGA65 sample; its pitch is C-4.</summary>
    public string? SamplePath { get; set; }
    public double PulseWidth { get; set; } = 0.5;
    public double AttackMs { get; set; } = 5;
    public double DecayMs { get; set; } = 200;
    public double Sustain { get; set; } = 0.6;
    public double ReleaseMs { get; set; } = 150;
    public double Volume { get; set; } = 0.8;
    public int Transpose { get; set; }
    /// <summary>Cents.</summary>
    public double Detune { get; set; }
    public double VibratoDepth { get; set; }
    public double VibratoRate { get; set; } = 5;
    public static ComposerInstrument Lead() => new() { Name = "Lead", Wave = ComposerWave.Square, PulseWidth = 0.35, DecayMs = 300, Sustain = 0.6, VibratoDepth = 10 };
    public static ComposerInstrument Bass() => new() { Name = "Bass", Wave = ComposerWave.Saw, DecayMs = 250, Sustain = 0.5, Volume = 0.9, Transpose = -12 };
    public static ComposerInstrument Drum() => new() { Name = "Drum", Wave = ComposerWave.Noise, AttackMs = 1, DecayMs = 90, Sustain = 0, ReleaseMs = 40 };
    public static ComposerInstrument Pad() => new() { Name = "Pad", Wave = ComposerWave.Triangle, AttackMs = 300, DecayMs = 500, Sustain = 0.7, ReleaseMs = 600, Volume = 0.5 };
}

/// <summary>The tabs (and the machines the song is played as).</summary>
public static class ComposerPlatform
{
    public const string Amiga68k = "Amiga 68k (Paula)", Vampire = "Vampire V4 (PAMELA)", MorphOs = "MorphOS", AmigaOs4 = "AmigaOS 4", Iigs = "Apple IIgs (Ensoniq)",
        Mega65 = "MEGA65", Ps2 = "PlayStation 2 (SPU2)", Ps3 = "PlayStation 3", Windows = "Windows", Linux = "Linux", Mac = "Mac";
    /// <summary>The tabs of the one large composer (Ultima 5 - 8 projects): every Build platform. (The IIgs, MEGA65 and C64 have their own.)</summary>
    public static readonly string[] All = { Windows, Linux, Mac, Amiga68k, Vampire, MorphOs, AmigaOs4, Ps2, Ps3 };
    /// <summary>The file each machine's song is saved as.</summary>
    public static string Extension(string p) => p switch
    {
        Amiga68k => ".mod", Vampire => ".p16.mod", Ps2 => ".vag", Ps3 => ".at3.wav", Iigs => ".iigssq", Mega65 => ".m65sq", MorphOs or AmigaOs4 => ".ahi.wav", _ => ".wav"
    };
    /// <summary>The channels the machine plays at once.</summary>
    public static int MaxChannels(string p) => p switch
    {
        Amiga68k => 4, Vampire => 8, Iigs => 5, Mega65 => 5, Ps2 => 48, Ps3 => 32, MorphOs or AmigaOs4 => 16, _ => 64
    };
}

/// <summary>The Amiga's Paula: 4 DMA channels, 8-bit, 0 + 3 left, 1 + 2 right; the power-LED low-pass filter.</summary>
public class PaulaSettings
{
    public bool Stereo { get; set; } = true;
    /// <summary>0 = mono .. 100 = the real Amiga's hard left / right.</summary>
    public int StereoSeparation { get; set; } = 70;
    /// <summary>The LED filter (the power LED bright = on, dim = off): a 3.3 kHz low-pass.</summary>
    public bool LedFilter { get; set; } = true;
    /// <summary>The always-on 4.4 kHz (A500) / 28 kHz (A1200) output filter.</summary>
    public bool A500Filter { get; set; } = true;
    public bool Pal { get; set; } = true;
    /// <summary>The sample rate samples are stored at (Paula's period) - 8287 Hz is C-3 in ProTracker.</summary>
    public int SampleRate { get; set; } = 16574;
    public bool ChannelVolumeRamp { get; set; }
}

/// <summary>The Vampire V4's PAMELA (SAGA audio - flype44/Vampire AUDIO, saga_audio.h): 8 channels at $DFF400 + n * $10 (0-3 also
/// Paula's old registers): SAUDnPTR (32-bit, Chip or Fast RAM), LEN (words), VOL (8.8 left | right, 0-128 each - its own pan),
/// CTL (bit 0 16-bit, bit 1 one-shot, bit 2 stereo sample), PER (Paula's clock / rate, at least 2); DMA AUD4-7 in DMACON2 $DFF296,
/// "block finished" in INTENA2 $DFF29A. No master register: MasterVolume scales every channel's VOL. The LED filter is Paula's
/// (CIA-A). Only the Vampire V4 build plays it.</summary>
public class PamelaSettings
{
    public int Channels { get; set; } = 8;
    public bool Bits16 { get; set; } = true;
    public bool OneShotEffects { get; set; } = true;
    public bool StereoSamples { get; set; }
    public int SampleRate { get; set; } = 44100;
    /// <summary>Channels 0-3 hard left / right as Paula's; off: PAMELA's own left / right volumes for every channel.</summary>
    public bool PaulaVoicesFirst { get; set; }
    public bool LedFilter { get; set; }
    /// <summary>Stereo out (off: mono - every channel in both speakers).</summary>
    public bool Stereo { get; set; } = true;
    /// <summary>0 = mono .. 100 = full width (the channels' pans scaled).</summary>
    public int StereoSeparation { get; set; } = 100;
    public bool Pal { get; set; } = true;
    /// <summary>0..128: scales each channel's VOL (PAMELA has no master register).</summary>
    public int MasterVolume { get; set; } = 128;
}

public class MorphOsSettings
{
    public string Output { get; set; } = "AHI";
    public int SampleRate { get; set; } = 44100;
    public int Channels { get; set; } = 16;
    public int MasterVolume { get; set; } = 80;
    public bool Reverb { get; set; }
}

public class AmigaOs4Settings
{
    public string Output { get; set; } = "AHI";
    public int SampleRate { get; set; } = 44100;
    public int Channels { get; set; } = 16;
    public int MasterVolume { get; set; } = 80;
}

/// <summary>The IIgs's Ensoniq DOC: 32 oscillators (paired), 8-bit wavetables in 64 KB of sound RAM.</summary>
public class IigsSettings
{
    public int Oscillators { get; set; } = 30;
    /// <summary>The wavetable size, 256 .. 32768 bytes.</summary>
    public int WaveSize { get; set; } = 256;
    public bool StereoCard { get; set; }
    public int MasterVolume { get; set; } = 12;
    public int SoundRamKb { get; set; } = 64;
}

/// <summary>The MEGA65: 4 audio DMA channels (8 / 16-bit samples) + 2 SIDs (or 4) + the mixer's per-source volume and pan.</summary>
public class Mega65AudioSettings
{
    public bool UseDmaChannels { get; set; } = true;
    public bool Use16Bit { get; set; }
    public int Sids { get; set; } = 2;
    /// <summary>The SIDs play the channels past the DMA's four (as SID voices).</summary>
    public bool SidsForExtraChannels { get; set; } = true;
    public int SampleRate { get; set; } = 22050;
    public int MasterVolume { get; set; } = 200;
    public int LeftRightMix { get; set; } = 80;
}

/// <summary>The PS2's SPU2: 48 voices (ADPCM), its reverb (its preset rooms).</summary>
public class Ps2Settings
{
    public int Voices { get; set; } = 48;
    public string Reverb { get; set; } = "Room";
    public int ReverbDepth { get; set; } = 40;
    public int MasterVolume { get; set; } = 100;
    public bool Adpcm { get; set; } = true;
}

public class Ps3Settings
{
    public int Voices { get; set; } = 32;
    public string Output { get; set; } = "Stereo";
    public int SampleRate { get; set; } = 48000;
    public int MasterVolume { get; set; } = 100;
    public int ReverbDepth { get; set; } = 25;
}

/// <summary>Windows / Linux / Mac: the mixing desk - master, a 3-band EQ, reverb, a compressor.</summary>
public class MixerSettings
{
    public double Master { get; set; } = 0.9;
    public double EqLowDb { get; set; }
    public double EqMidDb { get; set; }
    public double EqHighDb { get; set; }
    public double ReverbSize { get; set; } = 0.5;
    public double ReverbMix { get; set; } = 0.25;
    public double CompressorThresholdDb { get; set; } = -10;
    public double CompressorRatio { get; set; } = 3;
    public int SampleRate { get; set; } = 44100;
    public bool Limiter { get; set; } = true;
}
