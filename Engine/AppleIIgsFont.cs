namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The project's InGameFont as an Apple IIgs QuickDraw II font (b745, issues.odt 2026-11-30: the font sprites didn't show on the IIgs).
/// The IIgs font file: a 6-word IIgs header (offset to the Mac part, family, style, size, version, fbrExtent), then the Macintosh
/// FONT record - fontType, firstChar, lastChar, widMax, kernMax, nDescent, fRectWidth, fRectHeight, owTLoc, ascent, descent,
/// leading, rowWords, the strike (rows of rowWords words, the leftmost pixel the top bit of each byte), the location table and the
/// offset / width table (last - first + 3 words each). Words little-endian, as the IIgs has them. One colour: the text colour.
/// </summary>
public static class AppleIIgsFont
{
    /// <summary>A glyph: its ink (true: drawn), how far the pen moves after it.</summary>
    public sealed record Glyph(char Ch, bool[,] Ink, int Advance);

    public const int Family = 0x5C01; // our own (no system font has it)

    public static byte[] Build(IReadOnlyList<Glyph> glyphs, int ascent, int descent)
    {
        if (glyphs.Count == 0) return Array.Empty<byte>();
        int first = glyphs.Min(g => g.Ch), last = glyphs.Max(g => g.Ch);
        int height = ascent + descent;
        var byChar = glyphs.GroupBy(g => (int)g.Ch).ToDictionary(g => g.Key, g => g.First());
        var missing = byChar.TryGetValue('?', out var q) ? q : glyphs[0];
        int n = last - first + 1;
        // The strike: each glyph's ink side by side (the missing glyph after the last).
        var loc = new int[n + 2];
        var ow = new int[n + 2];
        var columns = new List<bool[]>();
        int widMax = 1;
        for (int i = 0; i <= n; i++)
        {
            Glyph? g = i < n ? (byChar.TryGetValue(first + i, out var gg) ? gg : null) : missing;
            loc[i] = columns.Count;
            if (g is null) { ow[i] = 0xFFFF; continue; }
            int w = g.Ink.GetLength(1);
            for (int x = 0; x < w; x++)
            {
                var col = new bool[height];
                for (int y = 0; y < height && y < g.Ink.GetLength(0); y++) col[y] = g.Ink[y, x];
                columns.Add(col);
            }
            int advance = Math.Clamp(g.Advance, 1, 255);
            widMax = Math.Max(widMax, Math.Max(advance, w));
            ow[i] = advance; // offset 0 (kernMax 0): the ink starts at the pen
        }
        loc[n + 1] = columns.Count;
        ow[n + 1] = 0xFFFF;
        int rowWords = Math.Max(1, (columns.Count + 15) / 16);
        var strike = new byte[rowWords * 2 * height];
        for (int x = 0; x < columns.Count; x++)
            for (int y = 0; y < height; y++)
                if (columns[x][y]) strike[y * rowWords * 2 + x / 8] |= (byte)(0x80 >> (x % 8));

        var ms = new MemoryStream();
        var w2 = new BinaryWriter(ms);
        void W(int v) => w2.Write((ushort)(v & 0xFFFF));
        W(6); W(Family); W(0); W(height); W(0x0101); W(widMax);            // the IIgs header
        W(0); W(first); W(last); W(widMax); W(0); W(-descent);            // fontType, firstChar, lastChar, widMax, kernMax, nDescent
        W(widMax); W(height);                                             // fRectWidth, fRectHeight
        W(4 + rowWords * height + (n + 2) + 1);                           // owTLoc: words from here to the offset / width table
        W(ascent); W(descent); W(0); W(rowWords);                         // ascent, descent, leading, rowWords
        w2.Write(strike);
        foreach (int l in loc) W(l);
        foreach (int o in ow) W(o);
        return ms.ToArray();
    }
}
