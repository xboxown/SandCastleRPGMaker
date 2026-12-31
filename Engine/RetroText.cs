using System.Globalization;
using System.Text;

namespace SandcastleRpgMaker.Engine;

/// <summary>Text for the retro machines' fonts (printable ASCII only - b1151): the usual typographic characters made plain instead of
/// becoming "?" (a book's "• 1½ cups" read "? 1 ? cups" on the Apple IIgs): bullets, fractions, curly quotes, dashes, ellipses, the
/// accents taken off letters. Control characters the players use (\n, \u0001-\u0004) are kept.</summary>
public static class RetroText
{
    public static string Plain(string? text)
    {
        if (string.IsNullOrEmpty(text)) return text ?? "";
        bool plain = true;
        foreach (char c in text) if (c > '~') { plain = false; break; }
        if (plain) return text;
        var sb = new StringBuilder(text.Length + 8);
        foreach (char c in text)
        {
            if (c <= '~') { sb.Append(c); continue; }
            string? r = c switch
            {
                '•' or '·' or '●' or '▪' or '■' or '◦' => "*",
                '½' => "1/2", '¼' => "1/4", '¾' => "3/4", '⅓' => "1/3", '⅔' => "2/3", '⅛' => "1/8",
                '‘' or '’' or '‚' or '′' => "'", '“' or '”' or '„' or '″' => "\"",
                '–' or '—' or '−' or '‐' => "-", '…' => "...", '×' => "x", '÷' => "/", '°' => " deg", '©' => "(c)", '®' => "(R)", '™' => "(TM)",
                '\u00A0' => " ", '«' => "<<", '»' => ">>", '€' => "EUR", '£' => "GBP", '¢' => "c", '→' => "->", '←' => "<-",
                _ => null
            };
            if (r is not null) { sb.Append(r); continue; }
            // an accented letter: its plain letter (é -> e)
            var d = c.ToString().Normalize(NormalizationForm.FormD);
            char basic = d.FirstOrDefault(x => CharUnicodeInfo.GetUnicodeCategory(x) != UnicodeCategory.NonSpacingMark);
            sb.Append(basic is > ' ' and <= '~' ? basic : '?');
        }
        return sb.ToString();
    }
}
