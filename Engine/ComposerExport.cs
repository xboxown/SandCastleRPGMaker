using System.Text;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// Each machine's own song file (the user, 2026-12-24: "save it to the correct format for that platform" - a song made for one
/// platform plays only there):
///  - Amiga 68k (Paula): a ProTracker module ("M.K.", 4 channels, 8-bit samples, Amiga periods) - what Paula's players play.
///  - Vampire V4 (PAMELA): the same module with PAMELA's voices ("8CHN" / "16CH" - up to 16 channels).
///  - PlayStation 2: a VAG (the SPU2's 4-bit ADPCM, "VAGp", big-endian header) - what the SPU2 plays from its own RAM.
///  - PS3 (48 kHz), MorphOS / AmigaOS 4 (AHI 16-bit), Windows / Linux / Mac: WAV at the machine's rate.
/// </summary>
public static class ComposerExport
{
    /// <summary>Writes the song for its platform; returns the file's path.</summary>
    public static string Write(ComposerSong song, string platform, string pathWithoutExtension)
    {
        string path = pathWithoutExtension + ComposerPlatform.Extension(platform);
        switch (platform)
        {
            case ComposerPlatform.Amiga68k: File.WriteAllBytes(path, Mod(song, 4)); break;
            case ComposerPlatform.Vampire: File.WriteAllBytes(path, Mod(song, 8)); break;
            case ComposerPlatform.Ps2: File.WriteAllBytes(path, Vag(ComposerSynth.Render(song, platform, 600), 48000, song.Name)); break;
            case ComposerPlatform.Ps3: WriteWavAt(path, ComposerSynth.Render(song, platform, 600), song.Ps3.SampleRate); break;
            case ComposerPlatform.Mega65: File.WriteAllBytes(path, Mega65Seq(song)); break;
            case ComposerPlatform.Iigs: File.WriteAllBytes(path, IigsSeq(song)); break;
            default: ComposerSynth.WriteWav(path, ComposerSynth.Render(song, platform, 600)); break;
        }
        return path;
    }

    // ---------------- ProTracker / multi-channel MOD ----------------

    // Amiga periods, octaves 1-3 (C-1 .. B-3) - finetune 0
    private static readonly int[] Periods =
    {
        856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453,
        428, 404, 381, 360, 339, 320, 302, 285, 269, 254, 240, 226,
        214, 202, 190, 180, 170, 160, 151, 143, 135, 127, 120, 113
    };

