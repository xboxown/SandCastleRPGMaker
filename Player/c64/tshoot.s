; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: a shooting trap fires (Object Editor > Trap > Shooting; U6GameWindow.Projectiles.cs
; FireTrap): its missile flies from the trap's square the way it shoots, square by square (each flashed), till a wall (not water) or its range -
; the first one there is hit: the Avatar (the damage, the trap's ailment) or anyone else. Handed over by the 1581 ($DC; extra3.s, EXT 71):
; pvl = x, y, dx, dy, range, least, most, ailment.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
        lda pvl
        sta nx
        lda pvl+1
        sta ny
        lda pvl+4
        sta left
.fly:   lda nx
        clc
        adc pvl+2
        sta nx
        lda ny
        clc
        adc pvl+3
        sta ny
        jsr sqat
        bcs .end                ; off the map
        lda sflag
        and #64                 ; a missile-stopping square
        bne .end
        lda sflag
        and #1+16
        cmp #1                  ; blocked, not water
        beq .end
        jsr flash
        lda nx                  ; the Avatar?
        cmp px
        bne .who
        lda ny
        cmp py
        bne .who
        jsr roll
        pha                     ; (say uses tmp)
        lda pvl+7
        ora ails
        sta ails
        lda #<mhurt
        ldy #>mhurt
        jsr say
        pla
        sta tmp
        jsr hurtavatar
        jmp .end
.who:   lda nx
        ldy ny
        jsr someone
        bcc .on
        cpx #255
        beq .on
        stx foe
        jsr roll
        sta tmp
        ldx foe
        jsr hurtfoe
        jmp .end
.on:    dec left
        bne .fly
.end:   jsr redraw
        clc
        rts
roll:   lda pvl+6               ; least + 0 .. (most - least)
        sec
        sbc pvl+5
        clc
        adc #1
        jsr randomupto
        clc
        adc pvl+5
        rts
left:   .byte 0
