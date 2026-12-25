# RESUME HERE (power cut, lost connection, crash)

This note is updated and pushed with every build. After any interruption, read it first and carry on from **"Where I stopped"**.
The detailed history of every build is in `Player/mega65/PORT.md` (one entry per build, newest at the bottom).

## Where I stopped

- **Last build committed and pushed:** b1037, stacks join / split, Drop's and Move's "How many?" (overlay 54); b1038 pets' Sniff And Lead (overlay 19); b1039 the open bag (overlay 8); b1040 walking up first; b1041 the music (overlay 55); b1042 the weather's extras (overlay 25); b1043 a sixth overlay room (56-63, OVLS6 $82D0000) + work schedules (overlay 41);
  b1044 the mouse (overlay 56). STEP 4 DONE. b1045: saves keep the whole core + a 768 KB image; line of sight without flicker;
  the mouse ignores floating lines. b1046 first EXT fixes (23 party count, 31 bodies, 9 sound, 53 riding, carry limit).
  b1047 THE EXT CHECK DONE (17 heal / resurrect, 2 sound, 35 After Cast, RISE every member, conditions combat / map name).
  ALL STEPS OF THIS LOOP DONE. Overlay 8 FULL; overlays 57-63 free; the core full to $9FFF. (The MEGA65 resumes later - the user.)