    public static byte[] Mod(ComposerSong song, int channels)
    {
        song = song.Resolved(ComposerPlatform.Amiga68k); // (b1150: noise and drums made concrete for the sampled machines)
        channels = channels switch { <= 4 => 4, <= 6 => 6, <= 8 => 8, _ => 16 };
        var ms = new MemoryStream();
        void Str(string s, int len) { var b = new byte[len]; Encoding.ASCII.GetBytes(s.Length > len ? s[..len] : s).CopyTo(b, 0); ms.Write(b); }
        void Be16(int v) { ms.WriteByte((byte)(v >> 8)); ms.WriteByte((byte)v); }
        Str(song.Name, 20);
        // the samples: each instrument played at C-3 (8287 Hz: ProTracker's C-3) for a second, its end looped while it sustains
        var samples = new List<(sbyte[] Data, int LoopStart, int LoopLen, int Volume)>();
        foreach (var inst in song.Instruments.Take(31)) samples.Add(InstrumentSample(song, inst));
        for (int i = 0; i < 31; i++)
        {
            if (i < samples.Count)
            {
                var (d, ls, ll, vol) = samples[i];
                Str(song.Instruments[i].Name, 22);
                Be16(d.Length / 2); ms.WriteByte(0); ms.WriteByte((byte)vol); Be16(ls / 2); Be16(Math.Max(1, ll / 2));
            }
            else { Str("", 22); Be16(0); ms.WriteByte(0); ms.WriteByte(0); Be16(0); Be16(1); }
        }
        int patterns = Math.Max(1, (song.Rows + 63) / 64);
        patterns = Math.Min(patterns, 128);
        ms.WriteByte((byte)patterns);
        ms.WriteByte(127);
        for (int i = 0; i < 128; i++) ms.WriteByte((byte)(i < patterns ? i : 0));
        Str(channels switch { 4 => "M.K.", 6 => "6CHN", 8 => "8CHN", _ => "16CH" }, 4);
        // speed / tempo at row 0: Fxx (speed 6, tempo = BPM * rowsPerBeat / 4)
        int tempo = Math.Clamp(song.Bpm * song.RowsPerBeat / 4, 32, 255);
        for (int p = 0; p < patterns; p++)
            for (int r = 0; r < 64; r++)
                for (int c = 0; c < channels; c++)
                {
                    int row = p * 64 + r;
                    var cell = c < song.Channels.Count && row < song.Channels[c].Cells.Count && row < song.Rows ? song.Channels[c].Cells[row] : null;
                    int period = 0, sample = 0, fx = 0, fxv = 0;
                    if (cell is not null)
                    {
                        int inst = cell.Instrument >= 0 ? cell.Instrument : -1;
                        if (cell.Note >= 0)
                        {
                            int transpose = inst >= 0 && inst < song.Instruments.Count ? song.Instruments[inst].Transpose : 0;
                            int idx = cell.Note + transpose - 24; // our C-4 (the sample at 16574 Hz) = ProTracker C-3 (period 214)
                            while (idx < 0) idx += 12;
                            while (idx >= Periods.Length) idx -= 12;
                            period = Periods[idx];
                            if (inst < 0) inst = 0;
                        }
                        if (inst >= 0 && inst < 31) sample = inst + 1;
                        if (cell.Note == ComposerSong.NoteOff) { fx = 0xC; fxv = 0; }
                        if (cell.Volume >= 0) { fx = 0xC; fxv = Math.Clamp(cell.Volume, 0, 64); }
                        switch (cell.Effect)
                        {
                            case ComposerEffect.Slide: fx = cell.EffectValue >= 0 ? 1 : 2; fxv = Math.Clamp(Math.Abs(cell.EffectValue) / 4, 1, 255); break;
                            case ComposerEffect.Vibrato: fx = 4; fxv = Math.Clamp(cell.EffectValue, 0, 255); break;
                            case ComposerEffect.Arpeggio: fx = 0; fxv = cell.EffectValue & 0xFF; break;
                            case ComposerEffect.VolumeSlide: fx = 0xA; fxv = cell.EffectValue >= 0 ? Math.Clamp(cell.EffectValue, 0, 15) << 4 : Math.Clamp(-cell.EffectValue, 0, 15); break;
                            case ComposerEffect.Cut: fx = 0xC; fxv = 0; break;
                        }
                    }
                    if (row == 0 && c == 0 && fx == 0 && fxv == 0) { fx = 0xF; fxv = tempo; }
                    if (row == 0 && c == 1 && fx == 0 && fxv == 0) { fx = 0xF; fxv = 6; }
                    if (!song.Loop && row == Math.Min(song.Rows, patterns * 64) - 1 && c == channels - 1 && fx == 0 && fxv == 0) { fx = 0xF; fxv = 0; } // stop at the end
                    ms.WriteByte((byte)((sample & 0xF0) | (period >> 8 & 0x0F)));
                    ms.WriteByte((byte)period);
                    ms.WriteByte((byte)((sample & 0x0F) << 4 | fx & 0x0F));
                    ms.WriteByte((byte)fxv);
                }
        foreach (var (d, _, _, _) in samples) foreach (var b in d) ms.WriteByte((byte)b);
        // The machine's settings (Sandcastle's own block at the end - other players ignore it; the game reads it, mod.c):
        // "SCND", version 1, platform (0 Paula, 1 PAMELA), stereo, separation 0-100, LED filter, A500 filter, master 0-128, then
        // each channel's pan (0 left .. 255 right).
        bool pamela = channels > 4;
        ms.Write("SCND"u8);
        ms.WriteByte(1);
        ms.WriteByte((byte)(pamela ? 1 : 0));
        ms.WriteByte((byte)((pamela ? song.Pamela.Stereo : song.Paula.Stereo) ? 1 : 0));
        ms.WriteByte((byte)Math.Clamp(pamela ? song.Pamela.StereoSeparation : song.Paula.StereoSeparation, 0, 100));
        ms.WriteByte((byte)((pamela ? song.Pamela.LedFilter : song.Paula.LedFilter) ? 1 : 0));
        ms.WriteByte((byte)(!pamela && song.Paula.A500Filter ? 1 : 0));
        ms.WriteByte((byte)Math.Clamp(pamela ? song.Pamela.MasterVolume : 128, 0, 128));
        ms.WriteByte((byte)channels);
        for (int c = 0; c < channels; c++)
        {
            double pan = !pamela || song.Pamela.PaulaVoicesFirst && c < 4 ? ((c % 4) is 0 or 3 ? -1 : 1) : c < song.Channels.Count ? song.Channels[c].Pan : 0;
            ms.WriteByte((byte)Math.Clamp(128 + pan * 127, 0, 255));
        }
        return ms.ToArray();
    }

