; Sandcastle RPG Maker - MEGA65 Ultima 6 player: op 48 EXT's sub-commands (the IIgs's ext.s; Engine/AppleIIgsTalk.cs ExtOp) and the
; game's history (hist.s). b915: the dispatcher, 52 HIST - the rest ported build by build (one not ported yet ends the code).
HIST_MAX = 256
HISTW  = $cc                    ; an entry ((HISTW),y)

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
        lda #<HIST
        sta HISTW
        lda #>HIST
        sta HISTW+1
        ldx #0
.f:     cpx HISTN
        beq .new
        ldy #0
        lda (HISTW),y
        cmp HSK
        bne .n
        ldy #2
        lda (HISTW),y
        cmp HSA
        bne .n
        iny
        lda (HISTW),y
        cmp HSA+1
        bne .n
        iny
        lda (HISTW),y
        cmp HSB
        bne .n
        iny
        lda (HISTW),y
        cmp HSB+1
        bne .n
        jmp .have
.n:     clc
        lda HISTW
        adc #12
        sta HISTW
        bcc .n1
        inc HISTW+1
.n1:    inx
        jmp .f
.new:   cpx #HIST_MAX-1         ; full: the first place again
        bcc .add
        ldx #0
        stx HISTN
        lda #<HIST
        sta HISTW
        lda #>HIST
        sta HISTW+1
.add:   ldy #0
        lda HSK
        sta (HISTW),y
        iny
        lda #0
        sta (HISTW),y
        iny
        lda HSA
        sta (HISTW),y
        iny
        lda HSA+1
        sta (HISTW),y
        iny
        lda HSB
        sta (HISTW),y
        iny
        lda HSB+1
        sta (HISTW),y
        iny
        lda #0
        sta (HISTW),y
        iny
        sta (HISTW),y
        inc HISTN
.have:  ldy #6                  ; once more (at most 65535)
        lda (HISTW),y
        clc
        adc #1
        sta (HISTW),y
        iny
        lda (HISTW),y
        adc #0
        bcs .c
        sta (HISTW),y
.c:     ldy #8                  ; the game minute (the clock - ported with the schedules)
        lda GMIN
        sta (HISTW),y
        iny
        lda GMIN+1
        sta (HISTW),y
        iny
        lda GMIN+2
        sta (HISTW),y
        iny
        lda GMIN+3
        sta (HISTW),y
        rts

HSK:    .byte 0
HSA:    .word 0
HSB:    .word 0
HISTN:  .byte 0
GMIN:   .fill 4
HIST:   .fill 12*HIST_MAX
