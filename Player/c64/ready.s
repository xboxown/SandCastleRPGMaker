; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: R, Ready. Handed over by the 1581 when the key is pressed (extra3.s x3key).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
; R: each weapon and armour carried in turn - Y readies it (or puts it away), N or Space the next, another key: done
readykey:
        lda #<mready
        ldy #>mready
        jsr say
        lda #0
        sta thing
        sta gotany
.i:     lda thing
        cmp ncarry
        bcc .i2
        jmp .end
.i2:    tax
        lda carry,x
        jsr iteminfo
        lda ikind               ; weapons, armour, lights, a spellbook
        beq .i4
        cmp #4
        beq .i4
        cmp #6
        bcc .i3
.i4:    jmp .next
.i3:    inc gotany
        ldx thing
        lda carry,x
        jsr sayname
        ldx thing
        lda rdy,x
        beq .ask
        lda #<munready
        ldy #>munready
        jmp .q
.ask:   lda #<maskready
        ldy #>maskready
.q:     jsr say
.k:     jsr GETIN
        beq .k
        cmp #'N'
        beq .next
        cmp #' '
        beq .next
        cmp #'Y'
        bne .done
        ldx thing
        lda rdy,x
        eor #1
        sta rdy,x
        beq .off
        lda ikind               ; a weapon readied: the one in hand before is put away
        cmp #1
        bne .on
        lda #0
        sta rj
.w:     lda rj
        cmp ncarry
        beq .on
        cmp thing
        beq .wn
        tax
        lda rdy,x
        beq .wn
        lda carry,x
        jsr iteminfo
        lda ikind
        cmp #1
        bne .wn
        ldx rj
        lda #0
        sta rdy,x
.wn:    inc rj
        jmp .w
.on:    lda #<mreadied
        ldy #>mreadied
        jsr say
        jmp .next
.off:   lda #<mputaway
        ldy #>mputaway
        jsr say
.next:  inc thing
        jmp .i
.end:   lda gotany
        bne .done
        lda #<mnoready
        ldy #>mnoready
        jsr say
.done:  jmp main

mready:    .scr "ready-"
           .byte 0
maskready: .scr "ready it? y/n"
           .byte 0
munready:  .scr "put away? y/n"
           .byte 0
mreadied:  .scr "readied."
           .byte 0
mputaway:  .scr "put away."
           .byte 0
mnoready:  .scr "none to ready."
           .byte 0
