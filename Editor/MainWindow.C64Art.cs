using System.IO;
using System.Text.Json;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The Commodore 64 art set (the user, 2026-12-21: "do two separate sheets... mountains, grass, weapons, furniture... and other for
/// monsters... as default when I make new c64 project"): drawn for the C64 (tools/c64art/make_c64_art.py) - 16 x 16, its 16 colours,
/// every pixel twice as wide. A new Commodore 64 project gets it by itself: the terrain as a tileset ("C64 World"), each thing as an
/// object, each monster and person as a character - all the project's own from then on, to change or delete.
/// </summary>
public partial class MainWindow
{
    private const string C64ArtFolder = "C64 Art";
    private const string C64WorldName = "C64 World";

    /// <summary>A project made by build 874 has "C64 World" as one picture of the whole sheet - its maps one 128-pixel tile (issues.odt
    /// 2026-12-21): cut into its 16 x 16 tiles (the empty ones left out), one frame each, and its maps' tiles 16 x 16. Save keeps it.</summary>
    /// <summary>Builds 874-876 gave the art set's things the ids of the Ultima 5 template's reagents (1, 2, 3...): a Door and Sulfurous Ash
    /// both 1 - a placed Door was shown and played as the reagent, with no picture (issues.odt 2026-12-21). Each such thing gets an id of
    /// its own; what is placed with the shared id becomes the art set's thing (the one the palette gave).</summary>
    private void RepairC64Ids()
    {
        if (!IsCommodore64) return;
        var clashing = _objectDatabase.Objects.Where(o => o.SpriteGroup == "C64 Things" && _objectDatabase.Objects.Count(x => x.Id == o.Id) > 1).ToList();
        if (clashing.Count == 0) return;
        int next = _objectDatabase.Objects.Max(o => o.Id) + 1, moved = 0;
        foreach (var o in clashing)
        {
            int old = o.Id;
            o.Id = next++;
            foreach (var map in _worlds.Append(_map).Where(m => m is not null).Distinct())
                foreach (var placed in map!.Objects.Where(p => p.ObjectId == old)) { placed.ObjectId = o.Id; moved++; }
        }
        _objectDatabase.SyncNextIdAfterLoad();
        StatusText.Text = $"{clashing.Count} of the C64 art set's things shared an id with a reagent - each has its own now ({moved} placed on the maps are the art set's things again). Save the project to keep it.";
    }

    private void RepairC64World()
    {
        if (!IsCommodore64) return;
        var sprite = _spriteDatabase.Groups.FirstOrDefault(g => g.Name == SpriteDatabase.TilesetGroupName)?.Sprites.FirstOrDefault(s => s.Name == C64WorldName);
        if (sprite is not { Frames.Count: 1 } || !File.Exists(sprite.Frames[0].FilePath)) return;
        string file = sprite.Frames[0].FilePath;
        var sheet = new System.Windows.Media.Imaging.FormatConvertedBitmap(LoadStaticFrame(file) ?? throw new InvalidOperationException(), System.Windows.Media.PixelFormats.Bgra32, null, 0);
        if (sheet.PixelWidth == 16 && sheet.PixelHeight == 16 || sheet.PixelWidth % 16 != 0 || sheet.PixelHeight % 16 != 0) return;
        var frames = new List<SpriteFrame>();
        var px = new byte[16 * 16 * 4];
        for (int y = 0; y < sheet.PixelHeight; y += 16)
            for (int x = 0; x < sheet.PixelWidth; x += 16)
            {
                sheet.CopyPixels(new System.Windows.Int32Rect(x, y, 16, 16), px, 64, 0);
                if (Enumerable.Range(0, 256).All(i => px[i * 4 + 3] == 0)) continue; // an empty cell of the sheet
                string tile = Path.Combine(Path.GetDirectoryName(file)!, $"{C64WorldName} {frames.Count:00}.png");
                var enc = new System.Windows.Media.Imaging.PngBitmapEncoder();
                enc.Frames.Add(System.Windows.Media.Imaging.BitmapFrame.Create(System.Windows.Media.Imaging.BitmapSource.Create(16, 16, 96, 96, System.Windows.Media.PixelFormats.Bgra32, null, px, 64)));
                using (var fs = File.Create(tile)) enc.Save(fs);
                frames.Add(new SpriteFrame { FilePath = tile });
            }
        if (frames.Count < 2) return;
        sprite.Frames = frames;
        sprite.FilePath = frames[0].FilePath;
        foreach (var map in _worlds.Append(_map).Where(m => m is not null).Distinct())
            if (map!.Tileset.TilesetSpriteName == C64WorldName || map.Tileset.ExtraSheetNames.Contains(C64WorldName)) { map.Tileset.TileWidth = 16; map.Tileset.TileHeight = 16; }
        StatusText.Text = $"The tileset \"{C64WorldName}\" was one picture: cut into its {frames.Count} tiles of 16 x 16, and its maps' tiles made 16 x 16. Save the project to keep it.";
    }

    private void AddC64ArtSet(string projectFolder)
    {
        string from = Path.Combine(AppContext.BaseDirectory, "Templates", "C64");
        if (!File.Exists(Path.Combine(from, "art.json"))) return;
        string to = Path.Combine(projectFolder, C64ArtFolder);
        foreach (var file in Directory.GetFiles(from, "*.png", SearchOption.AllDirectories))
        {
            string dest = Path.Combine(to, Path.GetRelativePath(from, file));
            Directory.CreateDirectory(Path.GetDirectoryName(dest)!);
            File.Copy(file, dest, true);
        }
        using var art = JsonDocument.Parse(File.ReadAllText(Path.Combine(from, "art.json")));
        _objectDatabase.SyncNextIdAfterLoad(); _characterDatabase.SyncNextIdAfterLoad(); _factionDatabase.SyncNextIdAfterLoad(); // (after the template's own: no id taken twice)
        SpriteEntry Sprite(string name, string file) => new() { Name = name, FilePath = Path.Combine(to, file), Frames = { new SpriteFrame { FilePath = Path.Combine(to, file) } } };

        // The terrain: the map's tileset (Add Map: "C64 World") - one frame a tile, 16 x 16, as every tileset (issues.odt 2026-12-21: one
        // picture of the whole sheet made a single 128-pixel tile).
        var world = new SpriteEntry { Name = C64WorldName };
        foreach (var t in art.RootElement.GetProperty("tiles").EnumerateArray()) world.Frames.Add(new SpriteFrame { FilePath = Path.Combine(to, t.GetProperty("file").GetString()!) });
        world.FilePath = world.Frames.FirstOrDefault()?.FilePath ?? "";
        _spriteDatabase.EnsureTilesetGroup().Sprites.Add(world);

        // The things: ready objects (Object Editor), their pictures in "C64 Things".
        var thingGroup = new SpriteGroup { Name = "C64 Things", Identity = SpriteFolderIdentity.Object };
        _spriteDatabase.Groups.Add(thingGroup);
        foreach (var t in art.RootElement.GetProperty("things").EnumerateArray())
        {
            string name = t.GetProperty("name").GetString()!, kind = t.GetProperty("kind").GetString()!;
            int value = t.GetProperty("value").GetInt32();
            thingGroup.Sprites.Add(Sprite(name, t.GetProperty("file").GetString()!));
            var o = _objectDatabase.CreateNew();
            o.Name = name; o.SpriteGroup = thingGroup.Name; o.SpriteName = name;
            o.Type = kind switch
            {
                "Door" => ObjectType.Door, "LightSource" => ObjectType.LightSource, "Weapon" => ObjectType.Weapon, "Armour" => ObjectType.Armor,
                "Food" => ObjectType.Food, "Key" => ObjectType.Key, "Money" => ObjectType.Money, "Reagent" => ObjectType.Reagent, _ => ObjectType.Junk
            };
            bool carried = kind is "Weapon" or "Armour" or "Food" or "Key" or "Money" or "Reagent" || name is "Scroll" or "Ring" or "Gem" or "Torch" or "Mana Potion";
            o.IsPortable = carried;
            o.IsSolid = !carried && name is not ("Wall Torch" or "Campfire" or "Grave" or "Sign" or "Window");
            o.IsContainer = kind == "Container";
            if (o.Type == ObjectType.Weapon) o.Weapon.Damage = value;
            if (o.Type == ObjectType.Armor) o.Armor.ArmorPoints = value;
            if (o.Type == ObjectType.Food) o.Food.Nutrition = value;
            if (o.Type == ObjectType.Door) o.Door.StartsLocked = value == 1;
        }

        // The monsters and people: ready characters (Character Editor), their pictures in "C64 Monsters"; the monsters in a faction
        // that attacks "C64 Party" - give the Avatar that faction.
        var monsterGroup = new SpriteGroup { Name = "C64 Monsters", Identity = SpriteFolderIdentity.Character };
        _spriteDatabase.Groups.Add(monsterGroup);
        var party = _factionDatabase.CreateNew(); party.Name = "C64 Party";
        var monsters = _factionDatabase.CreateNew(); monsters.Name = "C64 Monsters";
        _factionDatabase.SetRelation(monsters.Id, party.Id, 0);
        _factionDatabase.SetRelation(party.Id, monsters.Id, 0);
        var idle = _poseDatabase.Poses.FirstOrDefault(p => p.Name == "Idle");
        int? Stat(BuiltInStatKind kind) => _statDatabase.Stats.FirstOrDefault(s => s.Kind == kind)?.Id;
        foreach (var m in art.RootElement.GetProperty("monsters").EnumerateArray())
        {
            string name = m.GetProperty("name").GetString()!;
            monsterGroup.Sprites.Add(Sprite(name, m.GetProperty("file").GetString()!));
            var who = new CharacterDefinition { Id = _characterDatabase.GetNextId(), Name = name, FactionId = m.GetProperty("hostile").GetBoolean() ? monsters.Id : -1 };
            if (Stat(BuiltInStatKind.Hits) is { } hits) who.StatValues[hits] = m.GetProperty("hits").GetInt32().ToString();
            if (Stat(BuiltInStatKind.Strength) is { } str) who.StatValues[str] = m.GetProperty("strength").GetInt32().ToString();
            if (idle is not null)
            {
                var look = new PoseAssignment();
                foreach (var facing in new[] { SpriteDirection.South, SpriteDirection.North, SpriteDirection.East, SpriteDirection.West })
                    look.Directions[facing] = new PoseSpriteLink { SpriteGroup = monsterGroup.Name, SpriteName = name };
                who.PoseSprites[idle.Id] = look;
            }
            _characterDatabase.Characters.Add(who);
        }
    }
}
