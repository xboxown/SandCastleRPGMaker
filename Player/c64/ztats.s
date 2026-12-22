; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: Z, Ztats. Handed over by the 1581 when the key is pressed (extra3.s x3key).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
ztats:  lda #<DATA+18
        ldy #>(DATA+18)
        jsr say16
        lda hour                ; the time: hour:minute
        sta num
        lda #0
        sta num+1
        ldx #<mtime
        ldy #>mtime
        jsr statlabel
        jsr putnum
        ldx llen
        lda #':'
        sta lbuf,x
        inx
        lda minute
        cmp #10
        bcs .t2
        lda #'0'
        sta lbuf,x
        inx
.t2:    stx llen
        lda minute
        sta num
        lda #0
        sta num+1
        jsr putnum
        jsr statsay
        ldx #<$d01d             ; the wind (extra2.s d2wind)
        ldy #>$d01d
        jsr dbank
        tax
        lda wlo,x
        ldy whi,x
        jsr say
        lda #0                  ; HP hits/most
        ldx #<mhp
        ldy #>mhp
        jsr saystat2
        lda #2*2
        ldx #<mstr
        ldy #>mstr
        jsr saystat
        lda #3*2
        ldx #<mdex
        ldy #>mdex
        jsr saystat
        lda #4*2
        ldx #<mint
        ldy #>mint
        jsr saystat
        lda #5*2
        ldx #<mlvl
        ldy #>mlvl
        jsr saystat
        lda #6*2
        ldx #<mexp
        ldy #>mexp
        jsr saystat
        lda #7*2
        ldx #<mmp
        ldy #>mmp
        jsr saystat
        lda ails
        and #1
        beq .np
        lda #<mpoison
        ldy #>mpoison
        jsr say
.np:
        lda #8*2
        ldx #<mgold
        ldy #>mgold
        jsr saystat
        lda #9*2
        ldx #<mfood
        ldy #>mfood
        jsr saystat
        jsr findweapon          ; the weapon readied (or bare hands), all the armour readied
        bcc .hands
        ldx rj
        lda carry,x
        pha
        lda #<mweapon
        ldy #>mweapon
        jsr say
        pla
        jsr sayname
        jmp .arm
.hands: lda #<mhands
        ldy #>mhands
        jsr say
.arm:   jsr armourtotal
        sta num
        lda #0
        sta num+1
        ldx #<marmour
        ldy #>marmour
        jsr statlabel
        jsr putnum
        jsr statsay
        lda ncarry
        bne .some
        lda #<mnone
        ldy #>mnone
        jsr say
        jmp zparty
.some:  lda #<mcarries
        ldy #>mcarries
        jsr say
        lda #0
        sta thing
.c:     ldx thing
        lda carry,x
        jsr sayname
        inc thing
        lda thing
        cmp ncarry
        bne .c
        jmp zparty

; 16 screen codes at A/Y said as a line
say16:  sta src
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

; "label value": A = the number's offset in the Avatar's numbers (DATA+45), X/Y = the label (screen codes, 0 at the end)
saystat:
        jsr statlabel
        jsr statnum
        jmp statsay
; "HP hits/most"
saystat2:
        jsr statlabel
        jsr statnum
        lda #'/'
        ldx llen
        sta lbuf,x
        inc llen
        lda #2
        sta soff
        jsr statnum2
        jmp statsay
statlabel:
        sta soff
        stx src
        sty src+1
        ldy #0
.l:     lda (src),y
        beq .d
        sta lbuf,y
        iny
        bne .l
.d:     sty llen
        rts
statnum:
        lda soff
statnum2:
        lda DATA+45
        clc
        adc soff
        sta src
        lda DATA+46
        adc #0
        sta src+1
        ldy #0
        lda (src),y
        sta num
        iny
        lda (src),y
        sta num+1
        jmp putnum
statsay:
        ldx llen
        lda #0
        sta lbuf,x
        lda #0
        sta llen
        lda #<lbuf
        ldy #>lbuf
        jmp say

; Ztats after the Avatar: each one of the party - the name, HP hits/most (or dead), STR
zparty: ldx #0
.m:     cpx nparty
        bne .one
        jmp main
.one:   stx pm
        lda ptname,x
        jsr sayname
        ldx pm
        lda pthp,x
        bne .alive
        lda #<mdead
        ldy #>mdead
        jsr say
        jmp .n
.alive: sta num
        lda #0
        sta num+1
        ldx #<mhp
        ldy #>mhp
        jsr statlabel
        jsr putnum
        lda #'/'
        ldx llen
        sta lbuf,x
        inc llen
        ldx pm
        lda ptmax,x
        sta num
        lda #0
        sta num+1
        jsr putnum
        jsr statsay
        ldx pm
        lda ptstr,x
        sta num
        lda #0
        sta num+1
        ldx #<mstr
        ldy #>mstr
        jsr statlabel
        jsr putnum
        jsr statsay
.n:     ldx pm
        inx
        jmp .m

mnone:    .scr "carries nothing."
          .byte 0
mcarries: .scr "carries:"
          .byte 0
mhp:      .scr "hp "
          .byte 0
mstr:     .scr "str "
          .byte 0
mdex:     .scr "dex "
          .byte 0
mint:     .scr "int "
          .byte 0
mlvl:     .scr "level "
          .byte 0
mexp:     .scr "exp "
          .byte 0
mmp:      .scr "mana "
          .byte 0
mweapon:   .scr "weapon:"
           .byte 0
mhands:    .scr "weapon: hands"
           .byte 0
marmour:   .scr "armour "
           .byte 0
mdead:    .scr "dead"
          .byte 0
mtime:    .scr "time "
          .byte 0
mgold:    .scr "gold "
          .byte 0
mfood:    .scr "food "
          .byte 0
mpoison:  .scr "poisoned!"
          .byte 0
; the wind's words (where it blows from) - one page
mwn:    .scr "wind: n"
        .byte 0
mwne:   .scr "wind: ne"
        .byte 0
mwe:    .scr "wind: e"
        .byte 0
mwse:   .scr "wind: se"
        .byte 0
mws:    .scr "wind: s"
        .byte 0
mwsw:   .scr "wind: sw"
        .byte 0
mww:    .scr "wind: w"
        .byte 0
mwnw:   .scr "wind: nw"
        .byte 0
mwc:    .scr "calm"
        .byte 0
wlo:    .byte <mwn, <mwne, <mwe, <mwse, <mws, <mwsw, <mww, <mwnw, <mwc
whi:    .byte >mwn, >mwne, >mwe, >mwse, >mws, >mwsw, >mww, >mwnw, >mwc
