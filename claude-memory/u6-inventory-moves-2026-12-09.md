---
name: u6-inventory-moves-2026-12-09
description: "User's Ultima 6 inventory rules: free placement in bags/loose cells, Move onto a loose bag, Drop How many?, IIgs slot checks - DONE everywhere (b834 Windows+IIgs, b835 C player)"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-10T01:33:13.958Z
---

User 2026-12-09 (Ultima 6 mode; using Claude to debug U6 until a full game is done; Mega65 waits).
- Inside an open container: move a thing to ANY free cell (kept where placed). Out of a bag into a chosen loose cell.
- Onto another container in the loose things: straight inside it.
- Drop a stack: "How many? " (Nuvie: empty = all, 0 cancels); Move/Get take the whole stack. Shop quantity: user undecided - don't do.
- IIgs slot checks as Windows: two-handed (right hand, left free; nothing in the left while held), ammo's own slot, weight,
  a container's own location slot (none: stays loose).
DONE b834: Windows (InventoryItemInstance.HudCellRuntime, HudCellLayout, PlaceInCell, AskNumber) and IIgs (a carried thing's
cell kept in its x as $C000+cell - inventory.s LayoutCells; empty cells are cursor stops (AddEmpty); verbs.s PlaceCell,
IntoCore/ToPackCore; Drop mode 18 DropCntKey + DropSplit uses a spare record; GAME.DAT 78 slot rules qty.s SlotRuleOf;
words 134 NoFreeHand (was overwritten by the name - fixed), 135 HowMany). Tested: KEGS cells1/cells2 scripts, iigsreal
gs-stack mode / U6STACK=1 env for Windows u6keys. IIgs: Character Sprite reached with Left from cell 0 (keys), not a click.
C PLAYER DONE b835 (u6.c hud_cell_layout, place_in_cell, ask_number/drop_count_answer, put_down_count; items.c hudCell saved as HudCellRuntime); tested with the SDL test player (cshot.sh, pack via iigsreal export + U6START/U6STACK). Mac b835 fetched. Related: [[apple-iigs-modes]], [[mimic-exult-100]].
