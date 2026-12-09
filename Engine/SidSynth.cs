namespace SandcastleRpgMaker.Engine;

/// <summary>
/// A SID (MOS 6581) for the editor's ears: three voices of 24-bit oscillators (triangle, sawtooth, pulse, noise - mixed by AND as
/// the chip does), ring modulation and hard sync, the ADSR envelope (the chip's own rate table), the state-variable filter (low,
/// band, high pass), the volume - written through its 25 registers ($D400-$D418) as the C64 player writes them. Not cycle-exact
/// (reSID is); close enough to hear and judge a song before it goes to the C64.
/// </summary>
public sealed class SidSynth
{
    public const double Clock = 985248.0; // PAL
    private readonly int _rate;
    public readonly byte[] Regs = new byte[25];
    private readonly uint[] _acc = new uint[3];
    private readonly uint[] _noise = { 0x7FFFF8, 0x7FFFF8, 0x7FFFF8 };
    private readonly double[] _env = new double[3];
    private readonly int[] _stage = new int[3]; // 0 attack, 1 decay/sustain, 2 release
    private readonly bool[] _gate = new bool[3];
    private double _low, _band, _dcIn, _dcOut, _f, _q;
    private int _filterKey = -1;
    private static readonly double[] AttackMs = { 2, 8, 16, 24, 38, 56, 68, 80, 100, 250, 500, 800, 1000, 3000, 5000, 8000 };

    public SidSynth(int sampleRate = 44100) { _rate = sampleRate; }

    /// <summary>One output sample (-1 .. 1).</summary>
    public double Sample()
    {
        double step = Clock / _rate;
        double filtered = 0, direct = 0;
        uint[] before = (uint[])_acc.Clone();
        for (int v = 0; v < 3; v++)
        {
            int b = v * 7;
            uint freq = (uint)(Regs[b] | Regs[b + 1] << 8);
            int pw = (Regs[b + 2] | (Regs[b + 3] & 15) << 8);
            byte ctrl = Regs[b + 4];
            bool gate = (ctrl & 1) != 0;
            if (gate && !_gate[v]) _stage[v] = 0;
            if (!gate && _gate[v]) _stage[v] = 2;
            _gate[v] = gate;
            uint old = _acc[v];
            _acc[v] = (uint)((_acc[v] + freq * step) % 16777216.0);
            if (((old ^ _acc[v]) & 0x080000) != 0 && (_acc[v] & 0x080000) != 0) // noise clocked by bit 19 rising
            {
                uint n = _noise[v];
                uint bit = ((n >> 22) ^ (n >> 17)) & 1;
                _noise[v] = ((n << 1) | bit) & 0x7FFFFF;
            }
            int prev = (v + 2) % 3;
            // the envelope
            int ad = Regs[b + 5], sr = Regs[b + 6];
            double attack = AttackMs[ad >> 4], decay = AttackMs[ad & 15] * 3, sustain = (sr >> 4) / 15.0, release = AttackMs[sr & 15] * 3;
            double perSample = 1000.0 / _rate;
            switch (_stage[v])
            {
                case 0: _env[v] += perSample / attack; if (_env[v] >= 1) { _env[v] = 1; _stage[v] = 1; } break;
                case 1: if (_env[v] > sustain) _env[v] = Math.Max(sustain, _env[v] - perSample / decay * Math.Max(0.15, _env[v])); break;
                default: _env[v] = Math.Max(0, _env[v] - perSample / release * Math.Max(0.15, _env[v])); break;
            }
            // the waveform (12 bits)
            uint acc = _acc[v];
            int wave = 0xFFF; bool any = false;
            if ((ctrl & 0x10) != 0)
            {
                uint msb = acc & 0x800000;
                if ((ctrl & 4) != 0) msb ^= _acc[prev] & 0x800000; // ring modulation
                int tri = (int)((msb != 0 ? ~acc : acc) >> 11) & 0xFFF;
                wave &= tri; any = true;
            }
            if ((ctrl & 0x20) != 0) { wave &= (int)(acc >> 12); any = true; }
            if ((ctrl & 0x40) != 0) { wave &= (acc >> 12) >= (uint)pw ? 0xFFF : 0; any = true; }
            if ((ctrl & 0x80) != 0)
            {
                uint n = _noise[v];
                int nz = (int)(((n >> 20) & 1) << 11 | ((n >> 18) & 1) << 10 | ((n >> 14) & 1) << 9 | ((n >> 11) & 1) << 8 | ((n >> 9) & 1) << 7 | ((n >> 5) & 1) << 6 | ((n >> 2) & 1) << 5 | (n & 1) << 4);
                wave &= nz; any = true;
            }
            if (!any) wave = 0x800;
            double outV = (wave - 0x800) / 2048.0 * _env[v];
            if (v == 2 && (Regs[24] & 0x80) != 0) outV = 0; // voice 3 off
            if ((Regs[23] & (1 << v)) != 0) filtered += outV; else direct += outV;
        }
        for (int v = 0; v < 3; v++) // hard sync: the voice before wrapped round
        {
            int prev = (v + 2) % 3;
            if ((Regs[v * 7 + 4] & 2) != 0 && _acc[prev] < before[prev]) _acc[v] = 0;
        }
        // the filter (Chamberlin state variable) - its coefficients worked out again only when its registers change
        int key = Regs[21] | Regs[22] << 8 | (Regs[23] & 0xF0) << 16;
        if (key != _filterKey)
        {
            _filterKey = key;
            int cutoff = (Regs[21] & 7) | Regs[22] << 3;
            double fc = 30 + cutoff / 2047.0 * 11000;
            _f = 2 * Math.Sin(Math.PI * Math.Min(fc, _rate / 6.0) / _rate);
            _q = 1.0 / (0.707 + (Regs[23] >> 4) / 15.0 * 1.6);
        }
        double f = _f, q = _q;
        double high = filtered - _low - q * _band;
        _band += f * high;
        _low += f * _band;
        int mode = Regs[24] >> 4;
        double fout = ((mode & 1) != 0 ? _low : 0) + ((mode & 2) != 0 ? _band : 0) + ((mode & 4) != 0 ? high : 0);
        double mix = (direct + fout) * 0.3 * ((Regs[24] & 15) / 15.0); // (three full voices just under full scale)
        double outDc = mix - _dcIn + 0.995 * _dcOut; _dcIn = mix; _dcOut = outDc; // (the steady offset taken out, as an amplifier does)
        return Math.Clamp(outDc, -1, 1);
    }
}

