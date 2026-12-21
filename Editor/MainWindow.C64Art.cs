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
        SpriteEntry Sprite(string name, string file) => new() { Name = name, FilePath = Path.Combine(to, file), Frames = { new SpriteFrame { FilePath = Path.Combine(to, file) } } };

        // The terrain: the map's tileset (Add Map: "C64 World"), 16 x 16.
        _spriteDatabase.EnsureTilesetGroup().Sprites.Add(Sprite("C64 World", "tiles.png"));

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
