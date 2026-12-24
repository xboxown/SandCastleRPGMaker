; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 46: Object Kits as one body (the IIgs's kit.s - Engine/ObjectKitBuilder.cs):
; GAME.DAT's bodies (a mark "kits": u16 count, each 11 words - pieces, events, the kit's look, name, icon, takeable, the first
; piece's own look, name, icon, other, flags; then each piece object, dx, dy; each event map, event, dx, dy). Get on any piece:
; the whole body folds into its first piece (that record becomes the kit - its look, name, icon - and is what is taken; the other
; pieces and the events hidden). Lying on the map folded (put down, a Get refused): unfolded where it lies (after each command:
; promptline). A blow on any piece is a blow on the body (the first piece under the kit's name); broken, every piece and event
; goes and every chest of it spills. Folded is the first piece's name being the kit's (kept so in a saved game). b1026.
        jmp getfold             ; +0 Get on DROPREC: a piece of a body - the body folded, DROPREC its first piece
        jmp settle              ; +3 after each command: folded bodies lying on the map unfolded
        jmp breakredirect       ; +6 a blow on DROPREC: a piece - the first piece under the kit's name (DROPREC it)
        jmp breakafter          ; +9 after the blow: broken - everything goes, chests spill; else the first piece's own name back
        jmp evsync              ; +12 a new map: its bodies' events where the bodies lie
        jmp piecething          ; +15 name $FFFC: the piece of the body whose event runs (KITPX, KITPY - its square; carry)
        jmp kitinit             ; +18 the game starts: KITN
KB_SIZE = 142
KB_NP   = 0
KB_NE   = 2
KB_SPR  = 4
KB_NAME = 6
KB_ICON = 8
KB_TAKE = 10
KB_RSPR = 12
KB_RNAM = 14
KB_RICO = 16
KB_ROTH = 18
KB_RFL  = 20
KB_P    = 22                    ; 12 pieces: object, dx, dy
KB_E    = 94                    ; 6 events: map, event, dx, dy
SQ32  = $b0
EV32  = $b4
KT32  = $b8                     ; (KITTAB here)

; the bodies copied here, the first time (KITN in the core)
kitinit:
        lda LOADED
        lbne .o
        inc LOADED
        lda #M_KITS
        jsr part
        ldz #0
        lda [P32],z
        cmp #21
        bcc .n
        lda #20
.n:     sta KITN
        sta KN
        lda #2
        jsr padd
        lda #<KITTAB
        sta DP
        lda #>KITTAB
        sta DP+1
.b:     lda KN
        lbeq .o
        ldz #0                  ; its pieces, its events
        lda [P32],z
        sta NP
        ldz #2
        lda [P32],z
        sta NE
        ldy #0                  ; the 11 words
.h:     tya
        taz
        lda [P32],z
        sta (DP),y
        iny
        cpy #22
        bne .h
        lda #22
        jsr padd
        lda NP                  ; the pieces: 6 bytes each, at KB_P
        asl a
        clc
        adc NP
        asl a
        sta T5
        ldy #KB_P
        ldz #0
.p:     lda T5
        beq .pe
        lda [P32],z
        sta (DP),y
        iny
        inz
        dec T5
        bra .p
.pe:    tza
        jsr padd
        lda NE                  ; the events: 8 bytes each, at KB_E
        asl a
        asl a
        asl a
        sta T5
        ldy #KB_E
        ldz #0
.e:     lda T5
        beq .ee
        lda [P32],z
        sta (DP),y
        iny
        inz
        dec T5
        bra .e
.ee:    tza
        jsr padd
        clc
        lda DP
        adc #<KB_SIZE
        sta DP
        lda DP+1
        adc #>KB_SIZE
        sta DP+1
        dec KN
        lbra .b
.o:     rts
padd:   clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts
; KT32 = body KI's place in KITTAB (bank 0: the overlay)
kbat:   lda #<KITTAB
        sta KT32
        lda #>KITTAB
        sta KT32+1
        lda #0
        sta KT32+2
        sta KT32+3
        ldx KI
.l:     cpx #0
        beq .o
        clc
        lda KT32
        adc #<KB_SIZE
        sta KT32
        lda KT32+1
        adc #>KB_SIZE
        sta KT32+1
        dex
        bra .l
.o:     rts
; UOBJ = SQ32's number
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
; SQ32 = object T5 / T6
objat:  lda T5
        sta T3
        lda T6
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
; carry set: object UOBJ is a piece of body KI (KT32)
kitfind:
        lda #0
        sta KI
.b:     lda KI
        cmp KITN
        bcc .one
        clc
        rts
.one:   jsr kbat
        ldz #KB_NP
        lda [KT32],z
        sta T7
        ldz #KB_P
.p:     lda T7
        beq .nb
        lda [KT32],z
        cmp UOBJ
        bne .n
        inz
        lda [KT32],z
        dez
        cmp UOBJ+1
        beq .y
.n:     tza
        clc
        adc #6
        taz
        dec T7
        bra .p
.nb:    inc KI
        bra .b
.y:     sec
        rts
; SQ32 = body KI's first piece
kitrep: ldz #KB_P
        lda [KT32],z
        sta T5
        inz
        lda [KT32],z
        sta T6
        jmp objat
; carry set: body KI is folded (its first piece's name the kit's)
folded: jsr kitrep
        ldz #8
        lda [SQ32],z
        ldz #KB_NAME
        cmp [KT32],z
        bne .no
        ldz #9
        lda [SQ32],z
        ldz #KB_NAME+1
        cmp [KT32],z
        bne .no
        sec
        rts
.no:    clc
        rts
; Z = A from KT32 (a word into T5 / T6)
kword:  taz
        lda [KT32],z
        sta T5
        inz
        lda [KT32],z
        sta T6
        rts

; ---- Get ----
getfold:
        ldx #3
.c:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .c
        jsr objidx
        jsr kitfind
        bcs .kit
        rts
.kit:   jsr folded
        bcs .rep
        jsr kitrep              ; the first piece becomes the kit
        lda #KB_SPR
        jsr kword
        ldz #4
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        lda #KB_NAME
        jsr kword
        ldz #8
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        ldz #10
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
        lda #KB_ICON
        jsr kword
        ldz #12
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        ldz #KB_TAKE            ; not solid, nothing special; taken if its Too Heavy is off
        lda [KT32],z
        and #1
        asl a
        ldz #6
        sta [SQ32],z
        jsr hiderest
.rep:   jsr kitrep              ; DROPREC: the kit
        ldx #3
.r:     lda SQ32,x
        sta DROPREC,x
        dex
        bpl .r
        jmp drawview
; body KI's other pieces hidden, its events away (on no square)
hiderest:
        ldz #KB_NP
        lda [KT32],z
        sec
        sbc #1
        beq .ev
        bmi .ev
        sta KN
        lda #KB_P+6
        sta PO
.p:     lda PO
        jsr kword
        jsr objat
        ldz #6
        lda [SQ32],z
        ora #32
        sta [SQ32],z
        clc
        lda PO
        adc #6
        sta PO
        dec KN
        bne .p
.ev:    lda #0
        sta PLACE
        jmp moveevents
; body KI's events of this map to EX, EY + their dx, dy (PLACE 1), or nowhere ($FFFF)
moveevents:
        ldz #KB_NE
        lda [KT32],z
        bne .go
        rts
.go:    sta KN
        lda #KB_E
        sta EO
.e:     lda EO                  ; its map: this one?
        taz
        lda [KT32],z
        sta T3
        lda CURBITS
        lsr a
        lsr a
        lsr a
        lsr a
        cmp T3
        lbne .nx
        lda EO                  ; event number n of the map
        clc
        adc #2
        jsr kword
        lda T6
        cmp EVCOUNT+1
        bcc .ok
        lbne .nx
        lda T5
        cmp EVCOUNT
        lbcs .nx
.ok:    ldx #3
.p:     lda EVPTR,x
        sta EV32,x
        dex
        bpl .p
.w:     lda T5
        ora T6
        beq .at
        ldz #6                  ; on: 8 + its code
        clc
        lda [EV32],z
        adc #8
        sta T3
        inz
        lda [EV32],z
        adc #0
        sta T4
        clc
        lda EV32
        adc T3
        sta EV32
        lda EV32+1
        adc T4
        sta EV32+1
        bcc .w2
        inc EV32+2
.w2:    lda T5
        bne .w3
        dec T6
.w3:    dec T5
        bra .w
.at:    lda PLACE
        bne .pl
        ldz #0
        lda #$ff
        sta [EV32],z
        inz
        sta [EV32],z
        inz
        sta [EV32],z
        inz
        sta [EV32],z
        bra .nx
.pl:    lda EO
        clc
        adc #4
        taz
        lda [KT32],z
        clc
        adc EX
        ldz #0
        sta [EV32],z
        inz
        lda #0
        sta [EV32],z
        lda EO
        clc
        adc #6
        taz
        lda [KT32],z
        clc
        adc EY
        ldz #2
        sta [EV32],z
        inz
        lda #0
        sta [EV32],z
.nx:    clc
        lda EO
        adc #8
        sta EO
        dec KN
        lbne .e
        rts

; ---- after each command: every folded body lying on the map unfolded where it lies ----
settle: lda #0
        sta DREW
        sta KI
.b:     lda KI
        cmp KITN
        bcs .x
        jsr kbat
        jsr folded
        bcc .nb
        ldz #6
        lda [SQ32],z
        and #32+64
        bne .nb
        inz
        lda [SQ32],z
        and #1
        bne .nb
        jsr unfold
        inc DREW
.nb:    inc KI
        bra .b
.x:     lda DREW
        beq .r
        jmp drawview
.r:     rts
; the folded body KI unfolded where its first piece lies
unfold: jsr kitrep
        ldz #0
        lda [SQ32],z
        sta EX
        ldz #2
        lda [SQ32],z
        sta EY
        ldz #7
        lda [SQ32],z
        and #$f0
        sta BITS
        lda #KB_RSPR            ; the first piece itself again
        jsr kword
        ldz #4
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        lda #KB_RNAM
        jsr kword
        ldz #8
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        lda #KB_ROTH
        jsr kword
        ldz #10
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        lda #KB_RICO
        jsr kword
        ldz #12
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        ldz #14
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
        lda #KB_RFL
        jsr kword
        ldz #6
        lda T5
        and #$ff-32-64
        sta [SQ32],z
        inz
        lda T6
        and #$0e
        ora BITS
        sta [SQ32],z
        ldz #KB_NP              ; the others round it
        lda [KT32],z
        sec
        sbc #1
        beq .ev
        bmi .ev
        sta KN
        lda #KB_P+6
        sta PO
.p:     lda PO
        jsr kword
        jsr objat
        lda PO
        clc
        adc #2
        taz
        lda [KT32],z
        clc
        adc EX
        ldz #0
        sta [SQ32],z
        lda PO
        clc
        adc #4
        taz
        lda [KT32],z
        clc
        adc EY
        ldz #2
        sta [SQ32],z
        ldz #14
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
        ldz #6
        lda [SQ32],z
        and #$ff-32-64
        sta [SQ32],z
        inz
        lda [SQ32],z
        and #$0e
        ora BITS
        sta [SQ32],z
        clc
        lda PO
        adc #6
        sta PO
        dec KN
        bne .p
.ev:    lda #1                  ; its events round it
        sta PLACE
        jmp moveevents

; ---- a new map: its bodies' events where the bodies lie now - nowhere while folded, carried or broken ----
evsync: lda #0
        sta KI
.b:     lda KI
        cmp KITN
        bcs .x
        jsr kbat
        jsr kitrep
        ldz #0
        lda [SQ32],z
        sta EX
        ldz #2
        lda [SQ32],z
        sta EY
        ldz #6
        lda [SQ32],z
        and #32+64
        beq .on
        lda #0
        sta PLACE
        bra .mv
.on:    jsr folded
        lda #0
        bcs .pl
        lda #1
.pl:    sta PLACE
.mv:    jsr moveevents
        inc KI
        bra .b
.x:     rts

; ---- a blow on any piece is a blow on the body ----
breakredirect:
        lda #0
        sta STRUCK
        ldx #3
.c:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .c
        jsr objidx
        jsr kitfind
        bcs .kit
        rts
.kit:   jsr folded
        bcc .on
        rts                     ; (folded: it is the kit already)
.on:    lda KI
        clc
        adc #1
        sta STRUCK
        jsr kitrep
        lda #KB_NAME
        jsr kword
        ldz #8
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        ldx #3
.r:     lda SQ32,x
        sta DROPREC,x
        dex
        bpl .r
        rts
breakafter:
        lda STRUCK
        bne .go
        rts
.go:    sec
        sbc #1
        sta KI
        lda #0
        sta STRUCK
        jsr kbat
        jsr kitrep
        lda #KB_RNAM            ; its own name again
        jsr kword
        ldz #8
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        ldz #6
        lda [SQ32],z
        and #32
        bne .broken
        rts
.broken:
        jsr hiderest            ; every piece and event goes (its chests' things: overlay 14 spills the struck one's)
        jmp drawview

; ---- name $FFFC: the piece of the body whose event runs - its own event (SELFREC a piece), or the map event (EVSCAN) ----
piecething:
        lda SELFREC+2
        ora SELFREC+3
        beq .map
        ldx #3
.c:     lda SELFREC,x
        sta SQ32,x
        dex
        bpl .c
        jsr objidx
        jsr kitfind
        bcc .no
        bra .got
.map:   lda #0                  ; the body with this map event (the one running: EVSCAN - 1)
        sta KI
.b:     lda KI
        cmp KITN
        bcs .no
        jsr kbat
        ldz #KB_NE
        lda [KT32],z
        sta KN
        lda #KB_E
        sta EO
.e:     lda KN
        beq .nb
        lda EO
        taz
        lda [KT32],z
        sta T3
        lda CURBITS
        lsr a
        lsr a
        lsr a
        lsr a
        cmp T3
        bne .ne
        lda EO
        clc
        adc #2
        taz
        lda [KT32],z
        clc
        adc #1
        cmp EVSCAN
        beq .got
.ne:    clc
        lda EO
        adc #8
        sta EO
        dec KN
        bra .e
.nb:    inc KI
        bra .b
.got:   jsr kitrep              ; its first piece
        ldx #3
.g:     lda SQ32,x
        sta Q32,x
        dex
        bpl .g
        sec
        rts
.no:    clc
        rts

LOADED: .byte 0
KI:     .byte 0
KN:     .byte 0
NP:     .byte 0
NE:     .byte 0
PO:     .byte 0
EO:     .byte 0
EX:     .byte 0
EY:     .byte 0
BITS:   .byte 0
PLACE:  .byte 0
DREW:   .byte 0
STRUCK: .byte 0
UOBJ:   .word 0
DP     = $bc
KITTAB: .fill 20*KB_SIZE