    private static (sbyte[] Data, int LoopStart, int LoopLen, int Volume) InstrumentSample(ComposerSong song, ComposerInstrument inst)
    {
        // one note held: C-3 here sounds at ProTracker's C-1 x 4 = 8287 Hz playback of a sample recorded at that rate
        var copy = new ComposerInstrument
        {
            Name = inst.Name, Wave = inst.Wave, SamplePath = inst.SamplePath, PulseWidth = inst.PulseWidth, AttackMs = inst.AttackMs, DecayMs = inst.DecayMs,
            Sustain = inst.Sustain, ReleaseMs = inst.ReleaseMs, Volume = 1, VibratoDepth = 0,
            NoiseLengthMs = inst.NoiseLengthMs, Filter = inst.Filter, FilterCutoff = inst.FilterCutoff, FilterEmphasis = inst.FilterEmphasis, NoiseModRate = inst.NoiseModRate, NoiseModDepth = inst.NoiseModDepth
        };
        var one = new ComposerSong { Rows = 8, Bpm = 60, RowsPerBeat = 4, IsEffect = true, Loop = false, Platform = ComposerPlatform.Windows, Instruments = new() { copy }, Mixer = new MixerSettings { ReverbMix = 0, CompressorRatio = 1, Master = 1 },
            Channels = new() { new ComposerChannel { Volume = 1, ReverbSend = 0, Cells = { new ComposerCell { Note = 48, Instrument = 0 } } } } };
        var pcm = ComposerSynth.Render(one, ComposerPlatform.Windows, 1.2);
        const int rate = 8287 * 2; // C-3 of ours played at ProTracker's C-2's rate (16574 Hz)
        double step = ComposerSynth.Rate / (double)rate;
        var data = new List<sbyte>();
        double peak = 1;
        for (int i = 0; i + 1 < pcm.Length; i += 2) peak = Math.Max(peak, Math.Abs(pcm[i] + pcm[i + 1]) / 2.0);
        for (double pos = 0; (int)pos * 2 + 1 < pcm.Length && data.Count < 65000; pos += step)
        {
            int i = (int)pos * 2;
            data.Add((sbyte)Math.Clamp((pcm[i] + pcm[i + 1]) / 2.0 / peak * 127, -127, 127));
        }
        if (data.Count % 2 == 1) data.Add(0);
        bool sustains = inst.Sustain > 0.05 && inst.Wave != ComposerWave.Noise && inst.Wave != ComposerWave.Sample;
        int loopLen = 0, loopStart = 0;
        if (sustains)
        {
            // loop one whole cycle late in the note (the sustain)
            int cycle = (int)Math.Round(rate / ComposerSong.Frequency(48));
            loopLen = Math.Max(2, cycle * 4 & ~1);
            loopStart = Math.Max(0, (data.Count * 3 / 4 - loopLen) & ~1);
            data = data.Take(loopStart + loopLen).ToList();
        }
        if (data.Count < 2) data.AddRange(new sbyte[] { 0, 0 });
        return (data.ToArray(), loopStart, loopLen, (int)Math.Clamp(inst.Volume * 64, 0, 64));
    }

    // ---------------- MEGA65 (Player/mega65/ov58.s - the music driver) ----------------

