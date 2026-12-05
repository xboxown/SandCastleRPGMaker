// Ultima 5's first-person 3D dungeons (ultima5.txt items 29-30; issues.odt): a map marked "3D dungeon" is played from the eyes of
// the party - walls on the edges between squares (the project's wall slots), the floor the map's own tiles, the characters and
// things standing in the squares. Up walks ahead, Down steps back, Left and Right turn. Ultima 5 projects only.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class U6GameWindow
{
    private bool InDungeon3D => ProjectSession.IsUltima5 && _map.IsDungeon3D;

    /// <summary>Which way the party looks in a dungeon: 0 north, 1 east, 2 south, 3 west.</summary>
    private int _dungeonFacing;
    private static readonly (int Dx, int Dy, Key Arrow, string Name)[] DungeonWays =
        { (0, -1, Key.Up, "North"), (1, 0, Key.Right, "East"), (0, 1, Key.Down, "South"), (-1, 0, Key.Left, "West") };

    private Dictionary<long, int>? _dungeonEdges;
    private int _dungeonEdgesCount = -1;
    private Image? _dungeonImage;
    private WriteableBitmap? _dungeonBitmap;
    private int[] _dungeonPixels = Array.Empty<int>();
    private double[] _dungeonDepth = Array.Empty<double>();

    private DungeonPictures? _dungeonPictures;

    // ---------------- the walls ----------------

    private Dictionary<long, int> DungeonEdges()
    {
        if (_dungeonEdges is null || _dungeonEdgesCount != _map.DungeonWalls.Count || !ReferenceEquals(_dungeonEdgesMap, _map))
        {
            _dungeonEdges = DungeonWalls.Index(_map);
            _dungeonEdgesCount = _map.DungeonWalls.Count;
            _dungeonEdgesMap = _map;
        }
        return _dungeonEdges;
    }
    private MapData? _dungeonEdgesMap;

    /// <summary>The Dungeon Wall command changed a wall: the view and the walking rules see it at once.</summary>
    private void DungeonWallsChanged() => _dungeonEdges = null;

    private DungeonWallSlot? SlotOf(int slot) => slot <= 0 ? null : _systemSettings.Ultima6.DungeonWallSlots.FirstOrDefault(s => s.Slot == slot);

    private int EdgeSlot(int x, int y, string side) => DungeonEdges().GetValueOrDefault(DungeonWalls.Key(x, y, side));

    /// <summary>
    /// A cliff between two squares (Ultima6tile.txt T1-T3): their ground heights differ - more than one, or one with no ramp / stairs
    /// tile on either square. Null: nothing stops; else why. Squares next to each other (or across a corner: either way).
    /// </summary>
    private string? CliffStops(int fromX, int fromY, int toX, int toY)
    {
        if (_map.Heights.Count == 0) return null;
        var (fx, fy) = WrapCell((fromX, fromY));
        var (tx, ty) = WrapCell((toX, toY));
        int hf = _map.HeightAt(fx, fy), ht = _map.HeightAt(tx, ty);
        if (hf == ht) return null;
        bool Ramp(int x, int y) => _map.RulesTile(x, y) is int t and >= 0 && TilePropertiesOf(t).Ramp;
        if (Math.Abs(hf - ht) == 1 && (Ramp(fx, fy) || Ramp(tx, ty))) return null;
        return W("Cliff");
    }

    /// <summary>A wall or a cliff between two squares (the 3D dungeons' walls, the ground's heights).</summary>
    private string? EdgeStops(int fromX, int fromY, int toX, int toY, bool player) =>
        (fromX, fromY) == (toX, toY) ? null : DungeonWallStops(fromX, fromY, toX, toY, player) ?? CliffStops(fromX, fromY, toX, toY);

    /// <summary>Whether a wall stops a step between two squares next to each other (null: nobody stops; else why). The party passes a
    /// key-locked wall while it carries the key.</summary>
    private string? DungeonWallStops(int fromX, int fromY, int toX, int toY, bool player)
    {
        if (!InDungeon3D || DungeonWalls.EdgeBetween(fromX, fromY, toX, toY) is not { } edge) return null;
        if (SlotOf(EdgeSlot(edge.X, edge.Y, edge.Side)) is not { } slot || !slot.Stops) return null;
        if (slot.Kind == DungeonObstruction.LockedKey && player && slot.KeyItem.Trim().Length > 0
            && PartyItems().Any(p => p.Item.Category == ReferencedItemCategory.Object && string.Equals(ObjectDef(p.Item.ItemId)?.Name?.Trim(), slot.KeyItem.Trim(), StringComparison.OrdinalIgnoreCase)))
            return null;
        return slot.Kind is DungeonObstruction.Blocked or DungeonObstruction.FalseDoor or DungeonObstruction.LockedSecret ? W("DungeonBlocked") : W("DungeonLocked");
    }

    /// <summary>Dungeon Wall: puts a slot on an edge, or reads the slot there.</summary>
    private bool DungeonWallCommand(EventCommand c)
    {
        int x = (int)Math.Round(FormulaNumber(c, "X")), y = (int)Math.Round(FormulaNumber(c, "Y"));
        (int X, int Y, string Side)? edge = c.Get("Side") switch
        {
            "North of X, Y" => DungeonWalls.Canonical(x, y, "N"),
            "South of X, Y" => DungeonWalls.Canonical(x, y, "S"),
            "East of X, Y" => DungeonWalls.Canonical(x, y, "E"),
            "West of X, Y" => DungeonWalls.Canonical(x, y, "W"),
            _ => DungeonWalls.EdgeBetween(_playerX, _playerY, x, y)
        };
        if (edge is not { } e) return false; // not next to the party
        if (c.Get("Do") == "Read the slot there")
        {
            int slot = DungeonWalls.Get(_map, e.X, e.Y, e.Side);
            SetScriptVariable(c.Get("Variable").Trim(), (double)slot);
            return slot > 0;
        }
        DungeonWalls.Set(_map, e.X, e.Y, e.Side, Math.Clamp((int)Math.Round(FormulaNumber(c, "Slot")), 0, DungeonWalls.SlotCount));
        DungeonWallsChanged();
        return true;
    }

    // ---------------- the keys ----------------

    /// <summary>The walking keys in a dungeon: Up ahead, Down back, Left / Right turn. True when they were taken.</summary>
    private bool DungeonKeyTook(Key[] arrows)
    {
        if (!InDungeon3D || arrows.Length != 1) return false;
        if (_turnRunMs > 0) return true; // the step before is still being played
        var (dx, dy) = DirectionFor(arrows[0]);
        if (dx != 0)
        {
            _dungeonFacing = (_dungeonFacing + (dx > 0 ? 1 : 3)) % 4;
            U6Say(dx > 0 ? W("DungeonTurnRight") : W("DungeonTurnLeft"));
            return true;
        }
        var way = DungeonWays[dy < 0 ? _dungeonFacing : (_dungeonFacing + 2) % 4];
        U6Say(way.Name);
        if (DungeonWallStops(_playerX, _playerY, _playerX + way.Dx, _playerY + way.Dy, player: true) is { } why) { U6Say(why); return true; }
        if (!TurnStep(new[] { way.Arrow })) { _heldDirectionKeys.Add(way.Arrow); _lastDirectionKeyPressed = way.Arrow; }
        return true;
    }

    /// <summary>Ask For Direction in a dungeon: the keys are the party's own (Up: ahead).</summary>
    private (int Dx, int Dy, string Name) DungeonRelative(int dx, int dy, string name)
    {
        if (!InDungeon3D) return (dx, dy, name);
        int turn = dx > 0 ? 1 : dx < 0 ? 3 : dy > 0 ? 2 : 0;
        var way = DungeonWays[(_dungeonFacing + turn) % 4];
        return (way.Dx, way.Dy, way.Name);
    }

    // ---------------- the view ----------------

    /// <summary>Each frame: the dungeon's view over the Game View while the map is a 3D dungeon (else hidden).</summary>
    private void DrawDungeon3D()
    {
        if (!InDungeon3D)
        {
            if (_dungeonImage is not null) _dungeonImage.Visibility = Visibility.Collapsed;
            return;
        }
        int w = Math.Max(16, (int)_viewW), h = Math.Max(16, (int)_viewH);
        if (_dungeonImage is null && GameCanvas.Parent is Grid host)
        {
            _dungeonImage = new Image { Stretch = Stretch.Fill, IsHitTestVisible = false, HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top };
            RenderOptions.SetBitmapScalingMode(_dungeonImage, BitmapScalingMode.NearestNeighbor);
            Panel.SetZIndex(_dungeonImage, 20);
            host.Children.Add(_dungeonImage);
        }
        if (_dungeonImage is null) return;
        if (_dungeonBitmap is null || _dungeonBitmap.PixelWidth != w || _dungeonBitmap.PixelHeight != h)
        {
            _dungeonBitmap = new WriteableBitmap(w, h, 96, 96, PixelFormats.Bgra32, null);
            _dungeonPixels = new int[w * h];
            _dungeonDepth = new double[w];
            _dungeonImage.Source = _dungeonBitmap;
        }
        _dungeonImage.Width = w;
        _dungeonImage.Height = h;
        _dungeonImage.Visibility = Visibility.Visible;
        RenderDungeon(w, h);
        _dungeonBitmap.WritePixels(new Int32Rect(0, 0, w, h), _dungeonPixels, w * 4, 0);
    }

    private void RenderDungeon(int w, int h)
    {
        _dungeonPictures ??= new DungeonPictures(_sprites, TileSource, SlotOf);
        // What stands in the squares: the characters (not the party - it is the eye) and the things.
        var standing = new List<(double X, double Y, BitmapSource Picture, double Scale)>();
        foreach (var mc in _mapCharacters)
        {
            if (mc.Character == _player || IsPartyOrPlayer(mc.Character) || mc.Visual is not Image { Source: BitmapSource pic } img || img.Visibility != Visibility.Visible) continue;
            standing.Add((mc.PixelX / _tileWidth, mc.PixelY / _tileHeight, pic, img.Height / Math.Max(1, _tileHeight)));
        }
        foreach (var (thing, visual) in _objectVisuals)
        {
            if (thing.ContainerInstanceId >= 0 || visual is not Image { Source: BitmapSource pic } img || img.Visibility != Visibility.Visible) continue;
            if (ObjectDef(thing.ObjectId)?.Type is ObjectType.Tile or ObjectType.Roof) continue;
            var at = WhereIsThing(thing);
            standing.Add((at.X + 0.5, at.Y + 0.5, pic, img.Height / Math.Max(1, _tileHeight)));
        }
        foreach (var (item, visual) in _itemVisuals)
        {
            if (visual is not Image { Source: BitmapSource pic } img || img.Visibility != Visibility.Visible) continue;
            var at = WhereIsThing(item);
            standing.Add((at.X + 0.5, at.Y + 0.5, pic, img.Height / Math.Max(1, _tileHeight)));
        }
        // The eye: the middle of the party's square as it walks (it glides square to square), looking along its facing.
        DungeonRenderer.Render(_map, DungeonEdges(), _dungeonPictures, _playerPixelX / _tileWidth, _playerPixelY / _tileHeight, _dungeonFacing, w, h,
            _dungeonPixels, _dungeonDepth, standing);
        DrawDungeonCloseUp(w, h);
    }

    /// <summary>Talking in a dungeon (issues.odt: "the character comes close up to you"): the view darkened, the one talking
    /// drawn big in the middle - their own picture, animated as on the map.</summary>
    private void DrawDungeonCloseUp(int w, int h)
    {
        if (_hudTalker is not { } talker || _mapCharacters.FirstOrDefault(m => m.Character == talker) is not { Visual: Image { Source: BitmapSource pic } } || _dungeonPictures?.Of(pic) is not { } tex) return;
        var px = _dungeonPixels;
        for (int i = 0; i < px.Length; i++) px[i] = unchecked((int)0xFF000000) | ((((px[i] >> 16) & 255) / 3) << 16) | ((((px[i] >> 8) & 255) / 3) << 8) | ((px[i] & 255) / 3);
        int tall = h * 4 / 5, wide = Math.Max(1, tall * tex.W / Math.Max(1, tex.H));
        if (wide > w * 9 / 10) { wide = w * 9 / 10; tall = Math.Max(1, wide * tex.H / Math.Max(1, tex.W)); }
        int left = (w - wide) / 2, top = h - tall - h / 20;
        for (int y = Math.Max(0, top); y < Math.Min(h, top + tall); y++)
            for (int x = Math.Max(0, left); x < Math.Min(w, left + wide); x++)
            {
                int c = tex.Px[Math.Min(tex.H - 1, (y - top) * tex.H / tall) * tex.W + Math.Min(tex.W - 1, (x - left) * tex.W / wide)];
                if ((c >>> 24) >= 128) px[y * w + x] = c | unchecked((int)0xFF000000);
            }
    }
}
