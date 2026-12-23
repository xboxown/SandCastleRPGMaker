; Sandcastle RPG Maker - MEGA65 Ultima 6 player: op 48 EXT's sub-commands (the IIgs's ext.s; Engine/AppleIIgsTalk.cs ExtOp) and the
; game's history (hist.s). b915: the dispatcher, 52 HIST - the rest ported build by build (one not ported yet ends the code).
HIST_MAX = 256
HISTW  = $cc                    ; an entry ([HISTW],z: bank 5 - m65data.s HIST32)

t_ext:  ldz #1
        lda [TALKW],z
        cmp #52
        bne .x40
        jmp xthist
.x40:   cmp #40                 ; LOG (overlay 2)
        bne .x45
        lda #2
        jsr ovload
        jmp OV+0
.x45:   cmp #45                 ; SCENE (overlay 2)
        bne .x51
        lda #2
        jsr ovload
        jmp OV+3
.x51:   cmp #18                 ; objects (overlay 3): 18-22
        bcc .x51b
        cmp #23
        bcs .x51b
        sec
        sbc #18
        sta T3                  ; x 3
        asl a
        clc
        adc T3
        sta .jp+1
        lda #3
        jsr ovload
.jp:    jmp OV
.x51b:  cmp #51
        bne .x
        lda #0
        jsr ovload
        jmp OV+42
.x:     jmp endtalk

; EXT 52 HIST kind a b (7 bytes): something happened (an event's page starting: Event executed 16, Event page executed 17)
xthist: ldz #2
        lda [TALKW],z
        sta HSK
        ldz #3
        jsr tword
        sta HSA
        stx HSA+1
        ldz #5
        jsr tword
        sta HSB
        stx HSB+1
        jsr histrec
        lda #7
        jsr tpcadd
        jmp runtalk

; the history: kind HSK, a HSA, b HSB once more (a new entry - full: the oldest's place - with how many and the game minute)
; entries of 12 bytes: kind (2), a, b, how many, the minute (4)
histrec:
        lda #<HIST32            ; (bank 5: m65data.s)
        sta HISTW
        lda #>HIST32
        sta HISTW+1
        lda #(HIST32 >> 16)
        sta HISTW+2
        lda #0
        sta HISTW+3
        ldx #0
.f:     cpx HISTN
        beq .new
        ldz #0
        lda [HISTW],z
        cmp HSK
        bne .n
        ldz #2
        lda [HISTW],z
        cmp HSA
        bne .n
        inz
        lda [HISTW],z
        cmp HSA+1
        bne .n
        inz
        lda [HISTW],z
        cmp HSB
        bne .n
        inz
        lda [HISTW],z
        cmp HSB+1
        bne .n
        jmp .have
.n:     clc
        lda HISTW
        adc #12
        sta HISTW
        bcc .n1
        inc HISTW+1             ; (HIST32's 3 KB never crosses a bank)
.n1:    inx
        jmp .f
.new:   cpx #HIST_MAX-1         ; full: the first place again
        bcc .add
        ldx #0
        stx HISTN
        lda #<HIST32            ; (bank 5: m65data.s)
        sta HISTW
        lda #>HIST32
        sta HISTW+1
        lda #(HIST32 >> 16)
        sta HISTW+2
        lda #0
        sta HISTW+3
.add:   ldz #0
        lda HSK
        sta [HISTW],z
        inz
        lda #0
        sta [HISTW],z
        inz
        lda HSA
        sta [HISTW],z
        inz
        lda HSA+1
        sta [HISTW],z
        inz
        lda HSB
        sta [HISTW],z
        inz
        lda HSB+1
        sta [HISTW],z
        inz
        lda #0
        sta [HISTW],z
        inz
        sta [HISTW],z
        inc HISTN
.have:  ldz #6                  ; once more (at most 65535)
        lda [HISTW],z
        clc
        adc #1
        sta [HISTW],z
        inz
        lda [HISTW],z
        adc #0
        bcs .c
        sta [HISTW],z
.c:     jsr gamenow             ; the game minute (day x 1440 + hour x 60 + minute)
        ldz #8
        lda GNOW
        sta [HISTW],z
        inz
        lda GNOW+1
        sta [HISTW],z
        inz
        lda GNOW+2
        sta [HISTW],z
        inz
        lda GNOW+3
        sta [HISTW],z
        rts

HSK:    .byte 0
HSA:    .word 0
HSB:    .word 0
HISTN:  .byte 0
GNOW:   .fill 4
GT0:    .fill 3
GT1:    .fill 3

; GNOW = the game's minute: day x 1440 + hour x 60 + minute
gamenow:
        lda #0
        sta GNOW+2
        sta GNOW+3
        lda DAY
        sta GNOW
        lda DAY+1
        sta GNOW+1
        ldx #0                  ; x 1440 = x 1024 + x 256 + x 128 + x 32
        lda #0
        sta GT0
        sta GT0+1
        sta GT0+2
        ldy #0
.m:     lda GNOW                ; (shifting a copy: 5, 7, 8, 10)
        sta GT1
        lda GNOW+1
        sta GT1+1
        lda #0
        sta GT1+2
        lda SHIFTS,y
        tax
.sh:    asl GT1
        rol GT1+1
        rol GT1+2
        dex
        bne .sh
        clc
        lda GT0
        adc GT1
        sta GT0
        lda GT0+1
        adc GT1+1
        sta GT0+1
        lda GT0+2
        adc GT1+2
        sta GT0+2
        iny
        cpy #4
        bne .m
        lda HOUR                ; + hour x 60
        sta EXA
        lda #0
        sta EXA+1
        lda #60
        sta EXB
        lda #0
        sta EXB+1
        jsr smul
        clc
        lda GT0
        adc EXA
        sta GT0
        lda GT0+1
        adc EXA+1
        sta GT0+1
        bcc .h
        inc GT0+2
.h:     clc
        lda GT0
        adc MINUTE
        sta GNOW
        lda GT0+1
        adc #0
        sta GNOW+1
        lda GT0+2
        adc #0
        sta GNOW+2
        rts
SHIFTS: .byte 5, 7, 8, 10
