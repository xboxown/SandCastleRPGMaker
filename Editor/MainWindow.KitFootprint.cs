using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Character Kit creatures in the Map Editor (b1157 - the user, 2026-12-31, "like placing a house"): while placing a kit creature's leader
/// its whole footprint shows - the trail laid square by square as the game will lay it, every glued part at its place - green where it fits,
/// red where it doesn't (then placing is refused). A trail creature is red only if not even its head and a first segment fit (the rest
/// curls or grows). Placed creatures are drawn whole. View > "Kit footprint while placing" / "Kit footprint around placed creatures"
/// switch either off (System Settings).
/// </summary>
public partial class MainWindow
{
    private readonly List<FrameworkElement> _kitGhost = new();
    private readonly Dictionary<PlacedCharacter, List<FrameworkElement>> _kitBodies = new();

    private bool KitFootprintWhilePlacing => _systemSettings.KitFootprintWhilePlacing ?? true;
    private bool KitFootprintAlways => _systemSettings.KitFootprintAlways ?? true;

    /// <summary>A square a kit body may lie on in the editor: inside, walkable ground, no solid object, no other character, not used.</summary>
    private bool KitSquareFree(int x, int y, PlacedCharacter? self, HashSet<(int, int)> used)
    {
        if (_map is null || !IsInsideMap(x, y) || used.Contains((x, y)) || CellBlocked(x, y)) return false;
        if (_map.Characters.Any(c => c != self && c.X == x && c.Y == y && c.Floor == _currentFloor)) return false;
        foreach (var o in _map.Objects)
            if (o.X == x && o.Y == y && o.ContainerInstanceId < 0 && _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { IsSolid: true }) return false;
        return true;
    }

    /// <summary>The creature's footprint from (x, y) facing this way: the head, the trail laid as the game lays it (straight behind first,
    /// turning round obstacles), and its glued parts. Fits: whether it may be placed here.</summary>
    private (List<(int X, int Y)> Trail, List<(int X, int Y, bool Free, KitPartKind Part)> Parts, bool HeadFree, bool Fits) KitFootprint(CharacterDefinition leader, int x, int y, SpriteDirection facing, PlacedCharacter? self)
    {
        var kit = leader.Kit;
        var used = new HashSet<(int, int)>();
        bool headFree = KitSquareFree(x, y, self, used);
        used.Add((x, y));
        var parts = new List<(int, int, bool, KitPartKind)>();
        foreach (var p in kit.PartKinds.Where(p => p.Movement != KitPartMovement.FollowsTrail))
        {
            var (ox, oy) = Rotate(p.OffsetX, p.OffsetY, facing);
            int px = x + ox, py = y + oy;
            bool free = kit.Room == KitRoom.Rooted && kit.Grower.Enabled ? true : KitSquareFree(px, py, self, used); // (a vine's parts grow where there's room)
            used.Add((px, py));
            parts.Add((px, py, free, p));
        }
        var behind = facing switch { SpriteDirection.North => (0, 1), SpriteDirection.East => (-1, 0), SpriteDirection.West => (1, 0), _ => (0, -1) };
        var trail = new List<(int X, int Y)>();
        if (kit.TrailLength > 0)
        {
            var best = new List<(int X, int Y)>(); var path = new List<(int X, int Y)>(); int tries = 0;
            void Go((int X, int Y) from, (int X, int Y) dir)
            {
                if (path.Count > best.Count) best = path.ToList();
                if (path.Count >= kit.TrailLength || ++tries > 3000) return;
                foreach (var d in new[] { dir, (dir.Y, -dir.X), (-dir.Y, dir.X) })
                {
                    var c = (from.X + d.Item1, from.Y + d.Item2);
                    if (!KitSquareFree(c.Item1, c.Item2, self, used)) continue;
                    used.Add(c); path.Add(c);
                    Go(c, d);
                    if (best.Count >= kit.TrailLength) return;
                    path.RemoveAt(path.Count - 1); used.Remove(c);
                }
            }
            Go((x, y), behind);
            trail = best;
        }
        bool fits = headFree && parts.All(p => p.Item3) && (kit.TrailLength == 0 || trail.Count >= 1);
        return (trail, parts.Select(p => (p.Item1, p.Item2, p.Item3, p.Item4)).ToList(), headFree, fits);
    }

