---
name: apple-iigs-modes
description: "Ultima 6 Apple IIgs mode STARTED b618 (user pulled it forward 2026-11-18); U5 Apple IIgs later. Own 65816 player (Player/iigs, our asm816.py + sim816.py), GS/OS + accelerator required, editor enforces limits, KEGS test via Game > Apple IIgs Emulator"
metadata:
  node_type: memory
  type: project
  originSessionId: e02e316e-a1c8-42c0-a7f7-69326088b5ec
  modified: 2026-11-18T20:50:29.073Z
---

The user, 2026-11-17: two NEW project modes, "Ultima 5 Apple IIgs" and "Ultima 6 Apple IIgs", same editor with the IIgs's
limits enforced (sprites, colours, sizes, map size, HUD sprite sizes...); own very low-level player; GS/OS REQUIRED;
accelerator REQUIRED (alert inside GS/OS if none); tested in KEGS.

2026-11-18 the user pulled Ultima 6 Apple IIgs mode forward ("while I am busy... do the Ultima 6 apple //gs mode... GO"), with:
- Settings: the emulator's path, the GS/OS boot .hdv/.2mg; the game's test.2mg mounted as the SECOND hard disk; KEGS boots,
  the user double-clicks the game's partition and the program.
- The editor is LOCKED (modal) while the emulator runs, until it is closed.
- The editor checks the emulator supports an accelerator; if not, an error asking for a different emulator.
- No video at all (Video Library / Play Video removed). Audio: ONLY SND (22 kHz or lower, mono). The Sound Mixer is REPLACED
  by Convert Audio in this mode only: pick files, Convert, they fill the Sound Editor as snd1, snd2...; rename there; the
  editor plays them.
- Mimic the Windows Ultima 6 engine within the IIgs's limits and environment.

