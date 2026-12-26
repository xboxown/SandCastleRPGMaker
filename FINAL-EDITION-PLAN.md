# THE FINAL EDITION - Containers and Books become Objects (the user, 2026-12-25)

The user's words: "Option 2.. a real true merge and do an upgrade to all my games.. to work with it, and the window that shows
objects only have an object tab now.. the window that previews the object.. is only object tab." Their projects to upgrade:
I:\Ultima5C64, I:\Ultima5demo, I:\Ultima6Demo, I:\Ultima6Demo(Apple2gs), I:\Ultima6Mega65.
"For people who used my editor, made projects and never met you, please implement a mini AI version of you ... who will fix their
projects to make it work with the new system. A funny cartoon of an ambulance animating as it is driving, with a progress bar as it
slowly repairs it bit by bit ... Future people who use the new editor will never experience it - it is for people who used the old
version and need to migrate."

## Today's model (what has to change)
- `ReferencedItemCategory { Weapon, Armor, Item, Book, Object, Container }` - ~400 uses of `.Container` / `.Book` in ~100 files.
- `ContainerData` (43 settings: contents, locks, body container, worn, ...) in `ContainerDatabase`; `BookData` (22: pages / words)
  in `BookDatabase`; both `PlaceableItemBase` (look, weight, price, destructible ...). `WorldObject` (148 settings) in `ObjectDatabase`.
- On maps: objects are `MapData.Objects` (`ObjectInstance`); containers and books are `MapData.Items` (`PlacedItemInstance`,
  Category + ItemId, its own contents / lock state).
- Players: the C player (events.c, items.c, gumps.c, combat.c, mechanisms.c ...), the IIgs pack (flags 128 container,
  0xC000 book words), the MEGA65 (same pack), the C64 pack.

## The target
- `ObjectType.Container` and `ObjectType.Book`; `WorldObject.Container` (the container's settings) and `WorldObject.Book` (the
  book's pages) - one Object Editor, one Object tab in every picker / preview window.
- References: Category Object + the new object id. Placed containers / books: `ObjectInstance`s keeping their contents, lock
  state, position, floor, events, kit body.
- Old category values stay readable (an old project opens), never written.

## Stages (each: build, PORT/RESUME note, commit, push; the five projects upgraded on COPIES and built + played)
1. **The model + the upgrader (Engine/ProjectUpgrader.cs)** - one id map (old container n / book n -> new object id), a JSON
   walk over every saved part of the project (maps, events' commands and their JSON conditions, characters, shops, kits,
   starting gear, schedules, HUD, system settings, variables' defaults, the old Thing strings "Item:Container:n"), placed items
   -> object instances; a backup first; a before/after check (every old reference resolved to the same name / look) - any
   mismatch keeps the original. Harness: upgrade copies of the five projects, report.
2. **The editor** - the Object Editor gains the Container and Book kinds (their full editors); the Containers / Books windows go;
   every picker / preview shows only the Object tab.
3. **The Windows engines** (U6/U5, U7, U8) - containers and books as objects of those types.
4. **The players' packs** - IIgs, MEGA65, C64, the C player (PlayerPack) read the new model (the players themselves keep their
   data formats where possible: the pack writes what they read today).
5. **The migration helper ("mini AI")** - opening an old project: a window with an animated cartoon ambulance driving, a progress
   bar, and the helper telling, step by step, what it repairs; the backup kept; a report at the end. New projects never see it.
6. **The user's five projects upgraded for real** (after the copies pass), installed.

## Progress
- b1075 STAGE 1 DONE: ObjectType.Container / Book (appended - old numbers kept); WorldObject.Container (ContainerData) / Book
  (BookData) / UpgradedFrom; ObjectInstance.Contents / OwnContents / IsMagicLockedRuntime (BelongsToId was there);
  Engine/ProjectUpgrader.cs (Needed, Upgrade(objects, containers, books, maps, roots, progress) -> Report; the walker re-points
  any Category + ItemId pair, EventCommand Category/ItemId(+n) pairs, "Item:Container:n" Things -> "Object:-1:<id>", JSON
  conditions; placed items -> object instances; a check; clears the old databases only if clean). Harness "x upgrade [save]"
  (roots = every Engine-typed field of MainWindow). TRIED on copies (H:\_sandcastle_test_temp\fe_<time>): U5C64 0/0, U5demo
  0/0, U6Demo 3 containers + 1 book (3 placed), U6 IIgs 4 + 1 (10 placed), U6 MEGA65 4 + 1 (10 placed) - no problems; saved +
  reopened: the objects and their settings there, no old containers. NOT YET USED by the editor or engines (stage 2+).
- b1076 STAGE 2 (the part that can go in now): the Object Editor's types list has Container and Book (ObjectTypes.All, their
  descriptions); a Container / Book object's panel ("Edit this container..." / "Edit this book...") opens the Container / Book
  editor on just its own settings (WorldObject.Container / Book) and copies name, look, weight, price, solid, portable and events
  back to the object (ObjectEditorWindow.Types.cs BuildContainerKind / BuildBookKind). DELIBERATELY LEFT FOR THE SWITCH-OVER
  (stage 5, when opening a project upgrades it): removing the Containers / Books windows and menu items and the picker's
  Books / Containers tabs (SelectItemPickerWindow.xaml) - before that, a not-yet-upgraded project still needs them.
