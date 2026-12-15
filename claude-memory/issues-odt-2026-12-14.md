---
name: issues-odt-2026-12-14
description: "issues.odt #9 (saved 2026-12-14, issues.odt REPLACED again): 14 items, U6 Windows + Apple IIgs only (U7/U8 untouched) except the global Draw tools fix; progress per item"
metadata:
  type: project
---

Read 2026-12-15 after a crash (user: "read issue.odt and do that first", then resume). Pictures extracted from media/image1-9.png.
Every item is ULTIMA 6 ONLY (Windows + Apple IIgs; the C player follows per the parity rule) - "PLEASE DO NOT TOUCH U7 AND U8" -
except item 3 (Draw menu, editor-global U5-U8).

1. Book (Use a note): text races by - stop after each text-area screenful like Show Text; use the HUD text-area cursor
   instead of "<more>"; the cursor animation: show one frame, pause until a key, next frame (Say Text too).
2. D (Drop): the item flies to the spot (like a missile) instead of appearing there.
3. Draw menu (ALL modes): Line / Rectangle / Circle draw nothing on release; right button with Single Tile erases one click at a
   time (should drag-erase like the pencil); right button with Line/Rect/Circle erases in that shape.
4. Bed object type (U6): remove the slider (Edit > Settings > Slider) and the cover; U6 sleep = optional "sleeping in it" bed
   sprite swap (check Nuvie/SE/MD).
5. IIgs: commands left out (picture 3: the "not on the Apple IIgs" note - Area commands, Create Object a thing not on IIgs) ->
   make every Windows event command work on the IIgs (disk space allowed); audit all commands.
6. Containers (U6): optional Locked sprite + Magically locked sprite + Open sprite (chest/crate open look when opened; a backpack
   leaves it empty); active only when filled. Windows + IIgs. Confirm Martian Dreams does this.
7. Sextant: disappears when used and shows no coordinates (Windows + IIgs). Picture 9: Map type has "Mark where the party is /
   only with a sextant". Sextant itself must show coords (U6: "You're at N° E°" style, Nuvie).
8. Table (obstacle, Solid ticked, size 32x32) is walked through - Windows + IIgs.
9. U6 automatic stacking (Google AI notes as a guide, check Nuvie/SE/MD): in the Map Editor click an object onto a table -> stacks
   on it automatically, free placement on the table; editor refuses ("cannot stack on it") when the thing under isn't stackable-on.