/// <summary>
/// The C64 player (Player/c64/sid.s) in C#: a compiled song (SidSong.Compile) stepped a frame at a time (50 a second), writing the
/// SID's registers exactly as the 6502 does - so what the editor plays is what the C64 plays.
/// </summary>
public sealed class SidPlayer
{
    private readonly byte[] _d;
    private readonly SidSynth _sid;
    private readonly int[] _pos = new int[3], _base = new int[3], _dur = new int[3], _curDur = new int[3], _instr = new int[3], _slide = new int[3], _freq = new int[3];
    private readonly bool[] _active = new bool[3], _gatePending = new bool[3];
    private readonly byte[] _ctrl = new byte[3];
    private readonly int _firstVoice;
    public bool Finished => !_active.Any(a => a);

    /// <param name="onVoice3">An effect: its first voice plays on the SID's voice 3 only (the C64's effects).</param>
    public SidPlayer(byte[] compiled, SidSynth sid, bool onVoice3 = false)
    {
        _d = compiled;
        _sid = sid;
        int cutoff = _d[1] << 3 | (_d[2] & 7);
        sid.Regs[21] = (byte)(cutoff & 7); sid.Regs[22] = (byte)(cutoff >> 3);
        sid.Regs[23] = _d[3];
        sid.Regs[24] = _d[4];
        _firstVoice = onVoice3 ? 2 : 0;
        for (int v = 0; v < 3; v++)
        {
            int src = onVoice3 ? 0 : v;
            _pos[v] = _base[v] = _d[6 + src * 2] | _d[7 + src * 2] << 8;
            _active[v] = !onVoice3 || v == 2;
            _dur[v] = 1; _curDur[v] = 1;
        }
    }

    private int Next(int v) => _pos[v] < _d.Length ? _d[_pos[v]++] : SidSong.OpEnd;

