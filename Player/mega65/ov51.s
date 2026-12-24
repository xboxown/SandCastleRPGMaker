; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 51: cold and hot zones (the IIgs's temp.s - U6GameWindow.Temperature.cs,
; Exult's Actor::check_temperature). Once a game minute, for the Avatar and each member: in a Cold zone with worn warmth under 100
; (-75 plus each worn thing's Warmth on the head, body, hands, back, legs and feet) it gets colder by 1 + (100 - warmth) / 20, up
; to 63; with 100 or more, or out of it, it warms up (5 a minute). A third of the time it says so, and from 50 it is hurt: 1, from
; 60 1-3. Heat the same with Cooling. Immune ones never feel it. GAME.DAT (M_TEMPZONES): u16 zones, each map, x, y, width, height,
; kind (1 cold, 2 hot); u16 gear, each name, warmth, cooling; u16 immune, each name, flags (1 cold, 2 heat). b1033.
        jmp tempminute          ; +0 a game minute
W_COLD     = 91
W_FREEZING = 92
W_HOT      = 93
W_BURNING  = 94
TZ32  = $b0

tempminute:
        lda #M_TEMPZONES
        jsr part
        ldz #0
        lda [P32],z
        bne .go
        rts
.go:    lda #0
        sta TK
.l:     lda TK
        cmp PARTYN
        beq .one
        bcc .one
        rts
.one:   lda TK                  ; who: the Avatar (0), else member TK - 1
        bne .mem
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        lda PX
        sta TX
        lda PY
        sta TY
        lda #$ff
        sta TOWN
        sta TOWN+1
        bra .who
.mem:   sec
        sbc #1
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc PARTYP
        sta WP
        lda PARTYP+1
        adc #0
        sta WP+1
        lda PARTYP+2
        sta WP+2
        lda PARTYP+3
        sta WP+3
        ldz #0
        lda [WP],z
        sta TX
        ldz #2
        lda [WP],z
        sta TY
        ldz #58                 ; its owner code
        lda [WP],z
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ldz #60
        ora [WP],z
        sta TOWN
        ldz #58
        lda [WP],z
        lsr a
        lsr a
        ora #$80
        sta TOWN+1
.who:   ldz #6                  ; dead or knocked out: not now
        lda [WP],z
        and #4+32
        bne .n
        jsr immunity
        sta TIMM
        lda #1                  ; the cold
        sta TKIND
        jsr tempstep
        ldz #6
        lda [WP],z
        and #4
        bne .n
        lda #2                  ; the heat
        sta TKIND
        jsr tempstep
.n:     inc TK
        jmp .l

; TZ32 = the part's list A (0 zones, 1 gear, 2 immune), its count in TN
listat: sta T7
        lda #M_TEMPZONES
        jsr part
        ldx #3
.c:     lda P32,x
        sta TZ32,x
        dex
        bpl .c
        lda #12
        sta TSZ
.l:     ldz #0
        lda [TZ32],z
        sta TN
        lda T7
        beq .o
        lda TN                  ; past this list
        ldx TSZ
        jsr mulx
        clc
        lda T3
        adc #2
        sta T3
        bcc .a
        inc T4
.a:     clc
        lda TZ32
        adc T3
        sta TZ32
        lda TZ32+1
        adc T4
        sta TZ32+1
        bcc .b
        inc TZ32+2
.b:     lda TSZ                 ; zones 12, gear 6, immune 4
        cmp #12
        bne .b2
        lda #6
        bra .b3
.b2:    lda #4
.b3:    sta TSZ
        dec T7
        bra .l
.o:     clc                     ; (past the count)
        lda TZ32
        adc #2
        sta TZ32
        bcc .o2
        inc TZ32+1
        bne .o2
        inc TZ32+2
.o2:    rts
; T3 / T4 = A x X
mulx:   sta T5
        lda #0
        sta T3
        sta T4
.l:     cpx #0
        beq .o
        clc
        lda T3
        adc T5
        sta T3
        bcc .n
        inc T4
.n:     dex
        bra .l
.o:     rts
tzadd:  clc
        adc TZ32
        sta TZ32
        bcc .o
        inc TZ32+1
        bne .o
        inc TZ32+2
.o:     rts
; A = WP's immunities (1 cold, 2 heat)
immunity:
        lda #2
        jsr listat
.l:     lda TN
        beq .no
        ldz #0
        lda [TZ32],z
        ldz #C_NAME
        cmp [WP],z
        bne .n
        ldz #1
        lda [TZ32],z
        ldz #C_NAME+1
        cmp [WP],z
        bne .n
        ldz #2
        lda [TZ32],z
        rts
.n:     lda #4
        jsr tzadd
        dec TN
        bra .l
.no:    lda #0
        rts
; carry set: TX, TY on this map in a zone of kind TKIND
inzone: lda #0
        jsr listat
.l:     lda TN
        beq .no
        ldz #10
        lda [TZ32],z
        cmp TKIND
        bne .n
        lda CURBITS
        lsr a
        lsr a
        lsr a
        lsr a
        ldz #0
        cmp [TZ32],z
        bne .n
        lda TX
        sec
        ldz #2
        sbc [TZ32],z
        bcc .n
        ldz #6
        cmp [TZ32],z
        bcs .n
        lda TY
        sec
        ldz #4
        sbc [TZ32],z
        bcc .n
        ldz #8
        cmp [TZ32],z
        bcs .n
        sec
        rts
.n:     lda #12
        jsr tzadd
        dec TN
        bra .l
.no:    clc
        rts
; TPROT = -75 + the worn warmth / cooling (TKIND) of TOWN's things on the head, body, hands, back, legs, feet
protection:
        lda #$b5
        sta TPROT
        lda #$ff
        sta TPROT+1
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .d
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        lda [Q32],z             ; its slot + 1 (the flags' top 4 bits)
        lsr a
        lsr a
        lsr a
        lsr a
        cmp #1
        beq .w
        cmp #3
        beq .w
        cmp #5
        beq .w
        cmp #7
        beq .w
        cmp #8
        beq .w
        cmp #9
        bne .n
.w:     ldz #14
        lda [Q32],z
        cmp TOWN
        bne .n
        inz
        lda [Q32],z
        cmp TOWN+1
        bne .n
        jsr gearof
.n:     jsr objnext
        bra .l
.d:     rts
; Q32's name in the gear list: its warmth / cooling added to TPROT
gearof: lda #1
        jsr listat
.l:     lda TN
        beq .o
        ldz #0
        lda [TZ32],z
        ldz #8
        cmp [Q32],z
        bne .n
        ldz #1
        lda [TZ32],z
        ldz #9
        cmp [Q32],z
        bne .n
        ldz #2                  ; warmth
        lda TKIND
        cmp #1
        beq .a
        ldz #4                  ; cooling
.a:     clc
        lda [TZ32],z
        adc TPROT
        sta TPROT
        inz
        lda [TZ32],z
        adc TPROT+1
        sta TPROT+1
        rts
.n:     lda #6
        jsr tzadd
        dec TN
        bra .l
.o:     rts
; one minute of TKIND for WP (its temperature: TC / TH + TK)
tempstep:
        ldx TK
        lda TKIND
        cmp #1
        beq .c
        lda TH,x
        bra .t
.c:     lda TC,x
.t:     sta TT
        lda TIMM                ; immune: never feels it
        and TKIND
        lbne .ease
        jsr inzone
        lbcc .ease
        jsr protection
        lda TPROT+1
        bmi .colder
        lbne .ease
        lda TPROT
        cmp #100
        lbcs .ease
.colder:
        sec                     ; 1 + (100 - protection) / 20
        lda #100
        sbc TPROT
        sta T3
        lda #0
        sbc TPROT+1
        sta T4
        ldx #0
.dv:    lda T4
        bne .ds
        lda T3
        cmp #20
        bcc .dd
.ds:    sec
        lda T3
        sbc #20
        sta T3
        bcs .d2
        dec T4
.d2:    inx
        bra .dv
.dd:    inx
        txa
        clc
        adc TT
        cmp #64
        bcc .k
        lda #63
.k:     sta TT
        jsr store
        lda #0                  ; a third of the time it says so; from 50 it hurts
        sta EXA
        sta EXA+1
        sta EXC+1
        lda #2
        sta EXC
        jsr rand1
        lda EXA
        bne .o
        jsr newline
        lda TT
        cmp #30
        bcs .bad
        lda TKIND
        cmp #1
        beq .cw
        lda #W_HOT
        bra .say
.cw:    lda #W_COLD
        bra .say
.bad:   lda TKIND
        cmp #1
        beq .cb
        lda #W_BURNING
        bra .say
.cb:    lda #W_FREEZING
.say:   pha
        jsr wpname              ; {1} them
        pla
        ldx #0
        jsr tell
        lda TT
        cmp #50
        bcc .o
        cmp #60
        bcs .worse
        lda #1
        bra .hurt
.worse: lda #1
        sta EXA
        lda #3
        sta EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
.hurt:  sta OVA
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #7
        jmp ovcall
.ease:  lda TT                  ; warming up / cooling down
        beq .o
        sec
        sbc #5
        bcs .e
        lda #0
.e:     sta TT
        jmp store
.o:     rts
store:  ldx TK
        lda TKIND
        cmp #1
        beq .sc
        lda TT
        sta TH,x
        rts
.sc:    lda TT
        sta TC,x
        rts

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

TK:     .byte 0
TX:     .byte 0
TY:     .byte 0
TOWN:   .word 0
TIMM:   .byte 0
TKIND:  .byte 0
TN:     .word 0
TSZ:    .byte 0
TPROT:  .word 0
TT:     .byte 0
TC:     .fill 10
TH:     .fill 10
