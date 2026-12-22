; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player's second part, at $0334-$0F7F (the cassette buffer, the old text screen and the boot
; program's place - free once the game's bitmap is up and the boot program has handed over; shade follows at $0F80): the event commands past main.s's own - Give Item, Remove Item, an item's event pages, Change HP,
; Change Stat, Wait, Calculate and the conditions' formulas (Engine/ScriptExpression.cs CompileIIgs: a stack of 16-bit
; numbers). A hidden chunk of the disk, sent by the 1581 at the start (main.s loadextra). Built by Player/build_c64.sh after
; main.s - mainsyms.s holds main.s's labels.
; main.s's runtalk calls $0334 with an op it doesn't do itself (A): carry clear - done, the talk goes on; set - it ends.

        .include "mainsyms.s"


* = $0334
        jmp xop
        jmp xlight              ; EXTRA+3: LIGHT's values for the 1581 (main.s lightview)
        jmp xdview              ; EXTRA+6: a 3D dungeon's view (main.s drawview)
        jmp xdkey               ; EXTRA+9: its keys and walls (main.s walking)
        jmp xdwall              ; EXTRA+12: its walls for the people (main.s movepeople)
        jmp xdpeople            ; EXTRA+15: whoever stands ahead (main.s drawpeople)
        jmp xinit               ; EXTRA+18: at the start - extra2.s to $D000
        jmp xdisk               ; EXTRA+21: (main.s has it now)
        jmp xmapsong            ; EXTRA+24: the map's music (main.s loadmap's end)
        jmp xonward             ; EXTRA+27: at the start - a saved game? "Journey onward?"
        jmp xkeep               ; EXTRA+30: a new game's start kept (slot 2)
        jmp xsave               ; EXTRA+33: Q - Save Game
        jmp xdead               ; EXTRA+36: the Avatar died - a key, then the last Save (or the start)

xop:    ldx #NOPS-1
.l:     cmp ops,x
        beq .go
        dex
        bpl .l
        jmp X3                  ; extra3.s (carry set: not on the Commodore 64, the talk ends)
.go:    lda opshi,x
        pha
        lda opslo,x
        pha
        rts
NOPS = 11
ops:    .byte 10, 12, 13, 14, 15, 16, 6, 29, 30, 33, 24
opslo:  .byte <(xitem-1), <(xgive-1), <(xtake-1), <(xhp-1), <(xstat-1), <(xwait-1), <(xplay-1), <(xcalc-1), <(xifx-1), <(xmusic-1), <(xgame-1)
opshi:  .byte >(xitem-1), >(xgive-1), >(xtake-1), >(xhp-1), >(xstat-1), >(xwait-1), >(xplay-1), >(xcalc-1), >(xifx-1), >(xmusic-1), >(xgame-1)

; ITEM u16 name, u8 0 carried / 1 not carried / 2 the one dropped or picked up, u16 the next page
xitem:  jsr fetch16
        lda tmp
        sta xname
        jsr fetch
        sta xkind
        jsr fetch16
        lda xname
        jsr havecount
        ldx xkind
        beq .k0
        cpx #1
        bne .no                 ; 2: not on the Commodore 64
        cmp #0
        beq .ok
        bne .no
.k0:    cmp #0
        bne .ok
.no:    jsr goto
.ok:    clc
        rts

; how many things named A the Avatar carries: A
havecount:
        sta xname
        lda #0
        sta xcnt
        ldx ncarry
.l:     dex
        bmi .d
        lda carry,x
        cmp xname
        bne .l
        inc xcnt
        bne .l
.d:     lda xcnt
        rts

; GIVE u16 name, u16 sprite, icon, flags, other - into the Avatar's pack (full: not taken)
xgive:  jsr fetch16
        lda tmp
        pha
        jsr fetch16
        jsr fetch16
        jsr fetch16
        jsr fetch16
        pla
        jsr gain
        bcc .d
        lda #<mfull
        ldy #>mfull
        jsr say
.d:     clc
        rts

; TAKE u16 name, u16 how many - out of the Avatar's pack
xtake:  jsr fetch16
        lda tmp
        sta xname
        jsr fetch16
        lda tmp
        sta xcnt
        beq .d
        ldx #0
.l:     cpx ncarry
        bcs .d
        lda carry,x
        cmp xname
        bne .n
        jsr dropat
        dec xcnt
        bne .l
        beq .d
.n:     inx
        bne .l
.d:     clc
        rts


; HP who, u8 op (0 add 1 subtract 2 set), i16 amount, u8 can kill - the Avatar's (others: not on the Commodore 64)
xhp:    jsr fetch16
        lda tmp+1
        sta xwho
        jsr fetch16
        jsr fetch
        sta xop2
        jsr fetch16
        lda tmp
        sta xv
        lda tmp+1
        sta xv+1
        jsr fetch
        sta xkill
        lda xwho
        cmp #$ff
        bne .d
        jsr hpchange
