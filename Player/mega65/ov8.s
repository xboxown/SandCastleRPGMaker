; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 8 - the HUD's live pieces (the IIgs's hudlive.s): the editor bakes the
; HUD's picture without them; the player draws every piece on the HUD itself (panel 0) - a picture, or (a Label) its words -
; as the HUD commands left it: shown or hidden, moved, another picture, other words (EXT 46 HUD 0-3). b936. (Custom panels -
; EXT 46 4-6, their pictures - with their port.) The pieces' state: the core's (LVHIDE ...).
LV_N   = 24
LV_SIZE = 50                    ; kind, panel, x, y, w, h, sprite, key, colour (words), the words (32 bytes)
        jmp hudlive             ; +0 every piece on the HUD drawn, then the Carried Items grid
        jmp xthud               ; +3 EXT 46
        jmp invdraw             ; +6 the Carried Items grid drawn again
        jmp startdrop           ; +9 D: Drop - the grid's cursor
        jmp invkey              ; +12 a key while the grid's cursor is up (MODE 5)
        jmp gridcursor          ; +15 Tab from the map's cursor: the grid's for GVERB
        jmp wearuse             ; +18 Use on a weapon or armour (DROPREC): readied in its slot / put away
        jmp xtequip             ; +21 EXT 0 EQUIP
        jmp xtequipped          ; +24 EXT 26 EQUIPPED
        jmp xtselect            ; +27 EXT 62 SELECT
        jmp hudclock            ; +30 each game minute: the HUD's dials (compass, sun and moons) and date words (hud.s)
        jmp bagtoggle           ; +33 Use on a carried bag (DROPREC): open in the grid, or shut (verbs.s); carry set - done
        jmp liftok              ; +36 carry set: DROPREC can be carried by owner ACTGX / ACTGY (moves.s WeightCheck - b1045)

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
        lbne .o
        lda LVE+2               ; a custom panel's piece: only while it is open
        ora LVE+3
        beq .hud
        lda LVE+2
        sec
        sbc #1
        cmp PNN
        bcs .o
        jsr pnisopen
        bcc .o
.hud:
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
hudlive:
        jsr liveall
        jmp invdraw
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
        bcc .pc
        cmp #6                  ; 4 PANEL, 5 KEY: overlay 28
        bcc .m45
        bne .m6x
        lda #29                 ; 6 HUD Panel: overlay 29
        jsr ovload
        jmp OV+9
.m6x:   lbra .skip
.m45:   cmp #6
        bcs .m6
        lda #28
        jsr ovload
        jmp OV+6
.m6:    lbra .skip
.pc:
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

; ---- the HUD's live pieces (hud.s - U6GameWindow.U6Hud.cs RefreshHudClock): the dials (GAME.DAT's M_DIALS: u16, 14 bytes each -
; kind 0 the compass / 1 the sun and moons, x, y, w, h, first sprite, frames) and the date words (then u16, 6 bytes each - x, y,
; colour): "M-D-YYYY Wind:X" (Britannia's calendar: 12 months of 28 days, from 161; the wind turning every 3 hours, C calm). Drawn
; when they change. b1032. ----
hudclock:
        lda PANELVIEW           ; (the portrait view, a screen of its own: not)
        bne .no
        lda MODE
        cmp #12
        bcc .go
.no:    rts
.go:    jsr wind                ; WINDI: 0-7, 8 calm
        lda #M_DIALS
        jsr part
        ldz #0
        lda [P32],z
        cmp #9
        bcc .dn
        lda #8
.dn:    sta HDN
        lda #2
        jsr hpadd
        lda #0
        sta HI
.l:     lda HI
        cmp HDN
        bcc .one
        jmp .date
.one:   ldz #12                 ; frames
        lda [P32],z
        sta HF
        ldz #0
        lda [P32],z
        bne .sun
        lda WINDI               ; the compass: the wind's frame (calm: the first)
        cmp #8
        bcc .w
        lda #0
.w:     ldx HF                  ; x frames / 8
        jsr mul8
        lsr T4
        ror T3
        lsr T4
        ror T3
        lsr T4
        ror T3
        lda T3
        lbra .f
.sun:   lda HOUR                ; the time of day's: (hour x 60 + minute) x frames / 1440
        ldx #60
        jsr mul8
        clc
        lda T3
        adc MINUTE
        sta T3
        bcc .s1
        inc T4
.s1:    lda T3                  ; x frames (16 x 8)
        sta MA
        lda T4
        sta MA+1
        lda #0
        sta MR
        sta MR+1
        sta MR+2
        ldx HF
.m:     cpx #0
        beq .md
        clc
        lda MR
        adc MA
        sta MR
        lda MR+1
        adc MA+1
        sta MR+1
        bcc .m2
        inc MR+2
.m2:    dex
        bra .m
.md:    ldx #0                  ; / 1440
.dv:    lda MR+2
        bne .sb
        lda MR+1
        cmp #>1440
        bcc .dd
        bne .sb
        lda MR
        cmp #<1440
        bcc .dd
.sb:    sec
        lda MR
        sbc #<1440
        sta MR
        lda MR+1
        sbc #>1440
        sta MR+1
        lda MR+2
        sbc #0
        sta MR+2
        inx
        bra .dv
.dd:    txa
.f:     cmp HF
        bcc .fr
        lda HF
        sec
        sbc #1
.fr:    ldx HI
        cmp HLAST,x
        lbeq .n
        sta HLAST,x
        ldz #10                 ; its sprite: first + frame
        clc
        adc [P32],z
        sta SPR
        inz
        lda [P32],z
        adc #0
        sta SPR+1
        ldz #2                  ; its place (the HUD's picture under it again first)
        lda [P32],z
        sta LVCX
        sta X0
        inz
        lda [P32],z
        sta LVCX+1
        sta X0+1
        ldz #4
        lda [P32],z
        sta LVCY
        sta Y0
        lda #0
        sta Y0+1
        ldz #6
        lda [P32],z
        sta LVE+8
        inz
        lda [P32],z
        sta LVE+9
        ldz #8
        lda [P32],z
        sta LVE+10
        lda P32
        pha
        lda P32+1
        pha
        lda P32+2
        pha
        jsr restore
        jsr sprsetup
        lda #0
        sta XBEG
        sta XBEG+1
        sta YBEG
        lda #<320
        sta XEND
        lda #>320
        sta XEND+1
        lda #200
        sta YEND
        jsr blit
        pla
        sta P32+2
        pla
        sta P32+1
        pla
        sta P32
.n:     lda #14
        jsr hpadd
        inc HI
        jmp .l
.date:  ldz #0                  ; the date words' places (after the dials)
        lda [P32],z
        sta HDN
        lbeq .o
        lda DAY                 ; changed? (the hour is enough: the wind turns by the hour)
        eor HOUR
        cmp DLAST
        bne .new
        lda DAY+1
        cmp DLAST+1
        lbeq .o
.new:   lda DAY
        eor HOUR
        sta DLAST
        lda DAY+1
        sta DLAST+1
        lda #2
        jsr hpadd
        jsr datewords
        lda #0
        sta HI
.dl:    lda HI
        cmp HDN
        bcs .o
        ldz #0
        lda [P32],z
        sta LVCX
        sta WTX
        inz
        lda [P32],z
        sta LVCX+1
        sta WTX+1
        ldz #2
        lda [P32],z
        sta LVCY
        lda #<120
        sta LVE+8
        lda #0
        sta LVE+9
        lda #10
        sta LVE+10
        ldz #4
        lda [P32],z
        sta WTCOL
        inz
        lda [P32],z
        sta WTCOL+1
        lda P32
        pha
        lda P32+1
        pha
        lda P32+2
        pha
        jsr restore
        jsr wtext               ; LVBUF at WTX, LVCY in WTCOL (as the Weights piece)
        pla
        sta P32+2
        pla
        sta P32+1
        pla
        sta P32
        lda #6
        jsr hpadd
        inc HI
        bra .dl
.o:     rts
; LVBUF's words at WTX, LVCY + 8 in WTCOL ($FFFF: the text's colour)
wtext:  lda TXTCOL
        sta WTSV
        lda WTCOL+1
        cmp #$ff
        beq .tc
        lda WTCOL
        and #15
        sta TXTCOL
