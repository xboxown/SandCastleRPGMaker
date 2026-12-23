# RESUME HERE (power cut, lost connection, crash)

This note is updated and pushed with every build. After any interruption, read it first and carry on from **"Where I stopped"**.
The detailed history of every build is in `Player/mega65/PORT.md` (one entry per build, newest at the bottom).

## Where I stopped

- **Last build committed and pushed:** b1009, liquids (overlay 40, the fourth room). See the bottom of `Player/mega65/PORT.md`.
- **Test harness note:** copy Editor/bin/Debug/net8.0-windows/SandcastleRpgMaker.*.dll into iigsreal/run/ after editor changes (else the disk silently isn't made).
- **User rule (2026-12-23):** the editor is closed while this loop runs: install every build into H:\Sand Castle RPG Maker right after committing it.
- **Running:** the user's /loop (2026-12-23): "finish the still-on-the-list details, complete M65 events C, complete M65 events B, and complete M65 events D; then stop and update me, and if there is any question at that point ask it there".
- **Installed for the user:** b990, in `H:\Sand Castle RPG Maker`. Install a newer build only when the user says the editor is closed (keep the 9 files in its `Logos` folder).
- **Running order (the user's /loop):** "keep going until you finish 1,2,3 and 4....and keep going until you finish the event engine 100% then you can stop and update me with changes and wait for my response and if you have questions you can ask it then."
  - 1 = the MEGA65 event engine, 2 = all maps and floors, 3 = the disk-swap split screen, 4 = verbs, people and schedules, combat, magic.
- **STATUS:** the user answered (2026-12-23): saves as built in b1001; then CARRY ON with the finer parts still marked "with their port" in the overlays (asking questions when needed). Not a /loop now: keep going and report.
- **Next steps, in order:**
  1. The finer parts: (paths round things: done b1004 - a walked way still to be seen in a test), kegs/windows, stack counts (qty.s - food eaten from a stack loses the stack now),
     special things part 2 (plants, tools, stations, instruments - crafting.s; liquids - liquid.s), spells' square targets, weights, the open bag, combat music, music fades,
     the map's ambient sounds, weather extras, roofs / caves, walking up to a bed or thing, pets.
  2. Remaining systems: saving and loading (ASK THE USER first about the save design and size), the map's ambient sounds, combat music and fades, weather's lightning / clouds / overcast / rain sound, eggs, traps, kits, pets, Journey Onward (needs saves).
  3. Items 2-4 above, then report to the user and wait.
  4. Final step before the final build: random border colours while loading, error codes as border colours (Amiga Kickstart style).
- **Queued after the MEGA65 work:** C64 Ultima 5 Summon; then Task E, the per-platform sound composer with AI (see `claude-memory/` or the memory note sound-composer-task-e).
- **Overlay slots:** 0-40 used (40 = liquids). Room for 41-47 in the fourth block (OVLS4 $82F0000) in the third block (OVLS3 $8050000); past 39 needs a fourth.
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
