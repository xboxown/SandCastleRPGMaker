; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: Rise A Level (U6GameWindow.U6Levels.cs RiseLevelCommand). Handed over by the 1581 when an
; event reaches it (extra3.s, op 39): RISE u16 map, u16 who, u8 flags (1 the party, 2 only if earned, 4 told, 8 the system's hit points), the formulas of
; strength, dexterity, intelligence, hit points back, a C string (not ready).
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
        jsr fetch16
        jsr fetch16
        jsr fetch
        sta fl
        ldx #0
.f:     stx cnt
        ldx #<D2EVAL
        ldy #>D2EVAL
        jsr dbank
        ldx cnt
        lda xr
        sta up,x
        inx
        cpx #4
        bne .f
        lda fl
        and #8
        beq .own
        lda DATA+206
        sta up+3
.own:   lda pc                  ; the words if no one is ready
        sta txt
        lda pc+1
        sta txt+1
.s:     jsr fetch
        cmp #0
        bne .s
        lda #0
        sta lastok
        lda fl
        and #2
        beq .av
        jsr needs
        bcc .pt
.av:    ldy #10                 ; the Avatar: his level up
        jsr avatarstat
        sec
        sbc #1
        cmp DATA+205
        bcs .pt
        adc #2
        sta (src),y
        sta lvl
        jsr most
        sta mst
        ldx #0                  ; strength, dexterity, intelligence: his numbers 2, 3, 4
.st:    txa
        asl
        adc #4
        tay
        lda (src),y
        clc
        adc up,x
        cmp DATA+208
        bcc .c
        lda DATA+208
.c:     sta (src),y
        inx
        cpx #3
        bne .st
        ldy #2                  ; the most, his hit points
        lda mst
        sta (src),y
        iny
        lda #0
        sta (src),y
        tay
        lda (src),y
        clc
        adc up+3
        bcs .m
        cmp mst
        bcc .h
.m:     lda mst
.h:     sta (src),y
        lda #<DATA+18
        sta src
        lda #>(DATA+18)
        sta src+1
        jsr told
.pt:    lda fl
        and #1
        bne .fb091
        jmp .end
.fb091:
        ldx #0
.p:     cpx nparty
        bne .fb196
        jmp .end
.fb196:
        stx cnt
        lda pthp,x
        beq .pn
        ldy ptlvl,x
        dey
        cpy DATA+205
        bcs .pn
        lda fl
        and #2
        beq .up
        tya                     ; what he needs, in 50s (after the words)
        clc
        adc DATA+205
        adc DATA+205
        tay
        lda DATA+203
        sta src
        lda DATA+204
        sta src+1
        ldx cnt
        lda ptexp,x
        cmp (src),y
        bcc .pn
.up:    ldx cnt
        inc ptlvl,x
        lda ptlvl,x
        sta lvl
        jsr most
        ldx cnt
        sta mst
        sta ptmax,x
        lda pthp,x
        clc
        adc up+3
        bcs .pm
        cmp mst
        bcc .ph
.pm:    lda mst
.ph:    sta pthp,x
        lda ptstr,x
        clc
        adc up
        cmp DATA+208
        bcc .ps
        lda DATA+208
.ps:    sta ptstr,x
        lda ptname,x
        jsr nameptr
        jsr told
.pn:    ldx cnt
        inx
        beq .fb2150
        jmp .p
.fb2150:
.end:   lda lastok
        bne .x
        lda txt                 ; not ready
        sta tptr
        lda txt+1
        sta tptr+1
        ldy #0
.l:     lda (tptr),y
        beq .n
        iny
        bne .l
.n:     sty slen
        lda #0
        sta slen+1
        cpy #0
        beq .x
        jsr saytext
.x:     clc
        rts
; the most hit points at level lvl: A
most:   lda #0
        ldx lvl
.a:     clc
        adc DATA+206
        bcs .top
        dex
        bne .a
        cmp DATA+207
        bcc .r
.top:   lda DATA+207
.r:     rts
; "NAME" / "is now level N!" (src: 16 letters), what he gained
told:   inc lastok
        lda fl
        and #4
        beq .x
        ldy #15
.c:     lda (src),y
        sta lbuf,y
        dey
        bpl .c
        lda #0
        sta lbuf+16
        lda #<lbuf
        ldy #>lbuf
        jsr say
        ldx #0
        jsr word
        lda lvl
        jsr digits
        ldx #0
.g:     stx gn
        lda up,x
        beq .n
        inx
        jsr word
        ldx gn
        lda up,x
        jsr digits
.n:     ldx gn
        inx
        cpx #3
        bne .g
.x:     rts
; words X into lbuf
word:   lda wat,x
        tax
        ldy #0
.c:     lda words,x
        sta lbuf,y
        beq .d
        inx
        iny
        bne .c
.d:     sty llen
        rts
; ... and the number A after them, said
digits: sta num
        lda #0
        sta num+1
        jsr putnum
        ldx llen
        lda #0
        sta lbuf,x
        lda #<lbuf
        ldy #>lbuf
        jmp say
wat:    .byte 0, w1-words, w2-words, w3-words
words:  .scr "is now level "
        .byte 0
w1:     .scr "strength +"
        .byte 0
w2:     .scr "dexterity +"
        .byte 0
w3:     .scr "intellect +"
        .byte 0
fl:     .byte 0
cnt:    .byte 0
gn:     .byte 0
lvl:    .byte 0
mst:    .byte 0
txt:    .word 0
up:     .fill 4