    /// <summary>One frame (1/50 s).</summary>
    public void Frame()
    {
        int n = _d[0];
        for (int v = 0; v < 3; v++)
        {
            if (!_active[v]) continue;
            int r = v * 7;
            if (_gatePending[v]) { _ctrl[v] |= 1; _gatePending[v] = false; }
            if (_slide[v] != 0) _freq[v] = (_freq[v] + _slide[v] * 16) & 0xFFFF;
            if (--_dur[v] <= 0)
            {
                int guard = 0;
                while (guard++ < 64)
                {
                    int b = Next(v);
                    if (b <= SidSong.OpNote)
                    {
                        _freq[v] = SidSong.Frequency(b);
                        int ia = 12 + Math.Min(_instr[v], Math.Max(0, n - 1)) * 6;
                        _ctrl[v] = (byte)(_d[ia] & 0xFE);
                        _gatePending[v] = true;
                        _sid.Regs[r + 5] = _d[ia + 1]; _sid.Regs[r + 6] = _d[ia + 2];
                        _sid.Regs[r + 2] = _d[ia + 3]; _sid.Regs[r + 3] = _d[ia + 4];
                        _sid.Regs[23] = (byte)((_sid.Regs[23] & ~(1 << v)) | ((_d[ia + 5] & 1) << v));
                        _dur[v] = _curDur[v];
                        break;
                    }
                    if (b == SidSong.OpDur) { _curDur[v] = Math.Max(1, Next(v)); continue; }
                    if (b == SidSong.OpInstr) { _instr[v] = Next(v); continue; }
                    if (b == SidSong.OpRest) { _ctrl[v] &= 0xFE; _dur[v] = _curDur[v]; break; }
                    if (b == SidSong.OpSlide) { _slide[v] = (sbyte)Next(v); continue; }
                    if (b == SidSong.OpLoop) { _pos[v] = _base[v]; continue; }
                    if (b == SidSong.OpCutoff) { _sid.Regs[22] = (byte)Next(v); continue; }
                    if (b == SidSong.OpWait) { _dur[v] = _curDur[v]; break; }
                    if (b == SidSong.OpLegato) { _freq[v] = SidSong.Frequency(Math.Min(95, Next(v))); _dur[v] = _curDur[v]; break; }
                    _active[v] = false; _ctrl[v] &= 0xFE; break; // OpEnd (or anything unknown)
                }
            }
            _sid.Regs[r] = (byte)_freq[v]; _sid.Regs[r + 1] = (byte)(_freq[v] >> 8);
            _sid.Regs[r + 4] = _ctrl[v];
        }
    }

    /// <summary>The song as 16-bit mono PCM (44.1 kHz): once through (a looping song: its length), an effect till it ends;
    /// the tail of the release after it.</summary>
    public static short[] Render(SidSong song, double maxSeconds = 600, int rate = 44100)
    {
        var sid = new SidSynth(rate);
        var player = new SidPlayer(song.Compile(), sid, song.IsEffect);
        int frames = (int)Math.Min(maxSeconds * 50, song.IsEffect ? maxSeconds * 50 : song.Rows * Math.Clamp(song.FramesPerRow, 1, 64));
        var o = new List<short>();
        int perFrame = rate / 50;
        int tail = 0;
        for (int f = 0; f < frames + 50; f++)
        {
            if (f < frames && !(song.IsEffect && player.Finished)) player.Frame();
            else { for (int v = 0; v < 3; v++) sid.Regs[v * 7 + 4] &= 0xFE; if (++tail > 50) break; }
            for (int s = 0; s < perFrame; s++) o.Add((short)(sid.Sample() * 30000));
        }
        return o.ToArray();
    }

    /// <summary>A WAV file of the song (the Sound Editor plays it on Windows).</summary>
    public static void WriteWav(string path, short[] pcm, int rate = 44100)
    {
        using var w = new BinaryWriter(File.Create(path));
        w.Write("RIFF"u8.ToArray()); w.Write(36 + pcm.Length * 2); w.Write("WAVE"u8.ToArray());
        w.Write("fmt "u8.ToArray()); w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate * 2); w.Write((short)2); w.Write((short)16);
        w.Write("data"u8.ToArray()); w.Write(pcm.Length * 2);
        foreach (short s in pcm) w.Write(s);
    }
}
