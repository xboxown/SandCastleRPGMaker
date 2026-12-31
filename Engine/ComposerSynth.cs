namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Sound Composer's player (Task E): the song played as the chosen machine plays it - its channel count, its bits (Paula's,
/// the IIgs's and the MEGA65's 8-bit DACs), its panning (Paula's hard left / right with the separation knob), its filters (the
/// Amiga's power-LED filter and A500 filter), its reverb (the SPU2's rooms, the PS3's, the mixing desk's), and the mixing desk's
/// EQ, compressor and limiter on Windows / Linux / Mac. 16-bit stereo, 44100 Hz.
/// </summary>
public static class ComposerSynth
{
    public const int Rate = 44100;

    private sealed class Voice
    {
        public ComposerInstrument? Inst;
        public double Freq, Phase, Env, Vol = 1, Slide, BaseFreq;
        public int Stage; // 0 off, 1 attack, 2 decay, 3 sustain, 4 release
        public uint Noise = 0x7FFFF8;
        public double NoiseOut;
        public float[]? Sample;
        public double SamplePos, SampleStep;
        public int ArpA, ArpB, Tick;
        public double VolSlide;
        public double Lp, Bp; public long Age; // (noise's filter state, samples since the hit - b1150)
    }

    /// <summary>Interleaved left / right.</summary>
    public static short[] Render(ComposerSong song, string? platform = null, double maxSeconds = 300)
    {
        string p = platform ?? song.Platform;
        song = song.Resolved(p); // (noise and drums made concrete - b1150)
        int max = ComposerPlatform.MaxChannels(p);
        int channels = Math.Min(song.Channels.Count, max);
        double rowSeconds = song.SecondsPerRow;
        int rows = Math.Max(1, song.Rows);
        int lengthRows = rows;
        double tail = song.IsEffect ? 0.6 : 1.5;
        int total = (int)Math.Min(maxSeconds * Rate, (lengthRows * rowSeconds + tail) * Rate);
        var left = new float[total];
        var right = new float[total];
        var voices = new Voice[channels];
        for (int i = 0; i < channels; i++) voices[i] = new Voice();
        var samples = new Dictionary<string, float[]?>();
        bool anySolo = song.Channels.Take(channels).Any(c => c.Solo);
        int rowSamples = Math.Max(1, (int)(rowSeconds * Rate));
        int tickSamples = Math.Max(1, rowSamples / 6);
        var reverbL = new float[total];
        var reverbR = new float[total];

        for (int s = 0; s < total; s++)
        {
            int row = s / rowSamples;
            bool rowStart = s % rowSamples == 0 && row < lengthRows;
            bool tick = s % tickSamples == 0;
            for (int c = 0; c < channels; c++)
            {
                var ch = song.Channels[c];
                var v = voices[c];
                if (rowStart && row < ch.Cells.Count) Trigger(song, ch.Cells[row], v, samples, p);
                if (tick) Effects(v);
                if (v.Stage == 0 || v.Inst is null) continue;
                double outv = Oscillate(v, p) * Envelope(v) * v.Vol * v.Inst.Volume;
                if (ch.Mute || anySolo && !ch.Solo) continue;
                outv *= ch.Volume;
                double pan = PanOf(p, song, c, ch.Pan);
                float l = (float)(outv * Math.Sqrt((1 - pan) / 2)), r = (float)(outv * Math.Sqrt((1 + pan) / 2));
                left[s] += l; right[s] += r;
                reverbL[s] += l * (float)ch.ReverbSend; reverbR[s] += r * (float)ch.ReverbSend;
            }
        }

        // the machine's own sound
        switch (p)
        {
            case ComposerPlatform.Amiga68k:
                if (song.Paula.A500Filter) { LowPass(left, 4400); LowPass(right, 4400); }
                if (song.Paula.LedFilter) { LowPass(left, 3300); LowPass(left, 3300); LowPass(right, 3300); LowPass(right, 3300); }
                Crush(left, 8); Crush(right, 8);
                break;
            case ComposerPlatform.Iigs:
                Crush(left, 8); Crush(right, 8);
                if (!song.Iigs.StereoCard) Mono(left, right);
                break;
            case ComposerPlatform.Mega65:
                if (!song.Mega65.Use16Bit) { Crush(left, 8); Crush(right, 8); }
                break;
            case ComposerPlatform.Vampire:
                if (song.Pamela.LedFilter) { LowPass(left, 3300); LowPass(left, 3300); LowPass(right, 3300); LowPass(right, 3300); }
                if (!song.Pamela.Bits16) { Crush(left, 8); Crush(right, 8); }
                break;
            case ComposerPlatform.Ps2:
                Reverb(left, right, reverbL, reverbR, Ps2Room(song.Ps2.Reverb), song.Ps2.ReverbDepth / 100.0);
                break;
            case ComposerPlatform.Ps3:
                Reverb(left, right, reverbL, reverbR, 0.5, song.Ps3.ReverbDepth / 100.0);
                break;
            case ComposerPlatform.MorphOs:
                if (song.MorphOs.Reverb) Reverb(left, right, reverbL, reverbR, 0.5, 0.3);
                break;
            case ComposerPlatform.Windows or ComposerPlatform.Linux or ComposerPlatform.Mac:
                Eq(left, song.Mixer); Eq(right, song.Mixer);
                Reverb(left, right, reverbL, reverbR, song.Mixer.ReverbSize, song.Mixer.ReverbMix);
                Compress(left, right, song.Mixer.CompressorThresholdDb, song.Mixer.CompressorRatio);
                break;
        }
        double master = p switch
        {
            ComposerPlatform.Windows or ComposerPlatform.Linux or ComposerPlatform.Mac => song.Mixer.Master,
            ComposerPlatform.Vampire => song.Pamela.MasterVolume / 128.0,
            ComposerPlatform.MorphOs => song.MorphOs.MasterVolume / 100.0,
            ComposerPlatform.AmigaOs4 => song.AmigaOs4.MasterVolume / 100.0,
            ComposerPlatform.Iigs => song.Iigs.MasterVolume / 15.0,
            ComposerPlatform.Mega65 => song.Mega65.MasterVolume / 255.0,
            ComposerPlatform.Ps2 => song.Ps2.MasterVolume / 100.0,
            ComposerPlatform.Ps3 => song.Ps3.MasterVolume / 100.0,
            _ => 0.9
        };
        var pcm = new short[total * 2];
        double gain = master * 0.5;
        for (int s = 0; s < total; s++)
        {
            pcm[2 * s] = Clip(left[s] * gain);
            pcm[2 * s + 1] = Clip(right[s] * gain);
        }
        return pcm;
    }

