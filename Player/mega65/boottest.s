; MEGA65 boot test (b907): a BASIC65 line 10 SYS 8207, then machine code - border red, a line printed through the KERNAL.
* = $2001
        .word bnext, 10
        .byte $9E
        .text "8207"
        .byte 0
bnext:  .word 0
        .byte 0, 0
code:   lda #2
        sta $d020
        ldx #0
.p:     lda msg,x
        beq .done
        jsr $ffd2
        inx
        bne .p
.done:  lda #5
        sta $d021
.w:     jmp .w
msg:    .byte 147
        .text "SANDCASTLE MEGA65 BOOT OK"
        .byte 13, 0
