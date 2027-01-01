using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Character Editor > Character Kit (b1153): this character as the leader of a creature of parts - the trail that follows it (the
/// snake: head, body, tail, corners), how hits reach the leader, whether parts block and can be hit, the head-seeking AI. Ultima 6-8.
/// </summary>
public partial class CharacterEditorWindow
{
    private TabItem? _kitTab;

    private void ShowKitTab(CharacterDefinition character)
    {
        if (ProjectSession.IsUltima5) { if (_kitTab is not null) _kitTab.Visibility = Visibility.Collapsed; return; }
        if (_kitTab is null) { _kitTab = new TabItem { Header = "Character Kit", ToolTip = "A creature of parts led by this character - the Silver Serpent's head and body, a vine's pod, a Leviathan's maw" }; DetailsTabs.Items.Add(_kitTab); }
        _kitTab.Visibility = Visibility.Visible;
        var kit = character.Kit ??= new CharacterKitSettings();
        var body = new StackPanel { Margin = new Thickness(8) };
        TextBlock Note(string t) => new() { Text = t, TextWrapping = TextWrapping.Wrap, Foreground = Brushes.DimGray, Margin = new Thickness(0, 2, 0, 6) };
        TextBlock Head(string t) => new() { Text = t, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 10, 0, 2) };
        CheckBox Check(string label, bool value, Action<bool> set, string tip = "") { var c = new CheckBox { Content = label, IsChecked = value, Margin = new Thickness(0, 3, 0, 3), ToolTip = tip.Length > 0 ? tip : null }; c.Checked += (_, _) => set(true); c.Unchecked += (_, _) => set(false); return c; }
        FrameworkElement Number(string label, int value, int min, int max, Action<int> set)
        {
            var row = new WrapPanel { Margin = new Thickness(0, 3, 0, 3) };
            row.Children.Add(new TextBlock { Text = label, Width = 230, VerticalAlignment = VerticalAlignment.Center });
            var box = new TextBox { Text = value.ToString(), Width = 60 };
            box.LostFocus += (_, _) => { if (int.TryParse(box.Text, out int v)) { v = Math.Clamp(v, min, max); set(v); box.Text = v.ToString(); } else box.Text = value.ToString(); };
            row.Children.Add(box);
            return row;
        }

        body.Children.Add(Check("This character leads a Character Kit (a creature of parts)", kit.Enabled, v => { kit.Enabled = v; ShowKitTab(character); }));
        body.Children.Add(Note("Only this character is placed on a map; its parts appear with it and move as set below. Each one placed is its own creature."));
        if (kit.Enabled)
        {
            body.Children.Add(Head("The body that follows its trail (the Snake game)"));
            body.Children.Add(Number("Parts following the trail (0: none)", kit.TrailLength, 0, 40, v => kit.TrailLength = v));
            body.Children.Add(Check("Never steps back into its neck or across its own body", kit.NoReverse, v => kit.NoReverse = v, "As a real snake: to turn round it must circle in a wide arc."));
            body.Children.Add(Check("Its AI brings the leader (the head) beside its target before striking", kit.HeadSeeks, v => kit.HeadSeeks = v));

            body.Children.Add(Head("The trail's pictures"));
            body.Children.Add(Note("Each segment shows the picture its neighbours ask for: the head facing its way, straight pieces, corners, and the tail pointing back. 'Fill from a folder' picks them by their names (head, bite, tail, extension/straight, curve; up/north, right/east, down/south, left/west)."));
            var fill = new WrapPanel { Margin = new Thickness(0, 0, 0, 6) };
            var folders = new ComboBox { Width = 220, ItemsSource = _sprites.Groups.Select(g => g.Name).ToList() };
            var fillButton = new Button { Content = "Fill from this folder", Padding = new Thickness(8, 2, 8, 2), Margin = new Thickness(6, 0, 0, 0) };
            fillButton.Click += (_, _) =>
            {
                if (folders.SelectedItem is not string groupName) return;
                int n = FillTrailLooks(kit.TrailLooks, groupName);
                MessageBox.Show(this, $"{n} of 18 pictures found in \"{groupName}\".", "Character Kit");
                ShowKitTab(character);
            };
            fill.Children.Add(folders); fill.Children.Add(fillButton);
            body.Children.Add(fill);
            var L = kit.TrailLooks;
            void Row(string title, (string Label, SpriteLink Link)[] links)
            {
                body.Children.Add(new TextBlock { Text = title, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 6, 0, 2) });
                var row = new WrapPanel();
                foreach (var (label, link) in links) row.Children.Add(KitSpritePicker(label, link));
                body.Children.Add(row);
            }
            Row("Head", new[] { ("North", L.HeadNorth), ("East", L.HeadEast), ("South", L.HeadSouth), ("West", L.HeadWest) });
            Row("Striking (bite)", new[] { ("North", L.AttackNorth), ("East", L.AttackEast), ("South", L.AttackSouth), ("West", L.AttackWest) });
            Row("Body: straight", new[] { ("Up / down", L.StraightVertical), ("Left / right", L.StraightHorizontal) });
            Row("Body: corners (the two sides it joins)", new[] { ("Up + right", L.CornerNorthEast), ("Up + left", L.CornerNorthWest), ("Down + right", L.CornerSouthEast), ("Down + left", L.CornerSouthWest) });
            Row("Tail (the side it joins the body)", new[] { ("North", L.TailNorth), ("East", L.TailEast), ("South", L.TailSouth), ("West", L.TailWest) });

            body.Children.Add(Head("Its parts in a fight"));
            body.Children.Add(Number("A blow to a part: % to the leader's hit points", kit.DamageToLeader, 0, 100, v => kit.DamageToLeader = v));
            body.Children.Add(Check("Parts can be attacked", kit.PartsCanBeHit, v => kit.PartsCanBeHit = v));
            body.Children.Add(Check("Parts block the way", kit.PartsBlock, v => kit.PartsBlock = v));
            body.Children.Add(Check("The leader destroyed: every part goes with it", kit.LeaderDeathEndsAll, v => kit.LeaderDeathEndsAll = v));
            body.Children.Add(Note("Its stats, hit points and attack (poison...) are this character's own - set them on the other tabs (the Silver Serpent: STR 60, DEX 21, INT 8, 200 HP, armour 15, a 60-damage poisonous bite)."));
        }
        _kitTab.Content = new ScrollViewer { Content = body, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
    }

    private FrameworkElement KitSpritePicker(string label, SpriteLink link)
    {
        var panel = new StackPanel { Margin = new Thickness(0, 0, 8, 4) };
        panel.Children.Add(new TextBlock { Text = label, Foreground = Brushes.DimGray });
        var choices = new List<string> { "(none)" };
        foreach (var g in _sprites.Groups) foreach (var s in g.Sprites) choices.Add($"{g.Name} / {s.Name}");
        var combo = new ComboBox { Width = 210, ItemsSource = choices, SelectedItem = link.SpriteName.Length > 0 ? $"{link.SpriteGroup} / {link.SpriteName}" : "(none)" };
        if (combo.SelectedItem is null) combo.SelectedIndex = 0;
        combo.SelectionChanged += (_, _) =>
        {
            if (combo.SelectedItem is not string pick || pick == "(none)") { link.SpriteGroup = ""; link.SpriteName = ""; return; }
            int at = pick.IndexOf(" / ", StringComparison.Ordinal);
            link.SpriteGroup = pick[..at]; link.SpriteName = pick[(at + 3)..];
        };
        panel.Children.Add(combo);
        return panel;
    }

    /// <summary>How much of the picture's ink touches each edge (the middle half of each) - which sides it joins.</summary>
    private static (int Top, int Bottom, int Left, int Right)? EdgesOf(SpriteEntry sprite)
    {
        string? file = sprite.Frames.FirstOrDefault()?.FilePath;
        if (string.IsNullOrEmpty(file) || !System.IO.File.Exists(file)) return null;
        try
        {
            var img = new System.Windows.Media.Imaging.BitmapImage();
            img.BeginInit(); img.CacheOption = System.Windows.Media.Imaging.BitmapCacheOption.OnLoad; img.UriSource = new Uri(System.IO.Path.GetFullPath(file)); img.EndInit();
            var conv = new System.Windows.Media.Imaging.FormatConvertedBitmap(img, PixelFormats.Bgra32, null, 0);
            int w = conv.PixelWidth, h = conv.PixelHeight;
            var px = new byte[w * h * 4];
            conv.CopyPixels(px, w * 4, 0);
            bool Ink(int x, int y) => px[(y * w + x) * 4 + 3] > 100;
            int t = 0, b = 0, l = 0, r = 0;
            for (int i = w / 4; i < w - w / 4; i++) { if (Ink(i, 0) || Ink(i, 1)) t++; if (Ink(i, h - 1) || Ink(i, h - 2)) b++; }
            for (int i = h / 4; i < h - h / 4; i++) { if (Ink(0, i) || Ink(1, i)) l++; if (Ink(w - 1, i) || Ink(w - 2, i)) r++; }
            return (t, b, l, r);
        }
        catch { return null; }
    }

    /// <summary>The trail's pictures picked from a folder by their names - head / bite / tail / straight (extension) / curve, and the way
    /// each faces (up north, right east, down south, left west; a head with no way is North). The number found.</summary>
    private int FillTrailLooks(KitTrailLooks L, string groupName)
    {
        var group = _sprites.Groups.FirstOrDefault(g => g.Name == groupName);
        if (group is null) return 0;
        int found = 0;
        foreach (var s in group.Sprites)
        {
            string n = s.Name.ToLowerInvariant().Replace("-", "_").Replace(" ", "_");
            bool Has(params string[] w) => w.Any(n.Contains);
            int dir = Has("up", "north", "top_") && !Has("curve") ? 0 : Has("right", "east") && !Has("curve") ? 1 : Has("down", "south") && !Has("curve") ? 2 : Has("left", "west") && !Has("curve") ? 3 : -1;
            SpriteLink? target = null;
            if (Has("bite", "attack", "strike")) target = dir switch { 1 => L.AttackEast, 2 => L.AttackSouth, 3 => L.AttackWest, _ => L.AttackNorth };
            else if (Has("head")) target = dir switch { 1 => L.HeadEast, 2 => L.HeadSouth, 3 => L.HeadWest, _ => L.HeadNorth };
            else if (EdgesOf(s) is { } e && (Has("tail", "curve", "corner", "turn", "extension", "straight", "body", "segment")))
            {
                // (b1153) the picture itself says which sides it joins - names differ from artist to artist (the user's
                // "top_left_curve" joins up and right): the body's pixels along each edge
                var sides = new[] { ("N", e.Top), ("S", e.Bottom), ("W", e.Left), ("E", e.Right) }.OrderByDescending(x => x.Item2).ToList();
                if (Has("tail"))
                    target = sides[0].Item1 switch { "E" => L.TailEast, "S" => L.TailSouth, "W" => L.TailWest, _ => L.TailNorth }; // (the side it joins the body)
                else if (sides[1].Item2 >= 3 && !(sides[0].Item1 + sides[1].Item1 is "NS" or "SN" or "EW" or "WE"))
                {
                    string pair = string.Concat(new[] { sides[0].Item1, sides[1].Item1 }.OrderBy(c => "NSEW".IndexOf(c)));
                    target = pair switch { "NE" => L.CornerNorthEast, "NW" => L.CornerNorthWest, "SE" => L.CornerSouthEast, _ => L.CornerSouthWest };
                }
                else target = sides[0].Item1 is "N" or "S" ? L.StraightVertical : L.StraightHorizontal;
            }
            if (target is null) continue;
            target.SpriteGroup = group.Name; target.SpriteName = s.Name; found++;
        }
        return found;
    }
}