.d:     clc
        rts

; STAT who, u8 the number (the C64's: 0 hits, 1 most, 2 STR, 3 DEX, 4 INT, 5 level, 6 exp, 7 mana), u8 op, i16 value
xstat:  jsr fetch16
        lda tmp+1
        sta xwho
        jsr fetch16
        jsr fetch
        sta xw
        jsr fetch
        sta xop2
        jsr fetch16
        lda tmp
        sta xv
        lda tmp+1
        sta xv+1
        lda xwho
        cmp #$ff
        bne .d
        lda xw
        bne .o
        sta xkill               ; hit points: as Change HP, not killing
        jsr hpchange
        jmp .d
.o:     cmp #10
        bcs .d
        jsr statp
        jsr applyop
        ldy #1                  ; not below 0
        lda (xp),y
        bpl .d
        lda #0
        sta (xp),y
        dey
        sta (xp),y
.d:     clc
        rts

; xp at the Avatar's number A
statp:  asl
        clc
        adc DATA+45
        sta xp
        lda DATA+46
        adc #0
        sta xp+1
        rts

; the number at xp: add / subtract / set (xop2) xv
applyop:
        ldy #0
        lda xop2
        beq .add
        cmp #1
        beq .sub
        lda xv
        sta (xp),y
        iny
        lda xv+1
        sta (xp),y
        rts
.add:   lda (xp),y
        clc
        adc xv
        sta (xp),y
        iny
        lda (xp),y
        adc xv+1
        sta (xp),y
        rts
.sub:   lda (xp),y
        sec
        sbc xv
        sta (xp),y
        iny
        lda (xp),y
        sbc xv+1
        sta (xp),y
        rts

; the Avatar's hit points changed (xop2, xv): at most the most; at 0 or less - dead if it can kill (xkill), else 1
hpchange:
        lda #0
        jsr statp
        jsr applyop
        ldy #1
        lda (xp),y
        bmi .low
        ldy #2                  ; above the most: the most
        lda (xp),y
        sta xb
        iny
        lda (xp),y
        sta xb+1
        ldy #0
        lda (xp),y
        cmp xb
        iny
        lda (xp),y
        sbc xb+1
        bcc .zero
        ldy #0
        lda xb
        sta (xp),y
        iny
        lda xb+1
        sta (xp),y
.zero:  ldy #0
        lda (xp),y
        iny
        ora (xp),y
        bne .ok
.low:   lda xkill
        beq .one
        lda #0
        sta tmp
        jmp hurtavatar          ; thou art dead
.one:   ldy #0
        lda #1
        sta (xp),y
        iny
        lda #0
        sta (xp),y
.ok:    rts

; WAIT u16 ticks (60 a second): the frames go by (50 a second: 6 ticks every 5 frames)
xwait:  jsr fetch16
        lda #5
        sta xcnt
.l:     lda tmp
        ora tmp+1
        beq .d
.w1:    lda $d011               ; a frame: the raster past line 255, then back at the top
        bpl .w1
.w2:    lda $d011
        bmi .w2
        jsr .tick
        dec xcnt
        bne .l
        lda #5
        sta xcnt
        jsr .tick
        jmp .l
.d:     clc
        rts
.tick:  lda tmp
        ora tmp+1
        beq .t
        lda tmp
        bne .n
        dec tmp+1
.n:     dec tmp
.t:     rts

; PLAY u16 sound, u8 volume - a SID song (its number in the music bank): a sound effect on voice 3, or music
xplay:  jsr fetch16
        jsr fetch
        lda tmp
        jsr splay
        clc
        rts

; MUSIC u16 sound, u8 loop, u8 volume, u16 fade - the SID song as the music
xmusic: jsr fetch16
        lda tmp
        pha
        jsr fetch16
        jsr fetch16
        pla
        jsr smusic
        clc
        rts

; song A: an effect (its flags: 1) or music
splay:  sta ssong
        php
        sei
        lda $01
        pha
        lda #$34                ; (the bank showing)
        sta $01
        lda ssong
        jsr sblock
        ldy #5
        lda (sp),y
        sta stmp
        pla
        sta $01
        plp
        lda stmp
        and #1
        beq .m
        lda ssong
        jmp seffect
.m:     lda ssong
        jmp smusic
ssong:  .byte 0

; KILL who - not on the Commodore 64 yet

; CALC u16 variable, a formula / IFX a formula, u16 the place if it is 0 - worked out in extra2.s (under the I/O chips; carry kept)
xcalc:  ldx #<D2CALC
        ldy #>D2CALC
        jmp dbank
xifx:   ldx #<D2IFX
        ldy #>D2IFX
        jmp dbank

xname:  .byte 0
xkind:  .byte 0
xcnt:   .byte 0
; ---- LIGHT's values (main.s lightview -> cbuf+2 - 7 for the 1581's cop.s dlight) ----
; The Avatar's globe level, as Engine/U6Lighting.AmbientLevel and U6GameWindow.Lighting.cs: the day's light steps (DATA+58: how
; many, then 16 minutes low, 16 high, 16 levels - the last step at or before now; 0 = day, nothing dark); in a Cave zone of the
; map (MAPAREA+21: how many, +22 where - x, y, width, height each) always night's 4; dark, and a light readied in the party
; (kind 3: held and lit) - at least 8 (PartyLightLevel). Then the view's middle and the Avatar from it.
xlight: ldy #0
        ldx #0
