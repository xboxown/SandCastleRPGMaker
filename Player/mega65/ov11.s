; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 11 - the screen's effects (the IIgs's ext.s, fx.s): EXT 9 SHAKE,
; 10 FADE, 11 FLASH. b940. Fade: the view dissolves into the colour (or back) in 16 steps, a dithered sixteenth each; faded
; out it stays covered (DSHOLD: the core's drawview covers it again). Flash: covered, then back over the ticks (here before the
; event goes on - the IIgs went on at once). Shake: the whole picture moved each way (the VIC-IV's TEXTXPOS, $D04C).
        jmp xtshake
        jmp xtfade
        jmp xtflash

; a colour (an IIgs colour, 0-15) as the MEGA65's
colof:  and #15
        tax
        lda COLMAP,x
        rts

; EXT 9 SHAKE pixels ticks wait sound (8 bytes): so many pixels each way for so many ticks (the sound with the sounds' port)
xtshake:
        ldz #2
        lda [TALKW],z
        sta SHAMP
        ldz #3
        jsr tword
        sta SHLEFT
        stx SHLEFT+1
        lda $d04c
        sta SHX0
.l:     lda SHLEFT
        ora SHLEFT+1
        beq .done
        jsr tick
        lda SHLEFT              ; this way, that way
        and #2
        beq .m
        clc
        lda SHX0
        adc SHAMP
        bra .s
.m:     sec
        lda SHX0
        sbc SHAMP
.s:     sta $d04c
        lda SHLEFT
        bne .d
        dec SHLEFT+1
.d:     dec SHLEFT
        bra .l
.done:  lda SHX0
        sta $d04c
        lda #8
        jsr tpcadd
        jmp runtalk

; EXT 10 FADE out colour ticks (6 bytes): out (1) - the view dissolves into the colour over the ticks and stays covered;
; in (0) - a covered view dissolves back
xtfade: ldz #3
        lda [TALKW],z
        jsr colof
        sta FCOL
        ldz #4
        jsr tword
        jsr steps
        ldz #2
        lda [TALKW],z
        beq .in
        jsr fadeout
        lda #1
        sta DSHOLD
        lda FCOL
        sta DSCOL
        bra .done
.in:    lda DSHOLD
        beq .done
        jsr fadein
.done:  lda #6
        jsr tpcadd
        jmp runtalk

; EXT 11 FLASH colour ticks (5 bytes): the view all the colour at once, then back to itself over the ticks
xtflash:
        lda DSHOLD              ; (a covered view: no flash)
        bne .done
        ldz #2
        lda [TALKW],z
        jsr colof
        sta FCOL
        sta DSCOL
        ldz #3
        jsr tword
        jsr steps
        lda FCOL
        jsr viewfill
        lda #1
        sta DSHOLD
        jsr fadein
.done:  lda #5
        jsr tpcadd
        jmp runtalk

; FPER = the ticks a step (A, X: the ticks; a sixteenth each, at least 1)
steps:  stx T4
        lsr T4
        ror a
        lsr T4
        ror a
        lsr T4
        ror a
        lsr T4
        ror a
        bne .p
        lda #1
.p:     sta FPER
        rts
; FPER ticks
waitper:
        ldx FPER
.w:     phx
        jsr tick
        plx
        dex
        bne .w
        rts

; the view dissolves into FCOL: step k covers the pixels whose 4 x 4 dither number is k (16 steps)
fadeout:
        lda #0
        sta FK
.k:     lda FK
        jsr cover
        jsr waitper
        inc FK
        lda FK
        cmp #16
        bne .k
        rts
; a covered view dissolves back: drawn again, then covered where the dither number is below the step (16 down to 0)
fadein: lda #0
        sta DSHOLD
        lda #15
        sta FK
.k:     jsr drawview
        lda #0
        sta FJ
.j:     lda FJ
        cmp FK
        beq .w
        jsr cover
        inc FJ
        bra .j
.w:     jsr waitper
        dec FK
        bpl .k
        jmp drawview
; the view's pixels whose dither number (DITH[(y & 3) x 4 + (x & 3)]) is A covered with FCOL
cover:  sta FD
        lda FCOL
        sta PIX
        lda VYL
        sta YY
        lda VRL                 ; rows: VR x 16
        asl a
        asl a
        asl a
        asl a
        sta FROWS
.r:     lda #0                  ; this row's first x with the number: (y & 3) x 4 + (x & 3) = FD
        sta FXO
.f:     lda YY
        and #3
        asl a
        asl a
        ora FXO
        tax
        lda DITH,x
        cmp FD
        beq .got
        inc FXO
        lda FXO
        cmp #4
        bne .f
        bra .nr                 ; (none in this row)
.got:   clc
        lda VXL
        adc FXO
        sta XX
        lda #0
        sta XX+1
        lda VCL                 ; every 4th pixel of the row: VC x 4 of them
        asl a
        asl a
        sta FN
.p:     jsr plot
        clc
        lda XX
        adc #4
        sta XX
        bcc .pc
        inc XX+1
.pc:    dec FN
        bne .p
.nr:    inc YY
        dec FROWS
        bne .r
        rts
DITH:   .byte 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5

SHAMP:  .byte 0
SHLEFT: .word 0
SHX0:   .byte 0
FCOL:   .byte 0
FPER:   .byte 0
FK:     .byte 0
FJ:     .byte 0
FD:     .byte 0
FROWS:  .byte 0
FXO:    .byte 0
FN:     .byte 0
