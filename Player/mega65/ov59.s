; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 59: THE HUD'S PARTY LIST (b1113 - the IIgs's partylist.s, the Windows
; U6GameWindow.PartyList.cs): a row per party member (the Avatar first) - its sprite, name and hit points where the HUD Editor's
; row puts them; the name's colour and a little icon for the ailment it shows (overlay 20's queue: the oldest till it ends); the
; hit points' colour by health; more members than rows: the down arrow. GAME.DAT's "partylist": 40 words (+0 present, +2 x, +4 y,
; +6 width, +8 rows, +10 row height, +12 shows 1 sprite 2 name 4 hp, +14..+28 sprite / name / hp / icon x y, +30 the name's
; colour, +32 + k x 4 (below %, colour) k 0-3, +48 + a x 4 (colour, icon) a 0-6, +76 up arrow, +78 down arrow) or one 0.
        jmp pldraw              ; +0 the list drawn (the core's plcheck)

pldraw: lda PLON
        bne .ld
        lda #M_PARTYLIST        ; the first time: its words
        jsr part
        ldz #0
        ldy #0
.c:     lda [P32],z
        sta PLT,y
        iny
        inz
        cpz #80
        bne .c
        lda PLT
        ora PLT+1
        bne .on
        lda #2
        sta PLON
        rts
.on:    lda #1
        sta PLON
.ld:    lda PLT+2               ; its background back: x, y, width, rows x row height
        sta LVCX
        lda PLT+3
        sta LVCX+1
        lda PLT+4
        sta LVCY
        lda PLT+6
        sta LVE+8
        lda PLT+7
        sta LVE+9
        lda #0
        ldx PLT+8
.mh:    beq .mhd
        clc
        adc PLT+10
        dex
        bra .mh
.mhd:   sta LVE+10
        sta PLH
        jsr restore
        lda #0
        sta PLI
.r:     lda PLI
        cmp PLT+8
        lbcs .arrows
        lda PLI
        bne .mem
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        bra .row
.mem:   sec
        sbc #1
        cmp PARTYN
        lbcs .arrows
        sta T3                  ; PARTYP + (i - 1) x 64
        lda #0
        sta T4
        ldx #6
.x64:   asl T3
        rol T4
        dex
        bne .x64
        clc
        lda PARTYP
        adc T3
        sta WP
        lda PARTYP+1
        adc T4
        sta WP+1
        lda PARTYP+2
        adc #0
        sta WP+2
        lda PARTYP+3
        sta WP+3
.row:   lda PLT+4               ; its top: y + i x row height
        ldx PLI
.ry:    beq .ryd
        clc
        adc PLT+10
        dex
        bra .ry
.ryd:   sta PLY0
        lda #<(OV+18)           ; the ailment it shows (overlay 20): 0-6, else $FF
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #20
        jsr ovcall
        ldx #$ff
        cmp #0
        beq .noa
        ldx #0
.ab:    lsr a
        bcs .noa
        inx
        bra .ab
.noa:   stx PLA
        lda PLT+12              ; the sprite (the Avatar: his own - AVFIRST, or Change Look's AVREC + 4 - as the core draws him)
        and #1
        beq .nsp
        ldz #4
        lda [WP],z
        sta SPR
        inz
        lda [WP],z
        sta SPR+1
        lda PLI
        bne .sp
        lda LKAV
        bne .sp
        lda AVFIRST
        sta SPR
        lda AVFIRST+1
        sta SPR+1
.sp:
        lda PLT+14
        ldx PLT+15
        ldy PLT+16
        jsr plspr
.nsp:   lda PLT+12              ; the name
        and #2
        beq .nnm
        jsr wpname              ; (FP32: its words)
        ldz #0
        ldy #0
.nc:    lda [FP32],z
        sta PLBUF,y
        beq .nd
        iny
        inz
        cpz #24
        bne .nc
        lda #0
        sta PLBUF,y
.nd:    lda PLT+30              ; its colour: the ailment's, else the list's, else the text's
        ldx PLT+31
        jsr plcol
        lda PLA
        cmp #$ff
        beq .nk
        asl a
        asl a
        tax
        lda PLT+48,x
        ldy PLT+49,x
        cpy #$ff
        beq .nk
        sta PLCOL
.nk:    lda PLT+18
        ldx PLT+19
        ldy PLT+20
        jsr pltext
.nnm:   lda PLT+12              ; the hit points: now / most, in their health's colour
        and #4
        lbeq .icon
        ldz #C_HP
        lda [WP],z
        sta PLHP
        inz
        lda [WP],z
        sta PLHP+1
        bpl .hp0
        lda #0
        sta PLHP
        sta PLHP+1
.hp0:   ldz #C_MAXHP
        lda [WP],z
        sta PLMX
        inz
        lda [WP],z
        sta PLMX+1
        ora PLMX
        bne .mx
        inc PLMX
.mx:    lda PLHP                ; hp x 100
        sta MA
        lda PLHP+1
        sta MA+1
        lda #100
        ldx #0
        jsr mul16
        ldx #3
.sv:    lda MR,x
        sta PLP,x
        dex
        bpl .sv
        lda #$ff                ; the text's colour, unless a "below" fits: the lowest that does
        ldx #$ff
        jsr plcol
        ldx #12
.hc:    stx PLK
        lda PLT+32,x
        ora PLT+33,x
        beq .hn
        lda PLT+32,x
        sta MA
        lda PLT+33,x
        sta MA+1
        lda PLMX
        ldx PLMX+1
        jsr mul16               ; below x most
        ldx PLK
        lda PLP+2               ; hp x 100 < below x most?
        cmp MR+2
        bcc .fit
        bne .hn
        lda PLP+1
        cmp MR+1
        bcc .fit
        bne .hn
        lda PLP
        cmp MR
        bcs .hn
.fit:   lda PLT+35,x
        cmp #$ff
        beq .hn
        lda PLT+34,x
        sta PLCOL
.hn:    ldx PLK
        dex
        dex
        dex
        dex
        bpl .hc
        lda PLHP                ; "12/30"
        sta EXA
        lda PLHP+1
        sta EXA+1
        ldx #0
        jsr decimal
        lda #'/'
        sta NUMBUF,x
        inx
        lda PLMX
        sta EXA
        lda PLMX+1
        sta EXA+1
        jsr decimal
        ldx #0
.hb:    lda NUMBUF,x
        sta PLBUF,x
        beq .hbd
        inx
        cpx #23
        bcc .hb
.hbd:   lda PLT+22
        ldx PLT+23
        ldy PLT+24
        jsr pltext
.icon:  lda PLA                 ; the ailment's little icon
        cmp #$ff
        beq .nxt
        asl a
        asl a
        tax
        lda PLT+50,x
        sta SPR
        lda PLT+51,x
        sta SPR+1
        lda PLT+26
        ldx PLT+27
        ldy PLT+28
        jsr plspr
.nxt:   inc PLI
        jmp .r
.arrows:
        lda PARTYN              ; more members than rows: the down arrow, bottom right
        clc
        adc #1
        cmp PLT+8
        beq .o
        bcc .o
        lda PLT+78
        sta SPR
        lda PLT+79
        sta SPR+1
        lda PLT+4               ; (at x + width - 8, y + height - 8: relative to the row's top-left)
        sta PLY0
        sec
        lda PLT+6
        sbc #8
        pha
        lda PLT+7
        sbc #0
        tax
        sec
        lda PLH
        sbc #8
        tay
        pla
        jsr plspr
.o:     rts

; A / X = a colour word ($FFFF: the text's): PLCOL
plcol:  cpx #$ff
        bne .s
        cmp #$ff
        bne .s
        lda TXTCOL
.s:     and #15
        sta PLCOL
        rts

; SPR at (list x + A/X, PLY0 + Y) - $FFFF none
plspr:  sta PLXA
        stx PLXA+1
        sty PLDY
        lda SPR
        and SPR+1
        cmp #$ff
        beq .o
        jsr sprsetup
        clc
        lda PLT+2
        adc PLXA
        and #$fe
        sta X0
        lda PLT+3
        adc PLXA+1
        sta X0+1
        clc
        lda PLY0
        adc PLDY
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

; PLBUF at (list x + A/X, PLY0 + Y) in PLCOL
pltext: sta PLXA
        stx PLXA+1
        sty PLDY
        lda TXTCOL
        sta PLSVC
        lda PENX
        pha
        lda PENX+1
        pha
        lda PENY
        pha
        lda PLCOL
        jsr setcolor
        clc
        lda PLT+2
        adc PLXA
        sta PENX
        lda PLT+3
        adc PLXA+1
        sta PENX+1
        clc
        lda PLY0
        adc PLDY
        clc
        adc #8
        sta PENY
        ldx #0
.d:     lda PLBUF,x
        beq .e
        phx
        jsr drawch
        plx
        inx
        bra .d
.e:     pla
        sta PENY
        pla
        sta PENX+1
        pla
        sta PENX
        lda PLSVC
        jmp setcolor

; MR (4 bytes) = MA (16) x A / X (16) (overlay 57's)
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

; the HUD's background back on a rectangle (overlay 8's restore: LVCX, LVCY, LVE+8 w, LVE+10 h)
restore:
        lda LVCX+1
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
        lda LVE+10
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
        lda LVCY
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
        lda RH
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
HUDPIC = $8140000

PLT:    .fill 80
PLI:    .byte 0
PLY0:   .byte 0
PLDY:   .byte 0
PLXA:   .word 0
PLH:    .byte 0
PLA:    .byte 0
PLK:    .byte 0
PLCOL:  .byte 0
PLSVC:  .byte 0
PLHP:   .word 0
PLMX:   .word 0
PLP:    .fill 4
PLBUF:  .fill 25
MA:     .word 0
MB:     .word 0
MC:     .fill 4
MR:     .fill 4
LVCX:   .word 0
LVCY:   .byte 0
LVE:    .fill 12
RC0:    .byte 0
RC1:    .byte 0
RH:     .byte 0
