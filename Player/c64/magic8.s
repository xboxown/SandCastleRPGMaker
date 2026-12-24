; Magic, eighth part ($DD): 1 summon (Ultima 5, as the Apple II game: only in a fight) - the creature (its record of 8 bytes at the spell
; page's end: look, hits, strength, dexterity, weapon, armour, name, level - the effect's value its place) on a free square beside the
; Avatar, one of the party till the fight is over (main.s backout: nparty back to sumbase). b1048.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"
PAGE    = $6f00
MR      = $6ff0
MX      = $6ff1
MY      = $6ff2

* = $6d00
; 4: the creature appears beside the Avatar, fighting with the party till the fight is over
summon: lda incombat            ; only in a fight
        beq .no
        lda nparty
        cmp #MAXPARTY
        bcs .no
        lda npeople
        cmp #MAXPEOPLE
        bcs .no
        ldy #30                 ; its record's place in the page
        jsr rb
        sta k
        ldy #7                  ; a free square round the Avatar
.w:     sty w
        lda px
        clc
        adc wx8,y
        sta nx
        lda py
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
.got:   lda sumbase             ; (the party's size before the first one: back to it after the fight)
        cmp #255
        bne .b
        lda nparty
        sta sumbase
.b:     ldx k                   ; its numbers, as a member's
        ldy nparty
        lda PAGE,x
        sta ptlook,y
        lda PAGE+1,x
        sta pthp,y
        sta ptmax,y
        lda PAGE+2,x
        sta ptstr,y
        lda PAGE+3,x
        sta ptdex,y
        lda PAGE+4,x
        sta ptwpn,y
        lda PAGE+5,x
        sta ptarm,y
        lda PAGE+6,x
        sta ptname,y
        lda PAGE+7,x
        sta ptlvl,y
        lda #0
        sta ptexp,y
        ldx npeople             ; its place among the people (the party's own: flag 4, hits its member number)
        txa
        sta ptslot,y
        lda nx
        sta pex,x
        lda ny
        sta pey,x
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
        inc nparty
        lda ptname,y
        jsr sayname
        ldx #1
        jsr mmsg
        jsr drawpeople
        jmp mnext

rb:     tya
        clc
        adc MR
        tay
        lda PAGE,y
        rts
no:     ldx #0
        jsr mmsg
        jmp mnext
mmsg:   ldy mhi,x
        lda mlo,x
        jmp say
mhi:    .byte >m1, >m2
mlo:    .byte <m1, <m2
m1:     .scr "no effect."
        .byte 0
m2:     .scr "is summoned!"
        .byte 0
wx8:    .byte 255, 1, 255, 1, 0, 255, 1, 0
wy8:    .byte 255, 255, 1, 1, 255, 0, 0, 1
k:      .byte 0
w:      .byte 0
