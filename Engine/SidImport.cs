namespace SandcastleRpgMaker.Engine;

/// <summary>
/// .SID import (PSID / RSID, HVSC's format; the user, 2026-12-09: "Import SID"). A .SID file is a 6502 program that only runs at its
/// own address, so it can't share the C64 game's memory as it is: its player is run here instead - in a 6502 of our own, frame by
/// frame, its init then its play routine (or the interrupt it sets up) - and what it writes to the SID becomes a song of the SID
/// Composer: each voice's notes (its gate and pitch: a new attack, or legato when only the pitch moves), its instruments (the
/// waveform, ring, sync, envelope and pulse width at each attack), the filter (cutoff moves, resonance, mode, volume). Close to the
/// tune; a tune's finest per-frame tricks (pulse sweeps, vibrato) are smoothed away. Then it is edited and packed like any other.
/// </summary>
public static class SidImport
{
    public sealed record Info(string Name, string Author, string Released, int Songs, int StartSong, int Load, int Init, int Play, bool Rsid);

    public static Info ReadInfo(byte[] file)
    {
        if (file.Length < 0x76 || !(file[0] == 'P' || file[0] == 'R') || file[1] != 'S' || file[2] != 'I' || file[3] != 'D') throw new InvalidDataException("Not a .SID file (no PSID / RSID header).");
        int W(int at) => file[at] << 8 | file[at + 1];
        int dataOffset = W(6), load = W(8);
        if (load == 0) load = file[dataOffset] | file[dataOffset + 1] << 8;
        string S(int at) => System.Text.Encoding.Latin1.GetString(file, at, 32).TrimEnd('\0', ' ');
        return new Info(S(0x16), S(0x36), S(0x56), Math.Max(1, W(0x0E)), Math.Max(1, W(0x10)), load, W(0x0A), W(0x0C), file[0] == 'R');
    }

    /// <summary>The tune (song number 1 up) run for so many seconds and made a SidSong.</summary>
    public static SidSong Import(byte[] file, int songNumber, double seconds)
    {
        var info = ReadInfo(file);
        int dataOffset = file[6] << 8 | file[7];
        int load = file[8] << 8 | file[9];
        int from = dataOffset;
        if (load == 0) { load = file[from] | file[from + 1] << 8; from += 2; }
        var cpu = new Cpu6502();
        Array.Copy(file, from, cpu.Mem, load, Math.Min(file.Length - from, 65536 - load));
        cpu.Mem[0x01] = 0x37;
        int init = info.Init == 0 ? load : info.Init;
        cpu.Call(init, (byte)(songNumber - 1), 2_000_000);
        int play = info.Play;
        if (play == 0) play = cpu.Mem[0x0314] | cpu.Mem[0x0315] << 8; // an RSID / play 0: the interrupt it set up
        if (play == 0 || play == 0xEA31) play = cpu.Mem[0xFFFE] | cpu.Mem[0xFFFF] << 8;
        int frames = (int)Math.Clamp(seconds * 50, 50, 50 * 600);
        var regs = new List<byte[]>();
        var restarts = new List<bool[]>();
        for (int f = 0; f < frames; f++)
        {
            Array.Clear(cpu.GateOff);
            cpu.Call(play, 0, 40_000);
            regs.Add((byte[])cpu.Sid.Clone());
            restarts.Add((bool[])cpu.GateOff.Clone());
        }
        var song = FromRegisters(regs, info.Name.Length > 0 ? info.Name : "Imported tune", restarts);
        song.Notes = $"Imported from a .SID file: \"{info.Name}\" by {info.Author} ({info.Released}), song {songNumber} of {info.Songs}, {seconds:0} seconds - " +
            $"its player run frame by frame and made into notes and instruments. Edit it like any song.";
        return song;
    }

