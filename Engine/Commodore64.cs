namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Ultima 5 Commodore 64 mode (ultima5.txt C1-C6, the user: a mode of its own, the editor kept inside what a C64 can do - its
/// 16-colour palette, smaller maps, sprite sizes; built on a D81 only, married to the 1581 drive). These are the limits the editor
/// keeps a project inside: the Sprite Editor paints only with the C64's 16 colours (anything else is refused or turned into the
/// nearest), maps are made no bigger than these, and Tools > Commodore 64 Check lists whatever doesn't fit.
/// </summary>
public static class Commodore64Limits
{
    /// <summary>The VIC-II's 16 colours (Pepto's measured PAL palette, VICE's): black, white, red, cyan, purple, green, blue,
    /// yellow, orange, brown, light red, dark grey, grey, light green, light blue, light grey.</summary>
    public static readonly uint[] Palette =
    {
        0x000000, 0xFFFFFF, 0x68372B, 0x70A4B2, 0x6F3D86, 0x588D43, 0x352879, 0xB8C76F,
        0x6F4F25, 0x433900, 0x9A6759, 0x444444, 0x6C6C6C, 0x9AD284, 0x6C5EB5, 0x959595
    };
    public static readonly string[] ColourNames =
    {
        "Black", "White", "Red", "Cyan", "Purple", "Green", "Blue", "Yellow",
        "Orange", "Brown", "Light red", "Dark grey", "Grey", "Light green", "Light blue", "Light grey"
    };

    public const int Colors = 16;
    public const int ScreenWidth = 320, ScreenHeight = 200;
    /// <summary>Tiles: 16 x 16, drawn in multicolour - each 8 x 8 quarter at most 3 colours and the background.</summary>
    public const int TileSize = 16;
    public const int ColoursPerCell = 4;
    /// <summary>Different tiles in a game (each 4 character cells).</summary>
    public const int MaxTiles = 256;
    /// <summary>Smaller than the Apple IIgs's 256 x 256 (the user: the C64 editor more limited in map size); maps are read from the
    /// disk a piece at a time.</summary>
    public const int MaxMapWidth = 128, MaxMapHeight = 128;
    public const int MaxMaps = 32;
    /// <summary>A character's or an object's picture: one tile, 16 x 16.</summary>
    public const int MaxSpriteWidth = 16, MaxSpriteHeight = 16;
    public const int MaxCharactersPerMap = 32;
    public const int MaxObjectsPerMap = 256;
    /// <summary>A D81: 80 tracks x 40 sectors x 256 bytes.</summary>
    public const int DiskBytes = 80 * 40 * 256;

    /// <summary>The nearest of the 16 (by eye: green weighs most).</summary>
    public static int NearestIndex(byte r, byte g, byte b)
    {
        int best = 0;
        long bestD = long.MaxValue;
        for (int i = 0; i < Palette.Length; i++)
        {
            int pr = (int)(Palette[i] >> 16) & 255, pg = (int)(Palette[i] >> 8) & 255, pb = (int)Palette[i] & 255;
            long d = 3L * (r - pr) * (r - pr) + 4L * (g - pg) * (g - pg) + 2L * (b - pb) * (b - pb);
            if (d < bestD) { bestD = d; best = i; }
        }
        return best;
    }

    public static bool IsPaletteColour(byte r, byte g, byte b) => Array.IndexOf(Palette, ((uint)r << 16) | ((uint)g << 8) | b) >= 0;
}
