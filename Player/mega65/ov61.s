; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 61: the line between two squares (b1120 - the IIgs's linetest.s LineClear,
; sight.s StopsSight, senses.s StopsSound; Windows' U6Sight.cs SightLineClear, Nuvie's lineTest): the squares between (LCX0, LCY0)
; and (LCX1, LCY1) stepped as Bresenham's line, the two ends not counted. Carry set if one of them stops sight - a wall's mark (the
; cell's bit 15), ground that is neither walkable nor water, a closed door - or, LCSND set, stops sound (marked without bit 13,
; ground neither walkable, water nor letting sound over - flag 8 -, a closed door not marked bit 13). Farther than LCMAX: clear.
        jmp lineclear           ; +0

lineclear:
        ldx #3                  ; (MX, MY kept for the caller)
.k:     lda MX,x
        sta MXS,x
        dex
        bpl .k
        jsr .run
        php
        ldx #3
.r:     lda MXS,x
        sta MX,x
        dex
        bpl .r
        plp
        rts
.run:   lda LCX0
        sta LX
        lda LCY0
        sta LY
        lda LCX0
        cmp LCX1
        bne .go
        lda LCY0
        cmp LCY1
        bne .go
        jmp .ok
.go:    lda #1                  ; dx = |x1 - x0|, sx
        sta SX
        sec
        lda LCX1
        sbc LCX0
        bcs .px
        eor #$ff
        adc #1
        ldx #$ff
        stx SX
.px:    cmp LCMAX
        bcc .px2
        jmp .ok
.px2:   sta DX
        lda #0
        sta DX+1
        lda #1
        sta SY
        sec
        lda LCY1
        sbc LCY0
        bcs .py
        eor #$ff
        adc #1
        ldx #$ff
        stx SY
.py:    cmp LCMAX
        bcc .py2
        jmp .ok
.py2:   eor #$ff                ; dy = -|dy| (16 bits)
        clc
        adc #1
        sta DY
        lda #$ff
        sta DY+1
        lda DY
        bne .dy
        lda #0
        sta DY+1
.dy:    clc                     ; err = dx + dy
        lda DX
        adc DY
        sta ER
        lda DX+1
        adc DY+1
        sta ER+1
.l:     lda ER                  ; e2 = 2 err
        asl a
        sta E2
        lda ER+1
        rol a
        sta E2+1
        sec                     ; e2 >= dy: a step across
        lda E2
        sbc DY
        lda E2+1
        sbc DY+1
        bvc .v1
        eor #$80
.v1:    bmi .s1
        clc
        lda ER
        adc DY
        sta ER
        lda ER+1
        adc DY+1
        sta ER+1
        clc
        lda LX
        adc SX
        sta LX
.s1:    sec                     ; e2 <= dx: a step down
        lda DX
        sbc E2
        lda DX+1
        sbc E2+1
        bvc .v2
        eor #$80
.v2:    bmi .s2
        clc
        lda ER
        adc DX
        sta ER
        lda ER+1
        adc DX+1
        sta ER+1
        clc
        lda LY
        adc SY
        sta LY
.s2:    lda LX
        cmp LCX1
        bne .chk
        lda LY
        cmp LCY1
        beq .ok
.chk:   jsr stops
        bcs .no
        jmp .l
.ok:    clc
        rts
.no:    sec
        rts

; carry set if the square (LX, LY) stops sight (LCSND: sound)
stops:  lda LX
        sta MX
        lda #0
        sta MX+1
        sta MY+1
        lda LY
        sta MY
        lda MAPW+1              ; off the map: stops
        bne .xw
        lda LX
        cmp MAPW
        bcs .yes
.xw:    lda MAPH+1
        bne .yh
        lda LY
        cmp MAPH
        bcs .yes
.yh:    jsr cellat              ; X its low byte, A its high (bit 7: the mark, bit 5: sound passes)
        sta CH0
        and #$1f
        sta T4
        stx T3
        lda CH0
        and #$80
        beq .gr
        lda LCSND               ; marked: sight stops; sound only without bit 13
        beq .yes
        lda CH0
        and #$20
        beq .yes
.gr:    clc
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
        ldx LCSND
        beq .gs
        and #$0b                ; walkable, water, or sound passes over it
        bra .gt
.gs:    and #$03                ; walkable or water: sight goes on
.gt:    beq .yes
        jsr doorat              ; a closed door
        bcc .no
        lda LCSND
        beq .yes
        lda CH0
        and #$20
        beq .yes
.no:    clc
        rts
.yes:   sec
        rts

; carry set if a closed door (flags & 4+16+32+64 = 4) of this map stands at (LX, LY)
doorat: ldx #3
.sv:    lda Q32,x
        sta QSV,x
        dex
        bpl .sv
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta DC
        lda OBJN+1
        sta DC+1
.l:     lda DC
        ora DC+1
        beq .no
        ldz #6
        lda [Q32],z
        and #4+16+32+64
        cmp #4
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp LX
        bne .n
        ldz #2
        lda [Q32],z
        cmp LY
        bne .n
        jsr .back
        sec
        rts
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda DC
        bne .d2
        dec DC+1
.d2:    dec DC
        bra .l
.no:    jsr .back
        clc
        rts
.back:  ldx #3
.b:     lda QSV,x
        sta Q32,x
        dex
        bpl .b
        rts

LX:     .byte 0
LY:     .byte 0
SX:     .byte 0
SY:     .byte 0
DX:     .word 0
DY:     .word 0
ER:     .word 0
E2:     .word 0
CH0:    .byte 0
DC:     .word 0
QSV:    .fill 4
MXS:    .fill 4
