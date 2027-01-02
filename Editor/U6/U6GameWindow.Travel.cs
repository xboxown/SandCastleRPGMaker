// Ultima 6 engine (U6GameWindow) - copied from the Ultima 7 engine (GameTestWindow, build 523) and changed for Ultima 6 here only.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Things a traveller carries, ported from Exult:
///  - Keychain (content/bgkeyring/src/items/keyring.uc): double-click, then
///    click yourself - every key the party carries goes onto it ("Added 3
///    keys", the key sound, its frame showing how many: 0-4); or a door or
///    container - it works as whichever key fits (KeyInternal), or "We
///    don't have that key." / "It's not on the keyring.".
///  - Sextant (cheat_screen.cc's coordinates): (tile - origin) / 10,
///    "North"/"South", "West"/"East". Under a roof it can't see the sky.
///  - Map (intrinsics.cc display_map): its picture over the game until a
///    click (Get_click); a cross marks the party if someone in it carries a
///    sextant and they're not inside (is_main_actor_inside).
///  - Clock (items/pocketwatch.uc): " 3:05pm" said over it. A sundial: only
///    outdoors, by day.
///  - Bedroll (misc/rest_functions.uc advanceTimeDueToRest): the party
///    sleeps - for each member not starving (food 10 or more): ailments
///    cleared, health and mana back, food down by the hours slept; lights
///    burn down by the time passed. Not with enemies in sight.
/// </summary>
public partial class U6GameWindow
{
    // ================= Keychain =================

    private void UseKeychain(Used u)
    {
        if (FireUseEvent(u)) return;
        BeginChoosingTarget($"Use \"{u.Obj.Name}\" on what?", target =>
        {
            if (!ToolStillThere(u.Source)) return;
            if (target is PlayerTarget || CharacterTargeted(target) == _player) { AddPartyKeys(u); return; }
            if (CharacterTargeted(target) is not null) return;
            var keys = KeysOf(u);
            // A key: onto the ring (it's gone from where it was).
            if (KeyItemTargeted(target) is { } keyHit)
            {
                if (keyHit.Origin is MapObjectOrigin { Obj: var keyOnMap } && !IsReachable(keyOnMap)) { Refuse(MousePointerKind.Blocked, CantReachMessage); return; }
                if (!keys.Contains(keyHit.Key.Id)) keys.Add(keyHit.Key.Id);
                RemoveFromSource(keyHit.Origin);
                PlaySound(u.Obj.Keychain.AddKeySoundResourceId);
                RefreshUsed(u);
                RefreshAfterMove();
                StatusText.Text = $"\"{keyHit.Key.Name}\" is now on \"{u.Obj.Name}\".";
                return;
            }
            string[] barks = { "We don't have that key.", "It's not on the keyring." };
            // A door (KeyInternal: doors and chests alike).
            if (ObjectTargeted(target) is { Obj.Type: ObjectType.Door } door)
            {
                var fitting = keys.Contains(door.Obj.Door.RequiredKeyItemId) && !door.Obj.Door.MagicallyLocked ? ObjectDef(door.Obj.Door.RequiredKeyItemId) : null;
                if (fitting is null) { FlashPointer(MousePointerKind.Blocked); PartySay(barks); return; }
                PlaySound(u.Obj.Keychain.AddKeySoundResourceId);
                UseKeyOnDoor(fitting, door.Instance, door.Obj);
                return;
            }
            if (ContainerTargeted(target) is { } hit)
            {
                var (container, data) = hit;
                int need = ContainerLock.KeyOf(container, data); // this placed one's own key, else its kind's (b1102)
                var key = need >= 0 && keys.Contains(need) ? ObjectDef(need) : null;
                if (key is null) { FlashPointer(MousePointerKind.Blocked); PartySay(barks); return; }
                PlaySound(u.Obj.Keychain.AddKeySoundResourceId);
                UseKeyOn(key, u.Source, container, data);
            }
            // Anything else: "The target cannot be unlocked" - nothing happens.
        });
    }

