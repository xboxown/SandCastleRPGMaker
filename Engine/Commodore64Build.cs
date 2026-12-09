namespace SandcastleRpgMaker.Engine;

/// <summary>The Commodore 64 boot screen's words (Tools > Commodore 64 Boot Screen; ultima5.txt C4): inside the green * frame.</summary>
public class Commodore64Settings
{
    /// <summary>The words, a line each (at most 38 letters a line, 19 lines), centred.</summary>
    public string BootText { get; set; } = "Sand Castle RPG Maker Game";
    /// <summary>Wait for a key after the words.</summary>
    public bool WaitForKey { get; set; } = true;
    /// <summary>The waiting line's words, near the bottom.</summary>
    public string PressKeyText { get; set; } = "Press any key";
}

/// <summary>
/// The Ultima 5 Commodore 64 game's D81 (Build, Test the Engine): the boot program (Player/c64/boot.s) - its configuration block
/// (marked "SCFG") filled: the words in screen codes, the key wait, where the hidden game starts, the scrambling key - as the one
/// file the directory lists; the player (game.prg) hidden and scrambled, read by the 1581's own code (marry.s).
/// </summary>
public static class Commodore64Build
{
    public const int TextLines = 23, TextWidth = 38;

    /// <summary>A screen code for a letter (upper case and graphics: A = 1); what has none, a space.</summary>
    public static byte ScreenCode(char c)
    {
        c = char.ToUpperInvariant(c);
        if (c is >= 'A' and <= 'Z') return (byte)(c - 'A' + 1);
        if (c is >= ' ' and <= '?') return (byte)c;
        if (c == '@') return 0;
        if (c == '[') return 27;
        if (c == ']') return 29;
        return 32;
    }

    /// <summary>The 23 lines inside the frame: the words from the third line, centred; the waiting line near the bottom.</summary>
    public static string[] Lines(Commodore64Settings s)
    {
        var lines = Enumerable.Repeat("", TextLines).ToArray();
        var words = s.BootText.Replace("\r", "").Split('\n').Select(l => l.Trim()).ToList();
        for (int i = 0; i < words.Count && 2 + i < TextLines - 4; i++) lines[2 + i] = words[i].Length > TextWidth ? words[i][..TextWidth] : words[i];
        if (s.WaitForKey && s.PressKeyText.Trim().Length > 0) lines[TextLines - 3] = s.PressKeyText.Trim().Length > TextWidth ? s.PressKeyText.Trim()[..TextWidth] : s.PressKeyText.Trim();
        return lines;
    }

    /// <summary>The D81: boot.prg (filled) listed, game.prg hidden and scrambled (its load address from its PRG header).</summary>
    public static byte[] BuildD81(string diskName, Commodore64Settings settings, byte[] bootPrg, byte[] gamePrg, ushort key) =>
        BuildD81(diskName, settings, bootPrg, (_, _) => gamePrg, key);

    /// <summary>The D81, the game made by makeGame (it may put more hidden chunks on the disk first - the maps).</summary>
    public static byte[] BuildD81(string diskName, Commodore64Settings settings, byte[] bootPrg, Func<D81Disk, ushort, byte[]> makeGame, ushort key)
    {
        var boot = (byte[])bootPrg.Clone();
        int cfg = -1;
        for (int i = 0; i + 4 <= boot.Length; i++)
            if (boot[i] == 'S' && boot[i + 1] == 'C' && boot[i + 2] == 'F' && boot[i + 3] == 'G') { cfg = i; break; }
        if (cfg < 0 || cfg + 13 + TextLines * TextWidth > boot.Length) throw new InvalidOperationException("boot.prg has no configuration block (SCFG) - rebuild Player/c64.");
        var disk = new D81Disk(diskName, "D1"); // (each disk's ID: D1, D2 ... - the C64 checks it when it asks for another disk)
        var gamePrg = makeGame(disk, key);
        var at = disk.AddHidden(gamePrg.Skip(2).ToArray(), key);
        boot[cfg + 4] = (byte)(settings.WaitForKey ? 1 : 0);
        boot[cfg + 5] = (byte)key; boot[cfg + 6] = (byte)(key >> 8);
        boot[cfg + 7] = (byte)at.Track; boot[cfg + 8] = (byte)at.Sector;
        boot[cfg + 9] = (byte)at.Blocks; boot[cfg + 10] = (byte)(at.Blocks >> 8);
        boot[cfg + 11] = gamePrg[0]; boot[cfg + 12] = gamePrg[1];
        var lines = Lines(settings);
        for (int l = 0; l < TextLines; l++)
        {
            string t = lines[l];
            int pad = (TextWidth - t.Length) / 2;
            for (int c = 0; c < TextWidth; c++)
                boot[cfg + 13 + l * TextWidth + c] = c >= pad && c - pad < t.Length ? ScreenCode(t[c - pad]) : (byte)32;
        }
        disk.AddVisiblePrg(DiskFileName(diskName), boot);
        return disk.Build();
    }

    /// <summary>A name the directory shows (16 letters at most, upper case).</summary>
    public static string DiskFileName(string name)
    {
        var s = new string(name.ToUpperInvariant().Where(c => c is >= 'A' and <= 'Z' or >= '0' and <= '9' or ' ').ToArray()).Trim();
        return (s.Length == 0 ? "GAME" : s.Length > 16 ? s[..16] : s);
    }

    /// <summary>A scrambling key of the project's own (never 0).</summary>
    public static ushort KeyFor(Guid projectId)
    {
        var b = projectId.ToByteArray();
        ushort k = (ushort)(b[0] | b[1] << 8 ^ b[7] << 4 ^ b[11]);
        return k == 0 ? (ushort)0xACE1 : k;
    }
}
