# The MEGA65 Ultima 6 player - the port plan (started b913, 2026-12-22)

The user's order: Ultima 6 on the MEGA65, the Windows U6 engine the reference (it matches the Apple IIgs); events 100%.

## Decisions
- **The same game data as the Apple IIgs**: `MakeAppleIIgsPack()` builds GAME.DAT and MAP.n for the MEGA65 too (one compiler for
  events, talk, formulas - `Engine/AppleIIgsTalk.cs`; every event compiled for the IIgs means the same here). The MEGA65 gets, beside
  them, the same tiles and sprites in 256 colours (the builder's full-colour pictures, before the IIgs's 16-colour packing).
- **The player is a port of the IIgs player** (Player/iigs, 65816) to the 45GS02, module by module, the same names and data layouts.
  The IIgs's 24-bit `[Ptr],y` becomes the 45GS02's 32-bit flat `[zp],z`; GAME.DAT and the maps live in the attic RAM.
- **The screen**: 320 x 200, 256 colours, a framebuffer made of full-colour (FCM) characters in COLUMN order (each column of 25
  characters one after another): pixel (x, y) = FB + (x >> 3) x 1600 + y x 8 + (x & 7). The IIgs draws into its 320 x 200 SHR
  screen the same way (pixels, its own font) - its drawing code ports with the address formula changed.
- Nothing tied to one ROM or core: the KERNAL jump table (keys, disk), CBM DOS block reads, VIC-IV / DMA / palette registers only.

## Memory
- bank 0: the player's code ($2001 loader, $3000 on); banks 0-1 the system's, 2-3 the C65 ROM.
- bank 4: the framebuffer $40000-$4F9FF (64000); bank 5: the screen RAM $50000 (2000), spare.
- attic: $8000000 maps, $8040000 facts / GAME.DAT, $8100000 pictures (8 bpp).

## Order
1. Renderer: the framebuffer, tiles / sprites blitted at pixel positions (DMA for tiles, CPU or DMA see-through for sprites).
2. GAME.DAT parsing (main.s Parse*), the map view (maps.s), walking (main.s), the HUD (hud.s) and text (texts.s, the IIgs font).
3. The event engine: events.s, talk.s (RunTalk), cmds.s, cmds2.s, ext.s, expr.s (formulas), ownev.s - all ops of AppleIIgsTalk.
4. Maps and floors (Change Map, Teleport, stairs), the disk-swap split screen.
5. The systems the ops touch: inventory, verbs, look, people / schedules, combat, magic, sound...

## Memory (attic, MainWindow.Mega65Data.cs): INFO $8040000, tiles $8100000, HUD $8140000, sprite table $8180000, sprite pixels
$8190000, GAME.DAT $8300000, maps $8480000 + n x $30000 - each part's room checked by the builder.