    /// <summary>Keyring_data.add_party_keys: every key the party carries goes on the ring (the keys are gone from the world).</summary>
    private void AddPartyKeys(Used u)
    {
        var keys = KeysOf(u);
        int added = 0;
        foreach (var (item, list, carrier) in PartyItems().ToList())
        {
            if (item.Category != ReferencedItemCategory.Object || DefinitionOf(item) is not { Type: ObjectType.Key } key || ReferenceEquals(item, u.Carried)) continue;
            if (!keys.Contains(key.Id)) keys.Add(key.Id);
            int count = Math.Max(1, item.Quantity);
            list.Remove(item);
            foreach (var slot in carrier.EquippedSlots.Where(kv => kv.Value == item.InstanceId).Select(kv => kv.Key).ToList()) carrier.EquippedSlots.Remove(slot);
            foreach (var slot in carrier.CustomEquippedSlots.Where(kv => kv.Value == item.InstanceId).Select(kv => kv.Key).ToList()) carrier.CustomEquippedSlots.Remove(slot);
            added += count;
        }
        PlaySound(u.Obj.Keychain.AddKeySoundResourceId);
        SetFrame(u, Math.Min(keys.Count, 4)); // set_keyring_frame
        RefreshAfterMove();
        PartySay($"Added {added} keys");
        StatusText.Text = $"\"{u.Obj.Name}\" now holds {keys.Count} key{(keys.Count == 1 ? "" : "s")}.";
    }

    // ================= Sextant =================

    private void UseSextant(Used u)
    {
        if (FireUseEvent(u)) return;
        // Ultima 6: in the text area, as the Apple IIgs (travel.s UseSextant) - "12 North, 3 West." (issues.odt 2026-12-14: Windows
        // floated it over an inventory window Ultima 6 mode doesn't have, so nothing showed)
        if (PlayerUnderRoof) { U6Say(W("SkyHidden", u.Obj.Name)); return; }
        var (lat, longi) = Coordinates(u.Obj.Sextant);
        U6Say(W(lat < 0 ? "North" : "South", Math.Abs(lat).ToString()) + " " + W(longi < 0 ? "West" : "East", Math.Abs(longi).ToString()));
    }

    /// <summary>Exult's coordinates: (tile - origin) / tiles-per-degree, in 8-pixel tiles, truncated toward 0 as C does.</summary>
    private (int Latitude, int Longitude) Coordinates(SextantSettings s)
    {
        int originCellX = s.OriginCellX >= 0 ? s.OriginCellX : _map.Width / 2, originCellY = s.OriginCellY >= 0 ? s.OriginCellY : _map.Height / 2;
        double originX = (originCellX + 0.5) * _tileWidth / SpriteSizing.BaseUnit, originY = (originCellY + 0.5) * _tileHeight / SpriteSizing.BaseUnit;
        int perDegree = Math.Max(1, s.TilesPerDegree);
        int tx = (int)Math.Floor(_playerPixelX / SpriteSizing.BaseUnit), ty = (int)Math.Floor(_playerPixelY / SpriteSizing.BaseUnit);
        return ((int)((ty - originY) / perDegree), (int)((tx - originX) / perDegree));
    }

    // ================= Map =================

