using System.Text;
using System.Text.Json;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// A SID song or sound effect made in the SID Composer (Ultima 5 Commodore 64 mode; the user, 2026-12-09): three voices of rows
/// (a tracker), the instruments (the SID's waveforms, ring, sync, envelope, pulse width, filter) and the filter's cutoff,
/// resonance, mode and volume. Kept in the project with its Sound Editor entry (ResourceEntry.SidSong, as JSON); compiled to the
/// C64 player's bytes (Player/c64/sid.s) and played the same way in the editor (SidPlayer, SidSynth).
/// </summary>
public class SidSong
{
    public string Name { get; set; } = "New SID song";
    /// <summary>A sound effect (plays on voice 3 over the music, once) rather than music (loops).</summary>
    public bool IsEffect { get; set; }
    /// <summary>Frames (1/50 s, PAL) a row lasts - the speed.</summary>
    public int FramesPerRow { get; set; } = 6;
    public bool Loop { get; set; } = true;
    public int Rows { get; set; } = 64;
    public List<SidInstrument> Instruments { get; set; } = new() { SidInstrument.Lead(), SidInstrument.Bass(), SidInstrument.Drum() };
    /// <summary>The filter: cutoff 0-2047, resonance 0-15, its modes (low, band, high pass), the volume 0-15.</summary>
    public int Cutoff { get; set; } = 1024;
    public int Resonance { get; set; } = 4;
    public bool LowPass { get; set; } = true;
    public bool BandPass { get; set; }
    public bool HighPass { get; set; }
    public int Volume { get; set; } = 15;
    /// <summary>The three voices' rows.</summary>
    public List<List<SidCell>> Voices { get; set; } = new() { new(), new(), new() };
    /// <summary>What the composer said making it (the words asked, its answer) - shown in the window.</summary>
    public string Notes { get; set; } = "";

    public SidCell Cell(int voice, int row)
    {
        var v = Voices[voice];
        while (v.Count <= row) v.Add(new SidCell());
        return v[row];
    }

    public string ToJson() => JsonSerializer.Serialize(this);
    public static SidSong? FromJson(string json) { try { return JsonSerializer.Deserialize<SidSong>(json); } catch { return null; } }

    public const int NoteOff = -2, Empty = -1;
    public static readonly string[] NoteNames = { "C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-" };
    public static string NoteName(int n) => n == Empty ? "---" : n == NoteOff ? "===" : NoteNames[n % 12] + (n / 12);

    /// <summary>The SID's frequency register for note n (0 = C-0 ... 95 = B-7), PAL (985248 Hz).</summary>
    public static int Frequency(int n)
    {
        double hz = 440.0 * Math.Pow(2, (n - 57) / 12.0);
        return (int)Math.Clamp(Math.Round(hz * 16777216.0 / 985248.0), 0, 65535);
    }

    // ---------------- the C64 player's bytes ----------------
    // A song block (position-free): 0 instruments n, 1 cutoff high (bits 3-10), 2 cutoff low (0-2), 3 resonance * 16, 4 mode * 16 +
    // volume (mode: 1 low, 2 band, 4 high pass), 5 flags (1 an effect, 2 loops), 6-11 the three streams' offsets (words, from the
    // block's start), 12 the instruments (6 bytes: control - waveform bits 4-7, ring 4, sync 2; attack * 16 + decay; sustain * 16 +
    // release; pulse width low; high; 1 filtered), then the streams. A stream: $00-$5F a note (the duration and instrument as set),
    // $60 d - the duration (frames), $61 i - the instrument, $62 a rest (the gate off) for the duration, $63 s - a slide (the
    // frequency + s * 16 a frame, s signed) till the next note, $64 - back to the start, $65 - the end, $66 c - the cutoff's high byte, $67 - wait (the note sounding goes on) for the duration, $68 n - a legato note (its pitch only, the gate as it is) for the duration. A slide is set before its note.
    public const byte OpNote = 0x5F, OpDur = 0x60, OpInstr = 0x61, OpRest = 0x62, OpSlide = 0x63, OpLoop = 0x64, OpEnd = 0x65, OpCutoff = 0x66, OpWait = 0x67, OpLegato = 0x68;

    public byte[] Compile()
    {
        var head = new List<byte>();
        var instr = Instruments.Take(16).ToList();
        if (instr.Count == 0) instr.Add(SidInstrument.Lead());
        head.Add((byte)instr.Count);
        int cutoff = Math.Clamp(Cutoff, 0, 2047);
        head.Add((byte)(cutoff >> 3)); head.Add((byte)(cutoff & 7));
        head.Add((byte)(Math.Clamp(Resonance, 0, 15) << 4));
        head.Add((byte)(((LowPass ? 1 : 0) | (BandPass ? 2 : 0) | (HighPass ? 4 : 0)) << 4 | Math.Clamp(Volume, 0, 15)));
        head.Add((byte)((IsEffect ? 1 : 0) | (Loop && !IsEffect ? 2 : 0)));
        int offsetsAt = head.Count; head.AddRange(new byte[6]);
        foreach (var i in instr) head.AddRange(i.Bytes());
        var all = new List<byte>(head);
        for (int v = 0; v < 3; v++)
        {
            int at = all.Count;
            all[offsetsAt + v * 2] = (byte)at; all[offsetsAt + v * 2 + 1] = (byte)(at >> 8);
            all.AddRange(CompileVoice(v, instr.Count));
        }
        return all.ToArray();
    }