## Done
- b907-b912: assembler, encrypted disk + loader, the editor's MEGA65 machine, first stage (own data format), packed loading.
- b913: the core on the IIgs's data (u6.s): GAME.DAT's parts by the writer's Marks (INFO + 800), the framebuffer, the HUD's
  background in 256 colours, the view (tiles & $1FFF), objects (the IIgs's visibility test), characters (sprite + facing), the
  Avatar, walking (the tiles' flags bit 0, solid objects, characters).
- b914: the text area (m65text.s). b915: map events (m65events.s: queue, stepped on / off, arriving), the interpreter core
  (m65talk.s: END SAY ASK+reply JUMP SETV IFV TRIG ITEM HIT), EXT 52 HIST (m65ext.s); keys from $D610.
- b916: formulas (m65expr.s: ops 1-23 + hour, minute, have), CALC, IFX (While / Repeat / Select / Advance IF), WAIT, MORE,
  PLAY (skipped till sound), MAP on map 0.
- b917: TIME (+ the clock: minute, hour, day), DOOR (locked / unlocked / closed / open, the looks swapped), GIVE, TAKE
  (m65cmds.s); a Show Text ends with a new line (SayFinish); fixed: SAY's length was overwritten while drawing.
- b918: whom a command is about (m65who.s: the Avatar's record AVREC, map 0's characters; party later), HP, STAT, KILL
  (the Avatar's death: press a key, MODE 7), PLACE; formula op 24 (the Avatar's stat).
- b919: PIC / ERASE (blit: any clip rectangle), GAME (over, quit = reset, saving allowed; save / load / title later), PAY,
  SELL, PAYV, EXT 51 PURSE (m65cmds2.s).
- b920: OVERLAYS. The IIgs engine is ~57,000 lines; bank 0 holds ~36 KB. The core ($3000 up: video, text, map, walking, the
  talk dispatcher, formulas, variables, events) stays; commands live in overlays ovN.s, 8 KB each, assembled at $A000 by
  mkov.py with the core's symbols (u6.sym), packed into Runtimes/Mega65/overlays.bin, put by the editor in the attic at
  $8020000 (M2Ovl; room for 16), DMA-copied into $A000-$BFFF by ovload (m65ov.s) when a command needs it. An overlay starts
  with a jmp per entry (ov0.ent's order); the dispatcher does lda #n / jsr ovload / jmp OV+3k. RULE: variables that must
  outlive a swap live in the core (m65cmds2.s's list), never in an overlay; an overlay calls only the core and itself.
  (b925: ovcall - an overlay may call another's entry through the core.) b926: ovload WRITES THE WINDOW BACK to its
  attic place before bringing another in, so an overlay's own variables survive every swap (one more 8 KB DMA a swap).
  RULE 2: never hand another overlay a POINTER into your own memory (it isn't there while the other runs) - data passed
  between overlays goes through the core (b927: FNCODE).
  (b936 FIX: an overlay's attic place was worked out in 8 bits - overlay 8 landed on overlay 0's; ovaddr now carries.)
  Overlay 0 = TIME, DOOR, GIVE, TAKE, HP, STAT, KILL, PLACE, PIC, ERASE, GAME, PAY, SELL, PAYV, PURSE.
- b921: GAME.DAT's sub-parts marked (Engine AppleIIgsGamePack.Marks: 39 more - levelling, start, slots, spells ... daynight;
  INFO + 800 now holds all 56, m65marks.s). Core: m65fmt.s (format / tell / decimal: {0} {1} {2}), the level rules (lvinit),
  wpname; readwho / whorec / wpisav moved to the core. Overlay 1 = SAYF (texts, numbers, LevelWho / RestGuard names), RISE
  (riseone, the gains told). FIXED: strtab's word table broke past 85 words (Y wrapped at 256) - word lookups were garbage.
  asm45: phx / plx / phy / ply.
- b922: the marks moved to INFO + 3072 (room for 256; part takes the mark's NUMBER - m65marks.s; INFO + 800 unused now);
  "colours" marked (the [COLOR] slots: COLTAB). Core: LOG capture (saytext / newline -> LOGBUF while LOGON), the scene's
  state (SCENEON ... SCTEXT; the world waits while a scene is up). Overlay 2 = EXT 40 LOG, EXT 45 SCENE 0-5 (begin,
  picture, text, wait key, remove, end; fillrect: DMA-filled columns, edges by plot). Scene 6-9 (making a character) next.
- b923: PICK (op 40, core: MODE 16 - Scene Choice's key: 1-n or the answer's first letter). Overlay 3 = objects: EXT 18
  CREATE, 19 DELOBJ, 20 DELSELF, 21 MOVEOBJ, 22 OBJLOOK (core: SELFREC, CURBITS, OLTAB). farfix: BRA lengthened too, and
  it fails loudly. Core $3000-$8CFF.
- b924: the game's state moved to chip RAM bank 5 (m65data.s): variables $50800 (1024 x 2), their kinds $51000, the history
  $51400, the text slots $52000 (next), the scenes' words $53200 - through 32-bit pointers (VP32 $fc, HISTW $cc, FP32).
  The formula stack carries kinds (PTAG / QTAG / ATAG / BTAG, as expr.s); CALC stores the kind. Core now $3000-$73FF.
- b925: TEXTS. Overlay 4 (texts.s): slots in bank 5 (96 x 48: 0 "", 1-16 for the moment, 17-95 kept - FREEMAP / TEMPNEXT in
  the core), copy / append, number <-> text, + joins (or adds texts that read as numbers), comparisons without case, truth,
  formula op 29 (a text), storing into a variable (its own slot). Core: ovcall (m65ov.s) + txcall (m65expr.s); evalexpr
  sends ops with a text to overlay 4; CALC / IFX / SAYF use it; the "textvars" start as "".
- b926: overlay 4 + formula ops 30-34: arrays and grids as values, array[i], grid[x, y] (cells in bank 5: CELLV $53800,
  CELLT $54800; LISTN / GCOLS / GROWS / GBASE / GTOP in the core), and the 22 functions (length rows cols contains indexof
  upper lower trim part left right replace join text number sum average sqrt pow min max).
- b927: overlays written back on every swap (their variables live on); txhelp.s / txeq.s shared by overlays 4 and 5 (each
  its own copy). Overlay 5 = INPUT (op 41, MODE 17: typing, PETSCII letters as ASCII) and LIST (op 42: all 14 array
  commands - create set get add insert remove-at remove-equal length find reorder fill clear copy statistic). FIXED: ovload
  clobbered T3; data handed between overlays must live in the core (FNCODE). Test log: DBGN / DBGL (ops with bit 7, functions).
- b928: overlay 5 + GRID (op 43: create set get fill size resize find line->array array->line from-map to-map; the pool
  packed when full). Test: xemurun.ps1 in the job's tmp presses xemu's "Silent ignore all" on a stop and says so.
- b929: formula op 35 (the game's of whom: hp maxhp x y gold food hour minute day partysize isdead inparty name facing stat
  items floorof combat mapname self x / y), op 36 (game conditions: "happened" through the history with its minutes; worn,
  sees, killed (but the Avatar's), levers, open doors, last ok: bytes read, false - with their systems; gender: their own),
  op 28 (vehicles: false till their port). Core: gamenow (the history records the minute), the start hour and party size.
- b930: THE VERBS (overlay 6; verbs.s / talk.s TalkAt). L G U T keys (either case) -> "Look-" etc. and a frame cursor in the
  keyword colour (MODE 4; cursor keys within the view, Return / Space pick, Escape / RUN-STOP give up). Look: the Avatar /
  a character / the topmost thing / the tile's own name (TFLAGS + TILEN + tile x 2), "You see {0}.". Get: portable, beside
  -> carried, Pick Up + Have events queued and run, "{1} gets {0}.". Use: an event there with a Use page runs; a door beside
  opens / shuts ("Locked."). Talk: the character's talk (talks part: count, offsets, name, code) runs; asleep / hostile: "No
  response."; none: word 3. TODO with their systems: containers, books, lights, levers, vehicles, kits, own events, money,
  weight, stacks, Move, Attack, Drop, Cast, the grid (Tab).
- b931: OWN EVENTS (core m65own.s; ownev.s): objevqueue (the "objevents" table: name -> code; SELFREC = the thing),
  charevqueue ("charevents": map, place -> code), queued with QALL 2 (QX / QY the code), runown, codeat (GAME.DAT's Codes).
  Fired by Use (a thing's / a character's T_USED 12) and Get (T_PICK 8). Proven: the demo's cannon - "The cannon is empty...".
  TODO: By Hit / Death / Ailment, Use On (T_USEON), Always probes for characters, equip events.
- b932: SAFETY NET - an op or EXT command not ported yet is STEPPED OVER by its length (m65talk.s opskip / OPLEN, m65ext.s
  extskip / EXTLEN / HUDLEN, skipexpr: a formula's length), so a game's events go on instead of stopping. (When one is
  ported its dispatcher entry takes over.) Lengths from Engine/AppleIIgsTalk.cs's layouts and the IIgs's ext.s.
- b933: MAPS (core m65maps.s; maps.s): MAPTAB (24 bytes a map: size, start, cells, characters, events), map 0 from GAME.DAT,
  map n worked out from MAP.n in the attic (MAPS32 + (n - 1) x $30000 - the editor now places each MAP.n by its number) and
  kept as left. MAP op: changemap (cells, people, events, CURBITS) + newmapevents; whorec finds characters on any map; the
  objects' checks compare CURBITS. Proven: Change Map to the demo's map 1 (32 x 32, start 16,16). TODO: floors / stairs,
  schedules per map, the disk-swap split screen (all on one disk so far).
- b934: MORE DISKS + THE DISK SWAP SCREEN. Engine Mega65Disk.BuildSet: data too big for one D81 goes on to disks 2..8 (from
  track 1 sector 0, the same key; "<name> 2.d81" beside the first); the player's $3054 table: how many more, each one's
  sectors and first 4 bytes. m65swap.s: when disk n's sectors are read and more data is to come, the player's own screen
  (video, palette, font from INFO / GAME.DAT - the ROM's CHROUT crashed: its zero page is ours) shows the game's swap
  picture (M2Swap $8150000, 256 colours), its words at their place and colour ({0} the game's name, {2} the number) and its
  animation's frames (M2SwapFrames $8160000, cropped to the screen) in turn; a key: the disk's first sector checked, then
  the loading goes on. Floors: maps after the worlds; stairs / ladders compile to MAP ops - nothing more needed.
  Test: SANDCASTLE_M65_DISKROOM (sectors a disk). NOT YET TESTED: a real swap to disk 2 in xemu (needs its menu).
- b935: overlay 7 = missiles and harm: EXT 60 FIRE (from who or this object; shotline - the 3-square band, solid things and
  Blocks Missiles tiles stop it; fly - the missile drawn square by square), harmwho, hurt (told: barely / lightly / heavily /
  critically / killed), dies (a character dead, off the map, Killed in the history, its By Death event; the Avatar: press a
  key). Entry +3 hurt for other overlays. Proven: a cannonball kills the demo's Green Slime ("Green Slime killed!").
  TODO with combat: blood, bodies, rising again, withstanding death, experience, the party in the band.
- b936: overlay 8 = the HUD's live pieces (hudlive.s): the "live" mark (GAME.DAT's panels + pieces); every piece on the HUD
  itself drawn (a picture, or a Label's words in its colour) as the HUD commands left it (core LVHIDE / LVSPR / LVX / LVY /
  LVTXTOWN / LVTXT); EXT 46 HUD 0 show / hide / toggle, 1 picture, 2 words, 3 move (its old place given back from the HUD's
  picture, M2Hud). Core hudall = hudback + the pieces (livedraw after textinit at the start). Custom panels (4-6): stepped
  over, with their port. NOT TESTED with real pieces (the demo has none). FIX: overlays 8+ (ovaddr).
- b937: overlay 9 = people: EXT 15 LOOK (LKTAB in the core; the Avatar drawn from AVREC + 4 while LKAV), 16 NAME (the
  Avatar's: AVNAMEN - avname uses it), 17 RES (heal fully; resurrect where it fell or at the spot - bodies with their port).
  Core readwho2 / readwhoz: an EXT command's who is at TALKW + 2. Proven: Change Name -> "I am Rowena." / Look-Rowena.
- b938: overlay 10 = things carried and inside: objat, ctholder (an object's owner through the bags holding it), tcbox (a
  container at a square), EXT 23 COUNT (the one / the party - the Avatar till the party / a container), 24 INSIDE (in a bag
  of that name; remove). Proven: two plates given, "Plates: 2". 25 CHARGES / 26 EQUIPPED / 27 SETBOX next.
- b939: overlay 10 + EXT 27 SETBOX (empty, fill with spare slots), 28 AREAFIND / 29 AREADEL (arcentre: who / a spot / this
  object; lit lights only), 31 FINDTHING (nearest to someone / a spot, on top at a spot; a body: with the bodies' port),
  32 THINGINFO (x, y, floor, its name as a text - overlay 4's +45 fartotemp). Proven: "plate at 51,27" / "1 near".
- b940: overlay 11 = the screen's effects: EXT 9 SHAKE (the whole picture moved each way: VIC-IV TEXTXPOS $D04C; the sound
  with the sounds' port), 10 FADE (16 dithered steps; out: DSHOLD - the core's drawview covers the view again), 11 FLASH
  (covered, then back - before the event goes on, unlike the IIgs). Core: tick (a frame: $D011 bit 7), viewfill (DMA).
- b941: overlay 11 + EXT 3 ANIM (at a cell or over a character; its frames round again for its ticks - played before the
  event goes on: the game's clock and background animations come with the people's port) and EXT 1 POSE (the frames in
  place of its look - the Avatar through LKAV - for its ticks, then its own look). Proven: an animation, then "Played.".
  TODO: a real-time clock in the main loop (the IIgs's ClockRun: animations, people, lights, day / night).
- b942: THE CLOCK AND THE PEOPLE. Core idle (main loop, no key): frames counted ($D011 bit 7 falling); 25 frames - everyone's
  turn (overlay 12 worldturn; drawn again if anyone moved); 250 frames - a game minute (addminute); every 3 hours - the
  schedules (overlay 12 applysch; also at the start and on a new map). Overlay 12 (schedule.s): applysch (the period's entry:
  activity +50, spot +52 +54, key +56; map 0's from GAME.DAT, another's after its events in MAP.n), schstep (to its spot;
  stand / wander / sleep / pace / loiter), steptogoal (straight, else one way or the other), trystep (walkable, nothing
  solid, no one). Proven: 18 game minutes in ~93 s; walking unhurt. TODO: paths round things, work, hostile ones (combat),
  the party, animated tiles / background animations, lights burning down, the HUD's clock.
- b943: COMBAT (first). Overlay 7 +6 strike (combat.s Strike: "{1} attacks {0}.", the die 0..29 + combat - combat - 14, 1..Str/3
  + 1..weapon - 1..armour, the struck turns hostile, its By Hit event, the wound told, death) - from anywhere through the core's
  strikec with ATKP / DEFP. Overlay 12: hostile ones after the Avatar (within reach: a blow; within 8: a step its way), fighton
  (someone hostile within 8: the world waits for the Avatar's turns - the core's fightturn after each step and attack).
  The A key: Attack (overlay 6 attackpicked: someone within reach). Proven: Andrew vs the Green Slime - "critically wounded!",
  "Green Slime attacks Andrew. Missed!". TODO: missiles / ammo, the party's blows, Dexterity turn points, blood, bodies, exp.
- b944: EXPERIENCE. Overlay 7 strike: a kill - the victim's experience to the killer (Exult); the Avatar: overlay 1 +6 expgained
  (levels.s ExpGained: Rise by themselves - each level earned taken and told; else noticed once a level) and queuelevel (the
  levels part's "When someone earns a level" events - trigger 21 - queued as own events, their variables set: who's id (the
  Avatar's, or by name in the ids table), level now, earned, rose; {name}). Proven: the slime (1 HP, 500 exp) killed - Andrew's
  experience 500. TODO: bodies (bodies.s MakeBody), blood.
- b945: BODIES. Overlay 7 makebody (bodies.s MakeBody): the dead leave a body in a spare object slot where they fell - the
  bodies part's picture for its name (else its own look), a container (portable unless too heavy) named the body's name -
  holding all they carried (flags 256, in = the body's number); one with no body (flag 1) drops it all there. Proven: the
  slime killed - "Look-Body / You see Body." at its square. TODO: blood, knocked out (0 HP) before dead.
- b946: MOVE (the M key; overlay 6 movefirst / movetarget - verbs.s MapFirst / MapTarget): a thing beside the Avatar that can be
  taken, "Where?", then one square on from it (carried: within 5) - onto the Avatar (carried), into a container there (not
  locked, never into itself or what it holds), or onto walkable ground with nothing solid and no one ("{1} drops {0}." if it
  was carried or inside). Proven: the slime's body moved onto Andrew (carried); onto forest - "Not possible.". TODO: a
  member's (the party), By Pushed / Moved own events, the grid (Tab) for carried things.
- b947: THE CARRIED ITEMS GRID. INFO+1050: the HUD's grid x, y, columns, rows, cell (the editor). Overlay 8 +6 invdraw
  (inventory.s RefreshInventory): its cells back from the HUD picture (HUDFB, the framebuffer's order), then each thing the
  Avatar carries - its icon centred in the next cell, across then down; drawn with the HUD (overlay 8 +0) and after Get and
  Move. Proven: the slime's body carried - its icon in the first cell. TODO: fixed cells, worn slots, stack counts, an open
  bag, the grid's cursor (Tab, Drop, Look / Use / Move on carried things).
- b948: DROP (the D key; inventory.s StartDrop / InvKey / DropHere). Overlay 8 +9 startdrop ("Drop-", the grid's cursor - a
  frame round the cell; "nothing" if nothing is carried), +12 invkey (MODE 5: the cursor keys across / down, Return picks the
  thing - its name, "Where?" - DROPREC in the core; Escape gives up). Overlay 6 +15 mapcursor (the map's cursor, no word) and
  drophere (within 5, walkable, not the Avatar's, nothing solid / no one: on the map there, no one's; the map's Drop events
  and its own; "{1} drops {0}."). Proven: two plates given - one dropped south: "Andrew drops plate.", "You see plate.", the
  other still in the grid. TODO: stacks' "How many?", a line clear of walls, the throw's flight.
- b949: TAB INTO THE GRID (verbs.s CursorToGrid / GridVerb). Overlay 6: Tab with the map's cursor up (Look, Use, Move's first
  pick) - GVERB (core) and overlay 8 +15 gridcursor; +18 gridpicked: Look "You see {0}.", Use its own Use event (else "Not
  possible."), Move "Where?" and the map's cursor (movetarget: carried - within 5). Overlay 8 invkey: Tab back to the map's
  cursor, an empty cell "nothing / Not possible.". Proven: Look-plate (in the grid) "You see plate."; Move-plate onto the grass
  south "Andrew drops plate.". TODO: Use on bags (open in the grid), keys, weapons / armour (worn), food, lights, books.
- b950: CONTAINERS SEARCHED (verbs.s SearchSpill, Nuvie lookAtCursor). Overlay 6 searchspill: a container on the map beside
  the Avatar - Use (not locked: "Locked.") or Look - spills what is in it onto its square: "Searching here, you find {0}."
  (the names, ", " between) or "... nothing."; Look at any other thing beside: "Searching here, you find nothing.". Proven:
  the slime killed, a plate moved into its body ("Move-plate Where? Body"), "Use-Body / Searching here, you find plate.".
- b951: WORN THINGS (wear.s). A worn thing: carried with its slot code in the flags' top 4 bits (+7) - so Get and Move onto
  the Avatar now clear those bits (they hold the map for things on the ground). Overlay 8: the slots part (code, x, y each)
  - showworn (each slot's piece of the HUD back, its worn thing's icon); the grid's cursor goes on past the cells into the
  slots; wearuse (+18, from overlay 6's grid Use on a weapon / armour - Other's kind bits, not a $Dxxx special): readied in
  its slot (none: the right hand, else the left), what was there back to the pack - "{1} readies {0}."; worn - "{1} puts away
  {0}."; recalcgear (the Avatar's weapon damage and reach 1/2/4/8, armour = all worn armour's points); its On Equip / On
  Unequip (20 / 21). Fixed: slotxy kept its slot in T5, which part uses. Proven: the magic sword readied (weapon 20, its
  icon in the right hand), then put away (weapon 0). TODO: weights (Strength), two-handed rules, Move onto a slot.
- b952: THE EXT DISPATCH IS A TABLE (m65ext.s EXTOV / EXTEN: each sub-command's overlay and entry, $FF not ported - stepped
  over) in place of the chain of compares. EXT 0 EQUIP (overlay 8 +21 xtequip; ext.s XtEquip): Equip Item - one of the thing
  not worn yet readied in its own slot (what is there back to the pack); Unequip Item - the worn one back; anyone's (wornin
  looks at WOWN's things). Proven: a magic sword given then Equip Item - in the right hand, weapon 20; Count Items still
  "Plates: 2" through the table.
- b953: EXT 26 EQUIPPED (overlay 8 +24 xtequipped; ext.s XtEquipped): Get Equipped Item - what the one wears in that slot:
  its Object Editor id (by name in the list after; -1 nothing) into var, its name into namevar (a text - overlay 4 +45 / +9;
  kept apart from T3 / T4, which strof uses). Proven: "Held: magic sword id 13".
- b954: THE CAMERA. Core viewctr (main.s ViewCenter): CVX, CVY - the Avatar (CAMON 0), Move Camera's spot (1: CAMX / CAMY),
  the one Camera Follows (2: CAMREC, alive); drawview's corner from it, the Avatar drawn at its own cell (inview). Overlay 11
  +15 EXT 13 CAMERA (a cell at a time to x, y - back: to the Avatar, then follows it - ticks / steps each; the event waits),
  +18 EXT 14 CAMFOLLOW. Proven: Move Camera to start + (4, 3) over a second - the view there (53, 29), Andrew drawn off
  centre, "Camera moved.". Camera Follows: not tried (the demo's people stay put).
- b955: OVERLAY 13 - the world changed by events: EXT 63 TILE (Change Tile: this map's entry - the square's word, its marks
  kept), 7 BEHAV (Change Behavior: the activity where it stands, flag $0800 - the schedules pass it by - its own behaviour
  kept; $FF back to its schedule: overlay 12 applysch), 43 PORTRAIT (+12). Fixed: three map-size checks (overlays 7, 12, 13)
  compared only the low byte - a 256-wide map has 0 there, so people never stepped and Fire stopped at once. Proven: Change
  Tile east of Andrew (tile 60) - drawn, "Look-nothing". Change Behavior, Change Portrait: not tried.
- b956: Overlay 13 +9 EXT 61 RUNHERE (Run Event Here: the map event on the variables' square - $FFFF the party's - its
  trigger 9 pages queued, after this event), +12 EXT 58 VERB (Do Verb: PENDKEY - the core's getkey gives it first, once the
  event is over). Proven: Do Verb Look - "Look-Andrew / You see Andrew." after the event. Run Event Here: not tried.
- b957: EXT 47 FIGHT (overlay 12 +9 xtfight; ext.s XtFightCmd / FightTurn): FIGHTTAB - 8 pairs of owner codes; worldturn
  gives a fighter its turn first (fightturn: the target dead or gone - dropped; under 3 HP - it runs, else a blow in reach or
  a step toward it; the struck fights back - ftback). EXT 48 GIVETO (overlay 0 +48: the who's owner code into GOWN, then on
  as GIVE). NOT TRIED: the demo's first map has only one kind of character (CharacterId 2 x 5), so no two to set at each
  other; Give To to a character shows nowhere yet.
- b958: EXT 6 FOLLOW (overlay 12 +12 xtfollow; ext.s XtFollow / FlStep): FLTAB - 8 pairs of records (follower, leader); a
  follower keeps within 2 of its leader (the Avatar too), stepping toward it. EXT 5 TAKEC (overlay 13 +15 xttakec): the
  container at x, y on this map (locked: given up) - that many of the things of that name in it ($FFFF everything) carried
  by who; the grid again. Proven: Follow Character - the slime stayed within 2 of Andrew as he walked 4 south. Take From
  Container: not tried. TODO: walking up to the container first, weights; a new map's followers.
- b959: CHARGES. The core's table (m65ov.s CHGN / CHGOBJ / CHGLEFT - items.s ChgObj / ChgLeft, 64 things). Overlay 13 +18
  EXT 25 CHARGES (ext.s XtCharges): the first thing of that name the one carries (at the top of its bags - topholder): read,
  set or add (never below 0); a thing not counted yet has its special's own number (specrec: the specials part's record,
  byte 3) or 0. Proven: the magic sword - set 5, add 2, read: "Charges: 7". TODO: charges in the saves; missiles / wands
  using them.
- b960: BREAKING THINGS - overlay 14 (break.s): +0 attackthing (the A key on a thing within reach - overlay 6 hands it over in
  DROPREC), +3 EXT 2 ATKOBJ (Attack Object: blows half a second apart till it breaks, two minutes at most). breakhit: the
  breakables part's kind by name (10 bytes: name, hit points, defense, sound, flags), Strength / 3 blows less the defense
  ("No damage."), not breakable "No effect."; at 0 - Destroyed object (history), its By Destroy Item event (22), gone, a
  container's things out, "{0} breaks apart.". BRHP: 16 things' hit points. Fixed: brkind kept the name in T3 / T4, which part
  uses. Proven: a Mirror made beside Andrew - Attack: "Mirror breaks apart." (then grass); Attack Object the same; a plate
  "No effect.". TODO: Attack Object on Self / a variable's thing, walking up first; kegs, windows, kits; BRHP in the saves.
- b961: KEYS AND LOCKPICKS (keys.s). Overlay 6: grid Use on a key (flag 512) or lockpick (1024) - "On what?" and the map's
  cursor (VERB_KEY); its pick: a door or container beside - overlay 14 +6 keyon (DEFP the target, DROPREC the key): a key
  whose code fits (a door's +14, a container's +10) unlocks / locks ("Unlocked." / "Locked."), else "The key doesn't fit.";
  a lockpick on a locked one - Dexterity against its difficulty (50% +- 5% a point, 5..95%): "Unlocked." or the pick breaks;
  magically locked: "Not possible.". Overlay 14 +9 EXT 4 PICK (Picklock Door: the one's lockpicks one after another, 1.5 s
  apart, till unlocked). Proven: "Use-Key On what? Mirror / Not possible.". NOT TRIED: a fitting key, a lockpick, Picklock
  Door - the demo has no door and no locked container. TODO: EXT 65 (a variable's door), keychains.
- b962: NIGHT AND LIGHT - overlay 15 (look.s DarkCompute / DarkPaint / DarkLevel; U6Lighting.cs). The core: DKCHK (the
  daynight part's on, or Change Day/Night), drawview calls overlay 15 +0 at its end. darklevel (the hour in minutes against
  dawn / day / dusk / night: 0 day, 10 - step at dusk, 5 + step at dawn, 4 night; Change Day/Night's level till the hour is
  over); globes added into SHADE (GLOBEOFF / GLOBEDATA - the IIgs's tables): the Avatar's (a lit light carried: 8), each lit
  light on the map (2, or 3 if it reaches 3+); each cell under 4 dithered 2 x 2 in place (cellfb; 0 black). +3 EXT 12
  DAYNIGHT. Proven: Change Day/Night Evening - the view dark but a dithered globe round Andrew. NOTE: 16 overlays now (0-15)
  - the attic's room for them is full (OVLS + 16 x $2000 = INFO): the next ones go elsewhere. TODO: caves, worn magic
  light, the Light spell, line of sight.
- b963: A SECOND ROOM FOR OVERLAYS: 16-31 at OVLS2 $8060000 (m65ov.s ovaddr; the editor's M2Ovl2 - overlays.bin split at
  128 KB). LIGHTS - overlay 16 (look.s ToggleLight, floor.s BurnMinute / BurnLeft / LightNamed, ext.s XtLight): +0 burnminute
  (each game minute - the core's idle: lit lights with burn minutes in the lights part burn down; at 0 spent: "{0} has burnt
  out." if the Avatar's, history, its stay event), +3 EXT 38 LIGHT (light / out / switch / burn out / fresh / set minutes /
  read minutes, lit, spent), +6 togglelight (Use on a light - on the map beside, or carried: held in a free hand first, "no
  free hand"; lit / put out, history). Proven: a Torch made beside Andrew at night - "Use-Torch": lit, its globe in the dark.
  TODO: EXT 38 on a variable's thing; BNTAB in the saves.
- b964: MAGIC - overlay 17 (magic.s): the C key - "Cast-", a spellbook readied in a hand (Other $Cxxx: its book), the
  syllables typed (MODE 9 - each letter shown as its word), Return: in the book (the books part; bit 15 - only what is
  learned: LEARNT), the circle (level), the magic points (C_MANA 30), the reagents (counted, then taken); its words said; a
  target - "On whom?" and the map's cursor (overlay 6 hands the pick back: +6 castat, KIND / DEFP); effects Heal ("{1} has
  healed."), Restore Mana, Damage (overlay 7 hurt; no target - the hostile ones within its radius), Sleep / Paralyze, Awaken /
  Cure, Light (LIGHTLEFT: the core counts it down a step at a time, overlay 15 lights the Avatar's globe). +9 EXT 34 LEARN.
  Proven (a test copy whose plate is a spellbook with In Mani - Heal 4): "Cast-In Mani / In Mani / Andrew has healed.", HP
  6 -> 10; with no book "No spellbook is readied.". TODO: ailments, summons, fields, the other spell systems (fetishes,
  events), After Cast, EXT 35 CAST, wands / scrolls / potions; LEARNT in the saves.
- b965: Overlay 17 +12 EXT 35 CAST (spellsys.s XtCastCmd): the spellbook system's checks and costs refused quietly (level,
  magic points, reagents), another system's own magic points if it asks (the spellsys part's word 5); its words said; on
  who ($FFFF: the Avatar itself, or the hostile ones round it for damage). Proven: Cast Spell Heal from an event - "In Mani
  / Andrew has healed.", HP 6 -> 10.
- b966: EXT 57 ASKDIR (overlay 13 +21 / +24; cmds2.s XtAskDir / AskDirKey): the event waits (MODE 22 - the core hands the key
  to overlay 13) for a cursor key (Escape: on, nothing set); the square that way from the party into xvar / yvar, the word
  ("North" ...) shown and into dirvar - a text through FMTBUF (the core's: overlay 4 reads it), the topmost thing there's
  number (-1 none) into thingvar; then the event goes on from its place. Proven: "Which way? / South / South at 49,27".
  TODO: "last command succeeded" (need / Escape).
- b967: EXT 62 SELECT (overlay 8 +27; cmds2.s XtSelect / SelectPicked / SelectNone): the grid's cursor (GVERB 13); the thing
  picked - its name into textvar (through FMTBUF), its Object Editor id by name among the event's pairs (else -1) into idvar;
  Escape or an empty cell: "" and -1; then the event goes on from TPC + 7 + 4n. Proven: two plates, the first picked -
  "Picked plate id 44" (the editor's id 44).
- b968: Overlay 13: xtthing (ext.s XtThing / AoFind: the thing named N at x, y on this map, or $FFFD this object); +27 EXT 64
  MOVEF (Move Thing To the variables' square; free 1: not the Avatar's, nothing solid / no one, ground one can walk on);
  +30 EXT 33 COMBINE (n1 + n2 of the one's things - in bags too - used up, n3 of the made thing theirs in spare slots; else
  the missing line). Proven: two plates combined into a magic sword (the grid: one sword). Move Thing To: not tried.
- b969: Overlay 10 +21 EXT 30 AREAHURT (ext.s XtAreaHurt / ArOne; arcentre shared with Find / Delete In Area): everyone in
  the area but Who - the Avatar, then the map's characters - takes the amount through overlay 7's hurt (told, can kill);
  affects 1: Who's enemies; 2: only those with a rule for the type (the damage types' rules not ported - no one). Proven:
  Hurt In Area 5 round the Avatar (2 cells) - "Green Slime killed!", Andrew unhurt.
- b970: RESET STAT (ext.s StLogAdd / XtResetStat): overlay 0's STAT logs each change (STLOG: owner code, word, by how much -
  16, the oldest dropped); +48 EXT 36 RESETSTAT takes that stat's ($FF all) changes of the one back, newest first (never
  below 0). FIXED: EXT 48 GIVETO's table entry was +48 - overlay 0's xtgiveto is +45 (b957's Give To jumped past it).
  Proven: STR +3 (15) then Reset Stat Strength - 12 again, HP untouched.
- b971: BOOKS AND SIGNS - overlay 18 (read.s ReadText, ext.s XtBookText): Use on a book or sign (Other: kind 3, slot 0 - its
  text's number) beside or carried reads it - its text's code (the texts part) run as a talk, a screenful at a time; none:
  "There is nothing written."; +3 EXT 39 BOOKTEXT (this book's / every book reading text old: text new). The editor (IIgs and
  MEGA65): a book given by Give Item / Create Object now carries its text (it was $FFFF: unreadable). Proven: the lost note
  given, Use in the grid - "Scribbled on the note something catches your eyes, 'If you find this key...'".
- b972: op 19 SCHED (overlay 13 +33; cmds.s OpSched): Change Schedule - a map's character does that activity where it stands
  (key 0: kept till the next period; behaviour 2), $FF back to its schedule now (overlay 12). NOT TRIED: the demo's living
  characters are all hostile slimes (flags 3) - with one within 8 the world waits for the Avatar's turns (as the IIgs), so
  none walks by schedule; the rest are dead (0x8007).
- b973: op 45 ACT - overlay 19 (acts.s): 0 Walk To Location (the Avatar straight / one way or the other through mayenter;
  anyone else a step at a time through overlay 12 +15 actstep - DROPREC, ACTGX / ACTGY in the core; 3 times blocked or 80
  steps: given up), 1 Turn To Face, 2 Pickup Item (walks up first; carried, its owner's), 3 Drop Item, 4 Open Door (walks up
  first), 5 Sit, 6 Stand, 7 Attack (hostile), 8 Change Pose Sleeping. Proven: Walk To Location (start + 3 south) - the Avatar
  from 49,26 to 49,29. TODO: 9-12 (pets' Call / Order / Sniff), "last command succeeded".
- b974: AILMENTS - overlay 20 (ailments.s): AILTAB (10 ailing x 24 bytes: who - its record, bits, their times in half
  seconds); ailon (its time; its own By Ailment event; asleep / paralyzed - flag 16; charmed - not hostile, remembered),
  ailoff / undo, +0 ailrun (each half second - the core's idle: the times count down; poison - a hurt of 0..2 every 10-20 s
  through overlay 7), +3 op 28 AIL (Change State / Modify Ailments), +6 ailspell (magic's Poison, Cure, Curse, Remove Curse,
  Protection, Invisibility, Sleep, Paralyze, Awaken, Cure Paralysis, Charm - "You are ..." for the Avatar; overlay 17 asks
  through EFK). Proven: Modify Ailments - the Avatar poisoned: hurts told ("Andrew critically wounded!"), HP 12 -> 1. TODO:
  cursed / protected in blows, invisible unseen, fear, withstand death; AILTAB in the saves.
- b975: FACTIONS - overlay 21 (fac.s): the factions part copied in on first use (the Avatar's faction; bands - end, attacks;
  factions - id, relationship to the Avatar's; characters - name, faction) and kept; op 46 FAC: Change Faction (a character
  into another, everyone of that name refreshed) / Change Faction Relationship (set / add / take away, 0-100 - everyone of
  the faction on the map hostile or friendly by its band). Proven: the slimes' faction (2) set to 80 - the slime beside
  Andrew friendly, so the world goes on; with Change Schedule Pace north-south it paced (b972's schedules shown working at
  last). TODO: EXT 49 FACREL (factions at war - facwar.s); the factions in the saves.
- b976: THE PARTY - overlay 22 (party.s): op 8 PARTY (map place join; $FFFF the one talked to - overlay 6 keeps TALKER):
  Join copies the character's 64 bytes into PARTYT (bank 5 $56000, 8 at most; +58 its map, +60 its place; not hostile, not
  asleep), its map record gone (4 + 8); "The party is full" by PARTYMAX; Leave copies them back (here, or at its home on
  another map) and the ones after move up; +3 placeparty (each member on a free cell round the Avatar - a new map). The core:
  followparty (each member to the cell the one before left, facing that way), drawchars draws the members after the
  characters. Proven: a (friendly) slime joined - PARTYN 1; Andrew walked 3 south, the slime behind him (49,28 / 49,29).
  TODO: the members' blows in fights, foes going for the nearest of the party, a member's cell blocking others, 0-9 views,
  solo mode, the party in the saves.
- b977: THE PARTY IN FIGHTS (party.s NearestFoe / PartyTurn) - overlay 12: a hostile one goes for the nearest of the Avatar
  and the living members (nearestfoe: DEFP, where, how far); after everyone's turn each member (alive, awake) strikes a
  hostile one within its reach (partyturn - overlay 7's strike). NOT TRIED: the demo's living characters are one kind (the
  Green Slime) and its faction flips them all at once, so no hostile one beside a member could be set up.
- b978: REST - overlay 23 (stats.s StartRest / RestKey / GuardKey / DoRest): R - foes within 8 "not while foes are near",
  others within 5 refused; "How many hours?" 0-9 (MODE 8); a party - who guards (MODE 15); mealtime (each eats one food -
  Other $C4xx, their own then anyone's in the party; "{1} has food." / "has no food."), the guard stands, the hours go by
  (DAY on, the schedules), the fed (not the guard) heal once every 12 hours. Proven: "Rest / How many hours? 3 / Mealtime! /
  Andrew has no food." - 6:00 to 9:00, no healing unfed. TODO: food's effects, the levelling's rest events, beds (EXT 8 Sleep
  On Bed, Use on a bed), solo mode.
- b979: FOOD (ailments.s EatIt / EatTake): Use on food (Other $C4xx) in the grid - overlay 23 +9 eatuse: "You eat the food.",
  eaten, its effects' spell (Other's low bits - 1; FOODSP in the core is overlay 17's SPNUM) through overlay 17 +15 spellon.
  The grid's Use checks food before weapons (its bits 10-13 would read as a slot). Proven: Stale Bread given - "Use-Stale
  Bread / You eat the food.". TODO: stacks (one off the count).
- b980: BEDS (bed.s BedUse / XtBedCmd) - overlay 23: bedrec (Other $Dxxx - the specials part's record, kind 12); +12 EXT 8
  BED (Sleep On Bed: the nearest bed on the map), +15 usebed (Use in play on a special - overlay 6 asks it first: a bed that
  asks rests as R; a bedroll; carried - "put it down first"; foes near - no). Sleep On Bed / a bedroll: its question ($FFFF:
  "How many hours?") or own hours / till dawn, a key waited for (0-9; 0 its cancel line), fewest / most, then the rest with no
  guard - the event goes on after. Proven: Sleep On Bed - the bed's question "... wilt thou sleep?", 2 - mealtime, 6:00 to
  8:00, the event on ("Camera moved."). TODO: walking up to the bed first (acts.s AcBeside), the sleeper looks.
- b981: EXT 65 PICKV (overlay 14 +12: the door whose number a variable holds - on into Picklock's code, 8 bytes; Picklock's
  length now PKLEN), EXT 53 CAVE (overlay 13 +36: the SAY after it left out when who - not the Avatar - isn't a living member),
  EXT 59 WIND (overlay 13 +39: kept - the HUD's wind with the weather's port). NOT TRIED: no door, no cave in the demo.
- b982: SHOPS - overlay 0: +51 op 31 HAGGLE (haggle.s - Serpent Isle's ShopHaggle.Offer: the offer typed - MODE 14, +54
  hagglekey; at / above the asking price: the asking price; below the lowest: refused; else half way rounded up; within one:
  the offer; out of tries: his last price; the five strings with {0} - the core's new fillfmtp takes any string), +57 op 47
  XCHG (Exchange Currency: from one purse, rate 8.8 into another). NOT TRIED: no shop that haggles, no second currency in the
  demo.
- b983: op 44 CTL (cmds.s OpCtl) in the core: Cinema Mode on / off (CINON - off again when the event's code ends), Forbid /
  Allow Controls (CTLOFF), combat mode forbidden / allowed (CBOFF - with combat mode's port), keys forbidden / allowed
  (KYOFF: only the arrows walk); the main loop honours them. Walking and Look checked unchanged; the modes not tried.
- b984: SOUNDS - the editor packs the game's sounds into the attic at $8780000 (512 KB at most, past the 16 maps: a count,
  then offset / length / the audio DMA's step = rate x 2^24 / 40.5 MHz; 38 KB a sound). Overlay 24: +0 op 6 PLAY (the sound
  copied by DMA into chip RAM $56400 - the audio DMA reads only there - and played on channels 0 and 2, 8-bit unsigned, at
  the event's volume; documented registers $D711, $D720-$D75F), +3 EXT 37 STOPSND, +6 playsnd. The loader's section table
  now 32 (the maps alone can be 16; the editor warns past it). TRIED: a test tone's samples land in the buffer exactly and
  the event goes on; heard: not yet (xemu's sound not checked by ear).
- b985: MUSIC - overlay 24: +9 op 33 MUSIC (song, loop, volume; stop with $FFFF - the fade: at once for now), +12 op 34 VOLUME
  (the music's and the sounds' shares, two formulas 0-100), +15 op 35 RESUME (the event's music stops). Sound effects now 12 KB
  at $56400 on channels 0 / 2, music 26 KB at $59400 on channels 1 / 3 (looping: the channel's loop bit) - both play at once.
  TRIED: a looping test tune lands in the music buffer, the event goes on. TODO: the map's ambient sounds, combat music, fades.
- b986: WEATHER - overlay 25 (weather.s): each map's own on arrival (M_WEATHER's entries), rain / storm streaks slanting with
  the wind, snow and hail dots (the palette's nearest pale blue and white, found once from INFO + 16), drops moved each 7
  frames while walking and drawn after the night's shading (the core's drawview: WXON), each game hour it may turn (its
  chance: clear, or the map's own at 20-100), +9 op 36 WEATHER (kind, strength or a variable's, clouds). TRIED: Change
  Weather storm 100 - streaks over the view; snow - flakes. TODO: lightning and thunder, cloud shadows, the overcast, the
  rain sound, roofs and Caves.
- b987: VEHICLES - overlay 26 (vehicles.s, all of it): +0 Use on a piece (ov6 asks before the bed: the controls or the
  driver's seat - the deed carried, taken / let go, a flier lands only on clear dry ground), +3 the arrows while driving
  (the core's .try: DRVV - turning first round its middle, then a cell at its speed counted in FRAMES; everything aboard -
  things, characters, members, the Avatar - moved or turned with it; land / sea / air ground checked with solidat), +6 each
  7 frames (stopped rolling after half a second; Travel Vehicle a side at a time), +9 op 37 (drive, stop, speed, travel);
  wheels' moving looks; start / moving (looping) / stop sounds through overlay 24's new +18 / +21; the formulas' op 28 (a
  vehicle travelling). NOT TRIED: no vehicle in the test copies. Checked: Use on a torch still passes through to it.
- b988: FACTIONS AT WAR (facwar.s) - overlay 21: +3 EXT 49 FACREL (how one faction thinks of another: set / add / take away,
  0-100, FWOV), +6 the scan each other world turn from the idle loop (each character within 10 of the Avatar, awake and
  alive, looks within 6 for one whose faction its own thinks badly enough of - its band attacks - and fights it). The fight
  table moved into the core (m65ov.s) so overlay 21 starts fights as Fight does. GAME.DAT's facwar part has a mark now
  ("facwar", 58 - the IIgs writer's Marks too). TRIED: EXT 49 between factions 2 and 3, the event on ("War set."); the
  game ran on with the scan. A war itself: not tried (the demo's characters are all one name, so one faction).
- b989: EXT 42 HUDFRAME (overlay 11 +21): the HUD's other frames made by the editor (pack.ArgbHudAlts: the 24-bit pictures,
  their colours in the 256) packed at $8780000, 64 KB apart (4 at most; their count at INFO + 1060); the core's hudback copies
  HUDNOW's; the HUD and view drawn again. The sounds moved to $87C0000 (256 KB room now). TRIED: Change HUD Frame 1 - the
  HUD redrawn in the other frame, the event on; a test sound still lands exactly.
- b990: CHANGEABLE KEYS (actkeys.s) - the editor writes the maker's keys (System Settings > Ultima 6) as MEGA65 key codes at
  INFO + 1064 (29: 0 Ultima 6's); the core's keysinit / keyseff / mapkey (m65ov.s) turn a key pressed while walking into the
  fixed key of its action (a fixed key whose action moved: nothing). Overlay 13 +42 EXT 41 KEYS: Set Key (the IIgs's
  compiled code converted), Ask For Key (the next key from the MEGA65's queue; Cancel's key: no change), Get Key Name (as
  Windows' - "X", "Up Arrow" - into a text variable through the core's FMTBUF), Reset Keys. Kept till the game ends (with the
  saves' port: kept for good). Also: the formulas' op 28 was overlay 4's (always false) - now the vehicles' real answer; the
  core's copy from b987 removed (it never ran). TRIED: Set Key Look = X - X looks ("Look-Andrew"), L does nothing; Get Key
  Name - "Look is X".
- b991: CONVERSATION STYLE, part 1 (talkstyle.s) - overlay 13 +45 EXT 44 STYLE (its 21 bytes kept in the core: TSON...;
  colour slots through COLTAB); the core: the keywords' colour (kwcolnow, from saytext), the replies as a list ("1. name" -
  listreplies at ASK), its keys (listkey before talkkey: 1-9 pick - Both: only with nothing typed; list only: Enter the first,
  other keys nothing). TRIED: style list + keyword colour - "1. name / 2. job", 2 picked "job" ("Job picked."), keywords in
  the style's colour. Part 2 (next): the words' own box over the screen, the portrait inside it or none.
- b992: CONVERSATION STYLE, part 2 + THE TALKER'S PORTRAIT - overlay 27: +0 a talk begins (talk.s ShowTalker: the portrait in
  the HUD's Portrait - INFO + 1120, the editor's PortraitRect - unless the style puts it in the box or nowhere), +3 the box
  (talkstyle.s OpenBox: its colour, picture, the portrait inside on the left, the words' colour; the text area its inside -
  boxcheck from SAY / ASK in a talk), +6 the talk's end (CloseBox: the text area back, the box's and portrait's places the HUD's
  picture again - HUDNOW's - then the view). The text area's scroll fills its last line with the box's colour in a box, and
  takes HUDNOW's picture (b989's slip: always the HUD's own). FIXED: Talk with a character's own conversation never found it
  - the talk's number was kept in T3 / T4, which part overwrites (overlay 6 TKNO now). TRIED: a slime with a talk - "Talk-Green
  Slime", the box with the words and "1. name / 2. job"; 1 picked - the box gone, the HUD, view and text area back.
- b993: CUSTOM HUD PANELS (hudlive.s) - the editor packs each custom panel's picture (pack.ArgbPanelPictures, in the 256) at
  $8080000, 64 KB apart (8 at most), rows of MEGA65 colours. The core keeps the panels (PNN, places, keys as MEGA65 codes, open
  at the start, Show / Hide's state, key off) and pnisopen / pnany; overlay 28: +0 the open panels drawn (from livedraw, before
  the pieces, and after each drawview - a panel over the view), +3 a panel's key while walking (before mapkey; not while the
  controls are off), +6 EXT 46 4 PANEL / 5 KEY (overlay 8 hands them on), +9 the panels read at the start. Overlay 8's pieces in
  a panel drawn while it is open. NOT TRIED: no custom panel in the demo. Checked: keys and walking unchanged (X looks, down
  walks). EXT 46 6 (HUD Panel: the portrait-and-stats view): with that view's port, next.
- b994: THE PORTRAIT VIEW (inventory.s ToggleView / DrawPanel, party.s ViewMember / MemberOver, stats.s DrawLiveStats) - the
  editor writes the panel's place (INFO + 1128), the name's (+ 1136), the view's picture (rows, $8000000 - pack.ArgbPortraitPanel)
  and marks its words ("panelwords", 59). Overlay 29: +0 the panel as its view is (the inventory: the HUD's picture there - HUDNOW's
  - the pieces, the grid; the portrait view: its picture, the Avatar's or a member's portrait and a member's name, its words with
  their live values "~A".."~Z"), +3 '*', +6 0-9 (whose), +9 EXT 46 6 HUD Panel, +12 the idle loop's check (the numbers shown
  changed: drawn again). Overlay 8's grid not drawn in the portrait view. TRIED: '*' - the portrait view with "STR 12 / DEX 8 /
  INT 15 / COM 9 / MAG 6 / Hits 12 / Mana 6 / Level 1". (Solo mode's 1-9: with its port.)
- b995: SOLO MODE (solo.s) - overlay 30: +0 1-9 (that member under the keys: the records swap - all but +58..+61 - and what
  they carry - owner $FFFF <-> $8000 | map x 64 | place; drawn with its record's sprite through LKAV, the Avatar's own look into
  its record; "Solo mode: name.") and 0 (party mode: the Avatar back, "Party mode."; not in solo: the portrait view), +3 / +6
  "Not in solo mode." (Talk - overlay 6's mapcursor, Enter Cave) / "!" (Rest - overlay 23), +9 off before a map change, +12 the
  moved member dies (the Avatar back, WP the member - overlay 7's dies). The core: SOLOON / SOLOCTL; no one follows in solo.
  TRIED: a slime joined, 1 - "Solo mode: Green Slime.", it walked two cells, Andrew stayed; 0 - "Party mode.", Andrew back
  at his place. (Combat modes: with combat mode's port; saving: with its.)
- b996: COMBAT MODE (combat.s ToggleCombat / PassTurn, solo.s NextCommander / MemberMoves) - the core's COMBATON: B on / off
  (overlay 30 +15: "Begin combat!" / "Break off combat!"; forbidden by Forbid Controls' combat: "Not possible."; forbidding it
  ends it), Space Pass (+18, then the world's turn), Attack starts it (overlay 6), Rest refused in it ("Not in combat mode!" -
  overlay 23), a fight is on while it is (overlay 12's fighton: the world waits for the Avatar's turns). The members by their
  combat modes (+56: FRONT, FLANK, BERSERK, ASSAULT - the most hit points - step toward their foe, REAR holds, RETREAT steps
  away; COMMAND: moved by the player - overlay 12 membermoves before a member strikes), after each turn the next Command
  member under the keys (+21, the core's fightturn). The test keys: 32 a pause only now (255), SP a real Space. TRIED: B,
  Space, B - "Begin combat!", "Pass", "Break off combat!". (Combat music: with the music's port of the combat cues.)
- b997: Set Combat Mode (STAT word 20 - +56) no longer stepped over (overlay 0). whorec (m65who.s) finds a member's party record
  first (PARTYT by +58 / +60 - talk.s FindMember), so every command naming a member changes the party's record, not the map's
  old copy. TRIED: a slime joined, Set Combat Mode Retreat - its party record's +56 is 4.
- b998: THE TITLE MENU (title.s) - overlay 31 (the last slot: the next overlay needs a third block): the game starts at the title
  (over the title picture - the editor's, $8010000 in the framebuffer's order, the "title" mark 60; none: black): Introduction
  (only with intro commands - run as an event, then the title again), Create New Character, Acknowledgments (any key back),
  Journey Onward (with the saves' port). Up / Down / Return; Escape or Q quits (the MEGA65 starts again); a title made as a HUD:
  its buttons (looks, Return presses: its event, then +9 EXT 50 Title Menu Action's). The Avatar's death: a key - the title. A new
  game after one was played: a note in the attic ($801FFF0 = $A5), the MEGA65 starts again and the title starts the game at once.
  GAME 4 / 5 (Return To Title, the title in play - Escape back). The portrait panel's picture now 64 KB at most. TRIED: the title
  (Introduction, Create New Character, Acknowledgments); Return - the game and its opening event; Up, Return - the Introduction
  runs. Also RESUME.md at the repository's top: where to resume after any interruption.
- b999: A THIRD OVERLAY ROOM - overlays 32-39 at $8050000 (OVLS3; ovaddr; the editor's M2Ovl3 - overlays.bin split in three).
  PLAY ANIMATION SCENE (anim.s) - overlay 32: +0 EXT 54 ANIM: the editor packs the scenes after GAME.DAT (64 KB aligned, their
  place at INFO + 1144; a count, offsets, then each scene: frames of ticks / sound / runs - a run is a framebuffer offset, a
  length and the bytes that differ from the frame before, in the MEGA65's colours); each run one DMA copy, its sound (overlay 24
  +18), its ticks x 5 / 6 frames, a key skips it (if so); then the HUD and the view again. TRIED: a 9-frame scene in the Game
  View - the event went on after it ("Camera moved."), the screen back; the frames themselves not seen (under a second).
- b1000: PEER AND WIZARD EYE (eye.s) - overlay 33: +0 EXT 55 MAPVIEW (the land drawn small over the Game View - each square its
  tile's middle pixel, at least 2 x 2; the whole map or Peer's square round the party; the party in the brightest colour; a key
  puts it away), +3 EXT 56 EYE (the camera held on an eye - CAMON, lit; MODE 20: the arrows move it, never past its range; each a
  move; Escape or the last move: the view back, the event on), +6 its keys, +9 / +12 for the spells (with magic's port of their
  effects). TRIED: Show Map View (the whole map) - drawn; Wizard Eye range 20, 3 moves - three moves right (49 -> 52), shut, the
  event went on ("Camera moved."). (The 256-wide map: its width's low byte 0 - checked by the high byte first, as b955.)
- b1001: SAVING AND LOADING (the user's design, 2026-12-23) - overlay 34. A saved-game disk of its own (drive 8 - swap the floppies -
  or 9: asked), in Sandcastle's own filesystem, every block encrypted with the game disk's key: 1/0 the header ("SANDCASTLE SAVE ",
  the key, its state, the image's length, its regions), 1/1-1/16 the checksums, the image from 1/17 (track 40 the DOS's). A disk
  that isn't one: asked (Y/N), "Formatting..." (CBM DOS's N0: through the KERNAL - the channels opened again after: formatting
  closes them, "70 NO CHANNEL" otherwise), then the header. Saving is the user's transaction: 1 requested (every overlay's state
  in its place, solo mode off, the disk asked for and checked / prepared); 2 a 40-second preparation (the image built in the attic
  - INFO + 1148, 512 KB past the last map, the editor's - the core, bank 5's data, the three overlay rooms, the objects, every
  map's characters; each block's checksum; the blocks allocated; the drive's header read every 128 frames); 3 the write (the
  header "being written" first, the checksums, the image); 4 every block read back and checked (a bad one written again once);
  5 the header marked saved and read back - only then "Game saved." Loading (Ctrl+R, GAME 3, Journey Onward - a game played
  already: the MEGA65 starts again with the note $A6, then loads): every block read into the image and checked (a damaged save
  changes nothing), then each region into its place, the core last, the stack begun again, into the loop. Ctrl+S, GAME 2. A
  disk error: the drive's LED flashes ($D080 bit 6, the idle loop) till the drive is used again (dopen); the orange border too
  behind DSKBORDER (plan Z, off). A save belongs to the game disk that made it (its key: each disk build a new one). TRIED: a
  blank disk in drive 9 - Ctrl+S, 9, Y: "Formatting...", the 40 seconds, written (1500 image blocks + 17), checked, "Game
  saved."; the disk's blocks unreadable (encrypted); save, two steps, Ctrl+R, 9 - "Thy journey continues.", Andrew back where
  he saved. The LED's flashing: not seen (xemu shows it only with -driveled).
- b1002: "LAST COMMAND SUCCEEDED" (hist.s LastOk) - the core's LASTOK (1 at the start): every EXT command but HIST and op 45 ACT set
  it, their failures clear it (as the IIgs's: Ask Direction's Escape or a thing needed and none there - its need byte read now;
  Change Tile off the map; Move Object not moved; Take From Container's locked one; Picklock - only an unlock; ACT stuck; Play
  Animation Scene with no such scene); the formulas' game condition (overlay 4 gclastok) reads it - it was always false. NOT
  TRIED (the demo's opening event sets it back with its later commands).
- b1003: Light Control on a variable's thing (name $FFFE: the object whose number the variable in x's word holds - on this map,
  not carried or gone; ext.s ThingOfVar) - overlay 16. The Peer and Wizard Eye spells (effects 44, 45 - spells2.s EPeer / EEye):
  overlay 17 calls overlay 33's +9 / +12. NOT TRIED (no such light or spell in the demo).
- b1004: PATH FINDING (path.s) - overlay 35: a breadth-first search over a 64 x 64 window round the walker and its goal when
  stepping straight doesn't work (overlay 12's steptogoal: its kept way first - pfollow; blocked straight, or in line and blocked
  - pstep, then the diagonals as the IIgs's); the way to the goal, else to the reachable cell nearest it; 8 ways kept (64 steps
  each), followed step by step - overlay 12's trystep takes each step (a step that can't be made: the way forgotten); ground that
  can't be walked and solid things stop a way (characters don't); at most 600 squares looked at; one search each 5 frames for
  all walkers; no way: the next 8 tries skip the search. The window's map (4 KB) in the overlay; the queue in the attic at the
  save's image room + $7E000. Overlay 35's entries keep $B0-$BF for their caller. The test keys' pause counts its frames now (as
  the idle loop would: the 5-frame limit). TRIED: a hostile slime behind the long hedge north of Andrew - searched; nothing
  nearer within 600 squares (the hedge is longer), so it stays, as on the IIgs. A way actually walked: not seen yet.
- b1005: SPECIAL THINGS, part 1 - overlay 36 (items.s, travel.s): a special's record (GAME.DAT's specials: count, offsets, size,
  the records); Use (on the map - overlay 6 before the bed; carried - the grid's Use) on 5 useable / 6 potion (its sound, its
  spell through overlay 17's new +18 - on the Avatar, or "On whom?" and castat, then +3 here: the thing spent; charges in the
  core's table, used up: gone or its used-up look; a potion leaves what it leaves), 7 sextant (degrees from the origin; no sky
  under a roof), 8 clock / sundial, 9 map (Peer / Wizard Eye - overlay 33 - or its picture over the view with a cross where the
  party is: shown, outdoors only, a sextant carried, its area), 10 keychain (as a key - RINGON: on the Avatar every key carried
  goes onto it, the core's RINGKEYS; on a door or chest - overlay 14's keyon - whichever key on it fits, "It's not on the
  keyring."). The under-a-roof check (look.s UnderRoof - objects with Other $FFFD). TRIED (the torch made each kind): sextant -
  "122 North, 143 West."; clock - " 6:00am"; Use on a torch unchanged. Wands, potions, maps, the keychain: not tried.
- b1006: SPECIAL THINGS, part 2 - overlay 37 (keg.s, window.s): powder kegs (Use lights the fuse - its lit look, fuse sound,
  "You light the fuse of {0}!"; the core's KGN, the idle loop runs overlay 37 +9 while fuses burn; burnt down: gone, its blast,
  everyone within reach hurt - the Avatar, the party, the map's characters - through overlay 7's hurt, breakable things struck
  through overlay 14's new +15, other kegs lit for a moment; struck - overlay 14's breakhit - it goes off if set so; a new map
  forgets the fuses), windows (Use opens / shuts the shutters: looks, sounds; broken - overlay 14 asks overlay 37 +3 - it stays
  with its broken look) and breakable glass (its shards where it stood). TRIED: the torch as a keg - "You light the fuse of
  Torch!", then "Torch explodes!", Andrew beside it hurt (killed). Windows, glass: not tried.
- b1007: LEVERS, SWITCHES, BUTTONS - overlay 38 (lever.s): GAME.DAT's levers copied into the overlay's own room the first
  time (so they're saved with the game); Use (overlay 6, after overlays 36, 37) flips one - its looks, on / off, its sound -
  and works its links: a door opens / shuts (unlocked), a light on / out, a linked lever flips (5 deep at most), a window's
  shutters or a keg lit (overlay 37's new +12), anything else its By Use event. Buttons spring back after their turns (the
  core's LVPRESS: each step runs overlay 38 +3). The "lever is on / off" condition (overlay 4's gclever, before always false)
  asks overlay 38 +6. TRIED (a lever placed SE of the start, linked to a shut gate S): without pulling it Andrew is blocked at
  row 26; after Use on the lever he walks through to row 27.
- b1008: A FOURTH OVERLAY ROOM (OVLS4 $82F0000, the last 64 KB before GAME.DAT - its own megabyte: ovaddr sets OVAM, ovload /
  ovsave use it; the save keeps the room; the editor's M2Ovl4, 48 overlays, the sprites' room 64 KB smaller). RIDING - overlay
  39 (ride.s): Use on a vehicle (with its deed, else its words - a code run by queueown) boards it - where it stood, gone from
  the map (16 + 32), its looks in the core (RIDELOOKS; the Avatar drawn in RIDELOOK - boarded for the way he faces, moving a
  moment after a step; unset - his own); the core's mayenter: land walking's rules, ocean water only with no one there,
  flight anywhere; the party aboard with him. Use on yourself: off beside it (walkable ground, not water, no one there), it
  stays facing his way. Saved with the core. TRIED (the torch as a vehicle): Use boarded it (Andrew on its square 50,27);
  Use on Andrew got him off at 50,28.
- b1009: LIQUIDS - overlay 40, the first in the fourth room (liquid.s): Use on a bucket / bottle - "On what?", the map's cursor
  (VERB 12; overlay 6 hands the pick over in DROPREC, the cell in NX / NY): the Avatar drinks (its spell through overlay 17;
  "No, thank thee." if it can't be drunk); a giver (a cow) is milked into it (milking.uc's words, its sound three times, its
  bark, 1 in 3 a member's "Don't we have a quest?"); anyone else doused and woken; another container - poured between them; a
  source (a well) fills it; a burning fuse (overlay 37's new +15) or a lit light put out if the liquid puts out fires; else
  spilt there (a spare object becomes the spill). What it holds is its look; used up when poured out (if set). TRIED (the
  torch as a bucket, from the fourth room): "On what? Andrew" - "The Torch is empty.".
- b1010: CRAFTING AND USE ON - overlay 41 (crafting.s, ownev.s): plants (Use harvests when ripe - by hand or the tool it needs;
  the produce where it grows, back a stage or taken whole leaving its soil; each game hour - the core's PLANTHR from
  addminute - every plant grows, By Grown 14), tools (Use: "On what?" - on a plant or station it works them, else the thing's
  By Tool Used 15), crafting stations (the first recipe the party has the ingredients and tool for: used up, the working look
  and sound, "You set to work on {0}..."; after its time - the core's JOBN, the idle loop - what it made on the station, "Made:
  {0}.", By Made Something 16; else its hint), instruments (a tune, "You play {0}."). USE ON (before: "Not possible."): a plain
  carried thing used - "On what?", the cursor (VERB 10) - fires someone's / a thing's By Use Item On (13), or the square's map
  event with an item page (EVITEM set for its ITEM kind-2 pages). TRIED (the torch as each): a plant without produce -
  "Nothing happens."; a tool - "On what? Andrew" - "Not possible.".
- b1011: STACKS (qty.s) - the counts in bank 5's free 4 KB (QTY32 $55000: a word an object, 0 = 1, 2048 objects - saved with
  the game), from GAME.DAT's stacks (a new mark "qty" - M_QTY 61 - before the digits' sprite) at the start; the count drawn
  under a thing in tiny digits on the map (drawobjects) and in the grid (overlay 8); eating takes one from a stack (overlay
  23's two eating places), the last one gone with it. TRIED: 5 Stale Bread placed east of the start - the table holds 5 (and
  the demo's own two stacks), the "5" drawn under it (Player/mega65/stacks.png). Not yet: a stack split when dropped or moved,
  stacks joined, the most a stack holds, the slot rules (two-handed things, ammo's slots) - and a shot taking one waits for
  ranged weapons (missile.s, not on the MEGA65 yet).
- b1012: WEIGHTS - in overlay 8 (weights.s, moves.s): weights by name in tenths of a stone (GAME.DAT's after the wrapping maps;
  a bag that weighs only itself); readying a weapon or armour checks the Avatar's worn weight against his Strength ("Too
  heavy!" - wearuse); the HUD's Weights piece ("E:3/23s I:9/46s" - a new mark "weights", M_WEIGHTS 62) drawn under the grid
  whenever it is (invdraw = the grid, then the piece). The MEGA65 shows only the Avatar's things, so only he is weighed. TRIED:
  the demo (no Weights piece) starts and draws as before. Not seen: the piece drawn, "Too heavy!" (the demo has neither).
- b1013: PETS (pets.s) - overlay 12's calm turn: behaviour 3 keeps near the Avatar (3 cells or more away: a step his way);
  overlay 19's ACT 9 Call Character (off the screen: put at the view's edge on its side, then it walks up beside him; a = 1
  it follows from then on), 10 Order On A Target (its prompt, the map's cursor - VERB 11, overlay 6 hands back what is there
  in DROPREC / PTKIND / NX, NY - Esc: no order; attack - up to it, blows till it is dead, 20 at most; fetch - takes it; go
  to), 11 / 12 Sniff And Lead (here: it walks to the character's place / the nearest thing of that name - the IIgs's leading
  the Avatar with its Sniffing look waits for pets part 2). TRIED: Call Character on the demo's Green Slime - it came round
  the hedge and stood beside Andrew (it is hostile in the demo, so it then attacks, as on the IIgs). Order, Sniff: not tried.
- b1014: ROOFS (look.s DrawRoofs): before, roofs (other $FFFD) were never drawn; now drawobjects notes this map's roofs and the
  view draws them last, over everything, unless the Avatar is under one (overlay 36 +12). FIX: the riding / plants / crafting /
  kegs checks of b1006-b1010 sat at the end of drawview (run only when the view was drawn, the riding one calling drawview
  from inside it) - moved into the idle loop. TRIED: the keg test again - the fuse burns down from the idle loop, "Torch
  explodes!". Roofs: not seen (the demo has none - new projects make roofs from solid tiles).
- b1015: GAME CONDITIONS (overlay 4, hist.s) - four that always answered "no": Is Wearing (who, the thing's name or any, worn /
  not worn - their carried things with a slot in the flags' top bits), Can See (on the screen; "sees the Avatar" - on the
  screen too: the MEGA65 has no line of sight yet), Was Killed (anyone - the history; the Avatar - dead now; someone - dead
  now, else the history), Is Open (a door on this map by name or any, open / shut; a bag's own: shut - no open bag in the
  MEGA65's grid). Not tried in the emulator (no events using them in the demo).
- b1016: MAKING A CHARACTER - EXT 45 SCENE 6-9, overlay 42 (scene.s; before, overlay 2 skipped them): 6 Scene Type Text (the
  prompt - LOGBUF - then the letters echoed as typed, Backspace writes the line again, Enter keeps them: a text into the
  variable through txhelp's storevar), 7 Scene Pick Picture (the picture at x, y, "< n / N >" - Left / Right, Enter or Space:
  its number into the variable, and Who's portrait if asked), 8 Set Gender (the core's GENTAB, by owner code; overlay 4's
  Gender condition looks there first), 9 Scene Distribute Points (Up / Down a stat, Right / Left a point, least .. most, Enter
  - spend: only with none left; the stats Who's, the points left into its variable). Shown in the text area (the IIgs's place
  on the scene: here the text area). TRIED: Type Text then "Hello {name}!" - typed "bob": "Name: bob", "Hello bob!". Pick
  Picture, Set Gender, Distribute Points: not tried.
- b1017: A THING FROM A VARIABLE (name $FFFE - Find Thing's): overlay 3's xtthing (Move Object, Delete Object, Change Object
  Look and the rest that find a thing by x y name) takes the object whose number the variable x holds, on this map - its own
  spot and name. FOUND MISSING: OBJECT KITS (kit.s - their pieces, bodies, $FFFC names, pushed / moved events) are not on the
  MEGA65 at all; neither are RANGED WEAPONS (missile.s). Not tried in the emulator.
- b1018: RANGED WEAPONS - overlay 43 (missile.s): every blow (overlay 7's strike) asks it first: further than a square, the
  missile flies across the view a square at a time - the Avatar's worn weapon's entry in GAME.DAT's Weapons (a new mark
  "weapons", M_WEAPONS 63: name, uses 1 ammo / 2 thrown / 3 charges, ammo family, missile sprite); ammo of its family ($C8xx)
  taken from what the party carries or a bag it carries (a stack one at a time - qtytake; none: "Out of ammo.", no blow);
  next to it a sling still needs its stones; a thrown weapon lands by the target; a character's own missile (+62). Drop: the
  thing flies to where it lands (DropFly). TRIED: a hand-to-hand attack still strikes ("Andrew attacks Green Slime." -
  "Green Slime killed!"). Shooting itself: not tried (the demo has no bow).
- b1019: KNOCKED OUT (bodies.s DefState / MendRun / UpCheck) - overlay 7's hurt keeps hit points signed: at 0 or below someone
  is knocked out ("{0} is knocked out!" - a character's flag 32, the Avatar's core AVDOWN), dead only below -(Strength / 3);
  every half minute (the idle loop, 1500 frames - overlay 7 +9) the knocked out (the Avatar, this map's characters, the
  members) get a point back 1 in 6, up again at 1 or more; while the Avatar is down keys do nothing and the world goes on
  (a turn every 25 frames). TRIED: the attack test still fights (both missed this run). Knocked out: not seen yet.
- b1020: DAMAGE TYPES AND GETTING BACK UP (tough.s) - overlay 43 +6: a blow's type is the striker's worn weapon's (GAME.DAT's
  weapons' types after the worn magic; the Avatar's or a map character's things - members': with their belongings), the one
  struck immune, half or adjusted by its rule (the "responses" part); strike (overlay 7) now shares hurt's hit points
  (hpafter: knocked out / dead) - before, a blow still killed at 0. +9: a riser that died (its body - RBODY from makebody)
  starts its time (least .. most turns) unless the type that killed it stops it; +12 each Avatar step (the core's RSN): its
  time up, it rises where its body lies (the body gone), whole, with what the body held. TRIED: three attacks on the Green
  Slime - blows and wounds told as before. Types / rising: not tried (the demo has none set).
- b1021: WORN MAGIC (worn.s) - overlay 8's recalcgear counts each worn thing's magic (GAME.DAT's worn magic: reach, defense,
  light, strength, dexterity, intelligence): the defense onto the Avatar's armour, the longest reach, the stat bonuses added
  to him (what was added before taken back first - the core's MGDONE), its light (MGLIGHT) lighting round him at night like
  the Light spell (overlay 15). Only the Avatar (members' gear: with their belongings). Not tried (the demo has no magic
  items).
- b1022: DEXTERITY TURNS (turns.s, Nuvie) - in a fight the core's fightturn runs overlay 12's new +18: each character gets its
  Dexterity in points every Avatar turn (kept no more than its own and a turn's worth), worldturn lets one act only with a
  turn's worth (the Avatar's Dexterity - taken), and the world goes round while anyone acted (4 times at most). TRIED: the
  attack test - the slime fought and was killed, its body left ("Attack-Body: No effect.").
- b1023: PARTY MEMBERS' OWN BELONGINGS (owner.s) - the core's CUROWNER (the shown member's owner code: VIEWIDX 0 the Avatar
  $FFFF, member n $8000 + map x 64 + place - P_MAP 58 / P_IDX 60): overlay 8's grid, slots, weights and readying go by it
  (ownerrec; readied things become theirs), recalcgear works on their record (weapon, reach, armour, worn magic - each one's
  bonuses kept apart, MGDONE 3 x 9); digits switch the shown member in the inventory view too (overlay 29); Move onto a member
  gives it ("{1} gets {0}." - overlay 6's givetochr). TRIED: the start screen draws as before. Members' things: not tried.
- b1024: THE FLOOR - overlay 44 (floor.s): tiles with events (the Avatar's Step Off / Step On - steppedevents - and Stand On
  each turn he stays), traps (stepping on one - the Avatar, or a character's step: overlay 12's trystep - sets it off: its
  sound, "{0} goes off!", its own By Step On, damage, its ailment - overlay 20's new +9; hidden ones not drawn till sprung -
  the core's HIDTAB, filled at the start by overlay 44 +9; one-shot spent, others re-arm after their turns; explosive ones
  blast everyone in their radius and go if set so; shooting ones fire their way over their range - overlay 7's new +12, the
  shot line and flight Fire Missile uses - and the ones that shoot by themselves at the Avatar in their line each turn),
  fires (a lit light with fire damage burns whoever stands in it each turn). TRIED: a spike trap south of the start - Andrew
  stepped on it: "Spike Trap goes off!", "Andrew heavily wounded.".
- b1025: SPAWN POINTS - overlay 45 (eggs.s): every 12 frames (the idle loop, EGGN from overlay 45 +3 at the start) each egg of
  this map looked at - map entered, party / Avatar near, Avatar far, something put down (Drop - the core's EGDROP), button;
  nocturnal; a 1-100 roll within its chance; once / auto-reset; monster eggs bring their absent characters onto a free cell by
  them (healed, awake); music / sound / usecode / teleport / weather eggs queue their code (queueown 18), weather clearing
  after its minutes (EGMIN from addminute, overlay 25's new +12); missile eggs shoot their way or at the Avatar in range
  (overlay 7 +12) and keep shooting every delay while he stays; button eggs hatch the button eggs near them. A new map: its
  eggs looked at afresh (EGNEW). States kept in the overlay (saved). TRIED: the trap test with eggs running - as before
  (the demo has no eggs).
- b1026: OBJECT KITS - overlay 46 (kit.s): GAME.DAT's bodies (a new mark "kits", M_KITS 64) copied into the overlay at the start
  (the core's KITN); Get on any piece folds the whole body into its first piece (the kit's look, name, icon; the other pieces
  and its events hidden - overlay 6); after each command (promptline) a folded body lying on the map unfolds where it lies (the
  first piece itself again, the others and its events round it); a blow on any piece is a blow on the body (overlay 14's
  breakhit: the first piece under the kit's name; broken - every piece and event gone); a new map: its bodies' events where
  they lie; name $FFFC (overlay 3): the piece of the body whose event runs. TRIED: the trap test with kits in - as before
  (the test copy has no placed kit).
- b1027: THE REST OF THE SPELLS - overlay 47 (spells2.s): effects 16-43 (overlay 17's effect hands them over - kind, how many,
  thing, seconds, reach; the spot CASTX / CASTY from the cursor - overlay 6 passes NX / NY; a spell on a square - Teleport,
  fields, doors, lights, Telekinesis, Resurrect, Dispel - cast at the ground or a thing works there now instead of "Not
  possible."): Teleport, Mark / Recall (changemap), Summon (GAME.DAT's summons join the party for their seconds, P_MAP $FFFF)
  and Clone, Create Item (to the Avatar), Create Field / Dispel Field, Magic Unlock / Lock, Douse / Ignite, Telekinesis
  (overlay 6's new +9: the verb from afar - FARUSE), Resurrect, Reveal (overlay 20's new +12), Time Stop (overlay 12: the
  map's characters stand), Locate ("You are at x, y."), a Common Event (queueown). Every half second (SPTIMERS, the idle
  loop): Time Stop, summoned members gone when their time is up, fields gone. TRIED: Use on a torch-made sextant still works
  after overlay 6's changes. The spells themselves: not tried (the demo has none of these). Overlay 47: the last of the
  fourth room - the next needs a fifth.
- b1028: A FIFTH OVERLAY ROOM (OVLS5 $82E0000, overlays 48-55; ovaddr, the save keeps $82E0000-$82FFFFF, the editor's M2Ovl5 -
  the sprites' room another 64 KB smaller). ANIMATED TILES AND SPRITES - overlay 48 (look.s TileAnim, sprite.s): the editor
  writes the tables into INFO (tiles at +3584: each animated tile's own pixels copied after the tiles as its first frame;
  sprites at +3400); every frame (the core's ANIMON) - every 17 frames each animated tile's next frame copied over it (a DMA
  of 256 bytes in the attic), and each animated sprite's table entry swapped for its frame's (looping, or once - staying on
  the last), the view drawn again. TRIED: the demo has animations (ANIMON set); it starts and walks with overlay 48 running.
- b1029: WALKING LOOKS AND CHAIRS (walk.s, sit.s) - in the core's drawing: a character that stepped within 20 frames shows its
  Walking look for its facing (WMTAB remembers each one's place and when it changed), the Avatar his a moment after each step
  (drawn standing again after - the idle loop); on a chair (Other $FFF0 + its way - drawobjects notes the chairs in view)
  whoever stands still shows their Sit look facing the chair's way. The tables in bank 5's last saved bytes ($56200 WKTAB,
  $56280 STTAB, $56300 WMTAB) - overlay 48's new +6 fills them at the start from GAME.DAT (after the factions' pairs; after
  the stacks). TRIED: the demo's Walking looks load (the Avatar's sprite $84, one character's $88); it starts and walks.
- b1030: DOORS - overlay 49 (door.s): after every door's swap (Use - overlay 6, DOOR - overlay 0's toggledoor, Act's Open Door -
  overlay 19, a lever - overlay 38) its sound and its animation (opening frames, or its closing ones / the opening ones
  backwards, a frame each so many ticks - the look only: who can pass changes at once) and, by hand, its double door (the same
  door one cell away follows); a door not opened by hand: Use says "Not possible."; each turn (both the step's and the
  stay's) doors that open by themselves open when anyone is within their cells and shut after their turns with nobody near.
  GAME.DAT's doors (M_DOORS, the core's DOORN). TRIED: the lever test - the gate still opens and Andrew walks through (the
  demo has no door kinds). The core now ends at $9EFF: more goes into overlays or bank 5.
- b1031: WEAPONS IN HAND AND THE HIT SPARK - overlay 50 (inhand.s, fight2.s): after the view's people (the core's HANDSON) the
  Avatar and the map's characters in view who hold a weapon in a hand slot (10, 11) are drawn with its Held look (mirrored
  facing east / west), its grip on their look's hand point (GAME.DAT's hands - M_HANDS); a blow that lands (overlay 7's
  strike) shows the spark (a new mark "spark", M_SPARK 65) on whoever is struck for 10 frames. FIX: overlays 19, 43 and 50
  read through ATKP / DEFP as if they were zero-page pointers (they are the core's bytes) - the shot's distance (b1018) and
  the damage types / rising (b1020) used the wrong memory, the spark crashed xemu; now each copies them to its own zero page
  (blowptrs). TRIED: the attack test runs through three blows (all missed this run - the spark not seen).
- b1032: THE LIVE CLOCK (hud.s) - overlay 8's new +30, each game minute (the core's HUDMIN from addminute, the idle loop): the
  HUD's dials (M_DIALS: the compass's frame by the wind, the sun-and-moons' by the time of day - drawn when they change, the
  HUD's picture under them first) and the date words ("M-D-YYYY Wind:X": 12 months of 28 days from 161; the wind turning every
  3 hours - Windows' HudWind hash - or Set Wind's while it blows, C when calm). Set Wind's WINDDIR / WINDHRS moved into the core
  (counting down each game hour). TRIED: the demo (no dials or date) starts and walks as before. STEP 3 DONE.
- b1033: COLD AND HOT ZONES - overlay 51 (temp.s): each game minute (the core's TPMIN) the Avatar and each member in a Cold / Hot
  zone of this map (GAME.DAT's M_TEMPZONES) with worn warmth / cooling (-75 + each worn thing's on the head, body, hands, back,
  legs, feet) under 100 get colder / hotter by 1 + (100 - it) / 20 (63 at most), else ease 5 a minute; a third of the time told
  ("cold", "freezing" from 30), hurt from 50 (1; from 60 1-3 - overlay 7's hurt); immune ones never. Not tried (the demo has no
  zones).
- b1034: MONSTERS THAT JOIN - overlay 52 (join.s): a blow survived (overlay 7's strike) - one set to split, 1 in 2, brings a spare
  of its kind (absent, flags 4 + $8000) onto a free cell beside it; each world turn (overlay 12's worldturn) every joiner with a
  joined look shows the frame for the sides that have one of its kind next to it (+ a wobble; set into its first sprite, facing
  0) and the joining rules run (a kind and its partner within reach after the wait, under the most, by the chance - 150 frames
  later the result appears beside the first; fusing, both go first). GAME.DAT's M_JOINERS. TRIED: the attack test - as before
  (the slime died at the first blow).
- b1035: THE KNOCKED OUT'S BODY LOOK - overlay 7: knocked out, a character lies in its Body sprite (GAME.DAT's bodies by its
  name; its own look kept in a 16-place table), facing 0; up again, its own look back. LINE OF SIGHT - overlay 53 (sight.s),
  when the game has it on (the word before M_WEAPONS): after each drawing of the view a fill from the Avatar's square (up,
  down, left, right) over the view and a square round it; what stops sight (the cell's bit 15, a closed door, ground not
  walkable and not water, off the map) is seen but not seen through; walls beside an open seen square show; the rest painted
  black (the core's cellfb). The camera elsewhere: all seen. TRIED: the demo - the hedge row hides what's north of it but
  through its gap (and a test with every square stopping sight: all but the Avatar's and its 4 neighbours black - found the
  core's cellat changing T7).
- b1036: STACKS, THE REST - overlay 54 (qty.s QtyCanJoin / QtyJoinApply, inventory.s DropSplit): Get - a stack of the same thing
  the Avatar carries with room (GAME.DAT's things that stack and the most in one, after the chairs) takes its count, this one a
  spare (gone, no name); Drop of a stack asks "How many?" on its own line (digits up to 3, Delete, Return alone all, 0 or Escape
  nothing - MODE 23), then "Where?"; put down, a spare takes that many, the rest stays carried. The core is now full to $9FFF
  (its buffer at $9F00). TRIED: 5 bread got, "How many? 2" - 2 on the ground, 3 carried; got again (made stackable in the test):
  one stack of 5.
- b1037: MOVE'S "HOW MANY?" (fight2.s MoveAsk / MoveCounted) - Move of a stack (from the map or the grid) asks "How many?"
  first (overlay 54 +12); answered, a spare takes that many where the stack is and overlay 6's new +6 (movecounted) goes on to
  "Where?" with it. TRIED: Move-Stale Bread, "How many? 2", "Where? grass" - 2 south, 3 left where they were.
- b1038: PETS' SNIFF AND LEAD (pets.s Lead / Scent / PtKeys) - overlay 19's ACT 11 / 12 is now the IIgs's loop: to a character (a
  its map, b its place in that map's characters - it was taken for a place before) or the nearest thing named a lying on this
  map; each quarter second the creature finds the scent and steps toward it, waiting in its Sniffing look (the 4 words after c,
  by its facing) while the Avatar is more than c's low byte behind; done there (within 1), the scent cold, or c's high byte
  seconds gone; its behaviour kept and put back; the arrows walk the Avatar meanwhile (mayenter, the party behind). TRIED:
  Call Character on the slime, then Sniff And Lead to the Stale Bread: it got the scent and stopped beside the bread (a test
  to the Torch, not on this map: the scent cold at once).
- b1039: THE OPEN BAG (verbs.s, inventory.s Listed) - Use on a carried bag from the grid (overlay 8 +33, from overlay 6's grid
  Use): open in the grid - the grid lists what is in it (overlay 8's listed: inside, its bag OPENBAG; the member's loose
  things otherwise); Use on it again, or Escape on the grid's cursor, shuts it; locked: "Locked." Drop and Move from it work
  through the same grid. TRIED: Get-backbag, Use-backbag - the grid shows the sling and the 6 rocks inside.
- b1040: WALKING UP FIRST (acts.s AcBeside) - overlay 19 +3 walkbeside (WP up beside NX, NY - the ACT walk) before: Sleep On
  Bed (the Avatar to the nearest bed - overlay 23), Attack Object (overlay 14 +3), Picklock / the Jimmy key (pkgo - EXT 64 /
  65) and Take From Container (overlay 13). TRIED: Sleep On Bed - Andrew walked across the map to the bed, then "How many hours
  wilt thou sleep?".
- b1041: THE MUSIC (music.s) - overlay 55, every 8 frames from the core's idle loop (a new hook; qtyinit moved out of the core to
  overlay 54 +15 to make room): one music stream (overlay 24's channels 1 and 3, new +24 play / +27 volume / +30 off) - the
  event's MUSIC first (its fade: 16 steps - EVMUS / EVFADE / EVFDIR / EVVOL in the core, set by overlay 24's MUSIC; RESUME
  stops the combat music too), then the conversation's (while a reply is typed), then a combat cue (Exult's: danger with a foe
  within 9, battle when a fight starts - not within half a minute of the last, escaped, run away - overlay 30's B, victory or
  battle over - overlay 7's kill of a hostile, near death below a quarter, death - overlay 7), then the map's ambient sound
  (GAME.DAT's M_AMBIENT: dawn / day / dusk / night by M_DAYNIGHT's hours; M_MUSIC's zones). Found: part changes T3 / T4 too.
  TRIED: an ambient song set on the start map (the test copy) - started once, looping, and left playing.
- b1042: THE WEATHER'S EXTRAS (weather.s) - overlay 25: cloud shadows (cover / 8, + 3 in rain or a storm, half of that, 8 at most)
  drifting with the wind, every other pixel of every other row in the nearest black; the overcast (strength, + half the cover)
  x GAME.DAT's overcast sixteenths / 100 - all 256 colours that far towards a dark grey (from INFO + 16, the core's swapn); a
  storm's lightning (4 s + up to 9 s x (1.5 - strength / 100)): the colours white, back, paler, back - not under a roof
  (overlay 36 +12) - and thunder 0.3 to 1.8 s after (overlay 24 +18); the rain sound looping on the sound channels (again when
  another sound has ended); in a Cave zone none of it. Found: part changes T3-T6 (the overcast's strength kept apart). TRIED:
  Change Weather to a storm - slanting rain and the colours greyed.
- b1043: A SIXTH OVERLAY ROOM - overlays 56-63 at OVLS6 $82D0000 (m65ov.s ovaddr; the editor's M2Ovl6 - the sprites' room now ends
  there; the save keeps $82D0000-$82FFFFF). WORK SCHEDULES (work.s) - in overlay 41 (+15 workturn, beside the crafting it uses):
  overlay 12's schedule step hands a character at activity 6 / 7 to it (DROPREC the worker, ACTGX / ACTGY its spot; A back 1:
  not at work yet, the schedule walks it). 6 Bake / Sew / Blacksmith / Lab: a free station within 8 of the spot (not someone
  else's target, not the player's job) and the first recipe the worker has the tool and ingredients for (carried by it - owner
  code $8000 | map x 64 | place - or in a chest in its area): walked to (overlay 12 +15), ingredients taken, the working look and
  sound, half-second turns for its time; then its look back, the output into an unlocked chest in the area (else on the station)
  and By Made Something. 7 Farm / Miner: a ripe plant (its tool at hand) - harvested, the produce into a chest or where it grew,
  back a stage or taken whole (soil left); soil a plant grows from with its seed at hand - sown (the plant's first stage).
  specrec's head-only mode (SPHEAD) for tools. TRIED: the fight test (overlay 12's turns) runs as before; the demo has no
  stations, plants or work schedules - the work itself not seen.
- b1044: THE MOUSE (mouse.s) - overlay 56 (the sixth room's first), every 2 frames from the core's idle loop: a 1351-style mouse
  in port 1 (SID POT X / Y moves, the port's fire line the left button); its pointer VIC sprite 7 (an arrow at $5FC00, the
  VIC-IV's sprite pointer address $5FC40 with 16-bit pointers; offsets 24 / 50), shown from its first move. A click: "<more>",
  Press a key, Acknowledgments - go on; a verb's cursor - that square (overlay 6's new +12 mousepick, then Return); walking -
  a HUD command button's key (GAME.DAT's after the weapons), the map - Look there; a double click on the same square within
  half a second - someone: Talk (in combat Attack), a thing: Use. (Clicks on the grid's cells, the title menu: not yet.) STEP 4
  DONE. TRIED: the pointer forced on - drawn at the screen's middle (160, 100) exactly; without a mouse nothing shows.
- b1045: FIXES found checking the EXT sub-commands. SAVES: the core was kept only up to $93FF - the position, the map, CURBITS,
  the objects' and characters' places (all past $9400 now) weren't restored; now $3000-$9DFF (a test's keys, the key queue and
  the disk in the drive kept as they are on loading). The image outgrew its room with the sixth overlay room (b1043 - "could not
  be saved"): now 768 KB (the editor wants that much past the last map) and 24 checksum blocks (3048 blocks at most; the image
  from 1/25 - older saves don't load). LINE OF SIGHT WITHOUT FLICKER (the user saw the black area blink): overlay 53 runs at the
  start of the drawing and fills a table ($5FD00 + row x 32 + column) - the core's new unseen: a square not seen is drawn black
  at once and inview leaves out whatever stands on it; nothing is drawn and then covered. THE MOUSE: after the disk's work the
  port's lines floated ($00) - taken for moves and a held button (Andrew wandered, readied things): POT readings of $00 / $FF are
  no moves, port B an input while the button is read. TRIED: save to a blank disk (formatted), two steps south, load - "Thy
  journey continues." at 49,26 where he was saved; no phantom moves.
- b1046: THE EXT CHECK (every one of the 66 has its handler; each read against the IIgs's) - first fixes: EXT 23 COUNT mode 1
  counts the members' things too (overlay 10 ismember: their owner codes); EXT 31 FINDTHING mode 0 finds a dead one's body
  (the bodies part's body name where it lies); EXT 9 SHAKE plays its sound as it starts; EXT 53 CAVE - aboard a ship or a
  balloon no further, on a horse off it first; the carry limit (moves.s WeightCheck - overlay 8 +36 liftok: what the Avatar
  carries with the thing and what is in it, at most 2 x Strength, "Too heavy!") for Get and EXT 5 TAKEC (a thing too heavy
  stays inside). Overlay 8 is now full (8184 bytes). TRIED: Get-Stale Bread as before.
- b1047: THE EXT CHECK DONE. EXT 17 RES: heal fully - no ailments (overlay 20 +15 ailclear) and up again if knocked out (overlay 7
  +15 upcheck); resurrect - its body (where it fell) gone, what it held carried by it again. EXT 2 ATKOBJ: the destroyed sound
  (kegs, windows, kits were already there). EXT 35 CAST and the Cast verb: the spell system's After Cast event (M_SPELLSYS word
  2, the spell's name into word 6's text variable first; the queue run when the cast is over). RISE "every member": each living
  member too. The game conditions In Combat (COMBATON) and Map Name (GAME.DAT's map names after the text variables). Found
  already there (old notes): EXT 46 4 / 5 panels (overlay 28), EXT 57's Escape, EXT 7's work activities (the schedule step),
  $FFFC kit pieces. TRIED: the fight test as before (the slime killed).
- b1049 (issues.odt 2026-12-24): NO FLICKER - the IIgs's VIEWBUF: drawview draws into a hidden view ($8770000, the framebuffer's
  order; VBON while it draws - the core's dstbank / ptrbank route the tiles' DMA, the plotter, the night's shading, the weather,
  the roofs, the panels over the view there), then present copies the view's columns onto the screen (a DMA each) - nothing
  half-drawn is ever seen (the editor keeps $8770000 free: 15 other maps at most). THE CURSORS: the crosshairs sprite (System
  Settings > Mouse Pointers - GAME.DAT 30 bytes before the stacks, read at the start into CROSSSPR) on the map's cursor (overlay
  6) and the grid's (overlay 8, in the cell's middle - blitcell, shared with the icons); none: the frame as before. THE TEXT'S
  CURSOR: the text area's cursor sprite (the word before the objects) blinks in the text area's bottom right (sprite.s
  CaretCorner) while a key is waited for (waitkey -> overlay 57 +3; what is under it kept and given back). Overlay 8's HUD clock
  moved to overlay 57 (+0) to give overlay 8 room. Editor: F5 in MEGA65 mode builds the disk and starts the emulator (the
  separate menu item gone). TRIED: the user's MEGA65 project - the view drawn whole each time; Look's crosshairs on Andrew; Tab:
  the crosshairs in the grid's cell; the ankh cursor in the text area's corner at a pause. (The cannon: walked into from 48,28 -
  blocked, then walked on; no freeze seen - the user's steps asked.)
- b1050 (the user, 2026-12-24): TRUE LINE OF SIGHT on every platform (Windows U6Sight.cs SightRayReaches, the IIgs sight.s
  RayFilter, the C player world.c sight_ray_reaches, here overlay 53 rayfilter): the fill's squares are seen only if Bresenham's
  line from the eye gets there - nothing stopping sight between, no slipping between two blockers meeting at a corner (a gap at the
  view's edge, a house's far door showed everything behind). THE RED SQUARES: overlay 53 painted the unseen squares onto the screen,
  not the hidden view (ptrbank now). HELD ARROWS: the piled-up repeats of the same arrow dropped from $D610, the world's time going
  on (idle) till 10 frames since the last step (the IIgs's StepPace) - the walking looks' frames play, the queue never fills. THE
  TEXT'S CURSOR: shown steadily, not blinking (as the Sprite Editor shows it). THE SCENARIO DEVELOPER: F5's scenario on the IIgs,
  C64 and MEGA65 test disks (MainWindow.Scenarios.cs WithDiskScenario: a copy - start first, party, stats, things, the variables'
  starting values; the C64 reads them after its starting things - main.s startgear). TRIED: MEGA65 scenario disk (start square and
  short sword), line of sight in the user's project, single and held steps; the C64 scenario disk built (not played to the map).
- b1051 (issues.odt 2026-12-24): THE TILES' DISASTER: overlay 48 found an animated tile's entry as X x 10 in 8 bits - past 25 it
  wrapped and copied frames over other tiles (grass as shore corners, red squares, frozen water); now 16 bits, the table moved to
  INFO + 4096 (255 at most - was 48). Animated sprites 31 (was 20). BLOOD (floor.s DeathBlood, DrawBlood): overlay 57 +9 / +12 -
  under the body where someone dies, gone out of view or on another map. BODIES: every character's flags in the table (a spawned
  slime had none: a body) - the IIgs too. THE BOAT: its deed words queued as trigger 18 (their page's - T_USED never matched).
  THE KEY QUEUE: at a step every piled-up key is taken - the latest arrow walked, another key kept (PENDKEY). THE TEXT'S CURSOR:
  its frames play (the sprite anims table). qtydigits moved to overlay 57 +6 (the core's room). TRIED: the boat's deed words,
  the water animating, the cursor sprite found in the table.
- b1052: AN OBJECT KIT WHOSE FIRST PIECE HAS ITS NAME ("Mirror" - the body named "Mirror " to tell it folded) was found by neither
  its hit points nor its own events under "Mirror ": "No effect". The editor puts both under both names now (the IIgs too).
  TRIED: Attack on the user's mirror kit twice - "Mirror breaks apart." STILL: its By Destroy Item's Create Object (at itself:
  the broken mirror) shows nothing.
- b1053: EVENTS A COMMAND LEFT QUEUED (a thing broken: its By Destroy Item) run as the command ends - the core's loop, QN and no
  event or mode on: they waited for the next step, when "at itself" (SELFREC) was someone else's square (the broken mirror on the
  cannon). (Run from overlay 14 itself it loaded other overlays over it: a crash.) TRIED: the user's fresh project - the Mirror
  kit broken, the broken mirror where it stood, the cannon untouched. (b1052's fix was real: the test harness had put an older
  editor beside it - its tests then said No effect.)
- b1054: THE CANNON: a thing used on another that isn't a tool kind (the cannonballs) - no By Use Item On page: its By Tool Used
  On It (15) is tried (overlay 41; the IIgs's ownev.s too - Windows fires it for any tool); TAKE / GIVE draw the grid again (the
  cannonballs stayed). THE OPEN BAG listed in the grid itself (picked, Use shuts it - inventory.s cell 0). THE CHARACTER SPRITE
  (charspr.s DrawCharSpr): overlay 57 +15 - the open bag's icon, else the Avatar's look, in the HUD's rectangle (GAME.DAT 28
  before the stacks), with the grid and every 16 frames. AMMO's SLOT by the slot rules (a new mark "slotrules" - M_SLOTRULES 66;
  fight2.s WearSlot): rocks on the right side, as the IIgs; a readied stack shows its count. TRIED (the user's project): the
  cannon loaded and the grid redrawn; the bag shown and openable; the Character Sprite; sling and rocks readied, rocks "6".
- b1055 (the user: step by step as Ultima 6 / Savage Empire, turn by turn in combat): held arrows here wait twice the beat in
  combat (COMBATON); the IIgs's StepPace the same (CombatOn: STEP_TICKS x 2); Windows: a whole square at once - no sliding - then
  the beat (a step's time, twice in combat - U6Steps.cs _u6StepWait). Windows' Use on a weapon inside an open bag tried in the
  harness: readied in the right hand, out of the bag.
- b1056: THE SHORE / WATER AT LAST: the animated tiles' table was written 10 bytes an entry but each holds 12 (the tile, frames,
  4 frames' tiles) - each entry's 4th frame was the NEXT entry's tile: every 4th step pasted another tile (a shore corner, another
  water piece) over it - the shore over the grass, the water rocking back and forth. Now 20 bytes an entry (room for 8; 4 used, as
  the IIgs), overlay 48 X x 20. TRIED: the river north of the start - as the Windows game draws it (harness "winshot" beside it).
- b1057: A NEW GAME AFTER ONE WAS PLAYED (the Avatar dead, Create New Character): jmp ($FFFC) went into RAM ($CBB0) - a crash.
  Now main keeps the core as first loaded in the attic ($87A0000 - COREKEPT, outside the $3003 header the disk builder fills)
  and overlay 31 copies it back and jumps to start: loaded again from the disk (the loading border shows - the user loves it,
  keep), the note starts the new game at once. TRIED: killed by the slimes (scenario, 1 hit point), a key, Create New Character
  - a fresh game, killed again, no crash.
- b1058: THE QUEUE's count can't go below 0 and the slot it frees is emptied (a count past 8 is reset) - a guard. THE CANNON (the
  user's: Use cannonballs on it - its By Tool Used On It sets SetCannonBalls = var 11 to 9; Always page sets 0; Use page fires):
  FOUND, NOT FIXED - a load runs the cannon's trigger-15 event TWICE (logged at runown), and in one run execution went on past
  the END that closes the load page (offset $95) into the Always page's SETV 0 ($A9) with CURTRIG still 15 - though the TRIG
  check at $96 itself compares correctly when reached. Next: log TPC at the END op / endtalk, and who queues the second 15
  (toolonthing from specuse at the first "Use" AND from useoncell?).
- b1059: queueown skips an own event already waiting (same trigger and code) - the cannon still resets (not the cause). THE OPEN
  BAG out of the grid again; the grid's cursor steps up / left from the first row onto the Character Sprite (INVSEL $FF - overlay
  57 +18 cscursor: the crosshairs on it) and Return there shuts the bag (Escape still does too) - built, NOT yet tried (the test
  keys went out of step). FOUND: the Character Sprite draws AVFIRST (240) - the Avatar's still copy (first frame only): the idle
  pose can't animate till the editor gives the Idle pose's own sprite with its frames. FOUND: $D60F bits 0 / 1 read the real
  cursor left / up keys - the fix for left+up held turning into down steps; the core has 9 bytes free: something to move out first.
- b1060: histrec moved to overlay 57 +21 (the core: 217 bytes back). Every 16 frames the whole grid is drawn again (overlay 8
  +6 - the stacks' numbers pulse live; it draws the Character Sprite). realkey (getkey's and the held-arrow drain's): a down / right
  while the real cursor up / left key is held ($D60F bit 1 / 0) is up / left - two held together came out as down (the user: left
  and up held walked 3-4 steps down). TRIED: walking down twice and left (49,26 -> 48,28).
- b1061: THE CHARACTER SPRITE ANIMATES: the editor registers the Avatar's Idle pose facing south as a sprite (its frames come
  with it - the animated sprites' rule) and puts its number at INFO + 3390 (first among the 31 animated sprites); overlay 57's
  charspr draws it (the still AVFIRST only if there is none). TRIED: the corner differs between two screenshots a second apart.
  THE MIRROR (the user's question): its kit event's square is the mirror's own (event -8,1 against the piece's -9,-10, in pixels)
  - the reflection comes on stepping on the mirror, not in front: the user to move the E down a square. SLIMES split (b1034) only
  on a blow survived, 1 in 2, if set to split.
- b1062: waitkey keeps Z, X, Y across the cursor's wait (overlay 57 uses Z - the words being written index with it). THE CANNON,
  latest log (END and TRIG logged): Event 1 (TRIG@00 read 5, END@69 EVRUN 1), the load (TRIG@00 read 15, END@95 EVRUN 1 -
  right), then END@AF with EVRUN 0 and no TRIG before it: code run as a TALK (not an event) ending at $AF - the cannon's Always
  page ends there (its SETV 0 at $A9 - var 11 is 0 after), but it may be another code whose END is at $AF. Next: log TALKP's
  address at that END (which code), and who calls runtalk with EVRUN 0 after an event (talkat callers / t_more / a book).
- b1063: THE CANNON WORKS. The END logged with the stack: the load's END ($95) was inside toolonthing's "jsr runqueue" (overlay 41,
  called from useoncell, called by overlay 6's pickcell), and the next END ($AF, EVRUN 0 - the Always page's SETV 0 run) in
  useoncell's own frame: running an event from deep inside the cursor's pick left the talk half-done and the code went on past
  its END into the next page. toolonthing now only queues it (carry set) - the core's loop runs it once the command is over
  (b1053). TRIED: the user's project - loaded (9), fired (8 - the shot's target worked out); the user saw it work.

## Ops still to port (AppleIIgsTalk.cs): 7 MAP other maps, 8 PARTY,
19 SCHED, (38 SAYF and 39 RISE done b921) 23 ERASE, 24 GAME, 25 PAY, 26 SELL, 28 AIL, 31 HAGGLE, 32 PAYV, 33 MUSIC, 34 VOLUME,
35 RESUME, 36 WEATHER, 37 VEHICLE, 38 SAYF, 39 RISE, 40 PICK, 41 INPUT, 42 LIST, 43 GRID, 44-47 (CTL, ACTS, FAC, MONEY),
EXT 0-65 but 52; formula ops 24 (stat), 28-36 (vehicle, texts, arrays, grids, functions, game conditions); texts.s.
Memory: bank 0 RAM $2000-$BFFF (ROM / I/O from $C000) - the player has room to $BFFF.

## b1065 - the item used on it, every platform
Advanced If: "The item used on it is carried" / "lies on the map"; every Thing field: "The item used on it" (the very copy used,
never a fixed square). IIgs + MEGA65: op 36 sub-codes 9 / 10 and thing name $FFFB (UseRec / USEREC); C player: conditions 41 / 42.
