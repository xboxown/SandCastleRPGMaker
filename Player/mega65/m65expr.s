; Sandcastle RPG Maker - MEGA65 Ultima 6 player: formulas (the IIgs's expr.s; ScriptExpression.CompileIIgs makes their stack code).
; Whole numbers -32768..32767 on a stack: 1 n push, 2 v a variable, 3 + 4 - 5 * 6 / 7 % (never below 0, as Windows), 8 negate,
; 9 = 10 != 11 < 12 > 13 <= 14 >=, 15 and 16 or 17 not, 18 random(a, b) 19 chance(n) 20 min 21 max 22 abs 23 clamp(x, a, b),
; 24 the Avatar's stat (u8 its word), 25 the hour, 26 has a thing named (u16), 27 the minute; 0 the end. (b916: numbers - the
; texts, arrays, grids and the game's own (29-36) come with the text variables.)
EXW    = $c8                    ; the formula ([EXW],z, z 0 - moved on as it is read)

; the formula at TALKW + Z: EXV = its value; Z (from TALKW) past its end; carry clear: something not ported yet (the code ends)
evalexpr:
        stz T0                  ; EXW = TALKW + Z
        clc
        lda TALKW
        adc T0
        sta EXW
        lda TALKW+1
        adc #0
        sta EXW+1
        lda TALKW+2
        adc #0
        sta EXW+2
        lda TALKW+3
        adc #0
        sta EXW+3
        lda #0
        sta EXSP
        sta PTAG
evalexpr_op:
        jsr exbyte
        cmp #0
        bne .o1
        jsr pop                 ; the end: the value, its kind (PTAG)
        lda EXA
        sta EXV
        lda EXA+1
        sta EXV+1
        lda QTAG
        sta PTAG
        sec                     ; Z = EXW - TALKW
        lda EXW
        sbc TALKW
        taz
        sec
        rts
.o1:    cmp #1
        bne .o2
        jsr exword              ; push n
        jsr push
        jmp evalexpr_op
.o2:    cmp #2
        bne .o3
        jsr exword              ; a variable (its value and kind)
        lda EXA
        sta T3
        lda EXA+1
        sta T4
        jsr getvar
        jsr push
        jmp evalexpr_op
.o2x:   jmp evalexpr_op
.o3:    cmp #24
        bcs .gm
        cmp #3
        lbcc .bad
        pha
        cmp #8                  ; one value: negate, not, abs, chance
        beq .one
        cmp #17
        beq .one
        cmp #22
        beq .one
        cmp #19
        beq .one
        cmp #23                 ; clamp: three
        beq .three
        jsr pop2                ; two: EXA (first), EXB
        pla
        ldx ATAG                ; a text (or a list): overlay 4 (texts)
        bne .tb
        ldx BTAG
        bne .tb
        jmp binop
.tb:    ldx #0
        jsr txcall
        jmp evalexpr_op
.one:   jsr pop
        pla
        ldx QTAG
        bne .tu
        jmp unop
.tu:    ldx #3
        jsr txcall
        jmp evalexpr_op
.three: jsr pop                 ; b
        lda EXA
        sta EXC
        lda EXA+1
        sta EXC+1
        jsr pop2                ; x, a
        pla
        jmp clampop
.gm:    cmp #35                 ; the game's, a game condition (overlay 4)
        bne .g36
        ldx #36
        jmp .gx
.g36:   cmp #36
        bne .gv28
        ldx #39
        jmp .gx
.gv28:  cmp #28                 ; a vehicle travelling (overlay 4)
        bne .g29a
        ldx #42
        jmp .gx
.g29a:  cmp #29                 ; a text, an array, a grid, array[i], grid[x, y], a function (overlay 4)
        bcc .g24
        cmp #35
        bcs .g24
        sec
        sbc #29
        sta T3                  ; entry: 6, then 21 24 27 30 33
        beq .g29
        asl a
        clc
        adc T3
        clc
        adc #18
        tax
        bra .gx
.g29:   ldx #6
.gx:    jsr txcall
        jmp evalexpr_op
.g24:   cmp #24                 ; the Avatar's stat (u8 its word)
        bne .g25
        jsr exbyte
        asl a
        tax
        lda AVREC+16,x
        sta EXA
        lda AVREC+17,x
        sta EXA+1
        jsr push
        jmp evalexpr_op
.g25:   cmp #25                 ; the hour
        bne .g26
        lda HOUR
        sta EXA
        lda #0
        sta EXA+1
        jsr push
        jmp evalexpr_op
.g26:   cmp #27                 ; the minute
        bne .g28
        lda MINUTE
        sta EXA
        lda #0
        sta EXA+1
        jsr push
        jmp evalexpr_op
.g28:   cmp #28                 ; a vehicle (template u16) travelling by itself (vehicles.s ExVBusy)
        bne .g2x
        jsr exword
        lda #0
        ldx VAUTO
        cpx #$ff
        beq .vb
        ldx VAUTOT
        cpx EXA
        bne .vb
        ldx VAUTOT+1
        cpx EXA+1
        bne .vb
        lda #1
.vb:    sta EXA
        lda #0
        sta EXA+1
        jsr push
        jmp evalexpr_op
.g2x:   cmp #26                 ; has a thing named
        bne .bad
        jsr exword
        lda EXA
        sta EVNAME
        lda EXA+1
        sta EVNAME+1
        jsr hasitem
        lda #0
        rol a
        sta EXA
        lda #0
        sta EXA+1
        jsr push
        jmp evalexpr_op
.bad:   clc                     ; not ported yet
        rts

; overlay 4's (texts') entry X with A: through ovcall (the caller's overlay back after)
txcall: sta OVA
        txa
        clc
        adc #<OV
        sta OVTGT
        lda #>OV
        adc #0
        sta OVTGT+1
        lda #4
        jmp ovcall

; the formula's next byte / word (EXA)
exbyte: ldz #0
        lda [EXW],z
        inc EXW
        bne .x
        inc EXW+1
        bne .x
        inc EXW+2
.x:     rts
exword: jsr exbyte
        sta EXA
        jsr exbyte
        sta EXA+1
        rts

; the stack (32 values, 16-bit, each with its kind: 0 a number, 1 a text - its slot, 2 an array, 3 a grid - expr.s)
push:   ldx EXSP
        cpx #64
        bcs .o
        lda EXA
        sta EXSTK,x
        lda EXA+1
        sta EXSTK+1,x
        lda PTAG
        sta EXTAGS,x
        inx
        inx
        stx EXSP
.o:     lda #0                  ; (the next push: a number unless said)
        sta PTAG
        rts
pop:    ldx EXSP
        beq .z
        dex
        dex
        stx EXSP
        lda EXSTK,x
        sta EXA
        lda EXSTK+1,x
        sta EXA+1
        lda EXTAGS,x
        sta QTAG
        rts
.z:     lda #0
        sta EXA
        sta EXA+1
        sta QTAG
        rts
pop2:   jsr pop                 ; EXB (BTAG) the last, EXA (ATAG) the one before
        lda EXA
        sta EXB
        lda EXA+1
        sta EXB+1
        lda QTAG
        sta BTAG
        jsr pop
        lda QTAG
        sta ATAG
        rts

binop:  cmp #3
        bne .s
        clc
        lda EXA
        adc EXB
        sta EXA
        lda EXA+1
        adc EXB+1
        sta EXA+1
        jmp pushop
.s:     cmp #4
        bne .m
        sec
        lda EXA
        sbc EXB
        sta EXA
        lda EXA+1
        sbc EXB+1
        sta EXA+1
        jmp pushop
.m:     cmp #5
        bne .d
        jsr smul
        jmp pushop
.d:     cmp #6
        bne .md
        jsr sdiv
        lda EXQ
        sta EXA
        lda EXQ+1
        sta EXA+1
        jmp pushop
.md:    cmp #7
        bne .c
        jsr sdiv
        lda EXR+1               ; never below 0: + |b|
        bpl .mp
        lda EXB+1
        bpl .bp
        sec
        lda #0
        sbc EXB
        sta EXB
        lda #0
        sbc EXB+1
        sta EXB+1
.bp:    clc
        lda EXR
        adc EXB
        sta EXR
        lda EXR+1
        adc EXB+1
        sta EXR+1
.mp:    lda EXR
        sta EXA
        lda EXR+1
        sta EXA+1
        jmp pushop
.c:     cmp #15
        bcs .logic
        cmp #9
        lbcc .bad
        sta T1
        jsr scmp                ; T2: 1 equal, 2 less, 0 more
        lda T1
        ldx T2
        cmp #9
        bne .ne
        cpx #1
        beq .t
        bne .f
.ne:    cmp #10
        bne .lt
        cpx #1
        bne .t
        beq .f
.lt:    cmp #11
        bne .gt
        cpx #2
        beq .t
        bne .f
.gt:    cmp #12
        bne .le
        cpx #0
        beq .t
        bne .f
.le:    cmp #13
        bne .ge
        cpx #0
        bne .t
        beq .f
.ge:    cpx #2
        bne .t
.f:     lda #0
        beq .tf
.t:     lda #1
.tf:    sta EXA
        lda #0
        sta EXA+1
        jmp pushop
.logic: cmp #15
        bne .or
        jsr truthab
        and T3
        jmp .tf
.or:    cmp #16
        bne .r
        jsr truthab
        ora T3
        jmp .tf
.r:     cmp #18
        bne .mn
        jsr randab
        jmp pushop
.mn:    cmp #20
        bne .mx
        jsr scmp
        lda T2
        cmp #0
        bne .ka                 ; a <= b: a
        jmp .kb
.mx:    cmp #21
        bne .bad
        jsr scmp
        lda T2
        cmp #0
        beq .ka                 ; a > b: a
.kb:    lda EXB
        sta EXA
        lda EXB+1
        sta EXA+1
.ka:    jmp pushop
.bad:   jmp pushop
pushop: jsr push
        jmp evalexpr_op
; T2 = how EXA stands to EXB (signed): 1 equal, 2 less, 0 more
scmp:   lda EXA
        cmp EXB
        bne .ne
        lda EXA+1
        cmp EXB+1
        bne .ne
        lda #1
        sta T2
        rts
.ne:    sec
        lda EXA
        sbc EXB
        lda EXA+1
        sbc EXB+1
        bvc .nv
        eor #$80
.nv:    bmi .l
        lda #0
        sta T2
        rts
.l:     lda #2
        sta T2
        rts
; A = EXA's truth, T3 = EXB's (each 0 / 1)
truthab:
        lda EXB
        ora EXB+1
        beq .b0
        lda #1
.b0:    sta T3
        lda EXA
        ora EXA+1
        beq .a0
        lda #1
.a0:    rts

unop:   cmp #8                  ; negate
        bne .n
        sec
        lda #0
        sbc EXA
        sta EXA
        lda #0
        sbc EXA+1
        sta EXA+1
        jmp pushop
.n:     cmp #17                 ; not
        bne .ab
        lda EXA
        ora EXA+1
        beq .one
        lda #0
        beq .s
.one:   lda #1
.s:     sta EXA
        lda #0
        sta EXA+1
        jmp pushop
.ab:    cmp #22                 ; abs
        bne .ch
        lda EXA+1
        bpl .p
        sec
        lda #0
        sbc EXA
        sta EXA
        lda #0
        sbc EXA+1
        sta EXA+1
.p:     jmp pushop
.ch:    lda EXA                 ; chance(n): n in 100
        sta EXB
        lda EXA+1
        sta EXB+1
        lda #1
        sta EXA
        lda #0
        sta EXA+1
        lda #100
        sta EXC
        lda #0
        sta EXC+1
        jsr rand1               ; 1..100 in EXA
        lda EXB+1               ; <= n: 1
        bmi .no
        bne .yes
        lda EXA
        cmp EXB
        beq .yes
        bcc .yes
.no:    lda #0
        beq .st
.yes:   lda #1
.st:    sta EXA
        lda #0
        sta EXA+1
        jmp pushop

; clamp(x, a, b): EXA x, EXB a, EXC b
clampop:
        jsr scmp                ; x < a: a
        lda T2
        cmp #2
        bne .hi
        lda EXB
        sta EXA
        lda EXB+1
        sta EXA+1
        jmp pushop
.hi:    lda EXC
        sta EXB
        lda EXC+1
        sta EXB+1
        jsr scmp                ; x > b: b
        lda T2
        cmp #0
        bne .ok
        lda EXC
        sta EXA
        lda EXC+1
        sta EXA+1
.ok:    jmp pushop

; random(a, b): a..b (EXA, EXB)
randab: lda EXB
        sta EXC
        lda EXB+1
        sta EXC+1
; EXA = a random number EXA..EXC
rand1:  sec                     ; the span: c - a + 1
        lda EXC
        sbc EXA
        sta T3
        lda EXC+1
        sbc EXA+1
        sta T4
        inc T3
        bne .s
        inc T4
.s:     lda T4
        bmi .z                  ; (c below a: a)
        ora T3
        beq .z
        jsr rnd16               ; RND mod span
        lda RND
        sta EXQ
        lda RND+1
        and #$7f
        sta EXQ+1
.m:     lda EXQ+1               ; (repeated subtraction: span at least 1)
        cmp T4
        bcc .done
        bne .sub
        lda EXQ
        cmp T3
        bcc .done
.sub:   sec
        lda EXQ
        sbc T3
        sta EXQ
        lda EXQ+1
        sbc T4
        sta EXQ+1
        jmp .m
.done:  clc
        lda EXA
        adc EXQ
        sta EXA
        lda EXA+1
        adc EXQ+1
        sta EXA+1
.z:     rts
; RND: a 16-bit Galois LFSR, stirred by the raster line
rnd16:  ldx #8
.l:     lsr RND+1
        ror RND
        bcc .n
        lda RND+1
        eor #$b4
        sta RND+1
.n:     dex
        bne .l
        lda $d012
        eor RND
        sta RND
        bne .x
        inc RND
.x:     rts

; EXA = EXA x EXB (signed, 16 bits kept)
smul:   lda #0
        sta EXQ
        sta EXQ+1
        ldx #16
.l:     lsr EXB+1
        ror EXB
        bcc .n
        clc
        lda EXQ
        adc EXA
        sta EXQ
        lda EXQ+1
        adc EXA+1
        sta EXQ+1
.n:     asl EXA
        rol EXA+1
        dex
        bne .l
        lda EXQ
        sta EXA
        lda EXQ+1
        sta EXA+1
        rts
; EXQ = EXA / EXB, EXR = the rest (signed, towards 0 as C#); by 0: 0, 0
sdiv:   lda EXB
        ora EXB+1
        bne .go
        lda #0
        sta EXQ
        sta EXQ+1
        sta EXR
        sta EXR+1
        rts
.go:    lda EXA+1               ; the signs: the quotient's, the rest's (the dividend's)
        eor EXB+1
        sta EXSG
        lda EXA+1
        sta EXSR
        lda EXA+1
        bpl .a
        sec
        lda #0
        sbc EXA
        sta EXA
        lda #0
        sbc EXA+1
        sta EXA+1
.a:     lda EXB
        sta EXD
        lda EXB+1
        sta EXD+1
        bpl .b
        sec
        lda #0
        sbc EXD
        sta EXD
        lda #0
        sbc EXD+1
        sta EXD+1
.b:     lda #0
        sta EXR
        sta EXR+1
        ldx #16
.l:     asl EXA
        rol EXA+1
        rol EXR
        rol EXR+1
        sec
        lda EXR
        sbc EXD
        tay
        lda EXR+1
        sbc EXD+1
        bcc .n
        sta EXR+1
        sty EXR
        inc EXA
.n:     dex
        bne .l
        lda EXA
        sta EXQ
        lda EXA+1
        sta EXQ+1
        lda EXSG
        bpl .qp
        sec
        lda #0
        sbc EXQ
        sta EXQ
        lda #0
        sbc EXQ+1
        sta EXQ+1
.qp:    lda EXSR
        bpl .rp
        sec
        lda #0
        sbc EXR
        sta EXR
        lda #0
        sbc EXR+1
        sta EXR+1
.rp:    rts

EXSP:   .byte 0
EXSTK:  .fill 64
EXTAGS: .fill 64
PTAG:   .byte 0
QTAG:   .byte 0
ATAG:   .byte 0
BTAG:   .byte 0
EXA:    .word 0
EXB:    .word 0
EXC:    .word 0
EXD:    .word 0
EXQ:    .word 0
EXR:    .word 0
EXV:    .word 0
EXSG:   .byte 0
EXSR:   .byte 0
RND:    .word $ace1
HOUR:   .byte 0
MINUTE: .byte 0
