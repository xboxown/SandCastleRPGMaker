; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: U and Return - a thing carried is used. Each in turn, Y uses it: food is eaten (the
; food level 0 - 31), a thing with its own By Use Item event runs it. Handed over by the 1581 (extra4.s usekey).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
        lda ride                ; aboard: off it (ride.s)
        beq .foot
        lda #$fd
        jmp x3key
.foot:
        ldx #0
        jsr words
        lda #0
        sta it
.i:     ldx it
        cpx ncarry
        bcc .one
        ldx #1
        jsr words
.out:   jmp main
.one:   lda carry,x
        jsr sayname
        ldx #2
        jsr words
.k:     jsr GETIN
        beq .k
        cmp #'N'
        beq .n
        cmp #' '
        beq .n
        cmp #'Y'
        bne .out
        ldx it
        lda carry,x
        jsr iteminfo
        lda ikind
        cmp #8
        beq .eat
        cmp #10
        beq .event
        ldx #3                  ; nothing happens
        jsr words
        jmp .out
.n:     inc it
        jmp .i
.event: lda ipow                ; (its event among the parts)
        tax                     ; it comes over this part: back to the main loop from there
        lda #>(main-1)
        pha
        lda #<(main-1)
        pha
        txa
        jmp x3key
.eat:   ldy #18                 ; the food level, at most 31; full: no
        jsr avatarstat
        cmp #25
        bcs .full
        adc ipow
        cmp #32
        bcc .s
        lda #31
.s:     sta (src),y
        ldx it
        jsr dropat
        ldx #4
        bne .t
.full:  ldx #5
.t:     jsr words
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
txt:    .scr "from thy pack:"
        .byte 0
        .scr "nothing more."
        .byte 0
        .scr "use it? y/n"
        .byte 0
        .scr "no effect!"
        .byte 0
        .scr "eaten."
        .byte 0
        .scr "not hungry."
        .byte 0
it:     .byte 0
