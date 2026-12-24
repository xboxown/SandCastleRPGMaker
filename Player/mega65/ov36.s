; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 36: special things, part 1 (an object's Other $D000 | n is special n -
; GAME.DAT's specials): the IIgs's items.s - wands, scrolls and potions (5 useable, 6 potion: a spell of their own - on the user,
; or On whom?; a useable's charges counted down, used up: gone or its used-up look; a potion gone, leaving what it leaves) - and
; travel.s - 7 sextant ("3 North, 12 East."; under a roof: no sky), 8 clock / sundial (" 3:05pm"; a sundial under a roof or by
; night: no shadow), 9 map (Peer, Wizard Eye, or its picture over the view with a cross where the party is), 10 keychain (as a
; key, "On what?": on the Avatar every key carried goes onto it; on a door or chest - overlay 14 - whichever key on it fits).
; b1005. (Plants, tools, stations, instruments, liquids, kegs, windows, riding: part 2.)
        jmp specuse             ; +0 Use on DROPREC (on the map or carried): carry set if it was one of these
        jmp itemdone            ; +3 a wand's / scroll's / potion's target picked (overlay 17): it spent
        jmp ringadd             ; +6 the keychain on the Avatar: every key carried onto it
        jmp iskeyring           ; +9 carry set: DROPREC is a keychain
        jmp underroof           ; +12 carry set: the Avatar under a roof
SP_USEABLE = 5
SP_POTION  = 6
SP_SEXTANT = 7
SP_CLOCK   = 8
SP_MAP     = 9
SP_KEYRING = 10
W_SKYHIDDEN = 95
W_NOSHADOW  = 96
W_NORTH     = 97
W_SOUTH     = 98
W_WEST      = 99
W_EAST      = 100
W_KEYSADDED = 101
W_NOKEYS    = 102
SQ32  = $b0                     ; (the thing: far)
SR32  = $b4                     ; (the specials: far)
OB32  = $b8                     ; (an object: far)

; A = the special kind of the object at SQ32 (its record in SPREC); carry clear: not a special
specrec:
        ldz #11
        lda [SQ32],z
        and #$f0
        cmp #$d0
        lbne .no
        lda [SQ32],z
        and #$0f
        sta SN+1
        dez
        lda [SQ32],z
        sta SN
        lda #M_SPECIALS         ; count, offsets, size, the records
        jsr part
        ldz #1
        lda [P32],z
        cmp SN+1
        lbcc .no
        bne .ok
        ldz #0
        lda [P32],z
        cmp SN
        lbcc .no
        lbeq .no
.ok:    ldz #0                  ; the blob: P32 + 4 + count x 2
        lda [P32],z
        sta T5
        inz
        lda [P32],z
        sta T6
        asl T5
        rol T6
        clc
        lda T5
        adc #4
        sta T5
        bcc .b
        inc T6
.b:     lda SN                  ; its offset at 2 + n x 2
        asl a
        sta T3
        lda SN+1
        rol a
        sta T4
        clc
        lda P32
        adc T3
        sta SR32
        lda P32+1
        adc T4
        sta SR32+1
        lda P32+2
        adc #0
        sta SR32+2
        lda P32+3
        sta SR32+3
        ldz #2
        lda [SR32],z
        sta T3
        inz
        lda [SR32],z
        sta T4
        clc                     ; the record: P32 + blob + offset
        lda P32
        adc T5
        sta SR32
        lda P32+1
        adc T6
        sta SR32+1
        lda P32+2
        adc #0
        sta SR32+2
        lda P32+3
        sta SR32+3
        clc
        lda SR32
        adc T3
        sta SR32
        lda SR32+1
        adc T4
        sta SR32+1
        bcc .c
        inc SR32+2
.c:     ldz #0                  ; 64 bytes of it
        ldx #0
.cp:    lda [SR32],z
        sta SPREC,x
        inz
        inx
        cpx #64
        bne .cp
        lda SPREC
        sec
        rts
.no:    clc
        rts
dropq:  ldx #3
.c:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .c
        rts
; UOBJ = SQ32's number ((SQ32 - OBJS) / 16)
objidx: sec
        lda SQ32
        sbc OBJS
        sta UOBJ
        lda SQ32+1
        sbc OBJS+1
        sta UOBJ+1
        lda SQ32+2
        sbc OBJS+2
        ldx #4
.d:     lsr a
        ror UOBJ+1
        ror UOBJ
        dex
        bne .d
        rts

iskeyring:
        jsr dropq
        jsr specrec
        bcc .no
        cmp #SP_KEYRING
        bne .no
        sec
        rts
.no:    clc
        rts

; ---- Use ----
specuse:
        jsr dropq
        jsr specrec
        bcc .no
        sta UTYPE
        cmp #SP_USEABLE
        beq .item
        cmp #SP_POTION
        beq .item
        cmp #SP_SEXTANT
        bne .c
        jmp usesextant
.c:     cmp #SP_CLOCK
        bne .m
        jmp useclock
.m:     cmp #SP_MAP
        bne .no
        jmp usemap
.item:  jmp useitem
.no:    clc
        rts

; ---- wands, scrolls, potions (items.s UseItem) ----
useitem:
        jsr objidx
        jsr newline
        lda UTYPE
        cmp #SP_USEABLE
        bne .pot
        lda SPREC+3             ; charges: none left - nothing happens
        ora SPREC+4
        beq .ok
        jsr chargeget
        lda CHG
        ora CHG+1
        bne .ok
        lda #<SNOTHING
        ldx #>SNOTHING
        jsr say
        jsr promptline
        sec
        rts
.ok:    lda SPREC+9             ; its sound
        ldx SPREC+10
        bra .snd
.pot:   lda SPREC+3
        ldx SPREC+4
.snd:   cpx #$ff
        beq .spell
        sta SREQ
        stx SREQ+1
        lda #0
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #24
        jsr ovcall
.spell: lda SPREC+1             ; its spell (overlay 17's)
        sta FOODSP
        lda SPREC+2
        sta FOODSP+1
        lda UTYPE               ; a target? (a potion: who drinks it)
        cmp #SP_POTION
        beq .target
        lda SPREC+6
        beq .self
.target:
        clc                     ; overlay 17: "On whom?" - then +3 here (the item spent)
        lda UOBJ
        adc #1
        sta ITEMCAST
        lda UOBJ+1
        adc #0
        sta ITEMCAST+1
        lda UTYPE
        sta ITEMKIND
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #1
        sta OVA
        lda #17
        jsr ovcall
        sec
        rts
.self:  lda #<(OV+18)           ; on the user (the Avatar)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #17
        jsr ovcall
        jsr spent
        jsr promptline
        sec
        rts
; a target's cast done (overlay 17): the thing it came from spent
itemdone:
        lda ITEMCAST
        ora ITEMCAST+1
        beq .o
        sec
        lda ITEMCAST
        sbc #1
        sta UOBJ
        lda ITEMCAST+1
        sbc #0
        sta UOBJ+1
        lda #0
        sta ITEMCAST
        sta ITEMCAST+1
        jsr objat               ; SQ32 = it
        jsr specrec
        bcc .o
        sta UTYPE
        jmp spent
.o:     rts
; SQ32 = object UOBJ
objat:  lda UOBJ
        sta T3
        lda UOBJ+1
        sta T4
        ldx #4
.m:     asl T3
        rol T4
        dex
        bne .m
        clc
        lda OBJS
        adc T3
        sta SQ32
        lda OBJS+1
        adc T4
        sta SQ32+1
        lda OBJS+2
        adc #0
        sta SQ32+2
        lda OBJS+3
        sta SQ32+3
        rts
; the object SQ32 (UOBJ, UTYPE, SPREC): a charge used (none left: gone, or its used-up look); a potion: what it leaves
spent:  lda UTYPE
        cmp #SP_POTION
        beq .potion
        lda SPREC+3             ; charges
        ora SPREC+4
        beq .o
        jsr chargeget
        lda CHG
        ora CHG+1
        beq .z
        lda CHG
        bne .d
        dec CHG+1
.d:     dec CHG
.z:     jsr chargeset
        lda CHG
        ora CHG+1
        bne .o
        lda SPREC+5             ; used up: gone, or its used-up look
        beq .look
        jmp vanish
.look:  lda SPREC+8
        cmp #$ff
        beq .o
        ldz #4
        lda SPREC+7
        sta [SQ32],z
        ldz #12
        sta [SQ32],z
        ldz #5
        lda SPREC+8
        sta [SQ32],z
        ldz #13
        sta [SQ32],z
        jsr livedraw
.o:     rts
.potion:
        lda SPREC+5             ; drunk: what it leaves in its place, else gone
        and SPREC+6
        cmp #$ff
        bne .left
        jmp vanish
.left:  ldz #8
        lda SPREC+5
        sta [SQ32],z
        inz
        lda SPREC+6
        sta [SQ32],z
        ldz #4
        lda SPREC+7
        sta [SQ32],z
        inz
        lda SPREC+8
        sta [SQ32],z
        ldz #12
        lda SPREC+9
        sta [SQ32],z
        inz
        lda SPREC+10
        sta [SQ32],z
        ldz #6                  ; where it is kept (map bits, carried, inside); what it is from the new one
        lda [SQ32],z
        and #64
        sta T5
        lda SPREC+11
        and #$ff-64-32
        ora T5
        sta [SQ32],z
        inz
        lda [SQ32],z
        and #$f1
        sta T5
        lda SPREC+12
        and #$0e
        ora T5
        sta [SQ32],z
        ldz #10
        lda SPREC+13
        sta [SQ32],z
        inz
        lda SPREC+14
        sta [SQ32],z
        jmp livedraw
; the object SQ32 gone
vanish: ldz #6
        lda [SQ32],z
        ora #32
        sta [SQ32],z
        ldz #8
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
        jsr livedraw
        jmp drawview
; CHG = UOBJ's charges left (as many as a new one has - SPREC+3 - if not counted yet) / set (chargeset)
chargeget:
        ldx #0
.l:     cpx CHGN
        bcs .new
        lda CHGOBJ,x
        cmp UOBJ
        bne .n
        lda CHGOBJ+1,x
        cmp UOBJ+1
        beq .got
.n:     inx
        inx
        bra .l
.got:   lda CHGLEFT,x
        sta CHG
        lda CHGLEFT+1,x
        sta CHG+1
        rts
.new:   lda SPREC+3
        sta CHG
        lda SPREC+4
        sta CHG+1
        rts
chargeset:
        ldx #0
.l:     cpx CHGN
        bcs .new
        lda CHGOBJ,x
        cmp UOBJ
        bne .n
        lda CHGOBJ+1,x
        cmp UOBJ+1
        beq .set
.n:     inx
        inx
        bra .l
.new:   cpx #CHG_N*2
        bcs .o
        lda UOBJ
        sta CHGOBJ,x
        lda UOBJ+1
        sta CHGOBJ+1,x
        inc CHGN
        inc CHGN
.set:   lda CHG
        sta CHGLEFT,x
        lda CHG+1
        sta CHGLEFT+1,x
.o:     rts

; ---- sextant ----
usesextant:
        jsr newline
        jsr underroof
        bcc .sky
        jsr thname
        lda #W_SKYHIDDEN
        ldx #0
        jsr format
        jmp .end
.sky:   lda SPREC+4             ; latitude: from the origin's row ($FFFF: the map's middle)
        cmp #$ff
        bne .oy
        lda MAPH
        lsr a
        ldx MAPH+1
        beq .y1
        lda #128
.y1:    bra .oy2
.oy:    lda SPREC+3
.oy2:   sta T7
        sec
        lda PY
        sbc T7
        jsr degrees
        ldx #W_NORTH
        bcs .ns
        ldx #W_SOUTH
.ns:    jsr trsay
        lda SPREC+2             ; longitude
        cmp #$ff
        bne .ox
        lda MAPW
        lsr a
        ldx MAPW+1
        beq .x1
        lda #128
.x1:    bra .ox2
.ox:    lda SPREC+1
.ox2:   sta T7
        sec
        lda PX
        sbc T7
        jsr degrees
        ldx #W_WEST
        bcs .we
        ldx #W_EAST
.we:    jsr trsay
.end:   jsr promptline
        sec
        rts
; A = cells from the origin (signed byte): EXA = |cells x units / units a degree| (toward 0), carry set if negative
degrees:
        ldx #0
        cmp #$80
        bcc .p
        eor #$ff
        clc
        adc #1
        ldx #1
.p:     stx TNEG
        sta T5                  ; x units (SPREC+5)
        lda SPREC+5
        sta T6
        lda #0
        sta EXA
        sta EXA+1
        ldx #8
.m:     lsr T6
        bcc .s
        clc
        lda EXA
        adc T5
        sta EXA
        bcc .s
        inc EXA+1
.s:     asl T5
        bcc .s2                 ; (T5 x 2 past 8 bits: kept in the high part)
        inc EXA+1               ; (approximate past 255 - maps are small)
.s2:    dex
        bne .m
        lda SPREC+6             ; / units a degree (at least 1)
        bne .d
        lda #1
.d:     sta T5
        lda #0
        sta T6
.l:     lda EXA+1               ; repeated subtraction
        bne .sub
        lda EXA
        cmp T5
        bcc .o
.sub:   sec
        lda EXA
        sbc T5
        sta EXA
        lda EXA+1
        sbc #0
        sta EXA+1
        inc T6
        bra .l
.o:     lda T6
        sta EXA
        lda #0
        sta EXA+1
        lda TNEG
        lsr a                   ; carry = negative
        rts
; EXA, word X ("{0} North,"): said
trsay:  stx T7
        ldx #0
        jsr decimal             ; NUMBUF
        lda #<NUMBUF
        sta FMTNAME
        lda #>NUMBUF
        sta FMTNAME+1
        lda #0
        sta FMTNAME+2
        sta FMTNAME+3
        lda T7
        ldx #0
        jsr format
        lda #' '
        jmp drawch
; FMTNAME = the thing's name ({0})
thname: ldz #8
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        ldy #1                  ; (its name: the names' table - FMTNAME)
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .c
        rts

; ---- clock ----
useclock:
        jsr newline
        lda SPREC+1             ; a sundial: under a roof or by night, no shadow
        beq .tell
        jsr underroof
        bcs .none
        lda HOUR
        cmp #6
        bcc .none
        cmp #18
        bcc .tell
.none:  jsr thname
        lda #W_NOSHADOW
        ldx #0
        jsr format
        jmp .end
.tell:  lda #' '                ; " 3:05pm"
        sta TBUF
        lda HOUR
.h:     cmp #12
        bcc .h2
        sbc #12
        bra .h
.h2:    cmp #0
        bne .h3
        lda #12
.h3:    sta EXA
        lda #0
        sta EXA+1
        ldx #0
        jsr decimal             ; NUMBUF
        ldx #0
        ldy #1
.c1:    lda NUMBUF,x
        beq .c2
        sta TBUF,y
        inx
        iny
        bra .c1
.c2:    lda #':'
        sta TBUF,y
        iny
        lda MINUTE
        ldx #'0'
.t:     cmp #10
        bcc .t2
        sbc #10
        inx
        bra .t
.t2:    pha
        txa
        sta TBUF,y
        iny
        pla
        ora #'0'
        sta TBUF,y
        iny
        lda #'a'
        ldx HOUR
        cpx #12
        bcc .ap
        lda #'p'
.ap:    sta TBUF,y
        iny
        lda #'m'
        sta TBUF,y
        iny
        lda #0
        sta TBUF,y
        lda #<TBUF
        ldx #>TBUF
        jsr say
.end:   jsr promptline
        sec
        rts

; ---- map ----
usemap: lda SPREC+16            ; when it's used: 1 Peer, 2 Wizard Eye (overlay 33)
        cmp #1
        bne .ne
        lda #<(OV+9)
        jsr eye33
        jsr promptline
        sec
        rts
.ne:    cmp #2
        bne .pic
        lda #<(OV+12)
        jsr eye33
        sec
        rts
.pic:   jsr drawview            ; its picture, in the middle of the view
        lda SPREC+1
        sta SPR
        lda SPREC+2
        sta SPR+1
        jsr sprsetup            ; SW, SH
        lda VCL                 ; the view's size in pixels
        jsr x16
        sta MVW
        lda VRL
        jsr x16
        sta MVH
        sec
        lda MVW
        sbc SW
        lsr a
        sta MX0
        sec
        lda MVH
        sbc SH
        lsr a
        sta MY0
        clc
        lda VXL
        adc MX0
        sta X0
        lda #0
        adc #0
        sta X0+1
        clc
        lda VYL
        adc MY0
        sta Y0
        lda #0
        sta Y0+1
        lda VXL                 ; (the clip: the view)
        sta XBEG
        lda #0
        sta XBEG+1
        clc
        lda VXL
        adc MVW
        sta XEND
        lda #0
        adc #0
        sta XEND+1
        lda VYL
        sta YBEG
        clc
        adc MVH
        sta YEND
        jsr blit
        jsr mapcross
.k:     jsr getkey              ; till a key
        beq .k
        jsr drawview
        jsr promptline
        sec
        rts
eye33:  sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #33
        jmp ovcall
x16:    cmp #16
        bcc .s
        lda #255
        rts
.s:     asl a
        asl a
        asl a
        asl a
        rts
; the cross where the party is, if the map shows it (shows; outdoors only; needs a sextant; its area - the whole map or its cells)
mapcross:
        lda SPREC+3
        bne .sh
        rts
.sh:    lda SPREC+4             ; outdoors only
        beq .od
        jsr underroof
        bcc .od
        rts
.od:    lda SPREC+5             ; needs a sextant
        beq .se
        jsr hassextant
        bcs .se
        rts
.se:    lda SPREC+7             ; the area
        cmp #$ff
        bne .area
        lda #0
        sta AX
        sta AY
        lda MAPW+1
        beq .w8
        lda #255
        bra .w9
.w8:    lda MAPW
.w9:    sta AW
        lda MAPH+1
        beq .h8
        lda #255
        bra .h9
.h8:    lda MAPH
.h9:    sta AH
        bra .in
.area:  lda SPREC+6
        sta AX
        lda SPREC+8
        sta AY
        sec
        lda SPREC+10
        sbc AX
        clc
        adc #1
        sta AW
        sec
        lda SPREC+12
        sbc AY
        clc
        adc #1
        sta AH
.in:    sec                     ; inside it?
        lda PX
        sbc AX
        lbcc .o
        cmp AW
        bcs .o
        sta T5                  ; x = left + (PX - ax) x width / area width
        lda SW
        jsr muldiv              ; A = T5 x A / AW
        clc
        adc MX0
        sta CXP
        sec
        lda PY
        sbc AY
        bcc .o
        cmp AH
        bcs .o
        sta T5
        lda AW
        pha
        lda AH
        sta AW
        lda SH
        jsr muldiv
        tax
        pla
        sta AW
        txa
        clc
        adc MY0
        sta CYP
        lda SPREC+14            ; its colour (the IIgs's number - the MEGA65's)
        and #15
        tax
        lda COLMAP,x
        sta PCOL
        lda #$fe                ; a cross, 5 pixels
        sta CI
.c:     clc
        lda CXP
        adc CI
        sta PXX
        lda CYP
        sta PYY
        jsr plot1
        lda CXP
        sta PXX
        clc
        lda CYP
        adc CI
        sta PYY
        jsr plot1
        inc CI
        lda CI
        cmp #3
        bne .c
.o:     rts
; A = T5 x A / AW (8 bits)
muldiv: sta T6
        lda #0
        sta T3
        sta T4
        ldx #8
.m:     lsr T6
        bcc .s
        clc
        lda T3
        adc T5
        sta T3
        bcc .s
        inc T4
.s:     asl T5
        dex
        bne .m
        ldx #0                  ; / AW
.d:     lda T4
        bne .sub
        lda T3
        cmp AW
        bcc .o
.sub:   sec
        lda T3
        sbc AW
        sta T3
        lda T4
        sbc #0
        sta T4
        inx
        bra .d
.o:     txa
        rts
; the view's pixel PXX, PYY in PCOL (the framebuffer: columns of 8 pixels)
plot1:  lda PXX
        cmp MVW
        lbcs .o
        lda PYY
        cmp MVH
        lbcs .o
        clc
        lda VXL
        adc PXX
        sta T3
        lda #0
        adc #0
        sta T4
        clc
        lda VYL
        adc PYY
        sta T6
        lda T3                  ; (x >> 3) x 1600 + y x 8 + x & 7
        sta Q0
        lda T4
        lsr a
        ror Q0
        lsr a
        ror Q0
        lsr a
        ror Q0
        lda #0
        sta Q1
        ldx #6
.m6:    asl Q0
        rol Q1
        dex
        bne .m6
        lda Q0
        sta L32
        lda Q1
        sta L32+1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        lda T6
        sta Q0
        lda #0
        sta Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        lda T3
        and #7
        clc
        adc L32
        sta L32
        bcc .c
        inc L32+1
.c:     jsr ptrbank             ; (the screen, or the hidden view while it is drawn - b1049)
        ldz #0
        lda PCOL
        sta [L32],z
.o:     rts

; carry set if the party carries a sextant (a special 7)
hassextant:
        ldx #63                 ; (SPREC kept)
.k:     lda SPREC,x
        sta SPKEEP,x
        dex
        bpl .k
        lda SQ32
        pha
        lda SQ32+1
        pha
        lda SQ32+2
        pha
        lda SQ32+3
        pha
        lda #0
        sta FOUND
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .d
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        ldx #3
.q:     lda Q32,x
        sta SQ32,x
        dex
        bpl .q
        jsr specrec
        bcc .n
        cmp #SP_SEXTANT
        bne .n
        inc FOUND
.n:     jsr objnext
        bra .l
.d:     pla
        sta SQ32+3
        pla
        sta SQ32+2
        pla
        sta SQ32+1
        pla
        sta SQ32
        ldx #63
.r:     lda SPKEEP,x
        sta SPREC,x
        dex
        bpl .r
        lda FOUND
        cmp #1
        rts

; carry set: the Avatar under a roof (an object with Other $FFFD on this map whose picture covers his cell: its right column its
; x, its bottom row its y - look.s UnderRoof)
underroof:
        jsr objs0
.l:     lda CNT
        ora CNT+1
        lbeq .no
        ldz #10
        lda [Q32],z
        cmp #$fd
        lbne .n
        inz
        lda [Q32],z
        cmp #$ff
        lbne .n
        ldz #6
        lda [Q32],z
        and #96
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0                  ; right: its x >= PX; left: x - width / 16 < PX
        lda [Q32],z
        cmp PX
        bcc .n
        ldz #4
        lda [Q32],z
        sta SPR
        inz
        lda [Q32],z
        sta SPR+1
        lda Q32                 ; (sprsetup uses S32 and the T's: Q32 kept)
        pha
        lda Q32+1
        pha
        lda Q32+2
        pha
        lda Q32+3
        pha
        jsr sprsetup
        pla
        sta Q32+3
        pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
        lda SW
        lsr a
        lsr a
        lsr a
        lsr a
        sta T5
        ldz #0
        sec
        lda [Q32],z
        sbc T5
        bcc .x                  ; (past the left edge: over it)
        cmp PX
        bcs .n
.x:     lda SH
        lsr a
        lsr a
        lsr a
        lsr a
        sta T5
        ldz #2
        lda [Q32],z
        cmp PY
        bcc .n
        sec
        sbc T5
        bcc .y
        cmp PY
        bcs .n
.y:     sec
        rts
.n:     jsr objnext
        lbra .l
.no:    clc
        rts

; ---- the keychain on the Avatar: every key the party carries goes onto it ----
ringadd:
        jsr newline
        lda #0
        sta FOUND
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .d
        ldz #6                  ; carried, a key (+7 bit 1), not gone, not inside
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #3
        cmp #2
        bne .n
        ldx RINGN
        cpx #32
        bcs .d
        txa
        asl a
        tax
        ldz #10                 ; its code
        lda [Q32],z
        sta RINGKEYS,x
        inz
        lda [Q32],z
        sta RINGKEYS+1,x
        inc RINGN
        inc FOUND
        ldz #6                  ; the key gone onto the ring
        lda [Q32],z
        ora #32
        sta [Q32],z
.n:     jsr objnext
        bra .l
.d:     jsr livedraw
        lda FOUND
        bne .some
        lda #W_NOKEYS
        ldx #0
        jsr printsaid
        jmp promptline
.some:  sta EXA
        lda #0
        sta EXA+1
        ldx #W_KEYSADDED
        jsr trsay
        jmp promptline

objs0:  ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
objnext:
        clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .d
        dec CNT+1
.d:     dec CNT
        rts

; words of mine (A / X) on a line
say:    sta TP32
        stx TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        lda TXTCOL
        jsr setcolor
        jsr saytext
        jmp newline

SNOTHING: .text "Nothing happens."
        .byte 0
SN:     .word 0
UTYPE:  .byte 0
UOBJ:   .word 0
CHG:    .word 0
TNEG:   .byte 0
FOUND:  .byte 0
MVW:    .byte 0
MVH:    .byte 0
MX0:    .byte 0
MY0:    .byte 0
AX:     .byte 0
AY:     .byte 0
AW:     .byte 0
AH:     .byte 0
CXP:    .byte 0
CYP:    .byte 0
CI:     .byte 0
PXX:    .byte 0
PYY:    .byte 0
PCOL:   .byte 0
Q0:     .byte 0
Q1:     .byte 0
TBUF:   .fill 16
SPREC:  .fill 64
SPKEEP: .fill 64
