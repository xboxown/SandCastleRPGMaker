; Magic, sixth part ($DB; U6GameWindow.Spells.cs ApplySpotEffect): 1 dispel field - the things of the field kind chosen (its name: the record's
; value; 255 none - only Create Field's, of which the C64 has none) within reach of the spot gone; 2 wizard eye - the view moved with the walking
; keys till another key; 5 create field (magic5.s has mark and recall).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0
MX      = $6ff1
MY      = $6ff2

* = $6d00
        ldy #27
        jsr rb
        sta what
        cmp #5
        beq dispel              ; (5: create field - the same squares)
        cmp #2
        bcc dispel
        jmp eye
; 1: dispel
dispel: ldy #30
        jsr rb
        sta want
        cmp #255
        bne .some
        jmp .none
.some:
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
        sta tile
        lda DATA+165
        sta src
        lda DATA+166
        sta src+1
        lda what
        cmp #5
        beq .make
        ldy tile
        lda (src),y
        cmp want
        bne .nx
        lda tile
        jsr altof
        jsr setsq
        inc gone
        jmp .nx
.make:  lda sflag               ; a free square, nothing on it: the field's tile on this ground (the packer made them as Push's)
        and #1+32
        bne .nx
        ldx #0
.f:     lda flags,x
        and #32
        beq .fn
        txa
        jsr altof               ; (src: its table now - the names' again below)
        cmp tile
        bne .fn
        lda DATA+165
        sta src
        lda DATA+166
        sta src+1
        txa
        tay
        lda (src),y
        cmp want
        bne .fn
        txa
        jsr setsq
        inc gone
        jmp .nx
.fn:    inx
        bne .f
.nx:    lda nx
        sec
        sbc MX
        cmp reach
        beq .rn
        inc nx
        jmp .col
.rn:    lda ny
        sec
        sbc MY
        cmp reach
        beq .done
        inc ny
        jmp .row
.done:  lda gone
        beq .none
        jsr redraw
        ldx #0
        lda what
        cmp #5
        bne .d1
        ldx #3
.d1:    jsr mmsg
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
rb:     tya
        clc
        adc MR
        tay
        lda PAGE,y
        rts
mmsg:   ldy mhi,x
        lda mlo,x
        jmp say
mhi:    .byte >m1, >m2, >m3, >m6
mlo:    .byte <m1, <m2, <m3, <m6
m1:     .scr "field dispelled."
        .byte 0
m2:     .scr "no effect."
        .byte 0
m3:     .scr "thine eye flies."
        .byte 0
m6:     .scr "a field appears."
        .byte 0
want:   .byte 0
what:   .byte 0
reach:  .byte 0
gone:   .byte 0
tile:   .byte 0
sx:     .byte 0
sy:     .byte 0
