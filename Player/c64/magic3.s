; Magic, third part ($F3): the effects on a thing, a spot, the world. 1 light, 2 time stop, 3 unlock, 4 lock, 5 teleport, 6 create item,
; 7 locate, 8 tremor, 9 peer, 10 a Common Event (its place among the parts), 11 magic points back.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0
MX      = $6ff1
MY      = $6ff2

* = $6d00
        lda MX
        sta nx
        lda MY
        sta ny
        ldy #27
        jsr rb
        tax
        dex
        lda hi,x
        pha
        lda lo,x
        pha
        rts
lo:     .byte <(light-1), <(stop-1), <(unlock-1), <(lock-1), <(tele-1), <(item-1), <(locate-1), <(tremor-1), <(peer-1), <(common-1), <(mana-1)
hi:     .byte >(light-1), >(stop-1), >(unlock-1), >(lock-1), >(tele-1), >(item-1), >(locate-1), >(tremor-1), >(peer-1), >(common-1), >(mana-1)

light:  jsr roll
        cmp tlight
        bcc end
        sta tlight
end:    jmp mnext
stop:   ldy #30                 ; (its seconds as turns, from the packer)
        jsr rb
        sta tstop
        ldx #3
        jsr zmsg
        jmp mnext
unlock: jsr sqat
        bcs end
        lda sflag
        and #8
        beq nope
        jsr flip
        ldx #0
        jsr zmsg
        jmp mnext
nope:   ldx #1
        jsr zmsg
        jmp mnext
lock:   jsr sqat
        bcs end
        sta mk
        lda sflag               ; shut, not locked
        and #2+128
        beq nope
        lda sflag
        and #4+8
        bne nope
        ldx #0                  ; the tile that is it, locked
.f:     lda flags,x
        and #8
        beq .n
        txa
        jsr altof
        cmp mk
        beq .got
.n:     inx
        bne .f
        beq nope
.got:   txa
        jsr setsq
        ldx #2
        jsr zmsg
        jmp mnext
tele:   jsr sqat
        bcs nope
        lda sflag
        and #1
        bne nope
        lda nx
        ldy ny
        jsr someone
        bcs nope
        lda nx
        sta px
        lda ny
        sta py
        jsr placeparty
        jmp mnext
item:   jsr roll
        sta mk
.i:     ldx ncarry
        cpx #32
        bcs .d
        ldy #30
        jsr rb
        ldx ncarry
        sta carry,x
        lda #0
        sta rdy,x
        inc ncarry
        dec mk
        bne .i
        ldy #30
        jsr rb
        jsr sayname
.d:     jmp mnext
locate: lda #0
        sta llen
        lda px
        jsr digits
        ldx llen
        lda #44
        sta lbuf,x
        inc llen
        lda py
        jsr digits
        ldx llen
        lda #0
        sta lbuf,x
        lda #<lbuf
        ldy #>lbuf
        jsr say
        jmp mnext
digits: sta num
        lda #0
        sta num+1
        jmp putnum
tremor: ldx #60
.t:     txa
        and #6
        ora #$10
        sta $d016
.w:     lda $d012
        cmp #250
        bne .w
.w2:    lda $d012
        cmp #250
        beq .w2
        dex
        bne .t
        lda #$18
        sta $d016
        jmp mnext
peer:   lda #<look
        sta pc
        lda #>look
        sta pc+1
        jsr view
        jmp mnext
look:   .byte 1, 1, 64, 0
common: ldy #30
        jsr rb
        jmp x3key
mana:   jsr roll
        sta mk
        ldy #14
        jsr avatarstat
        clc
        adc mk
        sta (src),y
        bcc .d
        iny
        lda (src),y
        adc #0
        sta (src),y
.d:     jmp mnext

roll:   ldy #28
        jsr rb
        sta mlo
        ldy #29
        jsr rb
        sec
        sbc mlo
        clc
        adc #1
        bne .r
        lda #255
.r:     jsr randomupto
        clc
        adc mlo
        rts
rb:     tya
        clc
        adc MR
        tay
        lda PAGE,y
        rts
zmsg:    ldy mhi2,x
        lda mlo2,x
        jmp say
mhi2:   .byte >ms, >mn, >ml, >zmt
mlo2:   .byte <ms, <mn, <ml, <zmt
mk:     .byte 0
mlo:    .byte 0
ms:     .scr "unlocked!"
        .byte 0
mn:     .scr "not possible."
        .byte 0
ml:     .scr "locked."
        .byte 0
zmt:     .scr "time stands."
        .byte 0
