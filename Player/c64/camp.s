; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: H, Hole up and camp (the Rest verb), as the Windows engine (U6GameWindow.U6Levels.cs
; U6Rest, Sleep): not in a fight nor with foes near; how many hours, who guards; mealtime - each eats one food from the pack; the hours go by;
; those who ate and slept heal half of what they lack and up to as much again, once every 12 hours. Handed over by the 1581.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
        ldx #0
        jsr words
        lda incombat
        beq .nf
        ldx #1
.no:    jsr words
.out:   jmp main
.nf:    ldx #0                  ; a hostile one within 5 squares: no
.f:     cpx npeople
        bcs .ask
        lda pex,x
        cmp #255
        beq .n
        lda peflag,x
        and #2
        beq .n
        lda pex,x
        sec
        sbc px
        clc
        adc #5
        cmp #11
        bcs .n
        lda pey,x
        sec
        sbc py
        clc
        adc #5
        cmp #11
        bcs .n
        ldx #2
        bne .no
.n:     inx
        bne .f
.ask:   ldx #3                  ; how many hours?
        jsr words
        ldx #10
        jsr figure
        beq .out
        sta hrs
        lda #255
        sta guard
        lda nparty
        beq .meal
        ldx #4                  ; who guards? (0 no one, 1 the Avatar, 2 ...)
        jsr words
        ldx nparty
        inx
        inx
        jsr figure
        sec
        sbc #2
        sta guard               ; 254 no one, 255 the Avatar, 0 ... the party's
        jmp .m2
.meal:  lda #254
        sta guard
.m2:    ldx #5
        jsr words
        lda #255                ; the Avatar, then the party
        sta pm
.e:     lda #0
        sta ate+1
        ldx pm
        inx
        sta ate,x
        beq .alive
        dex
        lda pthp,x
        beq .en
.alive: ldx pm
        jsr hisname
        jsr food
        bcs .none
        lda #1
        ldx pm
        inx
        sta ate,x
        ldx #6
        bne .es
.none:  ldx #7
.es:    jsr words
.en:    inc pm
        lda pm
        cmp nparty
        bne .e
        lda hrs                 ; the hours go by, the people about their day
        sta rmax
.h:     lda mpt
        pha
        lda #1
        sta mpt
        lda #60
        sta cnt
.min:   jsr clocktick
        dec cnt
        bne .min
        pla
        sta mpt
        jsr d2tick              ; the hour's food, hunger, poison and lasting spells, as every hour on Windows
        jsr hungry
        lda restw
        beq .r
        dec restw
.r:     lda rmax
        pha
        jsr movepeople
        jsr movepeople
        pla
        sta rmax
        dec rmax
        bne .h
        lda restw
        bne .up
        lda #12
        sta restw
        lda guard
        cmp #255
        beq .pt
        lda ate
        beq .pt
        lda DATA+45             ; the Avatar
        sta src
        lda DATA+46
        sta src+1
        ldy #2
        lda (src),y
        ldy #0
        sec
        sbc (src),y
        jsr mend
        beq .pt
        pha
        jsr avatarstat
        sta tmp
        pla
        clc
        adc tmp
        sta (src),y
.pt:    ldx #0
.p:     cpx nparty
        beq .up
        lda pthp,x
        beq .pn
        cpx guard
        beq .pn
        lda ate+1,x
        beq .pn
        stx pm
        lda ptmax,x
        sec
        sbc pthp,x
        jsr mend
        ldx pm
        clc
        adc pthp,x
        sta pthp,x
.pn:    inx
        bne .p
.up:    ldx #8
        jsr words
        jsr drawview
        jsr drawpeople
        lda #$fe                ; the leveling system's When rested events, if any
        jsr findkey
        bcc .d
        lda #>(main-1)
        pha
        lda #<(main-1)
        pha
        lda #$fe
        jmp x3key
.d:     jmp main
; how much of A lacking heals: half and up to half more (Y 0 kept; Z: none)
mend:   cmp #2
        bcc .one
        lsr
        sta cnt
        jsr randomupto
        clc
        adc cnt
        ldy #0
        cmp #0
        rts
.one:   ldy #0
        cmp #0
        rts
; one food out of the pack: carry clear
food:   ldx #0
.l:     cpx ncarry
        bcs .no
        stx cnt
        lda carry,x
        jsr iteminfo
        ldx cnt
        lda ikind
        cmp #8
        beq .got
        inx
        bne .l
.no:    sec
        rts
.got:   jsr dropat
        clc
        rts
hisname:
        inx
        bne .p
        lda #<DATA+18           ; the Avatar's (16 letters)
        ldy #>(DATA+18)
        sta src
        sty src+1
        ldy #15
.c:     lda (src),y
        sta lbuf,y
        dey
        bpl .c
        lda #0
        sta lbuf+16
        lda #<lbuf
        ldy #>lbuf
        jmp say
.p:     lda ptname-1,x
        jmp sayname
; a figure below X: A
figure: stx cnt
.k:     jsr GETIN
        beq .k
        sec
        sbc #$30
        bcc .k
        cmp cnt
        bcs .k
        cmp #0
        rts
; words X
words:  ldy #0
.f:     dex
        bmi .s
.g:     lda txt,y
        iny
        cmp #0
        bne .g
        beq .f
.s:     tya
        clc
        adc #<txt
        ldy #>txt
        bcc .t
        iny
.t:     jmp say
txt:    .scr "hole up & camp"
        .byte 0
        .scr "not now!"
        .byte 0
        .scr "foes are near!"
        .byte 0
        .scr "hours (0-9)?"
        .byte 0
        .scr "who guards?"
        .byte 0
        .scr "mealtime."
        .byte 0
        .scr "has food."
        .byte 0
        .scr "has no food."
        .byte 0
        .scr "party rested."
        .byte 0
hrs:    .byte 0
guard:  .byte 0
cnt:    .byte 0
ate:    .fill 6