    /// <summary>The SID's registers a frame at a time made into a song (rows on the tune's own beat).</summary>
    public static SidSong FromRegisters(List<byte[]> frames, string name, List<bool[]>? restarts = null)
    {
        // the events: per voice, (frame, note or off, legato, its instrument's bytes)
        var events = new List<(int Frame, int Voice, int Note, bool Legato, SidInstrument? Ins, bool Filtered)>[3];
        for (int v = 0; v < 3; v++)
        {
            events[v] = new();
            bool gate = false; int note = -1;
            for (int f = 0; f < frames.Count; f++)
            {
                var r = frames[f]; int b = v * 7;
                bool g = (r[b + 4] & 1) != 0;
                int freq = r[b] | r[b + 1] << 8;
                int n = NoteOf(freq);
                bool filtered = (r[23] & (1 << v)) != 0;
                if (g && gate && restarts is not null && restarts[f][v]) gate = false; // (off and on again within the frame: a new note)
                if (g && (!gate || (n != note && n >= 0)))
                {
                    var ins = new SidInstrument
                    {
                        Triangle = (r[b + 4] & 0x10) != 0, Saw = (r[b + 4] & 0x20) != 0, Pulse = (r[b + 4] & 0x40) != 0, Noise = (r[b + 4] & 0x80) != 0,
                        Ring = (r[b + 4] & 4) != 0, Sync = (r[b + 4] & 2) != 0, Attack = r[b + 5] >> 4, Decay = r[b + 5] & 15, Sustain = r[b + 6] >> 4, Release = r[b + 6] & 15,
                        PulseWidth = r[b + 2] | (r[b + 3] & 15) << 8, Filter = filtered
                    };
                    events[v].Add((f, v, Math.Max(0, n), gate, ins, filtered));
                    note = n;
                }
                else if (!g && gate) { events[v].Add((f, v, SidSong.NoteOff, false, null, false)); note = -1; }
                gate = g;
            }
        }
        // the beat: the most common step between events (1 - 12 frames a row)
        var gaps = events.SelectMany(e => e.Zip(e.Skip(1), (a, b) => b.Frame - a.Frame)).Where(g => g > 0 && g <= 48).ToList();
        int fpr = 1;
        if (gaps.Count > 0)
        {
            int best = 1, bestScore = -1;
            for (int c = 1; c <= 12; c++)
            {
                int score = gaps.Count(g => g % c == 0) * (c <= 2 ? 1 : 2);
                if (score > bestScore || (score == bestScore && c > best)) { best = c; bestScore = score; }
            }
            fpr = best;
        }
        var song = new SidSong { Name = name, FramesPerRow = fpr, Loop = true, Rows = Math.Max(1, (frames.Count + fpr - 1) / fpr), Instruments = new() };
        for (int v = 0; v < 3; v++) song.Voices[v] = new List<SidCell>();
        // the instruments: the same bytes once (16 at most; more: the nearest)
        int InstrumentOf(SidInstrument ins)
        {
            var bytes = ins.Bytes();
            for (int i = 0; i < song.Instruments.Count; i++) if (song.Instruments[i].Bytes().AsSpan().SequenceEqual(bytes)) return i;
            if (song.Instruments.Count < 16) { ins.Name = "Imported " + (song.Instruments.Count + 1); song.Instruments.Add(ins); return song.Instruments.Count - 1; }
            return Enumerable.Range(0, 16).OrderBy(i => song.Instruments[i].Bytes().Zip(bytes, (a, b) => Math.Abs(a - b)).Sum()).First();
        }
        for (int v = 0; v < 3; v++)
            foreach (var e in events[v])
            {
                int row = (int)Math.Round(e.Frame / (double)fpr);
                if (row >= song.Rows) continue;
                var c = song.Cell(v, row);
                if (e.Note == SidSong.NoteOff) { if (c.Note == SidSong.Empty) c.Note = SidSong.NoteOff; continue; }
                c.Note = Math.Clamp(e.Note, 0, 95);
                c.Legato = e.Legato;
                if (!e.Legato && e.Ins is not null) c.Instrument = InstrumentOf(e.Ins);
            }
        if (song.Instruments.Count == 0) song.Instruments.Add(SidInstrument.Lead());
        // the filter: as it is most of the time; its cutoff's moves (in steps of 64) on voice 1's rows
        var first = frames.Count > 0 ? frames[Math.Min(frames.Count - 1, 25)] : new byte[25];
        song.Cutoff = (first[21] & 7) | first[22] << 3;
        song.Resonance = first[23] >> 4;
        song.LowPass = (first[24] & 0x10) != 0; song.BandPass = (first[24] & 0x20) != 0; song.HighPass = (first[24] & 0x40) != 0;
        song.Volume = Math.Max(1, first[24] & 15);
        int lastCut = song.Cutoff;
        for (int f = 0; f < frames.Count; f += fpr)
        {
            int cut = (frames[f][21] & 7) | frames[f][22] << 3;
            if (Math.Abs(cut - lastCut) >= 64) { int row = f / fpr; if (row < song.Rows) song.Cell(0, row).Cutoff = cut; lastCut = cut; }
        }
        return song;
    }

