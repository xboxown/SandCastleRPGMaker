; Sandcastle RPG Maker - Apple IIgs player: the HUD's Weights piece and Ultima 6's equipped limit, as the Windows Ultima 6
; engine (U6GameWindow.U6Hud.cs Weights, U6GameWindow.Weight.cs CheckEquippedWeight; the user, issues.odt 2026-12-14):
; under the paper doll "E:3/23s I:9/46s" - E what the shown member wears and holds (at most their Strength: more can't be
; readied - "Too heavy!"), I everything they carry (at most 2 x Strength, moves.s WeightCheck). Weights are moves.s's, in
; tenths of a stone, by name. GAME.DAT version 80 (qty.s): the piece's x ($FFFF none), y, width, height, colour, its words
; (a length byte, the text, 0: \1 E, \2 E's most, \3 I, \4 I's most).

; The piece, in the inventory view (after the grid and the slots are drawn - RefreshInventory, inventory.s).
DrawWeights:
        lda WtX
        cmp #$FFFF
        bne .some
        rts
.some:  lda PanelView
        beq .inv
        rts
.inv:   lda ItemPtr
        pha
        lda ItemPtr+2
        pha
        lda MP
        pha
        lda MP+2
        pha
        lda CurOwner
        sta MvWOwner
        jsr OwnerStrength       ; (moves.s) A = their Strength
        bcs .st
        lda #10
.st:    sta WtStr
        jsr WornTenths          ; WtE
        lda #$FFFF              ; I: everything they carry (moves.s WeighOne - nothing being taken)
        sta MvWIdx
        stz MvWSum
        stz MvWAdd
        stz MvWI
.l:     lda MvWI
        cmp ObjCount
        bcs .ld
        jsr WeighOne
        inc MvWI
        bra .l
.ld:    lda MvWSum
        sta WtI
        ldx #0                  ; the words into StatBuf
        ldy #0
.c:     lda WtPat,y
        and #$00FF
        beq .end
        iny
        cmp #5
        bcs .lit
        phy
        cmp #1
        bne .c2
        lda WtE
        bra .num
.c2:    cmp #2
        bne .c3
        lda WtStr               ; E's most: Strength, in tenths
        jsr Tenths
        bra .num
.c3:    cmp #3
        bne .c4
        lda WtI
        bra .num
.c4:    lda WtStr               ; I's most: 2 x Strength
        asl a
        jsr Tenths
.num:   jsr WtNum
        ply
        bra .c
.lit:   sep #$20
        .a8
        sta StatBuf,x
        rep #$20
        .a16
        inx
        bra .c
.end:   sep #$20
        .a8
        lda #0
        sta StatBuf,x
        rep #$20
        .a16
        lda WtX                 ; drawn
        sta RX
        lda WtY
        sta RY
        lda WtW
        sta RW
        lda WtH
        sta RH
        jsr RestoreRect         ; (talk.s)
        lda WtCol
        cmp #$FFFF
        bne .col
        lda TxtColor
.col:   jsr SetColor
        lda WtX
        pha
        lda WtY
        clc
        adc #8
        pha
        tool $3A04              ; MoveTo
        lda MyBank
        pha
        pea StatBuf
        tool $A604              ; DrawCString
        pla
        sta MP+2
        pla
        sta MP
        pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        rts

; A = stones: A = tenths of a stone (x 10).
Tenths:
        asl a
        sta T4
        asl a
        asl a
        clc
        adc T4
        rts

; A = tenths of a stone, X = where in StatBuf: written as stones - "12", or "0.5" with a part of one; X past it.
WtNum:
        stz WtQ
.d:     cmp #10
        bcc .r
        sec
        sbc #10
        inc WtQ
        bra .d
.r:     sta WtRem
        lda WtQ
        jsr Decimal             ; (stats.s)
        lda WtRem
        beq .o
        clc
        adc #'0'                ; ".n": the dot, then the digit
        xba
        ora #'.'
        sep #$20
        .a8
        sta StatBuf,x
        xba
        sta StatBuf+1,x
        rep #$20
        .a16
        inx
        inx
.o:     rts

; WtE = what the owner MvWOwner wears and holds (worn: carried, a slot in the flags' top bits), in tenths; ItemPtr lost.
WornTenths:
        stz WtE
        stz WtK
.l:     lda WtK
        cmp ObjCount
        bcs .d
        jsr ObjAt
        ldy #6
        lda [ItemPtr],y
        and #32+64+256
        cmp #64                 ; carried, not gone, not in a bag
        bne .n
        lda [ItemPtr],y
        and #$F000              ; worn
        beq .n
        ldy #14
        lda [ItemPtr],y
        cmp MvWOwner
        bne .n
        lda WtK
        cmp WtSkip              ; (the thing being readied, already worn elsewhere: not twice)
        beq .n
        ldy #8
        lda [ItemPtr],y
        jsr NameWt              ; (moves.s)
        clc
        adc WtE
        bcc .s
        lda #$FFFF
.s:     sta WtE
.n:     inc WtK
        bra .l
.d:     rts

; Readying thing A (its number) for the shown member (CurOwner): carry set if what they wear and hold stays within their
; Strength; else "Too heavy!" told, carry clear (wear.s WearUse / ReadyIn). ItemPtr and MP kept.
WearWeightOk:
        sta WtSkip
        lda ItemPtr
        pha
        lda ItemPtr+2
        pha
        lda MP
        pha
        lda MP+2
        pha
        lda CurOwner
        sta MvWOwner
        jsr OwnerStrength
        bcc .ok                 ; (not one who is weighed)
        jsr Tenths
        sta WtMost
        jsr WornTenths
        lda WtSkip
        jsr ObjAt
        ldy #8
        lda [ItemPtr],y
        jsr NameWt
        clc
        adc WtE
        bcs .heavy
        cmp WtMost
        beq .ok
        bcs .heavy
.ok:    lda #$FFFF
        sta WtSkip
        jsr .back
        sec
        rts
.heavy: lda #$FFFF
        sta WtSkip
        jsr .back
        lda #W_TOOHEAVY         ; (moves.s)
        jsr Format
        clc
        rts
.back:  pla                     ; (the return address kept over the restore)
        sta WtRet
        pla
        sta MP+2
        pla
        sta MP
        pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        lda WtRet
        pha
        rts

WtX:      .dw $FFFF
WtY:      .dw 0
WtW:      .dw 0
WtH:      .dw 0
WtCol:    .dw $FFFF
WtLen:    .dw 0
WtPat:    .ds 42
WtStr:    .dw 0
WtE:      .dw 0
WtI:      .dw 0
WtQ:      .dw 0
WtRem:    .dw 0
WtK:      .dw 0
WtSkip:   .dw $FFFF
WtMost:   .dw 0
WtRet:    .dw 0
