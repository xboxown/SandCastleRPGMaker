; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: C, Cast - who casts (Ultima 5's "Player:"): with a party, 1 the Avatar,
; 2 and on its members (Return: the Avatar); then the cast itself (magic1.s, $F1), with that one's level and magic points (b886).
; Handed over by the 1581 ($D8, and the C key): grinding the disk once more, the user's choice.
        .include "mainsyms.s"
        .include "extrasyms.s"
CASTER  = $c4ef                 ; 255 the Avatar, else the party member (magic1.s)

* = $6d00
        lda #255
        sta CASTER
        lda nparty
        beq .go
        clc
        adc #$31
        sta mdig
        lda #<mwho
        ldy #>mwho
        jsr say
.k:     jsr GETIN
        beq .k
        cmp #13
        beq .go
        sec
        sbc #$31                ; "1": 0
        bcc .k
        beq .go
        cmp nparty
        beq .m
        bcs .k
.m:     tax
        dex
        stx CASTER
        lda ptname,x
        jsr sayname
.go:    lda #$f1
        jmp x3key
mwho:   .scr "who casts? 1-"
mdig:   .byte 0, 0