    /// <summary>The nearest note (0-95) of a SID frequency; -1 for silence.</summary>
    public static int NoteOf(int freq)
    {
        if (freq < 200) return -1;
        double hz = freq * 985248.0 / 16777216.0;
        return Math.Clamp((int)Math.Round(57 + 12 * Math.Log2(hz / 440.0)), 0, 95);
    }
}

/// <summary>A 6502 (the documented instructions; the undocumented ones a tune may use taken as NOPs of their length) with 64 KB of
/// RAM; writes to $D400-$D418 kept as the SID's registers, reads of the SID's oscillator / envelope 3 give a changing value.</summary>
public sealed class Cpu6502
{
    public readonly byte[] Mem = new byte[65536];
    public readonly byte[] Sid = new byte[25];
    /// <summary>A voice's gate written off at some time since it was last cleared (a note restarted within one frame).</summary>
    public readonly bool[] GateOff = new bool[3];
    private int _a, _x, _y, _sp = 0xFF, _pc;
    private bool _c, _z, _i, _d, _v, _n;
    private int _osc;

    private byte Rd(int a)
    {
        a &= 0xFFFF;
        if (a == 0xD41B || a == 0xD41C) return (byte)(_osc = (_osc * 75 + 74) % 65537);
        if (a >= 0xD000 && a < 0xE000 && (Mem[1] & 3) != 0 && (Mem[1] & 4) != 0) return a >= 0xD400 && a < 0xD419 ? Sid[a - 0xD400] : (byte)0;
        return Mem[a];
    }
    private void Wr(int a, int v)
    {
        a &= 0xFFFF;
        if (a >= 0xD400 && a < 0xD419 && (Mem[1] & 4) != 0)
        {
            Sid[a - 0xD400] = (byte)v;
            if (a is 0xD404 or 0xD40B or 0xD412 && (v & 1) == 0) GateOff[(a - 0xD404) / 7] = true;
        }
        if (a >= 0xD400 && a < 0xD800 && (Mem[1] & 4) != 0) return; // (the SID's mirrors: no RAM there while I/O is in)
        Mem[a] = (byte)v;
    }
    private int Rw(int a) => Rd(a) | Rd(a + 1) << 8;
    private void Push(int v) { Mem[0x100 + _sp] = (byte)v; _sp = (_sp - 1) & 0xFF; }
    private int Pull() { _sp = (_sp + 1) & 0xFF; return Mem[0x100 + _sp]; }
    private int P => (_n ? 0x80 : 0) | (_v ? 0x40 : 0) | 0x20 | (_d ? 8 : 0) | (_i ? 4 : 0) | (_z ? 2 : 0) | (_c ? 1 : 0);
    private void SetP(int p) { _n = (p & 0x80) != 0; _v = (p & 0x40) != 0; _d = (p & 8) != 0; _i = (p & 4) != 0; _z = (p & 2) != 0; _c = (p & 1) != 0; }
    private int Nz(int v) { v &= 0xFF; _z = v == 0; _n = (v & 0x80) != 0; return v; }

    /// <summary>JSR to addr with A set (an RTS back here ends it), at most so many instructions.</summary>
    public void Call(int addr, byte a, int maxSteps)
    {
        _a = a; _x = 0; _y = 0;
        _sp = 0xFD;
        Push(0xFF); Push(0xFE); // returns to $FFFF: the end
        _pc = addr;
        for (int s = 0; s < maxSteps && _pc != 0xFFFF; s++) Step();
    }

