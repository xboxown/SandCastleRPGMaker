using System.Runtime.CompilerServices;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>A picture as pixels (BGRA, one int each).</summary>
public sealed record DungeonTex(int W, int H, int[] Px);

/// <summary>The pictures a 3D dungeon is drawn with - the wall slots (wall, door, overlay in one), the map's tiles, the ceiling - kept as
/// pixels once made. The game and the editor's preview each have their own.</summary>
public sealed class DungeonPictures
{
    private readonly SpriteDatabase _sprites;
    private readonly Func<int, BitmapSource?> _tile;
    private readonly Func<int, DungeonWallSlot?> _slot;
    private readonly ConditionalWeakTable<BitmapSource, DungeonTex> _ofPicture = new();
    private readonly Dictionary<int, DungeonTex?> _slots = new(), _tiles = new();
    private readonly Dictionary<string, DungeonTex?> _links = new();

    public DungeonPictures(SpriteDatabase sprites, Func<int, BitmapSource?> tile, Func<int, DungeonWallSlot?> slot)
    {
        _sprites = sprites;
        _tile = tile;
        _slot = slot;
    }

    public DungeonWallSlot? Slot(int slot) => slot <= 0 ? null : _slot(slot);

    /// <summary>Forget the pictures made (a slot or a tile changed in the editor).</summary>
    public void Forget() { _slots.Clear(); _tiles.Clear(); _links.Clear(); }

    public DungeonTex? Of(BitmapSource? picture)
    {
        if (picture is null) return null;
        if (_ofPicture.TryGetValue(picture, out var t)) return t;
        try
        {
            BitmapSource bgra = picture.Format == PixelFormats.Bgra32 ? picture : new FormatConvertedBitmap(picture, PixelFormats.Bgra32, null, 0);
            int w = bgra.PixelWidth, h = bgra.PixelHeight;
            if (w <= 0 || h <= 0) return null;
            var px = new int[w * h];
            bgra.CopyPixels(px, w * 4, 0);
            t = new DungeonTex(w, h, px);
            _ofPicture.AddOrUpdate(picture, t);
            return t;
        }
        catch { return null; }
    }

    /// <summary>A sprite's first frame.</summary>
    public DungeonTex? Of(SpriteLink link)
    {
        if (!link.IsSet) return null;
        string key = link.SpriteGroup + "/" + link.SpriteName;
        if (_links.TryGetValue(key, out var cached)) return cached;
        var sprite = _sprites.Groups.FirstOrDefault(g => g.Name == link.SpriteGroup)?.Sprites.FirstOrDefault(s => s.Name == link.SpriteName)
                     ?? _sprites.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == link.SpriteName);
        string path = sprite is null ? "" : sprite.Frames.Count > 0 ? sprite.Frames[0].FilePath : sprite.FilePath;
        var made = Of(FrameCache.Get(path));
        _links[key] = made;
        return made;
    }

    public DungeonTex? Tile(int tile)
    {
        if (_tiles.TryGetValue(tile, out var t)) return t;
        t = Of(_tile(tile));
        _tiles[tile] = t;
        return t;
    }

    /// <summary>A slot's picture: its wall, the door over it, the overlay over both - one picture, the size of the first of them.</summary>
    public DungeonTex? SlotPicture(int slot)
    {
        if (_slots.TryGetValue(slot, out var cached)) return cached;
        DungeonTex? made = null;
        if (Slot(slot) is { } s)
        {
            var layers = new[] { s.Wall, s.Door, s.Overlay }.Select(Of).Where(t => t is not null).Cast<DungeonTex>().ToList();
            if (layers.Count > 0)
            {
                var size = layers[0];
                var px = new int[size.W * size.H];
                foreach (var layer in layers)
                    for (int y = 0; y < size.H; y++)
                        for (int x = 0; x < size.W; x++)
                        {
                            int c = layer.Px[(y * layer.H / size.H) * layer.W + x * layer.W / size.W];
                            if (((c >>> 24) & 255) >= 128) px[y * size.W + x] = c | unchecked((int)0xFF000000);
                        }
                made = new DungeonTex(size.W, size.H, px);
            }
            else if (s.Kind != DungeonObstruction.Open)
            {
                // No picture: a flat wall of the slot's colour, its edges a little darker (Ultima 5's dungeons).
                int c = DungeonRenderer.ParseColour(s.Colour, unchecked((int)0xFF808080));
                int dark = unchecked((int)0xFF000000) | ((((c >> 16) & 255) * 3 / 5) << 16) | ((((c >> 8) & 255) * 3 / 5) << 8) | ((c & 255) * 3 / 5);
                var px = new int[16 * 16];
                for (int y = 0; y < 16; y++)
                    for (int x = 0; x < 16; x++)
                        px[y * 16 + x] = x == 0 || y == 0 || x == 15 || y == 15 ? dark : c;
                made = new DungeonTex(16, 16, px);
            }
        }
        _slots[slot] = made;
        return made;
    }
}

