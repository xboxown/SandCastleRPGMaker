; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: vehicles (Object Editor > Vehicle; U6GameWindow.Ride.cs). U and its way: aboard a horse, a
; boat, a carpet - with its deed, if it needs one; U and Return: off it, beside it, where there is room; it stays where it was left. Handed over by
; the 1581 (extra4.s usekey: nothing else to use there; useitem.s: riding).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
        lda ride
        beq .board
        jmp leave
.board: jsr sqat                ; what stands at nx, ny
        bcs .no
        sta tile
        tay
        lda DATA+165
        sta dst
        lda DATA+166
        sta dst+1
        lda (dst),y
        cmp #255
        beq .no
        sta name
        jsr iteminfo
        lda ikind
        cmp #13
        bcc .no
        cmp #17
        bcc .veh
.no:    ldx #0
.say:   jsr words
        jsr aturn
        jmp main
.veh:   ldx DATA+176            ; its deed (the locks' table)
        beq .free
        lda DATA+174
        sta src
        lda DATA+175
        sta src+1
.l:     ldy #0
        lda (src),y
        cmp tile
        beq .rec
        lda src
        clc
        adc #3
        sta src
        bcc .l2
        inc src+1
.l2:    dex
        bne .l
        beq .free
.rec:   iny
        lda (src),y
        cmp #255
        beq .free
        jsr havecount
        bne .free
        ldx #1
        bne .say
.free:  lda name                ; aboard: its square bare, the party out of sight, the hero its look
        jsr iteminfo
        lda ipow                ; (bit 7: four looks, N E S W - into ridek)
        and #127
        sta ridel
        lda ikind
        sec
        sbc #12
        sta ridek
        lda ipow
        and #128
        ora ridek
        sta ridek
        lda name
        clc
        adc #1
        sta ride
        lda tile
        jsr altof
        jsr setsq
        lda nx
        sta px
        lda ny
        sta py
        jsr placeparty
        jsr rideset
        lda name
        jsr sayname
        jsr redraw
        jsr aturn
        jmp main

leave:  lda px                  ; the tile that is it on the ground it is over
        sta nx
        lda py
        sta ny
        jsr sqat
        sta tile
        lda DATA+165
        sta dst
        lda DATA+166
        sta dst+1
        ldx #0
.f:     lda flags,x
        and #32
        beq .n
        txa
        jsr altof
        cmp tile
        bne .n
        txa
        tay
        lda (dst),y
        clc
        adc #1
        cmp ride
        beq .got
.n:     inx
        bne .f
.not:   ldx #2                  ; not here
        jsr words
        jmp main
.got:   stx name
        ldy #7                  ; the first of the 8 squares round it one can stand on
.d:     sty tile
        lda px
        clc
        adc wx8,y
        sta nx
        lda py
        clc
        adc wy8,y
        sta ny
        jsr sqat
        bcs .dn
        lda sflag
        and #1
        bne .dn
        lda nx
        ldy ny
        jsr someone
        bcc .off
.dn:    ldy tile
        dey
        bpl .d
        bmi .not
.off:   lda nx
        pha
        lda ny
        pha
        lda px
        sta nx
        lda py
        sta ny
        lda name
        jsr setsq
        pla
        sta py
        pla
        sta px
        lda #0
        sta ride
        jsr placeparty
        jsr rideset
        jsr redraw
        jsr aturn
        jmp main
words:  ldy #0
.f:     dex
        bmi .s
.g:     lda txt,y
        iny
        cmp #0
        bne .g
        beq .f
.s:     tya
        clc
        adc #<txt
        ldy #>txt
        bcc .t
        iny
.t:     jmp say
txt:    .scr "nothing to use."
        .byte 0
        .scr "not without deed"
        .byte 0
        .scr "not here!"
        .byte 0
wx8:    .byte 255, 1, 255, 1, 0, 255, 1, 0
wy8:    .byte 255, 255, 1, 1, 255, 0, 0, 1
tile:   .byte 0
name:   .byte 0
