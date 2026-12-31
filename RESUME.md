# RESUME

**Last build: b1144** (2026-12-30). Behaviour audit list: 1 theft + 2 heard noise DONE on IIgs (b1143) and MEGA65 (b1144), both tested. Custom stats lock b1142. STILL TO BUILD: 3 uneasy (onlookers of a fight, 1 in 3 per second, 30 s cooldown), 4 kites + outdoors-only line, 5 status outline (coloured outline round a character with a lasting condition), 6 hit flash (red outline, red screen when badly hurt), 7 can't-sit message + line, 8 MEGA65 move aside, 9 MEGA65 fear running, 10 MEGA65 Member Name on the inventory view. MEGA65 theft: ov62 +21 thpre / +24 thpost, ov21 +9 thname / +12 thpenal, ov12 +21 thhound / +24 thfollows, M_THEFT=72; args in free RAM $1152-$1156. ALWAYS dotnet build the editor after editing MainWindow.Mega65Data.cs.
 HERE (power cut, lost connection, crash)

This note is updated and pushed with every build. After any interruption, read it first and carry on from **"Now"**.
The build-by-build history is in `Player/mega65/PORT.md` (newest at the bottom) and in git (`bNNN - ...` commits).

## Last build
- **b1063** (installed): the MEGA65 cannon works; before it b1056-1062 (tiles, new game after death, live stack numbers,
  left+up keys, idle pose, text wait, bag closes from the Character Sprite - tested). The user plays the game A to Z next.

## Now - A: "the item used on it" (the user, 2026-12-24) - Ultima 5 to Ultima 8, every platform supported today
The user: no new command - added to what exists. A thing used on another (a tool on a cannon, cannonballs on it):
1. **Advanced If, two new conditions:** "The item used on it is carried" and "The item used on it lies on the map".
2. **The Thing field** of Delete Object / Change Object Look / Move Object (and the others with a Thing): a new choice
   **"The item used on it"** - the very copy interacted with (one of four prefab cannonballs side by side, or the one carried),
   never a fixed x,y.
   The user's cannon then: Advanced If "lies on the map" -> load, Set SetCannonBalls 9, Delete Object: the item used on it;
   Else -> load, Remove Item.