.tc:    lda TXTCOL
        jsr setcolor
        lda PENX
        pha
        lda PENX+1
        pha
        lda PENY
        pha
        lda WTX
        sta PENX
        lda WTX+1
        sta PENX+1
        lda LVCY
        clc
        adc #8
        sta PENY
        ldx #0
.dr:    lda LVBUF,x
        beq .dd
        phx
        jsr drawch
        plx
        inx
        bra .dr
.dd:    pla
        sta PENY
        pla
        sta PENX+1
        pla
        sta PENX
        lda WTSV
        sta TXTCOL
        jmp setcolor
hpadd:  clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts
; T3 / T4 = A x X
mul8:   sta T5
        stx T6
        lda #0
        sta T3
        sta T4
        ldx #8
.l:     lsr T6
        bcc .s
        clc
        lda T3
        adc T5
        sta T3
        bcc .s
        inc T4
.s:     asl T5
        bcc .s2
        inc T4                  ; (the high part carried: small numbers here)
.s2:    dex
        bne .l
        rts
; LVBUF = "M-D-YYYY Wind:X"
datewords:
        lda DAY                 ; the day of the month: day mod 28 + 1; the month: day / 28 mod 12 + 1; the year: 161 + day / 336
        sta EXA
        lda DAY+1
        sta EXA+1
        lda #28
        jsr divw                ; EXA quotient, T7 remainder
        lda T7
        clc
        adc #1
        sta HDAY
        lda EXA
        sta T3
        lda EXA+1
        sta T4
.m12:   lda T4                  ; (quotient mod 12)
        bne .ms
        lda T3
        cmp #12
        bcc .mo
.ms:    sec
        lda T3
        sbc #12
        sta T3
        bcs .m12
        dec T4
        bra .m12
.mo:    clc
        adc #1
        sta HMON
        lda DAY
        sta EXA
        lda DAY+1
        sta EXA+1
        lda #0
        sta DVH
        jsr div336
        clc
        lda EXA
        adc #161
        sta HYR
        lda EXA+1
        adc #0
        sta HYR+1
        ldx #0
        lda HMON
        jsr num2
        lda #'-'
        sta LVBUF,x
        inx
        lda HDAY
        jsr num2
        lda #'-'
        sta LVBUF,x
        inx
        lda HYR
        sta EXA
        lda HYR+1
        sta EXA+1
        stx WTXX
        ldx #0
        jsr decimal
        ldx WTXX
        lda HYR+1               ; four figures
        bne .y4
        lda HYR
        cmp #100
        bcs .y3
        lda #'0'
        sta LVBUF,x
        inx
.y3:    lda #'0'
        sta LVBUF,x
        inx
.y4:    ldy #0
.yc:    lda NUMBUF,y
        beq .wn
        sta LVBUF,x
        inx
        iny
        bra .yc
.wn:    ldy #0                  ; " Wind:"
.ww:    lda WINDW,y
        beq .wx
        sta LVBUF,x
        inx
        iny
        bra .ww
.wx:    lda WINDI
        asl a
        tay
        lda WINDN,y
        sta LVBUF,x
        inx
        lda WINDN+1,y
        beq .e
        sta LVBUF,x
        inx
.e:     lda #0
        sta LVBUF,x
        rts
num2:   stx WTXX
        sta EXA
        lda #0
        sta EXA+1
        ldx #0
        jsr decimal
        ldx WTXX
        ldy #0
.c:     lda NUMBUF,y
        beq .o
        sta LVBUF,x
        inx
        iny
        bra .c
.o:     rts
; EXA / A (8 bits): EXA quotient, T7 remainder
divw:   sta T5
        lda #0
        sta T7
        ldx #16
.l:     asl EXA
        rol EXA+1
        rol T7
        lda T7
        cmp T5
        bcc .n
        sbc T5
        sta T7
        inc EXA
.n:     dex
        bne .l
        rts
; EXA / 336
div336: lda #0
        sta T3
        sta T4
        ldx #16
.l:     asl EXA
        rol EXA+1
        rol T3
        rol T4
        lda T4
        cmp #>336
        bcc .n
        bne .s
        lda T3
        cmp #<336
        bcc .n
.s:     sec
        lda T3
        sbc #<336
        sta T3
        lda T4
        sbc #>336
        sta T4
        inc EXA
.n:     dex
        bne .l
        rts
; WINDI = the wind now: Set Wind's while it blows; else ((day x 24 + hour) / 3 x $9E3779B1) >> 24 mod 10 - 0 calm (8), else mod 8
wind:   lda WINDDIR
        cmp #$ff
        beq .own
        sta WINDI
        rts
.own:   lda DAY                 ; day x 24 + hour
        sta T3
        lda DAY+1
        sta T4
        ldx #3                  ; x 8
.m8:    asl T3
        rol T4
        dex
        bne .m8
        lda T3
        sta T5
        lda T4
        sta T6
        asl T3                  ; x 16
        rol T4
        clc
        lda T3
        adc T5
        sta EXA
        lda T4
        adc T6
        sta EXA+1
        clc
        lda EXA
        adc HOUR
        sta EXA
        bcc .h
        inc EXA+1
.h:     lda #3
        jsr divw                ; EXA = q
        lda EXA                 ; the top byte of q x $9E3779B1: (q x $79B1) >> 16 + (q x $9E37) low 16 - its high byte
        sta MA
        lda EXA+1
        sta MA+1
        lda #<$79b1
        ldx #>$79b1
        jsr mul16               ; MR (4 bytes)
        lda MR+2
        sta T5
        lda MR+3
        sta T6
        lda #<$9e37
        ldx #>$9e37
        jsr mul16
        clc
        lda MR
        adc T5
        lda MR+1
        adc T6
        ldx #0                  ; mod 10
.d:     cmp #10
        bcc .r
        sbc #10
        bra .d
.r:     cmp #0
        bne .w
        lda #8
        sta WINDI
        rts
.w:     and #7
        sta WINDI
        rts
; MR (4 bytes) = MA (16) x A / X (16)
mul16:  sta MB
        stx MB+1
        lda #0
        sta MR
        sta MR+1
        sta MR+2
        sta MR+3
        lda MA
        sta MC
        lda MA+1
        sta MC+1
        lda #0
        sta MC+2
        sta MC+3
        ldx #16
.l:     lsr MB+1
        ror MB
        bcc .s
        clc
        lda MR
        adc MC
        sta MR
        lda MR+1
        adc MC+1
        sta MR+1
        lda MR+2
        adc MC+2
        sta MR+2
        lda MR+3
        adc MC+3
        sta MR+3
.s:     asl MC
        rol MC+1
        rol MC+2
        rol MC+3
        dex
        bne .l
        rts
HDN:    .byte 0
HI:     .byte 0
HF:     .byte 0
HLAST:  .byte $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff
DLAST:  .word $ffff
WINDI:  .byte 0
HDAY:   .byte 0
HMON:   .byte 0
HYR:    .word 0
DVH:    .byte 0
MA:     .word 0
MB:     .word 0
MC:     .fill 4
MR:     .fill 4
WINDW:  .text " Wind:"
        .byte 0
WINDN:  .text "N"
        .byte 0
        .text "NE"
        .text "E"
        .byte 0
        .text "SE"
        .text "S"
        .byte 0
        .text "SW"
        .text "W"
        .byte 0
        .text "NW"
        .text "C"
        .byte 0