- **b1048 C64 Ultima 5 SUMMON done** (the user: "appear in combat only and leave after combat" - the Apple II game): Windows - Ultima 5
  Summon only on a combat map (built fresh each fight, so gone after); C64 - magic8.s ($DD part): the creature (its record at the
  spell page's end, 246-253 - pages are 254 bytes, one sector; magic1 keeps MR across the page load) joins the party beside the
  Avatar, fights with it (partyfight), and leaves with the fight (main.s backout: nparty back to sumbase - kept after the party
  block). The builder puts summonable creatures' looks first. Proven in VICE. NEXT in the queue: Task E (the sound composer).
- **b1063:** THE CANNON WORKS (tool events run by the core's loop, not from inside the cursor's pick). STILL: bag cursor test,
  cannonballs on the map not used up.
- **b1062:** waitkey keeps Z/X/Y. CANNON: see PORT.md b1062 (a talk-run ends at $AF after the load - find which code and caller).
- **b1061:** idle pose animates in the Character Sprite. Mirror = the user's kit event on the mirror's own square (tell them).
  STILL: cannon (PORT.md b1058/1059), bag cursor test, cannonballs on the map not used up.
- **b1060:** stack numbers pulse live (grid redrawn every 16 frames), left+up held fix ($D60F), histrec moved to overlay 57.
  NEXT: cannon, bag cursor test, idle pose (editor), mirror Change Pose, slime split, cannonballs on the map.
- **b1059:** bag closes from the Character Sprite (untested), queue de-dup. NEXT (in order): cannon (PORT.md b1058/b1059), test
  the bag cursor, qty digits pulsing live (redraw the grid every 16 frames?), idle pose (editor: Idle pose sprite + frames to
  INFO), left+up (use $D60F; free core bytes first), mirror Change Pose, slime split, cannonballs on the map not used up.
- **b1058:** queue count guard. CANNON STILL OPEN (see PORT.md b1058: load event queued twice + END fall-through into the Always
  page). Also from the user: cannonballs lying on the map used on the cannon are not used up (refill forever). Remaining issues.odt
  16:22 items: bag close at the Character Sprite (not a grid cell), qty digits pulsing live, idle pose animating, left+up held ->
  extra down steps (+check IIgs/Windows), mirror Change Pose, slime split. Builds 1056-1058 not installed yet (editor was open).
- **b1057:** new game after death no longer crashes (core restored from the attic; the loading border on restart is wanted).
- **b1056:** animated tile table stride bug (shore over grass, water rocking) fixed. STILL from issues.odt 16:22: crash on New
  Game after death, cannon still empty after loading?, bag close at the Character Sprite (not a grid cell), qty digits pulsing
  live, idle pose animating, left+up held -> extra down steps, mirror Change Pose, slime split.
- **b1055:** step-by-step walking with a beat (twice in combat) on Windows, IIgs, MEGA65. Windows readies from a bag (tested). The
  user to try the walking feel.
- **b1054:** cannon loads (tool-used-on fallback, MEGA65 + IIgs), grid redraw after Take/Give, open bag in the grid, Character
  Sprite, ammo slot rules + counts on slots. Tile 100 near the boat is a real red tile in the user's map. ASKED the user: steps
  for "ready from container says readies" (Windows/IIgs) and what "step by step instead of zooming" means on Windows/IIgs.
- **b1053:** queued events run as a command ends - the mirror's broken mirror appears in place. HARNESS NOTE: after building
  iigsreal, copy Editor/bin/Debug/net8.0-windows/*.dll into run/ again (the build puts an old editor there). NEXT: ready from an
  open container (Windows + IIgs), cannon load refresh, backpack icon, Avatar sprite in inventory, rock hand + count, Windows/IIgs
  step walking, red tile 100.
- **b1052:** mirror kit breaks (kit hit points/events under "name " too). NEXT: the kit's broken mirror not created; ready from
  an open container on Windows + IIgs (user chose: allowed everywhere); then the rest of the b1051 list.
- **b1051:** tile corruption fixed (ov48 8-bit wrap), blood, slime bodies, boat deed words, key queue, cursor frames. STILL from
  issues.odt 2026-12-24: cannon load refresh, backpack icon/close, Avatar sprite in inventory, rock hand + count, mirror reflection
  / attack, cannon-turned-mirror, Windows+IIgs step-by-step walking, "insertion point" check, red tile 100.
- **b1050:** true line of sight on all platforms, red squares fixed, held arrows paced, steady text cursor, Scenario Developer
  disks (IIgs/C64/MEGA65). STILL: the user to try held arrows (lock not reproduced after the fix); the cannon freeze.
- **b1049 issues.odt 2026-12-24 (MEGA65):** no flicker (hidden view + present), crosshairs cursors, the text's blinking cursor
  (bottom right), F5 = MEGA65 emulator. STILL: the Scenario Developer for the IIgs / C64 / MEGA65 (a hidden copy of the disk built
  with the scenario's settings, named as the original; the original untouched); the cannon freeze (not reproduced - user's steps). Overlays 57-63 free; the core is full to $9FFF again (buf $9F00). RULES: never [ATKP],z / [DEFP],z; cellat changes T7; part changes T3-T6.
- **AFTER the whole list below (the user, 2026-12-23):** check EVERY EXT sub-command in the IIgs's ext.s against the MEGA65 player and
  make them match the Apple IIgs / Windows 100%.
- **THE USER'S ORDER (issues.odt page 3, 2026-12-23: "add it" to every item, "The order is fine"):**
  1. Combat: ranged weapons (done b1018), knocked out (b1019), damage types / getting back up (b1020), body poses for the knocked out, Dexterity turns (b1022),
     worn magic (b1021), party members' own belongings (b1023).
  2. The world: ground traps, floor tiles with events, fires (floor.s), spawn points (eggs.s), OBJECT KITS (kit.s), the rest of the
     spells (spells2.s).
  3. Looks: animated sprites and tiles (sprite.s, look.s), walking looks (walk.s), doors (door.s), chairs (sit.s), weapons in hand
     and the hit spark (inhand.s, fight2.s), the live clock (hud.s).
  4. The rest: stacks split / join, pets' Sniff And Lead, spells on a square, the open bag, combat music / fades / ambient sounds,
     lightning / clouds / rain sound, walking up to a bed or thing, cold / hot zones (temp.s), splitting monsters (join.s), work
     schedules (work.s), line of sight (sight.s, linetest.s), the mouse (mouse.s).
- **Test harness note:** copy Editor/bin/Debug/net8.0-windows/SandcastleRpgMaker.*.dll into iigsreal/run/ after editor changes (else the disk silently isn't made).
- **User rule (2026-12-23):** the editor is closed while this loop runs: install every build into H:\Sand Castle RPG Maker right after committing it.
- **Running:** the user's /loop (2026-12-23): "finish the still-on-the-list details, complete M65 events C, complete M65 events B, and complete M65 events D; then stop and update me, and if there is any question at that point ask it there".
- **Installed for the user:** the latest build (the user closed the editor for this loop; install each build after committing it, keeping the 9 files in `Logos`).
- **Next steps, in order:**
  1. The finer parts still to do: stacks part 2 (split on drop / move, join, most a stack holds, slot rules - qty.s),
     pets part 2 (Sniff And Lead's leading with the Sniffing look), spells' square targets, the open bag, combat music / music fades / the map's ambient sounds, weather's lightning /
     clouds / overcast / rain sound, walking up to a bed or thing.
     Found missing on the way: RANGED WEAPONS (missile.s - shots, ammo) are not on the MEGA65 at all - tell the user.
  2. Then check M65 events B (map events, triggers, queue), C (ops 6-48 + formulas), D (EXT sub-commands) for anything still
     stubbed ("with their port" / always false), finish them, stop the loop and report to the user with any questions.
  3. Final step before the final build: random border colours while loading, error codes as border colours (Amiga Kickstart style).
- **Queued after the MEGA65 work:** C64 Ultima 5 Summon; then Task E, the per-platform sound composer with AI (see `claude-memory/` or the memory note sound-composer-task-e).
- **Overlay slots:** 0-42 used (42 = making a character). Room for 43-47 in the fourth block (OVLS4 $82F0000 - b1008); 48 is the most.
- **Testing saves:** `xemurun.ps1 -Disk9 <a blank 819200-byte file>`; save and load in ONE run (each game disk build has a new key); a save takes ~8 minutes in xemu - run the emulator in the background and close it yourself after its time.

## How to build and test (MEGA65)

- Build the player: `bash Player/build_mega65.sh` (from `H:\SandcastleRpgMaker`). Build the editor: `dotnet build Editor/Editor.csproj -c Debug`.
- Record a build: `python H:\_sandcastle_test_temp\rec.py N "<long description>" "<short>"`, add an entry to `Player/mega65/PORT.md`, commit ("bNNN - ..." ending with the Co-Authored-By line) and push.
- Test harness: `H:\_sandcastle_test_temp\iigsreal` (`dotnet build iigsreal.csproj`; copy `SandcastleRpgMaker.*.dll` and `Editor/Runtimes/Mega65/*` into `run/`).
  - `SANDCASTLE_M65_KEYS=... M65TEST=1 ./run/iigsreal.exe "H:/_sandcastle_test_temp/u6gs_mirror2/Ultima6Demo(Apple2gs).msrp" x c64` writes `m65demo.d81`.
  - Test keys: PETSCII codes; `32` is a pause only; `SP` is a real Space; 13 Return, 17 down, 145 up, 29 right, 157 left.
  - **Since b998 the game starts at the title**: a test's first key is usually `13` (Create New Character); the demo's opening event then needs two keys (`SP,SP`).
  - Run in xemu: `& "C:\Users\Fahed Al Daye\.claude\jobs\914d2f5c\tmp\xemurun.ps1" -Disk ... -Secs N -Shot png -Mem bin`; symbols in `Player/mega65/u6.sym`.
- Rules: never marry the MEGA65 player to its ROM (KERNAL jump table and documented registers only); work on copies of the user's projects; data passed between overlays lives in the core; `part` overwrites T3, T4, T5.
