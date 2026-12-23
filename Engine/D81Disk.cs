namespace SandcastleRpgMaker.Engine;

/// <summary>
/// A Commodore 1581 disk image (.d81) written from scratch (ultima5.txt C3, the user: "combine both" - the directory shows only the
/// boot program, and the game's data is scrambled). 80 tracks x 40 sectors x 256 bytes; the header, the BAM (two sectors) and the
/// directory on track 40. A visible file is a PRG chain listed in the directory. A hidden block is a chain of sectors the
/// directory doesn't list (marked used in the BAM, so DOS never writes over it), its bytes scrambled with the disk's key - the
/// boot program knows where it starts; the code put into the 1581 reads and unscrambles it.
/// </summary>
public sealed class D81Disk
{
    public const int Tracks = 80, Sectors = 40, DirTrack = 40;
    private readonly byte[] _image = new byte[Tracks * Sectors * 256];
    private readonly bool[,] _used = new bool[Tracks + 1, Sectors];
    private readonly List<(string Name, int Track, int Sector, int Blocks)> _dir = new();
    private readonly string _name, _id;
    private int _nextTrack = 1, _nextSector;

    public D81Disk(string name, string id = "SC")
    {
        _name = name.ToUpperInvariant();
        _id = (id.ToUpperInvariant() + "  ")[..2];
        for (int s = 0; s <= 2 + 1; s++) _used[DirTrack, s] = true; // header, 2 BAM sectors, the first directory sector
    }

    private int Offset(int track, int sector) => ((track - 1) * Sectors + sector) * 256;

    /// <summary>The sectors not yet used (the directory track not counted).</summary>
    public int FreeSectors
    {
        get
        {
            int free = 0;
            for (int t = 1; t <= Tracks; t++)
                if (t != DirTrack) for (int s = 0; s < Sectors; s++) if (!_used[t, s]) free++;
            return free;
        }
    }

    /// <summary>The next free sector, track 1 upward (the directory track skipped).</summary>
    private (int T, int S) Allocate()
    {
        while (_nextTrack <= Tracks)
        {
            if (_nextTrack == DirTrack) { _nextTrack++; _nextSector = 0; continue; }
            if (_nextSector < Sectors)
            {
                var at = (_nextTrack, _nextSector++);
                if (_used[at.Item1, at.Item2]) continue;
                _used[at.Item1, at.Item2] = true;
                return at;
            }
            _nextTrack++; _nextSector = 0;
        }
        throw new InvalidOperationException("The D81 is full (800 KB).");
    }

    /// <summary>Data as a sector chain (2 link bytes + 254 data a sector; the last sector's second byte: the last byte used).
    /// Returns the first track / sector and how many sectors.</summary>
    private (int T, int S, int Blocks) Chain(byte[] data)
    {
        int blocks = Math.Max(1, (data.Length + 253) / 254);
        var at = new List<(int T, int S)>();
        for (int i = 0; i < blocks; i++) at.Add(Allocate());
        for (int i = 0; i < blocks; i++)
        {
            int o = Offset(at[i].T, at[i].S);
            int from = i * 254, n = Math.Min(254, data.Length - from);
            if (i + 1 < blocks) { _image[o] = (byte)at[i + 1].T; _image[o + 1] = (byte)at[i + 1].S; }
            else { _image[o] = 0; _image[o + 1] = (byte)(n + 1); }
            if (n > 0) Array.Copy(data, from, _image, o + 2, n);
        }
        return (at[0].T, at[0].S, blocks);
    }

    /// <summary>A program the directory lists (the boot loader).</summary>
    public void AddVisiblePrg(string name, byte[] prg)
    {
        var (t, s, n) = Chain(prg);
        _dir.Add((name.ToUpperInvariant(), t, s, n));
    }

    /// <summary>Data the directory doesn't list, scrambled with the key (Scramble): where its chain starts.</summary>
    public (int Track, int Sector, int Blocks) AddHidden(byte[] data, ushort key)
    {
        var (t, s, n) = Chain(Scramble(data, key));
        return (t, s, n);
    }

    /// <summary>The MEGA65's hidden data (b907): whole 256-byte sectors one after another (no link bytes - nothing tells how they
    /// go on), each encrypted with its own keystream (Encrypt). The directory doesn't list them; the BAM marks them used.
    /// Returns the first sector and how many.</summary>
    public (int Track, int Sector, int Count) AddEncrypted(byte[] data, uint key)
    {
        int count = Math.Max(1, (data.Length + 255) / 256);
        var at = new List<(int T, int S)>();
        for (int i = 0; i < count; i++) at.Add(Allocate());
        for (int i = 0; i < count; i++)
        {
            var sector = new byte[256];
            Array.Copy(data, i * 256, sector, 0, Math.Min(256, data.Length - i * 256));
            Encrypt(sector, key, at[i].T, at[i].S);
            Array.Copy(sector, 0, _image, Offset(at[i].T, at[i].S), 256);
        }
        return (at[0].T, at[0].S, count);
    }