    private static short Clip(double x) => (short)Math.Clamp(Math.Tanh(x) * 32767, -32767, 32767);

    private static double PanOf(string p, ComposerSong song, int c, double pan)
    {
        if (p == ComposerPlatform.Amiga68k)
        {
            if (!song.Paula.Stereo) return 0;
            double hard = (c % 4) is 0 or 3 ? -1 : 1; // Paula: 0 and 3 left, 1 and 2 right
            return hard * song.Paula.StereoSeparation / 100.0;
        }
        if (p == ComposerPlatform.Vampire)
        {
            if (!song.Pamela.Stereo) return 0;
            double w = song.Pamela.StereoSeparation / 100.0;
            return (song.Pamela.PaulaVoicesFirst && c < 4 ? ((c % 4) is 0 or 3 ? -1 : 1) : Math.Clamp(pan, -1, 1)) * w;
        }
        return Math.Clamp(pan, -1, 1);
    }

    private static void Trigger(ComposerSong song, ComposerCell cell, Voice v, Dictionary<string, float[]?> samples, string p)
    {
        if (cell.Instrument >= 0 && cell.Instrument < song.Instruments.Count) v.Inst = song.Instruments[cell.Instrument];
        v.Inst ??= song.Instruments.FirstOrDefault();
        if (cell.Volume >= 0) v.Vol = Math.Clamp(cell.Volume, 0, 64) / 64.0;
        v.Slide = 0; v.ArpA = v.ArpB = 0; v.VolSlide = 0;
        switch (cell.Effect)
        {
            case ComposerEffect.Slide: v.Slide = cell.EffectValue; break;
            case ComposerEffect.Arpeggio: v.ArpA = (cell.EffectValue >> 4) & 15; v.ArpB = cell.EffectValue & 15; break;
            case ComposerEffect.VolumeSlide: v.VolSlide = cell.EffectValue / 64.0; break;
            case ComposerEffect.Cut: v.Stage = 4; break;
        }
        if (cell.Note == ComposerSong.NoteOff) { if (v.Stage != 0) v.Stage = 4; return; }
        if (cell.Note < 0 || v.Inst is null) return;
        if (cell.Volume < 0) v.Vol = 1;
        int note = cell.Note + v.Inst.Transpose;
        v.BaseFreq = v.Freq = ComposerSong.Frequency(note) * Math.Pow(2, v.Inst.Detune / 1200.0);
        v.Stage = 1; v.Tick = 0; v.Age = 0; v.Lp = v.Bp = 0;
        if (v.Inst.Wave == ComposerWave.Sample && v.Inst.SamplePath is { Length: > 0 } path)
        {
            if (!samples.TryGetValue(path, out var data)) samples[path] = data = LoadSample(path);
            v.Sample = data;
            v.SamplePos = 0;
            v.SampleStep = v.Freq / ComposerSong.Frequency(48); // the sample's own pitch: C-4
        }
        else v.Sample = null;
    }

