; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player's second part, at $0400-$0F7F (the old text screen and the boot
; program's place - free once the game's bitmap is up and the boot program has handed over; shade follows at $0F80): the event commands past main.s's own - Give Item, Remove Item, an item's event pages, Change HP,
; Change Stat, Wait, Calculate and the conditions' formulas (Engine/ScriptExpression.cs CompileIIgs: a stack of 16-bit
; numbers). A hidden chunk of the disk, sent by the 1581 at the start (main.s loadextra). Built by Player/build_c64.sh after
; main.s - mainsyms.s holds main.s's labels.
; main.s's runtalk calls $0400 with an op it doesn't do itself (A): carry clear - done, the talk goes on; set - it ends.

        .include "mainsyms.s"

xp      = $38                   ; 2 a number of the Avatar's

* = $0400
        jmp xop
        jmp xlight              ; EXTRA+3: LIGHT's values for the 1581 (main.s lightview)
        jmp xdview              ; EXTRA+6: a 3D dungeon's view (main.s drawview)
        jmp xdkey               ; EXTRA+9: its keys and walls (main.s walking)
        jmp xdwall              ; EXTRA+12: its walls for the people (main.s movepeople)
        jmp xdpeople            ; EXTRA+15: whoever stands ahead (main.s drawpeople)
        jmp xinit               ; EXTRA+18: at the start - extra2.s to $D000
        jmp xdisk               ; EXTRA+21: before map A is loaded - its disk (main.s loadmap)

xop:    ldx #NOPS-1
.l:     cmp ops,x
        beq .go
        dex
        bpl .l
        sec                     ; not on the Commodore 64: the talk ends
        rts
.go:    lda opshi,x
        pha
        lda opslo,x
        pha
        rts
NOPS = 11
ops:    .byte 10, 12, 13, 14, 15, 16, 6, 18, 29, 30, 33
opslo:  .byte <(xitem-1), <(xgive-1), <(xtake-1), <(xhp-1), <(xstat-1), <(xwait-1), <(xplay-1), <(xkilln-1), <(xcalc-1), <(xifx-1), <(xmusic-1)
opshi:  .byte >(xitem-1), >(xgive-1), >(xtake-1), >(xhp-1), >(xstat-1), >(xwait-1), >(xplay-1), >(xkilln-1), >(xcalc-1), >(xifx-1), >(xmusic-1)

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
        ldx ncarry
        cpx #MAXCARRY
        bcs .d
        sta carry,x
        lda #0
        sta rdy,x
        inc ncarry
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

; thing X out of the pack (the ones after it move up; X kept)
dropat: stx xi
.s:     inx
        cpx ncarry
        bcs .e
        lda carry,x
        sta carry-1,x
        lda rdy,x
        sta rdy-1,x
        jmp .s
.e:     dec ncarry
        ldx xi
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
.o:     cmp #8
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

; PLAY u16 sound, u8 volume - no sound on the Commodore 64 yet
xplay:  jsr fetch16
        jsr fetch
        clc
        rts

; MUSIC u16 sound, u8 loop, u8 volume, u16 fade - no music yet
xmusic: jsr fetch16
        jsr fetch16
        jsr fetch16
        clc
        rts

; KILL who - not on the Commodore 64 yet
xkilln: jsr fetch16
        jsr fetch16
        clc
        rts

; CALC u16 variable, a formula
xcalc:  jsr fetch16
        lda tmp
        asl
        sta xvar
        jsr eval
        bcs .bad
        ldx xvar
        lda xr
        sta vars,x
        lda xr+1
        sta vars+1,x
        clc
.bad:   rts

; IFX a formula, u16 the place if it is 0
xifx:   jsr eval
        bcs .bad
        jsr fetch16
        lda xr
        ora xr+1
        bne .ok
        jsr goto
.ok:    clc
.bad:   rts

; ---- a formula: its ops (each a byte, some with values after it), 0 at the end - xr; carry set: an op not on the C64 ----
eval:   lda #0
        sta xsp
elp:    jsr fetch
        cmp #0
        bne .op
        jsr popa
        lda xa
        sta xr
        lda xa+1
        sta xr+1
        clc
        rts
.op:    cmp #35
        bne .t
        jmp egame
