; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: Join Party, Leave Party. Handed over by the 1581 when an event reaches it (main.s, op 8;
; jflag 1 join, 0 leave; talker who).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

PTMP    = $c4ea                 ; the party members' magic points (variables 117-119's place: saved with them)
* = $6d00
; join (A = 1) or leave (A = 0): the one talked to (talker)
        ldx talker
        cpx #255
        bne .t
        rts
.t:     lda jflag
        bne .join
        jmp .leave
.join:  lda peflag,x
        and #4
        beq .j1
        rts                     ; one of us already
.j1:    lda nparty
        cmp #MAXPARTY
        bcc .j2
        lda #<mpfull
        ldy #>mpfull
        jmp say
.j2:    lda MAPAREA+3           ; its dexterity: the map's list after the people's records (11 bytes each); 10 for one not from it
        sta dst
        lda MAPAREA+4
        sta dst+1
        ldy MAPAREA+2
        beq .jd
.jm:    lda dst
        clc
        adc #11
        sta dst
        bcc .jn
        inc dst+1
.jn:    dey
        bne .jm
.jd:    lda #1                  ; (then its magic points, its level: the lists after the dexterities)
        sta jlv
        lda #10
        sta jdx
        lda #0
        sta jmn
        cpx MAPAREA+2
        bcs .js
        txa
        tay
        lda (dst),y
        sta jdx
        tya
        clc
        adc MAPAREA+2
        tay
        lda (dst),y
        sta jmn
        tya
        clc
        adc MAPAREA+2
        tay
        lda (dst),y
        sta jlv
.js:    ldy nparty
        lda jdx
        sta ptdex,y
        lda jmn
        sta PTMP,y
        lda jlv
        sta ptlvl,y
        lda pename,x
        sta ptname,y
        lda pelook,x
        sta ptlook,y
        lda pehp,x
        sta pthp,y
        sta ptmax,y
        lda pestr,x
        sta ptstr,y
        lda pewpn,x
        sta ptwpn,y
        lda pearm,x
        sta ptarm,y
        lda #0
        sta ptexp,y
        txa
        sta ptslot,y
        tya
        sta pehp,x
        lda #4
        sta peflag,x
        inc nparty
        stx thing               ; gone from this map for good (as the defeated): they go with the party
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
        lda thing
        and #7
        tax
        lda bitsof,x
        ora defeated,y
        sta defeated,y
        ldx thing
        lda pename,x
        jsr sayname
        lda #<mjoins
        ldy #>mjoins
        jmp say
.leave: lda peflag,x
        and #4
        bne .l1
        rts
.l1:    lda #1                  ; a wanderer again here (gone when the map is loaded again)
        sta peflag,x
        lda pehp,x
        sta pm
        tay
        lda ptname,y
        jsr sayname
        lda #<mleaves
        ldy #>mleaves
        jsr say
.sh:    ldy pm                  ; the ones after move up
        iny
        cpy nparty
        bcs .last
        lda ptname,y
        sta ptname-1,y
        lda ptdex,y
        sta ptdex-1,y
        lda PTMP,y
        sta PTMP-1,y
        lda ptlook,y
        sta ptlook-1,y
        lda pthp,y
        sta pthp-1,y
        lda ptmax,y
        sta ptmax-1,y
        lda ptstr,y
        sta ptstr-1,y
        lda ptwpn,y
        sta ptwpn-1,y
        lda ptarm,y
        sta ptarm-1,y
        lda ptlvl,y
        sta ptlvl-1,y
        lda ptexp,y
        sta ptexp-1,y
        lda ptslot,y
        sta ptslot-1,y
        cmp #255
        beq .s2
        tax
        lda pm
        sta pehp,x
.s2:    inc pm
        jmp .sh
.last:  dec nparty
        rts

mjoins:   .scr "joins the party."
          .byte 0
mleaves:  .scr "leaves us."
          .byte 0
mpfull:   .scr "party is full."
          .byte 0
jdx:    .byte 0
jmn:    .byte 0
jlv:    .byte 1