    /// <summary>The MEGA65's song ("SQ", version 1 - ov58.s's header): channels 1-2 on the audio DMA (8-bit unsigned samples at
    /// 16744 Hz - 64 a cycle of C-4, looped while they sustain; the envelope as steps a frame), channels 3-5 on SID 1's voices.</summary>
    public static byte[] Mega65Seq(ComposerSong song)
    {
        song = song.Resolved(ComposerPlatform.Mega65); // (b1150)
        const int rate = 16744, cycle = 64;
        int channels = Math.Clamp(song.Channels.Count, 1, 5), rows = Math.Clamp(song.Rows, 1, 4096);
        var insts = song.Instruments.Take(32).ToList();
        if (insts.Count == 0) insts.Add(ComposerInstrument.Lead());
        int rowFrames = Math.Clamp((int)Math.Round(song.SecondsPerRow * 50), 1, 255);
        var samples = new List<(byte[] Data, bool Loops)>();
        var rnd = new Random(1);
        foreach (var i in insts)
        {
            if (i.Wave == ComposerWave.Sample && i.SamplePath is { Length: > 0 } && ComposerSynth.SampleLoader?.Invoke(i.SamplePath) is { Length: > 0 } rec)
            {
                double step = ComposerSynth.Rate / (double)rate;
                var d = new List<byte>();
                for (double pos = 0; pos < rec.Length && d.Count < 6000; pos += step) d.Add((byte)Math.Clamp(128 + rec[(int)pos] * 127, 0, 255));
                samples.Add((d.ToArray(), false));
            }
            else if (i.Wave == ComposerWave.Noise)
            {
                var d = new byte[4096]; // (shaped by its own filter / modulation - b1150)
                var nt = ComposerSynth.NoiseTable(i, d.Length, d.Length + (int)(i.FilterCutoff * 1000));
                for (int k = 0; k < d.Length; k++) d[k] = (byte)Math.Clamp(128 + nt[k] * 120, 1, 255);
                samples.Add((d, false));
            }
            else
            {
                var d = new byte[cycle * 8];
                for (int k = 0; k < d.Length; k++)
                {
                    double ph = k % cycle / (double)cycle;
                    double v = i.Wave switch
                    {
                        ComposerWave.Saw => 2 * ph - 1,
                        ComposerWave.Triangle => ph < 0.5 ? 4 * ph - 1 : 3 - 4 * ph,
                        ComposerWave.Sine => Math.Sin(2 * Math.PI * ph),
                        _ => ph < i.PulseWidth ? 0.8 : -0.8
                    };
                    d[k] = (byte)Math.Clamp(128 + v * 120, 0, 255);
                }
                samples.Add((d, true));
            }
        }
        var ms = new MemoryStream();
        void W8(int v) => ms.WriteByte((byte)v);
        void W16(int v) { ms.WriteByte((byte)v); ms.WriteByte((byte)(v >> 8)); }
        ms.Write("SQ"u8); W8(1); W8(channels); W8(rowFrames); W16(rows); W8(song.Loop && !song.IsEffect ? 1 : 0); W8(insts.Count);
        int tables = 9 + insts.Count * 16, rowsAt = tables + 216 + 216, sampleAt = rowsAt + rows * channels * 2;
        int at = sampleAt;
        static int Steps(double ms) => Math.Clamp((int)Math.Round(63.0 / Math.Max(1, ms / 20.0)), 1, 63); // 0-63 in ms (50 frames a second)
        static int SidIndex(double ms, double[] table) { int best = 0; for (int k = 1; k < 16; k++) if (Math.Abs(table[k] - ms) < Math.Abs(table[best] - ms)) best = k; return best; }
        double[] sidA = { 2, 8, 16, 24, 38, 56, 68, 80, 100, 250, 500, 800, 1000, 3000, 5000, 8000 }, sidD = { 6, 24, 48, 72, 114, 168, 204, 240, 300, 750, 1500, 2400, 3000, 9000, 15000, 24000 };
        for (int k = 0; k < insts.Count; k++)
        {
            var i = insts[k];
            W16(at); W16(samples[k].Data.Length); W8(samples[k].Loops ? 1 : 0); W8(Math.Clamp((int)(i.Volume * 63), 0, 63));
            int wave = i.Wave switch { ComposerWave.Saw => 0x20, ComposerWave.Triangle or ComposerWave.Sine => 0x10, ComposerWave.Noise => 0x80, _ => 0x40 };
            W8(wave);
            W8(SidIndex(i.AttackMs, sidA) << 4 | SidIndex(i.DecayMs, sidD));
            W8((int)Math.Clamp(i.Sustain * 15, 0, 15) << 4 | SidIndex(i.ReleaseMs, sidD));
            W16((int)Math.Clamp(i.PulseWidth * 4095, 1, 4095));
            W8(Steps(i.AttackMs)); W8(Steps(i.DecayMs)); W8(Steps(i.ReleaseMs)); W8((int)Math.Clamp(i.Sustain * 63, 0, 63)); W8(0);
            at += samples[k].Data.Length;
        }
        for (int n = 0; n < 108; n++) // the audio DMA's step: the rate the C-4 sample plays at for note n
        {
            double r = rate * Math.Pow(2, (n - 48) / 12.0);
            W16((int)Math.Clamp(r * (1L << 24) / 40_500_000, 1, 65535));
        }
        for (int n = 0; n < 108; n++) W16((int)Math.Clamp(ComposerSong.Frequency(n) * 16777216 / 985248, 1, 65535)); // the SID's (PAL)
        for (int r = 0; r < rows; r++)
            for (int c = 0; c < channels; c++)
            {
                var cell = r < song.Channels[c].Cells.Count ? song.Channels[c].Cells[r] : null;
                if (cell is null || cell.Note == ComposerSong.Empty) { W8(0); W8(0); continue; }
                if (cell.Note == ComposerSong.NoteOff || cell.Effect == ComposerEffect.Cut) { W8(0xFF); W8(0); continue; }
                int inst = Math.Clamp(cell.Instrument >= 0 ? cell.Instrument : 0, 0, insts.Count - 1);
                W8(Math.Clamp(cell.Note + insts[inst].Transpose, 0, 107) + 1); W8(inst);
            }
        foreach (var (d, _) in samples) ms.Write(d);
        return ms.ToArray();
    }