    private static void Effects(Voice v)
    {
        v.Tick++;
        if (v.Slide != 0) v.Freq *= Math.Pow(2, v.Slide / 1200.0);
        if (v.ArpA != 0 || v.ArpB != 0)
        {
            int step = v.Tick % 3;
            v.Freq = v.BaseFreq * Math.Pow(2, (step == 1 ? v.ArpA : step == 2 ? v.ArpB : 0) / 12.0);
        }
        if (v.VolSlide != 0) v.Vol = Math.Clamp(v.Vol + v.VolSlide / 6, 0, 1);
    }

    private static double Oscillate(Voice v, string p)
    {
        var inst = v.Inst!;
        double f = v.Freq;
        if (inst.VibratoDepth > 0) f *= Math.Pow(2, inst.VibratoDepth * Math.Sin(2 * Math.PI * inst.VibratoRate * v.Phase / Math.Max(1, v.Freq)) / 1200.0);
        if (v.Sample is { Length: > 0 } smp)
        {
            int i = (int)v.SamplePos;
            if (i >= smp.Length) { v.Stage = 0; return 0; }
            v.SamplePos += v.SampleStep * (f / Math.Max(1, v.Freq));
            return smp[i];
        }
        double prev = v.Phase;
        v.Phase += f / Rate;
        double ph = v.Phase - Math.Floor(v.Phase);
        switch (inst.Wave)
        {
            case ComposerWave.Square: return ph < inst.PulseWidth ? 0.7 : -0.7;
            case ComposerWave.Saw: return 2 * ph - 1;
            case ComposerWave.Triangle: return ph < 0.5 ? 4 * ph - 1 : 3 - 4 * ph;
            case ComposerWave.Sine: return Math.Sin(2 * Math.PI * ph);
            case ComposerWave.Noise:
                if (Math.Floor(v.Phase * 8) != Math.Floor(prev * 8))
                {
                    uint bit = ((v.Noise >> 22) ^ (v.Noise >> 17)) & 1;
                    v.Noise = (v.Noise << 1) | bit;
                    v.NoiseOut = (v.Noise & 0xFF) / 127.5 - 1;
                }
                return NoiseShape(v, inst, v.NoiseOut);
            default: return 0;
        }
    }

    /// <summary>Noise's own controls (b1150): its length (then it fades), its filter (low / high / band pass, cutoff, emphasis) and its
    /// modulation (a wobble of loudness and cutoff).</summary>
    private static double NoiseShape(Voice v, ComposerInstrument inst, double x)
    {
        v.Age++;
        if (inst.NoiseLengthMs > 0 && v.Stage is 1 or 2 or 3 && v.Age > inst.NoiseLengthMs * Rate / 1000) v.Stage = 4;
        double lfo = inst.NoiseModDepth > 0 ? Math.Sin(2 * Math.PI * inst.NoiseModRate * v.Age / Rate) : 0;
        if (inst.Filter != NoiseFilter.None)
        {
            double cut = Math.Clamp(inst.FilterCutoff * (1 + 0.35 * inst.NoiseModDepth * lfo), 0, 1);
            double f = 2 * Math.Sin(Math.PI * Math.Min(0.45, 100 * Math.Pow(180, cut) / Rate));
            double q = 1.9 - 1.75 * Math.Clamp(inst.FilterEmphasis, 0, 1);
            double hp = x - v.Lp - q * v.Bp;
            v.Bp += f * hp; v.Lp += f * v.Bp;
            x = inst.Filter switch { NoiseFilter.LowPass => v.Lp, NoiseFilter.HighPass => hp, _ => v.Bp * 1.6 };
            x = Math.Clamp(x, -1.5, 1.5);
        }
        return x * (1 - 0.5 * inst.NoiseModDepth * (1 + lfo) / 2);
    }

