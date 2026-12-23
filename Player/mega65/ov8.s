; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 8 - the HUD's live pieces (the IIgs's hudlive.s): the editor bakes the
; HUD's picture without them; the player draws every piece on the HUD itself (panel 0) - a picture, or (a Label) its words -
; as the HUD commands left it: shown or hidden, moved, another picture, other words (EXT 46 HUD 0-3). b936. (Custom panels -
; EXT 46 4-6, their pictures - with their port.) The pieces' state: the core's (LVHIDE ...).
LV_N   = 24
LV_SIZE = 50                    ; kind, panel, x, y, w, h, sprite, key, colour (words), the words (32 bytes)
        jmp liveall             ; +0 every piece on the HUD drawn
        jmp xthud               ; +3 EXT 46

; LVE = piece A's record (GAME.DAT's "live": panels (count, 12 bytes each), pieces (count, 50 bytes each))
lvload: sta LVI2
        lda #M_LIVE
        jsr part
        jsr countat             ; past the panels
        sta T3
        jsr skip2
.p:     lda T3
        beq .pd
        ldx #6
.p2:    jsr skip2
        dex
        bne .p2
        dec T3
        bra .p
.pd:    jsr countat
        sta LVN
        jsr skip2
        ldx LVI2                ; + A x 50
.s:     cpx #0
        beq .c
        clc
        lda P32
        adc #LV_SIZE
        sta P32
        bcc .s1
        inc P32+1
        bne .s1
        inc P32+2
.s1:    dex
        bra .s
.c:     ldz #0
.cl:    tza
        tax
        lda [P32],z
        sta LVE,x
        inz
        cpz #LV_SIZE
        bne .cl
        rts

; LVCX, LVCY = its place now (moved, else its own)
lvplace:
        lda LVI2
        asl a
        tax
        lda LVX,x
        ora LVX+1,x
        beq .ox
        sec
        lda LVX,x
        sbc #1
        sta LVCX
        lda LVX+1,x
        sbc #0
        sta LVCX+1
        bra .y
.ox:    lda LVE+4
        sta LVCX
        lda LVE+5
        sta LVCX+1
.y:     lda LVY,x
        beq .oy
        sec
        sbc #1
        bra .sy
.oy:    lda LVE+6
.sy:    sta LVCY
        rts

; piece LVI2 (loaded) drawn if shown (on the HUD itself, not hidden)
lvdraw: ldx LVI2
        lda LVHIDE,x
        bne .o
        lda LVE+2               ; (a panel's: with the panels' port)
        ora LVE+3
        bne .o
        jsr lvplace
        lda LVE
        cmp #2
        beq .label
        lda LVI2                ; a picture: Set HUD Piece Picture's, else its own
        asl a
        tax
        lda LVSPR,x
        ora LVSPR+1,x
        beq .own
        sec
        lda LVSPR,x
        sbc #1
        sta SPR
        lda LVSPR+1,x
        sbc #0
        sta SPR+1
        bra .s
.own:   lda LVE+12
        sta SPR
        lda LVE+13
        sta SPR+1
.s:     lda SPR
        and SPR+1
        cmp #$ff
        beq .o
        jsr sprsetup
        lda LVCX
        and #$fe
        sta X0
        lda LVCX+1
        sta X0+1
        lda LVCY
        sta Y0
        lda #0
        sta Y0+1
        sta XBEG
        sta XBEG+1
        sta YBEG
        lda #<320
        sta XEND
        lda #>320
        sta XEND+1
        lda #200
        sta YEND
        jmp blit
.o:     rts
.label: jsr lvwords             ; its words at its place, wrapped to its width, in its colour
        ldx #7
