// Ultima 6 engine (U6GameWindow): the HUD's Party List (b1106, the user 2026-12-29) - a row per party member: their animated sprite,
// name and hit points where the HUD Editor's row puts them; the name's colour and a little icon for the ailment that shows (a queue:
// the oldest till it ends, then the next); the hit points' colour by health; up / down arrows (and the mouse wheel) when more
// members than rows.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class U6GameWindow
{
    private int _partyListTop;
    private string _partyListShown = string.Empty;

    /// <summary>The ailment a member's row shows now: the oldest of those on (the queue), else none.</summary>
    private Ailment ShownAilment(CharacterDefinition who)
    {
        var v = VitalsOf(who);
        foreach (var a in v.Order) if (v.Ailments.HasFlag(a)) return a;
        foreach (var a in Enum.GetValues<Ailment>()) if (a != Ailment.None && v.Ailments.HasFlag(a)) return a;
        return Ailment.None;
    }

    private FrameworkElement? HudPartyList(HudPiece piece)
    {
        var p = piece.Party;
        var members = PartyAndPlayer().ToList();
        int rows = Math.Max(1, p.Rows);
        _partyListTop = Math.Clamp(_partyListTop, 0, Math.Max(0, members.Count - rows));
        var holder = new Canvas { Width = piece.Width, Height = Math.Max(piece.Height, rows * p.RowHeight), Background = System.Windows.Media.Brushes.Transparent, IsHitTestVisible = true };
        Canvas.SetLeft(holder, piece.X);
        Canvas.SetTop(holder, piece.Y);
        holder.MouseWheel += (_, e) => { _partyListTop += e.Delta > 0 ? -1 : 1; RefreshHudPanel(); e.Handled = true; };
        for (int r = 0; r < rows && _partyListTop + r < members.Count; r++)
        {
            var m = members[_partyListTop + r];
            double y0 = r * p.RowHeight;
            if (p.ShowSprite && ResolveCharacterSprite(m, PoseByName("Idle"), SpriteDirection.South, out _, out _) is { } sprite)
                holder.Children.Add(HudImage(sprite, p.SpriteX, y0 + p.SpriteY, 16, 16, _hudPanelAnimators, fit: true));
            var ailment = ShownAilment(m);
            var look = ailment == Ailment.None ? null : p.Ailments.FirstOrDefault(a => a.Ailment == ailment.ToString());
            if (p.ShowName)
            {
                var tinted = piece.Copy();
                string colour = look is { Color.Length: > 0 } ? look.Color : p.NameColor;
                if (colour.Length > 0) tinted.TextColor = colour;
                var words = HudWords(m.Name, tinted);
                Canvas.SetLeft(words, p.NameX);
                Canvas.SetTop(words, y0 + p.NameY);
                holder.Children.Add(words);
            }
            if (p.ShowHp)
            {
                int hp = GetHp(m) ?? 0, max = Math.Max(1, MaxHp(m));
                int percent = hp * 100 / max;
                var tinted = piece.Copy();
                if (p.HpColors.Where(h => percent < h.BelowPercent).OrderBy(h => h.BelowPercent).FirstOrDefault() is { Color.Length: > 0 } hc) tinted.TextColor = hc.Color;
                string text;
                try { text = string.Format(p.HpText.Length > 0 ? p.HpText : "{0}/{1}", hp, max); } catch (FormatException) { text = $"{hp}/{max}"; }
                var words = HudWords(text, tinted);
                Canvas.SetLeft(words, p.HpX);
                Canvas.SetTop(words, y0 + p.HpY);
                holder.Children.Add(words);
            }
            if (look is { Icon.IsSet: true } && SpriteOfLink(look.Icon) is { } icon)
                holder.Children.Add(HudImage(icon, p.IconX, y0 + p.IconY, 8, 8, _hudPanelAnimators, fit: true));
        }
        // The arrows: more above, more below (a click scrolls too).
        if (_partyListTop > 0 && SpriteOfLink(p.UpArrow) is { } up)
        {
            var arrow = HudImage(up, piece.Width - 8, 0, 8, 8, null, fit: true);
            arrow.IsHitTestVisible = true;
            arrow.MouseLeftButtonDown += (_, e) => { _partyListTop--; RefreshHudPanel(); e.Handled = true; };
            holder.Children.Add(arrow);
        }
        if (_partyListTop + rows < members.Count && SpriteOfLink(p.DownArrow) is { } down)
        {
            var arrow = HudImage(down, piece.Width - 8, rows * p.RowHeight - 8, 8, 8, null, fit: true);
            arrow.IsHitTestVisible = true;
            arrow.MouseLeftButtonDown += (_, e) => { _partyListTop++; RefreshHudPanel(); e.Handled = true; };
            holder.Children.Add(arrow);
        }
        return holder;
    }

    /// <summary>Each frame: the party's names, hit points or ailments changed - the panel drawn again (only then).</summary>
    private void CheckPartyListChanged()
    {
        if (Hud.First(HudPieceKind.PartyList) is null) return;
        var sb = new System.Text.StringBuilder();
        foreach (var m in PartyAndPlayer()) sb.Append(m.Name).Append(GetHp(m)).Append((int)ShownAilment(m)).Append('|');
        string now = sb.ToString();
        if (now == _partyListShown) return;
        _partyListShown = now;
        RefreshHudPanel();
    }
}