State (b618): editor side done (MainWindow.AppleIIgs.cs, ConvertAudioWindow.cs, Engine/AppleIIgs.cs: limits, ProDOS/.2mg
writer, SHR palette/packing, GAME.DAT format). Player v1 (Player/iigs/main.s): GS/OS start, StartUpTools, speed-loop
accelerator check (count per VBL frame, 560 = needed; stock ~370) -> AlertWindow, GAME.DAT, palette, 10x10 view, Avatar
walks, Q quits. asm816.py is OUR assembler (building downloaded Merlin32 was denied by the classifier - don't retry).
sim816.py runs the player headless (stubbed toolbox/GS/OS) and writes a PNG - use it before every push. KEGS 1.38 is in
H:\_sandcastle_test_temp\kegs (not run by me: no ROM/GS/OS here). USER TESTED b619 IN KEGS 2026-11-18: BOTH PASSED (walks with the accelerator on; the alert with it off). User's KEGS: E:\Emulators\kegs.1.38\kegswin.exe, GS/OS disk System.po, ROM ../Clemens IIGS/APPLE2GS.ROM2 (ROM 03), settings in %APPDATA%/SandcastleRpgMaker/appleiigs-emulator.json.
Done: b620 objects + characters (GAME.DAT v2), b621 HUD composed by the editor (GAME.DAT v3: background, Game View place/size, labels, prompt), b622 talk (talk.s + Engine/AppleIIgsTalk.cs bytecode; GAME.DAT v4), b623 verbs L/G/U/T with U6 cursor (verbs.s; GAME.DAT v5, doors), b624 inventory grid + Drop (inventory.s; GAME.DAT v6), b625 panel views * (GAME.DAT v7), b626 build as ProDOS HD / HFS HD (Engine/HfsVolume.cs, checked by Player/iigs/hfscheck.py) / named 800K floppies + Disk Swap screen in HUD Editor (user's idea 2026-11-18), b627 sound (Sound Tool Set FFStartSound) + disk swapping (sound.s, DISKS.DAT, GAME.DAT v8), b628 Move (M) + containers (Use spills, bag opens in grid, Tab map<->grid; GAME.DAT v9; disk swap words {0}=number {$}=name per user 2026-11-18), b629 more maps (maps.s; MAP.n files loaded on demand + kept, objects all in GAME.DAT with map in flags top 4 bits, By Enter map events run as talk code, op 7 Change Map; GAME.DAT v10), b630 save/load (save.s, SAVE.DAT, Ctrl+S/R, quit question; v11). User 2026-11-18: do items 1-14 (save, combat, schedules, stats, party, event triggers, more commands, keys/lockpicks, wearing, magic, books/shops, time/light/animated tiles/floors, title screen, mouse) then report. User loved the b621 demo ('like apple //gs was designed for ultima 6').
Items 1-14 DONE b630-b643 (2026-11-18): save/load, combat, schedules, stats/levels/rest, party, event triggers, more commands (cmds.s), keys/lockpicks, wearing, magic, books/money/shops, night/light/anim tiles/roofs/upper floors (floors untested with a real project), title menu, mouse. GAME.DAT v24. Files: Player/iigs/*.s (save, combat, schedule, stats, party, events, cmds, keys, wear, magic, read, look, title, mouse). sim816: @x,y; clicks, SIM_STEPS, SIM_TICK, file writes. Release helper: H:/_sandcastle_test_temp/release.py spec.json. Nothing after b621 tested in real KEGS yet.
b644 flicker fix (view drawn in $01/2000, shadow off, MVN blit; InitCursor). b645 per-member inventories (owner.s). USER 2026-11-18: IIgs must match ALL Windows U6 features. DONE b646 ailments+hunger, b647 line of sight, b648 ranged/missiles/ammo, b649 all spell effects, b650 formulas+loops+AdvancedIf, b651 char/object own events+use item on+ShowBark, b652 haggling, b653 music (gens 4-7 looping), b654 weather (gen 8 rain, palette flash/overcast, dark Caves). b655 houses+vehicles+Colour Preview (user request 2026-11-19: 24-bit art, preview + Check colour notes, IIgs mode only), b656 two segments (asm816: code seg + data seg own bank, jump tables stay in code; MyBank = data bank) + Rest as Windows. b657 U6 leveling (levels.s: RiseBy/earned, Meditate/RiseLevel/RunLevelEvent, level events via queue QA/QB/QC, SAYF/RISE/PICK ops, Scene Text/Choice in text area). TODO: text vars/formulas + number lists, crafting/work activities, wand charges, HUD compass/sun-moon/date/combat-mode check; THEN weather, vehicles/ships, crafting/work schedules, rest food/guards. Then only testing.

b759 (2026-12-01) FIRST REAL-KEGS RUN SINCE b621 - user's F5 froze with wrong colours. I now run KEGS myself: tools/kegs_headless
(KEGS 1.38 core + our hdriver.c in WSL ~/kegshl, real ROM 03 + the user's System.po COPY + the F5 test.2mg COPY; scripted
mouse/keys, screen dumps -> shot2png.py, regs, PC log, watch/watchcode on memory; README.txt there). Cause found: tool $2828
used as PtrToHand (really $2802) - sim816's stub had the same wrong number, so the sim never saw it; on real hardware an
unknown tool leaves its params on the stack. LESSON: a sim stub must be checked against the real toolbox number, and every
IIgs change gets a headless-KEGS run (launch.txt) as well as sim816. Also: real QuickDraw draws text over a box of BackColor
unless SetTextMode(4 modeForeCopy) - set at start (b759). sim816 now: SIM_SHIFT/SIM_AT (load elsewhere), SIM_DIRTY (junk in
new handles). With the F5 disk the program loads at banks $0B/$0C/$0D, DP/stack $0800-$17FF.
b760-b762 (2026-12-01): item 51 game conditions (hist.s, op 36, EXT 52), b761 walking looks (walk.s, GAME.DAT 72, Avatar drawn as a sprite always), b762 items 53 + 55 (window.s kinds 14/15) + speed (MapTile row table RowOf, Mul16 early exit, sight x40 shifts; TimeGoesOn keeps animations/music going while keys are held). DATA SEGMENT 64.7 KB of 64 - NEARLY FULL: new tables must go in handles (as hist.s). sim816: SIM_PROF=1 (m.prof per address), SIM_SHIFT/SIM_AT/SIM_DIRTY; sim ticks run ~16x fast vs instructions (animation redraws look too frequent in sim). Profiling the user's game: _sandcastle_test_temp/prof_step.py (one key), headless KEGS logon/logsave + gamepcs mapping. Next IIgs list: 56 (U6 wall kit only, remove Wall Designer for U6), 58, 59, 60, 61, 64 (vehicles), 64 KEGS, 65-69.

**Why:** the user's wish; U6 never shipped on the IIgs.
**How to apply:** ORDER now: ports (Mac/Ubuntu/PS2 left) and this IIgs mode in between as the user asks; then Underworld 3D,
Ultima 5, Ultima 5 Apple IIgs mode. See [[plan-from-nov-10]], [[platform-ports]], [[u6-mode-requirements]].

The user owns a REAL Apple IIgs (2026-11-18) but no accelerator yet (will buy one later): testing is in KEGS for now. On the real IIgs the game can only show the accelerator alert until then.

b752 lesson (asm816 .code2): a `.dw` jump table in the first code segment holds only 16-bit addresses in its own bank - an entry naming a routine in `.code2` jumps into the wrong code (OpJump had OpHaggle/OpPayV/OpMusic/OpVolume/OpResume/OpWeather/OpVeh, ExJump had ExVBusy - broken since those files moved to .code2). Fix: a one-line wrapper in the table's segment (`OpMusicF: jmp OpMusic` - asm816 turns a cross-segment jmp into jsl stub + rts). After moving a file to .code2, scan every .dw table (a script over main.lst R/S labels does it). Also: WordTab is 160 words since b752 (was 128: the Avatar's name is the last word).

b832 (2026-12-09): body slots are grid cursor stops (wear.s ShowWorn lists empty ones: InvList 0/0 marker + InvSlot; bag open too);
Move second pick on a slot -> wear.s ReadyIn (own slot or a hand 10/11); missile.s TakeAmmo also searches inside party bags
(InPartyBag). Tested in headless KEGS with sling1-15 scripts (tools/kegs_headless) + iigsreal mode gs-slime (test target);
the bag-ammo shot not seen (slime rushes in). Cursor order: bag/pack items, then slots in HUD order (head, neck, body, RH...).

b841 (2026-12-10): FIRST CODE SEGMENT NEARLY FULL - 63842 of 65536 bytes. New IIgs code goes in the second code segment (.code2)
(remember the b752 lesson: a .dw jump table naming a .code2 routine needs a one-line wrapper in its own segment).
Speed tools: tools/kegs_headless/pcsample.py (driver "regs N" = one PC sample a frame -> routines), pace_mtn.sh DISK KEY (steps a
second on a fresh editor disk). b841 found: path.s searched the whole 64x64 window every turn for a monster blocked by mountains
(1.2 steps/s at 20,60) - now 600 squares max, a "no way" mark skips 8 tries, OccAt uses RowOf; ShowWorn one pass (WornScan).