.sv:    lda TXL,x
        sta SVBOX,x
        dex
        bpl .sv
        lda PENX
        sta SVPX
        lda PENX+1
        sta SVPX+1
        lda PENY
        sta SVPY
        lda TXTCOL
        sta SVCOL
        sec
        lda LVCX
        sbc #2
        sta TXL
        lda LVCX+1
        sbc #0
        sta TXL+1
        lda LVCY
        sec
        sbc #1
        sta TYL
        lda #0
        sta TYL+1
        sta THL+1
        lda LVE+8
        sta TWL
        lda LVE+9
        sta TWL+1
        sec
        lda #200
        sbc TYL
        sta THL
        lda LVE+16              ; its colour ($FFFF: the text's)
        and LVE+17
        cmp #$ff
        beq .tc
        lda LVE+16
        and #15
        sta TXTCOL
.tc:    clc
        lda TXL
        adc #2
        sta PENX
        lda TXL+1
        adc #0
        sta PENX+1
        lda TYL
        clc
        adc #LINE_H-2
        sta PENY
        lda #<LVBUF
        sta TP32
        lda #>LVBUF
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jsr saytext
        ldx #7
.rs:    lda SVBOX,x
        sta TXL,x
        dex
        bpl .rs
        lda SVPX
        sta PENX
        lda SVPX+1
        sta PENX+1
        lda SVPY
        sta PENY
        lda SVCOL
        sta TXTCOL
        rts

; LVBUF = piece LVI2's words: Set HUD Piece Text's, else its own
lvwords:
        ldx #0
.f:     lda LVTXTOWN,x
        beq .n
        sec
        sbc #1
        cmp LVI2
        beq .set
.n:     inx
        cpx #8
        bcc .f
        ldx #0                  ; its own
.o:     lda LVE+18,x
        sta LVBUF,x
        beq .od
        inx
        cpx #31
        bcc .o
        lda #0
        sta LVBUF,x
.od:    rts
.set:   txa                     ; slot x 32
        asl a
        asl a
        asl a
        asl a
        asl a
        tax
        ldy #0
.s:     lda LVTXT,x
        sta LVBUF,y
        beq .sd
        inx
        iny
        cpy #31
        bcc .s
        lda #0
        sta LVBUF,y
.sd:    rts

; every live piece on the HUD itself drawn
liveall:
        lda #0
        jsr lvload              ; (LVN: how many)
        lda #0
        sta LVI
.m:     lda LVI
        cmp LVN
        bcs .d
        cmp #LV_N
        bcs .d
        jsr lvload
        jsr lvdraw
        inc LVI
        bra .m
.d:     rts

; EXT 46 HUD mode index ...: 0 SHOW i v (5 bytes; v 0 shown, 1 hidden, 2 toggled), 1 PICTURE i sprite (6; $FFFF its own),
; 2 TEXT i (4; LOGBUF's words), 3 MOVE i back x-formula y-formula, 4-6 panels (with their port: stepped over)
xthud:  lda #0
        sta LOGON
        ldz #2
        lda [TALKW],z
        sta LVMODE
        ldz #3
        lda [TALKW],z
        sta LVIDX
        lda LVMODE
        cmp #4
        lbcs .skip
        lda LVIDX
        cmp #LV_N
        lbcs .skip
        jsr lvload              ; (LVN)
        lda LVIDX
        cmp LVN
        lbcs .skip
        jsr lvplace             ; its old place given back first (the HUD's own picture there)
        jsr restore
        ldx LVIDX
        lda LVMODE
        bne .m1
        ldz #4                  ; SHOW
        lda [TALKW],z
        cmp #2
        bne .sv
        lda LVHIDE,x
        eor #1
        bra .sh
.sv:    cmp #1
        beq .sh
        lda #0
.sh:    sta LVHIDE,x
        lda #5
        lbra .chg
.m1:    cmp #1
        bne .m2
        txa                     ; PICTURE (+1: 0 its own)
        asl a
        tax
        ldz #4
        lda [TALKW],z
        clc
        adc #1
        sta LVSPR,x
        inz
        lda [TALKW],z
        adc #0
        sta LVSPR+1,x
        lda #6
        bra .chg
.m2:    cmp #2
        bne .m3
        jsr settext             ; TEXT
        lda #4
        bra .chg
.m3:    ldz #4                  ; MOVE back x y
        lda [TALKW],z
        sta LVBACK
        ldz #5
        jsr evalexpr
        stz LVZ
        jsr nonneg
        clc
        adc #1
        sta LVNX
        lda EXV+1
        adc #0
        sta LVNX+1
        ldz LVZ
        jsr evalexpr
        stz LVZ
        jsr nonneg
        clc
        adc #1
        sta LVNY
        lda LVIDX
        asl a
        tax
        lda LVBACK
        beq .mv
        lda #0
        sta LVX,x
        sta LVX+1,x
        ldx LVIDX
        sta LVY,x
        bra .md
.mv:    lda LVNX
        sta LVX,x
        lda LVNX+1
        sta LVX+1,x
        ldx LVIDX
        lda LVNY
        sta LVY,x
.md:    lda LVZ
.chg:   pha
        jsr liveall             ; the pieces again
        jsr drawview            ; (the view: a piece may have been over it)
        pla
        jsr tpcadd
        jmp runtalk
.skip:  lda LVMODE              ; (no such piece, or a panel's: its length)
        cmp #3
        beq .sm
        tax
        lda HLEN,x
        jsr tpcadd
        jmp runtalk
.sm:    ldz #5
        jsr skipexpr
        jsr skipexpr
        tza
        jsr tpcadd
        jmp runtalk
; EXV at least 0: A its low byte
nonneg: lda EXV+1
        bpl .o
        lda #0
        sta EXV
        sta EXV+1
.o:     lda EXV
        rts

; Set HUD Piece Text: LOGBUF's words (at most 31) are piece LVIDX's from now on (a slot of LVTXT)
settext:
        ldx #0
.f:     lda LVTXTOWN,x
        sec
        sbc #1
        cmp LVIDX
        beq .got
        inx
        cpx #8
        bcc .f
        ldx #0
.e:     lda LVTXTOWN,x
        beq .got
        inx
        cpx #8
        bcc .e
        rts                     ; (all 8 used)
.got:   lda LVIDX
        clc
        adc #1
        sta LVTXTOWN,x
        txa
        asl a
        asl a
        asl a
        asl a
        asl a
        tax
        ldy #0
.c:     cpy LOGLEN
        bcs .ce
        cpy #31
        bcs .ce
        lda LOGBUF,y
        sta LVTXT,x
        inx
        iny
        bra .c
.ce:    lda #0
        sta LVTXT,x
        rts

; the piece's rectangle (LVCX, LVCY, LVE w h) given back from the HUD's own picture: whole 8-pixel columns, one DMA each
restore:
        lda LVCX+1              ; the first column: x >> 3; the last: (x + w + 7) >> 3
        lsr a
        lda LVCX
        ror a
        lsr a
        lsr a
        sta RC0
        clc
        lda LVCX
        adc LVE+8
        sta T3
        lda LVCX+1
        adc LVE+9
        sta T4
        clc
        lda T3
        adc #7
        sta T3
        bcc .c1
        inc T4
.c1:    lsr T4
        ror T3
        lsr T4
        ror T3
        lsr T4
        ror T3
        lda T3
        cmp #41
        bcc .c2
        lda #40
.c2:    sta RC1
        lda LVE+10              ; rows: y .. y + h (at most to 200)
        clc
        adc LVCY
        bcs .h2
        cmp #201
        bcc .h1
.h2:    lda #200
.h1:    sec
        sbc LVCY
        lbcc .o
        lbeq .o
        sta RH
.col:   lda RC0
        cmp RC1
        bcs .o
        tax
        lda LVCY                ; + y x 8
        sta T3
        lda #0
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        clc
        lda COLLO,x
        adc T3
        sta DDST
        sta DSRC
        lda COLHI,x
        adc T4
        sta DDST+1
        sta DSRC+1
        lda #(FB >> 16)
        sta DDST+2
        lda #((HUDPIC >> 16) & $0f)
        sta DSRC+2
        lda #(HUDPIC >> 20)
        sta DMBS
        lda #0
        sta DMBD
        sta DCMD
        lda RH                  ; h x 8 bytes
        sta DCNT
        lda #0
        sta DCNT+1
        asl DCNT
        rol DCNT+1
        asl DCNT
        rol DCNT+1
        asl DCNT
        rol DCNT+1
        lda #6
        sta DTRANS
        jsr dmago
        inc RC0
        bra .col
.o:     rts
HUDPIC = $8140000               ; the HUD's own picture (the editor's M2Hud: the framebuffer's order)

HLEN:   .byte 5, 6, 4, 0, 5, 5, 4, 4
LVI:    .byte 0
LVI2:   .byte 0
LVN:    .byte 0
LVE:    .fill LV_SIZE
LVBUF:  .fill 32
LVCX:   .word 0
LVCY:   .byte 0
LVMODE: .byte 0
LVIDX:  .byte 0
LVBACK: .byte 0
LVZ:    .byte 0
LVNX:   .word 0
LVNY:   .byte 0
RC0:    .byte 0
RC1:    .byte 0
RH:     .byte 0
SVBOX:  .fill 8
SVPX:   .word 0
SVPY:   .byte 0
SVCOL:  .byte 0
