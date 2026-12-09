// Ultima 6 / 5 stacks (issues.odt 2026-12-08): a stack is its one look with how many under it in tiny digits - Ultima 6's, Savage
// Empire's and Martian Dreams' way, not Ultima 7's bundle pictures. The digits are the maker's (Sprite Editor > Fonts > "Quantity
// Digits": 10 frames, 0 to 9, each exactly Width x Height pixels) or, without that sprite, these built-in ones.
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public static class U6QuantityDigits
{
    public const string SpriteName = "Quantity Digits";
    public const int Width = 3, Height = 5;
    /// <summary>The most one stack may hold (Object Editor > Bundle): three digits.</summary>
    public const int MostInAStack = 999;

    // 3 x 5 digits, a row a byte (bit 2 = left).
    private static readonly byte[][] Builtin =
    {
        new byte[] { 7, 5, 5, 5, 7 }, new byte[] { 2, 6, 2, 2, 7 }, new byte[] { 7, 1, 7, 4, 7 }, new byte[] { 7, 1, 3, 1, 7 }, new byte[] { 5, 5, 7, 1, 1 },
        new byte[] { 7, 4, 7, 1, 7 }, new byte[] { 7, 4, 7, 5, 7 }, new byte[] { 7, 1, 1, 2, 2 }, new byte[] { 7, 5, 7, 5, 7 }, new byte[] { 7, 5, 7, 1, 7 }
    };

    /// <summary>The sprite of the maker's digits (Fonts folder), if it is there and right: 10 frames.</summary>
    public static SpriteEntry? Sprite(SpriteDatabase sprites) =>
        sprites.Groups.FirstOrDefault(g => g.Name == "Fonts")?.Sprites.FirstOrDefault(s => s.Name == SpriteName) is { Frames.Count: >= 10 } s ? s : null;

    /// <summary>Why a frame can't be one of the digits (wrong size), or null - the Sprite Editor refuses it.</summary>
    public static string? Problem(int pixelWidth, int pixelHeight) =>
        pixelWidth == Width && pixelHeight == Height ? null
        : $"\"{SpriteName}\" digits are exactly {Width} x {Height} pixels each (this one is {pixelWidth} x {pixelHeight}): three of them fit under a 16-pixel thing, as Ultima 6's.";

    /// <summary>One digit, 6 x 7: the digit at 1,1 (3 x 5), a dark outline round it - the Apple IIgs's (qty.s).</summary>
    public static uint[] DigitPixels(int d, SpriteDatabase sprites, uint white = 0xFFFFFFFFu)
    {
        var own = Sprite(sprites);
        var f = own is null ? null : LoadPixels(own.Frames[d].FilePath);
        var px = new uint[6 * 7];
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++)
            {
                uint c = f is not null ? f.Pixels[Math.Min(y, f.H - 1) * f.W + Math.Min(x, f.W - 1)] : (Builtin[d][y] >> (Width - 1 - x) & 1) != 0 ? white : 0;
                if ((c >> 24) != 0) px[(y + 1) * 6 + x + 1] = c | 0xFF000000u;
            }
        var outlined = (uint[])px.Clone();
        for (int y = 0; y < 7; y++)
            for (int x = 0; x < 6; x++)
            {
                if ((px[y * 6 + x] >> 24) != 0) continue;
                for (int dy = -1; dy <= 1; dy++)
                    for (int dx = -1; dx <= 1; dx++)
                    {
                        int nx = x + dx, ny = y + dy;
                        if (nx >= 0 && ny >= 0 && nx < 6 && ny < 7 && (px[ny * 6 + nx] >> 24) != 0) outlined[y * 6 + x] = 0xFF101010u;
                    }
            }
        return outlined;
    }

    /// <summary>The number drawn (white on a dark outline), one pixel between digits; null for 1 or less.</summary>
    /// <summary>The built-in digits pulse (the user, 2026-12-08): white, light grey, grey, light grey - a second round, a quarter each.
    /// The maker's own Quantity Digits stay as drawn.</summary>
    public static readonly uint[] PulseShades = { 0xFFFFFFFFu, 0xFFCCCCCCu, 0xFF999999u, 0xFFCCCCCCu };

    /// <summary>The number's image pulsing (built-in digits only): its four shades in turn, for ever.</summary>
    public static void Pulse(System.Windows.Controls.Image number, int quantity, SpriteDatabase sprites)
    {
        if (Sprite(sprites) is not null || quantity <= 1) return;
        var anim = new System.Windows.Media.Animation.ObjectAnimationUsingKeyFrames { Duration = TimeSpan.FromSeconds(1), RepeatBehavior = System.Windows.Media.Animation.RepeatBehavior.Forever };
        for (int i = 0; i < PulseShades.Length; i++)
            anim.KeyFrames.Add(new System.Windows.Media.Animation.DiscreteObjectKeyFrame(Picture(quantity, sprites, PulseShades[i]), System.Windows.Media.Animation.KeyTime.FromTimeSpan(TimeSpan.FromSeconds(i * 0.25))));
        number.BeginAnimation(System.Windows.Controls.Image.SourceProperty, anim);
    }

    public static BitmapSource? Picture(int quantity, SpriteDatabase sprites, uint white = 0xFFFFFFFFu)
    {
        if (quantity <= 1) return null;
        string text = Math.Min(quantity, MostInAStack).ToString();
        var own = Sprite(sprites);
        var frames = own is null ? null : Enumerable.Range(0, 10).Select(i => LoadPixels(own.Frames[i].FilePath)).ToArray();
        int w = text.Length * (Width + 1) + 1, h = Height + 2;
        var px = new uint[w * h];
        for (int n = 0; n < text.Length; n++)
        {
            int d = text[n] - '0', ox = 1 + n * (Width + 1);
            for (int y = 0; y < Height; y++)
                for (int x = 0; x < Width; x++)
                {
                    uint c;
                    if (frames?[d] is { } f) c = f.Pixels[Math.Min(y, f.H - 1) * f.W + Math.Min(x, f.W - 1)];
                    else c = (Builtin[d][y] >> (Width - 1 - x) & 1) != 0 ? white : 0;
                    if ((c >> 24) == 0) continue;
                    px[(y + 1) * w + ox + x] = c;
                }
        }
        // a dark outline round the digits, so they read on any ground
        var outlined = (uint[])px.Clone();
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                if ((px[y * w + x] >> 24) != 0) continue;
                bool near = false;
                for (int dy = -1; dy <= 1 && !near; dy++)
                    for (int dx = -1; dx <= 1 && !near; dx++)
                    {
                        int nx = x + dx, ny = y + dy;
                        if (nx >= 0 && ny >= 0 && nx < w && ny < h && (px[ny * w + nx] >> 24) != 0) near = true;
                    }
                if (near) outlined[y * w + x] = 0xFF000000u;
            }
        var bitmap = BitmapSource.Create(w, h, 96, 96, PixelFormats.Bgra32, null, outlined, w * 4);
        bitmap.Freeze();
        return bitmap;
    }

    private sealed record Px(uint[] Pixels, int W, int H);

    private static Px? LoadPixels(string path)
    {
        try
        {
            if (!System.IO.File.Exists(path)) return null;
            var decoder = BitmapDecoder.Create(new Uri(path), BitmapCreateOptions.PreservePixelFormat, BitmapCacheOption.OnLoad);
            var conv = new FormatConvertedBitmap(decoder.Frames[0], PixelFormats.Bgra32, null, 0);
            var data = new uint[conv.PixelWidth * conv.PixelHeight];
            conv.CopyPixels(data, conv.PixelWidth * 4, 0);
            return new Px(data, conv.PixelWidth, conv.PixelHeight);
        }
        catch { return null; }
    }
}