.t:     cmp #27
        bcs .bad
        tax
        lda ehi-1,x
        beq .bad                ; (25: not on the Commodore 64)
        pha
        lda elo-1,x
        pha
        rts
.bad:   sec
        rts
elo:    .byte <(e1-1), <(e2-1), <(e3-1), <(e4-1), <(e5-1), <(e6-1), <(e7-1), <(e8-1), <(e9-1), <(e10-1), <(e11-1), <(e12-1), <(e13-1)
        .byte <(e14-1), <(e15-1), <(e16-1), <(e17-1), <(e18-1), <(e19-1), <(e20-1), <(e21-1), <(e22-1), <(e23-1), <(e24-1), 0, <(e26-1)
ehi:    .byte >(e1-1), >(e2-1), >(e3-1), >(e4-1), >(e5-1), >(e6-1), >(e7-1), >(e8-1), >(e9-1), >(e10-1), >(e11-1), >(e12-1), >(e13-1)
        .byte >(e14-1), >(e15-1), >(e16-1), >(e17-1), >(e18-1), >(e19-1), >(e20-1), >(e21-1), >(e22-1), >(e23-1), >(e24-1), 0, >(e26-1)

pusha:  ldx xsp
        cpx #16
        bcs .f
        lda xa
        sta xslo,x
        lda xa+1
        sta xshi,x
        inc xsp
.f:     rts
pop1:   ldx xsp
        beq .z
        dex
        stx xsp
        lda xslo,x
        ldy xshi,x
        rts
.z:     lda #0
        tay
        rts
popa:   jsr pop1
        sta xa
        sty xa+1
        rts
popb:   jsr pop1
        sta xb
        sty xb+1
        rts
bin:    jsr popb
        jmp popa
; push A (0 / 1) as a truth
pushbool:
        sta xa
        lda #0
        sta xa+1
        jsr pusha
        jmp elp
pushgo: jsr pusha
        jmp elp

e1:     jsr fetch16             ; a number
        lda tmp
        sta xa
        lda tmp+1
        sta xa+1
        jmp pushgo
e2:     jsr fetch16             ; a variable
        lda tmp
        asl
        tax
        lda vars,x
        sta xa
        lda vars+1,x
        sta xa+1
        jmp pushgo
e3:     jsr bin                 ; +
        lda xa
        clc
        adc xb
        sta xa
        lda xa+1
        adc xb+1
        sta xa+1
        jmp pushgo
e4:     jsr bin                 ; -
        lda xa
        sec
        sbc xb
        sta xa
        lda xa+1
        sbc xb+1
        sta xa+1
        jmp pushgo
e5:     jsr bin                 ; *
        jsr mul
        jmp pushgo
e6:     jsr bin                 ; /
        jsr div
        jmp pushgo
e7:     jsr bin                 ; %
        jsr div
        lda xm
        sta xa
        lda xm+1
        sta xa+1
        jmp pushgo
e8:     jsr popa                ; - (negative)
        jsr nega
        jmp pushgo
e9:     jsr bin                 ; =
        jsr cmpab
        lda xeq
        jmp pushbool
e10:    jsr bin                 ; !=
        jsr cmpab
        lda xeq
        eor #1
        jmp pushbool
e11:    jsr bin                 ; <
        jsr cmpab
        lda xlt
        jmp pushbool
e12:    jsr bin                 ; >
        jsr cmpab
        lda xlt
        ora xeq
        eor #1
        jmp pushbool
e13:    jsr bin                 ; <=
        jsr cmpab
        lda xlt
        ora xeq
        jmp pushbool
e14:    jsr bin                 ; >=
        jsr cmpab
        lda xlt
        eor #1
        jmp pushbool
e15:    jsr bin                 ; and
        jsr truths
        and xt
        jmp pushbool
e16:    jsr bin                 ; or
        jsr truths
        ora xt
        jmp pushbool
e17:    jsr popa                ; not
        lda xa
        ora xa+1
        beq .t
        lda #0
        jmp pushbool
.t:     lda #1
        jmp pushbool
e18:    jsr bin                 ; random(a, b): a to b
        lda xb
        sec
        sbc xa
        sta xt
        lda xb+1
        sbc xa+1
        bmi .a                  ; b below a: a
        bne .big
        lda xt
        cmp #255
        bcs .big
        adc #1
        jmp .r
