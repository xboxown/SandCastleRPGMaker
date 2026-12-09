---
name: issues-odt-2026-12-08b
description: "issues.odt #7 (2026-12-08 evening, after the b818 answers; U6 + U6 IIgs only, NOT U7/U8): cross garbage, cursor square, container preview/limit, inventory flicker, Move target, held keys, rocks don't stack"
metadata:
  node_type: memory
  type: project
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-09T00:20:55.050Z
---

New issues appended under the b814-b818 answers in issues.odt (pictures media/image20-26; tested with b819). U6 and U6 IIgs only -
"PLEASE DO NOT TOUCH ULTIMA 7 AND ULTIMA 8".
1. IIgs Use: the view shows a garbage column instead of the cross (img20); Tab shows a solid orange square in the grid instead of the cursor (img21).
2. Container Editor > Starting Contents: U7-style free canvas - want a small U6-size preview of the selected item (animated) - Windows + IIgs.
3. Starting contents unlimited - limit by the container's Columns x Rows (img24).
4. IIgs inventory side flickers badly.
5. Move from the bag to the inventory: no choice of slot ("Andrew gets sling"); can't put into another container; with several members, how to trade (T?) and put anywhere in their slots / their containers.
6. Holding an arrow key: walk animation plays but only one step per press (IIgs; check Windows).
7. Rocks don't stack (each its own slot, img26); where are the default quantity digits - without the Quantity Digits sprite the built-in ones should show, white, pulsating.
Seen in img25: dozens of slings scattered on the map round the Avatar after using the backbag (its 64+ starting slings?) - check.
Order: these first (issues.odt rule), then back to the C64 list / C player catch-up. Related: [[issues-odt-2026-12-08]], [[apple-iigs-modes]].

**b824 done (all 7) + answers appended to issues.odt.** User said YES: built-in digits pulse - done b825 (Windows PulseShades swap, IIgs digit sprites animated).
Causes: sprites registered after pack.Sprites was filled (crosshairs etc.) - now appended at the end of MakeAppleIIgsPack; IIgs held arrows:
KEGS repeats only on $C000 reads + events never came - HeldArrow in walk.s walks on (StepPace); flicker: DrawBank/OffBegin/OffEnd draw the
grid in bank $01 then MVN; stacks: GAME.DAT 77 StackMost (name, most), QtyCanJoin/QtyJoinApply in Get.
NEW TOOL: H:/_sandcastle_test_temp/iigsreal (harness: hidden MainWindow opens a COPY of the user's project, builds test.2mg as F5; modes
"containers" dump, "contwin" renders the Container Editor) + tools/kegs_headless setdisk.sh, use2.txt/taps.txt/release.txt (opens the new disk
icon at 285,140 first). Oddity seen only in the harness: ProjectSession.StyleProvider read Ultima7 mid-session - Container Editor now caches _isU6.
