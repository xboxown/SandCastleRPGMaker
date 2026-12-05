// Animated ground tiles in the Ultima 6 engine (Ultima6tile.txt T7): a tile with an animation (Tile Properties > Animation, a
// sprite of the TileAnimations folder) plays it wherever it lies - the ground, the overlay, and so in every tile kit that uses it.
// All squares in step (the sea moving together), or each at its own pace (Tile Properties: each its own - fires flickering apart).
// The ground is drawn in chunks: a chunk with animated tiles is drawn again when one of its tiles' frames changes, only while it
// is near the view.
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class U6GameWindow
{
    private sealed record TileAnim(List<ImageSource> Frames, List<int> Ms, int Total, bool OwnPace);
    private readonly Dictionary<int, TileAnim?> _tileAnims = new();
    private readonly HashSet<(int CX, int CY)> _animatedChunks = new();
    private readonly Dictionary<(int CX, int CY), long> _chunkFrameKey = new();
    private double _tileAnimMs;
    private double _tileAnimCheck;

    /// <summary>A tile's animation (null: none) - its frames and how long each shows.</summary>
    private TileAnim? TileAnimation(int tile)
    {
        if (_tileAnims.TryGetValue(tile, out var known)) return known;
        TileAnim? anim = null;
        var props = TilePropertiesOf(tile);
        if (props.AnimationSpriteName.Length > 0
            && (_sprites.Groups.FirstOrDefault(g => g.Name == "TileAnimations")?.Sprites.FirstOrDefault(s => s.Name == props.AnimationSpriteName)
                ?? _sprites.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == props.AnimationSpriteName)) is { Frames.Count: > 1 } sprite)
        {
            var frames = new List<ImageSource>();
            var ms = new List<int>();
            foreach (var f in sprite.Frames)
                if (LoadStaticFrame(f.FilePath) is { } pic) { frames.Add(pic); ms.Add(Math.Max(20, f.DurationMs)); }
            if (frames.Count > 1) anim = new TileAnim(frames, ms, ms.Sum(), props.AnimationOwnPace);
        }
        return _tileAnims[tile] = anim;
    }

    /// <summary>The frame a square's animated tile shows now (in step: the same for all; its own pace: shifted by its place).</summary>
    private ImageSource? AnimatedFrame(int tile, int x, int y)
    {
        if (TileAnimation(tile) is not { } a) return null;
        long t = (long)_tileAnimMs + (a.OwnPace ? (uint)(x * 73856093 ^ y * 19349663) % (uint)a.Total : 0);
        int into = (int)(t % a.Total);
        for (int i = 0; i < a.Frames.Count; i++) { if (into < a.Ms[i]) return a.Frames[i]; into -= a.Ms[i]; }
        return a.Frames[^1];
    }

    /// <summary>Which chunks have animated tiles (the ground or the overlay) - worked out once the ground is built.</summary>
    private void FindAnimatedChunks()
    {
        _animatedChunks.Clear();
        var over = _map.OverlayLayer();
        for (int y = 0; y < _map.Height; y++)
            for (int x = 0; x < _map.Width; x++)
            {
                int g = _map.Layers[0].GetTile(x, y, _map.Width), o = over?.GetTile(x, y, _map.Width) ?? -1;
                if ((g >= 0 && TileAnimation(g) is not null) || (o >= 0 && TileAnimation(o) is not null)) _animatedChunks.Add((x / ChunkTiles, y / ChunkTiles));
            }
    }

    /// <summary>Each frame: the clock goes on; ten times a second the animated chunks near the view are drawn again if a frame changed.</summary>
    private void UpdateTileAnimations(double elapsedMs)
    {
        if (_animatedChunks.Count == 0) return;
        _tileAnimMs += elapsedMs;
        if ((_tileAnimCheck -= elapsedMs) > 0) return;
        _tileAnimCheck = 100;
        foreach (var key in _animatedChunks)
        {
            if (!_groundChunks.TryGetValue(key, out var image) || image.Visibility != System.Windows.Visibility.Visible) continue;
            long frameKey = (long)(_tileAnimMs / 50); // (a chunk drawn at most 20 times a second)
            if (_chunkFrameKey.TryGetValue(key, out long last) && last == frameKey) continue;
            _chunkFrameKey[key] = frameKey;
            image.Source = GroundChunkPicture(key.CX, key.CY);
        }
    }
}
