; Magic, fifth part ($DE): 1 resurrect - the party's dead live again (all their hit points; the Commodore 64 keeps no bodies), 2 reveal -
; the Avatar seen again (the target's square his), 3 clone - a double of the one at the target, beside it (till the map is left). (4 summon: magic8.s.)
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0
MX      = $6ff1
MY      = $6ff2

* = $6d00
        ldy #27
        jsr rb
        cmp #2
        beq reveal
        bcc .res
        jmp clone
.res:
; 1: every dead one of the party back, beside the Avatar
        ldy #0
.m:     cpy nparty
        beq .d
        lda pthp,y
        bne .n
        lda ptmax,y
        sta pthp,y
        sty k
        ldx npeople
        cpx #MAXPEOPLE
        bcs .say
        txa
        sta ptslot,y
        lda ptlook,y
        sta pelook,x
        lda #4
        sta peflag,x
        lda #0
        sta petalklo,x
        sta petalkhi,x
        tya
        sta pehp,x
        lda ptstr,y
        sta pestr,x
        lda ptwpn,y
        sta pewpn,x
        lda ptarm,y
        sta pearm,x
        lda ptname,y
        sta pename,x
        inc npeople
.say:   lda ptname,y
        jsr sayname
        ldx #0
        jsr mmsg
        ldy k
.n:     iny
        bne .m
.d:     jsr placeparty
        jmp mnext
; 2: on the Avatar - invisible no more
reveal: lda MX
        cmp px
        bne no
        lda MY
        cmp py
        bne no
        lda #0
        sta tinvis
        ldx #1
        jsr mmsg
        jmp mnext
no:     ldx #2
        jsr mmsg
        jmp mnext
; 3: a double of the one there (not of the party), on the first free square round it
clone:  lda MX
        ldy MY
        jsr someone
        bcc .no
        cpx #255
        beq .no
        lda peflag,x
        and #4
        bne .no
        stx k
        lda npeople
        cmp #MAXPEOPLE
        bcs .no
        ldy #7
.w:     sty w
        lda MX
        clc
        adc wx8,y
        sta nx
        lda MY
        clc
        adc wy8,y
        sta ny
        jsr sqat
        bcs .wn
        lda sflag
        and #1
        bne .wn
        lda nx
        ldy ny
        jsr someone
        bcc .got
.wn:    ldy w
        dey
        bpl .w
.no:    jmp no
.got:   lda k                   ; each of its tables ($C640 on, 32 a table): the new one's from the old one's
        clc
        adc #<pex
        sta src
        lda #>pex
        sta src+1
        lda npeople
        sec
        sbc k
        sta w
        ldx #11
.t:     ldy #0
        lda (src),y
        ldy w
        sta (src),y
        lda src
        clc
        adc #32
        sta src
        bcc .tn
        inc src+1
.tn:    dex
        bne .t
        ldx npeople
        lda nx
        sta pex,x
        lda ny
        sta pey,x
        lda #0
        sta petalklo,x
        sta petalkhi,x
        inc npeople
        jsr drawpeople
        ldx #3
        jsr mmsg
        jmp mnext

rb:     tya
        clc
        adc MR
        tay
        lda PAGE,y
        rts
mmsg:   ldy mhi,x
        lda mlo,x
        jmp say
mhi:    .byte >m1, >m2, >m3, >m4
mlo:    .byte <m1, <m2, <m3, <m4
m1:     .scr "lives again!"
        .byte 0
m2:     .scr "seen again."
        .byte 0
m3:     .scr "no effect."
        .byte 0
m4:     .scr "a double!"
        .byte 0
wx8:    .byte 255, 1, 255, 1, 0, 255, 1, 0
wy8:    .byte 255, 255, 1, 1, 255, 0, 0, 1
k:      .byte 0
w:      .byte 0
