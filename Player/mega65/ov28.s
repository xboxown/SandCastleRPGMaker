; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 28: the HUD's custom panels (the IIgs's hudlive.s - U6GameWindow.HudPanels.cs):
; every Panel after the first - its picture (the panel with what is baked in it; the editor's, at $8080000, 64 KB apart, rows of
; MEGA65 colours) drawn at its place while it is open; opened and closed by its key (not while the controls are off) or Show /
; Hide HUD Panel (EXT 46 4); Enable / Disable Panel Key (EXT 46 5). Its live pieces: overlay 8, while it is open. A panel over
; the Game View drawn again after the view (the core's drawview). b993. (Kept in saves: with the saves' port.)
        jmp pnall               ; +0 the open panels drawn
        jmp panelkey            ; +3 A = a key while walking: carry set - a panel's key, taken
        jmp xtpanel             ; +6 EXT 46 4 PANEL p v / 5 KEY p on (5 bytes)
        jmp pninit              ; +9 at the start: the panels from GAME.DAT (the live part)
PP32  = $b0                     ; (a panel's picture: far)

pninit: lda #M_LIVE
        jsr part
        jsr countat
        cmp #9
        bcc .n
        lda #8
.n:     sta PNN
        jsr skip2
        ldx #0
.l:     cpx PNN
        beq .o
        txa
        asl a
        tay
        ldz #0                  ; x y w h key open (words)
        lda [P32],z
        sta PNX,y
        inz
        lda [P32],z
        sta PNX+1,y
        inz
        lda [P32],z
        sta PNY,x
        inz
        inz
        lda [P32],z
        sta PNW,y
        inz
        lda [P32],z
        sta PNW+1,y
        inz
        lda [P32],z
        sta PNH,x
        inz
        inz
        lda [P32],z             ; its key: the IIgs's code as the MEGA65's
        jsr keym65
        sta PNKEY,x
        ldz #10
        lda [P32],z
        sta PNDEF,x
        lda #0
        sta PNST,x
        sta PNKEYOFF,x
        clc
        lda P32
        adc #12
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     inx
        bra .l
.o:     rts
; A = an IIgs key code: the MEGA65's (the arrows, delete; letters lower case)
keym65: ldy #0
.c:     cmp KCIIGS,y
        beq .h
        iny
        cpy #5
        bne .c
        cmp #'A'
        bcc .o
        cmp #'Z'+1
        bcs .o
        ora #$20
.o:     rts
.h:     lda KCM65,y
        rts
KCIIGS: .byte $0b,$0a,$08,$15,$7f
KCM65:  .byte 145,17,157,29,20

; every open panel's picture at its place
pnall:  lda #0
        sta PNJ
.l:     lda PNJ
        cmp PNN
        bcs .o
        jsr pnisopen
        bcc .n
        lda PNJ
        jsr pnblit
.n:     inc PNJ
        bra .l
.o:     rts

; panel A's picture onto the framebuffer at its place (column by column: the picture's rows W apart, the screen's 8)
pnblit: sta PNK
        jsr pnrect
        lda #0                  ; its picture: $8080000 + A x $10000
        sta PP32
        sta PP32+1
        clc
        lda PNK
        adc #8
        sta PP32+2
        lda #$08
        sta PP32+3
        lda #0
        sta PCX
        sta PCX+1
.x:     lda PCX+1               ; each x of it
        cmp RW+1
        bne .x1
        lda PCX
        cmp RW
.x1:    bcc .go
        rts
.go:    clc                     ; the screen's x
        lda RX
        adc PCX
        sta FX
        lda RX+1
        adc PCX+1
        sta FX+1
        lda FX+1                ; (off the screen: done)
        beq .on
        lda FX
        cmp #<320
        bcc .on
        rts
.on:    jsr colbase             ; L32 = the framebuffer at FX, RY
        clc                     ; Q32 = the picture at PCX, row 0
        lda PP32
        adc PCX
        sta Q32
        lda PP32+1
        adc PCX+1
        sta Q32+1
        lda PP32+2
        sta Q32+2
        lda PP32+3
        sta Q32+3
        ldx RH
        ldz #0
.r:     lda [Q32],z
        sta [L32],z
        clc
        lda L32
        adc #8
        sta L32
        bcc .r1
        inc L32+1
.r1:    clc
        lda Q32
        adc RW
        sta Q32
        lda Q32+1
        adc RW+1
        sta Q32+1
        bcc .r2
        inc Q32+2
.r2:    dex
        bne .r
        inc PCX
        bne .x
        inc PCX+1
        lbra .x

; L32 = the framebuffer at FX, RY: (FX >> 3) x 1600 + FX & 7 + RY x 8
colbase:
        lda FX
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
.c:     lda RY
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
        jsr ptrbank             ; (the screen, or the hidden view while it is drawn - b1049)
        rts

; RX RY RW RH = panel PNK's rectangle
pnrect: lda PNK
        tax
        asl a
        tay
        lda PNX,y
        sta RX
        lda PNX+1,y
        sta RX+1
        lda PNY,x
        sta RY
        lda PNW,y
        sta RW
        lda PNW+1,y
        sta RW+1
        lda PNH,x
        sta RH
        rts

; its place the HUD's picture again (HUDNOW's), then the view, the HUD's pieces and panels
pnchanged:
        lda #0
        sta FX
        sta FX+1
