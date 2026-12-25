; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 57: the HUD's clock (hud.s - moved out of overlay 8, b1049, to give overlay 8
; room): the dials (compass, sun and moons) and the date words, each game minute (the core's HUDMIN). With a copy of overlay 8's restore.
        jmp hudclock            ; +0 each game minute
        jmp caretwait           ; +3 a key waited for, the text area's cursor sprite blinking at the pen (sprite.s Caret - b1049)
        jmp qtydigits           ; +6 a stack's count under it (moved from the core - b1050)
        jmp deathblood          ; +9 a death's blood at MX, MY (floor.s DeathBlood - b1050)
        jmp drawblood           ; +12 drawview, before the objects: the blood in view (floor.s DrawBlood)
        jmp charspr             ; +15 the HUD's Character Sprite: the open bag's icon, else the Avatar's look (charspr.s DrawCharSpr)
        jmp cscursor            ; +18 the grid's cursor on the Character Sprite: the crosshairs in its middle (charspr.s)
        jmp histrec             ; +21 a history record (moved from the core - b1060)
LV_N   = 24
LV_SIZE = 50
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
WTX: .word 0
WTCOL: .word 0
WTSV: .byte 0
WTXX: .byte 0

; ---- the text area's cursor sprite (HUD Editor > Text Area - GAME.DAT's word before the objects; $FFFF none): while a
; key is waited for (the text area's bottom right - sprite.s CaretCorner), shown steadily (what was under it kept and given back); A = the key ----
CP32 = $b0
caretwait:
        lda CRFIRST             ; its number, once
        bne .k
        inc CRFIRST
        lda #M_OBJECTS
        jsr part
        sec
        lda P32
        sbc #2
        sta CP32
        lda P32+1
        sbc #0
        sta CP32+1
        lda P32+2
        sbc #0
        sta CP32+2
        lda P32+3
        sta CP32+3
        ldz #0
        lda [CP32],z
        sta CRSPR
        inz
        lda [CP32],z
        sta CRSPR+1
.k:     lda CRSPR+1
        cmp #$ff
        bne .go
.w:     jsr getkey              ; none: as before
        beq .w
        rts
.go:    lda CRSPR
        sta SPR
        lda CRSPR+1
        sta SPR+1
        jsr sprsetup            ; S32, SW, SH
        lda SW                  ; (16 x 16 at most kept)
        cmp #17
        bcc .sw
        lda #16
        sta SW
.sw:    lda SH
        cmp #17
        bcc .sh
        lda #16
        sta SH
.sh:    jsr crfind              ; (animated: its frames - INFO + 3400's table)
        clc                     ; the text area's bottom right, inside it (sprite.s CaretCorner): x + w - its w - 2, y + h - its h - 1
        lda TXL
        adc TWL
        sta CRX
        lda TXL+1
        adc TWL+1
        sta CRX+1
        sec
        lda CRX
        sbc SW
        sta CRX
        lda CRX+1
        sbc #0
        sta CRX+1
        sec
        lda CRX
        sbc #2
        and #$fe
        sta CRX
        lda CRX+1
        sbc #0
        sta CRX+1
        clc
        lda TYL
        adc THL
        sec
        sbc SH
        sec
        sbc #1
        sta CRY
        jsr crsave
        jsr crshow              ; shown, not blinking (as the Sprite Editor shows it - the user, 2026-12-24); an animated one
        lda #1                  ; plays its frames (b1050)
        sta CRON
        lda #0
        sta CRT
        sta CRFR
.l:     jsr getkey
        bne .key
        jsr tick
        lda CRAN
        cmp #2
        bcc .l
        inc CRT
        lda CRT
        cmp CRTK
        bcc .l
        lda #0
        sta CRT
        inc CRFR                ; the next frame: its own, then first other + frame - 1
        lda CRFR
        cmp CRAN
        bcc .fr
        lda #0
        sta CRFR
.fr:    lda CRFR
        bne .fo
        lda CRSPR
        sta SPR
        lda CRSPR+1
        sta SPR+1
        bra .fs
.fo:    sec
        sbc #1
        clc
        adc CRF0
        sta SPR
        lda CRF0+1
        adc #0
        sta SPR+1
.fs:    jsr crrest
        jsr sprsetup
        lda SW
        cmp #17
        bcc .w2
        lda #16
        sta SW
.w2:    lda SH
        cmp #17
        bcc .h2
        lda #16
        sta SH
.h2:    jsr crsave
        jsr crshow
        bra .l
.key:   pha
        lda CRON
        beq .k2
        jsr crrest
.k2:    pla
        rts
; the cursor sprite's animation (INFO + 3400: count, 8 bytes each - sprite, first other frame, frames, ticks): CRAN frames (0 none)
crfind: lda #0
        sta CRAN
        lda #<(INFO+3400)
        sta CP32
        lda #>(INFO+3400)
        sta CP32+1
        lda #((INFO >> 16) & 255)
        sta CP32+2
        lda #(INFO >> 24)
        sta CP32+3
        ldz #0
        lda [CP32],z
        sta CRK
        inc CP32
        ldx #0
.s:     cpx CRK
        bcs .o
        ldz #0
        lda [CP32],z
        cmp CRSPR
        bne .n
        inz
        lda [CP32],z
        cmp CRSPR+1
        bne .n
        ldz #2
        lda [CP32],z
        sta CRF0
        inz
        lda [CP32],z
        sta CRF0+1
        ldz #4
        lda [CP32],z
        sta CRAN
        ldz #6
        lda [CP32],z
        bne .t
        lda #1
.t:     sta CRTK
.o:     rts
.n:     clc
        lda CP32
        adc #8
        sta CP32
        lda CP32+1
        adc #0
        sta CP32+1
        inx
        bra .s
; CQ32 = the screen's byte at CRX + T5, CRY + T6
crpix:  clc
        lda CRX
        adc T5
        sta XX
        lda CRX+1
        adc #0
        sta XX+1
        clc
        lda CRY
        adc T6
        sta YY
        lda XX                  ; (x >> 3) x 1600 + y x 8 + (x & 7): the core's column tables
        sta T3
        lda XX+1
        lsr a
        ror T3
        lsr a
        ror T3
        lsr a
        ror T3
        ldx T3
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
        sta CQ32
        lda COLHI,x
        adc T4
        sta CQ32+1
        lda #(FB >> 16)
        sta CQ32+2
        lda #0
        sta CQ32+3
        rts
; what is under it kept (SW x SH)
crsave: ldy #0
        lda #0
        sta T6
.r:     lda #0
        sta T5
.c:     jsr crpix
        ldz #0
        lda [CQ32],z
        sta CRBUF,y
        iny
        inc T5
        lda T5
        cmp SW
        bne .c
        inc T6
        lda T6
        cmp SH
        bne .r
        rts
; given back
crrest: ldy #0
        lda #0
        sta T6
.r:     lda #0
        sta T5
.c:     jsr crpix
        lda CRBUF,y
        ldz #0
        sta [CQ32],z
        iny
        inc T5
        lda T5
        cmp SW
        bne .c
        inc T6
        lda T6
        cmp SH
        bne .r
        rts
; its pixels over it (colour 0 see-through)
crshow: lda #0
        sta T6
        sta CRI
        sta CRI+1
.r:     lda #0
        sta T5
.c:     jsr crpix
        ldz #0
        phz
        clc                     ; (its pixel: S32 + row x its width + column)
        lda S32
        adc CRI
        sta SP32
        lda S32+1
        adc CRI+1
        sta SP32+1
        lda S32+2
        adc #0
        sta SP32+2
        lda S32+3
        sta SP32+3
        plz
        lda [SP32],z
        beq .n
        sta [CQ32],z
.n:     inc CRI
        bne .ni
        inc CRI+1
.ni:    inc T5
        lda T5
        cmp SW
        bne .c
        inc T6
        lda T6
        cmp SH
        bne .r
        rts
CQ32 = $b4
SP32 = $b8
CRFIRST: .byte 0
CRSPR:  .word $ffff
CRX:    .word 0
CRY:    .byte 0
CRON:   .byte 0
CRT:    .byte 0
CRI:    .word 0
CRBUF:  .fill 256
CRAN:   .byte 0
CRK:    .byte 0
CRTK:   .byte 0
CRFR:   .byte 0
CRF0:   .word 0

; ---- (moved from the core, b1050) ----
qtydigits:
        lda QTYDIGIT+1
        cmp #$ff
        bne .s
.o:     rts
.s:     jsr qtyof
        cpx #0
        bne .m
        cmp #2
        bcc .o
.m:     cpx #4                  ; (999 at most)
        bcc .m2
        lda #<999
        ldx #>999
        bra .m3
.m2:    cpx #3
        bne .m3
        cmp #<1000
        bcc .m3
        lda #<999
.m3:    sta EXA
        stx EXA+1
        lda #0                  ; its digits, the last first
        sta QDN
.dg:    lda EXA
        ldx #0
        ldy EXA+1
.dv:    cpy #0
        bne .sb
        cmp #10
        bcc .rm
.sb:    sec
        sbc #10
        bcs .sb2
        dey
.sb2:   inx
        bra .dv
.rm:    ldy QDN
        sta QDS,y
        inc QDN
        stx EXA
        lda #0
        sta EXA+1
        txa
        bne .dg
        lda QDN                 ; the first's left: the cell's middle less the number's half width (4 a digit)
        asl a
        sta T7
        lda QDC
        lsr a
        sec
        sbc T7
        clc
        adc QDX
        sta QDXX
        lda QDX+1
        adc #0
        sta QDXX+1
.e:     lda QDN
        beq .o
        dec QDN
        ldy QDN
        lda QDS,y
        clc
        adc QTYDIGIT
        sta SPR
        lda QTYDIGIT+1
        adc #0
        sta SPR+1
        lda Q32
        pha
        lda Q32+1
        pha
        lda Q32+2
        pha
        lda Q32+3
        pha
        jsr sprsetup
        lda QDXX
        sta X0
        lda QDXX+1
        sta X0+1
        clc
        lda QDY
        adc QDC
        sec
        sbc SH
        sta Y0
        lda #0
        sta Y0+1
        jsr blit
        pla
        sta Q32+3
        pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
        clc
        lda QDXX
        adc #4
        sta QDXX
        bcc .e
        inc QDXX+1
        bra .e

; ---- a death's blood (floor.s - b1050): where someone dies, blood under the body - a random frame of the Blood folder's sprite;
; once out of view (or on another map) it is gone. GAME.DAT: 6 bytes before the levers - its first sprite ($FFFF none), frames,
; its name. BLT: 16 of x, y, map, frame. ----
blinit: lda BLOK
        bne .o
        inc BLOK
        lda #M_LEVERS
        jsr part
        sec
        lda P32
        sbc #6
        sta CP32
        lda P32+1
        sbc #0
        sta CP32+1
        lda P32+2
        sbc #0
        sta CP32+2
        lda P32+3
        sta CP32+3
        ldz #0
        lda [CP32],z
        sta BLF
        inz
        lda [CP32],z
        sta BLF+1
        inz
        lda [CP32],z
        sta BLFR
.o:     rts
deathblood:
        jsr blinit
        lda BLF+1
        cmp #$ff
        beq .o
        lda BLFR
        beq .o
        lda BLN                 ; full: the first goes
        cmp #16
        bcc .r
        ldx #0
        jsr blrem
.r:     lda BLN
        asl a
        asl a
        tax
        lda MX
        sta BLT,x
        lda MY
        sta BLT+1,x
        lda CURMAP
        sta BLT+2,x
        lda FRAMES              ; (a frame of them, as the IIgs's Random)
        eor RASTB
.m:     cmp BLFR
        bcc .f
        sec
        sbc BLFR
        bra .m
.f:     sta BLT+3,x
        inc BLN
.o:     rts
; entry X (x 4) taken out
blrem:  txa
        tay
.s:     lda BLT+4,y
        sta BLT,y
        iny
        cpy #60
        bcc .s
        dec BLN
        rts
drawblood:
        lda BLN
        beq .o
        ldx #0
.l:     txa
        lsr a
        lsr a
        cmp BLN
        bcs .o
        lda BLT+2,x
        cmp CURMAP
        bne .gone
        lda BLT,x               ; in the view's rectangle? (else gone)
        sta MX
        lda #0
        sta MX+1
        sta MY+1
        lda BLT+1,x
        sta MY
        sec
        lda MX
        sbc CX0
        tay
        lda #0
        sbc CX0+1
        bne .gone
        cpy VCL
        bcs .gone
        sec
        lda MY
        sbc CY0
        tay
        lda #0
        sbc CY0+1
        bne .gone
        cpy VRL
        bcs .gone
        phx
        jsr inview              ; (a square not seen: not drawn, kept)
        bcc .nd
        plx
        phx
        clc
        lda BLT+3,x
        adc BLF
        sta SPR
        lda BLF+1
        adc #0
        sta SPR+1
        jsr drawspr
.nd:    plx
        inx
        inx
        inx
        inx
        bra .l
.gone:  jsr blrem
        bra .l
.o:     rts
BLOK:   .byte 0
BLF:    .word $ffff
BLFR:   .byte 0
BLN:    .byte 0
BLT:    .fill 68

; ---- the HUD's Character Sprite (charspr.s DrawCharSpr - b1054): its rectangle (GAME.DAT 28 bytes before the stacks: x, y, w, h;
; w 0 none) - the HUD's picture back under it, then the open bag's icon (CSBAG), else the Avatar's own look, in its middle. Drawn
; with the grid, and every 16 frames (an animated look's frames). ----
charspr:
        lda PANELVIEW           ; (the portrait view: not)
        beq .a
.o:     rts
.a:     lda CSOK
        bne .k
        inc CSOK
        lda #M_QTY
        jsr part
        sec
        lda P32
        sbc #28
        sta CP32
        lda P32+1
        sbc #0
        sta CP32+1
        lda P32+2
        sbc #0
        sta CP32+2
        lda P32+3
        sta CP32+3
        ldz #0
        ldx #0
.r:     lda [CP32],z
        sta CSX,x
        inz
        inx
        cpx #8
        bne .r
.k:     lda CSW
        ora CSW+1
        beq .o
        lda CSX                 ; the HUD's picture back (restore: LVCX, LVCY, LVE's w h)
        sta LVCX
        lda CSX+1
        sta LVCX+1
        lda CSY
        sta LVCY
        lda CSW
        sta LVE+8
        lda CSW+1
        sta LVE+9
        lda CSH
        sta LVE+10
        lda #0
        sta LVE+11
        jsr restore
        lda CSBAG+1             ; its sprite: the open bag's icon, else the Avatar's look (facing south)
        cmp #$ff
        beq .av
        lda CSBAG
        sta T5
        lda CSBAG+1
        sta T6
        ldx #4
.m:     asl T5
        rol T6
        dex
        bne .m
        clc
        lda OBJS
        adc T5
        sta CP32
        lda OBJS+1
        adc T6
        sta CP32+1
        lda OBJS+2
        adc #0
        sta CP32+2
        lda OBJS+3
        sta CP32+3
        ldz #12
        lda [CP32],z
        sta SPR
        inz
        lda [CP32],z
        sta SPR+1
        bra .d
.av:    lda #<(INFO+3390)       ; the Avatar's Idle pose, animated (the editor's - b1060); none: the still look
        sta CP32
        lda #>(INFO+3390)
        sta CP32+1
        lda #((INFO >> 16) & 255)
        sta CP32+2
        lda #(INFO >> 24)
        sta CP32+3
        ldz #0
        lda [CP32],z
        sta SPR
        inz
        lda [CP32],z
        sta SPR+1
        cmp #$ff
        bne .d
        lda AVFIRST
        sta SPR
        lda AVFIRST+1
        sta SPR+1
.d:     lda SPR
        and SPR+1
        cmp #$ff
        beq .x
        jsr sprsetup
        sec                     ; x = CSX + (w - SW) / 2 (0 if it is wider)
        lda CSW
        sbc SW
        sta T5
        lda CSW+1
        sbc #0
        bcs .xp
        lda #0
        sta T5
.xp:    lsr a
        ror T5
        clc
        lda CSX
        adc T5
        sta X0
        lda CSX+1
        adc #0
        sta X0+1
        sec
        lda CSH
        sbc SH
        bcs .yp
        lda #0
.yp:    lsr a
        clc
        adc CSY
        sta Y0
        lda #0
        adc #0
        sta Y0+1
        lda CSX
        sta XBEG
        lda CSX+1
        sta XBEG+1
        clc
        lda CSX
        adc CSW
        sta XEND
        lda CSX+1
        adc CSW+1
        sta XEND+1
        lda CSY
        sta YBEG
        clc
        adc CSH
        sta YEND
        jsr blit
.x:     rts
CSOK:   .byte 0
CSX:    .word 0
CSY:    .word 0
CSW:    .word 0
CSH:    .word 0

; the grid's cursor on the Character Sprite: the crosshairs in its middle (none: nothing more - the sprite itself is shown)
cscursor:
        jsr charspr             ; (drawn afresh: the last crosshairs gone)
        lda CROSSSPR+1
        cmp #$ff
        beq .o
        lda CSW
        ora CSW+1
        beq .o
        lda CROSSSPR
        sta SPR
        lda CROSSSPR+1
        sta SPR+1
        jsr sprsetup
        lda CSW                 ; x = CSX + (w - SW) / 2
        sec
        sbc SW
        lsr a
        clc
        adc CSX
        sta X0
        lda CSX+1
        adc #0
        sta X0+1
        lda CSH
        sec
        sbc SH
        lsr a
        clc
        adc CSY
        sta Y0
        lda #0
        sta Y0+1
        lda CSX
        sta XBEG
        lda CSX+1
        sta XBEG+1
        clc
        lda CSX
        adc CSW
        sta XEND
        lda CSX+1
        adc CSW+1
        sta XEND+1
        lda CSY
        sta YBEG
        clc
        adc CSH
        sta YEND
        jmp blit
.o:     rts

; ---- (moved from the core, b1060) ----
histrec:
        lda #<HIST32            ; (bank 5: m65data.s)
        sta HISTW
        lda #>HIST32
        sta HISTW+1
        lda #(HIST32 >> 16)
        sta HISTW+2
        lda #0
        sta HISTW+3
        ldx #0
.f:     cpx HISTN
        beq .new
        ldz #0
        lda [HISTW],z
        cmp HSK
        bne .n
        ldz #2
        lda [HISTW],z
        cmp HSA
        bne .n
        inz
        lda [HISTW],z
        cmp HSA+1
        bne .n
        inz
        lda [HISTW],z
        cmp HSB
        bne .n
        inz
        lda [HISTW],z
        cmp HSB+1
        bne .n
        jmp .have
.n:     clc
        lda HISTW
        adc #12
        sta HISTW
        bcc .n1
        inc HISTW+1             ; (HIST32's 3 KB never crosses a bank)
.n1:    inx
        jmp .f
.new:   cpx #HIST_MAX-1         ; full: the first place again
        bcc .add
        ldx #0
        stx HISTN
        lda #<HIST32            ; (bank 5: m65data.s)
        sta HISTW
        lda #>HIST32
        sta HISTW+1
        lda #(HIST32 >> 16)
        sta HISTW+2
        lda #0
        sta HISTW+3
.add:   ldz #0
        lda HSK
        sta [HISTW],z
        inz
        lda #0
        sta [HISTW],z
        inz
        lda HSA
        sta [HISTW],z
        inz
        lda HSA+1
        sta [HISTW],z
        inz
        lda HSB
        sta [HISTW],z
        inz
        lda HSB+1
        sta [HISTW],z
        inz
        lda #0
        sta [HISTW],z
        inz
        sta [HISTW],z
        inc HISTN
.have:  ldz #6                  ; once more (at most 65535)
        lda [HISTW],z
        clc
        adc #1
        sta [HISTW],z
        inz
        lda [HISTW],z
        adc #0
        bcs .c
        sta [HISTW],z
.c:     jsr gamenow             ; the game minute (day x 1440 + hour x 60 + minute)
        ldz #8
        lda GNOW
        sta [HISTW],z
        inz
        lda GNOW+1
        sta [HISTW],z
        inz
        lda GNOW+2
        sta [HISTW],z
        inz
        lda GNOW+3
        sta [HISTW],z
        rts