/// <summary>
/// Draws a 3D dungeon level from inside (Ultima 5's dungeons; ultima5.txt items 29-30): the ceiling and the floor square by square
/// (the floor: the map's own tile there), the walls by a ray for each column that goes square edge to square edge to the first wall
/// slot with a picture, then whatever stands in the squares, furthest first, each hidden behind nearer walls.
/// </summary>
public static class DungeonRenderer
{
    public static readonly (int Dx, int Dy, string Name)[] Ways = { (0, -1, "North"), (1, 0, "East"), (0, 1, "South"), (-1, 0, "West") };

    public static int ParseColour(string text, int fallback)
    {
        try { var c = (Color)ColorConverter.ConvertFromString(text); return (255 << 24) | (c.R << 16) | (c.G << 8) | c.B; }
        catch { return fallback; }
    }

    private static int Shade(int argb, double light)
    {
        if (light >= 0.999) return argb | unchecked((int)0xFF000000);
        int r = (int)(((argb >> 16) & 255) * light), g = (int)(((argb >> 8) & 255) * light), b = (int)((argb & 255) * light);
        return unchecked((int)0xFF000000) | (r << 16) | (g << 8) | b;
    }

    /// <param name="posX">The eye, in squares (the middle of a square: X + 0.5).</param>
    /// <param name="facing">0 north, 1 east, 2 south, 3 west.</param>
    /// <param name="standing">What stands in the squares: where (in squares), its picture, its height as a part of a wall's.</param>
    public static void Render(MapData map, Dictionary<long, int> edges, DungeonPictures pics, double posX, double posY, int facing, int w, int h,
        int[] px, double[] depth, IEnumerable<(double X, double Y, BitmapSource Picture, double Scale)> standing)
    {
        var look = map.DungeonLook;
        int ceilingColour = ParseColour(look.CeilingColour, unchecked((int)0xFF101018)), floorColour = ParseColour(look.FloorColour, unchecked((int)0xFF383028));
        double sight = Math.Max(1, look.SightSquares);
        double Light(double dist) => !look.Fade ? 1 : Math.Clamp(1.0 - dist / (sight + 0.5), 0.0, 1.0);
        int EdgeSlot(int x, int y, string side) => edges.GetValueOrDefault(DungeonWalls.Key(x, y, side));

        var face = Ways[((facing % 4) + 4) % 4];
        double dirX = face.Dx, dirY = face.Dy;
        double planeX = -dirY * 0.66 * w / h, planeY = dirX * 0.66 * w / h; // about 66 degrees across a square view

        // The ceiling and the floor.
        var ceiling = pics.Of(look.Ceiling);
        var ground = map.Layers.FirstOrDefault();
        int half = h / 2;
        for (int y = 0; y < h; y++)
        {
            bool floor = y >= half;
            int p = floor ? y - half : half - y - 1;
            double rowDist = 0.5 * h / (p + 0.5);
            double stepX = rowDist * (2 * planeX) / w, stepY = rowDist * (2 * planeY) / w;
            double fx = posX + rowDist * (dirX - planeX), fy = posY + rowDist * (dirY - planeY);
            double light = Light(rowDist);
            int row = y * w;
            for (int x = 0; x < w; x++, fx += stepX, fy += stepY)
            {
                int cx = (int)Math.Floor(fx), cy = (int)Math.Floor(fy);
                DungeonTex? t = null;
                if (!floor) t = ceiling;
                else if (look.FloorFromTiles && ground is not null && cx >= 0 && cy >= 0 && cx < map.Width && cy < map.Height && ground.GetTile(cx, cy, map.Width) is int tile and >= 0)
                    t = pics.Tile(tile);
                int colour = t is null ? (floor ? floorColour : ceilingColour)
                    : t.Px[Math.Clamp((int)((fy - cy) * t.H), 0, t.H - 1) * t.W + Math.Clamp((int)((fx - cx) * t.W), 0, t.W - 1)];
                px[row + x] = Shade(colour, light);
            }
        }

        // The walls.
        for (int x = 0; x < w; x++)
        {
            double camX = 2.0 * x / w - 1;
            double rayX = dirX + planeX * camX, rayY = dirY + planeY * camX;
            int mapX = (int)Math.Floor(posX), mapY = (int)Math.Floor(posY);
            double deltaX = rayX == 0 ? 1e30 : Math.Abs(1 / rayX), deltaY = rayY == 0 ? 1e30 : Math.Abs(1 / rayY);
            int stepX = rayX < 0 ? -1 : 1, stepY = rayY < 0 ? -1 : 1;
            double sideX = rayX < 0 ? (posX - mapX) * deltaX : (mapX + 1.0 - posX) * deltaX;
            double sideY = rayY < 0 ? (posY - mapY) * deltaY : (mapY + 1.0 - posY) * deltaY;
            double dist = sight + 1;
            DungeonTex? hit = null;
            double wallU = 0;
            bool hitNs = false;
            for (int guard = 0; guard < 512; guard++)
            {
                int slot;
                bool ns;
                double d;
                if (sideX < sideY)
                {
                    slot = EdgeSlot(stepX > 0 ? mapX + 1 : mapX, mapY, "W");
                    d = sideX; sideX += deltaX; mapX += stepX; ns = false;
                }
                else
                {
                    slot = EdgeSlot(mapX, stepY > 0 ? mapY + 1 : mapY, "N");
                    d = sideY; sideY += deltaY; mapY += stepY; ns = true;
                }
                if (d > sight + 1) break;
                if (slot > 0 && pics.SlotPicture(slot) is { } tex)
                {
                    dist = d; hitNs = ns; hit = tex;
                    double along = ns ? posX + d * rayX : posY + d * rayY;
                    wallU = along - Math.Floor(along);
                    if (!ns && rayX < 0 || ns && rayY > 0) wallU = 1 - wallU; // the picture reads the right way round from either side
                    break;
                }
                if (mapX < -1 || mapY < -1 || mapX > map.Width || mapY > map.Height) break; // out past the map
            }
            depth[x] = dist;
            if (hit is null) continue;
            int lineH = (int)(h / Math.Max(0.0001, dist));
            int top = half - lineH / 2, bottom = top + lineH;
            double light = Light(dist) * (hitNs ? 0.8 : 1.0);
            int tx = Math.Clamp((int)(wallU * hit.W), 0, hit.W - 1);
            for (int y = Math.Max(0, top); y < Math.Min(h, bottom); y++)
            {
                int ty = Math.Clamp((int)((y - top) * (double)hit.H / lineH), 0, hit.H - 1);
                int c = hit.Px[ty * hit.W + tx];
                if ((c >>> 24) < 128) continue; // see-through: the floor behind stays
                px[y * w + x] = Shade(c, light);
            }
        }

        // What stands in the squares.
        double inv = 1.0 / (planeX * dirY - dirX * planeY);
        foreach (var s in standing.OrderByDescending(s => (s.X - posX) * (s.X - posX) + (s.Y - posY) * (s.Y - posY)))
        {
            double relX = s.X - posX, relY = s.Y - posY;
            double tX = inv * (dirY * relX - dirX * relY), dep = inv * (-planeY * relX + planeX * relY);
            if (dep <= 0.2 || dep > sight) continue;
            if (pics.Of(s.Picture) is not { } tex) continue;
            int screenX = (int)(w / 2.0 * (1 + tX / dep));
            int spriteH = (int)(h / dep * Math.Clamp(s.Scale, 0.1, 2.0)), spriteW = (int)(spriteH * (double)tex.W / tex.H);
            int floorY = half + (int)(h / dep / 2);
            int top = floorY - spriteH, left = screenX - spriteW / 2;
            double light = Light(dep);
            for (int x = Math.Max(0, left); x < Math.Min(w, left + spriteW); x++)
            {
                if (dep >= depth[x]) continue;
                int tx = Math.Clamp((x - left) * tex.W / Math.Max(1, spriteW), 0, tex.W - 1);
                for (int y = Math.Max(0, top); y < Math.Min(h, floorY); y++)
                {
                    int c = tex.Px[Math.Clamp((y - top) * tex.H / Math.Max(1, spriteH), 0, tex.H - 1) * tex.W + tx];
                    if ((c >>> 24) < 128) continue;
                    px[y * w + x] = Shade(c, light);
                }
            }
        }
    }
}