; ---- weights (the IIgs's weights.s, moves.s - U6GameWindow.Weight.cs): by name, in tenths of a stone (GAME.DAT's after the
; wrapping maps: u16 count, each name, tenths, bag - a bag that weighs only itself); the Avatar's E (worn and held - at most his
; Strength: more can't be readied, "Too heavy!") and I (everything he carries - at most 2 x Strength). b1012.
invdraw:
        jsr ownerrec            ; (the shown member's - owner.s)
        jsr invgrid
        jmp drawweights
; A / X = the weight of the name A / X (tenths; 0 not known), WTBAG = 1 a bag that weighs only itself
namewt: sta WTNM
        stx WTNM+1
        lda #0
        sta WTBAG
        lda #M_WRAPS
        jsr part
        ldz #0                  ; past the wraps (2 bytes each)
        lda [P32],z
        asl a
        clc
        adc #2
        sta T3
        lda #0
        adc #0
        sta T4
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .c
        inc P32+2
.c:     ldz #0
        lda [P32],z
        sta WTN
        inz
        lda [P32],z
        sta WTN+1
        lda #2
        jsr wtadv
.l:     lda WTN
        ora WTN+1
        beq .none
        ldz #0
        lda [P32],z
        cmp WTNM
        bne .n
        inz
        lda [P32],z
        cmp WTNM+1
        bne .n
        ldz #4
        lda [P32],z
        sta WTBAG
        ldz #3
        lda [P32],z
        tax
        dez
        lda [P32],z
        rts
.n:     lda #6
        jsr wtadv
        lda WTN
        bne .d
        dec WTN+1
.d:     dec WTN
        bra .l
.none:  lda #0
        tax
        rts
wtadv:  clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts
; WTE = what the Avatar wears and holds (carried, not in a bag, a slot in the flags' top bits, his), WTSKIP not counted
worntenths:
        lda #0
        sta WTE
        sta WTE+1
        jsr wobjs0
.l:     lda CNT
        ora CNT+1
        beq .d
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        lda [Q32],z
        and #$f0
        beq .n
        ldz #14                 ; the shown member's (CUROWNER - owner.s)
        lda [Q32],z
        cmp CUROWNER
        bne .n
        inz
        lda [Q32],z
        cmp CUROWNER+1
        bne .n
        ldx #3                  ; (not the one being readied)
.s:     lda Q32,x
        cmp WTSKIP,x
        bne .add
        dex
        bpl .s
        bra .n
.add:   jsr wtq
        clc
        adc WTE
        sta WTE
        txa
        adc WTE+1
        sta WTE+1
.n:     jsr wobjnext
        bra .l
.d:     rts
; A / X = Q32's weight (its name's x its count), Q32 / CNT kept
wtq:    lda Q32
        pha
        lda Q32+1
        pha
        lda Q32+2
        pha
        lda Q32+3
        pha
        lda CNT
        pha
        lda CNT+1
        pha
        ldz #8
        lda [Q32],z
        pha
        inz
        lda [Q32],z
        tax
        pla
        jsr namewt
        sta WTW
        stx WTW+1
        pla
        sta CNT+1
        pla
        sta CNT
        pla
        sta Q32+3
        pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
        lda WTW
        ldx WTW+1
        rts
; WTI = everything the Avatar carries (at any depth, not inside a bag that weighs only itself)
carriedtenths:
        lda #0
        sta WTI
        sta WTI+1
        jsr wobjs0
.l:     lda CNT
        ora CNT+1
        bne .one
        rts
.one:   ldz #6
        lda [Q32],z
        and #32
        bne .n
        ldx #3
.k:     lda Q32,x
        sta WTUP,x
        sta WTME,x
        dex
        bpl .k
        lda #12
        sta WTDEP
.up:    ldz #7                  ; inside: up to its container
        lda [WTUP],z
        and #1
        beq .top
        ldz #14
        lda [WTUP],z
        sta T5
        inz
        lda [WTUP],z
        sta T6
        jsr wobjat              ; WTUP = it
        ldz #8                  ; a bag that weighs only itself: not counted
        lda [WTUP],z
        pha
        inz
        lda [WTUP],z
        tax
        pla
        jsr namewt
        lda WTBAG
        bne .n
        dec WTDEP
        bne .up
        bra .n
.top:   ldz #6
        lda [WTUP],z
        and #64
        beq .n
        ldz #14                 ; the shown member's (CUROWNER - owner.s)
        lda [WTUP],z
        cmp CUROWNER
        bne .n
        inz
        lda [WTUP],z
        cmp CUROWNER+1
        bne .n
        jsr wtq
        clc
        adc WTI
        sta WTI
        txa
        adc WTI+1
        sta WTI+1
.n:     jsr wobjnext
        lbra .l
; carry set: everything the owner (ACTGX / ACTGY: $FFFF the Avatar - only he is weighed here) would carry with DROPREC (and
; what is in it) no more than 2 x his Strength (tenths: x 20); too much: "Too heavy!" told, carry clear
liftok: lda ACTGX
        and ACTGY
        cmp #$ff
        beq .av
        sec
        rts
.av:    lda CUROWNER
        pha
        lda CUROWNER+1
        pha
        lda #$ff
        sta CUROWNER
        sta CUROWNER+1
        jsr carriedtenths
        pla
        sta CUROWNER+1
        pla
        sta CUROWNER
        ldx #3                  ; + the thing
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        jsr lfadd
        jsr qtyidx              ; + what is in it (its number: X low, A high)
        stx LFN
        sta LFN+1
        jsr wobjs0
.l:     lda CNT
        ora CNT+1
        beq .cmp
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
        cmp LFN
        bne .n
        inz
        lda [Q32],z
        cmp LFN+1
        bne .n
        jsr lfadd
.n:     jsr wobjnext
        bra .l
.cmp:   lda AVREC+20            ; his Strength x 20
        sta T3
        lda #0
        sta T4
        asl T3                  ; x 4
        rol T4
        asl T3
        rol T4
        lda T3
        sta T5
        lda T4
        sta T6
        asl T3                  ; x 16
        rol T4
        asl T3
        rol T4
        clc
        lda T3
        adc T5
        sta T3
        lda T4
        adc T6
        sta T4
        lda WTI+1
        cmp T4
        bcc .ok
        bne .heavy
        lda T3
        cmp WTI
        bcs .ok
.heavy: lda #84                 ; Too heavy!
        ldx #0
        jsr format
        clc
        rts
.ok:    sec
        rts
lfadd:  jsr wtq
        clc
        adc WTI
        sta WTI
        txa
        adc WTI+1
        sta WTI+1
        rts
LFN:    .word 0
; WTUP = object T5 / T6
wobjat: lda T5
        sta T3
        lda T6
        sta T4
        ldx #4
.m:     asl T3
        rol T4
        dex
        bne .m
        clc
        lda OBJS
        adc T3
        sta WTUP
        lda OBJS+1
        adc T4
        sta WTUP+1
        lda OBJS+2
        adc #0
        sta WTUP+2
        lda OBJS+3
        sta WTUP+3
        rts
wobjs0: ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
wobjnext:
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
; carry set: readying DROPREC keeps the Avatar's worn weight within his Strength; else "Too heavy!" told, carry clear
wearok: ldx #3
.c:     lda DROPREC,x
        sta WTSKIP,x
        sta Q32,x
        dex
        bpl .c
        jsr worntenths
        jsr wtq
        clc
        adc WTE
        sta WTE
        txa
        adc WTE+1
        sta WTE+1
        jsr ownerrec            ; their most: Strength x 10
        ldz #C_STR
        lda [GR32],z
        jsr tenths
        lda #$ff
        sta WTSKIP
        sta WTSKIP+1
        sta WTSKIP+2
        sta WTSKIP+3
        lda WTE+1
        cmp T4
        bcc .ok
        bne .heavy
        lda T3
        cmp WTE
        bcs .ok
.heavy: lda #84                 ; Too heavy!
        ldx #0
        jsr format
        clc
        rts
.ok:    sec
        rts
; A = the shown member's Strength (X kept)
wstr:   phx
        jsr ownerrec
        plx
        ldz #C_STR
        lda [GR32],z
        rts
; T3 / T4 = A x 10
tenths: sta T3
        lda #0
        sta T4
        asl T3
        rol T4
        lda T3
        sta T5
        lda T4
        sta T6
        asl T3
        rol T4
        asl T3
        rol T4
        clc
        lda T3
        adc T5
        sta T3
        lda T4
        adc T6
        sta T4
        rts
; the Weights piece (GAME.DAT's: x - $FFFF none -, y, w, h, colour, its words: \1 E, \2 E's most, \3 I, \4 I's most)
drawweights:
        lda PANELVIEW
        beq .iv
        rts
.iv:    lda #M_WEIGHTS
        jsr part
        ldz #1
        lda [P32],z
        cmp #$ff
        bne .some
        rts
.some:  ldz #0                  ; its rectangle (as a live piece's: LVCX, LVCY, LVE+8 w, +10 h)
        lda [P32],z
        sta LVCX
        sta WTX
        inz
        lda [P32],z
        sta LVCX+1
        sta WTX+1
        inz
        lda [P32],z
        sta LVCY
        ldz #4
        lda [P32],z
        sta LVE+8
        inz
        lda [P32],z
        sta LVE+9
        inz
        lda [P32],z
        sta LVE+10
        ldz #8
        lda [P32],z
        sta WTCOL
        inz
        lda [P32],z
        sta WTCOL+1
        ldz #11                 ; its words (a length byte at 10)
        ldx #0
.cp:    lda [P32],z
        sta WTPAT,x
        beq .cd
        inz
        inx
        cpx #41
        bcc .cp
        lda #0
        sta WTPAT,x
.cd:    jsr restore
        jsr worntenths          ; E, I
        jsr carriedtenths
        ldx #0                  ; the words into LVBUF
        ldy #0
.c:     lda WTPAT,y
        beq .end
        iny
        cmp #5
        bcs .lit
        phy
        cmp #1
        bne .c2
        lda WTE
        ldy WTE+1
        bra .num
.c2:    cmp #2
        bne .c3
        jsr wstr
        stx WTXX
        jsr tenths
        ldx WTXX
        lda T3
        ldy T4
        bra .num
.c3:    cmp #3
        bne .c4
        lda WTI
        ldy WTI+1
        bra .num
.c4:    jsr wstr                ; 2 x Strength
        asl a
        stx WTXX
        jsr tenths
        ldx WTXX
        lda T3
        ldy T4
.num:   jsr wtnum
        ply
        bra .c
.lit:   sta LVBUF,x
        inx
        cpx #60
        bcc .c
.end:   lda #0
        sta LVBUF,x
        lda TXTCOL              ; drawn in its colour
        sta WTSV
        lda WTCOL+1
        cmp #$ff
        beq .tc
        lda WTCOL
        and #15
        sta TXTCOL
.tc:    lda TXTCOL
        jsr setcolor
        lda PENX
        pha
        lda PENX+1
        pha
        lda PENY
        pha
        lda WTX
        sta PENX
        lda WTX+1
        sta PENX+1
        lda LVCY
        clc
        adc #8
        sta PENY
        ldx #0
.dr:    lda LVBUF,x
        beq .dd
        phx
        jsr drawch
        plx
        inx
        bra .dr
.dd:    pla
        sta PENY
        pla
        sta PENX+1
        pla
        sta PENX
        lda WTSV
        sta TXTCOL
        jmp setcolor
; A (low) Y (high) tenths of a stone, X LVBUF's place: as stones - "12", or "0.5"; X past it
wtnum:  sta WTQ
        sty WTQ+1
        lda #0
        sta WTS
        sta WTS+1
.d:     lda WTQ+1
        bne .sub
        lda WTQ
        cmp #10
        bcc .r
.sub:   sec
        lda WTQ
        sbc #10
        sta WTQ
        lda WTQ+1
        sbc #0
        sta WTQ+1
        inc WTS
        bne .d
        inc WTS+1
        bra .d
.r:     stx WTXX
        lda WTS
        sta EXA
        lda WTS+1
        sta EXA+1
        ldx #0
        jsr decimal             ; NUMBUF
        ldx WTXX
        ldy #0
.cn:    lda NUMBUF,y
        beq .cd
        sta LVBUF,x
        inx
        iny
        bra .cn
.cd:    lda WTQ
        beq .o
        lda #'.'
        sta LVBUF,x
        inx
        lda WTQ
        ora #'0'
        sta LVBUF,x
        inx
.o:     rts
WTUP   = $b0                    ; (a thing's container, up the chain)
WTNM:   .word 0
WTN:    .word 0
WTBAG:  .byte 0
WTW:    .word 0
WTE:    .word 0
WTI:    .word 0
WTQ:    .word 0
WTS:    .word 0
WTX:    .word 0
WTXX:   .byte 0
WTCOL:  .word 0
WTSV:   .byte 0
WTDEP:  .byte 0
WTSKIP: .byte $ff, $ff, $ff, $ff
WTME:   .fill 4
WTPAT:  .fill 42

; ---- the Carried Items grid (inventory.s RefreshInventory): its cells back to the HUD's picture, then each thing the Avatar
; carries (carried, not gone, not inside, its owner the Avatar) - its icon centred in the next cell, across then down.
; (Fixed cells, worn things' slots, stacks' counts, an open bag, the grid's cursor: with their ports.) b947.
invgrid:
        lda PANELVIEW           ; the portrait view: not drawn (inventory.s)
        beq .iv
        rts
.iv:    lda #<(INFO+1050)
        sta P32
        lda #>(INFO+1050)
        sta P32+1
        lda #((INFO >> 16) & 255)
        sta P32+2
        lda #(INFO >> 24)
        sta P32+3
        ldz #0
        lda [P32],z
        sta IGX
        inz
        lda [P32],z
        sta IGX+1
        ldz #2
        lda [P32],z
        sta IGY
        ldz #4
        lda [P32],z
        sta IGC
        ldz #6
        lda [P32],z
        sta IGR
        ldz #8
        lda [P32],z
        sta IGCELL
        lda IGC
        bne .on
        rts
.on:    lda #0                  ; how many cells (64 at most)
        ldx IGR
.mx:    clc
        adc IGC
        dex
        bne .mx
        cmp #65
        bcc .m2
        lda #64
.m2:    sta IGMAX
        lda #0                  ; its size: columns x cell, rows x cell
        sta IGW
        sta IGW+1
        ldx IGC
.w:     clc
        lda IGW
        adc IGCELL
        sta IGW
        bcc .w1
        inc IGW+1
.w1:    dex
        bne .w
        lda #0
        sta IGH
        ldx IGR
.h:     clc
        lda IGH
        adc IGCELL
        sta IGH
        dex
        bne .h
        lda HASHUD              ; its cells as the HUD has them
        beq .things
        lda #0
        sta IY
.ry:    lda #0
        sta IX
        sta IX+1
.rx:    clc
        lda IGX
        adc IX
        sta XX
        lda IGX+1
        adc IX+1
        sta XX+1
        clc
        lda IGY
        adc IY
        sta YY
        jsr hudpix
        inc IX
        bne .rx1
        inc IX+1
.rx1:   lda IX
        cmp IGW
        bne .rx
        lda IX+1
        cmp IGW+1
        bne .rx
        inc IY
        lda IY
        cmp IGH
        bne .ry
.things:
        lda #0
        sta ICOL
        lda IGX
        sta CX
        lda IGX+1
        sta CX+1
        lda IGY
        sta CY
        lda #0
        sta ICELLS
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta ICNT
        lda OBJN+1
        sta ICNT+1
.l:     lda ICNT
        ora ICNT+1
        bne .one
        jmp showworn
.one:   jsr listed              ; in the grid: carried loose by the shown member, or in the open bag
        bcc .n
        jsr cellthing
        inc ICELLS
        lda ICELLS
        cmp IGMAX
        beq .x
        inc ICOL                ; the next cell: across, then down
        lda ICOL
        cmp IGC
        bne .ac
        lda #0
        sta ICOL
        lda IGX
        sta CX
        lda IGX+1
        sta CX+1
        clc
        lda CY
        adc IGCELL
        sta CY
        bra .n
.ac:    clc
        lda CX
        adc IGCELL
        sta CX
        bcc .n
        inc CX+1
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda ICNT
        bne .d
        dec ICNT+1
.d:     dec ICNT
        lbra .l
.x:     jmp showworn

; Q32's icon in the cell at CX, CY (centred, clipped to the grid)
cellthing:
        ldz #12
        lda [Q32],z
        sta SPR
        inz
        lda [Q32],z
        sta SPR+1
        and SPR
        cmp #$ff
        bne .go
        rts
.go:    ldx #3                  ; (Q32 kept: sprsetup's pointers are others)
.k:     lda Q32,x
        sta IQ,x
        dex
        bpl .k
        jsr sprsetup
        lda IGCELL              ; x = CX + (cell - SW) / 2
        sec
        sbc SW
        bcs .xp
        lda #0
.xp:    lsr a
        clc
        adc CX
        sta X0
        lda CX+1
        adc #0
        sta X0+1
        lda IGCELL
        sec
        sbc SH
        bcs .yp
        lda #0
.yp:    lsr a
        clc
        adc CY
        sta Y0
        lda #0
        adc #0
        sta Y0+1
        lda IGX
        sta XBEG
        lda IGX+1
        sta XBEG+1
        clc
        lda IGX
        adc IGW
        sta XEND
        lda IGX+1
        adc IGW+1
        sta XEND+1
        lda IGY
        sta YBEG
        clc
        adc IGH
        sta YEND
        jsr blit
        ldx #3
.r:     lda IQ,x
        sta Q32,x
        dex
        bpl .r
        lda CX                  ; a stack: how many under it (qty.s QtyDrawGrid)
        sta QDX
        lda CX+1
        sta QDX+1
        lda CY
        sta QDY
        lda IGCELL
        sta QDC
        jsr qtydigits
        rts

; the HUD picture's pixel at XX, YY put back on the screen (the same place in HUDFB as in FB - plot's sums)
hudpix: lda XX+1
        lsr a
        lda XX
        ror a
        lsr a
        lsr a
        tax
        lda YY
        sta T3
        lda #0
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        lda XX
        and #7
        clc
        adc T3
        sta T3
        bcc .a
        inc T4
.a:     clc
        lda COLLO,x
        adc T3
        sta L32
        sta S32
        lda COLHI,x
        adc T4
        sta L32+1
        sta S32+1
        lda #(FB >> 16)
        sta L32+2
        lda #0
        sta L32+3
        lda #((HUDFB >> 16) & 255)
        sta S32+2
        lda #(HUDFB >> 24)
        sta S32+3
        ldz #0
        lda [S32],z
        sta [L32],z
        rts

; ---- Drop (inventory.s StartDrop / InvKey): "Drop-", the grid's cursor on its first cell (nothing carried: "nothing");
; the cursor keys across and down the cells, Return / Space picks: its name, "Where?" and the map's cursor (overlay 6 -
; Drop's pick there); Escape gives up.
VERB_DROP = 5
startdrop:
        lda #15                 ; Drop-
        ldx #0
        jsr printsaid
        lda #'-'
        jsr drawch
        jsr invdraw
        lda ICELLS
        bne .some
        lda #5                  ; nothing
        ldx #0
        jsr printsaid
        jmp promptline
.some:  lda #VERB_DROP
        sta GVERB
gridcursor:
        lda #0
        sta INVSEL
        lda #5
        sta MODE
        jsr invdraw
        jmp invcursor

invkey: cmp #27
        beq .esc
        cmp #3
        bne .k1
.esc:   lda GVERB               ; Select Item: "" and -1
        cmp #VERB_SELECT
        bne .esc2
        jmp selectnone
.esc2:  lda OPENBAG+1             ; an open bag: shut first (the member's things again)
        cmp #$ff
        beq .esc3
        lda #$ff
        sta OPENBAG
        sta OPENBAG+1
        lda #0
        sta INVSEL
        jsr invdraw
        jmp invcursor
.esc3:  lda #0
        sta MODE
        jsr invdraw
        jmp promptline
.k1:    cmp #9                  ; Tab: the map's cursor again (not for Drop)
        bne .k2
        lda GVERB
        cmp #VERB_DROP
        beq .o
        lda #0
        sta MODE
        jsr invdraw
        lda GVERB
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #6
        jmp ovcall
.k2:    cmp #13
        beq .pick
        cmp #' '
        beq .pick
        ldx IGC                 ; down / up: a row; right / left: a cell
        cmp #17
        beq .add
        cmp #145
        beq .sub
        ldx #1
        cmp #29
        beq .add
        cmp #157
        beq .sub
        rts
.add:   stx T3
        clc
        lda INVSEL
        adc T3
        cmp ALLMAX
        bcs .o
        sta INVSEL
        bra .draw
.sub:   stx T3
        sec
        lda INVSEL
        sbc T3
        bcc .o
        sta INVSEL
.draw:  jsr invdraw
        jmp invcursor
.o:     rts
.pick:  lda INVSEL              ; a body slot: its worn thing
        cmp IGMAX
        bcc .cell
        sec
        sbc IGMAX
        jsr wornat
        bcs .has2
        bra .empty
.cell:  lda INVSEL              ; the thing in that cell: the INVSEL-th carried one
        cmp ICELLS
        bcc .has
.empty:
        lda GVERB
        cmp #VERB_SELECT
        bne .em2
        jmp selectnone
.em2:   cmp #VERB_DROP
        beq .o
        lda #0                  ; Look / Use / Move on an empty cell: nothing
        sta MODE
        jsr invdraw
        lda #5
        ldx #0
        jsr printsaid
        jsr newline
        lda #9
        ldx #0
        jsr format
        jmp promptline
.has:   jsr nthcarried
.has2:  lda GVERB
        cmp #VERB_SELECT
        bne .hs
        jmp selectpicked
.hs:    lda GVERB
        cmp #VERB_DROP
        beq .drop
        ldx #3                  ; Look / Use / Move: overlay 6's
.g:     lda Q32,x
        sta DROPREC,x
        dex
        bpl .g
        lda #0
        sta MODE
        jsr invdraw
        lda GVERB
        sta OVA
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #6
        jmp ovcall
.drop:
        ldx #3
.c:     lda Q32,x
        sta DROPREC,x
        dex
        bpl .c
        lda #0
        sta MODE
        jsr invdraw
        lda #<(OV+9)            ; its name; a stack: "How many?" - then "Where?" (overlay 54)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #54
        jmp ovcall

; Q32 = the A-th thing the Avatar carries (the grid's order)
; carry set: Q32 is in the grid (inventory.s Listed) - the open bag's: in it (not gone, inside, its bag OPENBAG); else carried
; loose by the shown member (carried, not gone, not in a bag, not worn - CUROWNER)
listed: ldz #6
        lda OPENBAG+1
        cmp #$ff
        beq .pack
        lda [Q32],z
        and #32
        bne .no
        inz
        lda [Q32],z
        and #1
        beq .no
        ldz #14
        lda [Q32],z
        cmp OPENBAG
        bne .no
        inz
        lda [Q32],z
        cmp OPENBAG+1
        bne .no
        sec
        rts
.pack:  lda [Q32],z
        and #96
        cmp #64
        bne .no
        inz
        lda [Q32],z
        and #$f1
        bne .no
        ldz #14
        lda [Q32],z
        cmp CUROWNER
        bne .no
        inz
        lda [Q32],z
        cmp CUROWNER+1
        bne .no
        sec
        rts
.no:    clc
        rts
; Use on DROPREC: a carried bag (flags 128) - open in the grid (its number in OPENBAG), the open one shut; locked: "Locked."
bagtoggle:
        ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        ldz #6
        lda [Q32],z
        and #128
        bne .bag
        clc
        rts
.bag:   lda [Q32],z
        and #8
        beq .op
        lda #14                 ; Locked.
        ldx #0
        jsr format
        bra .d
.op:    jsr qtyidx              ; its number (X low, A high)
        cpx OPENBAG
        bne .set
        cmp OPENBAG+1
        bne .set
        lda #$ff
        tax
.set:   stx OPENBAG
        sta OPENBAG+1
        lda #0
        sta INVSEL
.d:     jsr invdraw
        jsr promptline
        sec
        rts
OPENBAG: .word $ffff

nthcarried:
        sta T5
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
.l:     jsr listed
        bcc .n
        lda T5
        beq .x
        dec T5
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .l
        inc Q32+1
        bne .l
        inc Q32+2
        bra .l
.x:     rts

; a frame round the picked cell in the keyword colour
invcursor:
        lda INVSEL              ; a body slot: its place
        cmp IGMAX
        bcc .cell
        sec
        sbc IGMAX
        jsr slotxy
        jmp .cy2
.cell:  lda INVSEL              ; its corner: column, row
        ldx #0
.d:     cmp IGC
        bcc .r
        sec
        sbc IGC
        inx
        bra .d
.r:     stx T5
        tax
        lda IGX
        sta CX
        lda IGX+1
        sta CX+1
        cpx #0
        beq .cy
.cx:    clc
        lda CX
        adc IGCELL
        sta CX
        bcc .cx1
        inc CX+1
.cx1:   dex
        bne .cx
.cy:    lda IGY
        ldx T5
        beq .cy3
.cy1:   clc
        adc IGCELL
        dex
        bne .cy1
.cy3:   sta CY
.cy2:   lda KWCOL
        cmp #16
        bcc .km
        lda #1
        bra .kp
.km:    tax
        lda COLMAP,x
.kp:    sta PIX
        lda #0
        sta IX
.h:     clc                     ; top and bottom
        lda CX
        adc IX
        sta XX
        lda CX+1
        adc #0
        sta XX+1
        lda CY
        sta YY
        jsr plot
        clc
        lda CY
        adc IGCELL
        sec
        sbc #1
        sta YY
        jsr plot
        inc IX
        lda IX
        cmp IGCELL
        bne .h
        lda #0
        sta IX
.v:     clc                     ; left and right
        lda CY
        adc IX
        sta YY
        lda CX
        sta XX
        lda CX+1
        sta XX+1
        jsr plot
        clc
        lda CX
        adc IGCELL
        sta XX
        lda CX+1
        adc #0
        sta XX+1
        sec
        lda XX
        sbc #1
        sta XX
        bcs .v1
        dec XX+1
.v1:    jsr plot
        inc IX
        lda IX
        cmp IGCELL
        bne .v
        rts
INVSEL: .byte 0

; ---- EXT 62 SELECT textvar idvar n (name id)*n (7 + 4n bytes; cmds2.s XtSelect): the grid's cursor; the thing picked - its
; name into textvar, its Object Editor id into idvar (by its name among the n pairs; not among them: -1); Escape or an empty
; cell: "" and -1. Then the event goes on.
VERB_SELECT = 13
xtselect:
        ldz #2
        jsr tword
        sta SLTV
        stx SLTV+1
        ldz #4
        jsr tword
        sta SLIV
        stx SLIV+1
        ldz #6
        lda [TALKW],z
        sta SLN
        clc                     ; the pairs: TALKW + 7
        lda TALKW
        adc #7
        sta SLTAB
        lda TALKW+1
        adc #0
        sta SLTAB+1
        lda TALKW+2
        adc #0
        sta SLTAB+2
        lda TALKW+3
        sta SLTAB+3
        lda SLN                 ; where the event goes on: TPC + 7 + 4n
        asl a
        asl a
        clc
        adc #7
        clc
        adc TPC
        sta SLPC
        lda TPC+1
        adc #0
        sta SLPC+1
        lda #VERB_SELECT
        sta GVERB
        jmp gridcursor
; the thing Q32 picked: its name and id into the variables
selectpicked:
        ldz #8
        lda [Q32],z
        sta SLNAME
        inz
        lda [Q32],z
        sta SLNAME+1
        lda #$ff                ; its id: by its name
        sta EXA
        sta EXA+1
        ldx #3
.t:     lda SLTAB,x
        sta FP32,x
        dex
        bpl .t
        ldx SLN
        ldz #0
.f:     cpx #0
        beq .id
        lda [FP32],z
        cmp SLNAME
        bne .n
        inz
        lda [FP32],z
        dez
        cmp SLNAME+1
        bne .n
        inz
        inz
        lda [FP32],z
        sta EXA
        inz
        lda [FP32],z
        sta EXA+1
        bra .id
.n:     inz
        inz
        inz
        inz
        dex
        bra .f
.id:    jsr slid
        lda SLNAME              ; its name: a text (through FMTBUF - the core's)
        ldx SLNAME+1
        ldy #1
        jsr strof
        ldz #0
        ldx #0
.c:     lda [TP32],z
        sta FMTBUF,x
        beq .cd
        inz
        inx
        cpx #120
        bne .c
        lda #0
        sta FMTBUF,x
.cd:    lda #<FMTBUF
        sta FP32
        lda #>FMTBUF
        sta FP32+1
        lda #0
        sta FP32+2
        sta FP32+3
        lda #0
        ldx #45
        jsr txcall
        bra slback
selectnone:
        lda #$ff
        sta EXA
        sta EXA+1
        jsr slid
        lda #0                  ; "" (the empty text)
        sta EXA
        sta EXA+1
        lda #1
        sta PTAG
slback: lda SLTV                ; the text into textvar
        and SLTV+1
        cmp #$ff
        beq .nt
        lda SLTV
        sta T3
        lda SLTV+1
        sta T4
        lda #9
        ldx #9
        jsr txcall
.nt:    lda #0
        sta MODE
        jsr invdraw
        lda #3                  ; the event goes on
        sta MODE
        lda SLPC
        sta TPC
        lda SLPC+1
        sta TPC+1
        jmp runtalk
; idvar = EXA
slid:   lda SLIV
        and SLIV+1
        cmp #$ff
        beq .o
        lda SLIV
        sta T3
        lda SLIV+1
        sta T4
        jmp setvarnum
.o:     rts
SLTV:   .word 0
SLIV:   .word 0
SLN:    .byte 0
SLTAB:  .fill 4
SLPC:   .word 0
SLNAME: .word 0

; ---- worn things (wear.s): a weapon's or armour's slot in its flags' top 4 bits (+7), drawn in that slot's piece of the
; HUD (the slots part: count, then slot code, x, y each); Use readies it (what was there back to the pack) / puts it away;
; the Avatar's weapon (damage, reach) and armour from what is worn. (Weights, two-handed rules, Move onto a slot: TODO.)
W_READIES = 51
W_UNREADIES = 52
T_EQUIPPED = 20
T_UNEQUIPPED = 21
C_WEAPON = 40
C_ARMOUR = 38
C_REACH = 42
; P32 = the slots part past its count; SLOTN how many
slotsp: lda #M_SLOTS
        jsr part
        ldz #0
        lda [P32],z
        cmp #16
        bcc .s
        lda #16
.s:     sta SLOTN
        clc
        lda P32
        adc #2
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts
; slot A (0..): CX, CY its place, SCODE its code
slotxy: sta SIDX                ; (part uses T5)
        jsr slotsp
        lda SIDX
        asl a
        sta T6
        asl a
        clc
        adc T6
        taz
        lda [P32],z
        sta SCODE
        inz
        inz
        lda [P32],z
        sta CX
        inz
        lda [P32],z
        sta CX+1
        inz
        lda [P32],z
        sta CY
        rts
; carry set: Q32 = what is worn in slot A
wornat: jsr slotxy
wornin: ldx #3                  ; (code SCODE)
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta WN
        lda OBJN+1
        sta WN+1
        lda SCODE
        asl a
        asl a
        asl a
        asl a
        sta T6
.l:     lda WN
        ora WN+1
        beq .no
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp T6
        bne .n
        ldz #14                 ; WOWN's
        lda [Q32],z
        cmp WOWN
        bne .n
        inz
        lda [Q32],z
        cmp WOWN+1
        bne .n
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
.c:     lda WN
        bne .d
        dec WN+1
.d:     dec WN
        bra .l
.no:    clc
        rts
WOWN:   .word $ffff             ; whose worn things wornin looks at (the Avatar's - EXT 0: anyone's)

; EXT 0 EQUIP who name on (9 bytes; ext.s XtEquip): Equip Item (on 1) - one of the thing not worn yet readied in its own
; slot (what is there back to the pack); Unequip Item (on 0) - the worn one back to the pack. Only weapons and armour.
xtequip:
        jsr readwho2
        ldz #6
        lda [TALKW],z
        sta EQNAME
        inz
        lda [TALKW],z
        sta EQNAME+1
        inz
        lda [TALKW],z
        sta EQON
        lda JMAP                ; the owner code: the Avatar $FFFF, else $8000 | map x 64 | place
        and JMAP+1
        cmp #$ff
        bne .ch
        lda #$ff
        sta WOWN
        sta WOWN+1
        bra .own
.ch:    lda JMAP
        lsr a
        lsr a
        ora #$80
        sta WOWN+1
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta WOWN
.own:   lda #0
        sta EQGOT
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta WN
        lda OBJN+1
        sta WN+1
.l:     lda WN
        ora WN+1
        bne .one
        jmp .look
.one:   ldz #6                  ; carried (not gone, not in a bag), the name, the owner
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        ldz #8
        lda [Q32],z
        cmp EQNAME
        bne .n
        inz
        lda [Q32],z
        cmp EQNAME+1
        bne .n
        ldz #14
        lda [Q32],z
        cmp WOWN
        bne .n
        inz
        lda [Q32],z
        cmp WOWN+1
        bne .n
        ldz #7
        lda [Q32],z
        and #$f0
        beq .free
        lda EQON                ; a worn one: Equip - there already; Unequip - back into the pack
        lbne .done
        lda [Q32],z
        and #$0f
        sta [Q32],z
        jmp .gear
.free:  lda EQGOT               ; the first one not worn
        bne .n
        inc EQGOT
        ldx #3
.k:     lda Q32,x
        sta EQP,x
        dex
        bpl .k
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda WN
        bne .d
        dec WN+1
.d:     dec WN
        jmp .l
.look:  lda EQON
        beq .done               ; Unequip: none worn
        lda EQGOT
        beq .done               ; Equip: hasn't got it
        ldx #3
.k2:    lda EQP,x
        sta FP32,x
        dex
        bpl .k2
        ldz #11                 ; a weapon or armour, and its slot
        lda [FP32],z
        cmp #$ff
        beq .done
        and #$c0
        beq .done
        lda [FP32],z
        lsr a
        lsr a
        and #$0f
        beq .done
        sta SCODE
        jsr wornin              ; what is there back into the pack
        bcc .put
        ldz #7
        lda [Q32],z
        and #$0f
        sta [Q32],z
.put:   lda SCODE
        asl a
        asl a
        asl a
        asl a
        sta T6
        ldz #7
        lda [FP32],z
        and #$0f
        ora T6
        sta [FP32],z
.gear:  jsr recalcgear
        lda #$ff
        sta WOWN
        sta WOWN+1
        jsr invdraw
.done:  lda #$ff
        sta WOWN
        sta WOWN+1
        lda #9
        jsr tpcadd
        jmp runtalk
; EXT 26 EQUIPPED who slot var namevar n (name, id) x n (12 + 4n bytes; ext.s XtEquipped): Get Equipped Item - what the one
; wears in that slot: its Object Editor id (by its name in the list after; -1 nothing) into var, its name into namevar
; ($FFFF: none - "" if nothing)
xtequipped:
        jsr readwho2
        jsr eqowner
        ldz #6
        lda [TALKW],z
        sta SCODE
        ldz #11
        lda [TALKW],z
        sta EQN
        asl a
        asl a
        clc
        adc #12
        sta EQLEN
        jsr wornin
        lda #$ff
        sta WOWN
        sta WOWN+1
        lda #0
        sta EQGOT
        lda #$ff                ; the id: -1 unless found
        sta EXA
        sta EXA+1
        bcc .put
        inc EQGOT
        ldz #8
        lda [Q32],z
        sta EQNAME
        inz
        lda [Q32],z
        sta EQNAME+1
        ldz #12                 ; its id by name
.f:     lda EQN
        beq .put
        lda [TALKW],z
        cmp EQNAME
        bne .fn
        inz
        lda [TALKW],z
        dez
        cmp EQNAME+1
        bne .fn
        inz
        inz
        lda [TALKW],z
        sta EXA
        inz
        lda [TALKW],z
        sta EXA+1
        bra .put
.fn:    inz
        inz
        inz
        inz
        dec EQN
        bra .f
.put:   ldz #7                  ; var
        lda [TALKW],z
        sta T3
        inz
        lda [TALKW],z
        sta T4
        and T3
        cmp #$ff
        beq .nv
        jsr setvarnum
.nv:    ldz #9                  ; namevar (kept: strof uses T3, T4)
        lda [TALKW],z
        sta NVAR
        inz
        lda [TALKW],z
        sta NVAR+1
        and NVAR
        cmp #$ff
        beq .done
        lda EQGOT
        beq .empty
        lda EQNAME
        ldx EQNAME+1
        ldy #1
        jsr strof
        ldx #3
.fp:    lda TP32,x
        sta FP32,x
        dex
        bpl .fp
        lda #0
        ldx #45
        jsr txcall              ; (overlay 4: the text into a slot - EXA, PTAG 1)
        bra .sv
.empty: lda #0
        sta EXA
        sta EXA+1
        lda #1
        sta PTAG
.sv:    lda NVAR
        sta T3
        lda NVAR+1
        sta T4
        lda #9                  ; (a text: its own slot - overlay 4)
        ldx #9
        jsr txcall
.done:  lda EQLEN
        jsr tpcadd
        jmp runtalk
; WOWN = the owner code of JMAP, JIDX
eqowner:
        lda JMAP
        and JMAP+1
        cmp #$ff
        bne .ch
        lda #$ff
        sta WOWN
        sta WOWN+1
        rts
.ch:    lda JMAP
        lsr a
        lsr a
        ora #$80
        sta WOWN+1
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta WOWN
        rts
EQN:    .byte 0
NVAR:   .word 0
EQLEN:  .byte 0
EQNAME: .word 0
EQON:   .byte 0
EQGOT:  .byte 0
EQP:    .fill 4

; every slot: its piece of the HUD back, its worn thing's icon
showworn:
        jsr slotsp
        clc
        lda IGMAX
        adc SLOTN
        sta ALLMAX
        lda #0
        sta WK
.l:     lda WK
        cmp SLOTN
        bcc .one
        rts
.one:   jsr slotxy
        lda HASHUD
        beq .t
        lda #0
        sta IY
.ry:    lda #0
        sta IX
.rx:    clc
        lda CX
        adc IX
        sta XX
        lda CX+1
        adc #0
        sta XX+1
        clc
        lda CY
        adc IY
        sta YY
        jsr hudpix
        inc IX
        lda IX
        cmp IGCELL
        bne .rx
        inc IY
        lda IY
        cmp IGCELL
        bne .ry
.t:     lda WK
        jsr wornat
        bcc .n
        lda CX                  ; its icon there (clipped to the slot)
        sta SVX
        lda CX+1
        sta SVX+1
        lda CY
        sta SVY
        jsr slotthing
.n:     inc WK
        bra .l
slotthing:
        ldz #12
        lda [Q32],z
        sta SPR
        inz
        lda [Q32],z
        sta SPR+1
        and SPR
        cmp #$ff
        bne .go
        rts
.go:    jsr sprsetup
        lda IGCELL
        sec
        sbc SW
        bcs .xp
        lda #0
.xp:    lsr a
        clc
        adc SVX
        sta X0
        sta XBEG
        lda SVX+1
        adc #0
        sta X0+1
        lda SVX
        sta XBEG
        lda SVX+1
        sta XBEG+1
        clc
        lda SVX
        adc IGCELL
        sta XEND
        lda SVX+1
        adc #0
        sta XEND+1
        lda IGCELL
        sec
        sbc SH
        bcs .yp
        lda #0
.yp:    lsr a
        clc
        adc SVY
        sta Y0
        lda #0
        sta Y0+1
        lda SVY
        sta YBEG
        clc
        adc IGCELL
        sta YEND
        jmp blit

; Use on a weapon or armour (DROPREC): worn - back to the pack; else into its slot (none: a hand - 10, else 11), what is
; there back to the pack; "{1} readies {0}." / "{1} puts away {0}."; the Avatar's gear again; its On Equip / On Unequip
wearuse:
        ldx #3
.c:     lda DROPREC,x
        sta FP32,x
        dex
        bpl .c
        ldz #7
        lda [FP32],z
        and #$f0
        beq .ready
        lda [FP32],z            ; worn: back to the pack
        and #$0f
        sta [FP32],z
        lda #T_UNEQUIPPED
        sta ETRIG
        lda #W_UNREADIES
        jmp .said
.ready: jsr wearok              ; too heavy to ready? (weights.s WearWeightOk)
        bcs .rk
        jmp promptline
.rk:    ldx #3
.rc:    lda DROPREC,x
        sta FP32,x
        dex
        bpl .rc
        ldz #11                 ; its slot: Other bits 10-13
        lda [FP32],z
        lsr a
        lsr a
        and #$0f
        bne .x
        lda #10                 ; none: a hand - the right, else the left
        sta SCODE
        jsr wornin
        lda #10
        bcc .x
        lda #11
.x:     sta SCODE
        jsr wornin              ; what is there: back to the pack
        bcc .free
        ldz #7
        lda [Q32],z
        and #$0f
        sta [Q32],z
.free:  ldx #3
.c2:    lda DROPREC,x
        sta FP32,x
        dex
        bpl .c2
        lda SCODE
        asl a
        asl a
        asl a
        asl a
        sta T6
        ldz #7                  ; out of any bag, worn there
        lda [FP32],z
        and #$0e
        ora T6
        sta [FP32],z
        ldz #6
        lda [FP32],z
        ora #64
        sta [FP32],z
        ldz #14                 ; the shown member's
        lda CUROWNER
        sta [FP32],z
        inz
        lda CUROWNER+1
        sta [FP32],z
        lda #T_EQUIPPED
        sta ETRIG
        lda #W_READIES
.said:  pha
        jsr recalcgear
        jsr ownerrec            ; {1} the shown member, {0} the thing
        ldx #3
.wq:    lda GR32,x
        sta WP,x
        dex
        bpl .wq
        jsr wpname
        ldx #3
.c3:    lda DROPREC,x
        sta FP32,x
        dex
        bpl .c3
        ldz #8
        lda [FP32],z
        sta OENAME
        pha
        inz
        lda [FP32],z
        sta OENAME+1
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.nm:    lda TP32,x
        sta FMTNAME,x
        dex
        bpl .nm
        jsr invdraw
        pla
        ldx #0
        jsr format
        jsr promptline
        ldx #3                  ; its On Equip / On Unequip
.oe:    lda DROPREC,x
        sta OEOBJ,x
        dex
        bpl .oe
        lda ETRIG
        jsr objevqueue
        jmp runqueue

; the Avatar's weapon (damage, reach - 1/2/4/8) and armour (all worn armour's points) from what it wears
recalcgear:
        jsr ownerrec            ; GR32 = the shown member's record
        lda #0                  ; nothing magic counted yet (worn.s MagicClear)
        ldx #6
.mz:    sta MGR,x
        dex
        bpl .mz
        ldz #C_WEAPON
        sta [GR32],z
        inz
        sta [GR32],z
        ldz #C_ARMOUR
        sta [GR32],z
        inz
        sta [GR32],z
        ldz #C_REACH+1
        sta [GR32],z
        dez
        lda #1
        sta [GR32],z
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta WN
        lda OBJN+1
        sta WN+1
.l:     lda WN
        ora WN+1
        lbeq .d
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp #$10
        bcc .n
        and #1
        bne .n
        ldz #14                 ; the shown member's (CUROWNER - owner.s)
        lda [Q32],z
        cmp CUROWNER
        bne .n
        inz
        lda [Q32],z
        cmp CUROWNER+1
        bne .n
        jsr wornmagic           ; its magic counted (worn.s)
        ldz #11
        lda [Q32],z
        cmp #$ff
        beq .n
        and #$c0
        cmp #$40
        bne .arm
        ldz #10                 ; a weapon: its damage, its reach
        lda [Q32],z
        ldz #C_WEAPON
        sta [GR32],z
        ldz #11
        lda [Q32],z
        and #3
        tax
        lda REACHT,x
        ldz #C_REACH
        sta [GR32],z
        bra .n
.arm:   cmp #$80
        bne .n
        ldz #10
        lda [Q32],z
        jsr addarm
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda WN
        bne .dd
        dec WN+1
.dd:    dec WN
        lbra .l
.d:     lda MGD                 ; the magic's defense and reach (worn.s MagicGear); its stats on them (MagicApply)
        jsr addarm
        ldz #C_REACH
        lda MGR
        cmp [GR32],z
        bcc .ms
        sta [GR32],z
.ms:    lda VIEWIDX             ; (what was added before: theirs - 3 bytes each)
        asl a
        clc
        adc VIEWIDX
        sta T7
        ldx #0
.st:    lda STOFF,x
        taz
        txa
        clc
        adc T7
        tay
        lda MGS,x               ; the bonus now less the one added before
        sec
        sbc MGDONE,y
        sta T3
        clc
        lda [GR32],z
        adc T3
        sta [GR32],z
        lda MGS,x
        sta MGDONE,y
        inx
        cpx #3
        bne .st
        lda VIEWIDX             ; the Avatar's light
        bne .nl
        lda MGL
        sta MGLIGHT
.nl:    rts
addarm: ldz #C_ARMOUR
        clc
        adc [GR32],z
        sta [GR32],z
        inz
        lda [GR32],z
        adc #0
        sta [GR32],z
        rts
; GR32 = the shown member's record (VIEWIDX 0: the Avatar's), CUROWNER their owner code (owner.s SetOwner)
ownerrec:
        lda VIEWIDX
        bne .m
        lda #<AVREC
        sta GR32
        lda #>AVREC
        sta GR32+1
        lda #0
        sta GR32+2
        sta GR32+3
        lda #$ff
        sta CUROWNER
        sta CUROWNER+1
        rts
.m:     sec                     ; member n: PARTYT + (n - 1) x 64
        sbc #1
        sta T3
        lda #0
        sta T4
        ldx #6
.x:     asl T3
        rol T4
        dex
        bne .x
        clc
        lda PARTYP
        adc T3
        sta GR32
        lda PARTYP+1
        adc T4
        sta GR32+1
        lda PARTYP+2
        adc #0
        sta GR32+2
        lda PARTYP+3
        sta GR32+3
        ldz #58                 ; their code: $8000 + map x 64 + place (P_MAP 58, P_IDX 60)
        lda [GR32],z
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ldz #60
        ora [GR32],z
        sta CUROWNER
        ldz #58
        lda [GR32],z
        lsr a
        lsr a
        ora #$80
        sta CUROWNER+1
        rts
GR32   = $b4
STOFF:  .byte C_STR, C_DEX, C_INT
; the worn thing Q32: its magic counted - the longest reach, the brightest light, defense and stats added (GAME.DAT's worn
; magic: u16 items, each 8 words - name, reach, defense, light, strength, dexterity, intelligence, 0)
wornmagic:
        lda Q32
        pha
        lda Q32+1
        pha
        lda Q32+2
        pha
        lda Q32+3
        pha
        ldz #8
        lda [Q32],z
        sta T5
        inz
        lda [Q32],z
        sta T6
        lda #M_WORNMAGIC
        jsr part
        ldz #0
        lda [P32],z
        sta WK
        clc
        lda P32
        adc #2
        sta P32
        bcc .l
        inc P32+1
.l:     lda WK
        beq .o
        ldz #0
        lda [P32],z
        cmp T5
        bne .n
        inz
        lda [P32],z
        cmp T6
        bne .n
        ldz #2                  ; the longest reach
        lda [P32],z
        cmp MGR
        bcc .r
        sta MGR
.r:     ldz #6                  ; the brightest light
        lda [P32],z
        cmp MGL
        bcc .li
        sta MGL
.li:    ldz #4
        lda [P32],z
        clc
        adc MGD
        sta MGD
        ldz #8
        lda [P32],z
        clc
        adc MGS
        sta MGS
        ldz #10
        lda [P32],z
        clc
        adc MGS+1
        sta MGS+1
        ldz #12
        lda [P32],z
        clc
        adc MGS+2
        sta MGS+2
        bra .o
.n:     clc
        lda P32
        adc #16
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     dec WK
        bra .l
.o:     pla
        sta Q32+3
        pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
        rts
MGR:    .byte 0
MGD:    .byte 0
MGL:    .byte 0
MGS:    .fill 3
        .byte 0
REACHT: .byte 1, 2, 4, 8
SLOTN:  .byte 0
SIDX:   .byte 0
SCODE:  .byte 0
ALLMAX: .byte 64
WK:     .byte 0
WN:     .word 0
SVX:    .word 0
SVY:    .byte 0
ETRIG:  .byte 0

IGX:    .word 0
IGY:    .byte 0
IGC:    .byte 0
IGR:    .byte 0
IGCELL: .byte 0
IGW:    .word 0
IGH:    .byte 0
IGMAX:  .byte 64
IX:     .word 0
IY:     .byte 0
CX:     .word 0
CY:     .byte 0
ICOL:   .byte 0
ICELLS: .byte 0
ICNT:   .word 0
IQ:     .fill 4
