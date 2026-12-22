; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: another disk asked for (main.s xdput) - the words (Ultima 6 settings > Disk Swap
; screen), a key, the disk's header read and its ID checked ("D" and its number); asked again till it is the one. Handed over by the 1581 ($D9),
; from the disk in the drive (every disk of the game has it): main.s keeps the room.
        .include "mainsyms.s"
        .include "extrasyms.s"

* = $6d00
.ask:   lda #2                  ; (the border red while it waits)
        sta $d020
        lda DATA+143            ; the words for disk xdwant: past the lines of the ones before
        sta xp
        lda DATA+144
        sta xp+1
        ldx xdwant
.skip:  dex
        beq .say
.sk1:   ldy #0                  ; a line (or the end of a disk's: an empty one)
        lda (xp),y
        pha
.sk2:   lda (xp),y
        iny
        cmp #0
        bne .sk2
        jsr xpadd
        pla
        bne .sk1
        jmp .skip
.say:   ldy #0
        lda (xp),y
        beq .key
        lda xp
        ldy xp+1
        jsr say
        ldy #0
.sl:    lda (xp),y
        iny
        cmp #0
        bne .sl
        jsr xpadd
        jmp .say
.key:   jsr GETIN
        beq .key
        lda #0
        sta $d020
        sta BITMAP+$14          ; (a disk that couldn't be read leaves nothing to match)
        jsr xhead
        sei
        lda #$35                ; (the RAM under the kernal)
        sta $01
        lda BITMAP+$14          ; the header's ID (bytes $16, $17: sent from its third byte)
        ldx BITMAP+$15
        ldy #$36
        sty $01
        cli
        cmp #$44                ; "D"
        bne .again
        txa
        sec
        sbc #$30
        cmp xdwant
        beq .in
.again: jmp .ask
.in:    sta xdcur
        jsr xclean
.ok:    rts