    /// <summary>A part's place turned with the creature: the canvas shows it facing south.</summary>
    private static (int X, int Y) Rotate(int ox, int oy, SpriteDirection facing) => facing switch
    {
        SpriteDirection.North => (-ox, -oy),
        SpriteDirection.East => (-oy, ox),
        SpriteDirection.West => (oy, -ox),
        _ => (ox, oy)
    };

    /// <summary>Characters mode, the mouse moving: the picked character a kit creature - its footprint follows the mouse.</summary>
    private void KitGhostAt(int x, int y)
    {
        HideKitGhost();
        if (!KitFootprintWhilePlacing || _editMode != EditMode.Character || _map is null) return;
        if (CharactersPaletteListBox.SelectedItem is not CharacterPaletteEntry { Character: { Kit.Enabled: true } leader }) return;
        if (CharacterAt(x, y) is not null) return; // (a click there selects, not places)
        var fp = KitFootprint(leader, x, y, SpriteDirection.South, null);
        Brush ok = new SolidColorBrush(Color.FromArgb(90, 0, 255, 0)), bad = new SolidColorBrush(Color.FromArgb(110, 255, 0, 0));
        void Square(int cx, int cy, bool good, double thick = 1)
        {
            var r = new Rectangle { Width = CellW, Height = CellH, Fill = good ? ok : bad, Stroke = good ? Brushes.LimeGreen : Brushes.Red, StrokeThickness = thick, IsHitTestVisible = false };
            Canvas.SetLeft(r, cx * CellW); Canvas.SetTop(r, cy * CellH); Panel.SetZIndex(r, 60);
            MapCanvas.Children.Add(r); _kitGhost.Add(r);
        }
        Square(x, y, fp.HeadFree && fp.Fits, 2);
        foreach (var c in fp.Trail) Square(c.X, c.Y, fp.Fits);
        foreach (var p in fp.Parts) Square(p.X, p.Y, p.Free);
        int missing = Math.Max(0, leader.Kit.TrailLength - fp.Trail.Count);
        StatusText.Text = fp.Fits
            ? $"\"{leader.Name}\" fits here - click to place it.{(missing > 0 ? $" Only {fp.Trail.Count} of its {leader.Kit.TrailLength} segments have room: it starts shorter and grows as it moves." : "")}"
            : $"\"{leader.Name}\" can't go here: {(!fp.HeadFree ? "its head's square is taken" : fp.Parts.Any(p => !p.Free) ? "a part lands on a wall, tree, solid thing or character (red)" : "there is no room for even its first segment")}.";
    }

    private void HideKitGhost()
    {
        foreach (var e in _kitGhost) MapCanvas.Children.Remove(e);
        _kitGhost.Clear();
    }

    /// <summary>Placing a kit creature's leader: refused where its footprint doesn't fit.</summary>
    private bool KitRefusesPlacing(CharacterDefinition leader, int x, int y)
    {
        if (leader.Kit is not { Enabled: true }) return false;
        var fp = KitFootprint(leader, x, y, SpriteDirection.South, null);
        if (fp.Fits) return false;
        StatusText.Text = $"\"{leader.Name}\" can't go at ({x}, {y}): its body doesn't fit (the red squares).";
        System.Media.SystemSounds.Beep.Play();
        return true;
    }