    private void UseMap(Used u)
    {
        if (FireUseEvent(u)) return;
        var m = u.Obj.MapPicture;
        if (m.UseAs == 1) { ShowMapView(true, 64, true); return; } // a peer gem (Object Editor > Map > When it's used)
        if (m.UseAs == 2) { StartWizardEye(); return; } // a crystal ball
        BitmapSource? First(SpriteLink link) => link.IsSet && ObjectLooks.Find(_sprites, link.SpriteGroup, link.SpriteName) is { Frames.Count: > 0 } sprite ? LoadStaticFrame(sprite.Frames[0].FilePath) : null;
        var map = First(m.Picture);
        if (map is null) { StatusText.Text = $"\"{u.Obj.Name}\" has no picture (Object Editor > Map)."; return; }
        var paperdoll = First(m.PaperdollSprite);

        // The whole view (the paperdoll, or the map alone) fits the screen, keeping its shape, in whole steps where it can (pixel art).
        double fullW = paperdoll?.PixelWidth ?? map.PixelWidth, fullH = paperdoll?.PixelHeight ?? map.PixelHeight;
        double scale = Math.Min(ViewportWidth / fullW, ViewportHeight / fullH);
        if (scale >= 1) scale = Math.Floor(scale);
        var canvas = new Canvas { Width = fullW * scale, Height = fullH * scale };
        double mapX = 0, mapY = 0, mapW = fullW * scale, mapH = fullH * scale;
        if (paperdoll is not null)
        {
            var back = new Image { Source = paperdoll, Width = canvas.Width, Height = canvas.Height, Stretch = Stretch.Fill };
            RenderOptions.SetBitmapScalingMode(back, BitmapScalingMode.NearestNeighbor);
            canvas.Children.Add(back);
            bool automatic = m.PictureWidth <= 0 || m.PictureHeight <= 0;
            mapX = (automatic ? fullW * 0.1 : m.PictureLeft) * scale;
            mapY = (automatic ? fullH * 0.1 : m.PictureTop) * scale;
            mapW = (automatic ? fullW * 0.8 : m.PictureWidth) * scale;
            mapH = (automatic ? fullH * 0.8 : m.PictureHeight) * scale;
        }
        var image = new Image { Source = map, Width = mapW, Height = mapH, Stretch = Stretch.Fill };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        Canvas.SetLeft(image, mapX);
        Canvas.SetTop(image, mapY);
        canvas.Children.Add(image);

        // Paint_map: a cross where the party is - with a sextant in the party, outdoors (unless the map says otherwise), and inside the area it shows.
        bool sextant = PartyItems().Any(p => DefinitionOf(p.Item) is { Type: ObjectType.Sextant });
        bool whole = m.AreaLeft < 0;
        double areaLeft = whole ? 0 : m.AreaLeft * _tileWidth, areaTop = whole ? 0 : m.AreaTop * _tileHeight;
        double areaWidth = whole ? _map.Width * _tileWidth : (Math.Max(m.AreaLeft, m.AreaRight) - m.AreaLeft + 1) * _tileWidth;
        double areaHeight = whole ? _map.Height * _tileHeight : (Math.Max(m.AreaTop, m.AreaBottom) - m.AreaTop + 1) * _tileHeight;
        double fx = (_playerPixelX - areaLeft) / Math.Max(1, areaWidth), fy = (_playerPixelY - areaTop) / Math.Max(1, areaHeight);
        bool onIt = fx >= 0 && fx <= 1 && fy >= 0 && fy <= 1;
        StatusText.Text = "Click to put the map away.";
        if (m.ShowLocation && (!m.OutdoorsOnly || !PlayerUnderRoof) && (!m.LocationNeedsSextant || sextant))
        {
            if (onIt)
            {
                double x = mapX + fx * mapW, y = mapY + fy * mapH;
                canvas.Children.Add(new Line { X1 = x, Y1 = y - 2.5, X2 = x, Y2 = y + 2.5, Stroke = Brushes.Red, StrokeThickness = 1 });
                canvas.Children.Add(new Line { X1 = x - 2.5, Y1 = y, X2 = x + 2.5, Y2 = y, Stroke = Brushes.Red, StrokeThickness = 1 });
            }
            else StatusText.Text = "You can't find where you are on this map. (Click to put it away.)";
        }
        PlaySound(PaperdollSoundIsGlobal ? _systemSettings.Sounds.PaperdollOpenSoundId : m.OpenSoundResourceId); // a map is a paperdoll too
        ShowObjectOverlay(canvas, takesClicks: false, scaleLikeViewport: true);
    }

    // ================= Clock =================

    private void UseClock(Used u)
    {
        if (FireUseEvent(u)) return;
        if (u.Obj.Clock.Sundial && (PlayerUnderRoof || _clock.Hour < 6 || _clock.Hour >= 18))
        {
            U6Say(W("NoShadow", u.Obj.Name)); // (Ultima 6: the text area)
            return;
        }
        // Pocketwatch: " " + hour + ":" + minute (two digits) + "am" / "pm", noon being pm.
        int hour = _clock.Hour % 12 == 0 ? 12 : _clock.Hour % 12;
        U6Say($"{hour}:{_clock.Minute:00}{(_clock.Hour < 12 ? "am" : "pm")}"); // (Ultima 6: the text area, as the Apple IIgs)
    }