.big:   lda #255
.r:     jsr randomupto
        clc
        adc xa
        sta xa
        bcc .a
        inc xa+1
.a:     jmp pushgo
e19:    jsr popa                ; chance(p): p in 100
        lda #100
        jsr randomupto
        sta xb
        lda #0
        sta xb+1
        jsr cmpab               ; p < r: no
        lda xlt
        ora xeq
        eor #1
        jmp pushbool
e20:    jsr bin                 ; min
        jsr cmpab
        lda xlt
        bne .k
        jsr bina
.k:     jmp pushgo
e21:    jsr bin                 ; max
        jsr cmpab
        lda xlt
        beq .k
        jsr bina
.k:     jmp pushgo
e22:    jsr popa                ; abs
        lda xa+1
        bpl .k
        jsr nega
.k:     jmp pushgo
e23:    jsr popb                ; clamp(x, low, high)
        lda xb
        sta xc
        lda xb+1
        sta xc+1
        jsr bin                 ; xa x, xb low
        jsr cmpab
        lda xlt
        beq .hi
        jsr bina                ; below low: low
        jmp pushgo
.hi:    lda xc
        sta xb
        lda xc+1
        sta xb+1
        jsr cmpab
        lda xlt
        ora xeq
        bne .k
        jsr bina                ; above high: high
.k:     jmp pushgo
e24:    jsr fetch               ; STAT u8 the Avatar's number
        jsr statof
        jmp pushgo
e26:    jsr fetch16             ; HAVE u16 name
        lda tmp
        jsr havecount
        beq .n
        lda #1
.n:     jmp pushbool

; the game's (op 35): u8 what, who (u16 map, u16 place: $FFFF the Avatar); 15 stat + u8 the number; 16 items + u16 name
egame:  jsr fetch
        sta xw
        jsr fetch16
        lda tmp+1
        sta xwho
        jsr fetch16
        lda xw
        cmp #15
        bne .n15
        jsr fetch
        sta xi
        jmp .who
.n15:   cmp #16
        bne .who
        jsr fetch16
        lda tmp
        sta xi
.who:   lda #0
        sta xa
        sta xa+1
        lda xwho
        cmp #$ff
        bne .go                 ; someone else's: 0 on the Commodore 64
        lda xw
        cmp #1                  ; hp
        bne .f2
        lda #0
        jsr statof
        jmp .go
.f2:    cmp #2                  ; maxhp
        bne .f3
        lda #1
        jsr statof
        jmp .go
.f3:    cmp #3                  ; x
        bne .f4
        lda px
        sta xa
        jmp .go
.f4:    cmp #4                  ; y
        bne .f10
        lda py
        sta xa
        jmp .go
.f10:   cmp #10                 ; party size
        bne .f15
        ldx nparty
        inx
        stx xa
        jmp .go
.f15:   cmp #15                 ; stat
        bne .f16
        lda xi
        jsr statof
        jmp .go
.f16:   cmp #16                 ; items
        bne .go
        lda xi
        jsr havecount
        sta xa
.go:    jmp pushgo

; the Avatar's number A into xa (0 past the 8)
statof: cmp #8
        bcs .z
        jsr statp
        ldy #0
        lda (xp),y
        sta xa
        iny
        lda (xp),y
        sta xa+1
        rts
.z:     lda #0
        sta xa
        sta xa+1
        rts

bina:   lda xb
        sta xa
        lda xb+1
        sta xa+1
        rts
; xa and xb as truths: A (xa) and xt (xb), 0 or 1
truths: lda xb
        ora xb+1
        beq .b
        lda #1
.b:     sta xt
        lda xa
        ora xa+1
        beq .a
        lda #1
.a:     rts
; xa against xb (signed): xlt 1 if less, xeq 1 if equal
cmpab:  lda #0
        sta xlt
        sta xeq
        lda xa
        cmp xb
        lda xa+1
        sbc xb+1
        bvc .v
        eor #$80
.v:     bpl .ge
        inc xlt
.ge:    lda xa
        cmp xb
        bne .ne
        lda xa+1
        cmp xb+1
        bne .ne
        inc xeq
.ne:    rts
nega:   lda #0
        sec
        sbc xa
        sta xa
        lda #0
        sbc xa+1
        sta xa+1
        rts
