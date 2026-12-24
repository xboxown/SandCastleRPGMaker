; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 50: weapons drawn in the hand and the hit's spark (the IIgs's inhand.s,
; fight2.s - Exult's Actor::paint_weapon; the Windows engine's FlashHit). Who holds a weapon (a hand slot - 10, 11) is drawn with it:
; its Held picture (facing east / west the mirrored one) with its grip on the hand point of the look shown (GAME.DAT's hands -
; M_HANDS: u16 count, each a character look's sprite, the hand's x, y from its standing point, behind; then u16 weapons, each name,
; held, mirrored, grip x, y). A blow that lands shows the spark on whoever is struck a moment (M_SPARK: its sprite). b1031.
        jmp drawhands           ; +0 after the view's characters and Avatar: their weapons in hand
        jmp handsinit           ; +3 the game starts: HANDSON
        jmp spark               ; +6 a blow landed on DEFP: the spark a moment
HQ32  = $b0                     ; (a character)
HP32  = $b4                     ; (the hands' part)

handsinit:
        lda #M_HANDS
        jsr part
        ldz #0
        lda [P32],z
        sta HN
        jsr past
        ldz #0
        lda [P32],z
        and HN
        beq .o
        lda #1
.o:     sta HANDSON
        rts
; P32 past the hands (8 bytes each)
past:   ldz #0
        lda [P32],z
        asl a
        asl a
        asl a
        clc
        adc #2
padd:   clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts

drawhands:
        lda #<AVREC             ; the Avatar: his first look + his facing, his owner code
        sta HQ32
        lda #>AVREC
        sta HQ32+1
        lda #0
        sta HQ32+2
        sta HQ32+3
        lda PX
        sta MX
        lda PY
        sta MY
        lda #0
        sta MX+1
        sta MY+1
        lda AVFIRST
        clc
        adc FACING
        sta LOOK
        lda AVFIRST+1
        adc #0
        sta LOOK+1
        lda FACING
        sta FACE
        lda #$ff
        sta OWN
        sta OWN+1
        jsr one
        ldx #3                  ; this map's characters in view
.p:     lda CHRS,x
        sta HQ32,x
        dex
        bpl .p
        lda CHRN
        sta CN
        lda CHRN+1
        sta CN+1
        lda #0
        sta CI
        sta CI+1
.l:     lda CN
        ora CN+1
        lbeq .o
        ldz #6
        lda [HQ32],z
        and #4
        bne .n
        ldz #0
        lda [HQ32],z
        sta MX
        inz
        lda [HQ32],z
        sta MX+1
        inz
        lda [HQ32],z
        sta MY
        inz
        lda [HQ32],z
        sta MY+1
        ldz #8
        lda [HQ32],z
        and #3
        sta FACE
        clc
        ldz #4
        adc [HQ32],z
        sta LOOK
        inz
        lda [HQ32],z
        adc #0
        sta LOOK+1
        lda CURBITS             ; its owner code: $8000 + map x 64 + its place
        lsr a
        lsr a
        lsr a
        lsr a
        sta T5
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora CI
        sta OWN
        lda T5
        lsr a
        lsr a
        ora #$80
        sta OWN+1
        jsr one
.n:     clc
        lda HQ32
        adc #64
        sta HQ32
        bcc .c
        inc HQ32+1
        bne .c
        inc HQ32+2
.c:     inc CI
        lda CN
        bne .c2
        dec CN+1
.c2:    dec CN
        jmp .l
.o:     rts
; the one at MX, MY (LOOK, FACE, OWN): in view, its look with a hand point, a weapon held - drawn
one:    jsr inview
        bcs .v
        rts
.v:     lda #M_HANDS            ; its look's hand point
        jsr part
        ldz #0
        lda [P32],z
        sta HN
        lda #2
        jsr padd
.h:     lda HN
        bne .hc
        rts
.hc:    ldz #0
        lda [P32],z
        cmp LOOK
        bne .hn
        inz
        lda [P32],z
        cmp LOOK+1
        beq .hf
.hn:    lda #8
        jsr padd
        dec HN
        bra .h
.hf:    ldz #2
        lda [P32],z
        sta HX
        ldz #4
        lda [P32],z
        sta HY
        jsr objs0               ; what it holds: a weapon in a hand slot (10, 11), its
.ol:    lda CNT
        ora CNT+1
        bne .oo
        rts
.oo:    ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .on
        inz
        lda [Q32],z
        and #$f1
        cmp #$a0
        beq .sl
        cmp #$b0
        bne .on
.sl:    ldz #14
        lda [Q32],z
        cmp OWN
        bne .on
        inz
        lda [Q32],z
        cmp OWN+1
        bne .on
        jsr heldlook
        bcs draw
.on:    jsr objnext
        bra .ol
; carry set: Q32's name has a held look - SPR (mirrored facing east / west), GX, GY its grip
heldlook:
        ldz #8
        lda [Q32],z
        sta T3
        inz
        lda [Q32],z
        sta T4
        lda #M_HANDS
        jsr part
        jsr past
        ldz #0
        lda [P32],z
        sta HN
        lda #2
        jsr padd
.l:     lda HN
        beq .no
        ldz #0
        lda [P32],z
        cmp T3
        bne .n
        inz
        lda [P32],z
        cmp T4
        bne .n
        ldz #2                  ; held / mirrored (facing east, west)
        lda FACE
        cmp #2
        bcc .s
        ldz #4
.s:     lda [P32],z
        sta SPR
        inz
        lda [P32],z
        sta SPR+1
        ldz #6
        lda [P32],z
        sta GX
        ldz #8
        lda [P32],z
        sta GY
        sec
        rts
.n:     lda #10
        jsr padd
        dec HN
        bra .l
.no:    clc
        rts
; the held look (SPR) with its grip (GX, GY from its standing point) on the hand (HX, HY from the cell's standing point)
draw:   jsr sprsetup
        lda COL                 ; the cell's standing point: VX + COL x 16 + 8, VY + ROW x 16 + 16
        asl a
        asl a
        asl a
        asl a
        clc
        adc VXL
        sta X0
        lda #0
        adc #0
        sta X0+1
        clc                     ; + the hand - the grip, - half the picture's width
        lda X0
        adc #8
        sta X0
        bcc .a
        inc X0+1
.a:     lda HX
        sec
        sbc GX
        sta T5
        lda SW
        lsr a
        sta T6
        clc
        lda X0
        adc T5
        sta X0
        lda T5
        and #$80
        beq .p
        lda #$ff
.p:     adc X0+1
        sta X0+1
        sec
        lda X0
        sbc T6
        sta X0
        lda X0+1
        sbc #0
        sta X0+1
        lda ROW                 ; y: VY + ROW x 16 + 16 + hand - grip - its height
        asl a
        asl a
        asl a
        asl a
        clc
        adc VYL
        clc
        adc #16
        sta Y0
        lda HY
        sec
        sbc GY
        clc
        adc Y0
        sec
        sbc SH
        sta Y0
        lda #0
        sta Y0+1
        lda VXL                 ; the clip: the view
        sta XBEG
        lda #0
        sta XBEG+1
        lda VYL
        sta YBEG
        lda VCL
        asl a
        asl a
        asl a
        asl a
        clc
        adc VXL
        sta XEND
        lda #0
        adc #0
        sta XEND+1
        lda VRL
        asl a
        asl a
        asl a
        asl a
        clc
        adc VYL
        sta YEND
        jmp blit

; the spark on DEFP a moment (10 frames), the view drawn again after
spark:  jsr blowptrs
        lda #M_SPARK
        jsr part
        ldz #1
        lda [P32],z
        cmp #$ff
        bne .go
        rts
.go:    sta SPR+1
        dez
        lda [P32],z
        sta SPR
        ldz #0
        lda [DF32],z
        sta MX
        ldz #2
        lda [DF32],z
        sta MY
        lda #0
        sta MX+1
        sta MY+1
        jsr inview
        bcc .o
        jsr drawspr
        ldx #10
.w:     jsr tick
        dex
        bne .w
        jmp drawview
.o:     rts

objs0:  ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
objnext:
        clc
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
        rts

HN:     .byte 0
LOOK:   .word 0
FACE:   .byte 0
OWN:    .word 0
CN:     .word 0
CI:     .word 0
HX:     .byte 0
HY:     .byte 0
GX:     .byte 0
GY:     .byte 0
AK32  = $b8                     ; (ATKP / DEFP's copies in zero page: [zp],z)
DF32  = $bc
blowptrs:
        ldx #3
.c:     lda ATKP,x
        sta AK32,x
        lda DEFP,x
        sta DF32,x
        dex
        bpl .c
        rts
