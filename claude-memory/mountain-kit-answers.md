---
name: mountain-kit-answers
description: "User's 2026-12-01 answers in Mountkit.txt - Ultima 6 Mountain Kit spec (editor tool), caves = teleport to another map, order of work after it"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-01T16:19:08.104Z
---

User answered H:\SandcastleRpgMaker\Mountkit.txt on 2026-12-01. The file is the full spec.

Ultima 6 Mountain Kit (editor tool, players unchanged):
- Painted ground tiles chosen by 8 neighbours. 13 required slots (inside, 4 edges, 4 outer corners, 4 inner corners), the rest of the 47 optional with fallback.
- Several pieces per slot, picked by cell position (stable).
- Depth: automatic (1/2/3+ from rim) OR painted by hand. Choose one with a drop-down or radio buttons.
- Mountain Plot mode: drag a line or rectangle, right button erases, one Ctrl+Z per drag, fill bucket.
- Tools > Mountain Kits: slot drawings and "Auto-fill from a sheet".
- Cave mouth slot: placed on a south/east/west rim cell.
- AI Artist: cancelled for this.
- Caves: ONLY "a" - the cave mouth teleports to another map (Change Map). Plan "b" (cave under a mountain roof) cancelled: too slow for the IIgs. No floors in U6; ladders teleport.
- Check Google's "peak tip overlay north" claim in Nuvie first.

Ultima 7/8 kit later: rock shapes stacked by depth. Agreed. U8 mountains can never be climbed.

Q14 note from the user: "I can interact behind walls when I cannot see inside the house" - still needs fixing (house under a roof / black). Check Windows handles roofs, not only black squares (the IIgs has an UnderRoof check in sight.s CursorSeen).

ORDER (user): Mountain Kit first, then finish everything in issues.odt, then resume and finish the Apple IIgs list, then STOP and wait for instructions. Forget Underworld for now: ports and fixing issues.
Q19 answered 2026-12-01: YES - a Frame Guide for slime-join (Joined Monsters) sprites and Mountain Kit pieces; it stays open after inserting sprites and shows the sprites put in each frame (reference). Also YES: powder kegs (lit-fuse explosives) come to the IIgs so a fuse can be doused (item 41).

DONE b749: Engine/MountainKitModel.cs (Restamp), Editor/MountainKitWindow.cs, Editor/MainWindow.MountainPlot.cs; kits in ObjectDatabase.MountainKits. Nuvie: map tiles draw only in their own cell (no overlays). Auto-fill untested on the user's real sheet. U7/U8 kit (rock shapes) later. NEXT: rest of issues.odt (Q14 roof interaction on Windows), then the IIgs list item 41.

**Why:** the user's game is blocked on mountains.
**How to apply:** build the U6 kit before the IIgs list item 41. See [[issues-odt-2026-11-30]], [[wall-designer]].