    // ---------------- Apple IIgs (Player/iigs/seq.s - the music driver on the Ensoniq DOC) ----------------

    /// <summary>The IIgs's song ("SQ" version 2 - seq.s's header): up to 5 channels on the DOC's oscillators 20-24; each sustaining
    /// instrument one 256-byte cycle on its own DOC page ($6000-$6FFF, 16 at most), a drum or recorded sound a 4 KB one-shot ($4000,
    /// $5000 - 2 at most; more: a cycle); frequencies for the DOC with 32 oscillators (26320 a second); no zero bytes (one stops the DOC).</summary>
    public static byte[] IigsSeq(ComposerSong song)
    {
        song = song.Resolved(ComposerPlatform.Iigs); // (b1150)
        const double sr = 894886.0 / 34, shotRate = 16744;
        int channels = Math.Clamp(song.Channels.Count, 1, 5), rows = Math.Clamp(song.Rows, 1, 4096);
        var insts = song.Instruments.Take(16).ToList();
        if (insts.Count == 0) insts.Add(ComposerInstrument.Lead());
        int rowTicks = Math.Clamp((int)Math.Round(song.SecondsPerRow * 60), 1, 255);
        var waves = new List<(byte[] Data, int Page, int Size, bool Shot)>();
        int shots = 0, cyclePage = 0x60;
        var rnd = new Random(1);
        foreach (var i in insts)
        {
            bool shot = (i.Wave == ComposerWave.Noise || i.Wave == ComposerWave.Sample) && shots < 2;
            if (shot)
            {
                var d = new byte[4096];
                float[]? rec = i.Wave == ComposerWave.Sample && i.SamplePath is { Length: > 0 } ? ComposerSynth.SampleLoader?.Invoke(i.SamplePath) : null;
                double step = ComposerSynth.Rate / shotRate;
                var nt = rec is null ? ComposerSynth.NoiseTable(i, d.Length, 4096 + shots) : null; // (noise shaped by its own filter / modulation - b1150)
                for (int k = 0; k < d.Length; k++)
                {
                    double v = rec is not null ? (k * step < rec.Length ? rec[(int)(k * step)] : 0) : nt![k] * Math.Max(0, 1 - k / 4096.0);
                    d[k] = (byte)Math.Clamp(128 + v * 120, 1, 255);
                }
                waves.Add((d, 0x40 + shots * 0x10, 4 << 3, true));
                shots++;
            }
            else
            {
                var d = new byte[256];
                for (int k = 0; k < 256; k++)
                {
                    double ph = k / 256.0;
                    double v = i.Wave switch
                    {
                        ComposerWave.Saw => 2 * ph - 1,
                        ComposerWave.Triangle => ph < 0.5 ? 4 * ph - 1 : 3 - 4 * ph,
                        ComposerWave.Sine => Math.Sin(2 * Math.PI * ph),
                        ComposerWave.Noise or ComposerWave.Sample => rnd.NextDouble() * 2 - 1,
                        _ => ph < i.PulseWidth ? 0.8 : -0.8
                    };
                    d[k] = (byte)Math.Clamp(128 + v * 120, 1, 255);
                }
                waves.Add((d, Math.Min(cyclePage++, 0x6F), 0, false));
            }
        }
        var ms = new MemoryStream();
        void W8(int v) => ms.WriteByte((byte)v);
        void W16(int v) { ms.WriteByte((byte)v); ms.WriteByte((byte)(v >> 8)); }
        ms.Write("SQ"u8); W8(2); W8(channels); W8(rowTicks); W16(rows); W8(song.Loop && !song.IsEffect ? 1 : 0); W8(insts.Count);
        int at = 9 + insts.Count * 16 + 432 + rows * channels * 2;
        static int Steps(double ms) => Math.Clamp((int)Math.Round(255.0 / Math.Max(1, ms / (1000.0 / 60))), 1, 255);
        for (int k = 0; k < insts.Count; k++)
        {
            var i = insts[k]; var w = waves[k];
            W8(w.Page); W8(w.Size); W8(w.Shot ? 2 : 0); W8(Math.Clamp((int)(i.Volume * 255), 0, 255));
            W8(Steps(i.AttackMs)); W8(Steps(i.DecayMs)); W8(Steps(i.ReleaseMs)); W8(w.Shot ? 255 : Math.Clamp((int)(i.Sustain * 255), 0, 255));
            W8(w.Shot ? 1 : 0); W16(at); W16(w.Data.Length); W8(0); W8(0); W8(0);
            at += w.Data.Length;
        }
        for (int n = 0; n < 108; n++) W16((int)Math.Clamp(256 * ComposerSong.Frequency(n) * 512 / sr, 1, 65535)); // a 256-byte cycle
        for (int n = 0; n < 108; n++) W16((int)Math.Clamp(shotRate * Math.Pow(2, (n - 48) / 12.0) * 512 / sr, 1, 65535)); // a one-shot recorded at 16744
        for (int r = 0; r < rows; r++)
            for (int c = 0; c < channels; c++)
            {
                var cell = r < song.Channels[c].Cells.Count ? song.Channels[c].Cells[r] : null;
                if (cell is null || cell.Note == ComposerSong.Empty) { W8(0); W8(0); continue; }
                if (cell.Note == ComposerSong.NoteOff || cell.Effect == ComposerEffect.Cut) { W8(0xFF); W8(0); continue; }
                int inst = Math.Clamp(cell.Instrument >= 0 ? cell.Instrument : 0, 0, insts.Count - 1);
                W8(Math.Clamp(cell.Note + insts[inst].Transpose, 0, 107) + 1); W8(inst);
            }
        foreach (var w in waves) ms.Write(w.Data);
        return ms.ToArray();
    }

