; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: a second 1581 (marry.s) - which disk of the game is in drive 9 (its header's ID:
; "D" and its number, 2 or more): d9disk. Handed over by the 1581 at the start (extra.s xinit, $CC).
        .include "mainsyms.s"
        .include "extrasyms.s"

* = $6d00
        lda #9
        jsr xsel
        lda #0
        sta BITMAP+$14
        jsr xhead
        sei
        lda #$35
        sta $01
        lda BITMAP+$14
        ldx BITMAP+$15
        ldy #$36
        sty $01
        cli
        cmp #$44
        bne .n
        txa
        sec
        sbc #$30
        cmp #2
        bcc .n
        sta d9disk
.n:     lda #8
        jmp xsel
