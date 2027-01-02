; Sandcastle RPG Maker - the Apple IIgs player (Ultima 6 Apple IIgs mode).
; A GS/OS S16 application in 65816 assembly (assembled by asm816.py). GS/OS and an accelerator required.
;
; Version 83 (b895): Object Kits' bodies after the hit's spark (kit.s).
; Version 73 (b806): the crosshairs sprite after the walking looks (walk.s), the verbs' cursor drawn with it (verbs.s).
; Version 72 (b761): characters' walking looks after the factions' pairs (walk.s).
; Version 71 (b750): liquid givers 8 bytes (name, liquid, milking sound, bark); words 122-126 (pouring, milking).
; Version 70 (b746): a title made as a HUD - its buttons after the Introduction's code (title.s).
; Version 69 (b745): animated sprites - the top byte of a sprite's offset, the records after the sprites (sprite.s).
; Version 68 (b744): the factions' relationships to each other after the live pieces (facwar.s).
; Version 67 (b739): custom panels (HUDP.n files) and live HUD pieces after the colours (hudlive.s).
; Version 66 (b733): the keys - each action's (System Settings > Ultima 6) after the animated tiles (actkeys.s).
; Version 65 (b725): the spell system in use (spellsys.s); a spellbook's count bit 15: it knows only what is learned.
; Version 64 (b709): beds and bedrolls - special 12 (bed.s); words 116-118.
; Version 63 (b703): breakable things - their hit points, defense, sound (break.s); words 113-115.
; Version 62 (b700): liquid containers - special 11, liquids / sources / givers (liquid.s); words 104-112.
; Version 61 (b699): travel things - sextant, clock, map, keychain (specials 7-10, travel.s); words 95-103.
; Version 60 (b698): pets - Call Character, Order On A Target, Sniff And Lead (ACT 9-12, pets.s); behaviour 3 follows.
; Version 59 (b697): currencies - a purse for each, Exchange Currency (talk op 47, money.s).
; Version 58 (b696): factions - who attacks the Avatar by its faction's relationship; Change Faction, Change Faction
;   Relationship (talk op 46, fac.s).
; Version 57 (b694): what events have characters do - walk, face, pick up, drop, open a door, sit, stand, attack,
;   sleep (talk op 45, acts.s).
; Version 56 (b693): weapons drawn in the hand - the held look at the hand point (inhand.s).
; Version 55 (b691): damage types (weapons' types, characters' immune / half / adjust), getting back up (tough.s).
; Version 54 (b690): magic worn or held - defense, reach, light, strength / dexterity / intelligence (worn.s).
; Version 53 (b689): monsters that join - splitting when hit (the map's spares), the joined look (join.s).
; Version 52 (b687): Cinema Mode / End Cinema Mode, Forbid / Allow Controls (talk op 44, cmds.s).
; Version 51 (b686): explosive and shooting traps (traps 12 words: kind, radius / range, projectile, line of fire,
;   removed after) - floor.s.
; Version 50 (b683): doors - opening animations, double doors, doors opening by themselves, not by hand (door.s).
; Version 49 (b682): cold and hot zones - worn warmth and cooling, hurt from 50 (temp.s).
; Version 48 (b680): combat modes by name (ModeTab: a schedule's key word was +56 too); sleepers in their sleeping look, sitters
;   sitting (characters' looks +4 sleeping, +5 sitting; flags $4000).
; Version 47 (b679): levers, switches and buttons working what they are linked to - lever.s.
; Version 46 (b677): Ultima 6's death - the body in its sleeping look, blood under it (looked at, never taken, gone out of
;   view) - floor.s.
; Version 45 (b675): tiles' step events, ground traps, fires that burn, lights that burn down - floor.s.
; Version 44 (b674): solo mode (1-9, 0 party mode, Option + digit the portrait view) and the members' combat modes,
;   Command members moved in turn in combat mode - solo.s.
; Version 43 (b673): maps that wrap around, characters stepping aside (and the Avatar for them), sea and air
;   characters, the carry limit (2 x Strength) - moves.s.
; Version 42 (b664): spawn points - eggs (eggs.s): monsters, music, sounds, common events, missiles, teleports,
; weather, buttons; map entered / party or Avatar near / far / on it / something put down.
; Version 41 (b662): knocked out and dead bodies (bodies.s).
; Version 40 (b661): the HUD's date-and-wind words, compass, sun and moons, custom buttons (hud.s).
; Version 39 (b660): wands, scrolls, potions, weapons with charges (items.s).
; Version 38 (b659/b660): plants, tools, crafting stations, musical instruments (crafting.s); the work schedules
;   (work.s): bakers, smiths, tailors, alchemists craft at stations with the chests' ingredients; farmers, miners harvest
;   and sow.
; Version 38 (b659): plants, tools, crafting stations, musical instruments (crafting.s).
; Version 37 (b658): texts, arrays and grids (texts.s): variables hold numbers or texts, formulas with texts, lists,
;   grids and the game's functions; Text Operation, Get Game Data, Swap, Input Text / Number, the array and grid
;   commands, For Each.
; Version 36 (b656/b657): Ultima 6 leveling (levels.s): levels rise by themselves or are only earned (When someone
;   earns a level events), Rise A Level, Meditate At Shrine, Run Leveling Event, the rest's events; Scene Text and Scene
;   Choice in the text area; words with {formulas}, {LevelWho}, {RestGuard}.
; Version 35 (b655): vehicles (vehicles.s): ships, carts, flying carpets - their pieces move and turn together with
;   all aboard; the controls or driver's seat (a deed if asked), Drive Vehicle, Stop Driving, Set Vehicle Speed, Travel
;   Vehicle. Houses plotted on maps are built into the game.
; Version 34 (b654): weather (weather.s): rain, snow, hail, storms (lightning, thunder), cloud shadows, the overcast,
;   the rain sound, changing by the hour, Change Weather; not under a roof, nothing at all in a Cave.
; Version 33 (b653): music (music.s): the map's ambient sounds by the time of day and zone, the combat music (danger,
;   battle, run away, escaped, victory, battle over, near death, death), the talk music, Play / Fade / Stop Music,
;   Set Volume, Resume Map Music - each on a DOC generator of its own (4-7), looping.
; Version 32 (b652): haggling in shops (haggle.s, ShopHaggle's rules).
; Version 31 (b651): characters' and objects' own events (ownev.s): hit, killed, an ailment, Used, an item used on
;   them; picked up / dropped; Use with an item on something ("On what?"). (Show Bark: left out - Ultima 6 has no barks, b676.)
; Version 30 (b650): formulas (expr.s): Calculate, While, Repeat, Select Case, Wait Until, Call Common Event, Advance
;   IF - a formula's stack code (numbers, variables, + - * / %, comparisons, and / or / not, random, chance, min, max...).
; Version 29 (b649): every spell effect (spells2.s): teleport, mark / recall, summon, clone, create item / field,
;   dispel field, magic (un)lock, douse / ignite, telekinesis, charm, fear, dance, resurrect, reveal, time stop, locate,
;   a common event, withstand death; spells 64 bytes.
; Version 28 (b648): shooting and throwing (missile.s): a strike from afar flies its missile; bows use ammo of
;   their family from the party's things, thrown weapons land by the target; monsters shoot from their reach.
; Version 27 (b647): line of sight (sight.s): what the Avatar can't see is black (walls, closed doors, Occludes,
;   ground that can't be walked on and isn't water stop sight); a cell's tile number's top 2 bits its sight marks.
; Version 26 (b646): ailments and hunger (ailments.s): poisoned, asleep, paralyzed, charmed, cursed, invisible,
;   protected - their times as Exult's; food used by the hour, starving; Use eats food.
; Version 25 (b645): each party member's own things (owner.s): a carried thing's owner (+14), the panel shows the
;   shown member's things and gear, Move gives to a member (a digit or a click on them), members fight with their gear.
; Version 24 (b643): the mouse (mouse.s): the pointer shown; a click on the map looks (a double click talks / uses),
;   picks the cursor's square or the grid's cell, presses the HUD's command buttons, picks the title menu's choice.
; Version 23 (b642): the title menu (title.s): its picture, Introduction, Create New Character, Acknowledgments,
;   Journey Onward (the saved game); the Avatar's death and a new game come back to it.
; Version 22 (b641): the world's look (look.s): night and light (darkness beyond the light), animated tiles, roofs
;   hidden while the Avatar is under them; upper floors are maps of their own (the editor), stairs and ladders events.
; Version 21 (b640): reading and shops (read.s): books and signs read in the text area (<more>), the Avatar's gold,
;   money picked up, the Shop command as keyword talk (PAY, SELL).
; Version 20 (b639): magic (magic.s): C Cast with a readied spellbook - the syllables typed, the book, level, magic
;   points and reagents checked, "On whom?" for a target; heal, mana, damage (an area without a target), sleep, awaken.
; Version 19 (b638): wearing (wear.s): weapons and armour worn in the HUD's body slots, Use readies / puts away,
;   the Avatar's weapon, reach and armour from what it wears.
; Version 18 (b637): keys and lockpicks (keys.s): Use a carried key or lockpick (Tab, the grid), "On what?", a door
;   or chest next to the Avatar: the key that fits locks / unlocks it, a lockpick tries (Dexterity against the lock).
; Version 17 (b636): more commands (cmds.s): Give / Remove Item, Change HP / Stat, Wait, Teleport, Place / Remove,
;   Kill Character, Change Schedule, Set Time, Set Door State, Show / Erase Picture, Game Over, Quit, Save, Load.
; Version 16 (b635): map events' triggers and pages (events.s): stepped on / stood on / stepped off, Use on it,
;   arriving (Always), having or not having an item, a thing dropped on it / picked up from it; variable conditions.
; Version 15 (b634): the party (party.s): Join / Leave Party, members follow, fight, go along to other maps,
;   0-9 show a member in the portrait view; saved.
; Version 14 (b633): stats that change (stats.s): the portrait view's stats live, levels from experience, R Rest.
; Version 13 (b632): the clock and schedules (schedule.s): a game minute every 5 seconds (Exult), each character's
;   activity for the 3-hour period (stand, wander, sleep, pace, loiter) at its spot; asleep: "No response."
; Version 12 (b631): combat (combat.s): characters 64 bytes with their stats, the Avatar's stats, A Attack, B combat
;   mode, Space Pass; Ultima 6's to-hit and damage; foes chase and strike; death; experience for a kill.
; Version 11 (b630): save and load (save.s: Ctrl+S, Ctrl+R; SAVE.DAT), the quit question (Ctrl+Q, Esc, q).
; Version 10 (b629): more maps (maps.s): map 0 in GAME.DAT, the others each their own file MAP.n, loaded when the game
;   goes there (and kept as they are); the objects of all of them in GAME.DAT (flags' top 4 bits: the map); map events
;   stepped on run their code (the talk code), Change Map among it.
; Version 9 (b628): Move (M: push a thing one square, put it in a container, give it to the Avatar), containers (Use on a
;   chest spills what is in it; a carried bag opens in the grid), Tab between the map's cursor and the grid's.
; Version 8 (b627): sounds (sound.s: Play Sound in talks, through the Sound Tool Set), files found on other disks
;   (DISKS.DAT) and the Disk Swap screen asking for them.
; Version 7 (b625): the panel's two views (*): the inventory, or the portrait and the stats.
; Version 6 (b624): the inventory (inventory.s): the HUD's Carried Items grid, Get into it, Drop out of it.
; Version 5 (b623): the verbs (verbs.s): Look, Get, Use (doors), Talk with Ultima 6's cursor.
; Version 4 (b622): talk (talk.s): T and a direction; portrait, name, words with keywords, "you say:", replies.
; Version 3 (b621): the HUD (HUD Editor): its background, the Game View where and as big as it is, the name; the
;   text area's prompt.
; Version 2 (b620): objects and characters on the map too (solid ones and characters stop the Avatar).
; Version 1: starts under GS/OS, checks for an accelerator (an Apple IIgs at its own 2.8 MHz gets an alert and the game
; quits), loads GAME.DAT from its own folder, sets the Super Hi-Res palette, draws the world (10 x 10 tiles of 16 x 16)
; with the Avatar in the middle, walks with the arrow keys (walls stop the Avatar), Q or Esc quits back to the desktop.
; GAME.DAT's layout: Engine/AppleIIgs.cs (AppleIIgsGamePack).

; ---- direct page (the ~Direct segment the loader gives us) ----
UserId    = $00
SSRef     = $02   ; 4: StartUpTools' reference
Handle    = $06   ; 4: GAME.DAT's memory
DataPtr   = $0A   ; 4
TilesPtr  = $0E   ; 4
FlagsPtr  = $12   ; 4
MapPtr    = $16   ; 4
AvatarPtr = $1A   ; 4
Src       = $1E   ; 4
Scr       = $22   ; 4
Ptr       = $26   ; 4
MapW      = $2A
MapH      = $2C
PX        = $2E
PY        = $30
Facing    = $32
T0        = $34
T1        = $36
T2        = $38
T3        = $3A
Count     = $3C
Row       = $3E
Col       = $40
MulA      = $42
MB0       = $44
MB1       = $46
MulR      = $48   ; 4
Speed     = $4C
Bright    = $4E
TileCount = $50
NX        = $52
NY        = $54
ViewOff   = $56
SprTab    = $58   ; 4
SprBank   = $5C   ; 4
ObjPtr    = $60   ; 4
ChrPtr    = $64   ; 4
OccPtr    = $68   ; 4: one byte a cell - 1 a solid object, 2 a character
OccHandle = $6C   ; 4
ObjCount  = $70
ChrCount  = $72
SprId     = $74
SX        = $76
SY        = $78
SW        = $7A
SH        = $7C
BPR       = $7E
C0        = $80
C1        = $82
R0        = $84
R1        = $86
Item      = $88
ItemPtr   = $8A   ; 4
ViewX0    = $8E
ViewY0    = $90
CellX     = $92
CellY     = $94
VX        = $96   ; the Game View on the screen: left (even), top, columns, rows of 16 x 16
VY        = $98
VCols     = $9A
VRows     = $9C
HalfC     = $9E   ; the Avatar's cell in the view
HalfR     = $A0
ClipX0    = $A2   ; the view's edges, + 64 (sprites may start left of or above the screen)
ClipX1    = $A4
ClipY0    = $A6
ClipY1    = $A8
HudPtr    = $AA   ; 4
HasHud    = $AE
LblCount  = $B0
LblPtr    = $B2   ; 4
TextX     = $B6
TextY     = $B8
TalkPtr   = $BA   ; 4: the talk's code
TP        = $BE   ; 4: words to write
TalkTab   = $C2   ; 4
TalkBank  = $C6   ; 4
RSrc      = $CA   ; 4
RScr      = $CE   ; 4
T4        = $D2
T5        = $D4
SayP      = $D6   ; 4: words being written
TNamePtr  = $DA   ; 4: the tiles' names
Dst       = $DE   ; 4: copying to
SvPtr     = $E2   ; 4: a saved game being read
AtkP      = $E6   ; 4: who strikes (combat.s)
DefP      = $EA   ; 4: who is struck
CP        = $EE   ; 4: the character whose turn it is
ViewP     = $F2   ; 4: whose stats the portrait view shows (the Avatar or a member)
MP        = $F6   ; 4: a party member
WP        = $FA   ; 4: whom a command is about (cmds.s)

SPEED_NEEDED = 560        ; loop counts in one screen refresh: a 2.8 MHz IIgs makes about 370
VIEW_X    = 80            ; where the world shows: 160 x 160 in the middle of 320 x 200
VIEW_Y    = 20
SCREEN    = $E12000       ; Super Hi-Res pixels
VIEWBUF   = $012000       ; the view drawn here first (bank $01, shadowing off), then copied to the screen at once
SCB       = $E19D00
PALETTE   = $E19E00

start:
        rep #$30
        .a16
        .i16
        sta UserId              ; (direct page)
        sep #$20                ; the data bank: the data segment's (asm816 puts the program's data there)
        .a8
        lda #bank(MyBank)
        pha
        plb
        rep #$20
        .a16
        tool $0201              ; TLStartUp
        pha
        tool $0202              ; MMStartUp
        pla
        sta UserId
        sep #$20
        .a8
        phb                     ; MyBank: the data's bank (pointers to the program's own data use it)
        pla
        sta MyBank
        stz MyBank+1
        rep #$20
        .a16
        jsr MakeMaskTable
        jsr SpeedCheck          ; carry set: accelerated
        php
        ; the tools: QuickDraw II, the Event Manager, the Window Manager (for the alert)...
        pha
        pha
        lda UserId
        pha
        pea 0
        pea #bank(StartStop)
        pea #StartStop
        tool $1801              ; StartUpTools
        pla
        sta SSRef
        pla
        sta SSRef+2
        bcc .tools
        plp
        jmp FailQuit
.tools:
        plp
        bcs .fast
        lda #AlertSlow
        ldx #bank(AlertSlow)
        jsr Alert
        jmp Quit
.fast:
        tool $CA04              ; InitCursor: the arrow, not the watch
        pea 4                   ; words drawn letters only (modeForeCopy), no box of the background colour round them -
        tool $9C04              ; SetTextMode: as on Windows, on the HUD's picture (seen in KEGS, b759)
        jsr ViewBuffer          ; bank $01's screen-sized memory for the view, shadowing off
        stz Handle              ; (b1101: LoadData makes GAME.DAT's memory the first time)
        stz Handle+2
        jsr LoadDisks           ; a game on floppies: which file is on which disk - before GAME.DAT (its GFX pieces)
        jsr LoadData
        bcc .loaded
        lda #AlertNoData
        ldx #bank(AlertNoData)
        jsr Alert
        jmp Quit
.loaded:
        jsr ParseData
        bcc .parsed
        lda #AlertBadData
        ldx #bank(AlertBadData)
        jsr Alert
        jmp Quit
.parsed:
        jsr FontSetUp           ; the game's own font for every word (sprite.s)
        jsr KeysLoad            ; what the player changed of the keys (actkeys.s)
        jsr MakeOcc
        bcc .occ
        lda #AlertNoMemory
        ldx #bank(AlertNoMemory)
        jsr Alert
        jmp Quit
.occ:
        jsr VblInstall          ; the music on the vertical blank - NTSC only (vbl.s - b1148)
        jsr ApplySchedules      ; everyone to their period's activity (schedule.s)
        jsr PreloadSwapSound
        tool $9004              ; HideCursor
        jsr ShowTitle           ; the title menu first (title.s)
        tool $9104              ; ShowCursor: the mouse's pointer (mouse.s)
MainLoop:
        jsr PlCheck             ; the HUD's Party List: drawn again when a member's hit points / ailment changed (partylist.s - b1106)
        jsr CurOn               ; the pointer back after drawing
        lda PendKey             ; Do Verb (cmds2.s): its key, once the world is walking again
        beq .np
        ldx Mode
        bne .np
        sta Key
        stz PendKey
        brl .disp
.np:
        jsr TimeGoesOn          ; animations, effects, music go on while keys are held too (combat.s, b762)
        pha
        pea $002A               ; mouse down, key down, auto-key
        pea #bank(EvRec)
        pea #EvRec
        tool $0A06              ; GetNextEvent
        pla
        bne .ev
        jsr HeldArrow           ; an arrow still held: the next step, as Windows walks on (walk.s; issues.odt 2026-12-08)
        bcc .idle
        sta Key
        brl .disp
.idle:  jsr IdleTurn            ; nothing pressed: the world goes on (combat.s)
        bra MainLoop
.ev:
        lda EvRec               ; a click: as a key, or done (mouse.s)
        cmp #1
        bne .keyev
        lda Mode                ; Cinema Mode / Forbid Controls: no clicks on the world (cmds.s)
        bne .click
        jsr NoControls
        bcc .click
        brl MainLoop
.click:
        jsr MouseDown
        bcs .mkey
        brl MainLoop
.mkey:  cmp #$100                ; a custom button: its event (hud.s)
        bcc .mk2
        jsr HudButton
        brl MainLoop
.mk2:   sta Key
        bra .disp
.keyev: lda EvRec               ; an arrow's repeat after it was let go (queued while drawing): no step - Windows stops
        cmp #5                  ; the moment the key is up (b768)
        bne .kd
        jsr KeyHeld
        bcs .kd
        brl MainLoop
.kd:    stz WkArrow             ; (a key: an arrow sets it again - walk.s)
        lda EvMsg
        and #$007F
        sta Key
        lda Mode                ; walking: a key pressed as the action it is now (actkeys.s: the keys can change;
        bne .disp               ; a click on a HUD button is its action's own)
        lda Key                 ; a custom panel's key first (hudlive.s)
        jsr PanelKey
        bcc .pk
        brl MainLoop
.pk:    lda KyOff               ; Keys forbidden (cmds.s): only the arrows walk
        beq .ka
        lda Key
        cmp #$08
        beq .ka
        cmp #$15
        beq .ka
        cmp #$0A
        beq .ka
        cmp #$0B
        beq .ka
        brl MainLoop
.ka:    lda Key
        jsr MapKey
        sta Key
.disp:
        lda Mode
        bne .modes
        lda AvDead              ; dead, and an event that went on after it (a cannon's page) took the key wait away: still a key ->
        beq .live               ; the title menu (b857)
        jsr DeadKey
        brl MainLoop
.live:
        brl .walk
.modes: cmp #4
        bne .m5
        brl .cur
.m5:    cmp #5
        bne .m6
        brl .inv
.m6:    cmp #6
        bne .not6
        lda Key                 ; the quit question
        jsr QuitKey
        brl MainLoop
.not6:  cmp #7
        bne .not7
        jsr DeadKey             ; the Avatar dead: a key (combat.s)
        brl MainLoop
.not7:  cmp #8
        bne .not8
        lda Key                 ; Rest's hours (stats.s)
        jsr RestKey
        brl MainLoop
.not8:  cmp #9
        bne .not9
        lda Key                 ; Cast's syllables (magic.s)
        jsr CastKey
        jsr AfterTurn
        brl MainLoop
.not9:  cmp #10
        bne .not10
        lda Key                 ; <more> (read.s)
        jsr MoreKey
        brl MainLoop
.not10: cmp #12
        bcc .not12
        cmp #14
        bcs .not12
        lda Key                 ; the title menu, its Acknowledgments (title.s)
        jsr TitleKey
        brl MainLoop
.not12: cmp #14
        bne .not14
        lda Key                 ; a haggling offer typed (haggle.s)
        jsr HaggleKey
        brl MainLoop
.not14: cmp #15
        bne .not15
        lda Key                 ; who guards while the party rests (stats.s)
        jsr GuardKey
        brl MainLoop
.not15: cmp #16
        bne .not16
        lda Key                 ; a Scene Choice's answer (levels.s)
        jsr PickKey
        brl MainLoop
.not16: cmp #17
        bne .not17
        lda Key                 ; Input Text / Number (texts.s)
        jsr InputKey
        brl MainLoop
.not17: cmp #18
        bne .not18
        lda Key                 ; Drop's "How many? " (inventory.s)
        jsr DropCntKey
        brl MainLoop
.not18: cmp #19
        bne .not19
        lda Key                 ; a Show Text's next screenful (talk.s)
        jsr SayGoKey
        brl MainLoop
.not19: cmp #20
        bne .not20
        lda Key                 ; Wizard Eye: the arrows move it, Escape closes it (eye.s)
        jsr EyeKey
        brl MainLoop
.not20: cmp #22
        bne .not22
        lda Key                 ; Ask For Direction (cmds2.s)
        jsr AskDirKey
        brl MainLoop
.not22: cmp #2
        beq .typing
        brl MainLoop            ; the talk is running
.typing: lda Key
        jsr TalkKey
        brl MainLoop
.cur:   lda Key                 ; the verb's cursor
        jsr CursorKey
        jsr AfterTurn
        brl MainLoop
.inv:   lda Key                 ; the grid's cursor (Drop)
        jsr InvKey
        jsr AfterTurn
        brl MainLoop
.walk:  jsr NoControls          ; Cinema Mode / Forbid Controls: only quitting (cmds.s)
        bcs .cin
        lda AvDown                ; knocked out: only quitting (bodies.s)
        beq .wk
.cin:
        lda Key
        cmp #$1B
        beq .wk
        cmp #'q'
        beq .wk
        cmp #$11
        beq .wk
        brl MainLoop
.wk:    lda Key
        cmp #$1B
        beq .qj
        cmp #'q'
        beq .qj
        cmp #'Q'
        bne .nq
.qj:    brl .quit
.nq:
        jsr ViewKey             ; a panel view's key: that view (HUD Editor > Panel shows > Keys - bagscroll.s, b1194)
        bcc .nvk
        brl MainLoop
.nvk:   lda Key
        cmp #'*'
        bne .notstar
        jsr ToggleView
        brl MainLoop
.notstar:
        cmp #$13                ; Ctrl+S: save
        bne .nots
        jsr SaveGame
        brl MainLoop
.nots:  cmp #$12                ; Ctrl+R: load
        bne .notr
        jsr LoadGame
        brl MainLoop
.notr:  cmp #$11                ; Ctrl+Q: quit?
        bne .notq
        brl .quit
.notq:  cmp #' '                ; Space: pass a turn
        bne .notsp
        jsr PassTurn
        brl MainLoop
.notsp:  ora #$20                ; the verbs' letters, either case
        ldx #VERB_TALK
        cmp #'t'
        beq .verb
        ldx #VERB_LOOK
        cmp #'l'
        beq .verb
        ldx #VERB_GET
        cmp #'g'
        beq .verb
        ldx #VERB_USE
        cmp #'u'
        beq .verb
        ldx #VERB_MOVE
        cmp #'m'
        beq .verb
        ldx #VERB_ATTACK
        cmp #'a'
        beq .verb
        cmp #'b'
        bne .notb
        jsr ToggleCombat
        brl MainLoop
.notb:  lda Key                 ; 1-9 solo mode, 0 party mode, Option + 0-9 the portrait view (solo.s)
        cmp #'0'
        bcc .notd
        cmp #'9'+1
        bcs .notd
        jsr SoloKey
        brl MainLoop
.notd:  lda Key
        ora #$20
        cmp #'c'
        bne .notc
        jsr StartCast           ; (magic.s)
        brl MainLoop
.notc:  cmp #'r'
        bne .notrr
        jsr StartRest
        brl MainLoop
.notrr:
        cmp #'d'
        beq .drop
        lda Key
        jsr ArrowDelta
        bcc .none
        jsr StepOrDrive         ; a step, or the vehicle at whose controls the Avatar is (vehicles.s)
        jsr AfterTurn
.none:  brl MainLoop
.verb:  txa
        jsr StartVerb
        brl MainLoop
.drop:  jsr StartDrop
        brl MainLoop
.quit:  jsr AskQuit
        brl MainLoop

; A = a key: carry set if an arrow - T2 = dx, T3 = dy, A = the facing (0 south, 1 north, 2 east, 3 west).
ArrowDelta:
        stz T2
        stz T3
        cmp #$0B                ; up
        bne .n1
        dec T3
        lda #1
        sec
        rts
.n1:    cmp #$0A                ; down
        bne .n2
        inc T3
        lda #0
        sec
        rts
.n2:    cmp #$15                ; right
        bne .n3
        inc T2
        lda #2
        sec
        rts
.n3:    cmp #$08                ; left
        bne .no
        dec T2
        lda #3
        sec
        rts
.no:    clc
        rts

; ---- leaving ----
; Shadowing as it was before the game.
ShadowBack:
        sep #$20
        .a8
        lda Shadow
        sta >$E0C035
        rep #$20
        .a16
        rts

Quit:
        jsr ShadowBack
        rep #$30
        lda Handle
        ora Handle+2
        beq .nohandle
        lda Handle+2
        pha
        lda Handle
        pha
        tool $1002              ; DisposeHandle
.nohandle:
        lda OccHandle
        ora OccHandle+2
        beq .noocc
        lda OccHandle+2
        pha
        lda OccHandle
        pha
        tool $1002
.noocc:
        jsr VblRemove           ; (the heartbeat task off first - vbl.s)
        pea 0
        lda SSRef+2
        pha
        lda SSRef
        pha
        tool $1901              ; ShutDownTools
FailQuit:
        rep #$30
        lda UserId
        pha
        tool $0302              ; MMShutDown
        tool $0301              ; TLShutDown
        gsos $2029,QuitParms    ; back to the desktop
        brk $00

; ---- the accelerator ----
; Counts loops of the same work through one screen refresh (60 a second): an accelerated IIgs makes far more.
SpeedCheck:
        php
        sei
        sep #$20
        .a8
        lda >$E0C036            ; the IIgs's own speed: fast (2.8 MHz), never the 1 MHz setting
        ora #$80
        sta >$E0C036
.w0:    lda >$E0C019
        bmi .w0
.w1:    lda >$E0C019
        bpl .w1
        ldx #0
.l1:    ldy #20
.i1:    dey
        bne .i1
        inx
        beq .over
        lda >$E0C019
        bmi .l1
.l2:    ldy #20
.i2:    dey
        bne .i2
        inx
        beq .over
        lda >$E0C019
        bpl .l2
        rep #$20
        .a16
        stx Speed
        cpx #SPEED_NEEDED
        bcs .yes
        plp
        clc
        rts
.over:  rep #$20
        .a16
        ldx #$FFFF
        stx Speed
.yes:   plp
        sec
        rts

; ---- an alert: A = the text's address, X = its bank (a C string: "42/words/^Quit") ----
Alert:
        sta T0
        stx T1
        tool $9104              ; ShowCursor (the alert needs the pointer)
        pha
        pea 0
        pea 0
        pea 0
        lda T1
        pha
        lda T0
        pha
        tool $590E              ; AlertWindow
        pla
        rts

; ---- GAME.DAT ----
; (b1101, the user 2026-12-29) GAME.DAT: an 18-byte header - "SCX1", the whole size, where the gap starts, its length, how many
; GFX pieces - then the game scrambled. Disk mode: the gap (the pictures' bytes) is in GFX.1, GFX.2... on other floppies, read into
; it the first time (a restart keeps them: they never change). Then unscrambled (Unscr). Carry set: no GAME.DAT, or not this kind.
LoadData:
        lda #DataName           ; (DISKS.DAT, read first, left its own path here)
        sta OpenPath
        lda MyBank
        sta OpenPath+2
        gsos $2010,OpenParms
        bcc .open
        rts
.open:
        lda OpenRef
        sta ReadRef
        sta CloseRef
        lda #HdrBuf             ; the header
        sta ReadBuf
        lda MyBank
        sta ReadBuf+2
        lda #18
        sta ReadReq
        stz ReadReq+2
        gsos $2012,ReadParms
        bcc .hok
        brl .close
.hok:   lda HdrBuf
        cmp #$4353              ; "SC"
        bne .bad
        lda HdrBuf+2
        cmp #$3158              ; "X1"
        beq .kind
.bad:   sec
        brl .close
.kind:  stz GfxWant
        lda Handle              ; a restart: the same memory, the pictures already in it
        ora Handle+2
        bne .have
        pha
        pha
        lda HdrBuf+6
        pha
        lda HdrBuf+4
        pha
        lda UserId
        pha
        pea $C000               ; locked, fixed
        pea 0
        pea 0
        tool $0902              ; NewHandle
        pla
        sta Handle
        pla
        sta Handle+2
        bcc .new
        brl .close
.new:   lda #1
        sta GfxWant
.have:  ldy #2
        lda [Handle],y
        sta DataPtr+2
        lda [Handle]
        sta DataPtr
        lda DataPtr             ; before the gap
        sta ReadBuf
        lda DataPtr+2
        sta ReadBuf+2
        lda HdrBuf+8
        sta ReadReq
        lda HdrBuf+10
        sta ReadReq+2
        gsos $2012,ReadParms
        bcs .close
        lda HdrBuf+8            ; after it: at the gap's start + its length
        clc
        adc HdrBuf+12
        sta GapEnd
        lda HdrBuf+10
        adc HdrBuf+14
        sta GapEnd+2
        lda DataPtr
        clc
        adc GapEnd
        sta ReadBuf
        lda DataPtr+2
        adc GapEnd+2
        sta ReadBuf+2
        lda HdrBuf+4            ; the whole - the gap's end
        sec
        sbc GapEnd
        sta ReadReq
        lda HdrBuf+6
        sbc GapEnd+2
        sta ReadReq+2
        ora ReadReq             ; nothing after the gap (hard drive mode): no read (GS/OS: end of file)
        bne .rd
        clc
        bra .close
.rd:    gsos $2012,ReadParms
.close:
        php
        gsos $2014,CloseParms
        plp
        bcc .read
        rts
.read:  lda GfxWant             ; the first time: the pictures from their GFX files
        beq .un
        lda HdrBuf+16
        beq .un
        jsr GfxLoad
        lda HdrBuf+8            ; and the gap unscrambled
        sta UsS
        lda HdrBuf+10
        sta UsS+2
        lda GapEnd
        sta UsE
        lda GapEnd+2
        sta UsE+2
        jsr Unscr
.un:    stz UsS                 ; before the gap
        stz UsS+2
        lda HdrBuf+8
        sta UsE
        lda HdrBuf+10
        sta UsE+2
        jsr Unscr
        lda GapEnd              ; after it
        sta UsS
        lda GapEnd+2
        sta UsS+2
        lda HdrBuf+4
        sta UsE
        lda HdrBuf+6
        sta UsE+2
        jsr Unscr
        clc
        rts



; Finds every part of GAME.DAT. Carry set: it isn't a Sandcastle game file of a version this player knows.
ParseData:
        lda [DataPtr]
        cmp #$4353              ; "SC"
        bne .bad
        ldy #2
        lda [DataPtr],y
        cmp #$5347              ; "GS"
        bne .bad
        ldy #4
        lda [DataPtr],y
        cmp #83
        beq .known
.bad:   sec
        rts
.known:
        ; the title: offset 40, a length byte and the text -> TitleBuf as a C string
        ldy #40
        lda [DataPtr],y
        and #$00FF
        sta Count
        ldx #0
.t:     cpx Count
        beq .tend
        iny
        sep #$20
        .a8
        lda [DataPtr],y
        sta TitleBuf,x
        rep #$20
        .a16
        inx
        bra .t
.tend:  sep #$20
        .a8
        lda #0
        sta TitleBuf,x
        rep #$20
        .a16
        ; the tiles: count, then count x 128 bytes, then count flag bytes
        lda Count
        clc
        adc #41
        jsr AtData              ; Ptr = DataPtr + A
        lda [Ptr]
        sta TileCount
        lda #2
        jsr AddPtr
        lda Ptr
        sta TilesPtr
        lda Ptr+2
        sta TilesPtr+2
        lda TileCount           ; Ptr += count * 128
        sta MulA
        lda #128
        sta MB0
        jsr Mul16
        jsr AddPtrLong
        lda Ptr
        sta FlagsPtr
        lda Ptr+2
        sta FlagsPtr+2
        lda TileCount
        jsr AddPtr
        lda Ptr                 ; the tiles' names
        sta TNamePtr
        lda Ptr+2
        sta TNamePtr+2
        lda TileCount
        asl a
        jsr AddPtr
        ; the map
        lda [Ptr]
        sta MapW
        ldy #2
        lda [Ptr],y
        sta MapH
        ldy #4
        lda [Ptr],y
        sta PX
        ldy #6
        lda [Ptr],y
        sta PY
        lda #8
        jsr AddPtr
        lda Ptr
        sta MapPtr
        lda Ptr+2
        sta MapPtr+2
        lda MapW
        sta MulA
        lda MapH
        asl a
        sta MB0
        jsr Mul16               ; width x height x 2
        jsr AddPtrLong
        ; the Avatar: frame count, then 128 bytes a frame (south, north, east, west)
        lda [Ptr]
        sta T0
        lda #2
        jsr AddPtr
        lda Ptr
        sta AvatarPtr
        lda Ptr+2
        sta AvatarPtr+2
        lda T0
        sta MulA
        lda #128
        sta MB0
        jsr Mul16
        jsr AddPtrLong
        ; the sprites: count, offsets, their size, the sprites
        lda [Ptr]
        sta MulA
        lda #4
        sta MB0
        jsr Mul16               ; count * 4
        lda #2
        jsr AddPtr
        lda Ptr
        sta SprTab
        lda Ptr+2
        sta SprTab+2
        jsr AddPtrLong
        lda [Ptr]
        sta MulR
        ldy #2
        lda [Ptr],y
        sta MulR+2
        lda #4
        jsr AddPtr
        lda Ptr
        sta SprBank
        lda Ptr+2
        sta SprBank+2
        jsr AddPtrLong
        lda [Ptr]               ; the animated sprites' records, 10 bytes each (sprite.s)
        sta SprAnimN
        sta MulA
        lda #10
        sta MB0
        lda #2
        jsr AddPtr
        lda Ptr
        sta SprAnimPtr
        lda Ptr+2
        sta SprAnimPtr+2
        jsr Mul16
        jsr AddPtrLong
        lda [Ptr]               ; the InGameFont, a QuickDraw II font (0: the IIgs's own) - sprite.s FontSetUp
        sta FontLen
        lda #2
        jsr AddPtr
        lda Ptr
        sta FontPtr
        lda Ptr+2
        sta FontPtr+2
        lda FontLen
        inc a
        and #$FFFE
        jsr AddPtr
        lda [Ptr]               ; the text area's cursor sprite ($FFFF: none) - sprite.s
        sta CaretSpr
        lda #2
        jsr AddPtr
        ; the objects: 8 bytes each
        lda [Ptr]
        sta ObjCount
        lda #2
        jsr AddPtr
        lda Ptr
        sta ObjPtr
        lda Ptr+2
        sta ObjPtr+2
        lda ObjCount            ; 16 bytes each
        asl a
        asl a
        asl a
        asl a
        jsr AddPtr
        ; the characters: 10 bytes each
        lda [Ptr]
        sta ChrCount
        lda #2
        jsr AddPtr
        lda Ptr
        sta ChrPtr
        lda Ptr+2
        sta ChrPtr+2
        lda ChrCount            ; 64 bytes each
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        jsr AddPtr
        ; the HUD: its background (32000 bytes) if there is one, the Game View, the text area, the words
        lda [Ptr]
        sta HasHud
        lda #2
        jsr AddPtr
        lda HasHud
        beq .nohud
        lda Ptr
        sta HudPtr
        lda Ptr+2
        sta HudPtr+2
        lda #32000
        jsr AddPtr
.nohud: lda [Ptr]
        sta VX
        ldy #2
        lda [Ptr],y
        sta VY
        ldy #4
        lda [Ptr],y
        sta VCols
        ldy #6
        lda [Ptr],y
        sta VRows
        ldy #8
        lda [Ptr],y
        sta TextX
        ldy #10
        lda [Ptr],y
        sta TextY
        ldy #12
        lda [Ptr],y
        sta TextW
        ldy #14
        lda [Ptr],y
        sta TextH
        lda #16
        jsr AddPtr
        lda [Ptr]
        sta LblCount
        lda #2
        jsr AddPtr
        lda Ptr
        sta LblPtr
        lda Ptr+2
        sta LblPtr+2
        jsr ViewSetup
        jsr ParseTalk
        stz Facing
        clc
        rts

; Ptr = DataPtr + A
AtData:
        clc
        adc DataPtr
        sta Ptr
        lda DataPtr+2
        adc #0
        sta Ptr+2
        rts

; Ptr += A
AddPtr:
        clc
        adc Ptr
        sta Ptr
        lda Ptr+2
        adc #0
        sta Ptr+2
        rts

; Ptr += MulR (32 bits)
AddPtrLong:
        clc
        lda Ptr
        adc MulR
        sta Ptr
        lda Ptr+2
        adc MulR+2
        sta Ptr+2
        rts

; MulR = MulA x MB0 (32-bit result; MulA and MB0 are used up)
Mul16:
        stz MulR
        stz MulR+2
        stz MB1
        ldx #16
.l:     lda MulA                ; (no bits left: done - b762, the walk's speed)
        beq .e
        lsr MulA
        bcc .s
        clc
        lda MulR
        adc MB0
        sta MulR
        lda MulR+2
        adc MB1
        sta MulR+2
.s:     asl MB0
        rol MB1
        dex
        bne .l
        rts
.e:     ldx #0                  ; (as at the end of all 16)
        rts

; ---- the screen ----
SetupScreen:
        jsr CurOff              ; the pointer hidden while drawing (mouse.s)
        jsr SetPalette
        jmp SetupRest

; The game's palette (GAME.DAT's) as Super Hi-Res palette 0, every line in it, 320 mode - the title shows in it too (b746).
SetPalette:
        ldx #0                  ; the palette: palette 0 of Super Hi-Res
        ldy #8
.pal:   lda [DataPtr],y
        sta >PALETTE,x
        iny
        iny
        inx
        inx
        cpx #32
        bne .pal
        lda #0                  ; every line: palette 0, 320 mode
        ldx #0
.scb:   sta >SCB,x
        inx
        inx
        cpx #200
        bne .scb
        rts
SetupRest:
        lda #0
        ldx #0                  ; clear the screen
.clr:   sta >SCREEN,x
        inx
        inx
        cpx #32000
        bne .clr
        jsr FindBright
        pea 0
        tool $A204              ; SetBackColor
        lda HasHud
        beq .plain
        jmp DrawHud
.plain: lda Bright              ; the frame round the world and the words: the brightest colour
        pha
        tool $3704              ; SetSolidPenPat
        pea #bank(ViewRect)
        pea #ViewRect
        tool $5404              ; FrameRect
        lda Bright
        pha
        tool $A004              ; SetForeColor
        pea 0
        tool $A204              ; SetBackColor
        pea 8
        pea 12
        tool $3A04              ; MoveTo
        pea #bank(TitleBuf)
        pea #TitleBuf
        tool $A604              ; DrawCString
        jsr TextInit
        lda #Prompt
        jmp PrintMine

; The palette colour with the most light (red + green + blue).
FindBright:
        stz Bright
        stz T1
        ldx #0
        ldy #8
.l:     lda [DataPtr],y
        and #$000F
        sta T0
        lda [DataPtr],y
        lsr a
        lsr a
        lsr a
        lsr a
        and #$000F
        clc
        adc T0
        sta T0
        lda [DataPtr],y
        xba
        and #$000F
        clc
        adc T0
        cmp T1
        bcc .n
        sta T1
        stx Bright
.n:     iny
        iny
        inx
        cpx #16
        bne .l
        rts

; The world around the Avatar: 10 x 10 tiles, the Avatar in the middle.
DrawView:
        jsr ViewCenter          ; the Avatar, or where Move Camera / Camera Follows has the view (ext.s)
        jsr BuildNear           ; the objects near the view, for this redraw's walks (near.s)
        jsr CoverClear          ; what will be black, worked out first: no tile drawn under it (b769 - sight.s, look.s)
        jsr DrawSight
        jsr DarkCompute
        stz AnimVisible
        stz SprAnimSeen         ; (sprite.s)
        stz CvI
        stz Row
.row:
        stz Col
.col:   ldx CvI
        lda CoverTab,x
        and #$00FF
        beq .cl
        and #4                  ; a wall's square out of sight: its ground black now, the wall drawn over it (sight.s, b852)
        beq .sk2
        jsr BlackCell
.sk2:   brl .skip
.cl:    lda CvX
        clc
        adc Col
        sec
        sbc HalfC
        tax
        lda CvY
        clc
        adc Row
        sec
        sbc HalfR
        tay
        jsr MapTile
        jsr NoteAnim            ; an animated tile in sight (look.s)
        pha
        lda Row                 ; screen offset: ViewOff + row * 2560 (16 lines of 160) + col * 8
        xba
        asl a                   ; row * 512
        sta T0
        asl a
        asl a                   ; row * 2048
        clc
        adc T0
        clc
        adc ViewOff
        sta T0
        lda Col
        asl a
        asl a
        asl a
        clc
        adc T0
        tax
        pla
        jsr DrawTile
.skip:  inc CvI
        inc Col
        lda Col
        cmp VCols
        beq .nextrow
        jmp .col
.nextrow:
        inc Row
        lda Row
        cmp VRows
        beq .rowsdone
        jmp .row
.rowsdone:
        jsr DrawBlood           ; a death's blood, under everything (floor.s)
        jsr DrawObjects
        jsr DrawCharacters
        jsr AvatarHand          ; the one moved's weapon (inhand.s)
        jsr DrawAvatar
        jsr HandAfter
        jsr DrawRoofs           ; (look.s)
        jsr SightPaint          ; what can't be seen: black (sight.s)
        jsr DarkPaint           ; the darkness (look.s)
        jsr DrawWeather         ; (weather.s)
        jsr DrawFx              ; Play Animation's, over everything (fx.s)
        stz NearLive            ; (walks out of a redraw: every object - near.s)
        lda Mode                ; the crosshairs sprite: into the view before it goes on the screen (drawn after, it never showed -
        cmp #4                  ; issues.odt 2026-12-08)
        bne .nc1
        lda CrossSpr
        cmp #$FFFF
        beq .nc1
        jsr DrawCursor
.nc1:   lda NoBlit              ; (a missile's flight draws over it first - missile.s)
        bne .nb
        jsr BlitView            ; the finished view onto the screen at once
        jsr FloatDraw           ; and the floating lines over it (no text area - gcmore.s, b1137)
.nb:
        lda Mode
        cmp #4
        bne .nocur
        lda CrossSpr            ; (the sprite is in the view already; the frame is drawn on the screen)
        cmp #$FFFF
        bne .nocur
        jmp DrawCursor
.nocur: rts

; After the HUD's words: the portrait and name places, the colours, the words, the variables, the talks.
ParseTalk:
        lda LblCount            ; past the labels: 8 + length each
        sta Item
.lb:    lda Item
        beq .lbdone
        ldy #6
        lda [Ptr],y
        and #$00FF
        clc
        adc #8
        jsr AddPtr
        dec Item
        bra .lb
.lbdone:
        ldx #0
        ldy #0
.rect:  lda [Ptr],y
        sta PortX,x
        iny
        iny
        inx
        inx
        cpx #30                 ; portrait x y w h, name x y w h, text colour, keyword colour, the grid x y columns rows cell
        bne .rect
        lda #30
        jsr AddPtr
        lda GridCols            ; how many cells it shows
        sta MulA
        lda GridRows
        sta MB0
        jsr Mul16
        lda MulR
        cmp #64
        bcc .max
        lda #64
.max:   sta InvMax
        ldx #0                  ; the panel
        ldy #0
.pan:   lda [Ptr],y
        sta PanX,x
        iny
        iny
        inx
        inx
        cpx #8
        bne .pan
        lda #8
        jsr AddPtr
        lda PanW
        beq .nopan
        lda Ptr                 ; its portrait view's pixels
        sta PanPix
        lda Ptr+2
        sta PanPix+2
        lda PanW
        lsr a
        sta MulA
        lda PanH
        sta MB0
        jsr Mul16
        jsr AddPtrLong
.nopan: ldy #0                  ; the panel's views (b1194 - Windows U6GameWindow.HudPanels.cs): custom ones, default, the name's
.vw:    lda [Ptr],y             ; and the Party List's views, 4 keys
        sta VwCust,y
        iny
        iny
        cpy #16
        bcc .vw
        lda #16
        jsr AddPtr
        stz VwK
.vp:    lda VwK                 ; each custom view's picture (the panel's size, as the portrait view's)
        cmp VwCust
        bcs .vd
        asl a
        asl a
        tax
        lda Ptr
        sta VwPix,x
        lda Ptr+2
        sta VwPix+2,x
        lda PanW
        lsr a
        sta MulA
        lda PanH
        sta MB0
        jsr Mul16
        jsr AddPtrLong
        inc VwK
        bra .vp
.vd:    lda VwDef
        sta PanelView           ; (the game starts with the default view)
        lda [Ptr]               ; its words (the stats)
        sta StatCount
        lda #2
        jsr AddPtr
        lda Ptr
        sta StatPtr
        lda Ptr+2
        sta StatPtr+2
        lda StatCount
        sta Item
.sk:    lda Item
        beq .skd
        ldy #6
        lda [Ptr],y
        and #$00FF
        clc
        adc #8
        jsr AddPtr
        dec Item
        bra .sk
.skd:
        lda [Ptr]               ; the words
        sta Count
        lda #2
        jsr AddPtr
        ldx #0
.w:     lda Count
        beq .wdone
        cpx #640                ; room for 160 (more: skipped, but stepped past)
        bcs .skipw
        lda Ptr
        clc
        adc #1
        sta WordTab,x
        lda Ptr+2
        adc #0
        sta WordTab+2,x
.skipw: lda [Ptr]
        and #$00FF
        clc
        adc #2
        jsr AddPtr
        cpx #640
        bcs .nw
        stx AvatarW             ; the last word is the Avatar's name
        inx
        inx
        inx
        inx
.nw:    dec Count
        bra .w
.wdone: lda [Ptr]               ; the names
        sta Count
        lda #2
        jsr AddPtr
        ldx #0
.nm:    lda Count
        beq .nmdone
        cpx #2048
        bcs .nmskip
        lda Ptr
        clc
        adc #1
        sta >NameTab,x
        lda Ptr+2
        adc #0
        sta >NameTab+2,x
.nmskip:
        lda [Ptr]
        and #$00FF
        clc
        adc #2
        jsr AddPtr
        inx
        inx
        inx
        inx
        dec Count
        bra .nm
.nmdone:
        txa                     ; how many names (b1132: Change Name's own names after them - gcmore.s NmInit)
        lsr a
        lsr a
        sta >NameN
        jsr NmInit
        lda [Ptr]               ; the variables' starting values
        sta Count
        lda #2
        jsr AddPtr
        ldx #0
        ldy #0
.v:     lda Count
        beq .vdone
        cpx #512
        bcs .vskip
        lda [Ptr],y
        jsr SetVarNum
.vskip: iny
        iny
        inx
        inx
        dec Count
        bra .v
.vdone: tya
        jsr AddPtr
        lda [Ptr]               ; the talks
        sta MulA
        lda #4
        sta MB0
        jsr Mul16
        lda #2
        jsr AddPtr
        lda Ptr
        sta TalkTab
        lda Ptr+2
        sta TalkTab+2
        jsr AddPtrLong
        lda [Ptr]               ; all the talks' bytes (to step past them)
        sta TalkTotal
        ldy #2
        lda [Ptr],y
        sta TalkTotal+2
        lda #4
        jsr AddPtr
        lda Ptr
        sta TalkBank
        lda Ptr+2
        sta TalkBank+2
        jmp ParseSounds

; ---- the Game View ----
; From VX, VY, VCols, VRows: the Avatar's cell, the view's first byte on the screen, its edges (+ 64).
ViewSetup:
        lda VCols
        lsr a
        sta HalfC
        lda VRows
        lsr a
        sta HalfR
        lda VY                  ; ViewOff = VY * 160 + VX / 2
        asl a
        asl a
        asl a
        asl a
        asl a
        sta T0
        asl a
        asl a
        clc
        adc T0
        sta T0
        lda VX
        lsr a
        clc
        adc T0
        sta ViewOff
        lda VX
        clc
        adc #64
        sta ClipX0
        lda VCols
        asl a
        asl a
        asl a
        asl a
        clc
        adc ClipX0
        sta ClipX1
        lda VY
        clc
        adc #64
        sta ClipY0
        lda VRows
        asl a
        asl a
        asl a
        asl a
        clc
        adc ClipY0
        sta ClipY1
        rts

; The HUD's background over the whole screen, then its words.
DrawHud:
        jsr SetHudPtr           ; Change HUD Frame's picture, if one (actkeys.s)
        lda HudPtr
        sta Src
        lda HudPtr+2
        sta Src+2
        ldx #0
        ldy #0
.c:     lda [Src],y
        sta >SCREEN,x
        iny
        iny
        inx
        inx
        cpx #32000
        bne .c
        jsr DrawLabels
        jsr TextInit
        lda #Prompt
        jmp PrintMine

; The HUD's words (the member's name...).
DrawLabels:
        lda LblPtr
        sta ItemPtr
        lda LblPtr+2
        sta ItemPtr+2
        lda LblCount
        sta Item
        bra LabelList

; The portrait view's words (the stats).
DrawStats:
        jmp DrawLiveStats       ; (stats.s)

; Item words from ItemPtr: x, y, colour, length, the words, 0.
LabelList:
.l:     lda Item
        beq .text
        ldy #4                  ; its colour ($FFFF: the brightest)
        lda [ItemPtr],y
        cmp #$FFFF
        bne .col
        lda Bright
.col:   pha
        tool $A004              ; SetForeColor
        lda [ItemPtr]
        pha
        ldy #2
        lda [ItemPtr],y
        clc
        adc #8                  ; the top to the baseline
        pha
        tool $3A04              ; MoveTo
        ldy #7                  ; (1: the Avatar's name as it is now - its word, Change Name's too: b1132)
        lda [ItemPtr],y
        and #$00FF
        cmp #1
        bne .lit
        jsr LblName             ; the shown member's name, as Windows' MemberName (gcmore.s - b1147)
        lda FmtName+2
        pha
        lda FmtName
        pha
        bra .dr
.lit:   lda ItemPtr+2           ; the words: 7 bytes in, a C string
        pha
        lda ItemPtr
        clc
        adc #7
        pha
.dr:    tool $A604              ; DrawCString
        ldy #6
        lda [ItemPtr],y
        and #$00FF
        clc
        adc #8                  ; x, y, colour, length, the words, 0
        jsr NextItem
        dec Item
        bra .l
.text:  rts

; ---- objects and characters ----
; Which cells are taken: OccPtr (map width x height bytes), 1 = a solid object, 2 = a character. Carry set: no memory.
MakeOcc:
        lda MapW
        sta MulA
        lda MapH
        sta MB0
        jsr Mul16
        lda MulR                ; + 2: whole words to clear
        clc
        adc #2
        sta T0
        lda MulR+2
        adc #0
        sta T1
        pha
        pha
        lda T1
        pha
        lda T0
        pha
        lda UserId
        pha
        pea $C000
        pea 0
        pea 0
        tool $0902              ; NewHandle
        pla
        sta OccHandle
        pla
        sta OccHandle+2
        bcc .got
        rts
.got:   ldy #2
        lda [OccHandle],y
        sta OccPtr+2
        lda [OccHandle]
        sta OccPtr
        lda T0                  ; clear: (size + 2) / 2 words
        lsr T1
        ror a
        tax
        ldy #0
        lda #0
.z:     sta [OccPtr],y
        iny
        iny
        dex
        bne .z
        ; solid objects
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta Item
.o:     lda Item
        beq .chars
        ldy #6
        lda [ItemPtr],y
        and #$F000+96+256+1
        cmp CurBits1            ; solid, on this map
        bne .on
        jsr OccMark             ; every square its solid box covers (bed.s, b846)
.on:    lda #16
        jsr NextItem
        dec Item
        bra .o
.chars: lda ChrPtr
        sta ItemPtr
        lda ChrPtr+2
        sta ItemPtr+2
        lda ChrCount
        sta Item
.c:     lda Item
        beq .done
        ldy #6                  ; dead: not there
        lda [ItemPtr],y
        and #4
        bne .cn
        lda [ItemPtr]
        tax
        ldy #2
        lda [ItemPtr],y
        tay
        jsr OccAt
        sep #$20
        .a8
        lda [Ptr]
        ora #2
        sta [Ptr]
        rep #$20
        .a16
.cn:    lda #64
        jsr NextItem
        dec Item
        bra .c
.done:  jsr OccParty            ; the members' cells (party.s)
        clc
        rts

; ItemPtr += A
NextItem:
        clc
        adc ItemPtr
        sta ItemPtr
        lda ItemPtr+2
        adc #0
        sta ItemPtr+2
        rts

; Ptr = the cell X, Y of OccPtr; A = what is there (0: free)
OccAt:
        jsr WrapXY              ; (moves.s)
        stx T2
        lda MapW                ; y x width from the rows' table, as MapTile (Mul16 for every cell slowed the path search -
        cmp MtW                 ; 2026-12-09: by the mountains at 20,60)
        beq .t
        jsr MakeRows
.t:     tya
        asl a
        tax
        lda RowOf,x
        clc
        adc T2                  ; (a 256 x 256 map at most: fits in 16 bits)
        sta MulR
        stz MulR+2
        clc
        lda OccPtr
        adc MulR
        sta Ptr
        lda OccPtr+2
        adc MulR+2
        sta Ptr+2
        ldx #0                  ; (X 0 afterwards, as Mul16 left it)
        lda [Ptr]
        and #$00FF
        rts

; Every object in or next to the view, top to bottom.
DrawObjects:
        jsr ViewCorner
        stz DoI                 ; the objects near the view in a redraw (near.s)
.l:     ldx DoI
        jsr ViewAt
        bcs .go
        brl .end
.go:    lda [ItemPtr]
        tax
        ldy #2
        lda [ItemPtr],y
        tay
        ldy #6                  ; carried, gone, inside something or on another map: not here
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        ldy #10                 ; roofs: drawn last (look.s)
        lda [ItemPtr],y
        cmp #$FFFD
        beq .n
        jsr HiddenTrap          ; a hidden trap not yet sprung: not seen (floor.s)
        bcs .n
        lda [ItemPtr]
        tax
        ldy #2
        lda [ItemPtr],y
        tay
        jsr CellOnScreen
        bcc .n
        jsr ObjLooks            ; a box's look by its state; a bed showing a sleeper no longer there: its own (bed.s, b845)
        ldy #4
        lda [ItemPtr],y
        sta SprId
        jsr KiteRaise           ; a kite up: drawn up and left by its height (gcmore.s - b1147)
        jsr DrawSprite          ; (a stack on the map: only its look - how many shows in the inventory; b852)
        jsr SpotsDraw           ; the things on its spots (spots.s - b1104)
.n:     lda DoI
        clc
        adc #4
        sta DoI
        brl .l
.end:   rts

DrawCharacters:
        jsr ViewCorner
        jsr KcUpdate            ; Character Kit creatures: their bodies follow (creature.s)
        lda ChrPtr
        sta ItemPtr
        lda ChrPtr+2
        sta ItemPtr+2
        lda ChrCount
        sta Item
.l:     lda Item
        bne .go
        jsr KcDraw              ; the creatures' bodies (creature.s)
        jmp DrawParty           ; the members too (party.s)
.go:
        ldy #6                  ; dead: not there
        lda [ItemPtr],y
        and #4
        beq .alive
        brl .n
.alive: lda [ItemPtr]
        tax
        ldy #2
        lda [ItemPtr],y
        tay
        jsr CellOnScreen
        bcs .on
        brl .n
.on:
        lda ItemPtr             ; Play Pose showing it (ext.s)
        ldx ItemPtr+2
        jsr PosedLook
        bcc .npl
        brl .bs
.npl:   ldy #6                  ; knocked out: its body look (bodies.s)
        lda [ItemPtr],y
        and #32
        bne .ko
        lda ItemPtr             ; asleep (a sleep potion, a spell): the same lying look (issues.odt 2026-12-29, b1088)
        ldx ItemPtr+2
        jsr AilsOf
        and #A_SLEEP
        beq .up
.ko:
        ldy #C_NAME
        lda [ItemPtr],y
        jsr BodySprite
        cmp #$FFFF
        bne .bs
.up:    jsr JoinedLook          ; a monster joined to its kind: its look by its neighbours (join.s)
        bcs .bs
        ldy #6                  ; Ultima 6: asleep in its sleeping look, sitting in its sitting look (+4, +5)
        lda [ItemPtr],y
        and #$4000
        beq .face
        lda [ItemPtr],y
        and #16
        beq .sit
        jsr SleptInBed          ; in a bed drawn with them in it: not drawn (bed.s, b845)
        bcc .slp
        brl .n
.slp:   lda #4
        bra .pose
.sit:   ldy #50                 ; its schedule's activity: sit ($80), at its spot
        lda [ItemPtr],y
        and #$0080
        beq .face
        lda [ItemPtr]
        ldy #52
        cmp [ItemPtr],y
        bne .face
        ldy #2
        lda [ItemPtr],y
        ldy #54
        cmp [ItemPtr],y
        bne .face
        lda #5
.pose:  ldy #4
        clc
        adc [ItemPtr],y
        bra .bs
.face:  jsr CharWalk            ; stepping: its Walking look (walk.s)
        bcs .bs
        jsr CharSit             ; standing on a chair: sitting (sit.s)
        bcs .bs
        ldy #8
        lda [ItemPtr],y         ; its facing
        ldy #4
        clc
        adc [ItemPtr],y         ; + its first (south) sprite
.bs:    jsr KcHeadLook          ; a creature's leader: its head picture (creature.s)
        sta SprId
        jsr CharHand            ; its weapon, behind it (inhand.s)
        jsr DrawSprite
        jsr HandAfter           ; or over it
.n:     lda #64
        jsr NextItem
        dec Item
        brl .l
.end:   jmp DrawParty           ; the members too (party.s)

; ViewX0, ViewY0: the map cell at the view's top left.
ViewCorner:
        lda CvX
        sec
        sbc HalfC
        sta ViewX0
        lda CvY
        sec
        sbc HalfR
        sta ViewY0
        rts

; CvX, CvY: the view's middle - the Avatar's cell, Move Camera's spot (CamOn 1), or the one Camera Follows (CamOn 2).
ViewCenter:
        lda CamOn
        beq .av
        cmp #1
        beq .spot
        lda CamRec              ; following someone: where it is now
        sta Src
        lda CamRec+2
        sta Src+2
        lda [Src]
        sta CvX
        ldy #2
        lda [Src],y
        sta CvY
        rts
.spot:  lda CamX
        sta CvX
        lda CamY
        sta CvY
        rts
.av:    lda PX
        sta CvX
        lda PY
        sta CvY
        rts

; EyeX, EyeY: where sight and light are judged from - the one Camera Follows, else the Avatar (Windows LightEye).
ViewEye:
        lda CamOn
        cmp #2
        bne .av
        lda CvX
        sta EyeX
        lda CvY
        sta EyeY
        rts
.av:    lda PX
        sta EyeX
        lda PY
        sta EyeY
        rts

CvX:      .dw 0
CvY:      .dw 0
EyeX:     .dw 0
EyeY:     .dw 0
CamOn:    .dw 0
CamX:     .dw 0
CamY:     .dw 0
CamRec:   .dw 0,0

; Cell X, Y: carry set if a sprite standing there can show (columns -1 to 10, rows 0 to 10 of the view);
; CellX, CellY = the cell's top left on the screen.
CellOnScreen:
        txa
        sec
        sbc ViewX0
        jsr ShortX              ; (a map that wraps around: the near copy - moves.s)
        clc
        adc #1
        sta T3
        lda VCols
        inc a
        inc a
        cmp T3                  ; columns -1 to VCols
        beq .no
        bcc .no
        lda T3
        asl a
        asl a
        asl a
        asl a
        clc
        adc ClipX0
        sec
        sbc #16
        sta CellX               ; + 64, as the clip edges
        tya
        sec
        sbc ViewY0
        jsr ShortY
        sta T3
        lda VRows
        inc a
        cmp T3                  ; rows 0 to VRows
        beq .no
        bcc .no
        lda T3
        asl a
        asl a
        asl a
        asl a
        clc
        adc ClipY0
        sta CellY
        sec
        rts
.no:    clc
        rts

; Draws sprite SprId standing on the cell at CellX, CellY (its bottom middle), clipped to the view; colour 0 see-through.
; An animated one: its frame now (sprite.s); SprId as it was after.
DrawSprite:
        lda SprId
        pha
        jsr SprAnimSwap
        jsr DrawSprite0
        pla
        sta SprId
        rts
DrawSprite0:
        lda SprId
        asl a
        asl a
        tay
        lda [SprTab],y
        sta T0
        iny
        iny
        lda [SprTab],y
        and #$00FF              ; (the top byte: its animation - sprite.s)
        sta T1
        clc
        lda SprBank
        adc T0
        sta Src
        lda SprBank+2
        adc T1
        sta Src+2
        lda [Src]
        sta SW
        ldy #2
        lda [Src],y
        sta SH
        lda #4
        clc
        adc Src
        sta Src
        lda Src+2
        adc #0
        sta Src+2
        lda SW
        lsr a
        sta BPR
        sta T0                  ; SX = CellX + 8 - width / 2 (pixels: as Windows' bottom middle - it took width / 4, and
                                ; every object stood 4 pixels right of its square: a strip beside a wall - b852)
        lda HkForce             ; (a thing on a spot - spots.s: at HkFX, HkFY)
        beq .cxy
        lda HkFX
        sta SX
        lda HkFY
        sta SY
        bra .dxy
.cxy:   lda CellX
        clc
        adc #8
        sec
        sbc T0
        sta SX
        lda CellY               ; SY = CellY + 16 - height
        clc
        adc #16
        sec
        sbc SH
        sta SY
.dxy:
        ; the columns (bytes) that show
        stz C0
        lda SX
        cmp ClipX1
        bcc .x1
        rts
.x1:    cmp ClipX0
        bcs .x2
        lda ClipX0
        sec
        sbc SX
        lsr a
        sta C0
.x2:    lda ClipX1
        sec
        sbc SX
        lsr a
        cmp BPR
        bcc .x3
        lda BPR
.x3:    sta C1
        cmp C0
        beq .out
        bcc .out
        ; the rows that show
        stz R0
        lda SY
        cmp ClipY1
        bcs .out
        cmp ClipY0
        bcs .y2
        lda ClipY0
        sec
        sbc SY
        sta R0
.y2:    lda ClipY1
        sec
        sbc SY
        cmp SH
        bcc .y3
        lda SH
.y3:    sta R1
        cmp R0
        beq .out
        bcs .draw
.out:   rts
.draw:  ldx R0                  ; Src += R0 rows
.skip:  cpx #0
        beq .scr
        lda Src
        clc
        adc BPR
        sta Src
        lda Src+2
        adc #0
        sta Src+2
        dex
        bra .skip
.scr:   lda SY                  ; Scr = $E12000 + (SY - 64 + R0) * 160 + (SX - 64) / 2
        clc
        adc R0
        sec
        sbc #64
        asl a
        asl a
        asl a
        asl a
        asl a                   ; * 32
        sta T0
        asl a
        asl a                   ; * 128
        clc
        adc T0
        sta T0
        lda SX
        sec
        sbc #64
        cmp #$8000              ; halved keeping its sign: it may start left of the screen
        ror a
        clc
        adc T0
        clc
        adc #$2000
        sta Scr
        lda #$0001  ; the view is drawn off the screen (VIEWBUF)
        sta Scr+2
        lda R1
        sec
        sbc R0
        sta Count
        ; on into BlitRows

; Count rows from Src (BPR bytes a row) to Scr (160 a row), bytes C0 to C1 of each; colour 0 see-through.
BlitRows:
.row:   lda #0                  ; B = 0 for TAX
        sep #$20
        .a8
        ldy C0
.b:     lda [Src],y
        beq .nb
        tax
        lda [Scr],y
        and MaskTab,x
        ora [Src],y
        sta [Scr],y
.nb:    iny
        cpy C1
        bne .b
        rep #$20
        .a16
        lda Src
        clc
        adc BPR
        sta Src
        lda Src+2
        adc #0
        sta Src+2
        lda Scr
        clc
        adc #160
        sta Scr
        dec Count
        bne .row
        rts

; A = the tile at X, Y on the map; $FFFF off the map (a map that wraps around: the other side's).
MapTile:
        jsr WrapXY              ; (moves.s)
        cpx MapW
        bcs .off                ; (negative numbers are big: off too)
        cpy MapH
        bcs .off
        stx T2
        lda MapW                ; y x width from the rows' table (b762: Mul16 for every cell cost the walk)
        cmp MtW
        beq .t
        jsr MakeRows
.t:     tya
        asl a
        tax
        lda RowOf,x
        clc
        adc T2                  ; (a 256 x 256 map at most: y x width + x fits in 16 bits)
        sta MulR
        stz MulR+2
        asl MulR                ; * 2: a tile number is a word
        rol MulR+2
        clc
        lda MapPtr
        adc MulR
        sta Ptr
        lda MapPtr+2
        adc MulR+2
        sta Ptr+2
        lda [Ptr]
        and #$1FFF              ; (bits 14-15: sight marks - sight.s; 13: sound passes - senses.s)
        rts
.off:   lda #$FFFF
        rts

; RowOf: each row's start (y x MapW) for MapW = MtW.
MakeRows:
        lda MapW
        sta MtW
        ldx #0
        lda #0
.l:     sta RowOf,x
        clc
        adc MtW
        inx
        inx
        cpx #512
        bcc .l
        rts
MtW:      .dw $FFFF
RowOf:    .ds 512

; Draws tile A (16 x 16) at screen offset X; $FFFF: black.
DrawTile:
        cmp #$FFFF
        bne .tl
        brl .blank
.tl:
        phx                     ; an animated tile: its frame now (look.s)
        asl a
        tax
        lda RemapTab,x
        plx
        sta T0                  ; Src = TilesPtr + tile * 128
        stz T1
        ldy #7
.sh:    asl T0
        rol T1
        dey
        bne .sh
        clc
        lda TilesPtr
        adc T0
        sta Src
        lda TilesPtr+2
        adc T1
        sta Src+2
        ; 16 rows of 4 words, unrolled (b767: the view's speed)
        ldy #0
        lda [Src],y
        sta >VIEWBUF+0,x
        ldy #2
        lda [Src],y
        sta >VIEWBUF+2,x
        ldy #4
        lda [Src],y
        sta >VIEWBUF+4,x
        ldy #6
        lda [Src],y
        sta >VIEWBUF+6,x
        ldy #8
        lda [Src],y
        sta >VIEWBUF+160,x
        ldy #10
        lda [Src],y
        sta >VIEWBUF+162,x
        ldy #12
        lda [Src],y
        sta >VIEWBUF+164,x
        ldy #14
        lda [Src],y
        sta >VIEWBUF+166,x
        ldy #16
        lda [Src],y
        sta >VIEWBUF+320,x
        ldy #18
        lda [Src],y
        sta >VIEWBUF+322,x
        ldy #20
        lda [Src],y
        sta >VIEWBUF+324,x
        ldy #22
        lda [Src],y
        sta >VIEWBUF+326,x
        ldy #24
        lda [Src],y
        sta >VIEWBUF+480,x
        ldy #26
        lda [Src],y
        sta >VIEWBUF+482,x
        ldy #28
        lda [Src],y
        sta >VIEWBUF+484,x
        ldy #30
        lda [Src],y
        sta >VIEWBUF+486,x
        ldy #32
        lda [Src],y
        sta >VIEWBUF+640,x
        ldy #34
        lda [Src],y
        sta >VIEWBUF+642,x
        ldy #36
        lda [Src],y
        sta >VIEWBUF+644,x
        ldy #38
        lda [Src],y
        sta >VIEWBUF+646,x
        ldy #40
        lda [Src],y
        sta >VIEWBUF+800,x
        ldy #42
        lda [Src],y
        sta >VIEWBUF+802,x
        ldy #44
        lda [Src],y
        sta >VIEWBUF+804,x
        ldy #46
        lda [Src],y
        sta >VIEWBUF+806,x
        ldy #48
        lda [Src],y
        sta >VIEWBUF+960,x
        ldy #50
        lda [Src],y
        sta >VIEWBUF+962,x
        ldy #52
        lda [Src],y
        sta >VIEWBUF+964,x
        ldy #54
        lda [Src],y
        sta >VIEWBUF+966,x
        ldy #56
        lda [Src],y
        sta >VIEWBUF+1120,x
        ldy #58
        lda [Src],y
        sta >VIEWBUF+1122,x
        ldy #60
        lda [Src],y
        sta >VIEWBUF+1124,x
        ldy #62
        lda [Src],y
        sta >VIEWBUF+1126,x
        ldy #64
        lda [Src],y
        sta >VIEWBUF+1280,x
        ldy #66
        lda [Src],y
        sta >VIEWBUF+1282,x
        ldy #68
        lda [Src],y
        sta >VIEWBUF+1284,x
        ldy #70
        lda [Src],y
        sta >VIEWBUF+1286,x
        ldy #72
        lda [Src],y
        sta >VIEWBUF+1440,x
        ldy #74
        lda [Src],y
        sta >VIEWBUF+1442,x
        ldy #76
        lda [Src],y
        sta >VIEWBUF+1444,x
        ldy #78
        lda [Src],y
        sta >VIEWBUF+1446,x
        ldy #80
        lda [Src],y
        sta >VIEWBUF+1600,x
        ldy #82
        lda [Src],y
        sta >VIEWBUF+1602,x
        ldy #84
        lda [Src],y
        sta >VIEWBUF+1604,x
        ldy #86
        lda [Src],y
        sta >VIEWBUF+1606,x
        ldy #88
        lda [Src],y
        sta >VIEWBUF+1760,x
        ldy #90
        lda [Src],y
        sta >VIEWBUF+1762,x
        ldy #92
        lda [Src],y
        sta >VIEWBUF+1764,x
        ldy #94
        lda [Src],y
        sta >VIEWBUF+1766,x
        ldy #96
        lda [Src],y
        sta >VIEWBUF+1920,x
        ldy #98
        lda [Src],y
        sta >VIEWBUF+1922,x
        ldy #100
        lda [Src],y
        sta >VIEWBUF+1924,x
        ldy #102
        lda [Src],y
        sta >VIEWBUF+1926,x
        ldy #104
        lda [Src],y
        sta >VIEWBUF+2080,x
        ldy #106
        lda [Src],y
        sta >VIEWBUF+2082,x
        ldy #108
        lda [Src],y
        sta >VIEWBUF+2084,x
        ldy #110
        lda [Src],y
        sta >VIEWBUF+2086,x
        ldy #112
        lda [Src],y
        sta >VIEWBUF+2240,x
        ldy #114
        lda [Src],y
        sta >VIEWBUF+2242,x
        ldy #116
        lda [Src],y
        sta >VIEWBUF+2244,x
        ldy #118
        lda [Src],y
        sta >VIEWBUF+2246,x
        ldy #120
        lda [Src],y
        sta >VIEWBUF+2400,x
        ldy #122
        lda [Src],y
        sta >VIEWBUF+2402,x
        ldy #124
        lda [Src],y
        sta >VIEWBUF+2404,x
        ldy #126
        lda [Src],y
        sta >VIEWBUF+2406,x
        rts
.blank: lda #16
        sta Count
        lda #0
.b:     sta >VIEWBUF,x
        sta >VIEWBUF+2,x
        sta >VIEWBUF+4,x
        sta >VIEWBUF+6,x
        txa
        clc
        adc #160
        tax
        lda #0
        dec Count
        bne .b
        rts

; The Avatar in the middle of the view (cell 5, 5), colour 0 see-through.
DrawAvatar:
        lda SoloCtl             ; a member moved (solo.s): its own sprite where it stands
        beq .av
        ldx PX
        ldy PY
        jsr CellOnScreen
        bcs .on0
        rts
.on0:   lda AvDown
        beq .ms
        lda AvRec+14             ; (its name: C_NAME)
        jsr BodySprite
        cmp #$FFFF
        bne .sp
.ms:    lda AvRec+4
        clc
        adc Facing
.sp:    sta SprId
        jmp DrawSprite
.av:    lda #AvRec              ; Play Pose showing the Avatar (ext.s)
        ldx MyBank
        jsr PosedLook
        bcc .av2
        sta SprId
        ldx PX
        ldy PY
        jsr CellOnScreen
        bcc .nv
        jmp DrawSprite
.av2:   lda AvDown              ; the Avatar drawn where it stands, as a sprite (b761: always - its looks' frames play)
        bne .av1
        lda #AvRec              ; asleep (a sleep potion, a spell): lying in the knocked-out look (issues.odt 2026-12-29, b1088)
        ldx MyBank
        jsr AilsOf
        and #A_SLEEP
        bne .av1s
        ldx PX
        ldy PY
        jsr CellOnScreen
        bcc .nv
        jsr RideLook            ; riding: the vehicle's look (ride.s)
        bcs .spr
        lda LkAv                ; a changed look (ext.s): that one
        bne .lk
        jsr AvWalk              ; stepping: his Walking look (walk.s)
        bcs .spr
        jsr AvSit               ; standing on a chair: sitting (sit.s)
        bcs .spr
.lk:    lda AvRec+4
        clc
        adc Facing
.spr:   sta SprId
        jsr AvFresh             ; a new look: from its first frame (walk.s)
        jmp DrawSprite
.av1:   lda AvDown              ; knocked out: its body look (bodies.s)
        beq .norm
.av1s:  lda AvBody
        cmp #$FFFF
        beq .norm
        sta SprId
        ldx PX
        ldy PY
        jsr CellOnScreen
        bcc .nv
        jmp DrawSprite
.nv:    rts
.norm:  lda Facing              ; Src = AvatarPtr + facing * 128
        xba
        lsr a
        clc
        adc AvatarPtr
        sta Src
        lda AvatarPtr+2
        adc #0
        sta Src+2
        lda HalfR               ; Scr = $E12000 + ViewOff + HalfR * 2560 + HalfC * 8
        xba
        asl a
        sta T0
        asl a
        asl a
        clc
        adc T0
        sta T0
        lda HalfC
        asl a
        asl a
        asl a
        clc
        adc T0
        clc
        adc ViewOff
        clc
        adc #$2000
        sta Scr
        lda #$0001  ; the view is drawn off the screen (VIEWBUF)
        sta Scr+2
        lda #16
        sta Count
.r:     lda #0                  ; B = 0: TAX below takes the byte alone
        sep #$20
        .a8
        ldy #0
.b:     lda [Src],y
        beq .next
        tax
        lda [Scr],y
        and MaskTab,x
        ora [Src],y
        sta [Scr],y
.next:  iny
        cpy #8
        bne .b
        rep #$20
        .a16
        lda Src
        clc
        adc #8
        sta Src
        lda Src+2
        adc #0
        sta Src+2
        lda Scr
        clc
        adc #160
        sta Scr
        dec Count
        bne .r
        rts

; MaskTab[b]: which halves of a screen byte stay under sprite byte b (a 0 half is see-through).
MakeMaskTable:
        sep #$20
        .a8
        ldx #0
.l:     txa
        and #$F0
        beq .hz
        lda #0
        bra .lo
.hz:    lda #$F0
.lo:    sta T0
        txa
        and #$0F
        beq .lz
        lda #0
        bra .st
.lz:    lda #$0F
.st:    ora T0
        sta MaskTab,x
        inx
        cpx #256
        bne .l
        rep #$20
        .a16
        rts

; Walks one step: T2 = dx, T3 = dy, A = the facing (0 south, 1 north, 2 east, 3 west). Walls and the map's edge stop it.
TryMove:
        jsr StepPace            ; Windows' pace: 4.5 squares a second at most (walk.s, b769)
        sta Facing
        ldx #1                  ; an arrow: Walking while it is held (walk.s AvWalk)
        stx WkArrow
        lda PX
        clc
        adc T2
        sta NX
        lda PY
        clc
        adc T3
        sta NY
        ldx NX                  ; over the seam of a map that wraps around (moves.s)
        ldy NY
        jsr WrapXY
        stx NX
        sty NY
        jsr MapTile
        cmp #$FFFF
        beq .stay
        tay
        jsr RideMay             ; riding: an Ocean vehicle on water only, a Flight one anywhere (ride.s)
        cmp #1
        beq .free
        cmp #2
        beq .stay
        lda [FlagsPtr],y        ; its flags: bit 0 walkable
        and #$0001
        beq .stay
        ldx NX                  ; a solid object or a character there stops it too (not a member: they follow)
        ldy NY
        jsr OccAt
        and #3
        beq .free
        and #1
        bne .stay
        jsr AsideForAvatar      ; a character: it steps aside, or they swap places (moves.s)
        bcc .stay
.free:
        lda PX
        sta OldX
        lda PY
        sta OldY
        lda NX
        sta PX
        lda NY
        sta PY
        jsr FollowParty         ; (party.s)
        lda #1                  ; a step: a turn
        sta TurnUsed
        jsr DrawView
        jmp SteppedEvents       ; off the old cell, onto the new one (events.s)
.stay:  lda #1
        sta TurnUsed
        jsr DrawView
        rts

        .include "talk.s"
        .include "verbs.s"
        .include "inventory.s"
        .include "sound.s"
        .include "maps.s"
        .include "save.s"
        .include "combat.s"
        .include "schedule.s"
        .include "stats.s"
        .include "party.s"
        .include "events.s"
        .include "cmds.s"
        .include "keys.s"
        .include "wear.s"
        .include "magic.s"
        .include "look.s"
        .include "title.s"
        .include "mouse.s"
        .include "owner.s"
        .include "ailments.s"
        .include "sight.s"
        .include "missile.s"
        .include "spells2.s"
        .include "expr.s"
        .include "ownev.s"
        .include "levels.s"
        .include "texts.s"
        .include "hud.s"
        .include "moves.s"
        .include "acts.s"       ; (op 45 - in the first segment: OpJump's addresses are its own)
        .include "fac.s"        ; (op 46)
        .include "pets.s"       ; (ACT 9-12)
        .include "ext.s"        ; (op 48: EXT and its subs)
        .code2                  ; the second code segment (its own bank - asm816 makes the calls between them)
        .include "money.s"      ; (op 47 - moved to the second segment, b1167)
        .include "gfxload.s"    ; GAME.DAT's GFX pieces and its unscrambling (b1101)
        .include "spots.s"      ; things on it (b1104)
        .include "partylist.s"  ; the HUD's Party List (b1106)
        .include "gcmore.s"     ; the rest of the Advanced If conditions (b1114)
        .include "read.s"  ; (moved to the second segment - b1124)
        .include "near.s"       ; the objects near the view (b769) (b1097: moved to the second segment - the first was full)
        .include "seq.s"        ; the music driver (b1071)
        .include "haggle.s"
        .include "travel.s"
        .include "liquid.s"
        .include "keg.s"        ; powder kegs (b758)
        .include "hist.s"       ; game conditions: the history, op 36 (b760)
        .include "walk.s"       ; walking looks (b761)
        .include "window.s"     ; windows, shutters, breakable glass (b762)
        .include "ride.s"       ; Ultima 6 vehicles (b766)
        .include "anim.s"       ; Play Animation Scene (b770)
        .include "break.s"
        .include "fx.s"
        .include "bed.s"
        .include "spellsys.s"
        .include "music.s"
        .include "weather.s"
        .include "vehicles.s"
        .include "crafting.s"
        .include "work.s"
        .include "items.s"
        .include "bodies.s"
        .include "eggs.s"
        .include "solo.s"
        .include "floor.s"
        .include "lever.s"
        .include "temp.s"
        .include "door.s"
        .include "join.s"
        .include "worn.s"
        .include "tough.s"
        .include "inhand.s"
        .include "actkeys.s"
        .include "talkstyle.s"
        .include "scene.s"
        .include "hudlive.s"
        .include "path.s"
        .include "fight.s"
        .include "turns.s"
        .include "facwar.s"
        .code3                  ; the third code segment (b1148)
        .include "vbl.s"        ; the music on the vertical blank (b1148)
        .include "bagscroll.s"  ; a long bag scrolls, its arrows (b1167)
        .include "creature.s"   ; Character Kit trail creatures (b1171)
        .include "sprite.s"
        .include "charspr.s"
        .include "qty.s"
        .include "sit.s"
        .include "weights.s"    ; the HUD's Weights piece, Ultima 6's equipped limit (b847)
        .include "linetest.s"   ; nothing dropped through a wall (b852)
        .include "selfxy.s"     ; Self_X, Self_Y (b855)
        .include "eye.s"        ; Peer, Show Map View, Wizard Eye (b849)
        .include "senses.s"     ; what monsters see, wandering (b863)
        .include "fight2.s"     ; the hit's spark, the grid's cursor, readying, Move of a stack (b868)
        .include "cmds2.s"      ; Ask For Direction, Do Verb, Set Wind, Fire Missile (b850)
        .include "kit.s"        ; Object Kits as one body (b895)
        .code1

; The Disk Swap screen's sound, loaded now if it is here (it can't come from a disk that isn't in).
PreloadSwapSound:
        lda SwapSnd
        cmp SndCount
        bcs .out
        sta SndNow
        jsr SoundName
        lda #FileName
        jsr LocalPath
        jsr LoadFile
        bcs .out
        lda SndNow
        asl a
        asl a
        tax
        lda LoadAddr
        sta >SndAddr,x
        lda LoadAddr+2
        sta >SndAddr+2,x
.out:   rts

; ---- data ----
StartStop:
        .dw 0                   ; flags
        .dw $0000               ; 320 mode
        .dw 0                   ; no resource file
        .dd 0                   ; direct page: StartUpTools gets it
        .dw 11                  ; tools:
        .dw $03,$0000           ; Miscellaneous Tool Set
        .dw $04,$0000           ; QuickDraw II
        .dw $06,$0000           ; Event Manager
        .dw $0E,$0000           ; Window Manager
        .dw $10,$0000           ; Control Manager
        .dw $0F,$0000           ; Menu Manager
        .dw $12,$0000           ; QuickDraw II Auxiliary
        .dw $14,$0000           ; LineEdit
        .dw $15,$0000           ; Dialog Manager
        .dw $16,$0000           ; Scrap Manager
        .dw $08,$0000           ; Sound Tool Set

OpenParms:
        .dw 2
OpenRef:
        .dw 0
OpenPath:
        .dd DataName
EofParms:
        .dw 2
EofRef:
        .dw 0
EofLen:
        .dd 0
ReadParms:
        .dw 4
ReadRef:
        .dw 0
ReadBuf:
        .dd 0
ReadReq:
        .dd 0
ReadGot:
        .dd 0
CloseParms:
        .dw 1
CloseRef:
        .dw 0
QuitParms:
        .dw 0

DataName:
        .gsstr "9:GAME.DAT"
HdrBuf:   .ds 18                ; GAME.DAT's header (b1101)
GapEnd:   .dd 0
GfxWant:  .dw 0
GfxK:     .dw 0
GfxAt:    .dd 0
UsS:      .dd 0
UsE:      .dd 0
UsB:      .dw 0
UsK:      .dw 0
UsBS:     .dw 0
UsEnd:    .dw 0
UsY:      .dw 0
AlertGfx: .cstr "42/Put in the game disk with the pictures (GFX), then Try Again./^Try Again/Quit"

ViewRect:                       ; top, left, bottom, right
        .dw VIEW_Y-2, VIEW_X-2, VIEW_Y+162, VIEW_X+162

EvRec:
        .dw 0                   ; what
EvMsg:
        .dd 0                   ; message
        .dd 0                   ; when
        .dd 0                   ; where
        .dw 0                   ; modifiers

AlertSlow:
        .cstr "42/This game needs an Apple IIgs with an accelerator card (a TransWarp GS, a ZipGS or another). This Apple IIgs runs at its own speed./^Quit"
AlertNoData:
        .cstr "42/GAME.DAT, the game itself, is missing: keep it in the same folder as this program./^Quit"
AlertNoMemory:
        .cstr "42/There is not enough memory for the game./^Quit"
AlertBadData:
        .cstr "42/GAME.DAT was made for another version of this player. Build the game again with the editor./^Quit"
Prompt:
        .cstr ">"
Dash:
        .cstr "-"
ByeWord:
        .db "bye",0
Key:      .dw 0
Mode:     .dw 0                 ; 0 walking, 1 Talk- which way, 2 typing a word, 3 the talk running
MyBank:   .dw 0
PenX:     .dw 0
PenY:     .dw 0
SpaceW:   .dw 0
RX:       .dw 0
RY:       .dw 0
RW:       .dw 0
RH:       .dw 0
TxtAt:    .dw 0
WordKey:  .dw 0
WordEnd:  .dw 0
TPC:      .dw 0
SayLen:   .dw 0
PWWidth:  .dw 0
PWEnd:    .dw 0
AskPC:    .dw 0
InLen:    .dw 0
TalkPortrait: .dw 0
NamePtr:  .dd 0
TextW:    .dw 0
TextH:    .dw 0
PortX:    .dw 0                 ; portrait x y w h, name x y w h, text colour, keyword colour (as GAME.DAT has them)
PortY:    .dw 0
PortW:    .dw 0
PortH:    .dw 0
NameX:    .dw 0
NameY:    .dw 0
NameW:    .dw 0
NameH:    .dw 0
TxtColor: .dw 0
KeyColor: .dw 0
GridX:    .dw 0                 ; the carried things' grid (as GAME.DAT has it, right after KeyColor)
GridY:    .dw 0
GridCols: .dw 0
GridRows: .dw 0
GridCell: .dw 0
InvMax:   .dw 0
InvCount: .dw 0
InvCol:   .dw 0
InvSel:   .dw 0
InvList:  .ds 384
DropRec:  .dd 0
PanX:     .dw 0                 ; the panel (as GAME.DAT has it)
PanY:     .dw 0
PanW:     .dw 0
PanH:     .dw 0
PanPix:   .dd 0
StatPtr:  .dd 0
StatCount: .dw 0
PanelView: .dw 0                ; 0 the inventory, 1 the portrait and the stats, 2-3 the maker's own views (b1194)
VwCust:   .dw 0                 ; (b1194) the custom views (0-2)
VwDef:    .dw 0                 ;   the default view
VwName:   .dw $FF               ;   the Member Name's view ($FF every view)
VwParty:  .dw $FF               ;   the Party List's view
VwKeys:   .dw 0,0,0,0           ;   each view's key (the character typed; 0 none)
VwPix:    .dd 0,0               ;   the custom views' pictures
VwK:      .dw 0
CurMap:   .dw 0                 ; the map the Avatar is on
CurBits:  .dw 0                 ;   its number in an object's flags (the top 4 bits)
CurBits1: .dw 1                 ;   and solid
MapCount: .dw 1
MapTab:   .ds 512               ; 16 maps, 32 bytes each: width, height, start x, y, cells, characters, events, loaded
EvCount:  .dw 0
EvPtr:    .dd 0
GoMap:    .dw 0
GoX:      .dw 0
GoY:      .dw 0
OpenBag:  .dw $FFFF             ; the bag open in the grid (its object number; $FFFF none)
MoveIdx:  .dw $FFFF             ; Move: the thing picked first ($FFFF: none yet)
Into:     .dw 0
GridHas:  .dw 0                 ; the grid's pick: something there, and what
GridRec:  .dd 0
WasIn:    .dw 0
SpX:      .dw 0
SpY:      .dw 0
ListLen:  .dw 0
ListBuf:  .ds 104               ; what spilled out of a container: names, ", " between
NumBuf:   .ds 6                 ; the disk's number in figures (the Disk Swap screen's {0})
TalkTotal: .dd 0
SndCount: .dw 0
SndNow:   .dw 0
SndVolNow: .dw 0
Gen:      .dw 0
        .far                    ; (far data: its own bank - long addresses only, b769)
SndLen:   .ds 1024              ; 256 sounds: their lengths (4 bytes)
SndAddr:  .ds 1024              ;   where they are once loaded (0: not yet)
        .near
SndFreq:  .ds 512               ;   the Sound Tool Set's frequency offset
SndVol:   .ds 512               ;   their volume
SndBlock: .ds 18                ; FFStartSound's parameters: waveStart, waveSize, freqOffset, docBuffer, bufferSize, nextWavePtr, volSetting
SwapHasPic: .dw 0
SwapPic:  .dd 0
SwapFrames: .dw 0
SwapFrameTab: .dd 0
SwapAX:   .dw 0
SwapAY:   .dw 0
SwapTX:   .dw 0
SwapTY:   .dw 0
SwapTC:   .dw 0
SwapMsg:  .dd 0
SwapSnd:  .dw 0
SwapFrame: .dw 0
SwapTick: .dw 0
WantDisk: .dw 0
DiskCount: .dw 0
DiskTab:  .ds 256               ; 32 disks: their ProDOS name, their name shown (4 bytes each)
FileCount: .dw 0
FileTab:  .dd 0
FileName: .ds 20
PathBuf:  .ds 66                ; a GS/OS path: its length, then its letters
LoadHandle: .dd 0
LoadAddr: .dd 0
LoadSize: .dd 0
DisksName:
        .cstr "DISKS.DAT"
AvatarW:  .dw 0
WordTab:  .ds 640                ; up to 160 words (b752: 128 were full)
        .far                    ; (far data: its own bank - long addresses only, b769)
NameTab:  .ds 2048
        .near
Verb:     .dw 0
Kind:     .dw 0
CurX:     .dw 0
CurY:     .dw 0
CurRect:  .dw 0,0,0,0
ObjRec:   .dd 0
FmtName:  .dd 0
FmtBuf:   .ds 128
InBuf:    .ds 34
WBuf:     .ds 64
VarTab:   .ds 512
HelpText:
        .cstr "Arrows: walk     Q: quit"
TitleBuf:
        .ds 64
MaskTab:
        .ds 256
