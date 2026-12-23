using System.Security.Cryptography;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// What the MEGA65 Ultima 6 mode keeps a project inside (Game > MEGA65 Check). Not the Apple IIgs's limits: 256 colours from a
/// palette of 4096 x 16 (the VIC-IV), 384 KB of chip RAM and the attic RAM; the D81 holds 800 KB (more disks: the split-screen
/// swap, as the Apple IIgs). Tiles stay 16 x 16 (the Ultima 6 grid), maps at most 256 x 256.
/// </summary>
public static class Mega65Limits
{
    public const int TileSize = 16;
    public const int MaxMapSide = 256;
    public const int MaxColours = 256;
}

/// <summary>
/// A MEGA65 game disk (b909): a D81 whose directory lists only AUTOBOOT.C65 - the BASIC65 boot program (Player/mega65/loader.s);
/// the player and the game's data are encrypted sectors the directory doesn't list (D81Disk.AddEncrypted), with a new random
/// key every build. The loader's table ($2010) says where they are, how many, the key and where they go.
/// </summary>
public static class Mega65Disk
{
    /// <summary>The loader's table in the PRG file (2 bytes of load address + $2010 - $2001).</summary>
    private const int TableOffset = 17;
    /// <summary>The player's title in its file ($3003 - $3000).</summary>
    private const int TitleOffset = 3;
    public const ushort PlayerAddress = 0x3000;

    /// <summary>The player's data table ($302C): where the game's data starts (track, sector), how many sectors, the key.</summary>
    private const int DataTableOffset = 44;

    /// <summary>The player's test keys ($3034, 32 bytes): PETSCII keys it uses before the keyboard - only on a test disk.</summary>
    private const int TestKeysOffset = 52;

    public static byte[] Build(byte[] loader, byte[] player, string title, string diskName, byte[]? data = null, byte[]? testKeys = null)
    {
        var p = (byte[])player.Clone();
        var t = Petscii(title.Trim().Length > 0 ? title.Trim() : "SANDCASTLE");
        for (int i = 0; i < 40; i++) p[TitleOffset + i] = i < t.Length ? t[i] : (byte)0;
        uint key = BitConverter.ToUInt32(RandomNumberGenerator.GetBytes(4));
        if (key == 0) key = 0x5A17C0DE;
        var disk = new D81Disk(diskName.Length > 0 ? diskName[..Math.Min(16, diskName.Length)] : "SANDCASTLE", "M6");
        // the game's data first (sectors from track 1), then the player - its table says where the data is
        var (dt, ds, dcount) = data is { Length: > 0 } ? disk.AddEncrypted(data, key) : (0, 0, 0);
        byte[] dtab = { (byte)dt, (byte)ds, (byte)dcount, (byte)(dcount >> 8), (byte)key, (byte)(key >> 8), (byte)(key >> 16), (byte)(key >> 24) };
        Array.Copy(dtab, 0, p, DataTableOffset, dtab.Length);
        if (testKeys is not null) Array.Copy(testKeys, 0, p, TestKeysOffset, Math.Min(31, testKeys.Length));
        var (et, es, count) = disk.AddEncrypted(p, key);
        var l = (byte[])loader.Clone();
        byte[] table = { (byte)et, (byte)es, (byte)count, (byte)(count >> 8), (byte)key, (byte)(key >> 8), (byte)(key >> 16), (byte)(key >> 24),
                         PlayerAddress & 0xFF, PlayerAddress >> 8, PlayerAddress & 0xFF, PlayerAddress >> 8 };
        Array.Copy(table, 0, l, TableOffset, table.Length);
        disk.AddVisiblePrg("AUTOBOOT.C65", l);
        return disk.Build();
    }

    /// <summary>Text as PETSCII the KERNAL prints (letters upper case, what it can't show as a space).</summary>
    public static byte[] Petscii(string text) => text.ToUpperInvariant().Select(c => c is >= ' ' and <= ']' ? (byte)c : (byte)' ').Take(40).ToArray();
}