.b:     cpx DATA+58
        beq .got
        lda mday
        cmp DATA+59,x
        lda mday+1
        sbc DATA+75,x
        bcc .got
        ldy DATA+91,x
        inx
        bne .b
.got:   sty xt                  ; the level
        lda MAPAREA+21          ; the Cave zones: how many
        beq .nc
        sta xsq
        lda MAPAREA+22
        sta xp
        lda MAPAREA+23
        sta xp+1
.cz:    ldy #0
        lda px
        sec
        sbc (xp),y              ; from its left
        bcc .cnx
        ldy #2
        cmp (xp),y              ; inside its width
        bcs .cnx
        ldy #1
        lda py
        sec
        sbc (xp),y
        bcc .cnx
        ldy #3
        cmp (xp),y
        bcs .cnx
        lda #4                  ; in a Cave: night's level, always
        sta xt
        bne .nc
.cnx:   lda xp
        clc
        adc #4
        sta xp
        bcc .cn2
        inc xp+1
.cn2:   dec xsq
        bne .cz
.nc:    lda xt
        beq .set                ; day: nothing dark
        cmp #8
        bcs .set
        lda tlight              ; a Light spell
        bne .lit
        ldx #0                  ; a light readied (kind 3): at least 8
.lt:    cpx ncarry
        beq .set0
        lda rdy,x
        beq .ln
        stx xsa
        lda carry,x
        jsr iteminfo
        ldx xsa
        lda ikind
        cmp #3
        bne .ln
.lit:   lda #8
        sta xt
        bne .set0
.ln:    inx
        bne .lt
.set0:  lda xt
.set:   sta cbuf+2
        lda camx
        sta cbuf+4
        lda camy
        sta cbuf+5
        lda px
        sec
        sbc camx
        sta cbuf+6
        lda py
        sec
        sbc camy
        sta cbuf+7
        rts

