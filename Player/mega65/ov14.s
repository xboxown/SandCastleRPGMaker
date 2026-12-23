; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 14 - breaking things (the IIgs's break.s - Windows StrikeThing /
; BreakObject, Exult's reduce_health). A thing whose kind is in the breakables part (name, hit points, defense, destroyed
; sound, flags 1 container - 10 bytes each) takes blows: the striker's Strength / 3 - 1 + a roll of it, + 1; its defense
; takes 1 + a roll of it off ("No damage."); not breakable: "No effect.". At 0 hit points: gone (a container's things fall
; out where it stood), its By Destroy Item event, "{0} breaks apart.". The blows so far: BRHP - 16 things (number + 1,
; hit points left). b960. (Kegs, windows, Object Kits' bodies, the destroyed sound: with their ports.)
W_NOEFFECT = 113
W_NODAMAGE = 114
W_BREAKS   = 115
T_DESTROYED = 22
H_DESTROYED = 1
        jmp attackthing         ; +0 the Avatar's blow on the thing OBJREC (Attack - overlay 6)
        jmp xtatkobj            ; +3 EXT 2 ATKOBJ

; the Avatar's blow on the thing DROPREC (the core's: overlay 6's OBJREC - the thing within reach)
attackthing:
        ldx #3
.c:     lda DROPREC,x
        sta BRREC,x
        dex
        bpl .c
        lda AVREC+C_STR
        jsr blowof
        jsr breakhit
        jsr drawview
        jmp promptline

; EXT 2 ATKOBJ who x y name (11 bytes): Attack Object - blows (half a second apart) on the thing of that name at x, y till
; it breaks; two minutes of blows and it still stands: given up. (Walking up to it first: with its port.)
xtatkobj:
        jsr readwho2
        jsr whorec
        bcs .done
        ldx #3
.w:     lda WP,x
        sta BRWHO,x
        dex
        bpl .w
        ldz #6
        lda [TALKW],z
        sta BRX
        ldz #8
        lda [TALKW],z
        sta BRY
        ldz #10
        jsr tword
        sta BRT
        stx BRT+1
        lda #120
        sta BRLEFT
.blow:  jsr brfind              ; still there?
        bcc .done
        ldx #3
.w2:    lda BRWHO,x
        sta WP,x
        dex
        bpl .w2
        ldz #C_STR
        lda [WP],z
        jsr blowof
        jsr breakhit
        bcs .done
        jsr drawview
        lda #30                 ; half a second
        sta BRW
.t:     jsr tick
        dec BRW
        bne .t
        dec BRLEFT
        bne .blow
.done:  jsr drawview
        lda #11
        jsr tpcadd
        jmp runtalk
; carry set: BRREC = the thing named BRT at BRX, BRY on this map (not gone, carried or inside)
brfind: ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #32+64
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp BRX
        bne .n
        ldz #2
        lda [Q32],z
        cmp BRY
        bne .n
        ldz #8
        lda [Q32],z
        cmp BRT
        bne .n
        inz
        lda [Q32],z
        cmp BRT+1
        bne .n
        ldx #3
.k:     lda Q32,x
        sta BRREC,x
        dex
        bpl .k
        sec
        rts
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .d
        dec CNT+1
.d:     dec CNT
        bra .l
.no:    clc
        rts

; A = the striker's Strength: the blow's damage (Strength / 3 > 0: 1 + a roll of it; + 1)
blowof: ldx #0
.d:     cmp #3
        bcc .r
        sbc #3
        inx
        bra .d
.r:     txa
        beq .z
        jsr roll1
.z:     clc
        adc #1
        rts
; A = a random number 1..A
roll1:  sta EXC
        lda #1
        sta EXA
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        rts

; a blow of A at BRREC: what happens written; carry set - it broke
breakhit:
        sta BRDMG
        jsr brrec
        ldz #6                  ; gone, carried, inside: no effect
        lda [FP32],z
        and #32+64
        bne .noeff
        inz
        lda [FP32],z
        and #1
        bne .noeff
        jsr brkind
        bcs .k
.noeff: lda #W_NOEFFECT
        bra .say
.k:     ldz #4                  ; its defense: 1 + a roll of it off
        lda [P32],z
        beq .d
        jsr roll1
        sta T5
        sec
        lda BRDMG
        sbc T5
        bcs .ds
        lda #0
.ds:    sta BRDMG
.d:     lda BRDMG
        bne .hit
        lda #W_NODAMAGE
.say:   pha
        jsr brname
        pla
        ldx #0
        jsr format
        clc
        rts
.hit:   jsr brindex             ; its hit points so far
        jsr brslot
        sec
        lda BRHP+2,x
        sbc BRDMG
        sta T5
        lda BRHP+3,x
        sbc #0
        bcc .broke
        bne .left
        lda T5
        beq .broke
.left:  lda T5
        sta BRHP+2,x
        lda #0
        sta BRHP+3,x
        clc
        rts
.broke: lda #0                  ; its place free again
        sta BRHP,x
        sta BRHP+1,x
        jsr brrec               ; Destroyed object (hist.s)
        ldz #8
        lda [FP32],z
        sta HSA
        inz
        lda [FP32],z
        sta HSA+1
        lda #0
        sta HSB
        sta HSB+1
        lda #H_DESTROYED
        sta HSK
        jsr histrec
        jsr brrec               ; its own By Destroy Item event
        ldx #3
.oe:    lda FP32,x
        sta OEOBJ,x
        dex
        bpl .oe
        ldz #8
        lda [FP32],z
        sta OENAME
        inz
        lda [FP32],z
        sta OENAME+1
        lda #T_DESTROYED
        jsr objevqueue
        jsr brrec
        ldz #0                  ; where it stood
        lda [FP32],z
        sta BRX
        ldz #2
        lda [FP32],z
        sta BRY
        ldz #6                  ; gone
        lda [FP32],z
        ora #32
        sta [FP32],z
        jsr brkind              ; a container: its things fall out
        ldz #8
        lda [P32],z
        and #1
        beq .said
        jsr brspill
.said:  jsr brname
        lda #W_BREAKS
        ldx #0
        jsr format
        jsr drawview
        sec
        rts
; FP32 = BRREC
brrec:  ldx #3
.c:     lda BRREC,x
        sta FP32,x
        dex
        bpl .c
        rts
; FMTNAME = the struck thing's name
brname: jsr brrec
        ldz #8
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .c
        rts
; carry set: P32 = BRREC's kind in the breakables part (by its name)
brkind: jsr brrec               ; (its name kept apart: part uses T3 - T5)
        ldz #8
        lda [FP32],z
        sta BKN
        inz
        lda [FP32],z
        sta BKN+1
        lda #M_BREAKABLES
        jsr part
        ldz #0
        lda [P32],z
        cmp #33
        bcc .n
        lda #32
.n:     sta T5
        clc
        lda P32
        adc #2
        sta P32
        bcc .l
        inc P32+1
        bne .l
        inc P32+2
.l:     lda T5
        beq .no
        ldz #0
        lda [P32],z
        cmp BKN
        bne .nx
        inz
        lda [P32],z
        cmp BKN+1
        bne .nx
        sec
        rts
.nx:    clc
        lda P32
        adc #10
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     dec T5
        bra .l
.no:    clc
        rts
; BRIDX = BRREC's number
brindex:
        sec
        lda BRREC
        sbc OBJS
        sta BRIDX
        lda BRREC+1
        sbc OBJS+1
        sta BRIDX+1
        ldx #4
.dv:    lsr BRIDX+1
        ror BRIDX
        dex
        bne .dv
        rts
; X = BRIDX's place in BRHP (a new one: full hit points - P32's kind - if none; kept as the number + 1, 0 free)
brslot: clc
        lda BRIDX
        adc #1
        sta BRT
        lda BRIDX+1
        adc #0
        sta BRT+1
        ldx #0