10. Caltrops (Object type Trap): fine on the floor, in the hand/inventory it looks like a wall; dropped it is fine again.
    Check U6 Windows + IIgs (and look at U7/U8 but don't change).
11. Death by anything (trap) skipped the body pose: straight to "Andrew killed! Press a key". Any death shows the body (U6 now).
12. Weight (U6): paperdoll shows E (equipped, max = STR) and I (inventory, max = STR x 2) in stones; block readying past E.
13. Map object (U6): pick a behaviour - Peer (static overhead minimap, 1 tile = 1-2 px, no actors, sees through walls, any key
    exits) or Wizard Eye (movable eye, passes walls, 20-tile range, ~20-30 moves, full live view). Add the spells too.
14. Event commands (U5-U8 general) to build Peer/Wizard Eye yourself + CommandList.docx tutorial.

Also: before the crash, uncommitted b845 work: "This object" (Thing = "Self") in MapThingField + "At this object's square"
(AtSelf) on Create Object, runtime in U6/U7(GameTestWindow)/U8 ScriptWorld+Actions. Ship it with the first build.

Progress: (update here as items finish)
- 1 DONE (uncommitted, b845): Windows U6Things/U6Levels/U6Hud (AnyKey + _pageWait corner cursor), IIgs CompileText = one SAY + read.s stz SayNoPg + sprite.s CaretTick plays in modes 10/19 (KEGS-tested: tools/kegs_headless/book1.txt), C u6.c pageWait/ANY_KEY. Harness gotcha: copy new SANDCASTLE into H:/_sandcastle_test_temp/iigsreal/run/Runtimes/AppleIIgs; Pillow gone -> scratchpad shot2png_nopil.py
- 2 DONE (uncommitted): Windows U6Verbs FlyDrop (CompositionTarget, _dropFlying blocks keys/picks), IIgs missile.s DropFly (jsr from inventory.s DropHere; KEGS drop1.txt seen mid-air), C u6.c drop_fly via combat_launch + dropFlying.
- 3 DONE (uncommitted): MainWindow.xaml.cs - shapes never stamped because PaletteTabs.SelectedIndex==0 (Maps tab inserted first); right-drag erase (_isFreehandErasing), right-button shapes erase on MouseRightButtonUp (_shapeErasing), mouse captured during shapes. Not run-tested (needs real mouse).
- 4 DONE (uncommitted): FurnitureFacing.SleptInSprite; Object Editor U6: picker per facing, no cover, no slider (AsksSleepHours = U6 Rest); U6 engine _bedsSleptIn + SleeperVisual hidden, AskHowLongToSleep bed -> U6Rest; IIgs bed record +9 pairs, bed.s SleptInBed/BedAwake (from main.s DrawCharacters/DrawObjects), Use bed -> StartRest; C world.c slept[8]/sleptIn/asleep_in_bed_look, mechanisms.c ask_sleep -> u6_rest_verb. IIgs slept-in look NOT run-tested (no bed in user's project).
- 5 PART 1 (b845): the Check note was FALSE - AppleIIgsProblems compiled without Env (Item null). Now AppleIIgsTalk.BeginCollect/EndCollect around MakeAppleIIgsPack; user's game: nothing left out. Also Self ($FFFD name -> ext.s ThingOfSelf) + AtSelf (CreateObject X $FFFF) on IIgs; C events.c execRun/thing_self/AtSelf.
- 5 PART 2 TODO: U6 commands the IIgs compiler drops entirely: ChangeTile, SelectItem, ControlSelfSwitch, U6AskDirection, U6RunEventHere, U6DoVerb, U6ShowMapView, U6SetWind, U6FireMissile (audit: scratchpad audit_cmds.py vs NotInUltima6). IIgs code seg 1 = 64090/65536: new code in .code2.
- b845 checkpoint = items 1-4 + Check fix + Self/AtSelf. Harness: iigsreal.exe <proj> x.2mg check prints AppleIIgsProblems.
- 6 DONE (uncommitted, b846): ContainerData MagicLocked/Open sprites + IsMagicallyLocked; Placed IsMagicLockedRuntime/IsOpenRuntime, Inventory IsMagicLockedRuntime; Container Editor U6 pickers (ContainerEditorWindow.U6.cs BuildU6Looks); U6 Locks.cs ContainerSprite by state, CarriedLookNow in HUD, U6Search open toggle, magic lock spell/key/pick; IIgs GAME.DAT v80 BoxLooks + bed.s BoxLook/BoxOpenToggle (8+2048 = magic); C items magicLocked/open, world_item_look bits 1/2/4. IIgs/C not run-tested.
- 7 DONE (uncommitted): IIgs verbs.s carried Use routed specials ($Dxxx) to WearUse -> 'readies' + vanished; now -> InvSpecial (KEGS sext1.txt: '20 North, 15 West.'). Windows/C sextant+clock used floating text (U7) -> U6 text area + new U6 words SkyHidden/North/South/West/East/NoShadow. Harness gotcha: rebuild iigsreal (dotnet build) after editor builds or GAME.DAT version mismatch; scratchpad encrypt.ps1 re-encrypts edited project copies.
- 8 DONE (uncommitted, b846): IIgs MakeOcc marked only the anchor square -> GAME.DAT v80 Footprints (name, dx0..dx1, dy0..dy1 as Windows FootprintAt) + bed.s OccMark (KEGS table1.txt: blocked); Windows U6 Physics + C world.c: a Table is never climbed onto (step-up rule).
- 10 DONE (b846, IIgs): trap records keep facing in the icon word -> v80 TrapIcons + bed.s TrapIcon in BoxLook; floor.s facing >3 = south. KEGS caltrop1.txt shows the spiky icon. Windows/C not changed (their carried look is the object's sprite).
- 11 DONE (uncommitted, b847): IIgs combat.s Dies: Avatar AvDown=1 + DrawView before Press a key (KEGS trapdeath.txt: kk15a body look); Windows Vitals.Die + C vitals.c: Body -> Unconscious -> Sleeping pose fallback.
- 12 DONE (b847 pushed): HudPieceKind.Weights (=17) + HudPiece.WeightsText; HUD Editor toolbox/props/preview; U6 Hud draw + Weight.cs CheckEquippedWeight (in TryEquipInSlot); IIgs weights.s (DrawWeights after OffEnd, WearWeightOk in wear.s .ready/ReadyIn), GAME.DAT v80 WeightsPiece (KEGS: 'E:0/12s I:3/24s' OK); C u6.c P_WEIGHTS + items_equipped_weight/strength/weighed + gumps_u6_ready check (syntax OK).
- NEXT (2026-12-15 stop, usage limit): bump BuildInfo to 847, BUILD-HISTORY b847 (items 11+12), buildall.sh + build_linux.sh, commit+push, fetch Mac player after CI. Then items 9 (U6 auto-stacking in Map Editor), 13/14 (Peer/Wizard Eye map + commands; Show Map View exists already), 5 part 2 (9 IIgs commands), then append answers to issues.odt.
- 9 DONE (uncommitted, b848): Map Editor U6 - MainWindow.Free.cs HoldsThingsUp/U6MayStackOn/NameOfPick: a picked thing clicked on a table goes on top (Objects + Free mode), Ctrl+click or a drop on a non-surface -> 'Cannot stack on it' message. Editor only.
- 13/14 DONE Windows + C (b848): MagicEffectKind Peer/WizardEye (U6 only in the editor list), MapSettings.UseAs (0 picture,1 Peer,2 Wizard Eye), Show Map View Area/Size (Peer), new command U6WizardEye (=254 in C commands.h); U6GameWindow.WizardEye.cs (camera hold = lit + all seen); C u6_peer/u6_wizard_eye, world_map_view_area. IIgs NOT yet (IIgsEffect excludes them). Tutorial in CommandList-b848.docx (CommandList.docx was open in Word) - swap it in when Word is closed.
- 13/14 IIgs DONE (b849): eye.s (XtMapView EXT 55 blocking till key, PeerNow, XtEye EXT 56 / EyeNow Mode 20 EyeKey via CamOn 1), spells2.s EffJump 44/45, travel.s UseMap SpRec+16 UseAs. KEGS peer1/eye1 OK. NEXT: IIgs 8 remaining commands (ChangeTile, SelectItem, ControlSelfSwitch, AskDirection, RunEventHere, DoVerb, SetWind, FireMissile), then answers into issues.odt, swap CommandList-b848.docx in.
- 5 PART 2 (b850): IIgs cmds2.s AskDir/Verb(PendKey in MainLoop)/Wind(WindSet in hud.s Wind)/Fire; ControlSelfSwitch + self() via ScriptExpression.IIgsSelfScope hidden vars; Show Text {vars} via SayWords. LEFT: SelectItem, RunEventHere, ChangeTile (IIgs). Harness gotcha: 'dotnet build Editor' to bin/Debug (not scratch) before rebuilding iigsreal.
- 5 DONE (b851): IIgs RunHere/Select/Tile; audit: no U6-offered command left out. ALL 14 ITEMS DONE. Remaining: write answers into issues.odt; swap CommandList-b848.docx in when Word is closed; install the editor when the user closes it.
- Answers written: issues-with-answers-2026-12-15.odt (= issues.odt + answers; issues.odt was open in Word) and issues-answers-2026-12-15.txt. When Word is closed: replace issues.odt with it, and CommandList.docx with CommandList-b848.docx.
