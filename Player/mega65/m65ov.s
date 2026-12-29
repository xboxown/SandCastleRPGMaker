; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlays (b920). The IIgs's engine is far bigger than bank 0, so the core stays
; and the commands come in groups of 8 KB: each kept in the attic RAM (OVLS + n x $2000, put there by the disk's data), DMA-copied
; to OV ($A000-$BFFF) when needed - a fraction of a millisecond. An overlay begins with a jump per entry (OVn_* below x 3).
OV     = $a000
OVLS   = $8020000               ; (the editor's M2Ovl) - overlays 0-15
OVLS2  = $8060000               ; (the editor's M2Ovl2) - overlays 16-31
OVLS3  = $8050000               ; (the editor's M2Ovl3) - overlays 32-39
OVLS4  = $82F0000               ; (the editor's M2Ovl4) - overlays 40-47: another megabyte, before GAME.DAT (b1008)
OVLS5  = $82E0000               ; (the editor's M2Ovl5) - overlays 48-55 (b1028)
OVLS6  = $82D0000               ; (the editor's M2Ovl6) - overlays 56-63 (b1043)

; overlay A in the window (if it isn't already)
ovload: cmp CUROV
        bne .sw
        rts
.sw:    pha                     ; (b926) the one in the window written back first: its variables live on
        lda CUROV
        cmp #$ff
        beq .ld
        jsr ovsave
.ld:    pla
        sta CUROV               ; the source: OVLS + A x $2000 (T3 and the like untouched: callers keep values there)
        jsr ovaddr              ; (b936: A x $2000 past 8 bits - overlays 8 on)
        lda OVAL
        sta DSRC+1
        lda OVAH
        sta DSRC+2
        lda OVAM
        sta DMBS
        lda #0
        sta DSRC
        sta DDST
        sta DDST+2
        sta DMBD
        sta DCMD                ; copy
        lda #>OV
        sta DDST+1
        lda #<$2000
        sta DCNT
        lda #>$2000
        sta DCNT+1
        lda #6                  ; (transparency off)
        sta DTRANS
        jsr dmago
.x:     rts

; the window ($A000-$BFFF) back into overlay CUROV's place in the attic
ovsave: jsr ovaddr
        lda OVAL
        sta DDST+1
        lda OVAH
        sta DDST+2
        lda OVAM
        sta DMBD
        lda #0
        sta DDST
        sta DSRC
        sta DSRC+2
        sta DMBS
        sta DCMD                ; copy
        lda #>OV
        sta DSRC+1
        lda #<$2000
        sta DCNT
        lda #>$2000
        sta DCNT+1
        lda #6
        sta DTRANS
        jmp dmago

; OVAL, OVAH = overlay A's place in the attic: bits 8-15 and 16-19 of OVLS + A x $2000
ovaddr: ldx #(OVLS >> 20)
        stx OVAM
        cmp #56                 ; overlays 56-63: a sixth room (OVLS6 - b1043)
        bcc .lo5
        sec
        sbc #56
        sta OVAL
        lsr a
        lsr a
        lsr a
        clc
        adc #((OVLS6 >> 16) & $0f)
        sta OVAH
        lda #(OVLS6 >> 20)
        sta OVAM
        bra .lo
.lo5:   cmp #48                 ; overlays 48-55: a fifth room (OVLS5 - b1028)
        bcc .lo4
        sec
        sbc #48
        sta OVAL
        lsr a
        lsr a
        lsr a
        clc
        adc #((OVLS5 >> 16) & $0f)
        sta OVAH
        lda #(OVLS5 >> 20)
        sta OVAM
        bra .lo
.lo4:   cmp #40                 ; overlays 40-47: a fourth room (OVLS4 - its own megabyte, b1008)
        bcc .lo3
        sec
        sbc #40
        sta OVAL
        lsr a
        lsr a
        lsr a
        clc
        adc #((OVLS4 >> 16) & $0f)
        sta OVAH
        lda #(OVLS4 >> 20)
        sta OVAM
        bra .lo
.lo3:   cmp #32                 ; overlays 32-39: a third room (OVLS3 - the same megabyte, b999)
        bcc .lo2
        sec
        sbc #32
        sta OVAL
        lsr a
        lsr a
        lsr a
        clc
        adc #((OVLS3 >> 16) & $0f)
        sta OVAH
        bra .lo
.lo2:   cmp #16                 ; overlays 16 on: their own room (OVLS2 - the same megabyte)
        bcs .hi
        sta OVAL                ; A x $20: low 8 bits, and A >> 3 carried into the bank
        lsr a
        lsr a
        lsr a
        clc
        adc #((OVLS >> 16) & $0f)
        sta OVAH
        bra .lo
.hi:    sec
        sbc #16
        sta OVAL
        lsr a
        lsr a
        lsr a
        clc
        adc #((OVLS2 >> 16) & $0f)
        sta OVAH
.lo:
        lda OVAL
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc #((OVLS >> 8) & $ff)
        sta OVAL
        rts
OVAL:   .byte 0
OVAH:   .byte 0
OVAM:   .byte 0

; ovcall: overlay A's entry OVTGT, with OVA as its A - the caller's overlay brought back after (A and carry kept): the
; core's formulas call the texts' overlay so, even when an overlay's command asked for the formula
ovcall: sta OVN
        lda CUROV
        ldx OVSP
        sta OVSTK,x
        inc OVSP
        lda OVN
        jsr ovload
        lda OVA
        jsr .go
        sta OVA
        php
        dec OVSP
        ldx OVSP
        lda OVSTK,x
        cmp #$ff
        beq .k
        jsr ovload
.k:     plp
        lda OVA
        rts
.go:    jmp (OVTGT)

CUROV:  .byte $ff
CHG_N = 64                      ; charges (items.s): objects counted, their charges left (64 at most)
CHGN:   .byte 0
CHGOBJ: .fill CHG_N*2
CHGLEFT: .fill CHG_N*2
EFK:    .byte 0
FOODSP: .word 0                 ; a spell's number (overlay 17's SPNUM - food's effects from overlay 23)                 ; a spell's effect kind (overlay 17 asks overlay 20: an ailment's?)
ACTGX:  .byte 0                 ; ACT's goal (overlay 19 asks overlay 12 for a character's step)
ACTGY:  .byte 0
GVERB:  .byte 0                 ; the verb the grid's cursor is for (5 Drop; 1 Look, 3 Use, 6 Move - Tab from the map's)
DROPREC: .fill 4                ; Drop's thing (overlay 8 picks it in the grid, overlay 6 puts it on the map)
ATKP:   .fill 4                 ; a blow's two (overlay 7 strike)
DEFP:   .fill 4
DBGB:   .byte 0
DBGC:   .byte 0
DBGD:   .byte 0
FNCODE: .byte 0, 0              ; (a function call built by overlay 5 for overlay 4: which, how many)
DBGN:   .byte 0
DBGL:   .fill 32
OVN:    .byte 0
OVA:    .byte 0
OVTGT:  .word 0
; ---- Ultima 6's keys, every one changeable (actkeys.s - b990): a key pressed while walking is first turned into the fixed key
; of the action it is now (mapkey); a fixed key whose action moved to another key does nothing. The maker's (INFO + 1064, the
; editor's MEGA65 codes) under what the player changed in play (EXT 41 - kept till the game ends: saving them with the saves)
ACTN = 29
ACTCANON: .byte 145,17,157,29,'a','c','t','l','g','d','m','u','r','b','*'
        .byte '1','2','3','4','5','6','7','8','9','0',19,18,0,27
ACTMAKER: .fill ACTN
ACTKEY: .fill ACTN
ACTOVER: .fill ACTN
; at the start: the maker's keys (0: Ultima 6's)
keysinit:
        lda #<(INFO+1064)
        sta Q32
        lda #>(INFO+1064)
        sta Q32+1
        lda #((INFO >> 16) & 255)
        sta Q32+2
        lda #(INFO >> 24)
        sta Q32+3
        ldz #0
        ldx #0
.l:     lda [Q32],z
        bne .k
        lda ACTCANON,x
.k:     sta ACTMAKER,x
        lda #0
        sta ACTOVER,x
        inz
        inx
        cpx #ACTN
        bne .l
; each action's key now: the player's, else the maker's
keyseff:
        ldx #0
.l:     lda ACTOVER,x
        bne .o
        lda ACTMAKER,x
.o:     sta ACTKEY,x
        inx
        cpx #ACTN
        bne .l
        rts
; A = a key pressed while walking: the fixed key for its action (0: a fixed key whose action has moved away)
mapkey: cmp #'A'
        bcc .k
        cmp #'Z'+1
        bcs .k
        ora #$20                ; letters either case
.k:     sta MKK
        ldx #0
.l:     lda ACTKEY,x
        cmp MKK
        beq .hit
        inx
        cpx #ACTN
        bne .l
        ldx #0
.m:     lda ACTCANON,x
        cmp MKK
        beq .zero
        inx
        cpx #ACTN
        bne .m
        lda MKK                 ; no action's: as it is
        rts
.zero:  lda #0
        rts
.hit:   lda ACTCANON,x
        rts
MKK:    .byte 0

DSKBORDER = 0                   ; 1: a disk error flashes the border orange as well (plan Z - the user's)
FT_N = 8
FIGHTTAB: .fill FT_N*4          ; fights: pairs of owner codes (who, whom) - overlay 12 (Fight), 21 (factions at war)
DRVV:   .byte $ff               ; the vehicle being driven (overlay 26; $FF none)
VAUTO:  .byte $ff               ; the one travelling by itself
VAUTOT: .word $ffff             ; its template (the formulas' op 28)
VMOVING: .byte 0                ; one rolling
FRAMES: .word 0                 ; frames counted (the idle loop's)
SREQ:   .word 0                 ; a sound asked of overlay 24 (+18 / +21)
SREQL:  .byte 0                 ; (looping)
OVSP:   .byte 0
OVSTK:  .fill 8
FREEMAP: .fill 96               ; the text slots kept (overlay 4; saved with the game)
TEMPNEXT: .byte 0
LISTN:  .fill 16                ; the arrays' lengths (at most 64 each - overlay 4)
GCOLS:  .fill 8                 ; the grids' columns, rows, first cells (from 1024)
GROWS:  .fill 8
GBASE:  .fill 16
GTOP:   .word 1024              ; the grids' next free cell
; the custom panels (overlay 28 - hudlive.s): how many, each its place (x word, y, w word, h), key (the MEGA65's), open at
; the start; Show / Hide HUD Panel's (0 as at the start, 1 open, 2 closed), its key switched off
INTROON: .byte 0                ; the title's event (the Introduction, a button's) running (overlay 31)
TTBACTION: .byte $ff            ; Title Menu Action: what after it
TITLEINPLAY: .byte 0            ; the title brought up in play (Escape: back to the game)
PQV:    .fill 4                 ; path finding (overlay 35): the walker's record, its goal, the step found
PGX:    .byte 0
PGY:    .byte 0
PDX:    .byte 0
PDY:    .byte 0
LASTOK: .byte 1
ITEMCAST: .word 0               ; a wand's / scroll's / potion's number + 1 waiting for its target (overlay 36 - 17)
ITEMKIND: .byte 0
KGN:    .byte 0
WINDDIR: .byte $ff              ; Set Wind's wind (overlay 13) for WINDHRS game hours; the HUD's clock (overlay 8) each minute
WINDHRS: .word 0
HUDMIN: .byte 0
SIGHTON: .byte 0
DROPCNT: .word $ffff            ; Drop's part of a stack ($FFFF: all - overlay 54)
MUSF:   .byte 0                 ; the music's frames (overlay 55 every 8)
EVMUS:  .word $ffff             ; the event's music playing ($FFFF none - overlay 24's MUSIC)
EVFADE: .word 0                 ; its fade (ticks; 0 none)
EVFDIR: .byte 0                 ; 1 fading in, 2 out
EVVOL:  .byte 0                 ; its volume (0-255)
MUSRQ:  .word 0                 ; music asked of overlay 24 (+24): the song, looping, volume
MUSLP:  .byte 0
MUSVL:  .byte 0
MUSRSM: .byte 0                 ; RESUME: the combat music stops too (overlay 55)
MSF:    .byte 0                 ; the mouse's frames (overlay 56 every 2)
CROSSSPR: .word $ffff
CSBAG:  .word $ffff             ; (overlay 8's open bag, for overlay 57's Character Sprite - b1054)           ; the crosshairs sprite (System Settings > Mouse Pointers; $FFFF: a frame) - the cursors (b1049)                ; line of sight (overlay 53 after each drawing of the view)
TPMIN:  .byte 0                 ; a game minute on: the cold and the heat (overlay 51)
HANDSON: .byte 0                ; weapons drawn in the hand (overlay 50 after the view's people)
DOORN:  .byte 0                 ; door kinds (overlay 49); DRHAND: opened by hand (its double door follows)
DRHAND: .byte 0
ANIMON: .byte 0                 ; animated tiles or sprites (overlay 48 every frame)
ETHING: .word 0
EAMT47: .byte 0
EREACH: .byte 0                 ; a spell effect's thing and seconds; its spot (overlay 17 - 47)
ESECS:  .word 0
CASTX:  .byte 0
CASTY:  .byte 0
TIMESTOP: .byte 0               ; Time Stop's half seconds left: only the party moves (overlay 47 - 12)
SPTIMERS: .byte 0               ; fields / summoned members with a time (overlay 47 every half second)
AVSLP:  .byte 0                 ; the Avatar asleep (overlay 20 - b1088): drawn in his Body look
FARUSE: .byte 0                 ; Telekinesis: Use from afar (overlay 6)
KITN:   .byte 0                 ; Object Kits' bodies (overlay 46)
EGGN:   .byte 0                 ; spawn points (overlay 45): how many; a thing put down (EGDROP at EGDX, EGDY); a new map; minutes
EGDROP: .byte 0
EGDX:   .byte 0
EGDY:   .byte 0
EGNEW:  .byte 0
EGMIN:  .byte 0
EGT:    .byte 0
SHX:    .byte 0                 ; a shot (overlay 44 - 7): from, its step, its range, what flies, its harm
SHY:    .byte 0
SHDX:   .byte 0
SHDY:   .byte 0
SHK:    .byte 0
SHSPR:  .word 0
SHMIN:  .byte 0
SHMAX:  .byte 0
HIDN:   .byte 0                 ; hidden traps not sprung (overlay 44): their objects' numbers - not drawn
HIDTAB: .fill 64
FLOORON: .byte 0                ; this game has traps, fires or tiles with events (overlay 44 at each step / turn)
MGLIGHT: .byte 0                ; the Avatar's worn magic: its light, the stat bonuses added (overlay 8 - worn.s MagicApply)
MGDONE: .fill 27                ; (3 each: the Avatar, members 1-8)
CUROWNER: .word $ffff           ; the shown member's owner code (overlay 8 - owner.s; VIEWIDX 0: the Avatar)
RBODY:  .word 0                 ; a dead one's body (overlay 7 - 43: getting back up)
RSN:    .byte 0                 ; those waiting to get back up (overlay 43's table)
AVDOWN: .byte 0                 ; the Avatar knocked out (overlay 7 - bodies.s AvDown): can't act, the world goes on
MENDT:  .word 0                 ; the frame of the last mending
GENTAB: .fill 48                ; Set Gender's (overlay 42): 16 x owner code (2), gender (1 male, 2 female) - saved with the core
PTPICK: .byte 0                 ; a pet's order: picked (overlay 6 - 19), what was there
PTKIND: .byte 0
LQREC:  .fill 4
USEREC: .fill 4                 ; the thing used on something (overlay 41 - Use On)
JOBN:   .byte 0                 ; crafting stations at work (overlay 41)
PLANTHR: .byte 0                ; a game hour passed: the plants grow (overlay 41)                 ; the liquid container being used (overlay 40)
RIDEON: .byte 0                 ; riding a vehicle (overlay 39 - ride.s): its object, kind (0 land, 1 ocean, 2 flight), its looks
RIDEKIND: .byte 0
RIDEREC: .fill 4
RIDELOOK: .word 0               ; (the Avatar drawn so while riding)
RIDELOOKS: .fill 24             ; empty S N E W, boarded x 4, moving x 4
RIDET:  .word 0                 ; the frame of the last step (the moving look a moment after it)
RIDEMV: .byte 0
LVPRESS: .byte 0                ; buttons pressed, springing back (overlay 38)
GCNAME: .word 0                 ; the lever condition's name, on / off (overlay 4 - 38)
GCHOW:  .byte 0                 ; powder kegs' fuses burning (overlay 37's table; a new map forgets them)
RINGON: .byte 0                 ; the keychain is the key being used (overlay 6 - 14)
RINGN:  .byte 0                 ; the keychain's keys (their codes: 32 at most - travel.s RingKeys)
RINGKEYS: .fill 64                 ; the last command that can fail worked (hist.s LastOk: EXT commands but HIST, ACT)
COMBATON: .byte 0               ; combat mode (B - overlay 30)
SOLOON: .byte 0                 ; solo mode on (overlay 30)
SOLOCTL: .byte 0                ; the member moved now (0 the Avatar)
PANELVIEW: .byte 0              ; the HUD's panel: 0 the inventory, 1 the portrait and the stats (overlay 29)
VIEWIDX: .byte 0                ; whose: 0 the Avatar, n member n
PVSUM:  .word 0                 ; (the numbers shown: drawn again when they change)
PNN:    .byte 0
PNX:    .fill 16
PNY:    .fill 8
PNW:    .fill 16
PNH:    .fill 8
PNKEY:  .fill 8
PNDEF:  .fill 8
PNST:   .fill 8
PNKEYOFF: .fill 8
; carry set: panel A open now
pnisopen:
        tax
        lda PNST,x
        beq .own
        cmp #1
        beq .y
        clc
        rts
.own:   lda PNDEF,x
        bne .y
        clc
        rts
.y:     sec
        rts
; any panel open (carry set)
pnany:  ldx #0
.l:     cpx PNN
        bcs .n
        phx
        txa
        jsr pnisopen
        plx
        bcs .y
        inx
        bra .l
.n:     clc
.y:     rts
LVHIDE: .fill 24                ; the HUD's live pieces as the HUD commands left them (overlay 8): hidden,
LVSPR:  .fill 48                ; another picture (+1; 0 its own),
LVX:    .fill 48                ; moved (+1; 0 its own place)
LVY:    .fill 24
LVTXTOWN: .fill 8               ; Set HUD Piece Text: whose words (+1) in each of 8 slots of 32
LVTXT:  .fill 256

; the HUD's picture and its live pieces (overlay 8) - for everything that draws the HUD again
hudall: jsr hudback
livedraw:
        jsr pnany               ; the open custom panels first (overlay 28)
        bcc .np
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #28
        jsr ovcall
.np:
        lda #0
        sta OVA
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #8
        jmp ovcall

; ATKP strikes DEFP (overlay 7): from anywhere, the caller's overlay back after
strikec:
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #7
        jmp ovcall
