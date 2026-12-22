; Magic, sixth part ($DB; U6GameWindow.Spells.cs ApplySpotEffect): 1 dispel field - the things of the field kind chosen (its name: the record's
; value; 255 none - only Create Field's, of which the C64 has none) within reach of the spot gone; 2 wizard eye - the view moved with the walking
; keys till another key; 3 mark this square; 4 recall - back to it (this map).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0
MX      = $6ff1
MY      = $6ff2
MARK    = $02f9                 ; x, y, map, $A5 when set (page 2, after RIDECHK)

* = $6d00
        ldy #27
        jsr rb
        cmp #2
        bcc dispel
        bne .m
        jmp eye
.m:     cmp #3
        bne .r
        jmp mark
.r:     jmp recall
; 1: dispel
dispel: ldy #30
        jsr rb
        sta want
        cmp #255
        beq .none
        ldy #26
        jsr rb
        sta reach
        lda #0
        sta gone
        lda MY
        sec
        sbc reach
        sta ny
.row:   lda MX
        sec
        sbc reach
        sta nx
.col:   jsr sqat
        bcs .nx
        tay
        sta tile
        lda DATA+165
        sta src
        lda DATA+166
        sta src+1
        lda (src),y
        cmp want
        bne .nx
        lda tile
        jsr altof
        jsr setsq
        inc gone
.nx:    lda nx
        sec
        sbc MX
        cmp reach
        beq .rn
        inc nx
        bne .col
.rn:    lda ny
        sec
        sbc MY
        cmp reach
        beq .done
        inc ny
        bne .row
.done:  lda gone
        beq .none
        jsr redraw
        ldx #0
        jsr mmsg
        jmp mnext
.none:  ldx #1
        jsr mmsg
        jmp mnext
; 2: the eye - the view where the walking keys take it; another key: back
eye:    lda px
        sta sx
        lda py
        sta sy
        ldx #2
        jsr mmsg
.k:     jsr GETIN
        beq .k
        ldx #0
        ldy #255
        cmp #$91
        beq .mv
        ldy #1
        cmp #$11
        beq .mv
        ldy #0
        ldx #255
        cmp #$9d
        beq .mv
        ldx #1
        cmp #$1d
        beq .mv
        lda sx
        sta px
        lda sy
        sta py
        jsr redraw
        jmp mnext
.mv:    txa
        clc
        adc px
        cmp mapw
        bcs .k
        sta px
        tya
        clc
        adc py
        cmp maph
        bcs .k
        sta py
        jsr drawview
        jsr drawpeople
        jmp .k
; 3: mark; 4: recall
mark:   lda px
        sta MARK
        lda py
        sta MARK+1
        lda curmap
        sta MARK+2
        lda #$a5
        sta MARK+3
        ldx #3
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
.no:    ldx #4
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
mhi:    .byte >m1, >m2, >m3, >m4, >m5
mlo:    .byte <m1, <m2, <m3, <m4, <m5
m1:     .scr "field dispelled."
        .byte 0
m2:     .scr "no effect."
        .byte 0
m3:     .scr "thine eye flies."
        .byte 0
m4:     .scr "place marked."
        .byte 0
m5:     .scr "nothing marked."
        .byte 0
want:   .byte 0
reach:  .byte 0
gone:   .byte 0
tile:   .byte 0
sx:     .byte 0
sy:     .byte 0
