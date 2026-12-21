; Magic, the part between ($F4): the words why a spell can't be cast (WHY 1-5), or its target by the cursor (WHY 255), then its effects' part.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0                 ; the record's place in the page
MX      = $6ff1                 ; the target's square
MY      = $6ff2

WHY     = $6ff3

* = $6d00
        ldx WHY
        bmi paid
        jsr zmsg
        jmp main
paid:
        lda px
        sta MX
        lda py
        sta MY
        ldy #25
        jsr rb
        lsr
        bcc .go
        ldx #6                  ; "on whom?"
        jsr zmsg
.cur:   jsr drawview
        jsr drawpeople
        lda MX
        sta nx
        lda MY
        sta ny
        jsr flash               ; (extra4.s: the square lit)
.k:     jsr GETIN
        beq .k
        cmp #13
        beq .go
        cmp #3
        beq .none
        ldx #0
        ldy #0
        cmp #$91
        bne .k1
        dey
.k1:    cmp #$11
        bne .k2
        iny
.k2:    cmp #$9d
        bne .k3
        dex
.k3:    cmp #$1d
        bne .k4
        inx
.k4:    txa
        clc
        adc MX
        tax
        sec
        sbc camx                ; still in the view?
        clc
        adc #HALF
        cmp #VIEW
        bcs .k
        tya
        clc
        adc MY
        tay
        sec
        sbc camy
        clc
        adc #HALF
        cmp #VIEW
        bcs .k
        stx MX
        sty MY
        jmp .cur
.none:  jmp mdone
.go:    ldy #35
        jsr rb
        beq .none
        jmp x3key               ; the part that does it, over this one

rb:     tya
        clc
        adc MR
        tay
        lda PAGE,y
        rts
; words X: its lines, to a 255
zmsg:   ldy #0
.f:     dex
        beq .p
.g:     lda words,y
        iny
        cmp #255
        bne .g
        beq .f
.p:     sty mm
        tya
        clc
        adc #<words
        ldy #>words
        bcc .s
        iny
.s:     jsr say
        ldy mm
.e:     lda words,y
        iny
        cmp #0
        bne .e
        lda words,y
        bpl .p
        rts
mm:     .byte 0
words:  .scr "no spellbook"
        .byte 0
        .scr "is readied."
        .byte 0, 255
        .scr "not in thy book!"
        .byte 0, 255
        .scr "level too low."
        .byte 0, 255
        .scr "no magic points."
        .byte 0, 255
        .scr "no reagents."
        .byte 0, 255
        .scr "on whom?"
        .byte 0, 255
