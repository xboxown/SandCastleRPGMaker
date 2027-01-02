using System.Windows.Input;

namespace SandcastleRpgMaker;

/// <summary>A panel view's keys (b1190 - HUD Editor > Panel shows > Keys): up to three pressed together - Ctrl, Shift, Alt and one
/// other key - written "Ctrl+Shift+K". The HUD Editor records them; the Ultima 6 game window matches a key press against them.</summary>
public static class HudKeyCombo
{
    /// <summary>The keys held and the one pressed, as words ("" if only modifiers, or more than three keys in all).</summary>
    public static string Of(ModifierKeys mods, Key key)
    {
        if (key is Key.LeftCtrl or Key.RightCtrl or Key.LeftShift or Key.RightShift or Key.LeftAlt or Key.RightAlt or Key.LWin or Key.RWin or Key.None) return "";
        var parts = new List<string>();
        if (mods.HasFlag(ModifierKeys.Control)) parts.Add("Ctrl");
        if (mods.HasFlag(ModifierKeys.Shift)) parts.Add("Shift");
        if (mods.HasFlag(ModifierKeys.Alt)) parts.Add("Alt");
        parts.Add(Name(key));
        return parts.Count > 3 ? "" : string.Join("+", parts);
    }

    private static string Name(Key key) => key switch
    {
        >= Key.D0 and <= Key.D9 => ((int)(key - Key.D0)).ToString(),
        >= Key.NumPad0 and <= Key.NumPad9 => "Num" + (int)(key - Key.NumPad0),
        _ => key.ToString()
    };

    /// <summary>The keys as the character the Apple IIgs / MEGA65 keyboard types for them (b1194): Shift + a digit its symbol, Shift + a
    /// letter the capital, Ctrl + a letter its control code, a letter or digit itself; 0 none (Alt has no match there).</summary>
    public static int Char(string combo)
    {
        if (string.IsNullOrWhiteSpace(combo)) return 0;
        var parts = combo.Split('+');
        string key = parts[^1];
        bool shift = parts.Contains("Shift"), ctrl = parts.Contains("Ctrl"), alt = parts.Contains("Alt");
        if (alt) return 0;
        if (key.StartsWith("Num") && key.Length == 4) key = key[3..];
        if (key.Length == 1 && char.IsDigit(key[0])) return shift ? ")!@#$%^&*("[key[0] - '0'] : ctrl ? 0 : key[0];
        if (key.Length == 1 && char.IsLetter(key[0])) return ctrl ? char.ToUpperInvariant(key[0]) - 'A' + 1 : shift ? char.ToUpperInvariant(key[0]) : char.ToLowerInvariant(key[0]);
        return 0;
    }
}
