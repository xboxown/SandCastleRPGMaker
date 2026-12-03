---
name: ultima5-decisions
description: "User's Ultima 5 mode decisions (ultima5.txt Parts A/C, 2026-12-03) - on the U6 engine, no mouse anywhere, commands not hard-coded, templates, platform order with C64/Mega65 last"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-03T06:25:04.768Z
---

ultima5.txt (H:\SandcastleRpgMaker) is the U5 spec: Part A items (DO/SKIP), Parts B-D questions with the user's answers. Read it before any U5 work.

Key decisions:
- U5 = GameStyle.Ultima5, runs ON the U6 engine (ProjectSession.IsUltima6 true for U5; U5 rules behind IsUltima5). NEVER change U6/7/8 behaviour.
- Original U5 play: one square a step, turn by turn, things as tiles, ONE pose (Idle, south). Items on the floor as U6.
- NO MOUSE for Ultima 5 on ANY platform (keyboard only, arrows walk).
- Not hard-coded: Search/Push/Jimmy/Klimb/Hole up/Yell/View/Ztats etc. = Command Keys running Common Events, shipped as templates (a tutorial of what commands can do). Add commands only when existing ones can't do it; tutorials in CommandList.docx.
- Templates in a new U5 project (HUD, gypsy creation in the HUD Editor, leveling, reagents/spells, shrines) - all deletable.
- Skip: karma, Blackthorn's law, Shadowlords as features (events/tutorials instead). No hardcoded moongates (tutorial with object commands).
- Party max 10. Combat maps: maps marked "Combat map" with start places, chosen per map/ground.
- No Wall Kit in U5: walls are tiles drawn with the pencil. No paperdoll, roofs, Wall Designer.
- 3D dungeons: "check issues.odt" for the user's 3D dungeon system.
- Platforms: Windows first, then Amiga(s), MorphOS, PS2, PS3, Linux, Mac; then U5 Apple IIgs (same spec as U6 IIgs); THEN C64 and Mega65 (D81 only, hidden directory + scrambled data, BASIC loader with green * border text set in settings, C64 "married" to the 1581: its CPU/RAM used, own fast loader, no 1541/1571; Mega65 native mode only, bangs its hardware). Custom disk-flip screen like the IIgs.

Part B (2026-12-03): mimic ORIGINAL U5; references: Ultima V Redux + https://github.com/drcarademono/impera (fallback); recycle the U6 engine; edition = the platform targeted; combat maps via a COMBAT KIT (design combat maps; Map properties pick one; Zone editor can override); view size set in the HUD; one-letter keys; no facings; food as U5; Ztats in the HUD Editor; creation via scenes + HUD (nothing fixed); E to enter; doors/chests/furniture = OBJECTS; NO AI art; the user tests.
Done so far: b774 (mode, no Wall Kit), b775 (Show Text: no portraits in U5; yes/no = replies).

**Why:** the user's ultima5.txt answers; plan rule 2 (U5 before U7/U8 polish, Underworld after).
**How to apply:** follow ultima5.txt item order; ask new questions by adding them to ultima5.txt. See [[u6-closed-2026-12-03]], [[plan-rules-2026-12-01]].