    private List<byte> CompileVoice(int v, int instruments)
    {
        var o = new List<byte>();
        var rows = Voices[v];
        int frames = Math.Clamp(FramesPerRow, 1, 64), rowsCount = Math.Max(1, Rows);
        SidCell At(int r) => r < rows.Count ? rows[r] : new SidCell();
        bool Has(SidCell c) => c.Note != Empty || c.Instrument >= 0 || c.Cutoff >= 0 || c.Slide != 0;
        if (!Enumerable.Range(0, rowsCount).Any(r => Has(At(r)))) { o.Add(OpEnd); return o; }
        int curDur = -1, curInstr = -1, curSlide = 0;
        void Dur(int d) { if (d != curDur) { o.Add(OpDur); o.Add((byte)d); curDur = d; } }
        int r0 = 0;
        while (r0 < rowsCount)
        {
            var cell = At(r0);
            int r1 = r0 + 1;
            while (r1 < rowsCount && !Has(At(r1))) r1++;
            int dur = (r1 - r0) * frames;
            int first = Math.Min(255, dur);
            Dur(first);
            if (cell.Cutoff >= 0) { o.Add(OpCutoff); o.Add((byte)Math.Clamp(cell.Cutoff >> 3, 0, 255)); }
            if (cell.Instrument >= 0 && cell.Instrument < instruments && cell.Instrument != curInstr) { o.Add(OpInstr); o.Add((byte)cell.Instrument); curInstr = cell.Instrument; }
            bool sounding;
            if (cell.Note >= 0 && cell.Note <= 95)
            {
                if (curInstr < 0) { o.Add(OpInstr); o.Add(0); curInstr = 0; }
                int slide = Math.Clamp(cell.Slide, -128, 127);
                if (slide != curSlide) { o.Add(OpSlide); o.Add((byte)(sbyte)slide); curSlide = slide; } // (a slide stays till it is set again)
                if (cell.Legato) { o.Add(OpLegato); o.Add((byte)cell.Note); } else o.Add((byte)cell.Note);
                sounding = true;
            }
            else if (cell.Note == NoteOff || r0 == 0) { o.Add(OpRest); sounding = false; }
            else
            {
                int slide = Math.Clamp(cell.Slide, -128, 127);
                if (cell.Slide != 0 && slide != curSlide) { o.Add(OpSlide); o.Add((byte)(sbyte)slide); curSlide = slide; }
                o.Add(OpWait); sounding = true; // (the note before goes on)
            }
            for (dur -= first; dur > 0; dur -= Math.Min(255, dur)) { Dur(Math.Min(255, dur)); o.Add(sounding ? OpWait : OpRest); }
            r0 = r1;
        }
        o.Add(Loop && !IsEffect ? OpLoop : OpEnd);
        return o;
    }

    /// <summary>The song's length in seconds (once through).</summary>
    public double Seconds => Rows * Math.Clamp(FramesPerRow, 1, 64) / 50.0;
}

/// <summary>A tracker cell: a note (0-95; -1 empty, -2 off), the instrument (-1 as before), a slide (frequency / 16 a frame), a
/// cutoff (0-2047; -1 none).</summary>
public class SidCell
{
    public int Note { get; set; } = SidSong.Empty;
    public int Instrument { get; set; } = -1;
    public int Slide { get; set; }
    public int Cutoff { get; set; } = -1;
    /// <summary>Legato: only the pitch changes (no new attack) - fast arpeggios, slurs (imported .SID tunes use it).</summary>
    public bool Legato { get; set; }
}

/// <summary>A SID instrument: its waveforms (triangle, sawtooth, pulse, noise), ring and sync, the envelope (0-15 each), the pulse
/// width (0-4095), filtered or not.</summary>
public class SidInstrument
{
    public string Name { get; set; } = "Instrument";
    public bool Triangle { get; set; }
    public bool Saw { get; set; }
    public bool Pulse { get; set; } = true;
    public bool Noise { get; set; }
    public bool Ring { get; set; }
    public bool Sync { get; set; }
    public int Attack { get; set; } = 0;
    public int Decay { get; set; } = 9;
    public int Sustain { get; set; } = 8;
    public int Release { get; set; } = 6;
    public int PulseWidth { get; set; } = 2048;
    public bool Filter { get; set; }

    public byte Control => (byte)((Triangle ? 0x10 : 0) | (Saw ? 0x20 : 0) | (Pulse ? 0x40 : 0) | (Noise ? 0x80 : 0) | (Ring ? 0x04 : 0) | (Sync ? 0x02 : 0));
    public byte[] Bytes()
    {
        int pw = Math.Clamp(PulseWidth, 0, 4095);
        return new[] { Control, (byte)(Math.Clamp(Attack, 0, 15) << 4 | Math.Clamp(Decay, 0, 15)), (byte)(Math.Clamp(Sustain, 0, 15) << 4 | Math.Clamp(Release, 0, 15)),
            (byte)pw, (byte)(pw >> 8), (byte)(Filter ? 1 : 0) };
    }

    public static SidInstrument Lead() => new() { Name = "Lead", Pulse = true, PulseWidth = 1024, Attack = 0, Decay = 9, Sustain = 10, Release = 6 };
    public static SidInstrument Bass() => new() { Name = "Bass", Pulse = false, Saw = true, Attack = 0, Decay = 8, Sustain = 6, Release = 4, Filter = true };
    public static SidInstrument Drum() => new() { Name = "Drum", Pulse = false, Noise = true, Attack = 0, Decay = 6, Sustain = 0, Release = 4 };
    public static SidInstrument Pad() => new() { Name = "Pad", Pulse = false, Triangle = true, Attack = 6, Decay = 8, Sustain = 12, Release = 9 };
    public static SidInstrument Bell() => new() { Name = "Bell", Pulse = false, Triangle = true, Ring = true, Attack = 0, Decay = 10, Sustain = 0, Release = 10 };
    public SidInstrument Clone() => (SidInstrument)MemberwiseClone();
}