    /// <summary>A table of noise shaped by the instrument's own controls (filter, emphasis, modulation) - the sampled machines' noise
    /// (Apple IIgs, MEGA65 wave tables) sounding as the synth's (b1150).</summary>
    public static double[] NoiseTable(ComposerInstrument inst, int length, int seed = 1)
    {
        var v = new Voice { Inst = inst };
        var rnd = new Random(seed);
        var t = new double[length];
        double peak = 1e-6;
        for (int k = 0; k < length; k++) { t[k] = NoiseShape(v, new ComposerInstrument { Filter = inst.Filter, FilterCutoff = inst.FilterCutoff, FilterEmphasis = inst.FilterEmphasis, NoiseModDepth = inst.NoiseModDepth, NoiseModRate = inst.NoiseModRate }, rnd.NextDouble() * 2 - 1); peak = Math.Max(peak, Math.Abs(t[k])); }
        for (int k = 0; k < length; k++) t[k] /= peak;
        return t;
    }

    private static double Envelope(Voice v)
    {
        var i = v.Inst!;
        double dt = 1000.0 / Rate;
        switch (v.Stage)
        {
            case 1: v.Env += dt / Math.Max(0.5, i.AttackMs); if (v.Env >= 1) { v.Env = 1; v.Stage = 2; } break;
            case 2: v.Env -= dt / Math.Max(0.5, i.DecayMs) * (1 - i.Sustain); if (v.Env <= i.Sustain) { v.Env = i.Sustain; v.Stage = 3; } if (v.Env <= 0.0005) v.Stage = 0; break;
            case 4: v.Env -= dt / Math.Max(0.5, i.ReleaseMs); if (v.Env <= 0) { v.Env = 0; v.Stage = 0; } break;
        }
        return v.Env;
    }

    /// <summary>Reads a recorded sound as mono floats at 44100 Hz (the editor fills it in - NAudio).</summary>
    public static Func<string, float[]?>? SampleLoader { get; set; }
    private static float[]? LoadSample(string path) { try { return SampleLoader?.Invoke(path); } catch { return null; } }

    private static void LowPass(float[] x, double hz)
    {
        double a = 1 - Math.Exp(-2 * Math.PI * hz / Rate), y = 0;
        for (int i = 0; i < x.Length; i++) { y += a * (x[i] - y); x[i] = (float)y; }
    }

    private static void Crush(float[] x, int bits)
    {
        float steps = (1 << (bits - 1)) - 1;
        for (int i = 0; i < x.Length; i++) x[i] = MathF.Round(Math.Clamp(x[i], -1.5f, 1.5f) / 1.5f * steps) / steps * 1.5f;
    }

    private static void Mono(float[] l, float[] r) { for (int i = 0; i < l.Length; i++) l[i] = r[i] = (l[i] + r[i]) / 2; }

    private static double Ps2Room(string name) => name switch { "Off" => 0, "Room" => 0.35, "Studio Small" => 0.25, "Studio Medium" => 0.45, "Studio Large" => 0.6, "Hall" => 0.75, "Space" => 0.9, "Echo" => 0.95, _ => 0.4 };

