using System.IO;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>Ultima 5 Commodore 64 mode: the game for the 6502 player (Engine/Commodore64Pack.cs) - every map of the Maps tab (the
/// first is where the game starts): its squares (the ground and the objects standing on each, drawn together), which ones block, its
/// people (their look, their Talk), its square events (stepped on; E / K: By Run Event Here) - the talks and events compiled by the
/// same compiler as the Apple IIgs's (Engine/AppleIIgsTalk.cs).</summary>
public partial class MainWindow
{
    /// <summary>The disks after the first the last C64 build made (disk 2, 3 ...), written beside it.</summary>
    private readonly List<D81Disk> _c64MoreDisks = new();

    private byte[] Commodore64Game(D81Disk disk, ushort key, byte[] playerPrg, byte[]? extra = null, byte[]? extra2 = null, byte[]? extra3 = null, byte[]? extra4 = null)
    {
        var worlds = _worlds.Count > 0 ? _worlds.Take(Commodore64Limits.MaxMaps).ToList() : _map is null ? new List<MapData>() : new List<MapData> { _map };
        if (worlds.Count == 0) throw new InvalidOperationException("There is no map.");
        using var onTables = new WholeSquares(worlds, _objectDatabase); // (MainWindow.AppleIIgs.cs)
        var player = PlayerCharacter();
        var variables = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        int Variable(string name) { if (!variables.TryGetValue(name, out int n)) variables[name] = n = Math.Min(116, variables.Count); return n; } // 117 on the C64 (the last 3 of its 120 keep the party's magic points, b886) (more: refused below - they shared one before b859)
        int WorldIndex(int id) => worlds.FindIndex(w => w.Id == id);
        // The talks' and events' items and stats as the C64 has them (extra.s): an item's name number (shared with the packer),
        // the Avatar's numbers 0 hits, 1 most, 2 STR, 3 DEX, 4 INT, 5 level, 6 exp, 7 mana.
        var itemNames = new List<(string Name, int Kind, int Power)>();
        int ItemNumber(string name, int kind, int power)
        {
            name = name.Length > 16 ? name[..16] : name;
            int i = itemNames.FindIndex(t => t.Name == name);
            if (i < 0) { if (itemNames.Count >= 200) return 0; itemNames.Add((name, kind, power)); i = itemNames.Count - 1; }
            return i;
        }
        _c64UseEvent.Clear();
        foreach (var ud in _objectDatabase.Objects.Where(d => Commodore64Takeable(d) && d.Type is not (ObjectType.Weapon or ObjectType.Armor or ObjectType.Money or ObjectType.Spellbook or ObjectType.Lockpick or ObjectType.LightSource)
                     && d.EventPages.Any(p => p.Conditions.TriggerConditionBased == BookTriggerConditionBased.ByUseItem && p.Conditions.TriggerItemReference is null)).Take(16))
            _c64UseEvent[ud.Id] = (byte)(0xB0 + _c64UseEvent.Count);
        foreach (var way in new[] { "North", "East", "South", "West" }) ItemNumber(way, 0, 0); // (Ask For Direction's direction is a word: together)
        ScriptExpression.C64Text = text => ItemNumber(text, 0, 0); // a text in a formula: its number among the names
        // SID songs (the SID Composer's): a map's own music (Edit > Map Ambient Sounds: the first that is one) goes with the map; every
        // other - the sound effects, the combat music, the songs events play - in the music bank (Play Sound / Play Music: its number)
        var sidSongs = _resourceDatabase.Entries.Where(r => r.SidSong is not null).ToList();
        SidSong? SongOf(int id) => sidSongs.FirstOrDefault(r => r.Id == id) is { } r && SidSong.FromJson(r.SidSong!) is { } s ? s : null;
        int MapSongId(MapData w) => new[] { w.Ambient.DaySoundId, w.Ambient.DawnSoundId, w.Ambient.DuskSoundId, w.Ambient.NightSoundId }.FirstOrDefault(id => SongOf(id) is not null, -1);
        var ownSongs = worlds.Select(MapSongId).Where(id => id >= 0).ToHashSet();
        int combatId = _systemSettings.Combat.Music.Battle.MusicId;
        var bankIds = sidSongs.Select(r => r.Id).Where(id => !ownSongs.Contains(id) || id == combatId).ToList();
        int SoundNumber(int id) => bankIds.IndexOf(id); // (-1: not in the bank - a map's own music only)
        var c64Pictures = new List<byte[]>(); var c64PicAt = new Dictionary<string, int>();
        var env = new AppleIIgsTalk.Env
        {
            Projectile = id => int.TryParse(id, out int pid) && _objectDatabase.Objects.FirstOrDefault(o => o.Id == pid) is { } pd
                ? pd.Type == ObjectType.Ammo && pd.Ammo.DamageBonus > 0 ? (Math.Min(255, pd.Ammo.DamageBonus), Math.Min(255, pd.Ammo.DamageBonus))
                : (Math.Clamp(Math.Min(pd.Projectile.DamageMin, pd.Projectile.DamageMax), 0, 254), Math.Clamp(Math.Max(pd.Projectile.DamageMin, pd.Projectile.DamageMax), 0, 254)) : null,
            ProjectileRange = id => int.TryParse(id, out int rid) && _objectDatabase.Objects.FirstOrDefault(o => o.Id == rid) is { } rd ? Math.Clamp((rd.Projectile.RangeTiles + 1) / 2, 1, 64) : 6,
            Names = new ScriptExpression.IIgsNames
            {
                Stat = n => _statDatabase.Stats.FirstOrDefault(st => string.Equals(st.Name, n.Trim(), StringComparison.OrdinalIgnoreCase))?.Kind switch
                {
                    BuiltInStatKind.Hits => 0, BuiltInStatKind.Strength => 2, BuiltInStatKind.Dexterity => 3, BuiltInStatKind.Intelligence => 4,
                    BuiltInStatKind.Level => 5, BuiltInStatKind.Exp => 6, BuiltInStatKind.Mana => 7, _ => -1
                },
                Item = n => _objectDatabase.Objects.Any(o => string.Equals(o.Name, n.Trim(), StringComparison.OrdinalIgnoreCase)) ? ItemNumber(_objectDatabase.Objects.First(o => string.Equals(o.Name, n.Trim(), StringComparison.OrdinalIgnoreCase)).Name, 0, 0) : -1
            },
            C64Picture = (group, name, cx, cy, cw, ch) =>
            {
                string pk = $"{group}/{name}/{cx}/{cy}/{cw}/{ch}";
                if (c64PicAt.TryGetValue(pk, out int known)) return known;
                var sp = _spriteDatabase.Groups.FirstOrDefault(g => g.Name == group)?.Sprites.FirstOrDefault(s => s.Name == name) ?? _spriteDatabase.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == name);
                var files = sp?.Frames.Select(f => f.FilePath).Where(File.Exists).Take(8).ToList() ?? new();
                if (files.Count == 0 || c64Pictures.Count + files.Count > 64) return -1;
                int first = c64Pictures.Count;
                foreach (var file in files) c64Pictures.Add(Commodore64Pack.Picture(FitPicture(file, cw * 8, ch * 8), cx, cy, cw, ch)); // (an animation: each frame streamed from the 1581 in turn)
                return c64PicAt[pk] = first | files.Count << 16;
            },
            ViewSize = _systemSettings.Ultima6.Hud.First(HudPieceKind.GameView) is { } gvp ? (gvp.Width, gvp.Height) : (176, 176),
            Common = id => _systemSettings.CommonEvents.FirstOrDefault(c => c.Id == id)?.Commands,
            CommonParameters = id => _systemSettings.CommonEvents.FirstOrDefault(c => c.Id == id)?.Parameters,
            LevelEvent = name => _systemSettings.Ultima6.Active?.Events.FirstOrDefault(e => string.Equals(e.Name, name.Trim(), StringComparison.OrdinalIgnoreCase))?.Commands,
            Item = (category, itemId) =>
            {
                if (!Enum.TryParse<ReferencedItemCategory>(category, out var cat) || !int.TryParse(itemId, out int id)) return null;
                string name = DollLook.ItemName(new ItemReference { Category = cat, ItemId = id }, _objectDatabase, _bookDatabase, _containerDatabase);
                var (k, pw) = cat == ReferencedItemCategory.Object && _objectDatabase.Objects.FirstOrDefault(o => o.Id == id) is { } d ? C64Kind(d) : (0, 0);
                return (ItemNumber(name, k, pw), 0, 0, 0, 0);
            },
            SpellIndex = name => Commodore64Spells().FindIndex(s => s.Spell.Name.Equals(name, StringComparison.OrdinalIgnoreCase)),
            Stat = id => _statDatabase.Stats.FirstOrDefault(st => st.Id.ToString() == id)?.Kind switch
            {
                BuiltInStatKind.Hits => 0, BuiltInStatKind.Strength => 2, BuiltInStatKind.Dexterity => 3, BuiltInStatKind.Intelligence => 4,
                BuiltInStatKind.Level => 5, BuiltInStatKind.Exp => 6, BuiltInStatKind.Mana => 7, _ => -1
            }
        };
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
        // A thing the party can pick up (Get): portable, not solid, not part of the house (walls, doors, furniture, stairs...).
        bool Takeable(WorldObject? def) => Commodore64Takeable(def);
        var looks = new Dictionary<int, uint[]>();
        var boardedOf = new Dictionary<int, uint[]?>();
        var waysOf = new Dictionary<int, uint[][]?>();
        var maps = new List<Commodore64Pack.Map>();
        // What events change on the maps, known before anything is compiled: the things put there (packed from the start, hidden) and the ones
        // taken away (each a thing of its map, with its own bit).
        var changes = new List<Commodore64Pack.Change>();
        int curWorld = -1; (int X, int Y)? selfAt = null; // the map (-1: a Command Key, any) and the square of the event being compiled
        var plan = Commodore64WorldPlan(worlds);
        var thingNumber = new Dictionary<ObjectInstance, (int Map, int Thing)>(ReferenceEqualityComparer.Instance);
        var personAt = new Dictionary<string, (int Map, int Index)>();
        for (int wi = 0; wi < worlds.Count; wi++)
        {
            int n = 0;
            foreach (var pc in worlds[wi].Characters.Take(Commodore64Limits.MaxCharactersPerMap))
                if (_characterDatabase.Characters.FirstOrDefault(c => c.Id == pc.CharacterId) is { } pw && pw != player) personAt.TryAdd(pw.Id.ToString(), (wi, n++));
        }
        (int, int)? Who(string id) => personAt.TryGetValue(id, out var pa) ? pa : null;
        Func<int, int, int, int, (string, uint[]?, bool, bool, string?)?>? tileLook = null; // a square with another tile painted
        env.ItemName = (cat, id) => DollLook.ItemName(new ItemReference { Category = cat, ItemId = id }, _objectDatabase, _bookDatabase, _containerDatabase);
        env.C64Money = cmd => cmd.Get("Category") is "" or "Object" && int.TryParse(cmd.Get("ItemId"), out int mid) && _objectDatabase.Objects.FirstOrDefault(o => o.Id == mid) is { Type: ObjectType.Money }
            ? int.TryParse(cmd.Get("Quantity"), out int q) ? Math.Max(1, q) : 1 : null;
        env.C64World = cmd =>
        {
            var made = new List<int>();
            void Add(Commodore64Pack.Change c)
            {
                int n = changes.IndexOf(c); // (the same change asked for twice: once in the table)
                if (n < 0) { if (changes.Count >= 256) throw new InvalidOperationException("The game's events change more than 256 squares and things - the Commodore 64 holds 256."); n = changes.Count; changes.Add(c); }
                made.Add(n);
            }
            var on = curWorld >= 0 ? new[] { curWorld } : Enumerable.Range(0, worlds.Count).ToArray();
            if (cmd.Type is EventCommandType.CreateObject)
            {
                foreach (int wi in on) foreach (var inst in plan.CreatedBy(cmd, wi, selfAt)) if (thingNumber.TryGetValue(inst, out var tn)) Add(new(wi, inst.X, inst.Y, tn.Thing, There: true));
                return made.Count > 0 ? made : null;
            }
            if (cmd.Type is EventCommandType.DeleteObject or EventCommandType.DeleteObjectSelf)
            {
                foreach (int wi in on) foreach (var inst in plan.DeletedBy(cmd, wi, selfAt)) if (thingNumber.TryGetValue(inst, out var tn)) Add(new(wi, inst.X, inst.Y, tn.Thing));
                return made.Count > 0 ? made : null;
            }
            if (!int.TryParse(cmd.Get("X"), out int x) || !int.TryParse(cmd.Get("Y"), out int y)) return null;
            if (cmd.Type == EventCommandType.SetDoorState)
            {
                foreach (int wi in on)
                    if (worlds[wi].Objects.Any(o => o.X == x && o.Y == y && _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId)?.Type == ObjectType.Door))
                        Add(new(wi, x, y, Door: cmd.Get("Value") is "Locked" or "Closed" or "Unlocked" ? cmd.Get("Value") : "Open"));
                return made.Count > 0 ? made : null;
            }
            if (!int.TryParse(cmd.Get("TileIndex").Trim(), out int tileNo)) return null; // Change Tile
            foreach (int wi in on) if (x >= 0 && y >= 0 && x < worlds[wi].Width && y < worlds[wi].Height && tileLook!(wi, x, y, tileNo) is { } lk) Add(new(wi, x, y, Look: lk));
            return made;
        };
        tileLook = (wi, x, y, tileNo) =>
        {
            // The ground with that tile painted on it (the layer the Map Editor paints), and what stands there.
            var wm = worlds[wi]; var paint = wm.LayerForFloor(1);
            var px = new uint[256]; string key = "tile|"; bool blocked = false, stops = false; string? name = null;
            foreach (var l in wm.Layers.Where(l => l.Floor <= 1))
            {
                int tl = ReferenceEquals(l, paint) ? tileNo : l.GetTile(x, y, wm.Width);
                if (tl < 0) continue;
                string sheet = wm.Tileset.SheetNameOf(tl); int local = TileSheets.Local(tl);
                key += $"{sheet}:{local}|";
                if (TilePixels(sheet, local) is { } p) Over(px, p);
                var props = _tilePropertiesDatabase.GetOrCreate(sheet, local);
                blocked = !props.Walkable; stops |= props.BlocksMissiles;
            }
            foreach (var o in wm.Objects.Where(o => o.ContainerInstanceId < 0 && o.X == x && o.Y == y).OrderBy(o => o.Z))
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { } def)
                {
                    key += $"o{def.Id}|";
                    if (ObjectPicture(def.Id) is { } p) Over(px, p);
                    if (def.IsSolid || def.Type is ObjectType.Wall or ObjectType.Door) blocked = stops = true;
                    if (def.Type is not (ObjectType.Tile or ObjectType.Roof)) name = def.Name;
                }
            return (key, px, blocked, stops, name);
        };
        foreach (var world in worlds)
        {
            var layers = world.Layers.Where(l => l.Floor <= 1).ToList();
            // Containers and books on the ground (the Map Editor's Items): drawn, named; a container opened (U, O), a book picked up or read.
            var itemsAt = world.Items.Where(i => i.Category is ReferencedItemCategory.Container or ReferencedItemCategory.Book && MapFloors.FloorOfLift(i.Z) == 1).GroupBy(i => (i.X, i.Y)).ToDictionary(g => g.Key, g => g.OrderBy(i => i.Z).ToList());
            PlaceableItemBase? ItemDef(PlacedItemInstance i) => i.Category == ReferencedItemCategory.Book ? _bookDatabase.Books.FirstOrDefault(b => b.Id == i.ItemId) : _containerDatabase.Containers.FirstOrDefault(c => c.Id == i.ItemId);
            bool BookTaken(PlacedItemInstance i) => i.Category == ReferencedItemCategory.Book && ItemDef(i) is { CanBePicked: true, IsSolid: false };
            curWorld = worlds.IndexOf(world);
            var put = plan.Created.TryGetValue(curWorld, out var pc0) ? pc0 : new List<ObjectInstance>();
            var objectsAt = world.Objects.Concat(put).Where(o => o.ContainerInstanceId < 0).GroupBy(o => (o.X, o.Y)).ToDictionary(g => g.Key, g => g.OrderBy(o => o.Z).ToList());
            var m = new Commodore64Pack.Map
            {
                Width = world.Width, Height = world.Height,
                StartX = world.StartX >= 0 ? world.StartX : 0, StartY = world.StartY >= 0 ? world.StartY : 0,
            };
            (string, uint[]?, bool) Build(int x, int y, bool withThings, ObjectInstance? without = null)
                {
                    var pic = new uint[256];
                    var k = new System.Text.StringBuilder();
                    bool any = false, blocked = false;
                    foreach (var l in layers)
                    {
                        int t = l.GetTile(x, y, world.Width);
                        if (t < 0) continue;
                        string sheet = world.Tileset.SheetNameOf(t);
                        int local = TileSheets.Local(t);
                        k.Append(sheet).Append(':').Append(local).Append('|');
                        if (TilePixels(sheet, local) is { } px) { Over(pic, px); any = true; }
                        blocked = !_tilePropertiesDatabase.GetOrCreate(sheet, local).Walkable; // the top tile's rules (the overlay over the ground)
                    }
                    if (objectsAt.TryGetValue((x, y), out var things))
                        foreach (var o in things)
                        {
                            if (o == without) continue;
                            if (!withThings && Takeable(_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId))) continue;
                            k.Append('o').Append(o.ObjectId).Append('|');
                            if (ObjectPicture(o.ObjectId) is { } px) { Over(pic, px); any = true; }
                            var def = _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId);
                            if (def is not null && (def.IsSolid || def.Type is ObjectType.Wall or ObjectType.Door)) blocked = true;
                        }
                    if (itemsAt.TryGetValue((x, y), out var items))
                        foreach (var i in items)
                        {
                            if (!withThings && BookTaken(i) || ItemDef(i) is not { } idef) continue;
                            k.Append(i.Category == ReferencedItemCategory.Book ? 'b' : 'c').Append(i.ItemId).Append('|');
                            string? file = DollLook.ItemSprite(i.Category, i.ItemId, _objectDatabase, _bookDatabase, _containerDatabase, _spriteDatabase)?.Frames.FirstOrDefault()?.FilePath;
                            if (file is not null && File.Exists(file)) { Over(pic, FitInto16(file)); any = true; }
                            if (idef.IsSolid) blocked = true;
                        }
                    return (k.ToString(), any ? pic : null, blocked);
                }
            m.Square = (x, y) => Build(x, y, true);
            m.Ground = (x, y) => Build(x, y, false);
            // Doors: the square closed and open, how it starts, its lock (Player/c64/extra4.s; Object Editor > Door).
            uint[]? LinkPicture(SpriteLink link) => link.IsSet && ObjectLooks.Find(_spriteDatabase, link.SpriteGroup, link.SpriteName)?.Frames.FirstOrDefault()?.FilePath is { } f && File.Exists(f) ? FitInto16(f) : null;
            uint[] With(uint[]? ground, uint[]? top) { var p = ground is null ? new uint[256] : (uint[])ground.Clone(); if (top is not null) Over(p, top); return p; }
            m.DoorAt = (x, y) =>
            {
                if (!objectsAt.TryGetValue((x, y), out var there)) return null;
                var o = there.LastOrDefault(t => _objectDatabase.Objects.FirstOrDefault(d => d.Id == t.ObjectId)?.Type == ObjectType.Door);
                if (o is null || _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is not { } def) return null;
                var (gk, gpic, _) = Build(x, y, true, without: o);
                string keyName = def.Door.RequiredKeyItemId >= 0 ? _objectDatabase.Objects.FirstOrDefault(d => d.Id == def.Door.RequiredKeyItemId)?.Name ?? "" : "";
                if (keyName.Length > 0) ItemNumber(keyName, 0, 0);
                return new Commodore64Pack.Door(gk + "|" + def.Id, With(gpic, ObjectPicture(def.Id)), With(gpic, LinkPicture(def.Door.OpenSprite)), o.IsOpenRuntime ?? def.Door.StartsOpen,
                    (o.IsLockedRuntime ?? def.Door.StartsLocked) && !(o.IsOpenRuntime ?? def.Door.StartsOpen), def.Door.MagicallyLocked, keyName, def.Door.PickLockDifficulty, def.Name);
            };
            // Things Move Object can move (the Push key): one alone on its square, not part of the house, nor one to pick up.
            m.MovableAt = (x, y) =>
            {
                if (!objectsAt.TryGetValue((x, y), out var there) || there.Count != 1 || _objectDatabase.Objects.FirstOrDefault(d => d.Id == there[0].ObjectId) is not { } def) return null;
                if (Takeable(def) || def.Type is ObjectType.Wall or ObjectType.Door or ObjectType.Tile or ObjectType.Roof or ObjectType.Stairs or ObjectType.Window or ObjectType.Plant or ObjectType.Trap or ObjectType.Vehicle) return null;
                return ("o" + def.Id, ObjectPicture(def.Id), def.Name);
            };
            // A vehicle standing there (Object Editor > Vehicle): boarded with U and its way (ride.s).
            m.VehicleAt = !world.Objects.Any(o => _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId)?.Type == ObjectType.Vehicle) ? null : (x, y) =>
            {
                if (!objectsAt.TryGetValue((x, y), out var there) || there.LastOrDefault(o => _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId)?.Type == ObjectType.Vehicle) is not { } o) return null;
                var def = _objectDatabase.Objects.First(d => d.Id == o.ObjectId);
                if (ObjectPicture(def.Id) is not { } standing) return null;
                if (!boardedOf.TryGetValue(def.Id, out var boarded)) boardedOf[def.Id] = boarded = def.Ride.Mounted.Concat(def.Ride.Idle).Select(LinkPicture).FirstOrDefault(p => p is not null) ?? standing;
                string deed = def.Ride.DeedObjectId >= 0 ? _objectDatabase.Objects.FirstOrDefault(d => d.Id == def.Ride.DeedObjectId)?.Name ?? "" : "";
                if (deed.Length > 0) ItemNumber(deed, 0, 0);
                // Its four ways (Object Editor > Vehicle > Mounted: south, north, east, west) - as N, E, S, W; one picture for all: one look.
                if (!waysOf.TryGetValue(def.Id, out var ways))
                {
                    var four = new[] { 1, 2, 0, 3 }.Select(i => LinkPicture(def.Ride.Mounted[i])).ToArray();
                    waysOf[def.Id] = ways = four.All(p => p is not null) && four.Skip(1).Any(p => !p!.SequenceEqual(four[0]!)) ? four.Select(p => (uint[])p!.Clone()).ToArray() : null;
                }
                return new Commodore64Pack.Vehicle(def.Id.ToString(), standing, boarded!, def.Name, def.Ride.Kind switch { MovementKind.Sea => def.Ride.Sails ? 4 : 2, MovementKind.Air => 3, _ => 1 }, deed, def.IsSolid, ways);
            };
            m.WaterAt = (x, y) =>
            {
                bool wet = false;
                foreach (var l in layers) { int t = l.GetTile(x, y, world.Width); if (t >= 0) wet = _tilePropertiesDatabase.GetOrCreate(world.Tileset.SheetNameOf(t), TileSheets.Local(t)).IsWater; }
                return wet && (!objectsAt.TryGetValue((x, y), out var there) || there.All(o => _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is not { IsSolid: true } d || d.Type == ObjectType.Vehicle));
            };
            m.Ground = (x, y) => m.VehicleAt?.Invoke(x, y) is not null ? Build(x, y, false, without: objectsAt[(x, y)].Last(o => _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId)?.Type == ObjectType.Vehicle)) : m.MovableAt(x, y) is not null ? Build(x, y, false, without: objectsAt[(x, y)][0]) : Build(x, y, false);
            // A missile stops at a tile that blocks them (Tile Properties) and at a solid object, a wall, a window.
            m.StopsMissile = (x, y) =>
            {
                foreach (var l in layers)
                {
                    int t = l.GetTile(x, y, world.Width);
                    if (t >= 0 && _tilePropertiesDatabase.GetOrCreate(world.Tileset.SheetNameOf(t), TileSheets.Local(t)).BlocksMissiles) return true;
                }
                return objectsAt.TryGetValue((x, y), out var there) && there.Any(o => _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { } d && (d.IsSolid || d.Type is ObjectType.Wall));
            };
            // The thing standing there (Look, Search: the one on top, as Windows' Ask For Direction).
            m.NameAt = (x, y) => objectsAt.TryGetValue((x, y), out var there)
                ? there.Select(o => _objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId)).LastOrDefault(d => d is not null && d.Type is not (ObjectType.Tile or ObjectType.Roof))?.Name : null;
            var objectName = m.NameAt;
            m.NameAt = (x, y) => itemsAt.TryGetValue((x, y), out var on) && ItemDef(on[^1]) is { } od ? od.Name : objectName(x, y);
            m.BoxAt = (x, y) =>
            {
                if (!itemsAt.TryGetValue((x, y), out var on) || on.LastOrDefault(i => i.Category == ReferencedItemCategory.Container) is not { } i || ItemDef(i) is not ContainerData data) return null;
                bool magic = i.IsMagicLockedRuntime ?? data.IsMagicallyLocked, locked = magic || (i.IsLockedRuntime ?? data.IsLocked);
                int needKey = ContainerLock.KeyOf(i, data); // this placed one's own key / picking, else its kind's (b1102)
                string keyName = needKey >= 0 ? _objectDatabase.Objects.FirstOrDefault(d => d.Id == needKey)?.Name ?? "" : "";
                if (locked && keyName.Length > 0) ItemNumber(keyName, 0, 0);
                return new Commodore64Pack.Box(data.Id.ToString(), locked, magic, locked ? keyName : "", ContainerLock.PickOf(i, data), data.Name);
            };
            // What lies in them (a bag in a chest: what is in the bag with it), a stack up to 5 of a kind.
            void Inside(int x, int y, List<InventoryItemInstance> contents)
            {
                foreach (var it in contents)
                {
                    if (it.Category == ReferencedItemCategory.Container)
                        { Inside(x, y, it.Contents.Count > 0 ? it.Contents : _containerDatabase.Containers.FirstOrDefault(c => c.Id == it.ItemId)?.StartingContents ?? new()); continue; }
                    var def = it.Category == ReferencedItemCategory.Object ? _objectDatabase.Objects.FirstOrDefault(d => d.Id == it.ItemId) : null;
                    var (ik, ip) = def is null ? (0, 0) : C64Kind(def);
                    string name = DollLook.ItemName(new ItemReference { Category = it.Category, ItemId = it.ItemId }, _objectDatabase, _bookDatabase, _containerDatabase);
                    int times = Math.Clamp(it.Quantity, 1, 5);
                    if (def is not null) (name, ik, ip, times) = C64Heap(def, it.Quantity);
                    for (int n = 0; n < times; n++) m.Inside.Add((x, y, name, ik, ip));
                }
            }
            foreach (var ((bx, by), on) in itemsAt)
                foreach (var i in on)
                    if (i.Category == ReferencedItemCategory.Container && ItemDef(i) is ContainerData box) Inside(bx, by, i.InstanceId != 0 ? i.Contents : i.OwnContents ?? box.StartingContents);
                    else if (BookTaken(i)) m.Things.Add((bx, by, ItemDef(i)!.Name, 0, 0));
            var bare = new Dictionary<int, ObjectInstance>();
            foreach (var o in world.Objects.Concat(put).Where(o => o.ContainerInstanceId < 0))
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { } td && (Takeable(td) || put.Contains(o) || plan.Deleted.Contains(o)))
                {
                    var (tname, tk, tp, _) = C64Heap(td, o.Quantity);
                    int tn = m.Things.Count;
                    thingNumber[o] = (curWorld, tn);
                    if (put.Contains(o)) m.Hidden.Add(tn);
                    if (!Takeable(td)) m.Fixtures.Add(tn);
                    if (!Takeable(td) || put.Contains(o)) bare[tn] = o; // its square without it: whatever else stands there
                    m.Things.Add((o.X, o.Y, tname, tk, tp));
                }
            m.BareOf = n => bare.TryGetValue(n, out var bo) ? Build(bo.X, bo.Y, true, without: bo) : null;
            // The people (not the main character): their Idle look facing south; their Talk.
            foreach (var placed in world.Characters.Take(Commodore64Limits.MaxCharactersPerMap))
            {
                var who = _characterDatabase.Characters.FirstOrDefault(c => c.Id == placed.CharacterId);
                if (who is null || who == player) continue;
                if (!looks.TryGetValue(who.Id, out var pic))
                {
                    var file = LookFiles(who).FirstOrDefault();
                    pic = file is not null && File.Exists(file) ? FitInto16(file) : new uint[256];
                    looks[who.Id] = pic;
                }
                byte[]? talk = null;
                // Its portrait (Character Editor > Face) at the view's top left while it talks: 7 x 8 cells (scene.s).
                var talkWith = who.TalkCommands;
                if (talkWith.Count > 0 && who.FaceSpriteName.Length > 0 && env.C64Picture!(who.FaceSpriteGroup, who.FaceSpriteName, 0, 0, 7, 8) is int face and >= 0)
                    talkWith = new List<EventCommand> { new() { Type = EventCommandType.Comment, Parameters = { ["C64Portrait"] = (face & 0xFFFF).ToString() } } }.Concat(talkWith).ToList();
                if (who.TalkCommands.Count > 0) { AppleIIgsTalk.Compile(talkWith, Variable, out var code, sound: SoundNumber, world: WorldIndex, who: Who, env: env); talk = code; }
                m.People.Add((placed.X, placed.Y, pic, talk));
                m.PeopleNames.Add(who.Name);
                m.PeopleExperience.Add(_statDatabase.Stats.FirstOrDefault(st => st.Kind == BuiltInStatKind.Exp) is { } xs && who.StatValues.TryGetValue(xs.Id, out var xv) && int.TryParse(xv, out int xn) ? xn : 0);
                // Its schedule (Exult's 3-hour periods), as the Apple IIgs packs it: its spot, or where it was placed.
                m.Schedules.Add(who.Schedules.Where(e => e.Period is >= 0 and <= 7)
                    .Select(e => (e.Period, AppleIIgsGamePack.ActivityCode(e.Type), e.X >= 0 && e.X < world.Width ? e.X : placed.X, e.Y >= 0 && e.Y < world.Height ? e.Y : placed.Y)).ToList());
                // Fighting: hostile (their faction attacks the Avatar's; everyone on a combat map), hit points, strength.
                int Num(BuiltInStatKind kind, int fallback) => _statDatabase.Stats.FirstOrDefault(st => st.Kind == kind) is { } sd && who.StatValues.TryGetValue(sd.Id, out var v) && int.TryParse(v, out int n) && n > 0 ? n : fallback;
                bool hostile = world.IsCombatMap || (player is not null && _factionDatabase.BehaviorToward(who.FactionId, player.FactionId) == FactionBehavior.Attack);
                var (weapon, armour) = C64Gear(who);
                m.Fighters.Add((hostile, Num(BuiltInStatKind.Hits, 10), Num(BuiltInStatKind.Strength, 10), weapon, armour));
                m.PeopleDexterity.Add(Num(BuiltInStatKind.Dexterity, 10));
                m.PeopleMana.Add(Num(BuiltInStatKind.Mana, 0));
                m.PeopleLevel.Add(Num(BuiltInStatKind.Level, 1));
            }
            // The square events: stepped on (1), stepped off (3), E / K - By Run Event Here (4), Always (5); variable conditions kept. With
            // them the pages of what stands there (a thing's, a container's): the same, and By Use Item (12: U, O), By Pickup Item (8: G).
            List<AppleIIgsTalk.EventPage> PagesOf(IEnumerable<BookEventPage> from, bool owner, bool takeable)
            {
                var pages = new List<AppleIIgsTalk.EventPage>();
                foreach (var page in from)
                {
                    var c = page.Conditions;
                    int trigger = Commodore64Trigger(c, owner, takeable);
                    if (trigger == 0) continue;
                    var conds = new List<(int Variable, int Test, int Value, bool Or)>();
                    if (c.ConditionInACondition)
                        for (int i = 0; i < c.VariableConditions.Count; i++)
                        {
                            var e = c.VariableConditions[i];
                            var v = _variableDatabase.Variables.FirstOrDefault(x => x.Id == e.VariableId);
                            if (v is null || e.Mode == VariableConditionMode.String) continue;
                            int test = e.Comparison switch
                            {
                                ConditionComparisonOperator.NotEqual => 1, ConditionComparisonOperator.GreaterThan => 2, ConditionComparisonOperator.LessThan => 3,
                                ConditionComparisonOperator.GreaterOrEqual => 4, ConditionComparisonOperator.LessOrEqual => 5, _ => 0
                            };
                            int value = e.Mode == VariableConditionMode.Boolean ? (bool.TryParse(e.Value, out bool b) && b ? 1 : 0) : int.TryParse(e.Value, out int n) ? n : 0;
                            conds.Add((Variable(v.Name), test, value, i > 0 && c.VariableConditions[i - 1].NextOperator == ConditionLogicOperator.Or));
                        }
                    pages.Add(new AppleIIgsTalk.EventPage(trigger, -1, 2, conds, page.Commands));
                }
                return pages;
            }
            var pagesAt = new Dictionary<(int X, int Y), List<AppleIIgsTalk.EventPage>>();
            void PagesAt(int x, int y, List<AppleIIgsTalk.EventPage> more)
            {
                if (more.Count == 0) return;
                if (!pagesAt.TryGetValue((x, y), out var list)) pagesAt[(x, y)] = list = new();
                list.AddRange(more);
            }
            foreach (var ev in world.Events.Where(e => e.Floor <= 1 && e.X >= 0 && e.Y >= 0)) PagesAt(ev.X, ev.Y, PagesOf(ev.EventPages, false, false));
            foreach (var o in world.Objects.Concat(put).Where(o => o.ContainerInstanceId < 0 && o.X >= 0 && o.Y >= 0))
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { } od && (od.EventPages.Count > 0 || od.Type == ObjectType.Trap))
                    PagesAt(o.X, o.Y, PagesOf(od.EventPages, true, Takeable(od)).Concat(Trap(od)).Select(p => p.Trigger != 8 && thingNumber.TryGetValue(o, out var tn) ? p with { C64Thing = tn.Thing } : p).ToList());
            // A trap stepped on (Object Editor > Trap, on the ground or explosive): its damage, its ailment.
            static List<AppleIIgsTalk.EventPage> Trap(WorldObject d) => d.Type != ObjectType.Trap || d.Trap.Kind == TrapKind.Shooting ? new() : new()
            {
                new AppleIIgsTalk.EventPage(1, -1, 2, new(), new() { new EventCommand { Type = EventCommandType.ChangeHp, Parameters = { ["C64Trap"] =
                    $"{Math.Clamp(Math.Min(d.Trap.DamageMin, d.Trap.DamageMax), 0, 200)},{Math.Clamp(Math.Max(d.Trap.DamageMin, d.Trap.DamageMax), 0, 200)},{d.Trap.Ailment switch { TrapAilment.Poisoned => 1, TrapAilment.Asleep => 2, TrapAilment.Paralyzed => 4, _ => 0 }}" } } })
            };
            // A shooting trap (Object Editor > Trap > Shooting; U6GameWindow.Projectiles.cs FireTrap): its missile from its square the way it shoots -
            // stepped on it, or (line of fire) stepping onto a square in its range ahead of it (tshoot.s). Once only: a hidden switch.
            foreach (var o in world.Objects.Concat(put).Where(o => o.ContainerInstanceId < 0 && o.X >= 0 && o.Y >= 0))
            {
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is not { Type: ObjectType.Trap, Trap.Kind: TrapKind.Shooting } st) continue;
                var (sdx, sdy) = st.Trap.ShootsToward(o.Facing) switch
                {
                    SpriteDirection.North => (0, -1), SpriteDirection.NorthEast => (1, -1), SpriteDirection.East => (1, 0), SpriteDirection.SouthEast => (1, 1),
                    SpriteDirection.South => (0, 1), SpriteDirection.SouthWest => (-1, 1), SpriteDirection.West => (-1, 0), _ => (-1, -1)
                };
                int reach = Math.Clamp((st.Trap.RangeTiles + 1) / 2, 1, 30);
                var missile = _objectDatabase.Objects.FirstOrDefault(d => d.Id == st.Trap.ProjectileObjectId);
                int least = missile is not null ? missile.Projectile.DamageMin : st.Trap.DamageMin, most = missile is not null ? missile.Projectile.DamageMax : st.Trap.DamageMax;
                int ail = st.Trap.Ailment switch { TrapAilment.Poisoned => 1, TrapAilment.Asleep => 2, TrapAilment.Paralyzed => 4, _ => 0 };
                var fire = new EventCommand { Type = EventCommandType.ChangeHp, IndentLevel = st.Trap.OneShot ? 1 : 0, Parameters = { ["C64Shoot"] =
                    $"{o.X},{o.Y},{sdx},{sdy},{reach},{Math.Clamp(Math.Min(least, most), 0, 200)},{Math.Clamp(Math.Max(least, most), 0, 200)},{ail}" } };
                var commands = new List<EventCommand>();
                string once = $"_shot{world.Id}_{o.X}_{o.Y}";
                if (st.Trap.OneShot) commands.Add(new EventCommand { Type = EventCommandType.ConditionalBranchSwitch, Parameters = { ["SwitchName"] = once, ["Value"] = "False" } });
                if (st.Trap.OneShot) commands.Add(new EventCommand { Type = EventCommandType.SetSwitch, IndentLevel = 1, Parameters = { ["SwitchName"] = once, ["Value"] = "True" } });
                commands.Add(fire);
                if (st.Trap.OneShot) commands.Add(new EventCommand { Type = EventCommandType.EndBranch });
                var page = new AppleIIgsTalk.EventPage(1, -1, 2, new(), commands);
                if (st.Trap.TriggeredBy == TrapTrigger.StepOn) PagesAt(o.X, o.Y, new() { page });
                else for (int k = 1; k <= reach; k++) { int lx = o.X + sdx * k, ly = o.Y + sdy * k; if (lx >= 0 && ly >= 0 && lx < world.Width && ly < world.Height) PagesAt(lx, ly, new() { page }); }
            }
            foreach (var ((ix, iy), on) in itemsAt)
                foreach (var i in on)
                    if (ItemDef(i) is ContainerData { EventPages.Count: > 0 } cd) PagesAt(ix, iy, PagesOf(cd.EventPages, true, false));
            foreach (var ((ex, ey), pages) in pagesAt)
            {
                ScriptExpression.IIgsSelfSquare = (ex, ey); selfAt = (ex, ey); // Self_X, Self_Y
                AppleIIgsTalk.CompileEvent(pages, Variable, out var code, out _, sound: SoundNumber, world: WorldIndex, who: Who, env: env);
                ScriptExpression.IIgsSelfSquare = null; selfAt = null;
                m.Events.Add((ex, ey, code));
            }
            // Ultima 5's combat: the combat map this map's fights use; on a combat map, the Avatar's start (its first party start).
            // The lit lights (Windows: their globes at night - U6GameWindow.Lighting.cs); the minutes a turn (Ultima 5).
            foreach (var o in world.Objects.Where(o => o.ContainerInstanceId < 0))
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { Type: ObjectType.LightSource } ld && (o.StartsLit ?? ld.Light.StartsLit))
                    m.Lights.Add((o.X, o.Y, U6Lighting.ObjectLevel(ld.Light.Brightness)));
            m.MinutesPerTurn = world.U5MinutesPerTurn;
            foreach (var z in world.Zones.Where(z => Zones.IsCave(z) && z.Floor == 1)) m.Caves.Add((z.X, z.Y, z.Width, z.Height)); // always dark
            if (world.IsCombatMap && bankIds.IndexOf(combatId) is int ci and >= 0) m.SongIndex = ci; // a fight: the combat music
            else if (MapSongId(world) is int ms and >= 0) m.Song = SongOf(ms)!.Compile(); // its own music, in its chunk
            if (world.IsDungeon3D)
            {
                // Ultima 5's 3D dungeon: drawn from the party's eyes in flat colours on the C64 (each slot's own colour; no pictures)
                m.Dungeon = true;
                foreach (var e in world.DungeonWalls.Where(e => e.Slot > 0)) m.Walls[(e.X, e.Y, e.Side == "W")] = e.Slot;
                for (int si = 1; si <= DungeonWalls.SlotCount; si++)
                {
                    var slot = _systemSettings.Ultima6.DungeonWallSlots.FirstOrDefault(d => d.Slot == si);
                    m.Slots.Add(slot is null ? (false, 0, 2, "") : (slot.Kind != DungeonObstruction.Open || slot.HasPicture, C64ColourOf(slot.Colour, 12), (int)slot.Kind, slot.Kind == DungeonObstruction.LockedKey ? slot.KeyItem : ""));
                }
                m.CeilingColour = C64ColourOf(world.DungeonLook.CeilingColour, 11);
                m.FloorColour = C64ColourOf(world.DungeonLook.FloorColour, 9);
            }

            m.CombatMap = world.CombatMapId >= 0 ? worlds.FindIndex(w => w.Id == world.CombatMapId) : -1;
            if (world.CombatStarts.FirstOrDefault(cs => !cs.Foe) is { } start) { m.CombatStartX = start.X; m.CombatStartY = start.Y; }
            maps.Add(m);
        }
        curWorld = -1;
        var keys = Commodore64Keys(cmds => { AppleIIgsTalk.Compile(cmds, Variable, out var code, sound: SoundNumber, world: WorldIndex, who: Who, env: env); return code; });
        // The magic (System Settings' spell system: the spellbook and its words): C hands over its code, part by part (magic1-4.s), and its pages.
        var spells = Commodore64Spells();
        ulong known = 0;
        // The leveling system (Leveling Editor): its events when a level is earned ($FA) and when rested ($FE); taken at once first, if levels rise by themselves.
        var system = _systemSettings.Ultima6.UseUltima7Leveling ? null : _systemSettings.Ultima6.Active;
        void LevelPart(byte key, params string[] triggers)
        {
            var commands = new List<EventCommand>();
            if (key == 0xFA)
            {
                commands.Add(new EventCommand { Type = EventCommandType.Calculate, Parameters = { ["Variable"] = "LevelWho", ["Formula"] = "\"" + (player?.Name ?? "Avatar") + "\"" } });
                if (_statDatabase.Stats.FirstOrDefault(s => s.Kind == BuiltInStatKind.Level) is { } ls)
                {
                    commands.Add(new EventCommand { Type = EventCommandType.Calculate, Parameters = { ["Variable"] = "LevelNow", ["Formula"] = $"stat(\"{ls.Name}\")" } });
                    commands.Add(new EventCommand { Type = EventCommandType.Calculate, Parameters = { ["Variable"] = "LevelEarned", ["Formula"] = $"stat(\"{ls.Name}\") + 1" } });
                }
                if (system!.RiseByThemselves) commands.Add(new EventCommand { Type = EventCommandType.U6RiseLevel, Parameters = { ["Party"] = "True", ["OnlyIfEarned"] = "True", ["Str"] = "0", ["Dex"] = "0", ["Int"] = "0", ["Tell"] = "True" } });
            }
            foreach (var e in system!.Events.Where(e => triggers.Contains(e.Trigger))) commands.AddRange(e.Commands);
            if (key == 0xFA && !system.RiseByThemselves && system.Events.All(e => !triggers.Contains(e.Trigger) || e.Commands.Count == 0) || commands.Count == 0) return;
            AppleIIgsTalk.Compile(commands, Variable, out var code, sound: SoundNumber, world: WorldIndex, who: Who, env: env);
            keys.Add((key, "", code));
        }
        // A new game first makes the character: the title's button (HUD Editor) that starts the game - what it does before (create.s; the gypsy).
        var creation = Commodore64Creation();
        if (creation is not null)
        {
            AppleIIgsTalk.Compile(creation, Variable, out var made, sound: SoundNumber, world: WorldIndex, who: Who, env: env);
            keys.Add((0xCD, "", made));
        }
        if (system is not null) { LevelPart(0xFA, U6LevelEvent.WhenEarned); LevelPart(0xFE, U6LevelEvent.WhenRested, U6LevelEvent.WhenRestedEach); }
        // The player's own keys the 1581 hands over (Z, R, H - unless the maker has them), a thing carried used (its own event), haggling.
        byte[] Own(string part) => File.Exists(Path.Combine(C64RuntimeFolder, part + ".bin")) ? File.ReadAllBytes(Path.Combine(C64RuntimeFolder, part + ".bin")) : throw new InvalidOperationException($"The player's part {part}.bin (Runtimes\\C64) is missing - reinstall the editor.");
        foreach (var (k, at, part) in new[] { ('Z', 0xF6, "ztats"), ('H', 0xF7, "camp"), ('R', 0xF8, "ready"), ('\0', 0xF5, "useitem"), ('\0', 0xF9, "haggle"), ('\0', 0xFB, "rise"), ('\0', 0xFC, "join"), ('\0', 0xFD, "ride"), ('\0', 0xDF, "scene"), ('\0', 0xCE, "create"), ('\0', 0xCC, "drive9"), ('\0', 0xDC, "tshoot"), ('\0', 0xD9, "dswap") })
        {
            var bytes = Own(part);
            if (k != '\0' && keys.All(x => x.Item1 != (byte)k)) keys.Add(((byte)k, Commodore64Pack.CodePart, bytes));
            keys.Add(((byte)at, Commodore64Pack.CodePart, bytes));
        }
        foreach (var (id, useKey) in _c64UseEvent)
        {
            var pages = _objectDatabase.Objects.First(o => o.Id == id).EventPages.Where(p => p.Conditions.TriggerConditionBased == BookTriggerConditionBased.ByUseItem && p.Conditions.TriggerItemReference is null);
            AppleIIgsTalk.Compile(pages.First().Commands, Variable, out var useCode, sound: SoundNumber, world: WorldIndex, who: Who, env: env);
            keys.Add((useKey, "", useCode));
        }
        for (int i = 0; i < spells.Count; i++) if (spells[i].Known) known |= 1UL << i;
        // Summon's creatures (Ultima 5 - magic8.s, b1048): their looks first among the people's (their numbers in the spells' records).
        var summonPics = new List<uint[]>();
        var summonAt = new Dictionary<int, int>();
        foreach (var sid in spells.SelectMany(sp => sp.Spell.Effects).Where(e => e.Kind == MagicEffectKind.Summon).Select(e => e.ThingId).Distinct())
        {
            if (summonPics.Count >= 8 || _characterDatabase.Characters.FirstOrDefault(c => c.Id == sid) is not { } sk) continue;
            if (!looks.TryGetValue(sk.Id, out var spic))
            {
                var sfile = LookFiles(sk).FirstOrDefault();
                spic = sfile is not null && File.Exists(sfile) ? FitInto16(sfile) : new uint[256];
                looks[sk.Id] = spic;
            }
            int si = summonPics.IndexOf(spic);
            if (si < 0) { summonPics.Add(spic); si = summonPics.Count - 1; }
            summonAt[sk.Id] = si;
        }
        if (spells.Count > 0) keys.AddRange(Commodore64Magic(spells.Select(s => s.Spell).ToList(), ItemNumber, keys.Any(k => k.Item1 == (byte)'C'),
            id => { if (_systemSettings.CommonEvents.FirstOrDefault(c => c.Id == id) is not { Commands.Count: > 0 } ce) return null; AppleIIgsTalk.Compile(ce.Commands, Variable, out var code, sound: SoundNumber, world: WorldIndex, who: Who, env: env); return code; }, id => summonAt.TryGetValue(id, out int sl) ? sl : -1));
        ScriptExpression.C64Text = null;
        if (variables.Count > 117) throw new InvalidOperationException($"The game uses {variables.Count} variables and switches in its events - the Commodore 64 holds 117.");
        // The Avatar's numbers for Ztats: hits, most hits, strength, dexterity, intelligence, level, experience, mana.
        int Stat(BuiltInStatKind kind) => player is not null && _statDatabase.Stats.FirstOrDefault(st => st.Kind == kind) is { } sd && player.StatValues.TryGetValue(sd.Id, out var v) && int.TryParse(v, out int n) ? n : 0;
        int hits = Stat(BuiltInStatKind.Hits);
        var stats = new[] { hits, hits, Stat(BuiltInStatKind.Strength), Stat(BuiltInStatKind.Dexterity), Stat(BuiltInStatKind.Intelligence),
            Math.Max(1, Stat(BuiltInStatKind.Level)), Stat(BuiltInStatKind.Exp), Stat(BuiltInStatKind.Mana), 0, player?.Survival.StartingFood ?? 24 };
        // The Avatar's starting things (Character Editor > Inventory): weapons and armour worn or held start readied.
        var startItems = new List<(string, int, int, bool)>();
        if (player is not null)
        {
            var worn = player.EquippedSlots.Values.Concat(player.CustomEquippedSlots.Values).ToHashSet();
            foreach (var it in player.Inventory.Where(i => i.Category == ReferencedItemCategory.Object))
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == it.ItemId) is { } def)
                {
                    var (k, p) = C64Kind(def);
                    if (k == 6) { stats[8] = Math.Min(60000, stats[8] + Math.Max(1, it.Quantity)); continue; } // its gold
                    for (int n = 0; n < Math.Clamp(it.Quantity, 1, 8); n++) startItems.Add((def.Name, k, p, n == 0 && worn.Contains(it.InstanceId)));
                }
        }
        var data = Commodore64Pack.PackGame(maps, 0, AvatarPictures().FirstOrDefault(), player?.Name ?? "Avatar", disk, key, stats, startItems, extra, itemNames,
            _systemSettings.Clock.StartHour, Commodore64Pack.LightSteps(_systemSettings.DayNight), extra2,
            n => { var more = new D81Disk(Commodore64Build.DiskFileName(_currentProjectName ?? "GAME") + " " + n, "D" + n); _c64MoreDisks.Add(more); return more; },
            n => _systemSettings.Ultima6.Hud.DiskSwap.Message.Replace("{0}", n.ToString()).Replace("{$}", _systemSettings.Ultima6.Hud.DiskSwap.NameOf(n, _currentProjectName ?? "Disk")), extra3: extra3, extra4: extra4, commandKeys: keys, movesThings: Commodore64Uses(EventCommandType.MoveObject), bankSongs: bankIds.Select(id => SongOf(id)!.Compile()).ToList(), changes: changes, knownSpells: known,
            hunger: player?.Survival is { CanGetHungry: true } sv ? (sv.FoodUsedPerHourMax, sv.HungryAtOrBelow, sv.StarvingChancePercent, sv.StarvingDamage) : default,
            levels: system is null ? null : (system.LevelExperience, system.HitsPerLevel, system.MostHits, system.StatCap), poisonMost: player?.Survival.PoisonDamageMax ?? 2, pictures: c64Pictures, summonLooks: summonPics, startVars: ScenarioStartValues(variables), fields: Commodore64Spells().SelectMany(s => s.Spell.Effects).Where(e => e.Kind == MagicEffectKind.CreateField).Select(e => _objectDatabase.Objects.FirstOrDefault(o => o.Id == e.ThingId)).Where(o => o is not null).DistinctBy(o => o!.Id)
                .Select(o => (Key: "field" + o!.Id, Picture: ObjectPicture(o.Id), Name: o.Name, Blocked: o.IsSolid)).Where(f => f.Picture is not null).Select(f => (f.Key, f.Picture!, f.Name, f.Blocked)).ToList(), windWords: new List<string> { U6Words.Of(_systemSettings.Ultima6, "NoWind"), U6Words.Of(_systemSettings.Ultima6, "IntoTheWind") });
        return Commodore64Pack.GamePrg(playerPrg, data);
    }

    /// <summary>The things events put on the maps and take away (Create Object, Delete Object), found before the maps are packed.</summary>
    private sealed class C64Plan
    {
        public readonly Dictionary<int, List<ObjectInstance>> Created = new();
        public readonly HashSet<ObjectInstance> Deleted = new(ReferenceEqualityComparer.Instance);
        public readonly Dictionary<(EventCommand, int, (int, int)?), List<ObjectInstance>> By = new();
        public List<ObjectInstance> CreatedBy(EventCommand c, int map, (int, int)? self) => Find(c, map, self);
        public List<ObjectInstance> DeletedBy(EventCommand c, int map, (int, int)? self) => Find(c, map, self);
        private List<ObjectInstance> Find(EventCommand c, int map, (int, int)? self) => By.TryGetValue((c, map, self), out var l) || By.TryGetValue((c, map, null), out l) ? l : new();
    }

    private C64Plan Commodore64WorldPlan(List<MapData> worlds)
    {
        var plan = new C64Plan();
        void Commands(IEnumerable<EventCommand> commands, int map, (int X, int Y)? self, ObjectInstance? owner, int deep = 0)
        {
            foreach (var c in commands)
            {
                if (c.Type == EventCommandType.CallCommonEvent && deep < 6 && int.TryParse(c.Get("CommonEventId"), out int ce) && _systemSettings.CommonEvents.FirstOrDefault(e => e.Id == ce) is { } called) Commands(called.Commands, map, self, owner, deep + 1);
                var key = (c, map, self);
                if (plan.By.ContainsKey(key)) continue;
                if (c.Type == EventCommandType.CreateObject)
                {
                    if (c.Get("Category") is not ("" or "Object") || !int.TryParse(c.Get("ItemId"), out int id) || _objectDatabase.Objects.All(d => d.Id != id)) continue;
                    int x, y;
                    if (c.Get("AtSelf") == "True") { if (self is not { } s) continue; (x, y) = s; }
                    else if (!int.TryParse(c.Get("X"), out x) || !int.TryParse(c.Get("Y"), out y)) continue;
                    if (x < 0 || y < 0 || x >= worlds[map].Width || y >= worlds[map].Height) continue;
                    int many = Math.Clamp(int.TryParse(c.Get("Quantity"), out int q) ? q : 1, 1, Commodore64Takeable(_objectDatabase.Objects.First(d => d.Id == id)) ? 8 : 1);
                    if (!plan.Created.TryGetValue(map, out var all)) plan.Created[map] = all = new();
                    // (the same thing put on the same square by another event: the same one)
                    var same = all.Where(o => o.ObjectId == id && o.X == x && o.Y == y).Take(many).ToList();
                    while (same.Count < many) { var o = new ObjectInstance { ObjectId = id, X = x, Y = y, InstanceId = 60000 + map * 256 + all.Count }; all.Add(o); same.Add(o); }
                    plan.By[key] = same;
                }
                else if (c.Type is EventCommandType.DeleteObject or EventCommandType.DeleteObjectSelf)
                {
                    var found = new List<ObjectInstance>();
                    var part = c.Get("Thing").Split(':');
                    if (c.Type == EventCommandType.DeleteObjectSelf || c.Get("Thing") == "Self") { if (owner is not null) found.Add(owner); }
                    else if (part.Length == 3 && part[0] is "Object" or "Item" && int.TryParse(part[2], out int id) && int.TryParse(c.Get("X"), out int x) && int.TryParse(c.Get("Y"), out int y))
                        found.AddRange(worlds[map].Objects.Concat(plan.Created.TryGetValue(map, out var made) ? made : new()).Where(o => o.ContainerInstanceId < 0 && o.ObjectId == id && o.X == x && o.Y == y));
                    foreach (var o in found) plan.Deleted.Add(o);
                    plan.By[key] = found;
                }
            }
        }
        foreach (bool create in new[] { true, false }) // (first what is put there: it can be taken away again)
        {
            if (!create) foreach (var k in plan.By.Keys.Where(k => k.Item1.Type != EventCommandType.CreateObject).ToList()) plan.By.Remove(k);
            for (int i = 0; i < worlds.Count; i++)
            {
                var w = worlds[i];
                foreach (var ev in w.Events) foreach (var p in ev.EventPages) Commands(p.Commands, i, (ev.X, ev.Y), null);
                foreach (var pc in w.Characters) if (_characterDatabase.Characters.FirstOrDefault(c => c.Id == pc.CharacterId) is { } who) Commands(who.TalkCommands, i, null, null);
                foreach (var o in w.Objects.Concat(plan.Created.TryGetValue(i, out var made) ? made : new()).Where(o => o.ContainerInstanceId < 0).ToList())
                    if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { EventPages.Count: > 0 } od) foreach (var p in od.EventPages) Commands(p.Commands, i, (o.X, o.Y), o);
                foreach (var it in w.Items.Where(it => it.Category == ReferencedItemCategory.Container))
                    if (_containerDatabase.Containers.FirstOrDefault(c => c.Id == it.ItemId) is { } box) foreach (var p in box.EventPages) Commands(p.Commands, i, (it.X, it.Y), null);
                foreach (var ce in _systemSettings.CommonEvents) Commands(ce.Commands, i, null, null);
            }
        }
        return plan;
    }

    private static bool Commodore64Takeable(WorldObject? def) => def is not null && def.IsPortable && !def.IsSolid
        && def.Type is not (ObjectType.Wall or ObjectType.Door or ObjectType.Tile or ObjectType.Roof or ObjectType.Stairs or ObjectType.Window
            or ObjectType.Bed or ObjectType.Chair or ObjectType.Vehicle or ObjectType.Plant or ObjectType.Trap);

    /// <summary>A page's trigger on the C64 (0: not there): a map event's, or (owner) a thing's own - By Use Item is U or O and its way, By
    /// Pickup Item G. A thing that can be picked up is gone from its square then: only its By Pickup Item pages are packed.</summary>
    private static int Commodore64Trigger(BookEventConditions c, bool owner, bool takeable) => takeable
        ? c.TriggerConditionBased == BookTriggerConditionBased.ByPickupItem ? 8 : 0 // (its By Use Item page: once carried - U and Return, useitem.s)
        : c.TriggerConditionBased switch
        {
            BookTriggerConditionBased.ByEnter => 1, BookTriggerConditionBased.ByExit => 3,
            BookTriggerConditionBased.ByRunEventHere => 4, BookTriggerConditionBased.Always => 5,
            BookTriggerConditionBased.ByUseItem when owner && c.TriggerItemReference is null => 12, _ => 0
        };

    /// <summary>The Command Keys for the C64 (System Settings > Command Keys; the 1581 hands each one's event over when it is pressed). The
    /// template's own Get, Ztats, Enter, Klimb and Hole up, unchanged, are the player's built-in ones - faster; changed by the maker, theirs.</summary>
    private List<(byte Key, string Name, byte[] Code)> Commodore64Keys(Func<List<EventCommand>, byte[]> compile)
    {
        var list = new List<(byte, string, byte[])>();
        foreach (var (ck, common, key) in Commodore64CommandKeys())
        {
            if (key == 0 || common is null) continue;
            bool asksWithWords = common.Commands.FirstOrDefault() is { Type: EventCommandType.U6AskDirection } first && first.Get("Prompt").Trim().Length > 0;
            list.Add((key, asksWithWords ? "" : ck.Name.Trim(), compile(common.Commands)));
        }
        return list;
    }

    /// <summary>The character creation: what the title's button that starts the game does before it (HUD Editor); null: none.</summary>
    private List<EventCommand>? Commodore64Creation() =>
        _systemSettings.Ultima6.OtherHuds.FirstOrDefault(h => string.Equals(h.Name.Trim(), _systemSettings.Ultima6.TitleHud.Trim(), StringComparison.OrdinalIgnoreCase))?.Pieces
            .SelectMany(p => p.EventPages).Select(p => p.Commands.TakeWhile(c => c.Type != EventCommandType.U6TitleAction).ToList() is { Count: > 0 } before
                && p.Commands.ElementAtOrDefault(before.Count) is { } start && start.Get("Action") == "Start the game" ? before : null).FirstOrDefault(c => c is not null);

    /// <summary>The spells of the spellbook objects, each name once, by their circle (at most 64), and whether the book starts with it.</summary>
    private List<(SpellDefinition Spell, bool Known)> Commodore64Spells() =>
        _systemSettings.Ultima6.SpellSystems.Active.Style != SpellCastStyle.SpellbookWords ? new()
        : _objectDatabase.Objects.Where(o => o.Type == ObjectType.Spellbook && !o.Spellbook.U8Focus)
            .SelectMany(o => o.Spellbook.Spells.Select(s => (Spell: s, Known: o.Spellbook.StartsWithAllSpells)))
            .Where(s => s.Spell.Words.Trim().Length > 0)
            .GroupBy(s => s.Spell.Name, StringComparer.OrdinalIgnoreCase).Select(g => (g.First().Spell, g.Any(s => s.Known)))
            .OrderBy(s => s.Spell.Circle).Take(64).ToList();

    /// <summary>A spell's effect on the C64: the part that does it ($F2 on someone, $F3 on a thing, a spot, the world), its number there; 0: none.</summary>
    private static (byte Part, byte Number) Commodore64Effect(MagicEffectKind kind) => kind switch
    {
        MagicEffectKind.Heal => (0xF2, 1), MagicEffectKind.Damage => (0xF2, 2), MagicEffectKind.Sleep or MagicEffectKind.Paralyze => (0xF2, 3), MagicEffectKind.Fear => (0xF2, 4),
        MagicEffectKind.Charm => (0xF2, 5), MagicEffectKind.Protection => (0xF2, 6), MagicEffectKind.Invisibility => (0xF2, 7), MagicEffectKind.Awaken or MagicEffectKind.CureParalysis => (0xF2, 8),
        MagicEffectKind.Poison => (0xF2, 9), MagicEffectKind.CurePoison => (0xF2, 10),
        MagicEffectKind.Light => (0xF3, 1), MagicEffectKind.TimeStop => (0xF3, 2), MagicEffectKind.MagicUnlock => (0xF3, 3), MagicEffectKind.MagicLock => (0xF3, 4),
        MagicEffectKind.Teleport => (0xF3, 5), MagicEffectKind.CreateItem => (0xF3, 6), MagicEffectKind.Locate => (0xF3, 7), MagicEffectKind.Tremor => (0xF3, 8), MagicEffectKind.Peer => (0xF3, 9),
        MagicEffectKind.CommonEvent => (0xF3, 10), MagicEffectKind.RestoreMana => (0xF3, 11),
        MagicEffectKind.Resurrect => (0xDE, 1), MagicEffectKind.RevealInvisible => (0xDE, 2), MagicEffectKind.Clone => (0xDE, 3), MagicEffectKind.Summon => (0xDD, 1),
        MagicEffectKind.DestroyField => (0xDB, 1), MagicEffectKind.WizardEye => (0xDB, 2), MagicEffectKind.Mark => (0xDA, 1), MagicEffectKind.Recall => (0xDA, 2), MagicEffectKind.CreateField => (0xDB, 5), _ => (0, 0)
    };

    private List<(byte Key, string Name, byte[] Code)> Commodore64Magic(List<SpellDefinition> spells, Func<string, int, int, int> itemNumber, bool cTaken, Func<int, byte[]?> common, Func<int, int>? summonLook = null)
    {
        var parts = new List<(byte, string, byte[])>();
        byte[]? Part(int n) { string p = Path.Combine(C64RuntimeFolder, $"magic{n}.bin"); return File.Exists(p) ? File.ReadAllBytes(p) : null; }
        if (Enumerable.Range(1, 8).Any(n => Part(n) is null)) throw new InvalidOperationException("The magic's parts (Runtimes\\C64\\magic1-8.bin) are missing - reinstall the editor.");
        const string code = Commodore64Pack.CodePart;
        var cast = Part(1)!;
        byte[] who = File.ReadAllBytes(Path.Combine(C64RuntimeFolder, "whocast.bin")); // "Who casts?" (with a party), then the cast
        if (!cTaken) parts.Add(((byte)'C', code, who));
        parts.Add((0xD8, code, who));
        parts.Add((0xF1, code, cast)); parts.Add((0xF2, code, Part(2)!)); parts.Add((0xF3, code, Part(3)!)); parts.Add((0xF4, code, Part(4)!)); parts.Add((0xDE, code, Part(5)!)); parts.Add((0xDB, code, Part(6)!)); parts.Add((0xDA, code, Part(7)!)); parts.Add((0xDD, code, Part(8)!)); // Summon (magic8.s - b1048)
        // The index: 5 bits a letter of its words (In Lor: I L), then a page of 6 records of 40 bytes (magic1.s).
        var index = new byte[256]; index[0] = (byte)spells.Count;
        var eventAt = new Dictionary<int, byte>();
        for (int i = 0; i < spells.Count; i++)
        {
            int v = 0; var letters = spells[i].Words.Split(' ', StringSplitOptions.RemoveEmptyEntries).Take(4).Select(w => char.ToUpperInvariant(w[0]) & 31).ToList();
            for (int l = letters.Count - 1; l >= 0; l--) v = v * 32 + letters[l];
            index[1 + i * 3] = (byte)v; index[2 + i * 3] = (byte)(v >> 8); index[3 + i * 3] = (byte)(v >> 16);
        }
        parts.Add((0xF0, code, index));
        var summonSlots = new int[(spells.Count + 5) / 6 + 1];
        for (int page = 0; page * 6 < spells.Count; page++)
        {
            var p = new byte[254]; // (6 records of 40; 246-253 a summoned creature's record - b1048; one sector: 254 bytes at most)
            for (int s = 0; s < 6 && page * 6 + s < spells.Count; s++)
            {
                var spell = spells[page * 6 + s]; int at = s * 40;
                string name = spell.Name.Length > 16 ? spell.Name[..16] : spell.Name;
                for (int i = 0; i < name.Length; i++) p[at + i] = Commodore64Build.ScreenCode(char.ToLowerInvariant(name[i]));
                p[at + 17] = (byte)Math.Clamp(spell.Circle, 1, 255); p[at + 18] = (byte)Math.Clamp(spell.EffectiveManaCost, 0, 255);
                var need = spell.AllReagents().SelectMany(r => Enumerable.Repeat(r.ObjectId, Math.Max(1, r.Quantity))).Take(6)
                    .Select(id => _objectDatabase.Objects.FirstOrDefault(o => o.Id == id)?.Name).Where(n => n is not null).Select(n => (byte)itemNumber(n!, 0, 0)).ToList();
                for (int i = 0; i < 6; i++) p[at + 19 + i] = i < need.Count ? need[i] : (byte)255;
                p[at + 25] = (byte)((spell.NeedsTarget ? 1 : 0) | (int)spell.Affects << 1);
                p[at + 26] = (byte)(spell.RadiusTiles > 0 ? Math.Clamp((spell.RadiusTiles + 1) / 2, 1, 10) : 0); // tiles of 8 pixels -> squares
                int e = 0;
                foreach (var effect in spell.Effects.Where(x => Commodore64Effect(x.Kind).Part != 0).Take(2))
                {
                    var (part, number) = Commodore64Effect(effect.Kind);
                    int value = 0;
                    if (effect.Kind == MagicEffectKind.TimeStop) value = (int)Math.Clamp(effect.Seconds * 2.25, 1, 255); // half turns of walking (4.5 squares a second)
                    else if (effect.Kind == MagicEffectKind.CreateItem)
                    {
                        if (_objectDatabase.Objects.FirstOrDefault(o => o.Id == effect.ThingId) is not { } made) continue;
                        var (k, pw) = C64Kind(made); value = itemNumber(made.Name, k, pw);
                    }
                    else if (effect.Kind is MagicEffectKind.DestroyField or MagicEffectKind.CreateField) // the field's kind (its name's number; 255: none chosen - only Create Field's)
                        value = _objectDatabase.Objects.FirstOrDefault(o => o.Id == effect.ThingId) is { } fk ? itemNumber(fk.Name, 0, 0) : 255;
                    else if (effect.Kind == MagicEffectKind.Summon) // Ultima 5's Summon (magic8.s - b1048): the creature's record at the page's end (246)
                    {
                        if (_characterDatabase.Characters.FirstOrDefault(c => c.Id == effect.ThingId) is not { } kind || summonLook?.Invoke(kind.Id) is not int look || look < 0) continue;
                        if (summonSlots[page] >= 1) continue; summonSlots[page] = 1; // (one a page: $6FF6 - $6FF0-$6FF3 are magic's own, set after the page comes in)
                        int Num(BuiltInStatKind sk, int fallback) => _statDatabase.Stats.FirstOrDefault(st => st.Kind == sk) is { } sd && kind.StatValues.TryGetValue(sd.Id, out var v) && int.TryParse(v, out int n) && n > 0 ? n : fallback;
                        var (sw, sa) = C64Gear(kind);
                        const int r = 246;
                        p[r] = (byte)look; p[r + 1] = (byte)Math.Clamp(Num(BuiltInStatKind.Hits, 10), 1, 255); p[r + 2] = (byte)Math.Clamp(Num(BuiltInStatKind.Strength, 10), 1, 255);
                        p[r + 3] = (byte)Math.Clamp(Num(BuiltInStatKind.Dexterity, 10), 1, 255); p[r + 4] = (byte)Math.Clamp(sw, 0, 255); p[r + 5] = (byte)Math.Clamp(sa, 0, 255);
                        p[r + 6] = (byte)itemNumber(kind.Name, 0, 0); p[r + 7] = (byte)Math.Clamp(Num(BuiltInStatKind.Level, 1), 1, 255);
                        value = r;
                    }
                    else if (effect.Kind == MagicEffectKind.CommonEvent)
                    {
                        if (!eventAt.TryGetValue(effect.CommonEventId, out byte key))
                        {
                            if (eventAt.Count >= 16 || common(effect.CommonEventId) is not { } script) continue;
                            eventAt[effect.CommonEventId] = key = (byte)(0xA0 + eventAt.Count); // (no key types it: the graphics letters with the C= key)
                            parts.Add((key, "", script));
                        }
                        value = key;
                    }
                    int ea = at + 27 + e * 4;
                    p[ea] = number; p[ea + 1] = (byte)Math.Clamp(Math.Min(effect.Min, effect.Max), 0, 255); p[ea + 2] = (byte)Math.Clamp(Math.Max(effect.Min, effect.Max), 0, 255); p[ea + 3] = (byte)value;
                    p[at + 35 + e] = part;
                    e++;
                }
            }
            parts.Add(((byte)(0xE0 + page), code, p));
        }
        return parts;
    }

    /// <summary>The Command Keys the C64 game packs, each with its Common Event and its key's PETSCII code (0: a key the C64 hasn't).</summary>
    private IEnumerable<(U5CommandKey Key, CommonEventDefinition? Common, byte Petscii)> Commodore64CommandKeys()
    {
        var template = new SystemSettings();
        U5Template.Apply(template);
        static string Text(List<EventCommand>? c) => c is null ? "" : System.Text.Json.JsonSerializer.Serialize(c);
        foreach (var ck in _systemSettings.Ultima6.U5CommandKeys)
        {
            string k = ck.Key.Trim().ToUpperInvariant();
            if (k.Length == 0) continue;
            var common = _systemSettings.CommonEvents.FirstOrDefault(c => c.Id == ck.CommonEventId);
            if (k is "G" or "Z" or "E" or "K" or "H" && common is not null)
            {
                var own = template.Ultima6.U5CommandKeys.First(t => t.Key == k);
                if (Text(template.CommonEvents.First(c => c.Id == own.CommonEventId).Commands) == Text(common.Commands)) continue;
            }
            int code = k.Length == 1 && (char.IsAsciiLetter(k[0]) || char.IsAsciiDigit(k[0])) ? (byte)k[0] : k.Length == 2 && k[0] == 'D' && char.IsAsciiDigit(k[1]) ? (byte)k[1] : k switch
            {
                "SPACE" => 32, "F1" => 0x85, "F2" => 0x89, "F3" => 0x86, "F4" => 0x8A, "F5" => 0x87, "F6" => 0x8B, "F7" => 0x88, "F8" => 0x8C, _ => (byte)0
            };
            yield return (ck, common, (byte)code);
        }
    }

    /// <summary>Is this command anywhere in the game's events, talks or Command Keys?</summary>
    private bool Commodore64Uses(EventCommandType type) =>
        (_worlds.Count > 0 ? _worlds : _map is null ? new List<MapData>() : new List<MapData> { _map }).Any(w => w.Events.Any(e => e.EventPages.Any(p => p.Commands.Any(c => c.Type == type))))
        || _characterDatabase.Characters.Any(c => c.TalkCommands.Any(t => t.Type == type)) || _systemSettings.CommonEvents.Any(c => c.Commands.Any(t => t.Type == type));

    /// <summary>What the game's events and talks use that the C64 player doesn't do (yet): an event stops at such a command there.</summary>
    private IEnumerable<string> Commodore64EventNotes()
    {
        var missing = new SortedDictionary<string, SortedSet<string>>();
        var left = new SortedSet<string>();
        var worked = new SortedSet<string>();
        void Look(List<EventCommand> commands, string where)
        {
            foreach (var c in commands)
            {
                bool typed = int.TryParse(c.Get("X").Trim(), out _) && int.TryParse(c.Get("Y").Trim(), out _);
                if (c.Type switch
                {
                    EventCommandType.ChangeTile => !typed || !int.TryParse(c.Get("TileIndex").Trim(), out _),
                    EventCommandType.SetDoorState => !typed,
                    EventCommandType.CreateObject => c.Get("AtSelf") != "True" && !typed || c.Get("Category") is not ("" or "Object"),
                    EventCommandType.DeleteObject => c.Get("Thing") != "Self" && (!typed || c.Get("Thing").StartsWith("Var:")),
                    _ => false
                }) worked.Add($"{ScriptCommands.Of(c.Type)?.Name ?? c.Type.ToString()} ({where})");
            }
            foreach (var c in commands)
                if (!Commodore64Limits.Runs(c.Type))
                {
                    string name = ScriptCommands.Of(c.Type)?.Name ?? c.Type.ToString();
                    if (!missing.TryGetValue(name, out var at)) missing[name] = at = new SortedSet<string>();
                    at.Add(where);
                }
        }
        foreach (var w in _worlds.Count > 0 ? _worlds : _map is null ? new List<MapData>() : new List<MapData> { _map })
        {
            foreach (var ev in w.Events) foreach (var page in ev.EventPages) Look(page.Commands, $"event \"{ev.Name}\" on {w.MapName}");
            foreach (var placed in w.Characters)
                if (_characterDatabase.Characters.FirstOrDefault(c => c.Id == placed.CharacterId) is { } who) Look(who.TalkCommands, $"{who.Name}'s talk");
            foreach (int id in w.Objects.Where(o => o.ContainerInstanceId < 0).Select(o => o.ObjectId).Distinct())
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == id) is { EventPages.Count: > 0 } od)
                    foreach (var page in od.EventPages)
                    {
                        Look(page.Commands, $"the object \"{od.Name}\"");
                        bool takeable = Commodore64Takeable(od);
                        if (Commodore64Trigger(page.Conditions, true, takeable) == 0 && !(takeable && page.Conditions.TriggerConditionBased == BookTriggerConditionBased.ByUseItem && page.Conditions.TriggerItemReference is null)) left.Add($"\"{od.Name}\": {(page.Conditions.TriggerItemReference is not null ? "an item used on it" : page.Conditions.TriggerConditionBased)}{(takeable ? " (it can be picked up: only By Pickup Item, By Use Item)" : "")}");
                    }
            foreach (int id in w.Items.Where(i => i.Category == ReferencedItemCategory.Container).Select(i => i.ItemId).Distinct())
                if (_containerDatabase.Containers.FirstOrDefault(c => c.Id == id) is { } box)
                    foreach (var page in box.EventPages)
                    {
                        Look(page.Commands, $"the container \"{box.Name}\"");
                        if (Commodore64Trigger(page.Conditions, true, false) == 0) left.Add($"\"{box.Name}\": {page.Conditions.TriggerConditionBased}");
                    }
        }
        if (Commodore64Creation() is { } creation)
        {
            Look(creation, "the character creation");
            foreach (var call in creation.Where(c => c.Type == EventCommandType.CallCommonEvent))
                if (int.TryParse(call.Get("CommonEventId"), out int called) && _systemSettings.CommonEvents.FirstOrDefault(c => c.Id == called) is { } ce) Look(ce.Commands, $"the character creation \"{ce.Name}\"");
        }
        foreach (var (ck, common, key) in Commodore64CommandKeys())
        {
            if (key == 0) yield return $"Note: the Command Key {ck.Key} ({ck.Name}): the Commodore 64 has letters, digits, Space and F1 - F8 - it is left out.";
            else if (common is not null) Look(common.Commands, $"Command Key {ck.Key} ({ck.Name})");
        }
        var noEffect = Commodore64Spells().Where(s => s.Spell.Effects.Any(e => Commodore64Effect(e.Kind).Part == 0)).Select(s => s.Spell.Name).ToList();
        if (noEffect.Count > 0) yield return $"Note: these spells have an effect the Commodore 64 doesn't do yet (summon...): {string.Join(", ", noEffect)}.";
        if (worked.Count > 0) yield return $"Note: the Commodore 64 needs typed numbers there (no formula or variable; an object, not a container or a book) - left out: {string.Join("; ", worked.Take(6))}{(worked.Count > 6 ? $" and {worked.Count - 6} more" : "")}.";
        if (left.Count > 0) yield return $"Note: things' event pages with a trigger the Commodore 64 hasn't - they don't run there: {string.Join("; ", left.Take(6))}{(left.Count > 6 ? $" and {left.Count - 6} more" : "")}.";
        foreach (var (name, at) in missing)
            yield return $"Note: the command \"{name}\" isn't on the Commodore 64: an event stops there ({string.Join(", ", at.Take(3))}{(at.Count > 3 ? $" and {at.Count - 3} more" : "")}).";
    }

    /// <summary>A colour (#RRGGBB) as the nearest of the C64's 16.</summary>
    private static int C64ColourOf(string text, int fallback)
    {
        text = (text ?? "").Trim().TrimStart('#');
        if (text.Length == 8) text = text[2..];
        return text.Length == 6 && int.TryParse(text, System.Globalization.NumberStyles.HexNumber, null, out int v)
            ? Commodore64Limits.NearestIndex((byte)(v >> 16), (byte)(v >> 8), (byte)v) : fallback;
    }

    /// <summary>Things carried with a By Use Item event of their own: their event's place among the magic's and keys' parts ($A0 on).</summary>
    private readonly Dictionary<int, byte> _c64UseEvent = new();

    /// <summary>So many of a thing, as the C64 names it: money as one heap ("25 gold": kind 6 its worth, 7 its worth / 10).</summary>
    private (string Name, int Kind, int Power, int Times) C64Heap(WorldObject def, int many)
    {
        many = Math.Max(1, many);
        var (k, p) = C64Kind(def);
        if (def.Type != ObjectType.Money || k != 6) return (def.Name, k, p, Math.Min(many, 5));
        return many <= 255 ? (many == 1 ? def.Name : $"{many} {def.Name}", 6, many, 1) : ($"{many / 10 * 10} {def.Name}", 7, Math.Min(255, many / 10), 1);
    }

    /// <summary>A thing on the C64: 1 a weapon (its damage), 2 armour (its points), else 0 - as the Ultima 6 engine reads them
    /// (U6GameWindow.Weapons.cs: Weapon.Damage, Armor.ArmorPoints).</summary>
    private (int Kind, int Power) C64Kind(WorldObject def) => _c64UseEvent.TryGetValue(def.Id, out byte useKey) ? (10, useKey) : def.Type switch // 10: its own By Use Item event (useitem.s)
    {
        ObjectType.Money => (6, 1),
        ObjectType.Food when !def.Food.IsLiquid => (8, Math.Clamp(def.Food.Nutrition, 1, 31)), // eaten (U and Return; at a camp)
        ObjectType.Weapon => (1, Math.Clamp(def.Weapon.Damage, 1, 120)),
        ObjectType.Armor => (2, Math.Clamp(def.Armor.ArmorPoints, 1, 120)),
        ObjectType.Spellbook => (5, 1), // readied (R): Cast (C) reads it - magic1.s
        ObjectType.Lockpick => (4, 1), // Picklock Door (Jimmy)
        ObjectType.LightSource => (3, 1), // readied (R): held and lit - the Avatar's globe at least 8 when dark
        _ => (0, 0)
    };

    /// <summary>A character's fighting gear on the C64: the weapon worn or held (bare hands 1) and all the armour worn.</summary>
    private (int Weapon, int Armour) C64Gear(CharacterDefinition who)
    {
        int weapon = 1, armour = 0;
        foreach (int id in who.EquippedSlots.Values.Concat(who.CustomEquippedSlots.Values))
            if (who.Inventory.FirstOrDefault(i => i.InstanceId == id) is { Category: ReferencedItemCategory.Object } it
                && _objectDatabase.Objects.FirstOrDefault(d => d.Id == it.ItemId) is { } def)
            {
                if (def.Type == ObjectType.Weapon) weapon = Math.Max(weapon, Math.Clamp(def.Weapon.Damage, 1, 120));
                else if (def.Type == ObjectType.Armor) armour += Math.Max(0, def.Armor.ArmorPoints);
            }
        return (weapon, Math.Min(armour, 120));
    }
}