    private void Adc(int m)
    {
        if (_d)
        {
            int lo = (_a & 15) + (m & 15) + (_c ? 1 : 0); if (lo > 9) lo += 6;
            int hi = (_a >> 4) + (m >> 4) + (lo > 15 ? 1 : 0);
            _z = ((_a + m + (_c ? 1 : 0)) & 0xFF) == 0; _n = (hi & 8) != 0; _v = ((~(_a ^ m) & (_a ^ (hi << 4))) & 0x80) != 0;
            if (hi > 9) hi += 6; _c = hi > 15; _a = ((hi << 4) | (lo & 15)) & 0xFF; return;
        }
        int r = _a + m + (_c ? 1 : 0);
        _v = ((~(_a ^ m) & (_a ^ r)) & 0x80) != 0; _c = r > 0xFF; _a = Nz(r);
    }
    private void Sbc(int m)
    {
        if (_d)
        {
            int r = _a - m - (_c ? 0 : 1);
            int lo = (_a & 15) - (m & 15) - (_c ? 0 : 1); int hi = (_a >> 4) - (m >> 4);
            if (lo < 0) { lo -= 6; hi--; } if (hi < 0) hi -= 6;
            _c = r >= 0; _v = (((_a ^ m) & (_a ^ r)) & 0x80) != 0; Nz(r); _a = ((hi << 4) | (lo & 15)) & 0xFF; return;
        }
        Adc(m ^ 0xFF);
    }
    private void Cmp(int r, int m) { int t = r - m; _c = t >= 0; Nz(t); }
    private void Branch(bool cond) { int off = (sbyte)Rd(_pc++); if (cond) _pc = (_pc + off) & 0xFFFF; }

