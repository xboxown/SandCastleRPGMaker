; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 33: Peer and Wizard Eye (the IIgs's eye.s - U6GameWindow.MapView.cs,
; .WizardEye.cs):
;  - the map view (EXT 55 MAPVIEW mark around size): the land drawn small over the Game View - each square one colour (its tile's
;    middle pixel), 2 x 2 pixels or more - the whole map, or size squares round the party (cropped to what fits); the party a
;    square in the brightest colour. A key puts it away (the event goes on then);
;  - Wizard Eye (EXT 56 EYE range moves): the camera held on an eye (CAMON - lit, all seen); MODE 20: the arrows move it a square,
;    never further than range from where it started; each is a move; Escape or the last move brings the view back, the event on.
; b1000. (The Peer and Wizard Eye spells, peer gems and crystal balls: +9 / +12 - with magic's port of their effects.)
        jmp xtmapview           ; +0 EXT 55 (6 bytes)
        jmp xteye               ; +3 EXT 56 (6 bytes)
        jmp eyekey              ; +6 A = a key in MODE 20
        jmp peernow             ; +9 the Peer spell: the map view round the party, no event waiting
        jmp eyenow              ; +12 the Wizard Eye spell: 20 squares, 25 moves, no event waiting
TL32  = $b0                     ; (a tile's pixels: far)

xtmapview:
        ldz #2
        lda [TALKW],z
        sta MVMARK
        inz
        lda [TALKW],z
        sta MVAROUND
        inz
        lda [TALKW],z
        sta MVSIZE
        jsr showmap
        jsr mvwait
        lda #6
        jsr tpcadd
        jmp runtalk
peernow:
        lda #1
        sta MVMARK
        sta MVAROUND
        lda #64
        sta MVSIZE
        jsr showmap
        jmp mvwait
; till a key: then the view as it was
mvwait: lda $d610
        beq mvwait
        sta $d610
        jmp drawview

; the map view: MVAROUND 0 the whole map, else MVSIZE squares round the party; at least 2 x 2 pixels a square
showmap:
        lda VCL                 ; the Game View in pixels (at most 255)
        jsr x16
        sta MVVW
        lda VRL
        jsr x16
        sta MVVH
        lda MAPW+1              ; squares shown: the map (at most 255), or Peer's square
        beq .w8
        lda #255
        bra .w9
.w8:    lda MAPW
.w9:    sta MVW
        lda MAPH+1
        beq .h8
        lda #255
        bra .h9
.h8:    lda MAPH
.h9:    sta MVH
        lda MVAROUND
        beq .fit
        lda MVSIZE
        cmp MVW
        bcs .fw
        sta MVW
.fw:    lda MVSIZE
        cmp MVH
        bcs .fit
        sta MVH
.fit:   lda MVVW                ; at most a square every 2 pixels
        lsr a
        cmp MVW
        bcs .k
        sta MVW
.k:     lda MVVH
        lsr a
        cmp MVH
        bcs .k2
        sta MVH
.k2:    lda MVVW                ; k: the pixels a square (even, at least 2)
        ldx MVW
        jsr div8
        sta MVK
        lda MVVH
        ldx MVH
        jsr div8
        cmp MVK
        bcs .kk
        sta MVK
.kk:    lda MVK
        and #$fe
        cmp #2
        bcs .ke
        lda #2
.ke:    sta MVK
        lda MVW                 ; the corner: round the party, inside the map
        lsr a
        sta T5
        sec
        lda PX
        sbc T5
        bcs .x1
        lda #0
.x1:    sta MVX0
        sec                     ; at most the map's width - MVW
        lda MAPW
        sbc MVW
        sta T5
        lda MAPW+1
        sbc #0
        bne .x2                 ; (wide: any)
        lda MVX0
        cmp T5
        bcc .x2
        lda T5
        sta MVX0
.x2:    lda MVH
        lsr a
        sta T5
        sec
        lda PY
        sbc T5
        bcs .y1
        lda #0
.y1:    sta MVY0
        sec
        lda MAPH
        sbc MVH
        sta T5
        lda MAPH+1
        sbc #0
        bne .y2
        lda MVY0
        cmp T5
        bcc .y2
        lda T5
        sta MVY0
.y2:    lda #0                  ; black over the Game View
        sta RX0
        sta RY0
        lda MVVW
        sta RW0
        lda MVVH
        sta RH0
        lda #0
        sta MCOL
        jsr fill
        lda #0
        sta MVCY
.cy:    lda MVCY
        cmp MVH
        bcs .mark
        lda #0
        sta MVCX
.cx:    lda MVCX
        cmp MVW
        bcs .ncy
        clc
        lda MVX0
        adc MVCX
        sta MX
        clc
        lda MVY0
        adc MVCY
        sta MY
        lda #0
        sta MX+1
        sta MY+1
        jsr cellat              ; its tile (X low, A high)
        and #$1f
        sta T4
        stx T3
        jsr tilemid
        sta MCOL
        jsr square
        inc MVCX
        bra .cx
.ncy:   inc MVCY
        bra .cy
.mark:  lda MVMARK              ; the party: the brightest
        beq .o
        sec
        lda PX
        sbc MVX0
        sta MVCX
        sec
        lda PY
        sbc MVY0
        sta MVCY
        lda #1
        sta MCOL
        jsr square
.o:     rts
x16:    cmp #16
        bcc .s
        lda #255
        rts
.s:     asl a
        asl a
        asl a
        asl a
        rts
; A / X -> A (X 0: A)
div8:   stx T5
        ldx #0
        ldy T5
        beq .o
.l:     cmp T5
        bcc .o
        sbc T5
        inx
        bra .l
.o:     txa
        rts
; T3 / T4 = a tile: A = its middle pixel (8, 8: the right strip's row 8, its first - $8100000 + tile x 256 + 192)
tilemid:
        lda #192
        sta TL32
        lda T3
        sta TL32+1
        clc
        lda T4
        adc #$10
        sta TL32+2
        lda #$08
        sta TL32+3
        ldz #0
        lda [TL32],z
        rts
; square MVCX, MVCY of the map view in MCOL: MVK x MVK pixels
square: lda MVCX
        ldx MVK
        jsr mul8
        sta RX0
        lda MVCY
        ldx MVK
        jsr mul8
        sta RY0
        lda MVK
        sta RW0
        sta RH0
        jmp fill
mul8:   stx T5
        sta T4
        lda #0
.l:     ldx T5
        beq .o
        clc
        adc T4
        dec T5
        bra .l
.o:     rts
; the Game View's RX0, RY0 (pixels from its corner), RW0 x RH0, filled with MCOL (the framebuffer: columns of 8 pixels)
fill:   lda RW0
        beq .o
        lda RH0
        beq .o
        lda #0
        sta FXI
.x:     lda FXI
        cmp RW0
        bcs .o
        clc                     ; the screen's x: VXL + RX0 + FXI
        lda VXL
        adc RX0
        sta T3
        lda #0
        adc #0
        sta T4
        clc
        lda T3
        adc FXI
        sta T3
        bcc .x0
        inc T4
.x0:    clc                     ; the screen's y: VYL + RY0
        lda VYL
        adc RY0
        sta T6
        jsr fbat                ; L32
        ldx RH0
        ldz #0
.r:     lda MCOL
        sta [L32],z
        clc
        lda L32
        adc #8
        sta L32
        bcc .r1
        inc L32+1
.r1:    dex
        bne .r
        inc FXI
        bra .x
.o:     rts
; L32 = the framebuffer at x T3 / T4, y T6: (x >> 3) x 1600 + x & 7 + y x 8
fbat:   lda T3
        sta Q0
        lda T4
        lsr a
        ror Q0
        lsr a
        ror Q0
        lsr a
        ror Q0
        lda #0
        sta Q1
        ldx #6                  ; x 64
.m6:    asl Q0
        rol Q1
        dex
        bne .m6
        lda Q0
        sta L32
        lda Q1
        sta L32+1
        asl Q0                  ; x 512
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
        asl Q0                  ; x 1024
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        lda T3
        and #7
        clc
        adc L32
        sta L32
        bcc .c
        inc L32+1
.c:     lda T6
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
        rts

; ---- Wizard Eye ----
xteye:  ldz #2
        lda [TALKW],z
        sta EYRANGE
        ldz #4
        lda [TALKW],z
        sta EYMOVES
        clc                     ; the event goes on after the op (6 bytes) when the eye is shut
        lda TPC
        adc #6
        sta EYPC
        lda TPC+1
        adc #0
        sta EYPC+1
        lda #1
        sta EYTALK
        jmp eyeopen
eyenow: lda #20
        sta EYRANGE
        lda #25
        sta EYMOVES
        lda #0
        sta EYTALK
eyeopen:
        lda PX
        sta EYFX
        sta CAMX
        lda PY
        sta EYFY
        sta CAMY
        lda #1
        sta CAMON               ; held: lit, all seen
        lda #20
        sta MODE
        jmp drawview
; a key while the eye is open (MODE 20): an arrow moves it, Escape shuts it
eyekey: cmp #27
        bne .k
        jmp eyeshut
.k:     ldx #0
        ldy #0
        cmp #157
        bne .r
        ldx #$ff
.r:     cmp #29
        bne .d
        ldx #1
.d:     cmp #17
        bne .u
        ldy #1
.u:     cmp #145
        bne .go
        ldy #$ff
.go:    stx EYDX
        sty EYDY
        txa
        ora EYDY
        bne .mv
        rts
.mv:    clc
        lda CAMX
        adc EYDX
        sta T4
        ldx MAPW+1              ; off the map: no (256 wide: any byte is on it)
        bne .xin
        cmp MAPW
        bcs .no
.xin:   lda T4
        sec
        sbc EYFX
        jsr absa
        cmp EYRANGE
        beq .xok
        bcs .no
.xok:   clc
        lda CAMY
        adc EYDY
        sta T5
        ldx MAPH+1
        bne .yin
        cmp MAPH
        bcs .no
.yin:   lda T5
        sec
        sbc EYFY
        jsr absa
        cmp EYRANGE
        beq .yok
        bcs .no
.yok:   lda T4
        sta CAMX
        lda T5
        sta CAMY
        jsr drawview
        dec EYMOVES
        beq eyeshut
.no:    rts
; the eye shut: the view back; the event on (if one opened it)
eyeshut:
        lda #0
        sta CAMON
        sta MODE
        jsr drawview
        lda EYTALK
        beq .p
        lda #0
        sta EYTALK
        lda EYPC
        sta TPC
        lda EYPC+1
        sta TPC+1
        lda #3
        sta MODE
        jmp runtalk
.p:     jmp promptline
absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts

MVMARK: .byte 0
MVAROUND: .byte 0
MVSIZE: .byte 0
MVVW:   .byte 0
MVVH:   .byte 0
MVW:    .byte 0
MVH:    .byte 0
MVK:    .byte 0
MVX0:   .byte 0
MVY0:   .byte 0
MVCX:   .byte 0
MVCY:   .byte 0
MCOL:   .byte 0
RX0:    .byte 0
RY0:    .byte 0
RW0:    .byte 0
RH0:    .byte 0
FXI:    .byte 0
Q0:     .byte 0
Q1:     .byte 0
EYRANGE: .byte 0
EYMOVES: .byte 0
EYPC:   .word 0
EYTALK: .byte 0
EYFX:   .byte 0
EYFY:   .byte 0
EYDX:   .byte 0
EYDY:   .byte 0
