using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// An Object Kit (type Custom) as one picture: its floor tiles, then its pieces in their order (an Object Kit piece with all of
/// its own), for one direction - what the Map Editor and the palettes show for a plotted copy. The picture's corner is the
/// layout's top-left (Box: where that is in the kit's own pixels), so a copy put at a spot has its pieces at the spot plus
/// (their place - Box's corner); the game builds it the same way.
/// </summary>
public static class ObjectKitPicture
{
    public static (BitmapSource? Bitmap, Int32Rect Box) Render(WorldObject kit, SpriteDirection facing, ObjectDatabase objects, SpriteDatabase sprites,
        BookDatabase? books, ContainerDatabase? containers, BitmapSource? tileset, int tileW, int tileH)
    {
        var draws = new List<(BitmapSource Bmp, int X, int Y)>();
        Collect(kit, facing, 0, 0, 0, objects, sprites, books, containers, tileset, tileW, tileH, draws);
        if (draws.Count == 0) return (null, Int32Rect.Empty);
        int l = draws.Min(d => d.X), t = draws.Min(d => d.Y), r = draws.Max(d => d.X + d.Bmp.PixelWidth), b = draws.Max(d => d.Y + d.Bmp.PixelHeight);
        var (w, h) = SpriteSizing.Quantize(Math.Clamp(r - l, 1, 4096), Math.Clamp(b - t, 1, 4096)); // (whole 8-pixel units, as every picture is placed: never stretched - the rest is empty at its right and bottom)
        var visual = new DrawingVisual();
        using (var dc = visual.RenderOpen())
            foreach (var (bmp, x, y) in draws) dc.DrawImage(bmp, new Rect(x - l, y - t, bmp.PixelWidth, bmp.PixelHeight));
        var target = new RenderTargetBitmap(w, h, 96, 96, PixelFormats.Pbgra32);
        RenderOptions.SetBitmapScalingMode(visual, BitmapScalingMode.NearestNeighbor);
        target.Render(visual);
        target.Freeze();
        return (target, new Int32Rect(l, t, w, h));
    }

    /// <summary>Ultima 7 and 8: a lift is drawn 4 pixels up; Ultima 6 has no lifts.</summary>
    public static int LiftPixels => ProjectSession.IsUltima6 ? 0 : 4;

    private static void Collect(WorldObject kit, SpriteDirection facing, int ox, int oy, int depth, ObjectDatabase objects, SpriteDatabase sprites,
        BookDatabase? books, ContainerDatabase? containers, BitmapSource? tileset, int tileW, int tileH, List<(BitmapSource, int, int)> draws)
    {
        if (kit.Kit is null || depth > 8) return;
        var look = kit.Kit.LookFor(facing);
        foreach (var tile in look.Tiles)
            if (Tile(tileset, tile.Tile, tileW, tileH) is { } bmp) draws.Add((bmp, ox + tile.X, oy + tile.Y));
        foreach (var p in look.Pieces)
        {
            int x = ox + p.X - p.Lift * LiftPixels, y = oy + p.Y - p.Lift * LiftPixels; // (a lift raises it up and left, as the game draws it)
            switch (p.Kind)
            {
                case KitPieceKind.Object when objects.Objects.FirstOrDefault(o => o.Id == p.Id) is { } obj:
                    if (obj.Type == ObjectType.Custom) { Collect(obj, p.Facing, x, y, depth + 1, objects, sprites, books, containers, tileset, tileW, tileH, draws); break; }
                    var state = ObjectLooks.DefaultState(obj) with { Facing = p.Facing };
                    if (p.StartsOpen is { } open) state = state with { Open = open };
                    if (ObjectLooks.SpriteFor(obj, state, sprites) is { } sprite && (sprite.Frames.Count > 0 ? sprite.Frames[0].FilePath : sprite.FilePath) is { Length: > 0 } path && FrameCache.Get(path) is { } pic)
                        draws.Add((pic, x, y));
                    break;
                case KitPieceKind.Book when books?.Books.FirstOrDefault(b => b.Id == p.Id) is { } book && SolidSizeEditor.LoadSpriteFrame(sprites, book.SpriteGroup, book.SpriteName) is { } bp:
                    draws.Add((bp, x, y));
                    break;
                case KitPieceKind.Container when containers?.Containers.FirstOrDefault(c => c.Id == p.Id) is { } box && SolidSizeEditor.LoadSpriteFrame(sprites, box.SpriteGroup, box.SpriteName) is { } cp:
                    draws.Add((cp, x, y));
                    break;
            }
        }
    }

    private static BitmapSource? Tile(BitmapSource? tileset, int tile, int tileW, int tileH)
    {
        if (tileset is null || tile < 0 || tileW <= 0 || tileH <= 0) return null;
        int cols = Math.Max(1, tileset.PixelWidth / tileW), col = tile % cols, row = tile / cols;
        if ((row + 1) * tileH > tileset.PixelHeight) return null;
        var crop = new CroppedBitmap(tileset, new Int32Rect(col * tileW, row * tileH, tileW, tileH));
        crop.Freeze();
        return crop;
    }
}

/// <summary>The Object Kit builder's picture sizes in a Windows game: as the Map Editor draws them (ObjectKitPicture, SpriteSizing).</summary>
public static class ObjectKitSizes
{
    public static ObjectKitBuilder.Sizes For(ObjectDatabase objects, SpriteDatabase sprites, BookDatabase? books, ContainerDatabase? containers,
        BitmapSource? tileset, int tileW, int tileH)
    {
        var boxes = new Dictionary<(int, SpriteDirection), (int, int, int, int)>();
        return new ObjectKitBuilder.Sizes
        {
            TileWidth = tileW, TileHeight = tileH, LiftPixels = ObjectKitPicture.LiftPixels,
            Box = (kit, facing) =>
            {
                if (boxes.TryGetValue((kit.Id, facing), out var known)) return known;
                var (_, box) = ObjectKitPicture.Render(kit, facing, objects, sprites, books, containers, tileset, tileW, tileH);
                return boxes[(kit.Id, facing)] = box.IsEmpty ? (0, 0, tileW, tileH) : (box.X, box.Y, box.Width, box.Height);
            },
            Piece = p =>
            {
                BitmapSource? bmp = p.Kind switch
                {
                    KitPieceKind.Object => objects.Objects.FirstOrDefault(o => o.Id == p.Id) is { } obj && ObjectLooks.SpriteFor(obj, ObjectLooks.DefaultState(obj) with { Facing = p.Facing }, sprites) is { } sprite
                        && (sprite.Frames.Count > 0 ? sprite.Frames[0].FilePath : sprite.FilePath) is { Length: > 0 } path ? FrameCache.Get(path) : null,
                    KitPieceKind.Book => books?.Books.FirstOrDefault(b => b.Id == p.Id) is { } book ? SolidSizeEditor.LoadSpriteFrame(sprites, book.SpriteGroup, book.SpriteName) : null,
                    _ => containers?.Containers.FirstOrDefault(c => c.Id == p.Id) is { } box ? SolidSizeEditor.LoadSpriteFrame(sprites, box.SpriteGroup, box.SpriteName) : null
                };
                return bmp is null ? (tileW, tileH) : SpriteSizing.Quantize(bmp.PixelWidth, bmp.PixelHeight);
            }
        };
    }
}
