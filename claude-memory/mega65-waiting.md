---
name: mega65-waiting
description: "Mega65 port - the user has the environment ready (2026-12-09) but NOTHING is done until they give the green light; don't over-fit to the emulator"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-10T06:39:32.119Z
---

2026-12-09: the user solved the Mega65 environment. Do NOTHING on Mega65 until the user gives the green light.
When it starts: the Mega65 people warn that AI-written code can over-fit to the emulator (xemu) and then fail on real
hardware - write to the documented hardware, not to the emulator's quirks. Over-fitting on the disk-drive side is allowed
(the user's words), but try not to anywhere. Emulator: "D:\Program Files\xemu\xmega65.exe" (older ROM/emulator - the user
worried about outdated versions). Related: [[c64-player]], [[c64-drive-coprocessor]], [[plan-rules-2026-12-01]].