    // ---------------- PS2 SPU2 ADPCM (VAG) ----------------

    private static readonly double[,] VagFilters = { { 0, 0 }, { 60 / 64.0, 0 }, { 115 / 64.0, -52 / 64.0 }, { 98 / 64.0, -55 / 64.0 }, { 122 / 64.0, -60 / 64.0 } };

    /// <summary>Mono 16-bit (from the stereo render) at the SPU2's rate, as VAG: 48-byte header, 16-byte blocks of 28 samples.</summary>
    public static byte[] Vag(short[] stereo, int rate, string name)
    {
        double step = ComposerSynth.Rate / (double)rate;
        var mono = new List<short>();
        for (double pos = 0; (int)pos * 2 + 1 < stereo.Length; pos += step) { int i = (int)pos * 2; mono.Add((short)((stereo[i] + stereo[i + 1]) / 2)); }
        while (mono.Count % 28 != 0) mono.Add(0);
        var body = new MemoryStream();
        body.Write(new byte[16]); // the SPU2's leading silent block
        double s1 = 0, s2 = 0;
        for (int b = 0; b < mono.Count; b += 28)
        {
            // the best filter and shift for these 28
            int bestF = 0, bestShift = 0; double bestErr = double.MaxValue; byte[]? best = null; double bs1 = 0, bs2 = 0;
            for (int f = 0; f < 5; f++)
            {
                double maxRes = 0, t1 = s1, t2 = s2;
                for (int i = 0; i < 28; i++) { double res = mono[b + i] - (VagFilters[f, 0] * t1 + VagFilters[f, 1] * t2); maxRes = Math.Max(maxRes, Math.Abs(res)); t2 = t1; t1 = mono[b + i]; }
                int shift = 12;
                while (shift > 0 && maxRes > (7 << (12 - shift))) shift--;
                var nib = new byte[28]; double err = 0; t1 = s1; t2 = s2;
                for (int i = 0; i < 28; i++)
                {
                    double pred = VagFilters[f, 0] * t1 + VagFilters[f, 1] * t2;
                    int q = (int)Math.Round((mono[b + i] - pred) / (1 << (12 - shift)));
                    q = Math.Clamp(q, -8, 7);
                    double outv = Math.Clamp(q * (1 << (12 - shift)) + pred, -32768, 32767);
                    err += Math.Abs(outv - mono[b + i]);
                    nib[i] = (byte)(q & 0xF);
                    t2 = t1; t1 = outv;
                }
                if (err < bestErr) { bestErr = err; bestF = f; bestShift = shift; best = nib; bs1 = t1; bs2 = t2; }
            }
            s1 = bs1; s2 = bs2;
            bool last = b + 28 >= mono.Count;
            body.WriteByte((byte)(bestF << 4 | bestShift));
            body.WriteByte((byte)(last ? 1 : 0)); // 1 = the end
            for (int i = 0; i < 28; i += 2) body.WriteByte((byte)(best![i] | best[i + 1] << 4));
        }
        var data = body.ToArray();
        var ms = new MemoryStream();
        void Be32(int v) { ms.WriteByte((byte)(v >> 24)); ms.WriteByte((byte)(v >> 16)); ms.WriteByte((byte)(v >> 8)); ms.WriteByte((byte)v); }
        ms.Write("VAGp"u8);
        Be32(0x20); Be32(0); Be32(data.Length); Be32(rate);
        ms.Write(new byte[12]);
        var n = new byte[16]; Encoding.ASCII.GetBytes(name.Length > 16 ? name[..16] : name).CopyTo(n, 0); ms.Write(n);
        ms.Write(data);
        return ms.ToArray();
    }

    private static void WriteWavAt(string path, short[] stereo, int rate)
    {
        double step = ComposerSynth.Rate / (double)rate;
        var data = new List<short>();
        for (double pos = 0; (int)pos * 2 + 1 < stereo.Length; pos += step) { int i = (int)pos * 2; data.Add(stereo[i]); data.Add(stereo[i + 1]); }
        using var w = new BinaryWriter(File.Create(path));
        int bytes = data.Count * 2;
        w.Write("RIFF"u8); w.Write(36 + bytes); w.Write("WAVE"u8);
        w.Write("fmt "u8); w.Write(16); w.Write((short)1); w.Write((short)2); w.Write(rate); w.Write(rate * 4); w.Write((short)4); w.Write((short)16);
        w.Write("data"u8); w.Write(bytes);
        foreach (short s in data) w.Write(s);
    }
}
