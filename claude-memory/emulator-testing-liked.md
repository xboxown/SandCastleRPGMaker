---
name: emulator-testing-liked
description: "The user enjoys Claude running the emulators/players itself to test the engine (headless KEGS, VICE, the Linux C player) - keep doing it"
metadata:
  node_type: memory
  type: feedback
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-09T06:00:04.206Z
---

2026-12-09 the user: "I do enjoy you running the emulator to test the engine :D keep it up".

**Why:** real runs (headless KEGS on the user's own game, VICE with true drive emulation, the C player under WSL) find real bugs
(the IIgs crosshair index, held keys) and show proof in screenshots.
**How to apply:** for every engine change, run it: IIgs - iigsreal harness + tools/kegs_headless (use2/taps/release scripts);
C64 - c64t/fight.py, keyspeek.py; C player - iigsreal export modes + _sandcastle_test_temp/cshot.sh. Report what was seen.
Related: [[apple-iigs-modes]], [[c64-player]], [[player-still-to-do]].
