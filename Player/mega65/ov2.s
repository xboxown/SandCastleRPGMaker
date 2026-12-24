; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 2 - EXT 40 LOG (words caught), EXT 45 SCENE 0-5 (the IIgs's scene.s:
; Begin Scene, Scene Picture, Scene Text, Scene Wait For Key, Scene Remove, End Scene). b922. The scene's state: the core's.
W_LOGERR = 120
        jmp xtlog
        jmp xtscene
        jmp scenedraw

; EXT 40 LOG mode (3 bytes): 0 a line begins (what SAY / SAYF print goes into LOGBUF), 1 the line written (no LOG.TXT on the
; MEGA65: it ends), 2 "Log error generated."
xtlog:  ldz #2
        lda [TALKW],z
        beq .begin
        cmp #1
        beq .write
        jsr newline
        lda #W_LOGERR
        ldx #0
        jsr format
        bra .done
.begin: lda #1
        sta LOGON
        lda #0
        sta LOGLEN
        bra .done
.write: lda #0
        sta LOGON
.done:  lda #3
        jsr tpcadd
        jmp runtalk

; EXT 45 SCENE mode ...
xtscene:
        lda #0                  ; (the words caught for it: in LOGBUF)
        sta LOGON
        ldz #2
        lda [TALKW],z
        cmp #0
        bne .m1
        jmp scbegin
.m1:    cmp #1
        bne .m2
        jmp scpic
.m2:    cmp #2
        bne .m3
        jmp sctext
.m3:    cmp #3
        bne .m4
        jmp scwait
.m4:    cmp #4
        bne .m5
        jmp scremove
.m5:    cmp #5
        bne .later
        jmp scend
.later: cmp #10                 ; 6-9, making a character: overlay 42
        bcs .lt2
        sec
        sbc #6
        sta T3
        asl a
        clc
        adc T3
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #42
        jmp ovcall
.lt2:   jmp endtalk

; a colour word (A low, X high): an IIgs colour (0-15; bit 15: a [COLOR] slot - its low bits) as the MEGA65's
colof:  jsr colix
        tax
        lda COLMAP,x
        rts
; the same as the IIgs palette's number (0-15: the text's colours are kept so)
colix:  cpx #$80
        bcc .p
        and #63                 ; a slot: the palette colour it was given
        tax
        lda COLTAB,x
.p:     and #15
        rts

; 0 BEGIN u8 area (0 the whole screen, 1 the Game View), u16 colour (6 bytes)
scbegin:
        ldz #4
        jsr tword
        jsr colof
        sta SCNCOL
        ldz #3
        lda [TALKW],z
        bne .v
        lda #0
        sta SCNX
        sta SCNX+1
        sta SCNY
        lda #<320
        sta SCNW
        lda #>320
        sta SCNW+1
        lda #200
        sta SCNH
        bra .r
.v:     lda VXL
        sta SCNX
        lda #0
        sta SCNX+1
        sta SCNW+1
        lda VYL
        sta SCNY
        lda VCL
        asl a
        asl a
        asl a
        asl a
        sta SCNW
        lda VRL
        asl a
        asl a
        asl a
        asl a
        sta SCNH
.r:     ldx #0
        lda #0
.z:     sta SCKIND,x
        inx
        cpx #SC_N
        bne .z
        lda #1
        sta SCENEON
        jsr scenedraw
        lda #6
        jsr tpcadd
        jmp runtalk

; 1 PICTURE u16 pic, u16 x, u16 y, u16 name (11 bytes)
scpic:  lda SCENEON
        beq .o
        ldz #9
        jsr tword
        jsr partslot
        bcs .o
        lda #1
        sta SCKIND,x
        txa
        asl a
        tay
        lda SNAME
        sta SCNAME,y
        lda SNAME+1
        sta SCNAME+1,y
        ldz #3
        lda [TALKW],z
        sta SCPIC,y
        inz
        lda [TALKW],z
        sta SCPIC+1,y
        ldz #5
        lda [TALKW],z
        sta SCPX,y
        inz
        lda [TALKW],z
        sta SCPX+1,y
        ldz #7
        lda [TALKW],z
        sta SCPY,y
        inz
        lda [TALKW],z
        sta SCPY+1,y
        jsr scenedraw
.o:     lda #11
        jsr tpcadd
        jmp runtalk

