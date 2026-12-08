---
name: issues-odt-2026-12-08
description: "issues.odt #6 (2026-12-08, U6 + IIgs, 20 items) all done b814-b818; answers in issues-answers-2026-12-08.txt (issues.odt was locked) - append to issues.odt when closed"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-08T20:22:45.014Z
---

All 20 items done 2026-12-08 (b814 Windows, b815 Character Sprite + IIgs fixes, b816 overlay ground fill, b817 IIgs stacks, b818 IIgs chairs).
Answers + tutorials are in `issues-answers-2026-12-08.txt` (repo root) because Word had issues.odt open; append them with
`H:\_sandcastle_test_temp\odt_append.py H:\_sandcastle_test_temp\odt_b818.json` once the user closes it.

Facts learned: Nuvie confirms U6/SE/MD have no object height (z = map level) and no attack frames; sit_on_chair: chair frame = facing.
IIgs: GAME.DAT now v76 (charspr.s 74, qty.s 75, sit.s 76), SAVE.DAT 22; Words list's LAST entry is the Avatar's name (new words go
before it); the GAME.DAT writer re-sorts objects (map ones first) - anything indexed by object needs `_objectPlace`.
iigspack test switches added: IIGS_CS, IIGS_SMALLGRID, IIGS_BIGGRID, IIGS_CROSS, IIGS_QTY, IIGS_CHAIR; sim scripts sim_cs.py,
sim_cross.py, sim_dbg3.py (screenshot before the sim's auto-quit).

**Gap told to the user:** the C player was last updated at b748 - b749 onward (U5, tile system, these) not ported. Waiting for their word.
Related: [[apple-iigs-modes]], [[c64-player]], [[c64-drive-coprocessor]].