    // ================= Bedroll =================

    /// <summary>The party is asleep (the screen dark): the game waits.</summary>
    private bool _restingNow;

    private void UseBedroll(Used u)
    {
        if (FireUseEvent(u)) return;
        if (_player is null || IsIncapacitated(_player)) return;
        if (AllLivingCharacters().Any(c => !IsPartyOrPlayer(c) && !IsIncapacitated(c) && Attitude(c, _player) == FactionBehavior.Attack && CanSee(c, _player)))
        {
            AvatarBark("We cannot rest with foes about!");
            StatusText.Text = "You can't sleep with enemies in sight.";
            return;
        }
        // In a pack it's only a bundle: put it down first, then sleep on it as on a bed.
        if (u.Placed is not { } laid)
        {
            AvatarBark("I should put it down first.");
            StatusText.Text = $"Put \"{u.Obj.Name}\" down on the ground, then double-click it to sleep on it.";
            return;
        }
        laid.IsOpenRuntime = true; // laid out
        RefreshObjectLook(laid);
        if (SpotsOf(laid, u.Obj).Count > 0) { LieOn(laid, u.Obj); return; } // its sleeping place (Object Editor): walk there and lie down, as on a bed
        int hours = BedrollHours(u.Obj);
        ApplyPoseSprite(PoseByName("Sleeping") ?? _idlePose);
        if (u.Obj.Furniture.AsksSleepHours)
        {
            // No sleeping place set: lies where it stands, but still asked how long.
            var f = u.Obj.Furniture;
            int most = Math.Clamp(f.SleepMaxHours, 1, SliderSettings.MaxValue);
            ShowNumberSlider(f.SleepQuestion, 0, most, Math.Max(1, f.SleepStepHours), Math.Clamp(f.SleepDefaultHours, 0, most), chosen =>
            {
                if (chosen <= 0)
                {
                    if (f.CancelSleepLine.Trim().Length > 0) AvatarBark(f.CancelSleepLine.Trim());
                    ApplyPoseSprite(_idlePose);
                    if (_map.Objects.Contains(laid)) { laid.IsOpenRuntime = false; RefreshObjectLook(laid); }
                    return;
                }
                SleepTheHoursAway(Math.Max(chosen, Math.Clamp(f.SleepMinHours, 1, most)), () =>
                {
                    ApplyPoseSprite(_idlePose);
                    if (_map.Objects.Contains(laid)) { laid.IsOpenRuntime = false; RefreshObjectLook(laid); }
                });
            });
            return;
        }
        SleepTheHoursAway(hours, () =>
        {
            ApplyPoseSprite(_idlePose);
            if (u.Placed is { } placed && _map.Objects.Contains(placed)) { placed.IsOpenRuntime = false; RefreshObjectLook(placed); }
        });
    }

    /// <summary>The screen fades to black, Exult's rest makes the hours pass at once (advanceTimeDueToRest), and it fades back in.</summary>
    private void SleepTheHoursAway(int hours, Action? onWake)
    {
        _restingNow = true;
        var dark = new Rectangle { Fill = Brushes.Black, Opacity = 0, IsHitTestVisible = false };
        Panel.SetZIndex(dark, 999);
        ViewportHost.Children.Add(dark);
        var fall = new DoubleAnimation(0, 1, TimeSpan.FromSeconds(1.2));
        fall.Completed += (_, _) =>
        {
            Rest(hours);
            var rise = new DoubleAnimation(1, 0, TimeSpan.FromSeconds(1.2));
            rise.Completed += (_, _) =>
            {
                ViewportHost.Children.Remove(dark);
                _restingNow = false;
                ShowDefaultHudView(); // (awake: the HUD's default view - b1190)
                onWake?.Invoke();
                StatusText.Text = $"You wake, rested ({hours} hour{(hours == 1 ? "" : "s")} have passed).";
            };
            dark.BeginAnimation(UIElement.OpacityProperty, rise);
        };
        dark.BeginAnimation(UIElement.OpacityProperty, fall);
    }

