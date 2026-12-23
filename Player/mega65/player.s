; Sandcastle RPG Maker - the MEGA65 Ultima 6 player (b909: the first stage - the loader hands over to it; it shows the game's
; title from the table the disk builder fills in). Loaded and decrypted at $3000 by loader.s.
* = $3000
start:  jmp main
; $3003: filled in by the disk builder - the game's name (screen text, 0-ended, at most 40)
title:  .fill 41
main:   lda #0
        sta $d020
        sta $d021
        lda #147
        jsr $ffd2
        ldx #0
.p:     lda title,x
        beq .t
        jsr $ffd2
        inx
        cpx #40
        bne .p
.t:     lda #13
        jsr $ffd2
        ldx #0
.q:     lda note,x
        beq .w
        jsr $ffd2
        inx
        bne .q
.w:     jmp .w
note:   .byte 13
        .text "ULTIMA 6 FOR THE MEGA65 - THE PLAYER IS BEING BUILT"
        .byte 0