**Order:** Windows (U6/U5 engine, then the U7 GameTestWindow, then U8) and the editor's Advanced If / Thing pickers; the Apple
IIgs (compile + player); the MEGA65; the C64 (Ultima 5); the C player (U6/U7/U8 - Linux, Mac, Amiga, MorphOS, PS2, PS3).
Each finished platform: a build, PORT.md / this note, commit, push, install when the editor is closed.
**Progress:** b1064 WINDOWS DONE - GameConditionKind.UsedItemCarried / UsedItemOnMap (labels, the editor's notes), evaluated in
the U6/U5, U7 and U8 engines from _combinedOrigin (the tool's use sets it too, as combining did); Thing "UsedItem" (the editor's
Thing field: "The item used on it") - ThingOf gives the map copy; Delete Object takes a carried one from its things.
b1065 ALL PLATFORMS DONE - the IIgs (compile: op 36 sub-codes 9 / 10, Thing name $FFFB; hist.s GcUsedCarried / GcUsedOnMap,
ext.s ThingOfUsed from UseRec), the MEGA65 (ov4 gcusedcar / gcusedmap, ov3 xtthing $FFFB from USEREC), the C player (conditions
41 / 42, Thing "UsedItem", Delete Object takes a carried one; set by tool_target and both combine drops). The C64 (Ultima 5) has no
Advanced If conditions - the user keeps it simple, nothing to add. A IS DONE; the user to try it (the cannon: see "Now").

## B: Task E, the per-platform sound composer with AI - DONE (b1066-b1071); now: issues.odt
One song format in the editor; a tab per platform (Amiga Paula with stereo/mono + the power-LED filter, Vampire SAGA, MorphOS,
PS2, PS3, MEGA65, a pro mixer for Windows / Linux / Mac); a music driver in every player; the C64 composer's AI as the start.
Weeks - one platform at a time (the editor + song format first, then Windows/Linux/Mac, then the retro players).
**Progress:** b1066 STEP 1 DONE - Engine/ComposerSong.cs (the one format + every machine's settings), ComposerSynth.cs (played
as each machine plays it: channels, 8-bit DACs, Paula's panning / LED + A500 filters, SPU2 rooms, the desk's EQ / reverb /
compressor), ComposerAi.cs (SidComposerAi's music dressed for the machine); Editor/SoundComposerWindow.cs (Tools > Sound
Composer: tracker, mixing desk, instruments + samples, a tab per machine; IIgs / MEGA65 projects: their own tab only; opens on
the last Build's platform - MainWindow.SoundComposer.cs). Saved = a WAV in the Sound Editor (so Windows and every C-player
platform plays it now) + ComposerSong JSON. NEXT: native drivers - the IIgs (Ensoniq), the MEGA65 (DMA audio), then Paula
(ProTracker-style) for the Amiga 68k / Vampire in the C player. b1067: the IIgs / MEGA65 tabs save 8-bit mono (11025 Hz on the
IIgs - its 60 KB = ~5.5 s; the MEGA65's rate knob) so their builds take them now - effects whole, songs cut: the native
sequencer drivers (note data + small instrument samples on the DOC / audio DMA) are the next step.
b1068 (the user's rules): Ultima 5-8 = ONE composer, a tab per Build platform, each song for one platform only - saved in that
machine's own format (ComposerExport: Paula = ProTracker M.K. .mod; Vampire V4 PAMELA = 8CHN .mod - PAMELA is 8 channels at
$DFF400+n*$10, PTR/LEN/VOL(8.8 L|R)/CTL(16-bit, one-shot, stereo)/PER, per flype44/Vampire AUDIO saga_audio.h; PS2 = SPU2 ADPCM
.vag; PS3 48 kHz; AHI / desktop WAV), and left out of every other platform's Build (PlayerPack.ComposerTarget). C64 = its SID
Composer; IIgs / MEGA65 = one composer, no tabs. NOT YET: the Windows build doesn't filter by platform; the players still play the
preview WAV - NEXT the players' native drivers (Paula / PAMELA .mod replayer in the C player's Amiga audio, SPU2 .vag on the PS2,
then the IIgs DOC and MEGA65 DMA sequencers).
b1069: the C player plays them natively - Player/src/mod.c (ProTracker / PAMELA module replayer: M.K. / 6CHN / 8CHN / 16CH,
effects 0-F + E; the SPU2 VAG decoder), sound.c DEC_MOD / DEC_VAG (in memory as 8SVX), mod.c in every build script; the module
carries the machine's settings in a "SCND" block at its end (stereo / mono, separation, LED filter, A500 filter, master, pans) -
on a real Amiga / Vampire the game sets the power-LED filter (CIA-A $BFE001 bit 1, platform_amiga_audio.c led_filter); PAMELA
tab: stereo / mono + separation added (the user). PlayerPack.SoundFileFor: the Amiga 68k / Vampire / PS2 builds pack the native
file (Ps2Sounds too). Tested in Ubuntu: the editor's .mod / .vag played by mod.c - length, pitch (zero crossings within 4%), pans,
LED wish right. NOT on real hardware yet. NEXT: the IIgs DOC and MEGA65 DMA sequencers; the Windows build's platform filter.
b1070 MEGA65 MUSIC DRIVER: Player/mega65/ov58.s (";@org $2400" - mkov.py honours it; main copies it to $2400 after loaddata,
$2400 = RTS before; tick and idle call it each frame): "SQ" songs (ComposerExport.Mega65Seq - 2 DMA channels 1 / 3 with 8-cycle
looped samples at 16744 Hz + software envelope, 3 SID-1 voices; DMA steps / SID frequencies tables, rows of note+1 / $FF off,
instrument) - overlay 24's musplay hands it over (MDRV+3), musoff / musvolset too; the build passes the .m65sq through
(MainWindow.AppleIIgs.cs pack). TRIED in xemu (harness M65SONG=<.m65sq>: the song as the map's ambient music): playing, row 56/128,
envelopes moving - not listened to. NEXT: the IIgs DOC sequencer; the Windows build's platform filter.
b1071 B IS DONE: the IIgs music driver Player/iigs/seq.s (second code segment): "SQ" v2 songs (ComposerExport.IigsSeq - 256-byte
cycles on DOC pages $60-$6F, 4 KB one-shots at $40 / $50, oscillators 20-24, frequencies for 32 oscillators) - waves written into
the DOC's RAM through the GLU (long addresses $E0C03C-F, interrupts off), PlaySound hands a music generator's "SQ" sound to
SeqStart, StopGen stops it, TimeGoesOn runs SeqRun (GetTick, caught up); the IIgs pack passes .iigssq through. TRIED in headless
KEGS (real ROM + GS/OS; harness IIGSSONG=<.iigssq> writes the .2mg): SqOn 1 on generator 4, rows 123 -> 39 (wrapping 128), 4
channels' envelopes live, header right - not listened to. Windows: SoundPlayback.InGame - the game windows don't play another
platform's song. (The IIgs's frequencies assume GS/OS's 32 oscillators.) Then: issues.odt.
## issues.odt 2026-12-25 (7 items) - b1072: 1 composer previews whole (the IIgs / MEGA65 play the notes; IIgsSoundOk skips songs;
songs saved as Music are in Play Music / the map's ambient, not Play Sound - tell the user); 2 + 3 Close Project 85 s -> 0.13 s,
Undo 97 s -> 0.4 s, map build 102 s -> 0.4 s (animated squares: a picture + animator only while on the screen - TileChunks.cs
_animatedCells; harness "x timing"). STILL: 4 mirror break on the MEGA65, 5 inventory flicker on the pulsing count, 6 death by
the cannon (body pose, key -> title), 7 IIgs + Windows: a cannonball lying on the map usable on the cannon (as the MEGA65).
b1073 ALL 7 DONE: 4 the broken mirror is solid now (Give / Create Object's flags carry the object's Solid - MainWindow.AppleIIgs.cs
Item delegate; it was walkable on the MEGA65: xemu PX 44,26 -> 44,27); 5 the pulse redraws only stacks' cells, each its background
first (ov8 +39 invpulse, the core's 16-frame call) - no whole-grid wipe; 6 death by an event (the cannon): endevent / the talk's end
keep MODE 7 when AVDEAD, killwp + dies call ov7 +18 avdies (AVDOWN, AVBODYS = the bodies part's first word - the core's avlook draws
it, the death music) - xemu: "Andrew killed!", lying, a key -> the title; 7 IIgs: SpecUse sends a tool on the map to StartUseOn
(Windows already did - UseThing). Next: the user's word.
b1074 (the user: "do 1 and 2 ... do final edition as well"): 2 the MEGA65 disk swap TRIED in xemu (DISKROOM=1000: 2 disks) - the
swap screen shows the user's picture + its animation (the same picture at 144,60 - their settings); the real swap needs xemu's
disk menu (the user). 1 loading: random border colours (RNDB 8-bit LFSR in loaddata); errors Kickstart style - getb: READST
& $83 after a sector -> the whole screen RED (2), the section count 0 or > 32 -> PURPLE (4), the drive's light on, stopped
(loadfail) - not provoked (the disk is encrypted). FIXED my b1070 slip: the idle loop's "lda DSKERR" had been folded into the
jsr MDRV line's comment. NEXT: THE FINAL EDITION - Containers + Books into the Object Editor with the project upgrader (memory
note future-cleanup-plan): backup, every container / book an object, every reference re-pointed, before/after check; run on
copies of I:\test, I:\Ultima6Mega65, I:\Ultima6Demo(Apple2gs), I:\Ultima5C64 first.
THE USER CHOSE THE TRUE MERGE (2026-12-25): see FINAL-EDITION-PLAN.md (repo top) - stages 1-6, the five projects
(I:\Ultima5C64, I:\Ultima5demo, I:\Ultima6Demo, I:\Ultima6Demo(Apple2gs), I:\Ultima6Mega65), the migration helper with the
cartoon ambulance + progress bar. NEXT: stage 1 (the model + Engine/ProjectUpgrader.cs, tried on copies). b1075: STAGE 1 DONE (see FINAL-EDITION-PLAN.md
Progress). b1076: stage 2's first part (Object Editor kinds). b1077: stages 3 + 4 by the bridge
(LegacyView). b1078: stage 5 (Dr. Sandcastle + the switch-over). STAGE 6 DONE: the five real projects
upgraded (backups "I:\<name> (before the final edition)"). THE FINAL EDITION IS COMPLETE - waiting for the user's word.
b1079 (the user, 2026-12-26): the Object Editor's Copy / Paste (Paste = a new object of its own from the copied one - its kit,
events, every setting; "<name> (copy)"; the original untouched - one mirror kit made into a second, different one); the
Container / Book kinds' button renamed "Settings..." - it opens the Container / Book editor on just that object: no list box on
the left, no toolbar, titled "<name> - Settings" (Editor/ObjectSettingsMode.cs).
b1080 (the user: "sharing need to be eliminated ... the only sharing is changing the main object from the object kit"): kits OWN
their pieces - WorldObject.OwnerKitId; Engine/ObjectKitModel.cs KitOwnership (OwnPiece: the kit's own JSON copy of an object, in
the folder "<kit> - its pieces", kits inside kits too; MakeIndependent re-points the kit's events' "KitPiece:Object:<id>:<n>";
MakeAllIndependent at project load converts older projects' shared pieces - status line, kept when saved). The Object Kit window
glues the kit's own copy; Object Editor Paste of a kit copies its pieces too (shares nothing). TRIED on a copy of I:\Ultima6Mega65:
the mirror kit 106's piece became 112 (its own copy of 71 - 71 stays for the standalone mirror), both events re-pointed; in xemu the
kit's mirror shows its reflection, is solid, and breaks apart into the broken mirror.
b1081: Tools > Object Kits list: Copy / Paste beside New / Open / Delete (Editor/ObjectClipboard.cs - one clipboard + paste for it and
the Object Editor; a pasted kit's pieces copied - its own prefab); the list shows only top kits (not kits' own pieces). TRIED
(harness "x kitpaste"): Mirror 106 (piece 112, events -> 112) pasted as "Mirror (copy)" 113 (piece 114 owned by 113, events -> 114).

## Last before the final build - C
Random border colours while loading; error codes as border colours (Amiga Kickstart style) - the MEGA65 already flashes its
border while it loads again after a death (the user loves it - keep).

## Standing rules
- All platforms match Windows (the IIgs is the Ultima 6 reference); the MEGA65 never married to its ROM (documented registers,
  the KERNAL jump table only); work on copies of the user's projects (new folders - no rm -rf on test folders).
- Install every build into H:\Sand Castle RPG Maker when the editor is closed (keep the 9 files in `Logos`); bump
  Editor/BuildInfo.cs (rec.py) every build.

## How to build and test (MEGA65)

- Build the player: `bash Player/build_mega65.sh` (from `H:\SandcastleRpgMaker`). Build the editor: `dotnet build Editor/Editor.csproj -c Debug`.
- Record a build: `python H:\_sandcastle_test_temp\rec.py N "<long description>" "<short>"`, add an entry to `Player/mega65/PORT.md`, commit ("bNNN - ..." ending with the Co-Authored-By line) and push.
- Test harness: `H:\_sandcastle_test_temp\iigsreal` (`dotnet build iigsreal.csproj`; copy `SandcastleRpgMaker.*.dll` and `Editor/Runtimes/Mega65/*` into `run/`).
  - `SANDCASTLE_M65_KEYS=... M65TEST=1 ./run/iigsreal.exe "H:/_sandcastle_test_temp/u6gs_mirror2/Ultima6Demo(Apple2gs).msrp" x c64` writes `m65demo.d81`.
  - Test keys: PETSCII codes; `32` is a pause only; `SP` is a real Space; 13 Return, 17 down, 145 up, 29 right, 157 left.
  - **Since b998 the game starts at the title**: a test's first key is usually `13` (Create New Character); the demo's opening event then needs two keys (`SP,SP`).
  - Run in xemu: `& "C:\Users\Fahed Al Daye\.claude\jobs\914d2f5c\tmp\xemurun.ps1" -Disk ... -Secs N -Shot png -Mem bin`; symbols in `Player/mega65/u6.sym`.
- Rules: never marry the MEGA65 player to its ROM (KERNAL jump table and documented registers only); work on copies of the user's projects; data passed between overlays lives in the core; `part` overwrites T3, T4, T5.

## issues.odt 2026-12-29 round - see ISSUES-2026-12-29.md (19 items, the user's own list)
b1082: 1 shared object ids fixed (CreateNew above every id; RepairSharedIds on load + a message; the user's IIgs project had
bookshelf + New Container both 129); 2 same-named objects apart in the IIgs / MEGA65 packs (MakeAppleIIgsPack renames duplicates
"name" + U+001F + id while packing, AppleIIgsGamePack.Shown strips it when GAME.DAT is written); the bridge inside
MakeAppleIIgsPack too. The bridge itself WORKS on the user's IIgs project (harness "x bridge": 8 containers back) - item 3's cause
is elsewhere: reproduce in KEGS (Use on the carried backbag -> "On what?"; Look not spilling; crate "Not possible").
b1083: item 3 - containers: ProjectUpgrader.Downgrade keeps InstanceId 0 for a placed container with nothing of its own (the games
fill from StartingContents only at 0 - the upgrade had numbered them, so every container was empty, all engines); with b1082's
bridge in MakeAppleIIgsPack the IIgs / MEGA65 get containers again (flags 130). Harness modes "x bridge", "x packobjs [name]".
NEXT: item 4 (the black unseen area - Exult / Ultima 6's own way).
b1084: item 4 - the black unseen area: Nuvie's boundaryFill on all four (U6Sight.cs, iigs/sight.s, mega65/ov53.s, src/world.c):
8-way flood, no ray filter. NEXT: item 5 (answer the folder-names question).
b1084 note: item 5 answered in ISSUES-2026-12-29.md.
b1085: item 6 - use-on reach: Locks.cs BeginChoosingTarget wraps Use/eat/drink/lockpick picks; iigs ownev.s UseOnCell + liquid.s PourOn;
mega65 ov6.s before the ov41 call; src gumps.c pick_target. NEXT: item 7 (the spittoon's Play Sound).
b1086: b1084's sight reverted on all four (the user: could see inside a house from afar; "revert back to the old way"). NEXT: item 7.
b1087: item 7 - Composer-made sound effects ("SQ") play through the song driver: iigs/sound.s (GEN_EVT, once), mega65/ov24.s (.sn: restart as SKIND 1). Harness mode "x sounds". NEXT: item 8 (sleep potion, potion kinds).
b1088: item 8 - Sleep: effect Seconds (U6 Effects.cs _sleepSeconds, iigs ailments.s ESecs, mega65 ov20 ESECS, src vitalsSleepSeconds); lying look: U6 AsleepPoseName (Unconscious), iigs main.s (Avatar + characters by AilsOf), mega65 AVSLP (Avatar only - characters still to do), src stop_acting. Harness "x potions". NEXT: item 9.
b1089: item 9 - U6Keys Poisoned / PoisonGone; IIgs pack words 141-142 (before "Avatar", the last); iigs ailments.s SayWP, mega65 ov20 saywp, src vitals.c. NEXT: item 10 (65532 instead of negative HP).
b1090: item 10 - iigs stats.s Decimal: $FC00-$FFFF as negative. (MEGA65 core is FULL at $9FFF - a 24-byte add overflowed; put new code in overlays.) NEXT: item 11 (kit door hinge / destroyable).
b1091: item 11 - KitOwnership.CarryCannotBeDestroyed on load (MainWindow.xaml.cs). Hinge = user edited 138 not the kit's own 142. Harness "x objjson ids". NEXT: item 12 (composer AI).
b1092: item 12 - SidComposerAi: negated music words stripped, random key/tempo; ComposerAi answer. Harness "x compose words". NEXT: item 13 (U6-only chairs).
b1093: item 13 - ObjectEditorWindow u6Chair (dial fourOnly, no back / spot editor); U6 Objects.cs + src use.c: no SitOn by Use in U6. NEXT: item 14 (U6 container Settings popup).
b1094: item 14 - ContainerEditorWindow.ShowAsSettings hides Identity + SolidSize in U6. issues.odt: 13 pictures lost their links (media/image5,6,12-14,16-20,22-24) - repair before the green marks. NEXT: item 15 (noise level, Hearing / Blind).
b1095: item 15 - WorldObject.NoiseTiles, CharacterDefinition.Blind; U6/U7/U8 CanSee + Hears; iigs senses.s (HrTab $8000 blind, $4000 gear noise; AvNoiseSum); src combat.c + items_equipped_noise. MEGA65: no hearing at all - still to port. NEXT: item 16 (placed containers own contents in the Map Editor).
b1096: item 16 - MainWindow.Free.cs right-click "What's inside this one" for ObjectInstance containers. NEXT: item 17 (condition Execute On Use Self).
b1097: item 17 - BookTriggerConditionBased.ByUseSelf (enum 32); IIgs pack trigger 26 (verbs.s map + carried), mega65 ov6 (26), src use.c / gumps.c (32); U6 / U7 / U8 Objects.cs. IIgs segment 1 FULL - near.s moved to .code2 (boots). NEXT: item 18 (container trigger By Throw Away).
b1098: item 18 - BookTriggerConditionBased.ByThrowAway (33); U6 / U7 / U8 Interaction.cs drop; iigs inventory.s (27), mega65 ov6 (27), src gumps.c (33). NEXT: item 19 (all platforms + green Complete marks in issues.odt - REPAIR its 13 lost picture links first).
b1099: item 19 - issues.odt: 13 lost picture links repaired (empty xlink:href in order = the unused media), a green "Complete" list
for items 1-19 at its end (backup _sandcastle_test_temp/issues_backup_b1098.odt). ISSUES-2026-12-29.md ALL DONE.
Open follow-ups: MEGA65 hearing / noise / Blind (item 15); MEGA65 sleeping characters' lying look (item 8: the Avatar only);
the IIgs window rule for sight was not added (Windows only, b1084 reverted anyway). The user tests next.
b1100: Ultima 6 book Settings window - BookEditorWindow.ShowAsSettings hides Identity + Behavior (incl. SolidSize); words notepad + Event stay. NEXT: IIgs DISK MODE (memory iigs-disk-mode.md): GAME.DAT cut into GAME.DAT + GFX.n (encrypted), loader in main.s LoadData + sound.s FindFile/SwapFor; F5 asks hard drive / disk mode.
b1101: IIGS DISK MODE done. Engine/AppleIIgs.cs IigsFiles(diskMode) + Scramble (GAME.DAT: 18-byte "SCX1" header, scrambled per
512-byte block; disk mode: the pictures' bytes (Marks pix0..pix1) cut into GFX.n, 768 KB each). Player: main.s LoadData (header,
reads around the gap, keeps the handle on Restart), gfxload.s GfxLoad (local / DISKS.DAT disk / Alert Try Again-Quit) + Unscr;
LoadDisks now before LoadData. Editor: Build's floppies use disk mode, hard disks one scrambled GAME.DAT; F5 asks Yes = hard
drive / No = disk mode (MakeAppleIIgsFloppySet, KEGS s5d1/s5d2). Tested in headless KEGS: hard drive, disk-mode files on one
volume, and two floppies (GFX.1 found on disk 2). NOT tested: the "put in the disk" Alert, Restart after death, 3+ disks.
Harness: copy Editor/Runtimes/AppleIIgs/SANDCASTLE into iigsreal/run/Runtimes (it had a stale player).
b1102: (1) placed containers' own lock (U5-U8): ObjectInstance / PlacedItemInstance OwnKeyItemId (-1 none) + OwnPickLockDifficulty
(0 can't be picked), null = its kind's; Engine ContainerLock.KeyOf / PickOf; Map Editor right-click Starts locked / Key / Picklock
(MainWindow.Free.cs AddOwnLockMenuItems); games: U6/U7/U8 Locks.cs + Travel.cs, IIgs pack keyCode bits 10-14 (keys.s LockCode masks,
chest difficulty = level x 2), MEGA65 ov14 (can't = hardest, 5%), C player mechanisms.c box_key / box_pick, C64 pack. Copies keep
own contents + lock. (2) Ultima 6 book: breaking / destroyed looks + open / close / page-flip sounds in the Object Editor, hidden in
Settings; Settings windows get the object's own name / weight / price / look first (SyncIntoSettings - a hidden field no longer
brings back an old value). Harness "x ownlock N".
b1103: the container items (What's inside / Starts locked / Key / Picklock) moved into AddObjectStateMenuItems (MainWindow.Objects.cs) - the Objects layer's right-click menu had none of them (the user: "it is not there").
b1104: THINGS ON IT, part 1 (Windows). WorldObject.ThingSpots (ThingSpot X, Y, Accepts, StartsWith), ObjectInstance.OnSpots +
SpotsNow; triggers ByItemPutOn / ByItemTakenOff; GameConditionKind.ThingOnIt. Object Editor "Things on it" canvas (any type -
ObjectEditorWindow.ThingSpots.cs); Map Editor right-click "Things on this one". Windows U6 engine U6GameWindow.ThingsOn.cs: Get takes
the top thing off, drop onto it (Combine.cs) / Use > On what? puts on; drawn on all three Windows engines (ObjectSlotPictures.WrapSpots).
NEXT: Apple IIgs, MEGA65, C player (+ U7 / U8 Get / put), then the CommandList tutorial (rod, hook, meat).
b1105: THINGS ON IT, part 2. IIgs: pack puts each thing on a spot as an object inside its holder (flag 256, In = holder, x = spot,
y = $FFFE) + GAME.DAT's last section = the holder kinds' spots (Marks "spots"); player spots.s (ParseSpots after ParseKits, SpotsDraw
in DrawObjects via DrawSprite0's HkForce, SpotTakeOff in Get, SpotDropAt in DropHere, SpotUseOn in UseOnCell; triggers 28 put on /
29 taken off). KEGS: the cannonballs drawn on the spittoon (Get / Drop not proven there yet). C player: world.c spot_thing /
world_spot_top / take / put / put_at + drawing; u6.c Get; gumps.c drop (triggers 34 / 35). CommandList.docx: step-by-step rod / hook /
meat tutorial. OPEN: MEGA65 (its core is full - needs room freed first); Windows U7 / U8 Get / put (they draw it); C player Use > On
what?; the IIgs / C player "It has a thing on it" condition; stacks put on whole. IIgs segment 1: 31 bytes left; data ~600 bytes left.
(after b1105) MEGA65 core room: TRIED moving buffers (FMTBUF, EXSTK, EXTAGS, DBGL, SECT, buf...) to $C000 (+ $D030 bit 5 off, cleared
at start): the game no longer starts (BASIC screen) - $C000 is not safe RAM while the game runs. REVERTED. Next idea: dump memory
while playing to find really free RAM, or move core code (called only from the core) into overlays.
NOW: HUD Editor "Party List" piece (memory party-list-hud.md), Windows first.
b1106: HUD PARTY LIST (Windows). HudPieceKind.PartyList + HudPiece.Party (PartyListSettings: rows, row height, sprite / name / hp /
icon places, HpText, NameColor, Ailments colour + icon, HpColors below %, up / down arrows). HUD Editor (HudEditorWindow.PartyList.cs:
drag-the-parts row frame, colours, arrows; canvas preview). Game U6GameWindow.PartyList.cs (rows, ailment queue = Vitals.Order oldest
first, hp colour, arrows + mouse wheel; redrawn when a member's name / hp / ailment changes). NEXT: Apple IIgs party list, then
MEGA65 (room first), then the Character Kit plan.

## QUEUED (user, 2026-12-30) - Ultima 6 floating text, after verbose
- Windows is the reference; U6 has no floating text: lines go in the text area. Floating text ONLY as fallback when the HUD has no text area (Windows + C player already do this).
- PARITY FIX FIRST: IIgs + MEGA65 lack the no-text-area fallback (bug) - draw floating text over the character when the HUD has no text area, as Windows. With a text area: unchanged.
- NEW: "Floating Text" settings tab (Ultima 6 projects only): font (Sprite Editor font or standard), colour, size - used on every platform.
- No text area (user, 2026-12-30): the game still works fully - carried items, Use, Attack, Look, every verb as normal; only the text area's lines are gone (they float instead). Talking: the author makes custom dialogs, so no typed text input is needed for chatting.
- Tab shown/hidden ONLY after an F5 test run (Windows, MEGA65 emulator, IIgs KEGS), never while editing the HUD: HUD without a text area + F5 run (engine uses defaults) -> after the window/emulator closes, the tab appears. Text area added back -> tab stays until the next F5 test ends, then hides.

## IN PROGRESS (2026-12-30): behaviour audit -> build all (user: "do them all")
Missing on IIgs/MEGA65 vs Windows U6: 1 theft (+H_STOLEN history), 2 heard noise, 3 uneasy, 4 kites + outdoors-only, 5 status outline, 6 hit flash (red outline / red screen), 7 can't-sit message + bark, 8 MEGA65 move aside, 9 MEGA65 fear running, 10 MEGA65 Member Name in inventory view. Custom-stat lock DONE b1142.
THEFT design (Windows U6GameWindow.Combat.cs CheckTheft/Theft/AttackPlayer/StartHounding): owner = placed BelongsToId, else object/container definition owner (OwnerOf / ObjectOwner: char + faction), things in an owned container = container's. Theft: chunk (16x16 squares) change resets warnings; witness = nearest non-party, up, sympathetic (owner, same faction, or ally of the faction), <=12, sees the Avatar, facing it or hounding; none -> nearest sympathetic 1 in 2 HeardNoise(7). Witness: faction relationship -= TheftPenalty (FactionModel), faces Avatar, hounds (follow ~3, give up past 20), warnings++; warnings <= its TheftWarning lines (not human: 3) -> line [warnings-1] (in order); else CallForHelp(5) + AttackPlayer(includeSelf): up to 3 sympathetic seeing within 20 attack.

## QUEUED (user, 2026-12-30): sound drivers on the vertical-blank interrupt, like the Amiga
- Apple IIgs: the Sound Composer note driver (seq.s SeqRun/SeqTick) driven by the 60 Hz NTSC VBL (heartbeat / VBL interrupt), not the main loop.
- MEGA65: its music driver (overlay 58, MDRV - now called from the idle loop's frame count) on a 50 Hz PAL raster interrupt.
- Fixed to the machine's frame rate on purpose (as Amiga PAL games on NTSC): the MEGA65 build expects PAL 50, the IIgs NTSC 60.
- Then remove the b1146 stop-gap (SeqRun called from DrawView rows and PrintWord).

## b1147 (2026-12-30) - committed + installed at the user's word
Done in the working copy (b1147, uncommitted): Unease (IIgs gcmore UneasyRun, MEGA65 ov62 +27), can't-reach seats (word 144; IIgs ChairUse/SeatReach, MEGA65 ov6 chairuse),
MEGA65 fear (ov20 +24 FEARTAB, ov12 fearrun), MEGA65 move aside (ov62 +33, core .try2), Member Name live = shown member (IIgs LblName, MEGA65 ov8 hudname, INFO+1160),
kites (words 145-147, "kites" section after theft; IIgs gcmore KiteUse/KiteRun/KiteRaise - TESTED in KEGS; MEGA65 ov62 +36/+39, core kiteraise/KFON - builds, boots, not yet seen flying).
Status outline: Windows U6 has none (n/a). Hit flash: Hit Spark already on both.
Next: MEGA65 kite test (keys), then the VBL sound drivers (IIgs 60 Hz NTSC only, MEGA65 50 Hz PAL only; wrong region -> "wrong region, audio muted" in the text area or floating), remove b1146 stop-gap.
User said "ultima 6 for mega65 is really bad now" - asked what they see (installed build is still b1146).

Also in b1147: IIgs carried book read the wrong text (A lost over NewLine/RefreshInventory) and carried Use page cut its <more> wait (stz Mode after ObjEvent) - fixed, deed tested in KEGS. MEGA65 hudname keeps the text pen + $b0.
Queued: Sound Composer REAL AI (GPU, audio-only, conversational; U5-U8 all platforms) - ask which local model first. Then the VBL sound drivers.

## b1148 (2026-12-31) - committed + installed
Music on the vertical blank. IIgs: vbl.s (third code segment .code3 - asm816 learnt it): VqMeasure counts GetTick over one ReadTimeHex second (<55: PAL), SetHeartBeat task VqTask -> VqHandler -> SeqBeat every VBL; DelHeartBeat in Quit; PAL: SndCount 0 + word 148 at the first PromptLine. MEGA65: u6.s irqinit ($D06F bit 7 NTSC -> REGBAD), raster IRQ line 250 via $0314 chained -> MDRV; tick/idle no longer call MDRV; ov24 playany refuses on REGBAD, song start/stop under sei; word 149 from idle (regsay; float via ov62 +42). Tested: KEGS NTSC (song rows advance by the heartbeat), forced PAL (message, no song), xemu PAL (IRQ counter runs), forced NTSC (message).
Next: the Sound Composer REAL AI (memory sound-composer-ai) - ask which local model first; then native sound formats (IIgs .snd, MEGA65) in the sound editor.

## b1149 (2026-12-31) - committed + installed
Sound Composer REAL AI: AI/LocalBrain.cs (AiCard: card memory from the registry, tiers Disabled<4GB/Low/Good/Full, red Notice, models Qwen2.5 3B/7B/14B Q4_K_M + whisper base.en, folder remembered or roomiest drive -> I:\SandcastleAI\sound here; LocalBrain = LLamaSharp 1.1.2 netstandard build with the Vulkan llama.dll preloaded (UseVulkan: ggml-base, avx2 ggml-cpu, ggml-vulkan, ggml, llama); LocalEars = Whisper.net Vulkan). Engine/ComposerAiSpec.cs (prompt: Melody, audio only, chip facts, recipes; <sound> JSON -> ComposerSong, refusals ignored, silent rejected). ComposerSong.ToSid. Editor/SoundAiPanel.cs in SoundComposerWindow and SidComposerWindow; AI Artist red notice. Editor.csproj trims linux/osx/arm runtimes. Tested with a console test (7B on the RTX 3050: loads 2-75 s, answers 7-18 s; dog bark/door/dungeon music real notes; refuses code).
Next: native sound import formats (IIgs .snd/rSound, MEGA65) in the sound editor (lower priority).

## b1150 (2026-12-31) - committed + installed
Composer: ComposerKind {Pitched, Noise, Percussion}, ComposerDrum, NoiseFilter; noise controls (Brightness, NoiseLengthMs, Filter, FilterCutoff, FilterEmphasis, NoiseModRate/Depth); ComposerSong.Hit; Resolved(platform) makes noise/drums concrete with chip recipes (DrumRecipe: SID vs sampled vs modern) - used by ComposerSynth.Render, ComposerExport.Mod/Mega65Seq/IigsSeq, ToSid (SID filter); ComposerSynth.NoiseShape/NoiseTable. Window: Kind/Drum combos, noise knobs, hits shown KCK/SNR/~~~. AI: prompt with kinds + hybrids, compact cells, Repair (commas, cut-off), drum names as hits, all-zero volumes fixed. Editor/MelodyAnimation.cs (wake/compose cartoons + progress) in SoundAiPanel. Tests: old songs Resolved==itself; hybrid renders on Windows/IIgs/MEGA65/SID; all exporters; AI 6/6.
Next: native sound import formats (IIgs .snd/rSound, MEGA65) - lower priority.

## b1151 (2026-12-31) - committed + installed
Done: IIgs carried book tested in KEGS (reads its own words); RetroText.Plain (bullets, fractions, quotes -> ASCII) in the IIgs/MEGA65 text packing - tested (cake recipe); HUD Panel "Show a member" / "Open a carried bag" on IIgs (gcmore XtPanelMore) and MEGA65 (ov29 panelmore, ov8 +45 bagclose / +48 bagopen) + MEGA65 "Close the open bag" fixed - builds, not played; floating text font + size on IIgs (gcmore FfParse/FfOn/FfOff, section "floatfont") and MEGA65 (ov62 ffload/ffch/ffcw, M_FLOATFONT 74) from the editor's FloatFont() (Windows font or sprite font at the size) - builds, not seen (floats too brief for the test); words CantHold/AQuest already matched. Housekeeping list written as the last page of issues.odt.
Not verified: MEGA65 fear / move aside / unease / chairs / kite in play (test staging could not place things on that copy's map).
Harness: needs System.Text.Json 11.0.1 + NAudio packages now (LLamaSharp brought STJ 11 into the editor).
Next: project lock (two editors on one .msrp - memory project-lock), then the Character Kit after the user's testing.

## b1152 (2026-12-31) - committed + installed
Security Officer (Editor/SecurityOfficer.cs, hooks in LoadProjectFromPath / ResetToNoProject / SaveProject); ProjectUpgrader.CopyShared (Object Editor solid/portable/weight/price to downgraded containers/books); IIgs AddContents takes books. Next: Character Kit (after the user tests).
