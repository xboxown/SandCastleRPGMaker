// Ultima 6 engine (U6GameWindow) - copied from the Ultima 7 engine (GameTestWindow, build 523) and changed for Ultima 6 here only.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// In-game text in the game's own graphical font (Sprite Editor > Fonts >
/// InGameFont), drawn plain over the world the way Exult draws its
/// identify text. Until that font has glyphs, the old system-font labels
/// are used so nothing goes blank.
/// </summary>
public partial class U6GameWindow
{
    private SpriteFont? InGameFont => SpriteFont.For(_sprites, SpriteDatabase.InGameFontName);

    /// <summary>A label element for in-game text: the InGameFont picture, or the old boxed system-font label as a fallback.</summary>
    /// <summary>A bark's language font for the label being made (Show Bark's Language, not understood); null: the InGameFont.</summary>
    private string? _barkFont;

    private FrameworkElement GameTextLabel(string text)
    {
        var font = _barkFont is { } bf ? SpriteFont.For(_sprites, bf) ?? InGameFont : InGameFont;
        if (font?.RenderText(text) is { } bitmap)
        {
            var image = new Image { Source = bitmap, Width = bitmap.PixelWidth, Height = bitmap.PixelHeight, Stretch = Stretch.None, IsHitTestVisible = false, SnapsToDevicePixels = true };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            return image;
        }
        return new TextBlock
        {
            Text = text,
            Foreground = Brushes.White,
            Background = new SolidColorBrush(Color.FromArgb(200, 0, 0, 0)),
            Padding = new Thickness(4, 2, 4, 2),
            IsHitTestVisible = false,
            FontSize = 12
        };
    }

    /// <summary>A floating line (a HUD with no text area - b1137): System Settings > Floating Text's font, colour and size;
    /// not set, the game's own (GameTextLabel).</summary>
    private FrameworkElement FloatingLabel(string text)
    {
        var u6 = _systemSettings.Ultima6;
        Brush? tint = null;
        try { if (u6.FloatingColor.Trim().Length > 0) tint = new SolidColorBrush((Color)ColorConverter.ConvertFromString(u6.FloatingColor.Trim())); } catch { }
        if (u6.FloatingFont.StartsWith("std:"))
            return new TextBlock { Text = text, Foreground = tint ?? Brushes.White, FontFamily = new FontFamily(u6.FloatingFont[4..]), FontSize = u6.FloatingSize > 0 ? u6.FloatingSize : 12,
                Background = new SolidColorBrush(Color.FromArgb(160, 0, 0, 0)), Padding = new Thickness(3, 1, 3, 1), IsHitTestVisible = false };
        if (u6.FloatingFont.Length == 0 && tint is null && u6.FloatingSize <= 0) return GameTextLabel(text);
        var font = (u6.FloatingFont.Length > 0 ? SpriteFont.For(_sprites, u6.FloatingFont) : null) ?? InGameFont;
        int scale = 1;
        if (font is not null && u6.FloatingSize > 0 && font.RenderText("A") is { PixelHeight: > 0 } a) scale = Math.Clamp((int)Math.Round(u6.FloatingSize / (double)a.PixelHeight), 1, 4);
        if (font?.RenderText(text, scale, tint) is { } bitmap)
        {
            var image = new Image { Source = bitmap, Width = bitmap.PixelWidth, Height = bitmap.PixelHeight, Stretch = Stretch.None, IsHitTestVisible = false, SnapsToDevicePixels = true };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            return image;
        }
        return GameTextLabel(text);
    }

    /// <summary>The world's identify label: the font picture when there is one, otherwise the plain text label. Returns the element now showing.</summary>
    private FrameworkElement SetIdentifyText(string text)
    {
        if (InGameFont?.RenderText(text) is { } bitmap)
        {
            IdentifyFontImage.Source = bitmap;
            IdentifyFontImage.Width = bitmap.PixelWidth;
            IdentifyFontImage.Height = bitmap.PixelHeight;
            IdentifyLabel.Visibility = Visibility.Collapsed;
            return IdentifyFontImage;
        }
        IdentifyLabel.Text = text;
        IdentifyFontImage.Visibility = Visibility.Collapsed;
        return IdentifyLabel;
    }
}