; ---- Ultima 5's 3D dungeons on the Commodore 64 (U6GameWindow.Dungeon3D.cs, Editor/DungeonRenderer.cs; flat colours - the
; C64's limit): a map marked "3D dungeon" is seen from the party's eyes - its walls on the edges between squares (the map chunk:
; MAPAREA+24 a dungeon, +25 the north edges, +27 the west edges - (width + 1) x (height + 1) slots each, +29 the 48 slots: look
; (bit 7 seen, the low 4 its colour), kind, key's name; +31 the ceiling's colour * 16 + the floor's). The view's 22 x 22 cells:
; each in a ring of depth (planes 11, 8, 5, 3, 1 cells from the middle - 45 degrees) and a zone (a side wall, the ceiling or floor,
; or the diagonal between them - two colours, a triangle each). Up walks ahead, Down steps back, Left and Right turn.

; EXTRA+6 (main.s drawview): a dungeon - drawn by extra2.s (carry set); else carry clear
xdview: lda MAPAREA+24
        bne .dun
        clc
        rts
.dun:   lda curmap              ; a new map: facing north
        cmp dlastm
        beq .same
        sta dlastm
        lda #0
        sta dfac
.same:  jsr dsizes
        ldx #<D2VIEW
        ldy #>D2VIEW
        jsr dbank
        sec
        rts

D2VIEW   = $d000
D2GATHER = $d003
D2STOPS  = $d006
D2CALC   = $d009
D2IFX    = $d00c
D2BANK   = $d00f

; a call into extra2.s ($D000, the RAM under the I/O chips: X / Y the routine): the I/O and the kernal switched out and no
; interrupts while it runs; A comes back (flags set by it)
dbank:  stx dbj+1
        sty dbj+2
        sei
        lda #$34
        sta $01
dbj:    jsr D2VIEW
        tax
        lda #$36
        sta $01
        cli
        txa
        rts

; EXTRA+18 (main.s, at the start): the NMI vector in RAM an RTI (a RESTORE while extra2.s runs does nothing); extra2.s's chunk
; (DATA+107: track, sector, key) received at MAPAREA, then copied to $D000-$DFFF
xinit:  lda #<xrti
        sta $fffa
        lda #>xrti
        sta $fffb
        lda DATA+107
        bne .go
        rts
.go:    lda TWO81               ; a second 1581: which disk of the game is in it (its header's ID "D" and its number)
        beq .x3
        lda DATA+145
        beq .x3
        lda #$cc                ; (drive9.s)
        jsr x3key
.x3:    lda #158                ; extra3.s over the looks (copied by now)
        ldx #>X3
        jsr chunkto
        lda #177                ; extra4.s; no square changed yet
        ldx #>X4
        jsr chunkto
        ldx #127
        lda #255
.chg:   sta $bf80,x
        dex
        bpl .chg
        lda DATA+183            ; the things events will put on the maps: not there yet
        sta src
        lda DATA+184
        sta src+1
        lda #0
        sta restw
        ldx #13                 ; no spell lasting; those learned at the start
.sp:    lda DATA+185,x
        sta tlight,x
        dex
        bpl .sp
        ldy #127
.hid:   lda (src),y
        sta taken,y
        dey
        bpl .hid
        lda #107
        ldx #>MAPAREA
        jsr chunkto
        lda #<MAPAREA
        sta src
        lda #>MAPAREA
        sta src+1
        lda #0
        sta dst
        lda #$d0
        sta dst+1
        sei
        lda #$34
        sta $01
        ldy #0
        ldx #16
.p:     lda (src),y
        sta (dst),y
        iny
        bne .p
        inc src+1
        inc dst+1
        dex
        bne .p
        lda D2BANK              ; the music bank's address (still in all-RAM)
        sta sbank
        lda D2BANK+1
        sta sbank+1
        lda #$36
        sta $01
        ldx #<$d020             ; the vehicles' step into page 2 (extra2.s d2init - now it is there)
        ldy #>$d020
        jsr dbank
        lda $0314               ; the SID player in the interrupt (the kernal's after it)
        sta soldirq
        lda $0315
        sta soldirq+1
        lda #<sirq
        sta $0314
        lda #>sirq
        sta $0315
        cli
.x:     rts
xrti:   rti

xdkey:  lda MAPAREA+24
        bne .dun
        clc
        rts
.dun:   jsr dsizes
        lda dx
        beq .ud
        bmi .tl
        inc dfac
        lda #<mturnr
        ldy #>mturnr
        jmp .turn
.tl:    dec dfac
        lda #<mturnl
        ldy #>mturnl
.turn:  jsr say
        lda dfac
        and #3
        sta dfac
        jsr drawview
        jsr drawpeople
        lda #0
        sec
        rts
.ud:    lda dfac                ; Up: ahead; Down: back
        ldy dy
        bmi .a
        clc
        adc #2
        and #3
.a:     tax
        stx dway
        lda wayx,x
        sta dx
        lda wayy,x
        sta dy
        lda px
        sta dex
        lda py
        sta dey
        lda #255
        sta dwho
        lda dway
        ldx #<D2STOPS
        ldy #>D2STOPS
        jsr dbank
        bne .wall
        clc
        rts
.wall:  lda #1
        sec
        rts

; EXTRA+12 (main.s movepeople, X = who, nx / ny where it goes): a dungeon wall in the way - carry set
xdwall: lda MAPAREA+24
        bne .dun
        clc
        rts
.dun:   stx dwho
        jsr dsizes
        lda pex,x
        sta dex
        lda pey,x
        sta dey
        lda ny                  ; the way: N, E, S, W
        cmp dey
        beq .h
        lda #0                  ; north (a row up)
        bcc .w
        lda #2                  ; south
        bne .w
.h:     lda nx
        cmp dex
        lda #1                  ; east
        bcs .w
        lda #3                  ; west
.w:     ldx #<D2STOPS
        ldy #>D2STOPS
        jsr dbank
        cmp #1                  ; (carry: 1 stops)
        ldx dwho
        rts

dsizes: ldx mapw                ; (width + 1, height + 1)
        inx
        stx dw1
        ldx maph
        inx
        stx dh1
        rts

; EXTRA+15 (main.s drawpeople): a dungeon - the first one standing ahead (depths 1 - 3, before a wall) as sprite 1, doubled when
; one square away; the Avatar's own sprite off (it is the eye) - carry set; else carry clear
xdpeople:
        lda MAPAREA+24
        bne .dun
        lda #0                  ; (no doubled sprites on a flat map)
        sta $d017
        sta $d01d
        clc
        rts
.dun:   jsr dsizes
        ldx #<D2GATHER          ; (dfk; the squares ahead)
        ldy #>D2GATHER
        jsr dbank
        lda #0
        sta $d015
        lda px
        sta dsx
        lda py
        sta dsy
        ldx #1
.k:     cpx #4
        beq .none
        cpx dfk
        beq .k2
        bcs .none               ; behind a wall
.k2:    stx dk
        lda dsx
        clc
        adc dfx
        sta dsx
        lda dsy
        clc
        adc dfy
        sta dsy
        lda dsx
        ldy dsy
        jsr someone
        bcs .seen
        ldx dk
        inx
        bne .k
.none:  sec
        rts
.seen:  lda pelook,x            ; sprite 1: its look and colour
        tay
        clc
        adc #(LOOKS-SCREEN)/64
        sta SCREEN+$3f9
        lda lookcol,y
        sta $d028
        ldx dk
        lda dsprx-1,x
        sta $d002
        lda dspry-1,x
        sta $d003
        lda #0
        cpx #1
        bne .e
        lda #2
.e:     sta $d017               ; one square away: doubled
        sta $d01d
        lda #2
        sta $d015
        sec
        rts


dsprx:  .byte 88, 100, 100      ; sprite 1's x, y at depths 1 - 3 (its picture in the view's middle, standing on that square)
dspry:  .byte 154, 152, 136
mturnl: .scr "turn left"
        .byte 0
mturnr: .scr "turn right"
        .byte 0
dlastm: .byte 255
dfront: .fill 4
dsides: .fill 8
dlat:   .fill 8
dfk:    .byte 0
dfx:    .byte 0
dfy:    .byte 0
drx:    .byte 0
dry:    .byte 0
dsx:    .byte 0
dsy:    .byte 0
dex:    .byte 0
dey:    .byte 0
dk:     .byte 0
dway:   .byte 0
dwho:   .byte 0
dw1:    .byte 0
dh1:    .byte 0
dprod:  .word 0
dcx:    .byte 0
dcy:    .byte 0
dax:    .byte 0
day:    .byte 0
dr:     .byte 0
dt:     .byte 0
dsel:   .byte 0
dcol:   .byte 0

; ---- the disk flip (a game on more than one disk: DATA+111 each map's disk, +143 the words asked for each, +145 how many) ----
; ---- Save Game: the game as it is - $C400-$C7FF whole (the variables, who is defeated, what is taken, the pack, the people) with the loose
; numbers (svlo) put into its free end - written by the 1581 itself (cop.s SAVE) into one of the chains the disk was made with
; (DATA+146: 3 x track, sector, key). Slots 0 and 1 in turn (the one written last stays whole if this write is cut short); slot 2: the start.
; SV+0 "S", +1 its number, +4 the loose numbers; $C7FD the number again (the last sector), $C7FF makes the sum of all bytes 0.
SVEND   = $c7fd
xsave:  lda incombat
        ora xnosave
        beq .go
        lda #<xmnot
        ldy #>xmnot
        jmp say
.go:    lda #<xmsav
        ldy #>xmsav
        jsr say
        lda xslot               ; the other one of 0 and 1
        eor #1
        jsr xwrite
        bcs .bad
        lda xnext
        and #1
        sta xslot
        lda #1
        sta xhave
        lda #<xmok
        ldy #>xmok
        jmp say
.bad:   lda #<xmbad
        ldy #>xmbad
        jmp say
xkeep:  lda #2
; the game into slot A: carry set if the disk wouldn't take it
xwrite: sta xnext
        lda TWO81               ; (two 1581s: the first disk is in drive 8)
        beq .disk
        lda #8
        jsr xsel
.disk:  jsr xwhich              ; only ever onto the game's own first disk
        cmp xsig
        beq .one
        lda DATA+145
        bne .more
        jmp .err                ; (a game on one disk: another one is in the drive)
.more:
        lda #0                  ; more than one: the first asked for
        sta xdcur
        lda #1
        jsr xdput
        jmp .disk
.one:   lda #0
        jsr xloose
        jsr X4+9                ; (the changed squares in the place of what the map's loading makes again)
        lda #$53
        sta SV
        inc xseq
        lda xseq
        sta SV+1
        sta SVEND
        lda #0
        sta $c7ff
        lda #$c4
        jsr xsum
        eor #$ff
        clc
        adc #1
        sta $c7ff
        jsr xwhere
        ldy #3
.w:     lda (src),y
        sta cbuf+2,y
        dey
        bpl .w
        lda #4
        ldx #6
        jsr drvcmd
        lda #$c4
        sta xp+1
        lda #0
        sta xp
        lda #0
        sta xerr
.sec:   jsr getbyte             ; 1: the drive has the sector, ready for its bytes; 0: the end (or no disk)
        beq .end
        ldx #254                ; a sector's bytes (the last one's: 8)
        lda xp+1
        cmp #$c7
        bne .full
        lda xp
        cmp #$f8
        bne .full
        ldx #8
.full:  ldy #0
.b:     lda (xp),y
        jsr csend
        inc xp
        bne .n
        inc xp+1
.n:     dex
        bne .b
        jsr getbyte             ; written?
        cmp #2
        bcc .sec
        sta xerr
        bcs .sec                ; (then a 0)
.end:   cli
        jsr X4+9
        lda xerr
        bne .err
        lda xp+1                ; all of it?
        cmp #$c8
        bne .err
        jsr xhead               ; read back from the disk itself: the head away (track 40: the 1581's track buffer let go of), then
        lda #>BITMAP            ; the slot into the view's bitmap - whole, and this one? (A write-protected disk gives no error.)
        jsr xread
        sei
        lda #$35                ; (the RAM under the kernal)
        sta $01
        lda #>BITMAP
        jsr xsum
        bne .rom
        lda BITMAP+$3fd
        eor xseq
.rom:   ldy #$36
        sty $01
        cli
        cmp #1                  ; carry clear: 0
        bcc .show
.err:   sec
.show:  php
        lda TWO81               ; (two 1581s: the map one again - its drive chunk is there)
        beq .sh
        lda curmap
        jsr xdisk
.sh:    jsr xclean
        jsr drawview
        jsr drawpeople
        plp
        rts
; src: slot xnext's entry (DATA+146 + 4 a slot)
xwhere: lda xnext
        asl
        asl
        adc #<(DATA+146)
        sta src
        lda #>(DATA+146)
        sta src+1
        rts
; slot xnext read at page A
xread:  sta dst+1
        lda #0
        sta dst
        jsr xwhere
        jmp getchunk
; at the start: the newest whole Save of slots 0 and 1 (xslot, xseq, xhave)
xonward:
        lda DATA+146
        beq .no
        jsr xwhich              ; the disk the game started from
        sta xsig
        jsr xclean
        lda #0
        sta xnext
.l:     lda #>MAPAREA
        jsr xread
        lda MAPAREA+SV-$c400
        cmp #$53
        bne .n
        lda MAPAREA+SV-$c400+1
        cmp MAPAREA+$3fd
        bne .n                  ; (a write cut short)
        lda #>MAPAREA
        jsr xsum
        bne .n
        lda MAPAREA+$3fd
        ldx xhave
        beq .take
        sec
        sbc xseq
        bmi .n
        lda MAPAREA+$3fd
.take:  sta xseq
        lda xnext
        sta xslot
        lda #1
        sta xhave
.n:     inc xnext
        lda xnext
        cmp #2
        bne .l
        lda xhave
        beq .no
        lda #<xmon
        ldy #>xmon
        jsr say
.k:     jsr GETIN
        cmp #'Y'
        beq xload
        cmp #'N'
        bne .k
        lda #0                  ; a new game (its first Save goes over the older one)
        sta xhave
.no:    lda #$ce                ; a new game: the character made first (create.s)
        jmp x3key

; the Avatar died, or an event's Game Over: a key, then the last Save - none yet: the game's start
xdead:  jsr GETIN
        beq xdead
xload:  lda DATA+145
        beq .one
        lda #1
        jsr xdput
.one:   ldx xslot
        lda xhave
        bne .s
        ldx #2
.s:     stx xnext
        lda #$c4                ; its map, what is gone from it, the party
        jsr xread
        lda #1
        jsr xloose
        jsr X4+9                ; (its changed squares, for loadmap)
        lda #0
        sta incombat
        lda #255
        sta gomap
        lda xnext
        pha
        lda curmap
        jsr loadmap
        lda DATA+145            ; (its map was on another disk: the first one again)
        beq .two
        lda #1
        jsr xdput
.two:   pla
        sta xnext
        jsr X4+9                ; again: the people as they stood (loadmap set them to their places)
        lda #$c4
        jsr xread
        jsr X4+9
        lda #1
        jsr xloose
        lda TWO81               ; (two 1581s: the map one again)
        beq .nm
        lda curmap
        jsr xdisk
.nm:    jsr X3+15               ; the Avatar's name (extra3.s namein)
        jsr drawview
        jsr drawpeople
        ldx #$ff
        txs
        jmp main
; GAME u8: 0 over, 1 quit, 2 save, 3 load, 4 title, 5 the save / load screen, 6 saving forbidden, 7 allowed
xgame:  jsr fetch
        cmp #2
        beq .save
        cmp #6
        bcc xdead
        eor #7
        sta xnosave
        clc
        rts
.save:  jsr xsave
        clc
        rts
xslot:  .byte 1
xnext:  .byte 0
xseq:   .byte 0
xhave:  .byte 0
xerr:   .byte 0
xsig:   .byte 0

sp      = $fb                   ; 2 the player's stream (sid), its instrument (sq); the bank (sbank)
sq      = $fd
sbank   = $3a

; ---- the SID player (Engine/SidSong.cs Compile's bytes; the editor's SidPlayer plays them the same way) ----
; Songs live in the music bank under the I/O chips (after extra2.s: its address at $D00F): 96 frequencies low, 96 high (notes
; C-0 ... B-7, PAL), how many songs, each song's address. 50 times a second (the kernal's interrupt, chained) each voice works
; through its stream with the I/O switched out (the bank read straight), into a copy of the SID's registers - then the copy goes
; into the SID ($D400-$D418) with the I/O back in. A new note: its gate off a frame, then on (a hard restart). An effect borrows
; voice 3 (the music's voice 3 kept, given back when the effect ends).

; EXTRA+24 (main.s loadmap): the map's music (MAPAREA+32: a song of the bank, 254 its own, 255 none) - started unless playing
xmapsong:
        lda MAPAREA+32          ; (254: the map's own song, in its chunk - always started: a new map, a new place for it)
        cmp #254
        beq .go
        cmp smus
        beq .s
.go:    jmp smusic
.s:     rts

; music: song A (255: silence)
smusic: sta smus
        php
        sei
        lda $01
        pha
        lda #$34
        sta $01
        lda smus
        cmp #$ff
        bne .go
        lda #0
        sta sact
        sta sact+1
        lda sfxon
        bne .q
        sta sact+2
        jmp .q
.go:    jsr sblock              ; sp = the song's block
        ldy #1                  ; the filter: cutoff, resonance, mode and volume
        lda (sp),y
        sta shadow+22
        iny
        lda (sp),y
        sta shadow+21
        iny
        lda (sp),y
        sta shadow+23
        iny
        lda (sp),y
        sta shadow+24
        ldx #2
.v:     cpx #2                  ; voice 3 borrowed by an effect: the music's start goes to the kept copy
        bne .set
        lda sfxon
        beq .set
        jsr sswap
        jsr sstart
        jsr sswap
        jmp .nv
.set:   jsr sstart
.nv:    dex
        bpl .v
.q:     pla
        sta $01
        plp
        rts

; an effect: song A on voice 3 (its first voice's stream), the music's voice 3 kept
seffect:
        sta stmp
        php
        sei
        lda $01
        pha
        lda #$34
        sta $01
        lda sfxon
        bne .k                  ; (an effect already: the music's voice 3 is kept already)
        jsr skeep
.k:     lda stmp
        jsr sblock
        ldx #2
        lda #0                  ; (its first voice's stream)
        jsr sstart2
        lda #1
        sta sfxon
        pla
        sta $01
        plp
        rts

; sp = song A's block (in the bank: after the frequencies, how many, then the addresses; 254: the map's own, MAPAREA+33)
sblock: cmp #254
        bne .bank
        lda MAPAREA+33
        sta sp
        lda MAPAREA+34
        sta sp+1
        rts
.bank:  asl
        tay
        lda sbank
        clc
        adc #193
        sta sp
        lda sbank+1
        adc #0
        sta sp+1
        lda (sp),y
        pha
        iny
        lda (sp),y
        sta sp+1
        pla
        sta sp
        rts

; voice X from the block at sp: its own stream (sstart) or stream A (sstart2)
sstart: txa
sstart2:
        asl
        clc
        adc #6
        tay
        lda (sp),y
        clc
        adc sp
        sta spl,x
        sta sbl,x
        iny
        lda (sp),y
        adc sp+1
        sta sph,x
        sta sbh,x
        lda sp
        sta ssbl,x
        lda sp+1
        sta ssbh,x
        lda #1
        sta sdur,x
        sta scd,x
        sta sact,x
        lda #0
        sta sin,x
        sta ssl,x
        sta sgp,x
        sta sct,x
        rts

; voice 3's state (its entry in each of the 15 per-voice arrays: every third byte from spl+2) to the kept copy, back, or swapped
skeep:  ldy #0
.l:     lda spl+2,y
        sta skept,y
        iny
        iny
        iny
        cpy #45
        bne .l
        rts
sback:  ldy #0
.l:     lda skept,y
        sta spl+2,y
        iny
        iny
        iny
        cpy #45
        bne .l
        rts
sswap:  ldy #0
.l:     lda spl+2,y
        pha
        lda skept,y
        sta spl+2,y
        pla
        sta skept,y
        iny
        iny
        iny
        cpy #45
        bne .l
        rts

; the interrupt: each voice a frame on, the copy into the SID, then the kernal's own
sirq:   lda $01
        pha
        lda #$34
        sta $01
        ldx #2
.v:     lda sact,x
        beq .n
        jsr svoice
.n:     dex
        bpl .v
        pla
        sta $01
        ldx #24
.c:     lda shadow,x
        sta $d400,x
        dex
        bpl .c
        jmp (soldirq)

; voice X a frame on
svoice: lda sgp,x               ; the gate on, a frame after a new note's
        beq .ng
        lda #0
        sta sgp,x
        lda sct,x
        ora #1
        sta sct,x
.ng:    lda ssl,x               ; a slide: the frequency + slide * 16
        beq .ns
        ldy #0
        sty stmp+1
        cmp #$80
        bcc .pos
        dec stmp+1
.pos:   asl
        rol stmp+1
        asl
        rol stmp+1
        asl
        rol stmp+1
        asl
        rol stmp+1
        clc
        adc sfl,x
        sta sfl,x
        lda sfh,x
        adc stmp+1
        sta sfh,x
.ns:    dec sdur,x
        bne .w
        jsr sfetch
.w:     ldy sreg,x
        lda sfl,x
        sta shadow,y
        lda sfh,x
        sta shadow+1,y
        lda sct,x
        sta shadow+4,y
        rts

; voice X's stream read till a note, a rest, a wait or the end
sfetch: lda spl,x
        sta sp
        lda sph,x
        sta sp+1
.l:     jsr snext
        cmp #$60
        bcs .op
        jsr snote               ; a note: its frequency, its instrument
        lda #1
        sta sgp,x
        jmp .dur
.op:    cmp #$60
        bne .o1
        jsr snext               ; the duration
        sta scd,x
        jmp .l
.o1:    cmp #$61
        bne .o2
        jsr snext               ; the instrument
        sta sin,x
        jmp .l
.o2:    cmp #$62
        bne .o3
        lda sct,x               ; a rest: the gate off
        and #$fe
        sta sct,x
        jmp .dur
.o3:    cmp #$63
        bne .o4
        jsr snext               ; a slide
        sta ssl,x
        jmp .l
.o4:    cmp #$64
        bne .o5
        lda sbl,x               ; back to the start
        sta sp
        lda sbh,x
        sta sp+1
        jmp .l
.o5:    cmp #$66
        bne .o6
        jsr snext               ; the cutoff
        sta shadow+22
        jmp .l
.o6:    cmp #$67
        beq .dur                ; wait: the note goes on
        cmp #$68
        bne .end
        jsr snext               ; legato: the pitch only
        tay
        jsr sfreq
        jmp .dur
.end:   lda #0                  ; the end ($65)
        sta sact,x
        lda sct,x
        and #$fe
        sta sct,x
        cpx #2
        bne .x
        lda sfxon               ; an effect over: the music's voice 3 back
        beq .x
        lda #0
        sta sfxon
        jsr sback
        jmp .x
.dur:   lda scd,x
        sta sdur,x
.x:     lda sp
        sta spl,x
        lda sp+1
        sta sph,x
        rts
snext:  ldy #0
        lda (sp),y
        inc sp
        bne .s
        inc sp+1
.s:     rts

; a note A: the frequency (sfreq, Y = the note), the instrument's control (gate off), envelope, pulse width, filter
snote:  tay
        jsr sfreq
        lda ssbl,x              ; sq = the block + 12 + the instrument * 6
        sta sq
        lda ssbh,x
        sta sq+1
        lda sin,x
        asl
        sta stmp
        asl
        clc
        adc stmp
        adc #12
        clc
        adc sq
        sta sq
        bcc .h
        inc sq+1
.h:     ldy #0
        lda (sq),y
        and #$fe
        sta sct,x
        lda sreg,x
        sta stmp
        ldy #1                  ; attack / decay, sustain / release, the pulse width
        lda (sq),y
        ldy stmp
        sta shadow+5,y
        ldy #2
        lda (sq),y
        ldy stmp
        sta shadow+6,y
        ldy #3
        lda (sq),y
        ldy stmp
        sta shadow+2,y
        ldy #4
        lda (sq),y
        ldy stmp
        sta shadow+3,y
        ldy #5                  ; filtered: its bit in $D417
        lda (sq),y
        and #1
        beq .nf
        lda sbit,x
        ora shadow+23
        sta shadow+23
        rts
.nf:    lda sbit,x
        eor #$ff
        and shadow+23
        sta shadow+23
        rts
sfreq:  lda (sbank),y           ; the bank's frequencies: 96 low, then 96 high
        sta sfl,x
        tya
        clc
        adc #96
        tay
        lda (sbank),y
        sta sfh,x
        rts

sreg:    .byte 0, 7, 14
sbit:    .byte 1, 2, 4
smus:    .byte $ff
sfxon:   .byte 0
soldirq: .word $ea31
stmp:    .word 0
; each voice's state (3 bytes each array, voice 1, 2, 3; voice 3's kept in skept while an effect plays)
spl:    .fill 3
sph:    .fill 3
sbl:    .fill 3
sbh:    .fill 3
ssbl:   .fill 3
ssbh:   .fill 3
sdur:   .fill 3
scd:    .fill 3
sin:    .fill 3
ssl:    .fill 3
sfl:    .fill 3
sfh:    .fill 3
sact:   .fill 3
sgp:    .fill 3
sct:    .fill 3
skept:  .fill 45
shadow: .fill 25

xi:     .byte 0
xwho:   .byte 0
xw:     .byte 0
xop2:   .byte 0
xkill:  .byte 0
xvar:   .byte 0
xsp:    .byte 0
xlt:    .byte 0
xeq:    .byte 0
xt:     .byte 0
xsa:    .byte 0
xsq:    .byte 0
xv:     .word 0
xa:     .word 0
xb:     .word 0
xc:     .word 0
xm:     .word 0
xr:     .word 0
xty:    .byte 0                 ; the value going on the stack is a text; the one taken off, xa, xb, the result
xpt:    .byte 0
xta:    .byte 0
xtb:    .byte 0
xrt:    .byte 0
xslo:   .fill 16
xshi:   .fill 16
xsty:   .fill 16
