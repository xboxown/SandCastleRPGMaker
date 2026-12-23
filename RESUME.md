# RESUME HERE (power cut, lost connection, crash)

This note is updated and pushed with every build. After any interruption, read it first and carry on from **"Where I stopped"**.
The detailed history of every build is in `Player/mega65/PORT.md` (one entry per build, newest at the bottom).

## Where I stopped

- **Last build committed and pushed:** b1000, Peer's map view and Wizard Eye (overlay 33). Every EXT command now has a MEGA65 handler. See the bottom of `Player/mega65/PORT.md`.
- **Installed for the user:** b990, in `H:\Sand Castle RPG Maker`. Install a newer build only when the user says the editor is closed (keep the 9 files in its `Logos` folder).
- **Running order (the user's /loop):** "keep going until you finish 1,2,3 and 4....and keep going until you finish the event engine 100% then you can stop and update me with changes and wait for my response and if you have questions you can ask it then."
  - 1 = the MEGA65 event engine, 2 = all maps and floors, 3 = the disk-swap split screen, 4 = verbs, people and schedules, combat, magic.
- **STATUS (b1000): the /loop is STOPPED and I'm WAITING FOR THE USER'S ANSWER.** Every main op (0-48) and EXT command (0-65) has a MEGA65
  handler. Asked the user: (1) the save design (how many slots, where - the D81 / a second disk / the SD card, size); (2) whether to go on
  with the finer parts still marked "with their port" in the overlays (paths round things, kegs/windows, a variable's thing for lights,
  "last command succeeded", food effects, spells' square targets, Peer/Wizard Eye spells, weights, the open bag, combat music, fades,
  weather extras, roofs/caves). Do not carry on until the user answers.
- **Next steps, in order (after the user's answer):**
  1. Saving / loading as the user decides; then Journey Onward on the title.
  2. Remaining systems: saving and loading (ASK THE USER first about the save design and size), the map's ambient sounds, combat music and fades, weather's lightning / clouds / overcast / rain sound, eggs, traps, kits, pets, Journey Onward (needs saves).
  3. Items 2-4 above, then report to the user and wait.
  4. Final step before the final build: random border colours while loading, error codes as border colours (Amiga Kickstart style).
- **Queued after the MEGA65 work:** C64 Ultima 5 Summon; then Task E, the per-platform sound composer with AI (see `claude-memory/` or the memory note sound-composer-task-e).
- **Overlay slots:** 0-33 used (33 = Peer / Wizard Eye). Room for 34-39 in the third block (OVLS3 $8050000); past 39 needs a fourth.

## How to build and test (MEGA65)

- Build the player: `bash Player/build_mega65.sh` (from `H:\SandcastleRpgMaker`). Build the editor: `dotnet build Editor/Editor.csproj -c Debug`.
- Record a build: `python H:\_sandcastle_test_temp\rec.py N "<long description>" "<short>"`, add an entry to `Player/mega65/PORT.md`, commit ("bNNN - ..." ending with the Co-Authored-By line) and push.
- Test harness: `H:\_sandcastle_test_temp\iigsreal` (`dotnet build iigsreal.csproj`; copy `SandcastleRpgMaker.*.dll` and `Editor/Runtimes/Mega65/*` into `run/`).
  - `SANDCASTLE_M65_KEYS=... M65TEST=1 ./run/iigsreal.exe "H:/_sandcastle_test_temp/u6gs_mirror2/Ultima6Demo(Apple2gs).msrp" x c64` writes `m65demo.d81`.
  - Test keys: PETSCII codes; `32` is a pause only; `SP` is a real Space; 13 Return, 17 down, 145 up, 29 right, 157 left.
  - **Since b998 the game starts at the title**: a test's first key is usually `13` (Create New Character); the demo's opening event then needs two keys (`SP,SP`).
  - Run in xemu: `& "C:\Users\Fahed Al Daye\.claude\jobs\914d2f5c\tmp\xemurun.ps1" -Disk ... -Secs N -Shot png -Mem bin`; symbols in `Player/mega65/u6.sym`.
- Rules: never marry the MEGA65 player to its ROM (KERNAL jump table and documented registers only); work on copies of the user's projects; data passed between overlays lives in the core; `part` overwrites T3, T4, T5.