; 2 TEXT u16 x, u16 y, u16 w, u16 colour, u16 name, u8 where (14 bytes): LOGBUF's words on the scene (where 0, a scene up),
; else in the text area
sctext: ldx LOGLEN
        lda #0
        sta LOGBUF,x
        ldz #13
        lda [TALKW],z
        lbne .area
        lda SCENEON
        lbeq .area
        ldz #11
        jsr tword
        jsr partslot
        lbcs .o
        lda #2
        sta SCKIND,x
        stx SI
        txa
        asl a
        tay
        lda SNAME
        sta SCNAME,y
        lda SNAME+1
        sta SCNAME+1,y
        ldz #3
        lda [TALKW],z
        sta SCPX,y
        inz
        lda [TALKW],z
        sta SCPX+1,y
        ldz #5
        lda [TALKW],z
        sta SCPY,y
        ldz #7                  ; the width (0: to the scene's edge)
        lda [TALKW],z
        sta SCPW,y
        inz
        lda [TALKW],z
        sta SCPW+1,y
        ora SCPW,y
        bne .w
        sec
        lda SCNW
        sbc SCPX,y
        sta SCPW,y
        lda SCNW+1
        sbc SCPX+1,y
        sta SCPW+1,y
.w:     ldz #9
        jsr tword
        cmp #$ff                ; ($FFFF: the text's own colour)
        bne .c
        cpx #$ff
        bne .c
        lda TXTCOL
        bra .cs
.c:     jsr colix
.cs:    ldx SI
        sta SCPCOL,x
        lda SI                  ; the words: LOGBUF (at most 95 letters)
        jsr parttext
        ldz #0
.cp:    cpz LOGLEN
        bcs .ce
        cpz #95
        bcs .ce
        tza
        tax
        lda LOGBUF,x
        sta [FP32],z
        inz
        bra .cp
.ce:    lda #0
        sta [FP32],z
        jsr scenedraw
        bra .o
.area:  lda LOGLEN
        beq .o
        lda #<LOGBUF
        sta TP32
        lda #>LOGBUF
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jsr saytext
        jsr newline
.o:     lda #14
        jsr tpcadd
        jmp runtalk

; 3 WAITKEY (3 bytes): any key
scwait: jsr waitkey
        lda #3
        jsr tpcadd
        jmp runtalk

; 4 REMOVE u16 name (5 bytes): $FFFF everything (the colour stays)
scremove:
        ldz #3
        jsr tword
        sta SNAME
        stx SNAME+1
        ldx #0
.l:     lda SCKIND,x
        beq .n
        lda SNAME
        and SNAME+1
        cmp #$ff
        beq .k
        txa
        asl a
        tay
        lda SCNAME,y
        cmp SNAME
        bne .n
        lda SCNAME+1,y
        cmp SNAME+1
        bne .n
.k:     lda #0
        sta SCKIND,x
.n:     inx
        cpx #SC_N
        bne .l
        jsr scenedraw
        lda #5
        jsr tpcadd
        jmp runtalk

; 5 END (3 bytes): the scene goes, the HUD and the world come back
scend:  lda SCENEON
        beq .o
        lda #0
        sta SCENEON
        jsr hudall
        jsr drawview
.o:     lda #3
        jsr tpcadd
        jmp runtalk

; A (low), X (high) = a part's name: X = its place - the one with that name, else a free one; carry set: none free.
; SNAME = the name.
partslot:
        sta SNAME
        stx SNAME+1
        and SNAME+1
        cmp #$ff
        beq .free
        ldx #0
.f:     lda SCKIND,x
        beq .fn
        txa
        asl a
        tay
        lda SCNAME,y
        cmp SNAME
        bne .fn
        lda SCNAME+1,y
        cmp SNAME+1
        beq .ok
.fn:    inx
        cpx #SC_N
        bne .f
.free:  ldx #0
.e:     lda SCKIND,x
        beq .ok
        inx
        cpx #SC_N
        bne .e
        sec
        rts
.ok:    clc
        rts

; FP32 = part A's words (bank 5: SCTXT + A x 96 - m65data.s)
parttext:
        sta T3
        lda #0
        sta T4
        ldx #5                  ; x 32
.a:     asl T3
        rol T4
        dex
        bne .a
        lda T3                  ; x 96 = x 32 x 3
        sta T5
        lda T4
        sta T6
        asl T3
        rol T4
        clc
        lda T3
        adc T5
        sta T3
        lda T4
        adc T6
        sta T4
        clc
        lda #<SCTXT
        adc T3
        sta FP32
        lda #>SCTXT
        adc T4
        sta FP32+1
        lda #(SCTXT >> 16)
        sta FP32+2
        lda #0
        sta FP32+3
        rts

; the scene drawn: its colour over its area, then its parts in order
scenedraw:
        lda SCENEON
        bne .go
        rts
.go:    lda SCNX
        sta RXX
        lda SCNX+1
        sta RXX+1
        lda SCNY
        sta RYY
        lda SCNW
        sta RWW
        lda SCNW+1
        sta RWW+1
        lda SCNH
        sta RHH
        lda SCNCOL
        jsr fillrect
        lda #0
        sta SI
