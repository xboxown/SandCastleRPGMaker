; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 39: riding (the IIgs's ride.s - U6GameWindow.Ride.cs): a ship, a skiff,
; a balloon, a horse - one object. Use on it beside it: (with its deed, if it needs one - else its own words) you board it - you
; stand where it stood, drawn in its Boarded look for the way you face (its Moving look a moment after each step - the core's
; RIDELOOK, RIDELOOKS), the party aboard out of sight. Land goes where one can walk, Ocean over water only, Flight anywhere
; (the core's mayenter, RIDEKIND). Use on yourself: off, beside it (never onto water) - it stays there, facing the way it went.
; Special kind 16 (34 bytes): kind (0 land, 1 ocean, 2 flight), its looks - empty S N E W, boarded x 4, moving x 4 ($FFFF
; unset) -, the deed's name ($FFFF none), its words without it (a code), board sound, leave sound. Boarded, the object is
; flagged 16 + 32 (gone from the map, kept in saves): a loaded game rides again (+6). b1008.
        jmp rideuse             ; +0 Use on DROPREC: carry set - a vehicle (boarded, or its words)
        jmp rideleave           ; +3 Use on yourself while riding: off, beside it
        jmp rideresume          ; +6 a loaded game: the vehicle flagged boarded ridden again
SP_RIDE  = 16
W_NOLAND = 132
SQ32  = $b0
SR32  = $b4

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
        lda #M_SPECIALS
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
.ok:    ldz #0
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
.b:     lda SN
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
        clc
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
.c:     ldz #0
        ldx #0
.cp:    lda [SR32],z
        sta SPREC,x
        inz
        inx
        cpx #34
        bne .cp
        lda SPREC
        sec
        rts
.no:    clc
        rts
sound:  cpx #$ff
        beq .o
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
        jmp ovcall
.o:     rts
; the vehicle's looks into the core (RIDELOOKS: empty, boarded, moving - 4 each), its kind
looks:  ldx #0
.c:     lda SPREC+2,x
        sta RIDELOOKS,x
        inx
        cpx #24
        bne .c
        lda SPREC+1
        sta RIDEKIND
        jmp ridelook
; RIDELOOK = its boarded look for the way the Avatar faces (else its empty one)
ridelook:
        lda FACING
        and #3
        asl a
        tax
        lda RIDELOOKS+9,x
        cmp #$ff
        beq .e
        lda RIDELOOKS+8,x
        sta RIDELOOK
        lda RIDELOOKS+9,x
        sta RIDELOOK+1
        rts
.e:     lda RIDELOOKS,x
        sta RIDELOOK
        lda RIDELOOKS+1,x
        sta RIDELOOK+1
        rts

rideuse:
        ldx #3
.c:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .c
        jsr specrec
        bcc .no
        cmp #SP_RIDE
        bne .no
        lda RIDEON
        beq .deed
        sec                     ; (riding already)
        rts
.no:    clc
        rts
.deed:  lda SPREC+27            ; its deed, carried by the party?
        cmp #$ff
        beq .go
        jsr hasdeed
        bcs .go
        ldx SPREC+28            ; its words: a Show Text of their own (a code)
        ldy SPREC+29
        lda #18                 ; (its page's trigger - ride.s QueueEvent 18; T_USED never matched it: nothing said, b1050)
        jsr queueown
        jsr runqueue
        sec
        rts
.go:    ldx #3                  ; aboard
.k:     lda SQ32,x
        sta RIDEREC,x
        dex
        bpl .k
        lda #1
        sta RIDEON
        ldz #0                  ; you stand where it stood
        lda [SQ32],z
        sta PX
        ldz #2
        lda [SQ32],z
        sta PY
        ldz #6                  ; gone from the map while you ride (16: boarded)
        lda [SQ32],z
        ora #32+16
        sta [SQ32],z
        jsr looks
        lda SPREC+30
        ldx SPREC+31
        jsr sound
        jsr drawview
        jsr promptline
        sec
        rts
; carry set: a thing named SPREC+26 carried (flags 64, not gone)
hasdeed:
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        ldz #8
        lda [Q32],z
        cmp SPREC+26
        bne .n
        inz
        lda [Q32],z
        cmp SPREC+27
        bne .n
        sec
        rts
.n:     jsr objnext
        bra .l
.no:    clc
        rts

; Use on yourself while riding: off, beside it - ground one can walk (not water), no one there
rideleave:
        lda RIDEON
        bne .r
        clc
        rts
.r:     ldx #0
.l:     cpx #8
        bcc .t
        jsr newline
        lda #W_NOLAND           ; nowhere to get off
        ldx #0
        jsr format
        jsr promptline
        sec
        rts
.t:     clc
        lda PX
        adc RDX,x
        sta NX
        clc
        lda PY
        adc RDY,x
        sta NY
        stx RK
        jsr flagsat             ; walkable (1), not water (2)
        and #3
        cmp #1
        bne .n
        jsr solidat
        bcc .off
.n:     ldx RK
        inx
        bra .l
.off:   ldx #3                  ; it stays where you got off, facing your way
.k:     lda RIDEREC,x
        sta SQ32,x
        dex
        bpl .k
        jsr specrec
        ldz #0
        lda PX
        sta [SQ32],z
        ldz #2
        lda PY
        sta [SQ32],z
        lda FACING
        and #3
        asl a
        tax
        lda SPREC+3,x
        cmp #$ff
        beq .nl
        ldz #4
        lda SPREC+2,x
        sta [SQ32],z
        inz
        lda SPREC+3,x
        sta [SQ32],z
.nl:    ldz #6
        lda [SQ32],z
        and #$ff-32-16
        sta [SQ32],z
        lda #0
        sta RIDEON
        sta RIDEKIND
        lda SPREC+32
        ldx SPREC+33
        jsr sound
        lda NX                  ; you, beside it; the party with you
        sta PX
        lda NY
        sta PY
        jsr partyhere
        jsr drawview
        jsr promptline
        sec
        rts
; the flags of the tile at NX, NY (TFLAGS + tile)
flagsat:
        jsr cellat
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta P32
        lda TFLAGS+1
        adc T4
        sta P32+1
        lda TFLAGS+2
        adc #0
        sta P32+2
        lda TFLAGS+3
        sta P32+3
        ldz #0
        lda [P32],z
        rts
; the party's members where the Avatar is (aboard they were out of sight)
partyhere:
        ldx #3
.p:     lda PARTYP,x
        sta WP,x
        dex
        bpl .p
        lda PARTYN
        sta RK
.m:     lda RK
        beq .o
        ldz #0
        lda PX
        sta [WP],z
        ldz #2
        lda PY
        sta [WP],z
        clc
        lda WP
        adc #64
        sta WP
        bcc .c
        inc WP+1
.c:     dec RK
        bra .m
.o:     rts

; a loaded game: a vehicle flagged boarded (16 + 32, not carried) - ridden again
rideresume:
        lda #0
        sta RIDEON
        sta RIDEKIND
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .o
        ldz #6
        lda [Q32],z
        and #32+16+64
        cmp #32+16
        bne .n
        ldx #3
.q:     lda Q32,x
        sta SQ32,x
        dex
        bpl .q
        lda CNT
        pha
        lda CNT+1
        pha
        jsr specrec
        pla
        sta CNT+1
        pla
        sta CNT
        bcc .n
        cmp #SP_RIDE
        bne .n
        ldx #3
.k:     lda SQ32,x
        sta RIDEREC,x
        dex
        bpl .k
        lda #1
        sta RIDEON
        jmp looks
.n:     jsr objnext
        bra .l
.o:     rts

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

RDX:    .byte 0, 1, $ff, 0, 1, $ff, 1, $ff
RDY:    .byte 1, 0, 0, $ff, 1, 1, $ff, $ff
RK:     .byte 0
SN:     .word 0
SPREC:  .fill 34
