---
name: issues-odt-2026-11-30
description: "Fifth issues.odt (2026-11-30, done after b744 / list item 39): what b745 did, what is left (HUD/title rework), Mountkit.txt awaiting answers"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-01T10:05:33.850Z
---

User 2026-12-01: after the crash, finish issues.odt, THEN resume "Apple IIgs - everything left.txt" (next item 40; item 52 joining rules got done in b745).

Done in b745: IIgs sprite animation (sprite.s, GAME.DAT 69 - top byte of SprTab offset = anim record + 1; mask `and #$00FF` wherever SprTab's high word is read), scene pictures animate (also in ScWait's loop), InGameFont -> QuickDraw II font (Engine/AppleIIgsFont.cs, SetFont $9404), text-area cursor sprite (CaretShow/Hide in sprite.s), CursorSeen (sight.s) for verbs, joining rules JnRules (join.s), joined look frame mapping fixed (16 frames = U6 N1 E2 S4 W8 = mask>>1); Windows/C: verbs blocked on black squares, Scene Wait For Key Where/X/Y; editor: sprite clipboard PNG, frame drag reorder, text tool layer (TextOverlay), BracesOnly FormulaBox for Text/LongText fields, ScenePlaceWindow (Place on the scene...).
Slime answer for the user: their 16-frame order is already right (Nuvie slime_update_frames: N1 E2 S4 W8); U6 slimes never fuse in Nuvie (only divide when hit, actor_hit -> slime_divide); multiply rules need Growth = Our engine or Both.

DONE b746 (was LEFT): HUD Editor multiple HUDs + default HUD (bold, icon) + Title Screen tab picks a HUD instead of Picture, buttons with hover/pressed sprites + On Click event, a Start Game command, error if no default HUD on build/test - Windows U6 AND IIgs (title.s). Built: Ultima6.Hud = default, Ultima6.OtherHuds + TitleHud (name), HudPiece.HoverSprite, command U6TitleAction (enum appended, C 242, IIgs EXT 50 TITLE; GAME.DAT 70 TitleButtons after IntroCode). issues.odt #5 is DONE except the Mountain Kit (waits on Mountkit.txt answers) - NEXT: the IIgs list from item 40.
b748 (user asked "did you check issue.odt?"): re-read it; added the 3-second join that breaks if one is killed half way (Windows/C/IIgs) and Mountkit.txt Q19 (Frame Guide idea from the odt). User ruled: IIgs does whatever Windows does (sniffing wait done b748).
Mountain Kit: H:\SandcastleRpgMaker\Mountkit.txt has 19 questions - wait for the user's answers before building.

IIgs DATA segment 63.0 KB of 64 after b745 - nearly full; put new tables in GAME.DAT / handles, not .ds.

**Why:** user's order: issues.odt first, then the IIgs list.
**How to apply:** finish the HUD/title item, then resume the IIgs list at item 40; read Mountkit.txt answers when the user gives them. See [[iigs-audit]], [[iigs-everything-left-answers]].
