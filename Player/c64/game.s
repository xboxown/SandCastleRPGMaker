; A stand-in for the Ultima 5 player while it is written: proves the chain - the D81's hidden, scrambled sectors read and
; unscrambled by the 1581's own CPU and sent over our protocol. Build: python asm6502.py game.s -o game.prg
* = $1000
        sei
        ldx #0
.c:     lda #$20
        sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $06e8,x
        inx
        bne .c
        ldx #0
.m:     lda msg,x
        beq .loop
        sta $0400+12*40+1,x
        lda #1
        sta $d800+12*40+1,x
        inx
        bne .m
.loop:  inc $d020               ; the border shimmers: the game is running
        jmp .loop
msg:    .scr "the 1581 is married - the game loads"
        .byte 0