    /// <summary>A Schroeder reverb (four combs, two all-passes) fed by the channels' sends, mixed in.</summary>
    private static void Reverb(float[] l, float[] r, float[] sendL, float[] sendR, double size, double mix)
    {
        if (mix <= 0 || size <= 0) return;
        int[] combs = { 1557, 1617, 1491, 1422 };
        double fb = 0.7 + 0.28 * Math.Clamp(size, 0, 1);
        float[] outL = Comb(sendL, combs, fb), outR = Comb(sendR, combs.Select(c => c + 23).ToArray(), fb);
        AllPass(outL, 556); AllPass(outL, 441); AllPass(outR, 579); AllPass(outR, 464);
        for (int i = 0; i < l.Length; i++) { l[i] += (float)(outL[i] * mix * 2); r[i] += (float)(outR[i] * mix * 2); }
    }
    private static float[] Comb(float[] x, int[] lens, double fb)
    {
        var y = new float[x.Length];
        foreach (int len in lens)
        {
            var buf = new float[len];
            int k = 0;
            for (int i = 0; i < x.Length; i++) { float o = buf[k]; buf[k] = (float)(x[i] + o * fb); y[i] += o / lens.Length; k = (k + 1) % len; }
        }
        return y;
    }
    private static void AllPass(float[] x, int len)
    {
        var buf = new float[len];
        int k = 0;
        for (int i = 0; i < x.Length; i++) { float b = buf[k]; float o = -x[i] + b; buf[k] = x[i] + b * 0.5f; x[i] = o; k = (k + 1) % len; }
    }

    /// <summary>The mixing desk's three bands: low below 250 Hz, high above 4 kHz, the rest mid.</summary>
    private static void Eq(float[] x, MixerSettings m)
    {
        if (m.EqLowDb == 0 && m.EqMidDb == 0 && m.EqHighDb == 0) return;
        double gl = Math.Pow(10, m.EqLowDb / 20), gm = Math.Pow(10, m.EqMidDb / 20), gh = Math.Pow(10, m.EqHighDb / 20);
        double al = 1 - Math.Exp(-2 * Math.PI * 250 / Rate), ah = 1 - Math.Exp(-2 * Math.PI * 4000 / Rate), lo = 0, lo2 = 0;
        for (int i = 0; i < x.Length; i++)
        {
            lo += al * (x[i] - lo);
            lo2 += ah * (x[i] - lo2);
            double low = lo, high = x[i] - lo2, mid = x[i] - low - high;
            x[i] = (float)(low * gl + mid * gm + high * gh);
        }
    }

    private static void Compress(float[] l, float[] r, double thresholdDb, double ratio)
    {
        double th = Math.Pow(10, thresholdDb / 20) * 1.4, env = 0, att = 1 - Math.Exp(-1.0 / (0.005 * Rate)), rel = 1 - Math.Exp(-1.0 / (0.12 * Rate));
        for (int i = 0; i < l.Length; i++)
        {
            double lvl = Math.Max(Math.Abs(l[i]), Math.Abs(r[i]));
            env += (lvl > env ? att : rel) * (lvl - env);
            if (env > th)
            {
                double g = Math.Pow(env / th, 1 / Math.Max(1, ratio) - 1);
                l[i] = (float)(l[i] * g); r[i] = (float)(r[i] * g);
            }
        }
    }

    /// <summary>8-bit unsigned mono at a lower rate - the Apple IIgs's and the MEGA65's sound files (their builds take these).</summary>
    public static void WriteWav8Mono(string path, short[] stereo, int rate)
    {
        double step = Rate / (double)rate;
        var data = new List<byte>();
        for (double pos = 0; (int)pos * 2 + 1 < stereo.Length; pos += step)
        {
            int i = (int)pos * 2;
            int m = (stereo[i] + stereo[i + 1]) / 2;
            data.Add((byte)Math.Clamp(128 + m / 256, 1, 255)); // (0 ends a sound on the IIgs's chip)
        }
        using var w = new BinaryWriter(File.Create(path));
        w.Write("RIFF"u8); w.Write(36 + data.Count); w.Write("WAVE"u8);
        w.Write("fmt "u8); w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate); w.Write((short)1); w.Write((short)8);
        w.Write("data"u8); w.Write(data.Count);
        w.Write(data.ToArray());
    }

    public static void WriteWav(string path, short[] stereo)
    {
        using var w = new BinaryWriter(File.Create(path));
        int bytes = stereo.Length * 2;
        w.Write("RIFF"u8); w.Write(36 + bytes); w.Write("WAVE"u8);
        w.Write("fmt "u8); w.Write(16); w.Write((short)1); w.Write((short)2); w.Write(Rate); w.Write(Rate * 4); w.Write((short)4); w.Write((short)16);
        w.Write("data"u8); w.Write(bytes);
        foreach (short s in stereo) w.Write(s);
    }
}
