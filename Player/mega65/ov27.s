; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 27: the talker's portrait and Conversation Style's box (talk.s
; ShowTalker, talkstyle.s OpenBox / CloseBox): the talker's portrait in the HUD's Portrait (INFO + 1120: x y w h) - unless the
; style puts it in the box or nowhere; the words in a box of their own over the screen (its place, size, colour, picture, the
; portrait inside on the left, the words' colour) till the talk ends - then the HUD and the view again. b992.
        jmp showtalker          ; +0 a talk begins (TALKPORT: the talker's portrait)
        jmp openbox             ; +3 the style's box opened (SAY / ASK in a talk)
        jmp closebox            ; +6 the talk is over
INFOP = $b0                     ; (INFO's portrait place: far)
HP32  = $b4                     ; (the HUD's picture: far)

showtalker:
        lda #1
        sta TSTALK
        lda #0
        sta PORTDRAWN
        lda TSON                ; the style's portrait: in the box or none - not here
        beq .h
        lda TSPORT
        lbne .o
.h:     lda TALKPORT+1
        cmp #$ff
        beq .o
        jsr infoport
        ldz #4                  ; no place for it: none
        lda [INFOP],z
        inz
        ora [INFOP],z
        beq .o
        ldz #0
        lda [INFOP],z
        sta X0
        sta XBEG
        inz
        lda [INFOP],z
        sta X0+1
        sta XBEG+1
        inz
        lda [INFOP],z
        sta Y0
        sta YBEG
        lda #0
        sta Y0+1
        clc                     ; the clip: its place
        ldz #4
        lda [INFOP],z
        adc XBEG
        sta XEND
        inz
        lda [INFOP],z
        adc XBEG+1
        sta XEND+1
        clc
        ldz #6
        lda [INFOP],z
        adc YBEG
        bcc .y
        lda #200
.y:     sta YEND
        lda TALKPORT
        sta SPR
        lda TALKPORT+1
        sta SPR+1
        jsr sprsetup
        jsr blit
        lda #1
        sta PORTDRAWN
.o:     rts

openbox:
        lda #1
        sta BOXON
        ldx #7                  ; the text area as it was
.s:     lda TXL,x
        sta SVT,x
        dex
        bpl .s
        lda PENX
        sta SVPX
        lda PENX+1
        sta SVPX+1
        lda PENY
        sta SVPY
        lda TXTCOL
        sta SVTC
        lda TSBX                ; the box (x and width even)
        and #$fe
        sta RX
        lda TSBX+1
        sta RX+1
        lda TSBY
        sta RY
        lda TSBW
        and #$fe
        sta RW
        lda TSBW+1
        sta RW+1
        lda TSBH
        sta RH
        lda TSBCOL              ; its colour (the IIgs's number - the MEGA65's)
        and #15
        tax
        lda COLMAP,x
        sta BOXCOLM
        jsr fillrect
        jsr boxclip
        lda TSBPIC+1            ; its picture
        cmp #$ff
        beq .np
        lda TSBPIC
        sta SPR
        lda TSBPIC+1
        sta SPR+1
        lda RX
        sta X0
        lda RX+1
        sta X0+1
        lda RY
        sta Y0
        lda #0
        sta Y0+1
        jsr sprsetup
        jsr blit
.np:    lda #0
        sta BOXFACE
        lda TSPORT              ; the talker's portrait inside, on the left
        cmp #1
        bne .w
        lda TALKPORT+1
        cmp #$ff
        beq .w
        lda TALKPORT
        sta SPR
        lda TALKPORT+1
        sta SPR+1
        clc
        lda RX
        adc #4
        and #$fe
        sta X0
        lda RX+1
        adc #0
        sta X0+1
        clc
        lda RY
        adc #4
        sta Y0
        lda #0
        sta Y0+1
        jsr sprsetup
        jsr blit
        clc
        lda SW
        adc #6
        sta BOXFACE
.w:     clc                     ; the words inside
        lda RX
        adc #4
        sta T3
        lda RX+1
        adc #0
        sta T4
        clc
        lda T3
        adc BOXFACE
        and #$fe
        sta TXL
        lda T4
        adc #0
        sta TXL+1
        clc
        lda RY
        adc #2
        sta TYL
        lda #0
        sta TYL+1
        sec
        lda RW
        sbc #8
        sta T3
        lda RW+1
        sbc #0
        sta T4
        sec
        lda T3
        sbc BOXFACE
        sta T3
        lda T4
        sbc #0
        bne .ww                 ; (256 on: as it is)
        lda T3
        cmp #16
        bcs .ww0
        lda #16
.ww0:   and #$fe
        sta TWL
        lda #0
        sta TWL+1
        bra .h
.ww:    sta TWL+1
        lda T3
        and #$fe
        sta TWL
.h:     sec
        lda RH
        sbc #4
        cmp #LINE_H+2
        bcs .hh
        lda #LINE_H+2
.hh:    sta THL
        lda #0
        sta THL+1
        lda TSTCOL+1
        cmp #$ff
        beq .tc
        lda TSTCOL
        sta TXTCOL
.tc:    clc                     ; the pen at its top left
        lda TXL
        adc #2
        sta PENX
        lda TXL+1
        adc #0
        sta PENX+1
        clc
        lda TYL
        adc #LINE_H-2
        sta PENY
        rts
; the clip: the box
boxclip:
        lda RX
        sta XBEG
        lda RX+1
        sta XBEG+1
        clc
        lda RX
        adc RW
        sta XEND
        lda RX+1
        adc RW+1
        sta XEND+1
        lda RY
        sta YBEG
        clc
        adc RH
        bcc .y
        lda #200
.y:     sta YEND
        rts

closebox:
        lda #0
        sta TSTALK
        lda BOXON
        beq .p
        ldx #7
.s:     lda SVT,x
        sta TXL,x
        dex
        bpl .s
        lda SVPX
        sta PENX
        lda SVPX+1
        sta PENX+1
        lda SVPY
        sta PENY
        lda SVTC
        sta TXTCOL
        lda TSBX                ; the box's place: the HUD's picture again
        and #$fe
        sta RX
        lda TSBX+1
        sta RX+1
        lda TSBY
        sta RY
        lda TSBW
        and #$fe
        sta RW
        lda TSBW+1
        sta RW+1
        lda TSBH
        sta RH
        lda #1
        sta RESTORE
        jsr fillrect
        lda #0
        sta RESTORE
        sta BOXON
        jsr drawview
.p:     lda PORTDRAWN           ; the portrait's place: the HUD's picture again
        beq .o
        lda #0
        sta PORTDRAWN
        jsr infoport
        ldz #0
        lda [INFOP],z
        sta RX
        inz
        lda [INFOP],z
        sta RX+1
        inz
        lda [INFOP],z
        sta RY
        ldz #4
        lda [INFOP],z
        sta RW
        inz
        lda [INFOP],z
        sta RW+1
        ldz #6
        lda [INFOP],z
        sta RH
        lda #1
        sta RESTORE
        jsr fillrect
        lda #0
        sta RESTORE
.o:     rts
infoport:
        lda #<(INFO+1120)
        sta INFOP
        lda #>(INFO+1120)
        sta INFOP+1
        lda #((INFO >> 16) & 255)
        sta INFOP+2
        lda #(INFO >> 24)
        sta INFOP+3
        rts

; RX RY RW RH filled with BOXCOLM - or (RESTORE) the HUD's picture there again (the framebuffer and the HUD's pictures: columns
; of 8 pixels, 1600 bytes each)
fillrect:
        lda RW
        ora RW+1
        lbeq .o
        lda RH
        lbeq .o
        lda RX
        sta FX
        lda RX+1
        sta FX+1
        clc
        lda RX
        adc RW
        sta FXE
        lda RX+1
        adc RW+1
        sta FXE+1
.x:     lda FX+1                ; each x: its column x 1600 + x & 7 + RY x 8
        cmp FXE+1
        bne .x1
        lda FX
        cmp FXE
.x1:    lbcs .o
        lda FX                  ; X >> 3
        sta T3
        lda FX+1
        lsr a
        ror T3
        lsr a
        ror T3
        lsr a
        ror T3
        lda T3                  ; x 1600 = x 1024 + x 512 + x 64
        sta Q0
        lda #0
        sta Q1
        ldx #6
.m6:    asl Q0
        rol Q1
        dex
        bne .m6
        lda Q0
        sta L32
        lda Q1
        sta L32+1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        lda FX
        and #7
        clc
        adc L32
        sta L32
        bcc .c
        inc L32+1
.c:     lda RY                  ; + RY x 8
        sta Q0
        lda #0
        sta Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        lda #(FB >> 16)
        sta L32+2
        lda #0
        sta L32+3
        lda L32                 ; the HUD's picture: the same place in it (HUDNOW's)
        sta HP32
        lda L32+1
        sta HP32+1
        lda HUDNOW
        bne .alt
        lda #((HUDFB >> 16) & 255)
        sta HP32+2
        lda #(HUDFB >> 24)
        sta HP32+3
        bra .hs
.alt:   clc                     ; $8780000 + (n - 1) x $10000
        adc #$77
        sta HP32+2
        lda #$08
        sta HP32+3
.hs:    ldx RH
        ldz #0
.r:     lda RESTORE
        beq .fill
        lda HASHUD
        beq .blk
        lda [HP32],z
        bra .put
.blk:   lda #0
        bra .put
.fill:  lda BOXCOLM
.put:   sta [L32],z
        clc
        lda L32
        adc #8
        sta L32
        bcc .r0
        inc L32+1
.r0:    clc
        lda HP32
        adc #8
        sta HP32
        bcc .r1
        inc HP32+1
.r1:    dex
        bne .r
        inc FX
        lbne .x
        inc FX+1
        lbra .x
.o:     rts

RESTORE: .byte 0
RX:     .word 0
RY:     .byte 0
RW:     .word 0
RH:     .byte 0
FX:     .word 0
FXE:    .word 0
Q0:     .byte 0
Q1:     .byte 0
BOXFACE: .byte 0
SVT:    .fill 8
SVPX:   .word 0
SVPY:   .byte 0
SVTC:   .byte 0