    /// <summary>Not with enemies in sight (Exult's rest refuses too).</summary>
    private bool FoesInSight() =>
        _player is not null && AllLivingCharacters().Any(c => !IsPartyOrPlayer(c) && !IsIncapacitated(c) && Attitude(c, _player) == FactionBehavior.Attack && CanSee(c, _player));

    /// <summary>
    /// Lying down in a bed: the slider asks how many hours (the bed's own
    /// range), then the hours pass as Exult's rest does. Escape: just lying
    /// there. Enemies in sight: no sleeping.
    /// </summary>
    private void AskHowLongToSleep(WorldObject bed)
    {
        var f = bed.Furniture;
        if (_player is null) return;
        if (!f.AsksSleepHours)
        {
            // A bedroll that doesn't ask: its own hours (or until dawn).
            if (bed.Type == ObjectType.Bedroll && !FoesInSight()) SleepTheHoursAway(BedrollHours(bed), null);
            return;
        }
        if (bed.Type == ObjectType.Bed) { U6Rest(); return; } // Ultima 6: no slider - its Rest verb's "How many hours?" in the text area (issues.odt 2026-12-14)
        int max = Math.Clamp(f.SleepMaxHours, 1, SliderSettings.MaxValue), min = Math.Clamp(f.SleepMinHours, 1, max);
        // From 0: 0 is "don't sleep" (the sleeper says so and gets up).
        ShowNumberSlider(f.SleepQuestion, 0, max, Math.Max(1, f.SleepStepHours), Math.Clamp(f.SleepDefaultHours, min, max), hours =>
        {
            if (hours <= 0) { CancelSleep(bed); return; }
            if (FoesInSight()) { AvatarBark("We cannot rest with foes about!"); StatusText.Text = "You can't sleep with enemies in sight."; return; }
            SleepTheHoursAway(Math.Max(hours, min), null); // wakes still lying in bed - move to get up
        });
    }

    /// <summary>advanceTimeDueToRest for the party, then the clock moves on.</summary>
    private void Rest(int hours)
    {
        foreach (var member in AllLivingCharacters().Where(IsPartyOrPlayer).ToList())
        {
            var vitals = VitalsOf(member);
            if (vitals.Food < FoodWellFed && member.Survival.CanGetHungry) continue; // "The party member gets nothing from rest if he is starving"
            foreach (var ailment in new[] { Ailment.Asleep, Ailment.Poisoned, Ailment.Paralyzed, Ailment.Cursed, Ailment.Charmed, Ailment.Invisible, Ailment.Protected })
                Cure(member, ailment);
            ShowInvisibility(member);
            // recoverPropByRest (the original's own usecode, not in Exult's source): here a full night (8 hours) brings health and mana all the way back.
            int maxHp = MaxHp(member);
            if (GetHp(member) is int hp && maxHp > 0) SetHp(member, Math.Min(maxHp, hp + (int)Math.Ceiling(maxHp * hours / 8.0)));
            int maxMana = Stat(member, BuiltInStatKind.Magic, 0);
            if (maxMana > 0) SetStat(member, BuiltInStatKind.Mana, Math.Min(maxMana, Stat(member, BuiltInStatKind.Mana, 0) + (int)Math.Ceiling(maxMana * hours / 8.0)));
            if (member.Survival.CanGetHungry) vitals.Food = Math.Clamp(vitals.Food - hours, 0, SurvivalSettings.MaxFood); // set_npc_prop(FOODLEVEL, -sleep_time)
        }
        int minutes = hours * 60;
        _clock.AdvanceMinutes(minutes);
        // Lights burn down by the time slept; plants grow; the hour's schedules are taken up.
        BurnLights(minutes);
        GrowPlants(minutes);
        _lastObjectMinute = TotalMinutes();
        _lastNewTypeMinute = TotalMinutes();
        _lastClockMinute = TotalMinutes();
        ScheduleNpcs(_clock.Hour);
        ShowClock();
    }
}
