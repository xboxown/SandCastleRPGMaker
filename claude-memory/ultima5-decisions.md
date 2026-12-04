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
- 3D dungeons (issues.odt, read 2026-12-03): Dungeon Craft's IDEA, not a copy - walls on square EDGES, 48 wall slots (wall/door/overlay pictures + obstruction: open, secret, blocked, false door, locked, locked+secret, key, spell); Impera-like first-person view, characters standing in it; monster -> combat map, person -> talk close up; (same note: weapon/armour sprites beside their names in the inventory - not done yet). Built b784: map flag IsDungeon3D (Maps tab), Mode > Dungeon Walls + window with preview, DungeonRenderer shared by editor and game, Dungeon Wall command. C player: flat walls only (platform limits).
- Platforms: Windows first, then Amiga(s), MorphOS, PS2, PS3, Linux, Mac; then U5 Apple IIgs (same spec as U6 IIgs); THEN C64 and Mega65 (D81 only, hidden directory + scrambled data, BASIC loader with green * border text set in settings, C64 "married" to the 1581: its CPU/RAM used, own fast loader, no 1541/1571; Mega65 native mode only, bangs its hardware). Custom disk-flip screen like the IIgs.

Part B (2026-12-03): mimic ORIGINAL U5; references: Ultima V Redux + https://github.com/drcarademono/impera (fallback); recycle the U6 engine; edition = the platform targeted; combat maps via a COMBAT KIT (design combat maps; Map properties pick one; Zone editor can override); view size set in the HUD; one-letter keys; no facings; food as U5; Ztats in the HUD Editor; creation via scenes + HUD (nothing fixed); E to enter; doors/chests/furniture = OBJECTS; NO AI art; the user tests.
Done so far: b774 (mode, no Wall Kit), b775 (Show Text: no portraits in U5; yes/no = replies).


DONE b780 (the user's go after testing, 2026-12-03), Ultima 5 ONLY:
1. Hide Mountain Kits (Tools, Mode > Mountain Plot, tab), Staircase Designer, Video Library (+ intro video options), Animation Scenes (Tools + Play Animation Scene command). Engine ignores them silently (no errors, no corruption); anything already plotted on a map from them shows a ? marker. Keep Scene commands, Tile Kits (my advice, user hasn't objected).
2. Object Editor, every object type: 'Solid Size (Ultima 7 / Exult)' becomes 'Solid Size (Ultima 5)' - X and Y only, no Z (no height: a flat 2D world); the solid preview is a flat 2D shape taking the sprite's shape.
3. HUD Editor (Ultima 5 only): the 'Ultima 6 starter layout' button becomes 'Ultima 5 starter layout' and makes an Ultima 5 default layout built with the HUD Editor's existing pieces (11x11 view, party list, text scroll, date, moons, wind). NOTHING else in the HUD Editor changes - the user: everything else is perfect.
4. Character Editor (Ultima 5 only): one pose (Idle) and one direction (south) only - the other poses and directions hidden.
User tested the S/L/G/J template 2026-12-03: works 100%.

**Why:** the user's ultima5.txt answers; plan rule 2 (U5 before U7/U8 polish, Underworld after).
**How to apply:** follow ultima5.txt item order; ask new questions by adding them to ultima5.txt. See [[u6-closed-2026-12-03]], [[plan-rules-2026-12-01]].

Progress 2026-12-03 (b784-b790): 3D dungeons (b784), whole-square steps (b785, issues.odt fix marked), Enter/Klimb/Hole up + Run Event Here / By Run Event Here trigger / Do Verb (b786), Say In Text Area - no waiting, template uses it (b787), clock by the turn, Minutes a turn per map (b788), templates: title HUD + gypsy creation, Ultima 5 leveling system, Shrine common event (b789), 8 reagents + 48-spell book + U5 spell system (b790; list from Ultima Codex Category:Ultima_V_spells). Combat map reset rule already true since b782. User rule: get away from fixed - templates + tutorials in CommandList for every new command.
b791 vehicle-part dust removed (U6/U6 IIgs/U5). b792 Push/Yell/View + Move Object formulas + Show Map View + moongate tutorial; b793 Sails/Set Wind/Fire Missile/Fire key; b794 Music entries in map/zone sound pickers (U5); b795 By Strike trigger + monster/Shadowlord/guard tutorials; b796 CommandList U5 overview page.
Still to do: 32 sample game (needs the user's art - no AI art), then C player (33), U5 IIgs (34), C64/Mega65.
