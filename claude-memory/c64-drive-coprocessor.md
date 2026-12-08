---
name: c64-drive-coprocessor
description: "User 2026-12-08 - the 1581 is the C64's second computer: schedules, lighting and any small game part it can hold run in the drive (~50% of the game)"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-08T19:11:00.744Z
---

The user (2026-12-08): "I want the 1581 to be the second computer that runs 50% of the game". The drive may be busy reading/writing
the whole game; heat/wear is fine by them. Move schedules, lighting, and any other small part that fits (monster AI moves,
random numbers, event data reads, timers) into the resident drive code.

**Why:** frees the C64 CPU and RAM (player code was at $2F5A of $3800 by b813).
**How to apply:** order agreed: issues.odt first, then the rest of the C64 list, with drive work as the C64 mode's last big step.
Write schedule/lighting routines once so they also run on the C64 side for the Mega65 (its floppy has no CPU). Limits: ~3-4 KB
free drive RAM, drive must answer load requests between work steps, its state must come back for Save Game, needs a real
1581 / true drive emulation (already required by [[c64-player]]).