; xa * xb (the low 16 bits: signed as well)
mul:    lda #0
        sta xm
        sta xm+1
        ldx #16
.l:     lsr xb+1
        ror xb
        bcc .s
        lda xm
        clc
        adc xa
        sta xm
        lda xm+1
        adc xa+1
        sta xm+1
.s:     asl xa
        rol xa+1
        dex
        bne .l
        lda xm
        sta xa
        lda xm+1
        sta xa+1
        rts
; xa / xb (signed, toward 0): xa, the remainder xm (the sign of xa); by 0: 0
div:    lda xb
        ora xb+1
        bne .ok
        sta xa
        sta xa+1
        sta xm
        sta xm+1
        rts
.ok:    lda xa+1
        sta xsa
        eor xb+1
        sta xsq
        lda xa+1
        bpl .pa
        jsr nega
.pa:    lda xb+1
        bpl .pb
        lda #0
        sec
        sbc xb
        sta xb
        lda #0
        sbc xb+1
        sta xb+1
.pb:    lda #0
        sta xm
        sta xm+1
        ldx #16
.l:     asl xa
        rol xa+1
        rol xm
        rol xm+1
        lda xm
        sec
        sbc xb
        tay
        lda xm+1
        sbc xb+1
        bcc .s
        sta xm+1
        sty xm
        inc xa
.s:     dex
        bne .l
        lda xsq
        bpl .q
        jsr nega
.q:     lda xsa
        bpl .r
        lda #0
        sec
        sbc xm
        sta xm
        lda #0
        sbc xm+1
        sta xm+1
.r:     rts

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
        lda #8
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
        beq .x
        lda #<(DATA+107)
        sta src
        lda #>(DATA+107)
        sta src+1
        lda #<MAPAREA
        sta dst
        lda #>MAPAREA
        sta dst+1
        jsr getchunk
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
        lda #$36
        sta $01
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
dfac:   .byte 0                 ; facing: 0 N, 1 E, 2 S, 3 W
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
; map A's disk not the one in the drive: the words (Ultima 6 settings > Disk Swap screen) said, a key waited for, the disk's header
; (40/0, the chain read raw - key 0) read into MAPAREA and its ID checked ("D" and its number); asked again till it's the one. A kept.
xdisk:  pha
        tax
        lda DATA+111,x
        bne .chk
        jmp .ok                 ; (0: a game on one disk)
.chk:   cmp xdcur
        bne .other
        jmp .ok
.other: sta xdwant
.ask:   lda #2                  ; (the border red while it waits)
        sta $d020
        lda DATA+143            ; the words for disk xdwant: past the lines of the ones before
        sta xp
        lda DATA+144
        sta xp+1
        ldx xdwant
.skip:  dex
        beq .say
.sk1:   ldy #0                  ; a line (or the end of a disk's: an empty one)
        lda (xp),y
        pha
.sk2:   lda (xp),y
        iny
        cmp #0
        bne .sk2
        jsr xpadd
        pla
        bne .sk1
        jmp .skip
.say:   ldy #0
        lda (xp),y
        beq .key
        lda xp
        ldy xp+1
        jsr say
        ldy #0
.sl:    lda (xp),y
        iny
        cmp #0
        bne .sl
        jsr xpadd
        jmp .say
.key:   jsr GETIN
        beq .key
        lda #0
        sta $d020
        sta MAPAREA+$14         ; (a disk that couldn't be read leaves nothing to match)
        lda #<xdreq
        sta src
        lda #>xdreq
        sta src+1
        lda #<MAPAREA
        sta dst
        lda #>MAPAREA
        sta dst+1
        jsr getchunk
        lda MAPAREA+$14         ; the header's ID (bytes $16, $17: sent from its third byte)
        cmp #$44                ; "D"
        bne .ask
        lda MAPAREA+$15
        sec
        sbc #$30
        cmp xdwant
        bne .ask
        sta xdcur
.ok:    pla
        rts
xpadd:  tya                     ; xp + Y
        clc
        adc xp
        sta xp
        bcc .x
        inc xp+1
.x:     rts
xdreq:  .byte 40, 0, 0, 0       ; the header's chain (40/0, then the directory), not scrambled
xdcur:  .byte 1                 ; the disk in the drive (the first: the boot disk)
xdwant: .byte 0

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
xslo:   .fill 16
xshi:   .fill 16
