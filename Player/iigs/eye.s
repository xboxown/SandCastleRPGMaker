; Sandcastle RPG Maker - Apple IIgs player: Ultima 6's Peer and Wizard Eye, as the Windows Ultima 6 engine (U6GameWindow.MapView.cs,
; .WizardEye.cs; the user, issues.odt 2026-12-14) - their spells, a map object set to them, the Show Map View and Wizard Eye
; commands.
;  - Map view (EXT 55 MAPVIEW mark around size): the land drawn small over the Game View - each square one colour (its tile's
;    middle pixel), 2 x 2 pixels or more - the whole map, or Peer's square of size squares round the party (cropped to what
;    fits); the party a square in the brightest colour. A key or a click puts it away (the event goes on then).
;  - Wizard Eye (EXT 56 EYE range moves): the camera held on an eye (ext.s CamOn 1 - lit, all seen, as a cutscene); Mode 20:
;    the arrows move it a square - never further than range from where it started; each is a move; Escape or the last
;    move brings the view back. The event goes on then.

; ---- the map view ----
XtMapView:
        iny
        lda [TalkPtr],y
        and #$00FF
        sta MvMark
        iny
        lda [TalkPtr],y
        and #$00FF
        sta MvAround
        iny
        lda [TalkPtr],y
        sta MvSize
        jsr ShowMapView         ; till a key or a click; then the event goes on
        jsr MvWait
        lda #6
        jmp Next

; The Peer spell and a peer gem (magic.s, travel.s): the map view round the party, no event waiting.
PeerNow:
        lda #1
        sta MvMark
        sta MvAround
        lda #64
        sta MvSize
        jsr ShowMapView
        jmp MvWait

; Till a key or a click: then the view as it was.
MvWait:
.l:     pha
        pea $000A
        pea #bank(EvRec)
        pea #EvRec
        tool $0A06              ; GetNextEvent
        pla
        beq .l
        stz MvOn
        jmp DrawView

; The map view drawn: MvAround 0 the whole map; else MvSize squares round the party. Cropped to the Game View at 2 x 2.
ShowMapView:
        lda #1
        sta MvOn
        lda VCols               ; the Game View in pixels: 16 a cell
        asl a
        asl a
        asl a
        asl a
        sta MvVW
        lda VRows
        asl a
        asl a
        asl a
        asl a
        sta MvVH
        lda MapW                ; squares shown: the map, or Peer's square
        sta MvW
        lda MapH
        sta MvH
        lda MvAround
        beq .fit
        lda MvSize
        cmp MvW
        bcs .fw
        sta MvW
.fw:    lda MvSize
        cmp MvH
        bcs .fit
        sta MvH
.fit:   lda MvVW                ; at most a square every 2 pixels across / down
        lsr a
        cmp MvW
        bcs .k
        sta MvW
.k:     lda MvVH
        lsr a
        cmp MvH
        bcs .k2
        sta MvH
.k2:    lda MvVW                ; k: the pixels a square (even, at least 2)
        ldx #0
        jsr MvDiv               ; X = MvVW / MvW
        stx MvK
        lda MvVH
        ldx #1
        jsr MvDiv
        cpx MvK
        bcs .kk
        stx MvK
.kk:    lda MvK
        and #$FFFE
        cmp #2
        bcs .ke
        lda #2
.ke:    sta MvK
        lda MvW                 ; the corner: round the party, inside the map
        lsr a
        sta T5
        lda PX
        sec
        sbc T5
        jsr MvClampX
        sta MvX0
        lda MvH
        lsr a
        sta T5
        lda PY
        sec
        sbc T5
        jsr MvClampY
        sta MvY0
        ; black over the Game View, then the squares
        stz MvRow
.br:    lda MvRow
        cmp MvVH
        bcs .bd
        lda VY
        clc
        adc MvRow
        jsr MvRowAddr           ; X = the row's first byte of the view
        ldy MvVW
.bc:    lda #0
        sep #$20
        .a8
        sta >$E10000,x
        rep #$20
        .a16
        inx
        dey
        dey
        bne .bc
        inc MvRow
        bra .br
.bd:    stz MvCy
.cy:    lda MvCy
        cmp MvH
        bcc .cyo
        brl .mark
.cyo:   stz MvCx
.cx:    lda MvCx
        cmp MvW
        bcs .ncy
        lda MvX0
        clc
        adc MvCx
        tax
        lda MvY0
        clc
        adc MvCy
        tay
        jsr MapTile             ; its tile ($FFFF none)
        cmp #$FFFF
        beq .blk
        jsr TileMid             ; A = its middle pixel's colour (a nibble)
        bra .put
.blk:   lda #0
.put:   jsr MvSquare
        inc MvCx
        bra .cx
.ncy:   inc MvCy
        bra .cy
.mark:  lda MvMark
        beq .done
        lda PX
        sec
        sbc MvX0
        sta MvCx
        lda PY
        sec
        sbc MvY0
        sta MvCy
        lda Bright
        and #$000F
        jsr MvSquare
.done:  rts

; A = PX - width/2 shifted: within 0 .. MapW - MvW.
MvClampX:
        bmi .z
        sta T4
        lda MapW
        sec
        sbc MvW
        cmp T4
        bcs .ok
        rts
.ok:    lda T4
        rts
.z:     lda #0
        rts
MvClampY:
        bmi .z
        sta T4
        lda MapH
        sec
        sbc MvH
        cmp T4
        bcs .ok
        rts
.ok:    lda T4
        rts