.x:     lda FX+1
        cmp RW+1
        bne .x1
        lda FX
        cmp RW
.x1:    lbcs .d
        clc
        lda RX
        adc FX
        sta PCX
        lda RX+1
        adc FX+1
        sta PCX+1
        lda FX
        pha
        lda FX+1
        pha
        lda PCX
        sta FX
        lda PCX+1
        sta FX+1
        jsr colbase
        pla
        sta FX+1
        pla
        sta FX
        lda L32                 ; the HUD's picture: the same place in it
        sta Q32
        lda L32+1
        sta Q32+1
        lda HUDNOW
        bne .alt
        lda #((HUDFB >> 16) & 255)
        sta Q32+2
        lda #(HUDFB >> 24)
        sta Q32+3
        bra .hs
.alt:   clc
        adc #$77
        sta Q32+2
        lda #$08
        sta Q32+3
.hs:    ldx RH
        ldz #0
.r:     lda HASHUD
        beq .b
        lda [Q32],z
.b:     sta [L32],z
        clc
        lda L32
        adc #8
        sta L32
        bcc .r1
        inc L32+1
.r1:    clc
        lda Q32
        adc #8
        sta Q32
        bcc .r2
        inc Q32+1
.r2:    dex
        bne .r
        inc FX
        lbne .x
        inc FX+1
        lbra .x
.d:     jsr drawview
        jmp livedraw

; A = a key while walking: a panel's key (not switched off) opens or closes it; the controls off: nothing. Carry set: taken.
panelkey:
        cmp #'A'
        bcc .k
        cmp #'Z'+1
        bcs .k
        ora #$20
.k:     sta PNKK
        lda CINON
        ora CTLOFF
        ora SCENEON
        bne .no
        ldx #0
.l:     cpx PNN
        bcs .no
        lda PNKEYOFF,x
        bne .n
        lda PNKEY,x
        beq .n
        cmp PNKK
        bne .n
        lda #2                  ; toggled
        jsr pnset
        sec
        rts
.n:     inx
        bra .l
.no:    clc
        rts

; panel X: A 0 open, 1 closed, 2 toggled - drawn again
pnset:  stx PNK
        sta PNV
        txa
        jsr pnisopen
        lda #0
        rol a
        sta PNWAS               ; open now
        lda PNV
        cmp #2
        bne .v
        lda PNWAS
        beq .op
        bra .cl
.v:     cmp #0
        bne .cl
.op:    lda #1
        bra .st
.cl:    lda #2
.st:    ldx PNK
        sta PNST,x
        jsr pnrect
        jmp pnchanged

; EXT 46 4 PANEL p v (5 bytes: 0 open, 1 closed, 2 toggled) / 5 KEY p on (5)
xtpanel:
        ldz #2
        lda [TALKW],z
        sta PNV
        ldz #3
        lda [TALKW],z
        tax
        ldz #4
        lda [TALKW],z
        cpx PNN
        bcs .o
        ldy PNV
        cpy #4
        bne .key
        jsr pnset
        bra .o
.key:   eor #1                  ; KEY p on: on 1 - its key works
        sta PNKEYOFF,x
.o:     lda #5
        jsr tpcadd
        jmp runtalk

RX:     .word 0
RY:     .byte 0
RW:     .word 0
RH:     .byte 0
FX:     .word 0
PCX:    .word 0
Q0:     .byte 0
Q1:     .byte 0
PNJ:    .byte 0
PNK:    .byte 0
PNV:    .byte 0
PNWAS:  .byte 0
PNKK:   .byte 0