    /// <summary>A placed kit creature drawn whole: its trail with the right pieces, its glued parts' pictures, and (View setting) a faint outline of its room.</summary>
    private void DrawKitBody(PlacedCharacter placed, CharacterDefinition? leader)
    {
        if (_kitBodies.Remove(placed, out var old)) foreach (var e in old) MapCanvas.Children.Remove(e);
        if (leader?.Kit is not { Enabled: true } kit || _map is null) return;
        var list = new List<FrameworkElement>();
        var fp = KitFootprint(leader, placed.X, placed.Y, placed.Facing, placed);
        var L = kit.TrailLooks;
        var cells = new List<(int X, int Y)> { (placed.X, placed.Y) };
        cells.AddRange(fp.Trail);
        // The head: its own Kit picture facing AWAY from its neck (as the game draws it), over the character's plain picture.
        if (cells.Count > 1 && (L.HeadNorth.SpriteName.Length > 0 || L.HeadEast.SpriteName.Length > 0 || L.HeadSouth.SpriteName.Length > 0 || L.HeadWest.SpriteName.Length > 0))
        {
            var (nx, ny) = cells[1];
            var head = nx < placed.X ? L.HeadEast : nx > placed.X ? L.HeadWest : ny < placed.Y ? L.HeadSouth : L.HeadNorth;
            if (KitSprite(head) is { } hp)
            {
                if (_mapCharacterVisuals.TryGetValue(placed, out var plain)) plain.Opacity = 0; // (still there to click and drag)
                Add(hp, placed.X, placed.Y, CharacterZIndex + 1);
            }
        }
        for (int i = 1; i < cells.Count; i++)
        {
            var link = KitLooks.PieceFor(L, cells[i - 1], cells[i], i + 1 < cells.Count ? cells[i + 1] : null);
            Add(KitSprite(link), cells[i].X, cells[i].Y, CharacterZIndex - 1);
        }
        foreach (var p in fp.Parts)
        {
            var pc = _characterDatabase.Characters.FirstOrDefault(c => c.Id == p.Part.CharacterId);
            var bmp = pc is null ? null : LoadCharacterFrame(pc, placed.PoseId, placed.Facing);
            Add(bmp, p.X, p.Y, CharacterZIndex);
        }
        if (KitFootprintAlways)
        {
            foreach (var c in cells.Skip(1).Concat(fp.Parts.Select(p => (p.X, p.Y))))
            {
                var r = new Rectangle { Width = CellW, Height = CellH, Stroke = new SolidColorBrush(Color.FromArgb(160, 60, 220, 60)), StrokeThickness = 1, StrokeDashArray = new DoubleCollection { 2, 2 }, IsHitTestVisible = false };
                Canvas.SetLeft(r, c.X * CellW); Canvas.SetTop(r, c.Y * CellH); Panel.SetZIndex(r, CharacterZIndex + 1);
                MapCanvas.Children.Add(r); list.Add(r);
            }
        }
        _kitBodies[placed] = list;

        void Add(ImageSource? src, int cx, int cy, int z)
        {
            if (src is null) return;
            var im = new Image { Source = src, Width = CellW, Height = CellH, Stretch = Stretch.Uniform, IsHitTestVisible = false };
            RenderOptions.SetBitmapScalingMode(im, BitmapScalingMode.NearestNeighbor);
            Canvas.SetLeft(im, cx * CellW); Canvas.SetTop(im, cy * CellH); Panel.SetZIndex(im, z);
            MapCanvas.Children.Add(im); list.Add(im);
        }
    }

    private readonly Dictionary<string, ImageSource?> _kitSpriteCache = new();

    private ImageSource? KitSprite(SpriteLink link)
    {
        if (link.SpriteName.Length == 0) return null;
        string key = link.SpriteGroup + "/" + link.SpriteName;
        if (_kitSpriteCache.TryGetValue(key, out var hit)) return hit;
        var sprite = _spriteDatabase.Groups.FirstOrDefault(g => g.Name == link.SpriteGroup)?.Sprites.FirstOrDefault(s => s.Name == link.SpriteName)
            ?? _spriteDatabase.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == link.SpriteName);
        string? file = sprite?.Frames.FirstOrDefault()?.FilePath ?? sprite?.FilePath;
        ImageSource? img = null;
        if (!string.IsNullOrEmpty(file) && System.IO.File.Exists(file))
            try { var b = new BitmapImage(); b.BeginInit(); b.CacheOption = BitmapCacheOption.OnLoad; b.UriSource = new Uri(System.IO.Path.GetFullPath(file)); b.EndInit(); img = b; } catch { }
        return _kitSpriteCache[key] = img;
    }

    private void KitFootprintWhilePlacingMenuItem_Click(object sender, RoutedEventArgs e)
    {
        _systemSettings.KitFootprintWhilePlacing = ((MenuItem)sender).IsChecked;
        if (!KitFootprintWhilePlacing) HideKitGhost();
    }

    private void KitFootprintAlwaysMenuItem_Click(object sender, RoutedEventArgs e)
    {
        _systemSettings.KitFootprintAlways = ((MenuItem)sender).IsChecked;
        PlaceAllCharacterVisualsIfMapShown();
    }
}
