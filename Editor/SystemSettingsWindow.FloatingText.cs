using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// System Settings > Floating Text (Ultima 6 only - b1137, the user 2026-12-30): Ultima 6 has no floating text; only a HUD with
/// no text area floats the lines over heads. This tab appears after an F5 test of such a HUD (Windows, or an emulator closed),
/// and goes again after a test with a text area. Its font, colour and size are used by every platform.
/// </summary>
public partial class SystemSettingsWindow
{
    private UIElement BuildFloatingTextTab()
    {
        var u6 = _settings.Ultima6;
        var panel = new StackPanel { Margin = new Thickness(10) };
        panel.Children.Add(new TextBlock { Text = "Floating text", FontWeight = FontWeights.Bold, FontSize = 14, Margin = new Thickness(0, 0, 0, 4) });
        panel.Children.Add(new TextBlock { TextWrapping = TextWrapping.Wrap, MaxWidth = 600, Margin = new Thickness(0, 0, 0, 10), Opacity = 0.8,
            Text = "Your HUD has no text area, so the characters' lines (Verbose, barks, spell words) float over their heads - on Windows, the Apple IIgs, " +
                   "the MEGA65 and the C player. Everything else plays as normal. Add a text area to the HUD and, after your next F5 test, this tab goes away." });

        // Font: the InGameFont, a Sprite Editor font, or a standard font
        var fonts = new List<(string Label, string Value)> { ("InGameFont (the game's own)", "") };
        foreach (var f in _sprites.Groups.Where(g => g.Name == SpriteDatabase.FontsGroupName).SelectMany(g => g.Sprites).Where(s => s.Name != SpriteDatabase.InGameFontName))
            fonts.Add(($"Sprite Editor font: {f.Name}", f.Name));
        foreach (var std in new[] { "Segoe UI", "Arial", "Courier New", "Times New Roman", "Consolas", "Georgia" }) fonts.Add(($"Standard font: {std}", "std:" + std));
        var font = new ComboBox { Width = 320, HorizontalAlignment = HorizontalAlignment.Left, ItemsSource = fonts.Select(f => f.Label).ToList() };
        font.SelectedIndex = Math.Max(0, fonts.FindIndex(f => f.Value == u6.FloatingFont));
        font.SelectionChanged += (_, _) => { if (font.SelectedIndex >= 0) u6.FloatingFont = fonts[font.SelectedIndex].Value; };
        panel.Children.Add(Row("Font", font));

        // Colour
        var colour = new TextBox { Width = 90, Text = u6.FloatingColor, ToolTip = "#RRGGBB - empty: the font's own colour (a standard font: white)" };
        var swatch = new Border { Width = 22, Height = 18, Margin = new Thickness(6, 0, 0, 0), BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1) };
        void Show() { try { swatch.Background = colour.Text.Trim().Length > 0 ? new SolidColorBrush((Color)ColorConverter.ConvertFromString(colour.Text.Trim())) : Brushes.Transparent; } catch { swatch.Background = Brushes.Transparent; } }
        colour.TextChanged += (_, _) => { u6.FloatingColor = colour.Text.Trim(); Show(); };
        Show();
        var colourRow = new StackPanel { Orientation = Orientation.Horizontal };
        colourRow.Children.Add(colour);
        colourRow.Children.Add(swatch);
        panel.Children.Add(Row("Colour", colourRow));

        // Size
        var size = new TextBox { Width = 60, Text = u6.FloatingSize > 0 ? u6.FloatingSize.ToString() : "", ToolTip = "Pixels high - empty: the font's own size" };
        size.LostFocus += (_, _) => { u6.FloatingSize = int.TryParse(size.Text.Trim(), out int v) ? Math.Clamp(v, 0, 64) : 0; size.Text = u6.FloatingSize > 0 ? u6.FloatingSize.ToString() : ""; };
        panel.Children.Add(Row("Size", size));
        return new ScrollViewer { Content = panel, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };

        static UIElement Row(string label, UIElement editor)
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 4, 0, 4) };
            row.Children.Add(new TextBlock { Text = label, Width = 70, VerticalAlignment = VerticalAlignment.Center });
            row.Children.Add(editor);
            return row;
        }
    }
}
