; Sandcastle RPG Maker - Apple IIgs player: a bag with more cells than the grid scrolls, as the Windows Ultima 6 engine
; (U6GameWindow.U6Things.cs CarriedTotal / CarriedScroll / ScrollBag, U6Hud.cs the arrows; the user, issues.odt 2026-12-31: "so I
; can know that container can hold more and I can go up and down"). b1167.
;
; The open bag's cells: the grid's, its own (the Container Editor's Across x Down - the weights table's top byte, moves.s
; NameWt MvWtCap), or what it holds, whichever is most (64 at most). The cursor past the top or bottom row scrolls it a row; a
; small yellow arrow in the grid's right corner says there is more above or below.

BagScroll:
        lda InvMax
        sta BagTot
        lda OpenBag
        cmp BagOf
        beq .same
        sta BagOf
        stz BagTop
.same:  lda OpenBag
        cmp #$FFFF
        bne .bag
        stz BagTop
        stz BagLast
        stz BagFirst
        rts
.bag:   jsr ObjAt               ; its own cells
        ldy #8
        lda [ItemPtr],y
        jsr NameWt
        lda MvWtCap
        cmp BagTot
        bcc .c1
        sta BagTot
.c1:    stz BagCnt              ; what it holds (+ its own cell with no Character Sprite)
        lda CsW
        bne .c2
        inc BagCnt
.c2:    stz BagK
.cl:    lda BagK
        cmp ObjCount
        bcs .cd
        jsr ObjAt
        jsr Listed
        bcc .cn
        inc BagCnt
.cn:    inc BagK
        bra .cl
.cd:    lda BagCnt
        cmp BagTot
        bcc .c3
        sta BagTot
.c3:    lda BagTot
        cmp #64
        bcc .c4
        lda #64
        sta BagTot
.c4:    lda GridCols            ; its rows, less the grid's: the last first row
        beq .zero
        lda BagTot
        clc
        adc GridCols
        dec a
        ldx #0
.dv:    cmp GridCols
        bcc .dd
        sec
        sbc GridCols
        inx
        bra .dv
.dd:    txa
        sec
        sbc GridRows
        bpl .l0
.zero:  lda #0
.l0:    sta BagLast
        lda BagTop
        cmp BagLast
        bcc .t0
        lda BagLast
        sta BagTop
.t0:    stz BagFirst            ; the first cell shown: BagTop x GridCols
        ldx BagTop
.ml:    cpx #0
        beq .md
        lda BagFirst
        clc
        adc GridCols
        sta BagFirst
        dex
        bra .ml
.md:    rts

; The cursor past the top or bottom row of a bag that has more: it scrolls a row, the cursor where it is. T2 / T3: the arrow
; (ArrowDelta). Carry set: handled.
BagScrollKey:
        lda OpenBag
        cmp #$FFFF
        beq .no
        lda T2                  ; up or down only
        bne .no
        lda InvSel
        cmp InvMax
        bcs .no                 ; (not a grid cell)
        ldx #0                  ; its row
.r:     cmp GridCols
        bcc .rd
        sec
        sbc GridCols
        inx
        bra .r
.rd:    stx BagRow
        lda T3
        bmi .up
        beq .no
        lda BagRow              ; down, on the bottom row
        inc a
        cmp GridRows
        bne .no
        lda BagTop
        cmp BagLast
        bcs .end
        inc BagTop
        bra .yes
.end:   lda BagLast             ; the end of a long bag: the cursor stays there
        beq .no
        sec
        rts
.up:    lda BagRow
        bne .no
        lda BagTop
        beq .no
        dec BagTop
.yes:   jsr RefreshInventory
        sec
        rts
.no:    clc
        rts

; A click on the arrows (MH, MV): the bag a row up / down - carry set if it was on one (b1191: the IIgs's mouse has no wheel).
BagArrowClick:
        lda OpenBag
        cmp #$FFFF
        beq .no
        lda PanelView
        bne .no
        lda GridCols
        beq .no
        lda BagLast
        beq .no
        lda GridCols            ; the arrows' column: just right of the grid, 8 wide (some room to miss)
        jsr TimesCell
        clc
        adc GridX
        and #$FFFE
        sec
        sbc #2
        sta BagAX
        lda MH
        sec
        sbc BagAX
        bmi .no
        cmp #12
        bcs .no
        lda MV                  ; the top half of the grid: up, the bottom half: down
        sec
        sbc GridY
        bmi .no
        sta BagAY
        lda GridRows
        jsr TimesCell
        cmp BagAY
        bcc .no
        beq .no
        lsr a
        cmp BagAY
        bcc .dn
        lda BagTop
        beq .yes
        dec BagTop
        bra .ref
.dn:    lda BagTop
        cmp BagLast
        bcs .yes
        inc BagTop
.ref:   jsr RefreshInventory
.yes:   sec
        rts
.no:    clc
        rts

; The small arrows - more above, more below - yellow, in the grid's right corner (after the grid is on the screen).
BagArrows:
        lda PanelView
        bne .o0
        lda GridCols
        bne .go0
.o0:    rts
.go0:   lda GridCols            ; the arrows' column wiped first - the HUD's own picture back (b1192: an arrow no longer wanted stayed)
        jsr TimesCell
        clc
        adc GridX
        and #$FFFE
        sta RX
        lda GridY
        sta RY
        lda #8
        sta RW
        lda GridRows
        jsr TimesCell
        sta RH
        jsr RestoreRect
        lda OpenBag
        cmp #$FFFF
        bne .op
        rts
.op:
        lda GridY               ; (the colour: from the grid's first line's palette)
        inc a
        sta BagAY
        jsr BagYellow
        lda GridCols
        jsr TimesCell
        clc
        adc GridX               ; just right of the grid (issues.odt 2027-01-01: "push it more to the right")
        and #$FFFE
        sta BagAX
        lda BagTop
        beq .dn
        lda GridY
        inc a
        sta BagAY
        stz BagDn
        jsr BagTri
.dn:    lda BagTop
        cmp BagLast
        bcs .out
        lda GridRows
        jsr TimesCell
        clc
        adc GridY
        sec
        sbc #4
        sta BagAY
        lda #1
        sta BagDn
        jsr BagTri
.out:   rts
; A triangle at BagAX, BagAY, 3 rows: 2, 4, 6 wide (pointing up) or 6, 4, 2 (down, BagDn).
BagTri:
        stz BagI
.l:     lda BagI
        cmp #3
        bcs .d
        ldy BagDn
        beq .u
        eor #$FFFF              ; down: 2 - i
        clc
        adc #3
.u:     asl a                   ; width 2 + 2i
        inc a
        inc a
        sta RW
        lda #6                  ; centred in 6
        sec
        sbc RW
        lsr a
        and #$FFFE
        clc
        adc BagAX
        sta RX
        lda BagI
        clc
        adc BagAY
        sta RY
        lda #1
        sta RH
        lda BagYel
        jsr FillRect
        inc BagI
        bra .l
.d:     rts
; The most yellow colour of the palette the arrow's line uses (each line has its own - its SCB): red and green high, blue low.
BagYellow:
        stz BagYel
        lda #$7FFF
        sta BagBest
        lda BagAY               ; that line's palette: SCB & 15, 32 bytes each
        tax
        lda >$E19D00,x
        and #$000F
        asl a
        asl a
        asl a
        asl a
        asl a
        sta BagPal
        clc
        adc #32
        sta BagPalEnd
        ldx BagPal
.l:     cpx BagPalEnd
        bcs .d
        lda >$E19E00,x          ; $0RGB
        and #$000F              ; blue: the more, the further (twice: a pale cream is no yellow)
        asl a
        sta BagRow
        lda >$E19E00,x
        xba
        and #$000F              ; red
        eor #$000F
        clc
        adc BagRow
        sta BagRow
        lda >$E19E00,x
        lsr a
        lsr a
        lsr a
        lsr a
        and #$000F              ; green
        eor #$000F
        clc
        adc BagRow
        cmp BagBest
        bcs .n
        sta BagBest
        txa
        sec
        sbc BagPal
        lsr a
        sta BagYel
.n:     inx
        inx
        bra .l
.d:     rts

BagTop:   .dw 0                 ; the first row of the open bag shown
BagLast:  .dw 0                 ;   the last it can be
BagTot:   .dw 0                 ;   its cells (at least the grid's)
BagFirst: .dw 0                 ;   BagTop x GridCols - the first cell shown
BagOf:    .dw $FFFF             ;   the bag they are for (another one opened: back to the top)
BagCnt:   .dw 0
BagK:     .dw 0
BagI:     .dw 0
BagYel:   .dw 0
BagBest:  .dw 0
BagAX:    .dw 0
BagAY:    .dw 0
BagDn:    .dw 0
BagRow:   .dw 0
BagPal:   .dw 0
BagPalEnd: .dw 0