    /// <summary>A sector's keystream: xorshift32 (13, 17, 5) seeded by the disk's key and the sector's place, each 4 bytes XOR the
    /// next state (little-endian) - the same both ways. The MEGA65 loader does it with its 32-bit Q register.</summary>
    public static void Encrypt(byte[] sector, uint key, int track, int sectorNo)
    {
        uint x = key ^ ((uint)(track * Sectors + sectorNo) * 0x9E3779B1u);
        if (x == 0) x = 0x6D2B79F5;
        for (int i = 0; i < sector.Length; i += 4)
        {
            x ^= x << 13; x ^= x >> 17; x ^= x << 5;
            for (int b = 0; b < 4 && i + b < sector.Length; b++) sector[i + b] ^= (byte)(x >> (8 * b));
        }
    }

    /// <summary>The disk's scrambling: each byte XOR the next byte of a 16-bit Galois LFSR (taps $B400) started at the key - the
    /// same both ways; the 1581's code undoes it with a few instructions a byte.</summary>
    public static byte[] Scramble(byte[] data, ushort key)
    {
        var o = new byte[data.Length];
        ushort lfsr = key == 0 ? (ushort)0xACE1 : key;
        for (int i = 0; i < data.Length; i++)
        {
            for (int b = 0; b < 8; b++) lfsr = (ushort)((lfsr >> 1) ^ ((lfsr & 1) != 0 ? 0xB400 : 0));
            o[i] = (byte)(data[i] ^ (lfsr & 0xFF));
        }
        return o;
    }

    private static void Padded(byte[] img, int at, string text, int length)
    {
        for (int i = 0; i < length; i++) img[at + i] = i < text.Length ? (byte)text[i] : (byte)0xA0;
    }

    public byte[] Build()
    {
        // Header (40/0).
        int h = Offset(DirTrack, 0);
        _image[h] = DirTrack; _image[h + 1] = 3; _image[h + 2] = 0x44;
        Padded(_image, h + 4, _name, 16);
        _image[h + 20] = 0xA0; _image[h + 21] = 0xA0;
        _image[h + 22] = (byte)_id[0]; _image[h + 23] = (byte)_id[1]; _image[h + 24] = 0xA0;
        _image[h + 25] = 0x33; _image[h + 26] = 0x44; _image[h + 27] = 0xA0; _image[h + 28] = 0xA0;
        // The directory (40/3 on): 8 entries a sector.
        int dirSectors = Math.Max(1, (_dir.Count + 7) / 8);
        for (int d = 0; d < dirSectors; d++)
        {
            int sec = 3 + d;
            _used[DirTrack, sec] = true;
            int o = Offset(DirTrack, sec);
            if (d + 1 < dirSectors) { _image[o] = DirTrack; _image[o + 1] = (byte)(sec + 1); } else { _image[o] = 0; _image[o + 1] = 0xFF; }
            for (int e = 0; e < 8 && d * 8 + e < _dir.Count; e++)
            {
                var f = _dir[d * 8 + e];
                int eo = o + e * 32;
                _image[eo + 2] = 0x82; // PRG, closed
                _image[eo + 3] = (byte)f.Track; _image[eo + 4] = (byte)f.Sector;
                Padded(_image, eo + 5, f.Name, 16);
                _image[eo + 30] = (byte)f.Blocks; _image[eo + 31] = (byte)(f.Blocks >> 8);
            }
        }
        // The BAM (40/1: tracks 1-40, 40/2: tracks 41-80).
        for (int part = 0; part < 2; part++)
        {
            int o = Offset(DirTrack, 1 + part);
            if (part == 0) { _image[o] = DirTrack; _image[o + 1] = 2; } else { _image[o] = 0; _image[o + 1] = 0xFF; }
            _image[o + 2] = 0x44; _image[o + 3] = 0xBB;
            _image[o + 4] = (byte)_id[0]; _image[o + 5] = (byte)_id[1];
            _image[o + 6] = 0xC0; _image[o + 7] = 0;
            for (int t = 0; t < 40; t++)
            {
                int track = part * 40 + t + 1;
                int e = o + 16 + t * 6;
                int free = 0;
                for (int s = 0; s < Sectors; s++)
                    if (!_used[track, s]) { free++; _image[e + 1 + s / 8] |= (byte)(1 << (s % 8)); }
                _image[e] = (byte)free;
            }
        }
        return _image;
    }
}
