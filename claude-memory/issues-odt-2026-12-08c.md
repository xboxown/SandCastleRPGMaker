---
name: issues-odt-2026-12-08c
description: "issues.odt #8 (2026-12-08 night; the user REPLACED issues.odt with a new short one - the old answers are in git b824): shore water animation, kit bump, Move target/use inside bags, light needs a hand, sling out of range, C64 editor limits"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-09T05:01:34.588Z
---

New issues.odt (2 pictures: map with a shore bump on the right; the Edge kit + guide). Then "immediately resume with c player ... so we can focus again on c64".
1. Water under the shore overlay doesn't animate (the outer water uses an animated tile, TileAnimations sprite). Can a kit pick which
   sheet/tile (incl. animated ones) fills the gap under the overlay?
2. The shore broken on the right (a one-square bump) - kit mistake? if so show the wrong piece next to the right one.
3. Move from the inventory: choose where (another container, outside it) - Windows too? Weapons/armour may be taken out to be used,
   but other things must be usable INSIDE the container.
4. A light source needs a free left/right hand to use; no free hand - a message (a word changeable in settings).
5. Sling: "out of range", rocks not used as ammo, even with the ammo equipped - user mistake or bug? find where it goes wrong.
6. C64 mode: no custom colour (only the 16 C64 colours), sprite sizes as the VIC-II allows (not 512x512), map size limited (C64 + 1581).
State before: C player catch-up in progress (uncommitted): tile system (overlay/heights/sight/missiles/slow/animated tiles - tested),
commands 243-253 numbered + SayText/HudPanel/EnterCave/PlayAnimScene (compiles, untested). Related: [[issues-odt-2026-12-08b]].

**b826 done + answers (with a picture: odt_append2.py embeds [[IMG path inches]]) appended.** Findings: 1 = Map Editor only (animated
square's own picture never made for filled cells, and would cover the overlay) - fixed RefreshCellVisual + overlay image over animated
cells; new Draw > "Ground under the overlay: the same as beside it". 2 = kit slot "inner corner SE" still tile 14 -> 15/31 (user's to fix).
3 = already there (IIgs b824, Windows panel + Tab). 4 = light into a free hand (Nuvie torch), word NoFreeHand (IIgs Words[134]).
5 = rocks Ammo.Family empty -> AmmoSettings.FamilyOf (Family or its name) in U6/IIgs/C. 6 = C64: no Custom Color, pictures <= 16x16.
C player in b826: tile system + commands 243-253 (SayText, HudPanel, EnterCave, PlayAnimScene) - all platforms rebuilt.
Harness modes added: objects, kits, tiles, sameunder, groundanim, export(-tiles).
