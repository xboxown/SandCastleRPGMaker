; Magic, second part ($F2): the effects on someone - the one at the target, or everyone within its reach (U6GameWindow.Spells.cs SpellArrives).
; 1 heal, 2 damage, 3 sleep, 4 fear, 5 charm, 6 protection, 7 invisible, 8 awaken, 9 poison, 10 cure poison.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0
MX      = $6ff1
MY      = $6ff2

* = $6d00
        ldy #26
        jsr rb
        sta reach
        bne .area
        lda MX
        ldy MY
        jsr someone
        bcc .end
        jsr touch
.end:   jmp mnext
.area:  ldy #25
        jsr rb
        lsr
        sta whom
        cmp #1
        beq .peo                ; foes only: not the Avatar
        lda px
        ldy py
        jsr within
        bcs .peo
        ldx #255
        jsr touch
.peo:   lda #0
        sta mw
.p:     ldx mw
        cpx npeople
        bcs .end
        lda pex,x
        cmp #255
        beq .n
        ldy pey,x
        jsr within
        bcs .n
        ldx mw
        lda peflag,x
        and #4                  ; the party: friends
        beq .foe
        lda whom
        cmp #1
        beq .n
        bne .t
.foe:   lda whom
        cmp #2
        beq .n
.t:     jsr touch
.n:     inc mw
        jmp .p

; square A, Y within the reach of the target? carry clear: yes
within: sec
        sbc MX
        jsr abs
        cmp reach
        beq .y
        bcs .no
.y:     tya
        sec
        sbc MY
        jsr abs
        cmp reach
        beq .yes
.no:    rts
.yes:   clc
        rts
abs:    bpl .p
        eor #255
        clc
        adc #1
.p:     rts

; the effect on person X (255: the Avatar)
touch:  stx zmt
        jsr roll
        sta amount
        ldy #27
        jsr rb
        ldx zmt
        cpx #255
        bne someoneelse
        cmp #1
        beq .heal
        cmp #2
        beq .hurt
        cmp #6
        beq .prot
        cmp #7
        beq .inv
        cmp #10
        bne .x9
        lda ails
        and #255-1
        sta ails
.x9:    rts
.heal:  lda amount
        sta xv
        lda #0
        sta xv+1
        sta xop2
        jmp hpchange
.hurt:  lda amount
        sta tmp
        jmp hurtavatar
.prot:  jsr long
        sta tprot
        lda #90
        sta hitlim
        rts
.inv:   jsr long
        sta tinvis
        rts
long:   lda #45                 ; 60 - 80 seconds
        jsr randomupto
        clc
        adc #135
        rts

someoneelse:
        tay
        lda peflag,x
        and #4
        beq .foe
        cpy #1                  ; one of the party: healed, hurt
        beq .heal
        rts
.heal:  ldy pehp,x
        lda pthp,y
        clc
        adc amount
        bcs .most
        cmp ptmax,y
        bcc .set
.most:  lda ptmax,y
.set:   sta pthp,y
        rts
.foe:   cpy #1
        bne .f2
        lda pehp,x
        clc
        adc amount
        bcs .x
        sta pehp,x
.x:     rts
.f2:    cpy #8
        bne .f3
        lda peflag,x            ; awake
        and #255-8
        sta peflag,x
        rts
.f3:    cpy #6
        beq .x
        cpy #7
        beq .x
        cpy #10
        beq .x
        stx foe
        cpy #2
        bne .f4
        lda peflag,x            ; a harmful spell is an attack
        ora #2
        sta peflag,x
        lda amount
        sta tmp
        jsr hurtfoe
        ldx foe                 ; killed out of a fight: gone for good (their bit: main.s gonepeople)
        lda pex,x
        cmp #255
        bne .x
        lda incombat
        bne .x
        lda curmap
        asl
        asl
        sta tmp
        txa
        lsr
        lsr
        lsr
        clc
        adc tmp
        tay
        txa
        and #7
        tax
        lda bitsof,x
        ora defeated,y
        sta defeated,y
        rts
.f4:    lda flagof-3,y
        sta amount
        cpy #4
        beq .side
        cpy #5
        bne .put
.side:  lda peflag,x            ; afraid, charmed: no foe any more (64: it was one)
        and #2
        beq .put
        lda peflag,x
        and #255-2
        ora #64
        sta peflag,x
.put:   lda peflag,x
        ora amount
        sta peflag,x
        rts
flagof: .byte 8, 16, 32, 0, 0, 0, 128

; least + 0 .. (most - least)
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
reach:  .byte 0
whom:   .byte 0
mw:     .byte 0
zmt:     .byte 0
mlo:    .byte 0
amount: .byte 0