.l:     lda BRHP,x
        cmp BRT
        bne .n
        lda BRHP+1,x
        cmp BRT+1
        beq .y
.n:     inx
        inx
        inx
        inx
        cpx #64
        bcc .l
        ldx #0                  ; a free place (else the first)
.f:     lda BRHP,x
        ora BRHP+1,x
        beq .new
        inx
        inx
        inx
        inx
        cpx #64
        bcc .f
        ldx #0
.new:   lda BRT
        sta BRHP,x
        lda BRT+1
        sta BRHP+1,x
        ldz #2
        lda [P32],z
        sta BRHP+2,x
        inz
        lda [P32],z
        sta BRHP+3,x
.y:     rts
; a broken container's things fall out where it stood
brspill:
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        beq .d
        ldz #6
        lda [Q32],z
        and #32
        bne .n
        inz
        lda [Q32],z
        and #1
        beq .n
        ldz #14
        lda [Q32],z
        cmp BRIDX
        bne .n
        inz
        lda [Q32],z
        cmp BRIDX+1
        bne .n
        ldz #7                  ; out, on this map, where it stood
        lda [Q32],z
        and #$0e
        ora CURBITS
        sta [Q32],z
        ldz #0
        lda BRX
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        inz
        lda BRY
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        ldz #14
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .dd
        dec CNT+1
.dd:    dec CNT
        bra .l
.d:     rts
BKN:    .word 0
BRREC:  .fill 4
BRWHO:  .fill 4
BRX:    .byte 0
BRY:    .byte 0
BRT:    .word 0
BRDMG:  .byte 0
BRIDX:  .word 0
BRLEFT: .byte 0
BRW:    .byte 0
BRHP:   .fill 64
