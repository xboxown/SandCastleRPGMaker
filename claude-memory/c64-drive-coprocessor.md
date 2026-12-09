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

**b823 done (Player/c64/cop.s, in marry.s's drive code):** drive commands = a request starting $FF: 1 LOAD (the map's 512-byte drive chunk
read by the drive into $0A00-$0BFF - the 1581's BAM buffers, safe since the DOS never writes again), 2 TURN (hour, n, positions ->
a way per person: schedules as the IIgs schedule.s), 3 LIGHT (minute of day, view middle, Avatar -> level, then 121 squares 0-4
with Nuvie globes = 4 d^2 thresholds a level, exact; packer LightSteps = exact minutes from U6Lighting.AmbientLevel). Drive RAM
(service manual): buffers $0300-$09FF, BAM $0A00-$0BFF, track cache $0C00-$1FFF. Drive code $0500-$09F6 (full!), vars/work in
$0300-$03FF. C64: clock (hour/minute/mday, map minutes a turn), Ztats TIME, darkening = AND dither masks while drawing tiles,
people hidden in black squares. main.s code ends $37D1 (46 bytes left below $3800). boot.prg now reaches $129C - fine:
jmp via golo (low copy of cfgload).
b829: LIGHT now gets the Avatar's level worked out by the C64 (extra.s xlight: DATA+58 light steps, Cave zones MAPAREA+21..23 -> 4,
readied light kind 3 -> at least 8); drive dlight lost its step loop (CNB/CB tables in the drive chunk now unused). Fast link: drive
dsend = edge-per-bit (C64 DATA edges, drive answers on CLK, 9th edge = got it; dsb=$039C) - 219K -> 126K C64 cycles a sector; the
rest is dlfsr unscrambling (a table would speed it). Drive code $0500-$09D1 (46 bytes free). Measuring: c64t/loadtime2.py, drvtime.py.
Not yet: monster AI in the drive (no room), Mega65 (C64-side copy of cop.s).
