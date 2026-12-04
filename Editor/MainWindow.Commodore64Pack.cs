using System.IO;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>Ultima 5 Commodore 64 mode: the game's data for the 6502 player (Engine/Commodore64Pack.cs) - the starting map's squares
/// (its ground and the objects standing on each, drawn together), which ones block, where the game starts, the Avatar's look.</summary>
public partial class MainWindow
{
    private byte[] Commodore64GameData()
    {
        var map = _worlds.FirstOrDefault() ?? _map ?? throw new InvalidOperationException("There is no map.");
        var layers = map.Layers.Where(l => l.Floor <= 1).ToList();
        var objectsAt = map.Objects.Where(o => o.ContainerInstanceId < 0).GroupBy(o => (o.X, o.Y)).ToDictionary(g => g.Key, g => g.OrderBy(o => o.Z).ToList());
        var pictureOf = new Dictionary<int, uint[]?>();
        uint[]? ObjectPicture(int id)
        {
            if (pictureOf.TryGetValue(id, out var p)) return p;
            var def = _objectDatabase.Objects.FirstOrDefault(o => o.Id == id);
            var sprite = def is null ? null : _spriteDatabase.Groups.FirstOrDefault(g => g.Name == def.SpriteGroup)?.Sprites.FirstOrDefault(s => s.Name == def.SpriteName)
                                             ?? _spriteDatabase.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == def.SpriteName);
            string? file = sprite?.Frames.FirstOrDefault()?.FilePath;
            p = file is not null && File.Exists(file) ? FitInto16(file) : null;
            pictureOf[id] = p;
            return p;
        }
        static void Over(uint[] into, uint[] top)
        {
            for (int i = 0; i < 256; i++) if ((top[i] >> 24) >= 128) into[i] = top[i];
        }
        (string Key, uint[]? Picture, bool Blocked) Square(int x, int y)
        {
            var pic = new uint[256];
            var key = new System.Text.StringBuilder();
            bool any = false, blocked = false;
            foreach (var l in layers)
            {
                int t = l.GetTile(x, y, map.Width);
                if (t < 0) continue;
                string sheet = map.Tileset.SheetNameOf(t);
                int local = TileSheets.Local(t);
                key.Append(sheet).Append(':').Append(local).Append('|');
                if (TilePixels(sheet, local) is { } px) { Over(pic, px); any = true; }
                if (!_tilePropertiesDatabase.GetOrCreate(sheet, local).Walkable) blocked = true;
            }
            if (objectsAt.TryGetValue((x, y), out var things))
                foreach (var o in things)
                {
                    key.Append('o').Append(o.ObjectId).Append('|');
                    if (ObjectPicture(o.ObjectId) is { } px) { Over(pic, px); any = true; }
                    var def = _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId);
                    if (def is not null && (def.IsSolid || def.Type is ObjectType.Wall or ObjectType.Door)) blocked = true;
                }
            return (key.ToString(), any ? pic : null, blocked);
        }
        int sx = map.StartX >= 0 ? map.StartX : 0, sy = map.StartY >= 0 ? map.StartY : 0;
        var avatar = AvatarPictures().FirstOrDefault();
        // The people on the map (not the main character): their Idle look facing south, one picture for each who look alike.
        var player = PlayerCharacter();
        var looks = new Dictionary<int, uint[]>();
        var people = new List<(int X, int Y, uint[] Picture)>();
        var talks = new List<byte[]?>();
        var variables = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        int Variable(string name) { if (!variables.TryGetValue(name, out int n)) variables[name] = n = Math.Min(127, variables.Count); return n; } // 128 on the C64
        foreach (var placed in map.Characters.Take(Commodore64Limits.MaxCharactersPerMap))
        {
            var who = _characterDatabase.Characters.FirstOrDefault(c => c.Id == placed.CharacterId);
            if (who is null || who == player) continue;
            if (!looks.TryGetValue(who.Id, out var pic))
            {
                var file = LookFiles(who).FirstOrDefault();
                pic = file is not null && File.Exists(file) ? FitInto16(file) : new uint[256];
                looks[who.Id] = pic;
            }
            people.Add((placed.X, placed.Y, pic));
            // Their talk (Character Editor > Talk): the same code the Apple IIgs runs; the C64 does Say, Ask, Jump, Set / If Variable, More.
            byte[]? talk = null;
            if (who.TalkCommands.Count > 0) { AppleIIgsTalk.Compile(who.TalkCommands, Variable, out var code); talk = code; }
            talks.Add(talk);
        }
        return Commodore64Pack.Pack(Math.Min(map.Width, Commodore64Limits.MaxMapWidth), Math.Min(map.Height, Commodore64Limits.MaxMapHeight), Square, sx, sy, avatar, player?.Name ?? "Avatar", people, talks);
    }
}