    private void Step()
    {
        int op = Rd(_pc++);
        int Imm() => _pc++;
        int Zp() => Rd(_pc++);
        int Zpx() => (Rd(_pc++) + _x) & 0xFF;
        int Zpy() => (Rd(_pc++) + _y) & 0xFF;
        int Abs() { int a = Rw(_pc); _pc += 2; return a; }
        int Absx() => (Abs() + _x) & 0xFFFF;
        int Absy() => (Abs() + _y) & 0xFFFF;
        int Indx() { int z = (Rd(_pc++) + _x) & 0xFF; return Mem[z] | Mem[(z + 1) & 0xFF] << 8; }
        int Indy() { int z = Rd(_pc++); return ((Mem[z] | Mem[(z + 1) & 0xFF] << 8) + _y) & 0xFFFF; }
        int? Ea(int mode) => mode switch { 0 => Indx(), 1 => Zp(), 2 => Imm(), 3 => Abs(), 4 => Indy(), 5 => Zpx(), 6 => Absy(), 7 => Absx(), _ => null };
        switch (op)
        {
            case 0x00: _pc = 0xFFFF; return; // BRK: the end
            case 0x20: { int t = Abs(); Push((_pc - 1) >> 8); Push((_pc - 1) & 0xFF); _pc = t; return; }
            case 0x60: { int lo = Pull(); int hi = Pull(); _pc = ((hi << 8 | lo) + 1) & 0xFFFF; return; }
            case 0x40: SetP(Pull()); { int lo = Pull(); int hi = Pull(); _pc = hi << 8 | lo; } return;
            case 0x4C: _pc = Abs(); return;
            case 0x6C: { int a = Abs(); _pc = Rd(a) | Rd((a & 0xFF00) | ((a + 1) & 0xFF)) << 8; return; }
            case 0x10: Branch(!_n); return; case 0x30: Branch(_n); return; case 0x50: Branch(!_v); return; case 0x70: Branch(_v); return;
            case 0x90: Branch(!_c); return; case 0xB0: Branch(_c); return; case 0xD0: Branch(!_z); return; case 0xF0: Branch(_z); return;
            case 0x08: Push(P | 0x10); return; case 0x28: SetP(Pull()); return; case 0x48: Push(_a); return; case 0x68: _a = Nz(Pull()); return;
            case 0x18: _c = false; return; case 0x38: _c = true; return; case 0x58: _i = false; return; case 0x78: _i = true; return;
            case 0xB8: _v = false; return; case 0xD8: _d = false; return; case 0xF8: _d = true; return;
            case 0xAA: _x = Nz(_a); return; case 0x8A: _a = Nz(_x); return; case 0xA8: _y = Nz(_a); return; case 0x98: _a = Nz(_y); return;
            case 0xBA: _x = Nz(_sp); return; case 0x9A: _sp = _x; return;
            case 0xE8: _x = Nz(_x + 1); return; case 0xCA: _x = Nz(_x - 1); return; case 0xC8: _y = Nz(_y + 1); return; case 0x88: _y = Nz(_y - 1); return;
            case 0xEA: return;
            case 0x0A: _c = (_a & 0x80) != 0; _a = Nz(_a << 1); return;
            case 0x4A: _c = (_a & 1) != 0; _a = Nz(_a >> 1); return;
            case 0x2A: { int c = _c ? 1 : 0; _c = (_a & 0x80) != 0; _a = Nz(_a << 1 | c); return; }
            case 0x6A: { int c = _c ? 0x80 : 0; _c = (_a & 1) != 0; _a = Nz(_a >> 1 | c); return; }
            case 0x24: case 0x2C: { int m = Rd(op == 0x24 ? Zp() : Abs()); _z = (_a & m) == 0; _n = (m & 0x80) != 0; _v = (m & 0x40) != 0; return; }
            // LDX / LDY / STX / STY / CPX / CPY / INC / DEC / shifts on memory
            case 0xA2: _x = Nz(Rd(Imm())); return; case 0xA6: _x = Nz(Rd(Zp())); return; case 0xB6: _x = Nz(Rd(Zpy())); return;
            case 0xAE: _x = Nz(Rd(Abs())); return; case 0xBE: _x = Nz(Rd(Absy())); return;
            case 0xA0: _y = Nz(Rd(Imm())); return; case 0xA4: _y = Nz(Rd(Zp())); return; case 0xB4: _y = Nz(Rd(Zpx())); return;
            case 0xAC: _y = Nz(Rd(Abs())); return; case 0xBC: _y = Nz(Rd(Absx())); return;
            case 0x86: Wr(Zp(), _x); return; case 0x96: Wr(Zpy(), _x); return; case 0x8E: Wr(Abs(), _x); return;
            case 0x84: Wr(Zp(), _y); return; case 0x94: Wr(Zpx(), _y); return; case 0x8C: Wr(Abs(), _y); return;
            case 0xE0: Cmp(_x, Rd(Imm())); return; case 0xE4: Cmp(_x, Rd(Zp())); return; case 0xEC: Cmp(_x, Rd(Abs())); return;
            case 0xC0: Cmp(_y, Rd(Imm())); return; case 0xC4: Cmp(_y, Rd(Zp())); return; case 0xCC: Cmp(_y, Rd(Abs())); return;
        }
        int group = op & 3, mode = (op >> 2) & 7, oper = op >> 5;
        if (group == 1) // ORA AND EOR ADC STA LDA CMP SBC
        {
            int a = Ea(mode)!.Value;
            switch (oper)
            {
                case 0: _a = Nz(_a | Rd(a)); return; case 1: _a = Nz(_a & Rd(a)); return; case 2: _a = Nz(_a ^ Rd(a)); return;
                case 3: Adc(Rd(a)); return; case 4: if (mode != 2) Wr(a, _a); return; case 5: _a = Nz(Rd(a)); return;
                case 6: Cmp(_a, Rd(a)); return; default: Sbc(Rd(a)); return;
            }
        }
        if (group == 2 && oper <= 3 && mode is 1 or 3 or 5 or 7) // ASL ROL LSR ROR on memory
        {
            int a = mode == 1 ? Zp() : mode == 3 ? Abs() : mode == 5 ? Zpx() : Absx();
            int m = Rd(a);
            switch (oper)
            {
                case 0: _c = (m & 0x80) != 0; m = m << 1; break;
                case 1: { int c = _c ? 1 : 0; _c = (m & 0x80) != 0; m = m << 1 | c; break; }
                case 2: _c = (m & 1) != 0; m >>= 1; break;
                default: { int c = _c ? 0x80 : 0; _c = (m & 1) != 0; m = m >> 1 | c; break; }
            }
            Wr(a, Nz(m)); return;
        }
        if (group == 2 && (oper == 6 || oper == 7) && mode is 1 or 3 or 5 or 7) // DEC INC
        {
            int a = mode == 1 ? Zp() : mode == 3 ? Abs() : mode == 5 ? Zpx() : Absx();
            Wr(a, Nz(Rd(a) + (oper == 7 ? 1 : -1))); return;
        }
        // anything else (undocumented): skipped as a NOP of its length
        int len = group == 1 || mode is 0 or 1 or 2 or 4 or 5 ? 1 : mode is 3 or 6 or 7 ? 2 : 0;
        if (op is 0x1A or 0x3A or 0x5A or 0x7A or 0xDA or 0xFA) len = 0;
        _pc = (_pc + len) & 0xFFFF;
    }
}