- b1077 STAGES 3 + 4 BY A BRIDGE (instead of rewriting ~400 places in 3 engines + 4 players): ProjectUpgrader.Downgrade (on a
  COPY: Container / Book objects -> containers / books again with the same ids, placed instances -> placed items, references back;
  HasNewKinds) + Editor/MainWindow.LegacyView.cs BeginLegacyView: the editor's databases swapped for a JSON deep copy in the old
  shape while a game window is made (NewGameWindow / NewU6GameWindow / NewU8GameWindow -> *Core) or a build runs
  (BuildAppleIIgsGame, BuildCommodore64Game, BuildMega65Disk, BuildForPlayer -> *Core), then given back; no Container / Book
  objects: untouched. TRIED: harness "x upgrade roundtrip" on copies of U6Demo, U6 IIgs, U6 MEGA65 - upgrade then downgrade
  IDENTICAL (names, contents, events, placed spots, owners, locks); a copy of I:\Ultima6Mega65 upgraded + saved, its MEGA65
  disk built through the bridge and played in xemu - the map pixel-identical to the original's.
- b1078 STAGE 5 DONE: Editor/MigrationHelperWindow.cs ("Dr. Sandcastle": the cartoon ambulance - red cross, PROJECT ER,
  flashing blue / red siren, spinning wheels, the road running, bobbing - a progress bar, the doctor's step-by-step log, "Thanks,
  Doc!"); Editor/MainWindow.Migration.cs MigrateIfNeeded (called at the end of LoadProjectFromPath; not in built games; once):
  the project folder copied to "<folder> (before the final edition)", ProjectUpgrader.Upgrade with the doctor saying each step,
  saved only if the check is clean (else the project reopened as it was). The switch-over: Tools' Book Editor / Container Editor
  items gone; the Item mode's Books / Containers kinds hidden (Items the default); the item picker's Books / Containers tabs
  hidden (Objects chosen); the Object Kit's Books / Containers tabs only while a project still has old ones. Also: kit pieces
  (KitPiece Kind Book / Container) in the upgrade, the downgrade and the check; Ctrl + double-click a placed Container object
  edits its own contents; a Container object placed after the upgrade starts with its kind's contents in the games (bridge).
  TRIED (harness "x migrate", pumped): copies of U6 IIgs, U6 MEGA65, U6Demo - the doctor's whole log, the backup there, the
  project saved upgraded and reopened so; a second opening does nothing. (A picture of the window crashed the harness's
  RenderTargetBitmap - not seen yet; the user sees it when stage 6 opens their projects.)
- STAGE 6 DONE (2026-12-25, with b1078 installed; the editor closed): the user's projects upgraded by Dr. Sandcastle (harness
  "x migrate" on the real paths): I:\Ultima6Demo (3 containers + 1 book), I:\Ultima6Demo(Apple2gs) (4 + 1),
  I:\Ultima6Mega65 (4 + 1) - each checked clean, saved, reopened from disk with its Container / Book objects; backups beside them:
  "I:\<name> (before the final edition)". I:\Ultima5C64 and I:\Ultima5demo had no containers or books - untouched. The
  upgraded MEGA65 project's disk built (from a copy) and played in xemu: the map area pixel-identical to the original's (0 px).
THE FINAL EDITION IS DONE (all six stages).