.l:     ldx SI
        lda SCKIND,x
        beq .n
        cmp #1
        bne .t
        txa                     ; a picture: its corner at the scene's + its own (x even)
        asl a
        tay
        lda SCPIC,y
        sta SPR
        lda SCPIC+1,y
        sta SPR+1
        clc
        lda SCPX,y
        adc SCNX
        and #$fe
        sta X0
        lda SCPX+1,y
        adc SCNX+1
        sta X0+1
        clc
        lda SCPY,y
        adc SCNY
        sta Y0
        lda #0
        adc #0
        sta Y0+1
        jsr sprsetup
        lda SCNX                ; (inside the scene)
        sta XBEG
        lda SCNX+1
        sta XBEG+1
        lda SCNY
        sta YBEG
        clc
        lda SCNX
        adc SCNW
        sta XEND
        lda SCNX+1
        adc SCNW+1
        sta XEND+1
        clc
        lda SCNY
        adc SCNH
        bcc .ye
        lda #200
.ye:    sta YEND
        jsr blit
        bra .n
.t:     jsr sceneline
.n:     inc SI
        lda SI
        cmp #SC_N
        lbne .l
        rts

; part SI's words at its place, wrapped to its width, in its colour - the text area's box, pen and colour borrowed
sceneline:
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
        lda SI
        asl a
        tay
        clc                     ; the box: x - 2, y - 1, the width (at least 16), down to the bottom
        lda SCPX,y
        adc SCNX
        sta TXL
        lda SCPX+1,y
        adc SCNX+1
        sta TXL+1
        sec
        lda TXL
        sbc #2
        sta TXL
        bcs .x
        dec TXL+1
.x:     clc
        lda SCPY,y
        adc SCNY
        sec
        sbc #1
        sta TYL
        lda #0
        sta TYL+1
        lda SCPW,y
        sta TWL
        lda SCPW+1,y
        sta TWL+1
        bne .wok
        lda TWL
        cmp #16
        bcs .wok
        lda #16
        sta TWL
.wok:   sec
        lda #200
        sbc TYL
        sta THL
        lda #0
        sta THL+1
        ldx SI
        lda SCPCOL,x
        sta TXTCOL
        clc                     ; the pen: the box's top left (textinit)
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
        lda SI
        jsr parttext
        ldx #3
.tp:    lda FP32,x
        sta TP32,x
        dex
        bpl .tp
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

; the rectangle RXX, RYY, RWW, RHH filled with colour A: whole 8-pixel columns by DMA, the edges pixel by pixel
fillrect:
        sta PIX
        lda RHH
        bne .go
        rts
.go:    clc                     ; REND = RXX + RWW
        lda RXX
        adc RWW
        sta REND
        lda RXX+1
        adc RWW+1
        sta REND+1
        lda RXX
        sta XX
        lda RXX+1
        sta XX+1
.col:   lda XX+1                ; XX < REND?
        cmp REND+1
        bcc .in
        bne .done
        lda XX
        cmp REND
        bcs .done
.in:    lda XX                  ; a whole column here (x & 7 = 0, x + 8 <= REND)?
        and #7
        bne .px
        clc
        lda XX
        adc #8
        sta T5
        lda XX+1
        adc #0
        cmp REND+1
        bcc .whole
        bne .px
        lda T5
        cmp REND
        beq .whole
        bcs .px
.whole: jsr fillcol
        clc
        lda XX
        adc #8
        sta XX
        bcc .col
        inc XX+1
        bra .col
.px:    lda RYY                 ; a pixel column
        sta YY
        ldy RHH
.pl:    phy
        jsr plot
        ply
        inc YY
        dey
        bne .pl
        inc XX
        bne .col
        inc XX+1
        bra .col
.done:  rts

; the 8-pixel column at XX (x & 7 = 0), rows RYY .. RYY + RHH: one DMA fill
fillcol:
        lda XX+1
        lsr a
        lda XX
        ror a
        lsr a
        lsr a
        tax                     ; its column
        lda RYY                 ; + RYY x 8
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
        lda COLHI,x
        adc T4
        sta DDST+1
        lda #(FB >> 16)
        sta DDST+2
        lda #0
        sta DMBD
        sta DMBS
        sta DSRC+1
        sta DSRC+2
        lda PIX                 ; the fill value: the source's low byte
        sta DSRC
        lda RHH                 ; RHH x 8 bytes
        sta DCNT
        lda #0
        sta DCNT+1
        asl DCNT
        rol DCNT+1
        asl DCNT
        rol DCNT+1
        asl DCNT
        rol DCNT+1
        lda #3
        sta DCMD
        lda #6
        sta DTRANS
        jmp dmago

SI:     .byte 0
SNAME:  .word 0
RXX:    .word 0
RYY:    .byte 0
RWW:    .word 0
RHH:    .byte 0
REND:   .word 0
SVBOX:  .fill 8
SVPX:   .word 0
SVPY:   .byte 0
SVCOL:  .byte 0
