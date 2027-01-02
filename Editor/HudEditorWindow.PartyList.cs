// HUD Editor: the Party List piece (b1106, the user 2026-12-29) - one row per party member; the author lays the row out (drag the
// sprite, name, hit points and icon in its frame) and sets its colours: per ailment (a queue - the oldest shows till it ends) and
// for the hit points by health.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public sealed partial class HudEditorWindow
{
    private static readonly string[] PartyAilments = { "Poisoned", "Asleep", "Paralyzed", "Charmed", "Cursed", "Invisible", "Protected" };

    private static Brush PartyBrush(string hex, Brush fallback)
    {
        try { return hex.Length > 0 ? new SolidColorBrush((Color)ColorConverter.ConvertFromString(hex)) : fallback; } catch { return fallback; }
    }

    /// <summary>The Party List's settings in the HUD Editor's right-hand panel.</summary>
    private void BuildPartyListProps(HudPiece piece)
    {
        var p = piece.Party;
        _props.Children.Add(Note("One row for each party member (party only): their animated sprite, name and hit points. Drag the parts in the row's frame below to lay it out. "
            + "Ailments: the name's colour and a little icon for each - when several are on, the oldest shows until it ends, then the next. "
            + "More members than rows: the up / down arrows scroll it (the mouse wheel over it too)."));
        TextBox Num(int value, Action<int> set)
        {
            var box = new TextBox { Width = 50, Text = value.ToString() };
            box.TextChanged += (_, _) => { if (int.TryParse(box.Text.Trim(), out int v)) { set(v); Redraw(); } };
            return box;
        }
        var sizes = new WrapPanel();
        sizes.Children.Add(Labeled("Rows shown", Num(p.Rows, v => p.Rows = Math.Clamp(v, 1, 12))));
        sizes.Children.Add(Labeled("Row height", Num(p.RowHeight, v => p.RowHeight = Math.Clamp(v, 8, 64))));
        _props.Children.Add(sizes);

        // The row's frame: drag what's in it.
        const double zoom = 3;
        var frame = new Canvas { Width = Math.Max(16, piece.Width) * zoom, Height = p.RowHeight * zoom, Background = new SolidColorBrush(Color.FromRgb(0x2A, 0x2A, 0x2A)), ClipToBounds = true, Margin = new Thickness(0, 4, 0, 4), HorizontalAlignment = HorizontalAlignment.Left };
        string? dragging = null;
        Point grab = default;
        void Part(string tag, string text, double w, double h, int x, int y, bool shown)
        {
            if (!shown) return;
            var box = new Border { Width = w * zoom, Height = h * zoom, BorderBrush = Brushes.Gold, BorderThickness = new Thickness(1), Background = new SolidColorBrush(Color.FromArgb(60, 255, 215, 0)), Tag = tag, Cursor = Cursors.SizeAll,
                Child = new TextBlock { Text = text, Foreground = Brushes.White, FontSize = 10, VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center }, ToolTip = $"{text} - drag to move" };
            Canvas.SetLeft(box, x * zoom);
            Canvas.SetTop(box, y * zoom);
            box.MouseLeftButtonDown += (_, e) => { dragging = tag; grab = e.GetPosition(box); box.CaptureMouse(); e.Handled = true; };
            frame.Children.Add(box);
        }
        void DrawFrame()
        {
            frame.Children.Clear();
            frame.Height = p.RowHeight * zoom;
            Part("sprite", "sprite", 16, 16, p.SpriteX, p.SpriteY, p.ShowSprite);
            Part("name", "Name", 48, 8, p.NameX, p.NameY, p.ShowName);
            Part("hp", "30/30", 32, 8, p.HpX, p.HpY, p.ShowHp);
            Part("icon", "icon", 8, 8, p.IconX, p.IconY, true);
        }
        frame.MouseMove += (_, e) =>
        {
            if (dragging is null || e.LeftButton != MouseButtonState.Pressed) return;
            var at = e.GetPosition(frame);
            int x = (int)Math.Round((at.X - grab.X) / zoom), y = (int)Math.Round((at.Y - grab.Y) / zoom);
            switch (dragging) { case "sprite": (p.SpriteX, p.SpriteY) = (x, y); break; case "name": (p.NameX, p.NameY) = (x, y); break; case "hp": (p.HpX, p.HpY) = (x, y); break; case "icon": (p.IconX, p.IconY) = (x, y); break; }
            DrawFrame();
        };
        frame.MouseLeftButtonUp += (_, _) => { dragging = null; Mouse.Capture(null); Redraw(); };
        _props.Children.Add(new TextBlock { Text = "One row (drag the parts):", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 6, 0, 0) });
        _props.Children.Add(frame);
        var shows = new WrapPanel();
        foreach (var (label, get, set) in new (string, Func<bool>, Action<bool>)[] { ("Sprite", () => p.ShowSprite, v => p.ShowSprite = v), ("Name", () => p.ShowName, v => p.ShowName = v), ("Hit points", () => p.ShowHp, v => p.ShowHp = v) })
        {
            var tick = new CheckBox { Content = label, IsChecked = get(), Margin = new Thickness(0, 0, 12, 0) };
            tick.Checked += (_, _) => { set(true); DrawFrame(); Redraw(); };
            tick.Unchecked += (_, _) => { set(false); DrawFrame(); Redraw(); };
            shows.Children.Add(tick);
        }
        _props.Children.Add(shows);
        var hpText = new TextBox { Width = 120, Text = p.HpText };
        hpText.TextChanged += (_, _) => p.HpText = hpText.Text;
        _props.Children.Add(Labeled("Hit points' words ({0} now, {1} the most)", hpText));
        _props.Children.Add(Labeled("Name colour, no ailment (None: the HUD's text colour)", ColourSwatch(p.NameColor, v => p.NameColor = v, "None")));

        // Ailments: colour + icon each.
        _props.Children.Add(new TextBlock { Text = "Ailments (the oldest shows till it ends, then the next):", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 6, 0, 0) });
        foreach (var ailment in PartyAilments)
        {
            var look = p.Ailments.FirstOrDefault(a => a.Ailment == ailment);
            var row = new WrapPanel { Margin = new Thickness(0, 2, 0, 2) };
            row.Children.Add(new TextBlock { Text = ailment, Width = 80, VerticalAlignment = VerticalAlignment.Center });
            var colour = ColourSwatch(look?.Color ?? "", v => { look ??= AddLook(ailment); look.Color = v; }, "None");
            colour.ToolTip = "The name's colour while this ailment shows; None: unchanged";
            row.Children.Add(colour);
            row.Children.Add(SpritePicker("icon", look?.Icon ?? new SpriteLink(), link => { look ??= AddLook(ailment); look.Icon = link; }, 160));
            _props.Children.Add(row);
        }
        PartyAilmentLook AddLook(string ailment) { var l = new PartyAilmentLook { Ailment = ailment }; p.Ailments.Add(l); return l; }

        // Hit points' colours by health.
        _props.Children.Add(new TextBlock { Text = "Hit points' colour (below the percent; the lowest that fits wins):", FontWeight = FontWeights.Bold, Margin = new Thickness(0, 6, 0, 0) });
        var hpList = new StackPanel();
        void ShowHpColors()
        {
            hpList.Children.Clear();
            foreach (var hc in p.HpColors.ToList())
            {
                var c = hc;
                var row = new WrapPanel();
                row.Children.Add(new TextBlock { Text = "below", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 4, 0) });
                row.Children.Add(Num(c.BelowPercent, v => c.BelowPercent = Math.Clamp(v, 1, 100)));
                row.Children.Add(new TextBlock { Text = "%  colour", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(4, 0, 4, 0) });
                row.Children.Add(ColourSwatch(c.Color, v => c.Color = v, null));
                var remove = new Button { Content = "Remove", Margin = new Thickness(6, 0, 0, 0), Padding = new Thickness(6, 0, 6, 0) };
                remove.Click += (_, _) => { p.HpColors.Remove(c); ShowHpColors(); };
                row.Children.Add(remove);
                hpList.Children.Add(row);
            }
            var add = new Button { Content = "Add a colour", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(0, 2, 0, 0) };
            add.Click += (_, _) => { p.HpColors.Add(new PartyHpColor { BelowPercent = 75, Color = "#FFFFFFFF" }); ShowHpColors(); };
            hpList.Children.Add(add);
        }
        ShowHpColors();
        _props.Children.Add(hpList);
        _props.Children.Add(SpritePicker("Up arrow (more above)", p.UpArrow, link => { p.UpArrow = link; Redraw(); }));
        _props.Children.Add(SpritePicker("Down arrow (more below)", p.DownArrow, link => { p.DownArrow = link; Redraw(); }));
        DrawFrame();
    }

    /// <summary>The Party List on the HUD Editor's canvas: its rows, outlined.</summary>
    private FrameworkElement PartyListPreview(HudPiece piece, double w, double h, double z)
    {
        var holder = new Canvas { Width = w, Height = h };
        var p = piece.Party;
        for (int r = 0; r < p.Rows; r++)
        {
            var row = new Rectangle { Width = w, Height = p.RowHeight * z, Stroke = Brushes.Orange, StrokeDashArray = new DoubleCollection { 2, 2 }, StrokeThickness = 1 };
            Canvas.SetTop(row, r * p.RowHeight * z);
            holder.Children.Add(row);
            if (p.ShowName) { var t = new TextBlock { Text = $"Member {r + 1}", Foreground = Brushes.Orange, FontSize = 8 * z * 0.9 }; Canvas.SetLeft(t, p.NameX * z); Canvas.SetTop(t, (r * p.RowHeight + p.NameY) * z); holder.Children.Add(t); }
            if (p.ShowHp) { var t = new TextBlock { Text = string.Format(p.HpText.Length > 0 ? p.HpText : "{0}/{1}", 30, 30), Foreground = Brushes.Orange, FontSize = 8 * z * 0.9 }; Canvas.SetLeft(t, p.HpX * z); Canvas.SetTop(t, (r * p.RowHeight + p.HpY) * z); holder.Children.Add(t); }
            if (p.ShowSprite) { var s = new Rectangle { Width = 16 * z, Height = 16 * z, Stroke = Brushes.Orange, StrokeThickness = 1 }; Canvas.SetLeft(s, p.SpriteX * z); Canvas.SetTop(s, (r * p.RowHeight + p.SpriteY) * z); holder.Children.Add(s); }
        }
        return holder;
    }

    /// <summary>A colour as the Sprite Editor picks it (b1193 - the user: no typing #RRGGBB): a swatch opening the colour window, its
    /// transparency too (stored #AARRGGBB); clearLabel: a button that empties it (null: none).</summary>
    private FrameworkElement ColourSwatch(string current, Action<string> set, string? clearLabel)
    {
        var row = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
        var checker = new DrawingBrush { TileMode = TileMode.Tile, Viewport = new Rect(0, 0, 8, 8), ViewportUnits = BrushMappingMode.Absolute,
            Drawing = new GeometryDrawing(Brushes.LightGray, null, new GeometryGroup { Children = { new RectangleGeometry(new Rect(0, 0, 4, 4)), new RectangleGeometry(new Rect(4, 4, 4, 4)) } }) };
        var under = new Border { Width = 40, Height = 20, Background = checker, BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1) };
        var swatch = new Button { Width = 38, Height = 18, BorderThickness = new Thickness(0), ToolTip = "Click: pick the colour (and how see-through)" };
        under.Child = swatch;
        string value = current;
        static Color? Parse(string hex) { try { return hex.Length > 0 ? (Color)ColorConverter.ConvertFromString(hex) : null; } catch { return null; } }
        void Show() => swatch.Background = Parse(value) is Color c ? new SolidColorBrush(c) : Brushes.Transparent;
        swatch.Click += (_, _) =>
        {
            var picker = new ColorPickerWindow(Parse(value) ?? Colors.White) { Owner = this };
            if (picker.ShowDialog() != true) return;
            var c = picker.Result;
            value = $"#{c.A:X2}{c.R:X2}{c.G:X2}{c.B:X2}";
            set(value);
            Show();
            Redraw();
        };
        Show();
        row.Children.Add(under);
        if (clearLabel is not null)
        {
            var clear = new Button { Content = clearLabel, Padding = new Thickness(6, 0, 6, 0), Margin = new Thickness(4, 0, 0, 0) };
            clear.Click += (_, _) => { value = ""; set(""); Show(); Redraw(); };
            row.Children.Add(clear);
        }
        return row;
    }
}