.z:     lda #0
        rts

; A / (X 0: MvW, 1: MvH) -> X the whole part.
MvDiv:
        sta T4
        lda MvW
        cpx #0
        beq .w
        lda MvH
.w:     sta T5
        ldx #0
        lda T5
        beq .o
        lda T4
.l:     cmp T5
        bcc .o
        sec
        sbc T5
        inx
        bra .l
.o:     rts

; A = a screen row: X = its first byte inside the Game View ($E1/2000 + row x 160 + VX / 2).
MvRowAddr:
        asl a
        asl a
        asl a
        asl a
        asl a                   ; x 32
        sta T4
        asl a
        asl a                   ; x 128
        clc
        adc T4                  ; x 160
        clc
        adc #$2000
        sta T4
        lda VX
        lsr a
        clc
        adc T4
        tax
        rts

; Square MvCx, MvCy (of the view) filled with colour A (a nibble): MvK x MvK pixels.
MvSquare:
        and #$000F
        sta T4
        asl a
        asl a
        asl a
        asl a
        ora T4
        sta MvByte              ; two pixels of it
        lda MvCy
        ldx MvK
        jsr MvMul               ; A = MvCy x MvK
        sta MvPy
        stz MvYy
.r:     lda MvYy
        cmp MvK
        bcs .o
        lda VY
        clc
        adc MvPy
        clc
        adc MvYy
        jsr MvRowAddr
        stx MvAt
        lda MvCx
        ldx MvK
        jsr MvMul
        lsr a                   ; bytes across
        clc
        adc MvAt
        tax
        lda MvK
        lsr a
        tay
.b:     lda MvByte
        sep #$20
        .a8
        sta >$E10000,x
        rep #$20
        .a16
        inx
        dey
        bne .b
        inc MvYy
        bra .r
.o:     rts

; A x X (small numbers) -> A.
MvMul:
        stx T5
        sta T4
        lda #0
.l:     ldx T5
        beq .o
        clc
        adc T4
        dec T5
        bra .l
.o:     rts

; A = a tile's number: A = its middle pixel's colour (pixel 8, 8: byte 68's high nibble).
TileMid:
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a                   ; x 128
        clc
        adc #68
        tay
        lda [TilesPtr],y
        and #$00F0
        lsr a
        lsr a
        lsr a
        lsr a
        rts

; ---- Wizard Eye ----
XtEye:
        iny
        lda [TalkPtr],y
        sta EyRange
        iny
        iny
        lda [TalkPtr],y
        sta EyMoves
        lda TPC
        clc
        adc #6
        sta EyPC
        lda #1
        sta EyTalk
        jmp EyeOpen

; The Wizard Eye spell and a crystal ball: 20 squares, 25 moves, no event waiting.
EyeNow:
        lda #20
        sta EyRange
        lda #25
        sta EyMoves
        stz EyTalk
EyeOpen:
        lda PX
        sta EyFX
        sta CamX
        lda PY
        sta EyFY
        sta CamY
        lda #1
        sta CamOn               ; held: lit, all seen (ext.s, sight.s, look.s)
        lda #20
        sta Mode
        jmp DrawView

; A key while the eye is open (Mode 20): an arrow moves it, Escape closes it.
EyeKey:
        cmp #$1B
        bne .k
        jmp EyeShut
.k:
        ldx #0
        ldy #0
        cmp #$08
        bne .r
        ldx #$FFFF
.r:     cmp #$15
        bne .d
        ldx #1
.d:     cmp #$0A
        bne .u
        ldy #1
.u:     cmp #$0B
        bne .go
        ldy #$FFFF
.go:    stx EyDX
        sty EyDY
        lda EyDX
        ora EyDY
        bne .mv
        rts
.mv:    lda CamX
        clc
        adc EyDX
        sta T4
        bmi .no
        cmp MapW
        bcs .no
        sec
        sbc EyFX
        jsr AbsX
        cmp EyRange
        beq .xok
        bcs .no
.xok:   lda CamY
        clc
        adc EyDY
        sta T5
        bmi .no
        cmp MapH
        bcs .no
        sec
        sbc EyFY
        jsr AbsY
        cmp EyRange
        beq .yok
        bcs .no
.yok:   lda T4
        sta CamX
        lda T5
        sta CamY
        jsr DrawView
        dec EyMoves
        beq .sh
        bmi .sh
.no:    rts
.sh:    jmp EyeShut

EyeShut:
        stz CamOn
        stz Mode
        jsr DrawView
        lda EyTalk
        beq .p
        stz EyTalk
        lda #3
        sta Mode
        lda EyPC
        sta TPC
        jmp RunTalk
.p:     jmp PromptLine

MvOn:     .dw 0
MvMark:   .dw 0
MvAround: .dw 0
MvSize:   .dw 64
MvTalk:   .dw 0
MvPC:     .dw 0
MvVW:     .dw 0
MvVH:     .dw 0
MvW:      .dw 0
MvH:      .dw 0
MvK:      .dw 2
MvX0:     .dw 0
MvY0:     .dw 0
MvRow:    .dw 0
MvCx:     .dw 0
MvCy:     .dw 0
MvByte:   .dw 0
MvPy:     .dw 0
MvYy:     .dw 0
MvAt:     .dw 0
EyRange:  .dw 20
EyMoves:  .dw 25
EyPC:     .dw 0
EyTalk:   .dw 0
EyFX:     .dw 0
EyFY:     .dw 0
EyDX:     .dw 0
EyDY:     .dw 0
