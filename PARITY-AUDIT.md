# Parity audit: Apple IIgs and MEGA65 against the Windows Ultima 6 engine

The Windows Ultima 6 engine (`Editor/U6/U6GameWindow*.cs`) is the only reference. Each area: read the Windows code, list its
rules, check the packer packs every setting they use, check each player, prove it by running the same scene from a copy of the
user's project (Windows test harness, KEGS, xemu), fix by porting Windows, rerun the earlier scenes.

Status: **Match** (same behaviour seen), **Fixed** (was different, ported - build), **Limit** (the machine can't; what and why),
**Open** (found, not fixed yet), **Unchecked** (not run yet).

| # | Area | State |
|---|------|-------|
| 1 | Game start and the title | in progress |
| 2 | Input | not started |
| 3 | Walking and the map | not started |
| 4 | Objects | not started |
| 5 | Containers and the inventory | not started |
| 6 | Equipment | started (weapon powers) |
| 7 | Characters and stats | not started |
| 8 | Combat | not started |
| 9 | AI and factions | not started |
| 10 | Talking and text | not started |
| 11 | Events | not started |
| 12 | Magic | not started |
| 13 | Economy | not started |
| 14 | The HUD | started (panel views) |
| 15 | Sound and music | not started |
| 16 | Time and the world | not started |
| 17 | Saving and loading | not started |
| 18 | Apple IIgs final compare | not started |
| 19 | MEGA65 final compare | not started |

## 1. Game start and the title

| Windows rule | Apple IIgs | MEGA65 | Status |
|---|---|---|---|
| The HUD's default panel view at the start (`ShowDefaultHudView`, `RefreshHudPanel` first call) | `VwDef` set at load and on a new game (title.s) | not ported | IIgs Fixed b1194; MEGA65 Open |
| Nothing of the panel over the title menu | `PlCheck` skips modes 12/13 | not checked | IIgs Fixed b1194; MEGA65 Unchecked |
| The Avatar's death: the title comes back clean | the Party List is still drawn while the death screen / title draws (seen in KEGS, snake test) | a new game after dying froze (the music interrupt) | IIgs Open; MEGA65 Fixed b1188 (freeze) |

## 6. Equipment

| Windows rule | Apple IIgs | MEGA65 | Status |
|---|---|---|---|
| `LandBlow`: the weapon's powers after a blow that lands - sleep, charm, curse, poison, paralyze (that order), magebane (mana 0), no damage (powers without damage); ammo that poisons adds poison | weapon powers packed (weapon word / weapons table high byte), `BlowPow` + `BlowPowers` (combat.s); seen in KEGS: "Andrew is poisoned!", poison + curse set | reads the low bytes only (unaffected); powers not applied | IIgs Fixed b1196 (poisoning ammo still Open); MEGA65 Open |
| A ranged shot flies across the screen (`Shoot` -> `LaunchToward`: projectile, else ammo, else the weapon) | missile.s flies it | ported (b1044-) | Windows: user reports no rock seen - Open (to run in the harness) |

## 14. The HUD

| Windows rule | Apple IIgs | MEGA65 | Status |
|---|---|---|---|
| Panel views: custom views (pieces by `HudDesign.Shown`), keys, default, the Party List / Member Name in their view | ported (2 custom views), seen in KEGS | not ported | IIgs Fixed b1194; MEGA65 Open |
| The Party List clears its rows with the view's own picture | `PanRestore` | not ported | IIgs Fixed b1194; MEGA65 Open |
| The Party List's colours | 0-255 vs 0-15 lookup bug fixed; far-off colours reserved (3) | same lookup fix (shared data) | IIgs Fixed b1195 (16-colour limit: nearest colour); MEGA65 Unchecked |
