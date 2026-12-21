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
        var player = PlayerCharacter();
        var variables = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        int Variable(string name) { if (!variables.TryGetValue(name, out int n)) variables[name] = n = Math.Min(119, variables.Count); return n; } // 120 on the C64 (more: refused below - they shared one before b859)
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
        var env = new AppleIIgsTalk.Env
        {
            Projectile = id => int.TryParse(id, out int pid) && _objectDatabase.Objects.FirstOrDefault(o => o.Id == pid) is { } pd
                ? pd.Type == ObjectType.Ammo && pd.Ammo.DamageBonus > 0 ? (Math.Min(255, pd.Ammo.DamageBonus), Math.Min(255, pd.Ammo.DamageBonus))
                : (Math.Clamp(Math.Min(pd.Projectile.DamageMin, pd.Projectile.DamageMax), 0, 254), Math.Clamp(Math.Max(pd.Projectile.DamageMin, pd.Projectile.DamageMax), 0, 254)) : null,
            ProjectileRange = id => int.TryParse(id, out int rid) && _objectDatabase.Objects.FirstOrDefault(o => o.Id == rid) is { } rd ? Math.Clamp((rd.Projectile.RangeTiles + 1) / 2, 1, 64) : 6,
            Common = id => _systemSettings.CommonEvents.FirstOrDefault(c => c.Id == id)?.Commands,
            Item = (category, itemId) =>
            {
                if (!Enum.TryParse<ReferencedItemCategory>(category, out var cat) || !int.TryParse(itemId, out int id)) return null;
                string name = DollLook.ItemName(new ItemReference { Category = cat, ItemId = id }, _objectDatabase, _bookDatabase, _containerDatabase);
                var (k, pw) = cat == ReferencedItemCategory.Object && _objectDatabase.Objects.FirstOrDefault(o => o.Id == id) is { } d ? C64Kind(d) : (0, 0);
                return (ItemNumber(name, k, pw), 0, 0, 0, 0);
            },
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
            m.Ground = (x, y) => m.MovableAt(x, y) is not null ? Build(x, y, false, without: objectsAt[(x, y)][0]) : Build(x, y, false);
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
                string keyName = data.RequiredKeyCategory == ReferencedItemCategory.Object && data.RequiredKeyItemId >= 0 ? _objectDatabase.Objects.FirstOrDefault(d => d.Id == data.RequiredKeyItemId)?.Name ?? "" : "";
                if (locked && keyName.Length > 0) ItemNumber(keyName, 0, 0);
                return new Commodore64Pack.Box(data.Id.ToString(), locked, magic, locked ? keyName : "", data.PickLockDifficulty, data.Name);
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
                    for (int n = 0; n < Math.Clamp(it.Quantity, 1, 5); n++) m.Inside.Add((x, y, name, ik, ip));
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
                    var (tk, tp) = C64Kind(td);
                    int tn = m.Things.Count;
                    thingNumber[o] = (curWorld, tn);
                    if (put.Contains(o)) m.Hidden.Add(tn);
                    if (!Takeable(td)) m.Fixtures.Add(tn);
                    if (!Takeable(td) || put.Contains(o)) bare[tn] = o; // its square without it: whatever else stands there
                    m.Things.Add((o.X, o.Y, td.Name, tk, tp));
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
                if (who.TalkCommands.Count > 0) { AppleIIgsTalk.Compile(who.TalkCommands, Variable, out var code, sound: SoundNumber, world: WorldIndex, who: Who, env: env); talk = code; }
                m.People.Add((placed.X, placed.Y, pic, talk));
                m.PeopleNames.Add(who.Name);
                // Its schedule (Exult's 3-hour periods), as the Apple IIgs packs it: its spot, or where it was placed.
                m.Schedules.Add(who.Schedules.Where(e => e.Period is >= 0 and <= 7)
                    .Select(e => (e.Period, AppleIIgsGamePack.ActivityCode(e.Type), e.X >= 0 && e.X < world.Width ? e.X : placed.X, e.Y >= 0 && e.Y < world.Height ? e.Y : placed.Y)).ToList());
                // Fighting: hostile (their faction attacks the Avatar's; everyone on a combat map), hit points, strength.
                int Num(BuiltInStatKind kind, int fallback) => _statDatabase.Stats.FirstOrDefault(st => st.Kind == kind) is { } sd && who.StatValues.TryGetValue(sd.Id, out var v) && int.TryParse(v, out int n) && n > 0 ? n : fallback;
                bool hostile = world.IsCombatMap || (player is not null && _factionDatabase.BehaviorToward(who.FactionId, player.FactionId) == FactionBehavior.Attack);
                var (weapon, armour) = C64Gear(who);
                m.Fighters.Add((hostile, Num(BuiltInStatKind.Hits, 10), Num(BuiltInStatKind.Strength, 10), weapon, armour));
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
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == o.ObjectId) is { EventPages.Count: > 0 } od)
                    PagesAt(o.X, o.Y, PagesOf(od.EventPages, true, Takeable(od)).Select(p => p.Trigger != 8 && thingNumber.TryGetValue(o, out var tn) ? p with { C64Thing = tn.Thing } : p).ToList());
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
        ScriptExpression.C64Text = null;
        if (variables.Count > 120) throw new InvalidOperationException($"The game uses {variables.Count} variables and switches in its events - the Commodore 64 holds 120.");
        // The Avatar's numbers for Ztats: hits, most hits, strength, dexterity, intelligence, level, experience, mana.
        int Stat(BuiltInStatKind kind) => player is not null && _statDatabase.Stats.FirstOrDefault(st => st.Kind == kind) is { } sd && player.StatValues.TryGetValue(sd.Id, out var v) && int.TryParse(v, out int n) ? n : 0;
        int hits = Stat(BuiltInStatKind.Hits);
        var stats = new[] { hits, hits, Stat(BuiltInStatKind.Strength), Stat(BuiltInStatKind.Dexterity), Stat(BuiltInStatKind.Intelligence),
            Math.Max(1, Stat(BuiltInStatKind.Level)), Stat(BuiltInStatKind.Exp), Stat(BuiltInStatKind.Mana) };
        // The Avatar's starting things (Character Editor > Inventory): weapons and armour worn or held start readied.
        var startItems = new List<(string, int, int, bool)>();
        if (player is not null)
        {
            var worn = player.EquippedSlots.Values.Concat(player.CustomEquippedSlots.Values).ToHashSet();
            foreach (var it in player.Inventory.Where(i => i.Category == ReferencedItemCategory.Object))
                if (_objectDatabase.Objects.FirstOrDefault(d => d.Id == it.ItemId) is { } def)
                {
                    var (k, p) = C64Kind(def);
                    startItems.Add((def.Name, k, p, worn.Contains(it.InstanceId)));
                }
        }
        var data = Commodore64Pack.PackGame(maps, 0, AvatarPictures().FirstOrDefault(), player?.Name ?? "Avatar", disk, key, stats, startItems, extra, itemNames,
            _systemSettings.Clock.StartHour, Commodore64Pack.LightSteps(_systemSettings.DayNight), extra2,
            n => { var more = new D81Disk(Commodore64Build.DiskFileName(_currentProjectName ?? "GAME") + " " + n, "D" + n); _c64MoreDisks.Add(more); return more; },
            n => _systemSettings.Ultima6.Hud.DiskSwap.Message.Replace("{0}", n.ToString()).Replace("{$}", _systemSettings.Ultima6.Hud.DiskSwap.NameOf(n, _currentProjectName ?? "Disk")), extra3: extra3, extra4: extra4, commandKeys: keys, movesThings: Commodore64Uses(EventCommandType.MoveObject), bankSongs: bankIds.Select(id => SongOf(id)!.Compile()).ToList(), changes: changes);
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
        ? c.TriggerConditionBased == BookTriggerConditionBased.ByPickupItem ? 8 : 0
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
                        if (Commodore64Trigger(page.Conditions, true, takeable) == 0) left.Add($"\"{od.Name}\": {(page.Conditions.TriggerItemReference is not null ? "an item used on it" : page.Conditions.TriggerConditionBased)}{(takeable ? " (it can be picked up: only By Pickup Item)" : "")}");
                    }
            foreach (int id in w.Items.Where(i => i.Category == ReferencedItemCategory.Container).Select(i => i.ItemId).Distinct())
                if (_containerDatabase.Containers.FirstOrDefault(c => c.Id == id) is { } box)
                    foreach (var page in box.EventPages)
                    {
                        Look(page.Commands, $"the container \"{box.Name}\"");
                        if (Commodore64Trigger(page.Conditions, true, false) == 0) left.Add($"\"{box.Name}\": {page.Conditions.TriggerConditionBased}");
                    }
        }
        foreach (var (ck, common, key) in Commodore64CommandKeys())
        {
            if (key == 0) yield return $"Note: the Command Key {ck.Key} ({ck.Name}): the Commodore 64 has letters, digits, Space and F1 - F8 - it is left out.";
            else if (common is not null) Look(common.Commands, $"Command Key {ck.Key} ({ck.Name})");
        }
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

    /// <summary>A thing on the C64: 1 a weapon (its damage), 2 armour (its points), else 0 - as the Ultima 6 engine reads them
    /// (U6GameWindow.Weapons.cs: Weapon.Damage, Armor.ArmorPoints).</summary>
    private static (int Kind, int Power) C64Kind(WorldObject def) => def.Type switch
    {
        ObjectType.Weapon => (1, Math.Clamp(def.Weapon.Damage, 1, 120)),
        ObjectType.Armor => (2, Math.Clamp(def.Armor.ArmorPoints, 1, 120)),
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
