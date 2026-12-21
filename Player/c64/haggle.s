; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: haggling (Engine/ShopModel.cs ShopHaggle.Offer; Player/iigs/haggle.s). Handed over by the
; 1581 when a shop's talk reaches it (extra3.s, op 31): HAGGLE var asking lowest tries accepted gaveup declined, then 5 C strings - pc is past the op.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
        ldx #0
.r:     jsr fetch
        sta hv,x
        inx
        cpx #13
        bne .r
        lda pc
        sta htxt
        lda pc+1
        sta htxt+1
        lda #0
        sta used
again:  ldx #0
        jsr hsay
        jsr typenum
        lda num                 ; at or above his price: his price
        cmp hask
        lda num+1
        sbc hask+1
        bcc .under
        lda hask
        ldx hask+1
        jmp accept
.under: lda num
        sta offer
        lda num+1
        sta offer+1
        ldx used                ; the last try?
        inx
        stx used
        lda offer               ; below his lowest: refused
        cmp hlow
        lda offer+1
        sbc hlow+1
        bcs .mid
        lda used
        cmp htries
        bcs giveup
        ldx #1
        jsr hsay
        jmp again
.mid:   lda hask                ; half way, rounded up, not below his lowest
        sec
        adc offer
        sta half
        lda hask+1
        adc offer+1
        lsr
        sta half+1
        ror half
        lda half
        cmp hlow
        lda half+1
        sbc hlow+1
        bcs .c
        lda hlow
        sta half
        lda hlow+1
        sta half+1
.c:     lda offer               ; within one of the offer: the offer
        clc
        adc #1
        tax
        lda offer+1
        adc #0
        cpx half
        sbc half+1
        bcc .counter
        lda offer
        ldx offer+1
        jmp accept
.counter:
        lda used
        cmp htries
        bcs giveup
        lda half
        sta hask
        lda half+1
        sta hask+1
        ldx #2
        jsr hsay
        jmp again
giveup: ldx #4
        jsr hput
        lda hgive
        ldx hgive+1
        jmp go
accept: sta hask
        stx hask+1
        ldx #3
        jsr hput
        lda hacc
        ldx hacc+1
go:     sta tmp
        stx tmp+1
        jsr goto
        clc
        rts
hput:    jsr hsay
        lda hv                  ; the price into the variable
        asl
        tay
        lda hask
        sta vars,y
        lda hask+1
        sta vars+1,y
        rts
; string X, {0} the price asked: put together in lines by saytext
hsay:   lda htxt
        sta src
        lda htxt+1
        sta src+1
        ldy #0
.f:     dex
        bmi .got
.g:     jsr next
        bne .g
        beq .f
.got:   ldx #0
.c:     jsr next
        beq .e
        cmp #'{'
        beq .n
        sta BUF,x
        inx
        bne .c
.n:     jsr next                ; "0}"
        jsr next
        stx blen
        lda src
        pha
        lda src+1
        pha
        lda hask
        sta num
        lda hask+1
        sta num+1
        lda #0
        sta llen
        jsr putnum
        pla
        sta src+1
        pla
        sta src
        ldx blen
        ldy #0
.d:     lda lbuf,y
        sta BUF,x
        inx
        iny
        cpy llen
        bne .d
        ldy #0
        jmp .c
.e:     stx slen
        lda #0
        sta slen+1
        sta tptr
        lda #>BUF
        sta tptr+1
        jmp saytext
next:   lda (src),y
        inc src
        bne .x
        inc src+1
.x:     cmp #0
        rts
hv:     .word 0
hask:   .word 0
hlow:   .word 0
htries: .byte 0
hacc:   .word 0
hgive:  .word 0
hdecl:  .word 0
htxt:   .word 0
offer:  .word 0
half:   .word 0
used:   .byte 0
