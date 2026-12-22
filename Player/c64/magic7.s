; Magic, seventh part ($DA): 1 mark this square, 2 recall - back to it (this map), as Windows (U6GameWindow.Spells.cs Mark / Recall).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0
MARK    = $02f9                 ; x, y, map, $A5 when set (page 2, after RIDECHK)

* = $6d00
        ldy #27
        jsr rb
        cmp #2
        beq recall
mark:   lda px
        sta MARK
        lda py
        sta MARK+1
        lda curmap
        sta MARK+2
        lda #$a5
        sta MARK+3
        ldx #0
        jsr mmsg
        jmp mnext
recall: lda MARK+3
        cmp #$a5
        bne .no
        lda MARK+2
        cmp curmap
        bne .no
        lda MARK
        sta px
        lda MARK+1
        sta py
        jsr placeparty
        jsr redraw
        jmp mnext
.no:    ldx #1
        jsr mmsg
        jmp mnext
rb:     tya
        clc
        adc MR
        tay
        lda PAGE,y
        rts
mmsg:   ldy mhi,x
        lda mlo,x
        jmp say
mhi:    .byte >m1, >m2
mlo:    .byte <m1, <m2
m1:     .scr "place marked."
        .byte 0
m2:     .scr "nothing marked."
        .byte 0
