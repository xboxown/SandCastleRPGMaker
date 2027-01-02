; Sandcastle RPG Maker - Apple IIgs player: the inventory (the HUD's Carried Items grid) and Drop.
; What the Avatar carries is in the objects list, marked carried (64) and off the map. Drop: D, a cursor in the grid
; (the arrows, Enter), "Where?" and the map's cursor: within 5 of the Avatar, on ground that can be walked, free.
; A bag open (Use on it): the grid shows the bag first, then what is in it (inside, 256, In = the bag).

VERB_DROP = 5

; The grid again: its cells as the HUD has them, a carried thing's icon in each, in order.
RefreshInventory:
        stz PlSig               ; (the HUD's Party List drawn again next pass - partylist.s, b1106)
        jsr CurOff              ; the pointer hidden while drawing (mouse.s)
        jsr SetOwner            ; whose things the panel shows (owner.s)
        jsr RecalcGear          ; what is worn: the Avatar's weapon and armour (wear.s)
        lda PanelView           ; the portrait view: counted, not drawn
        bne .count
        lda GridCols
        bne .grid
.count: jmp CountCarried
.grid:  jsr OffBegin             ; drawn off the screen, then copied on: no flicker (issues.odt 2026-12-08)
        lda GridX
        sta RX
        lda GridY
        sta RY
        lda GridCols
        jsr TimesCell
        sta RW
        lda GridRows
        jsr TimesCell
        sta RH
        jsr RestoreRect
        stz InvAnimSeen         ; (ShowOne: an animated thing shown - sprite.s draws the grid again as it moves)
        stz InvCount
        stz InvCol
        lda GridX
        sta CellX
        lda GridY
        sta CellY
        jsr DrawCharSpr         ; the Character Sprite (charspr.s)
        jsr BagScroll           ; a long open bag: which rows show (bagscroll.s - b1167)
        jsr LayoutCells         ; each cell's thing: in the cell it was put in, the others in the first free ones
        lda #1                  ; (each drawn in its own cell: ShowOne doesn't move on)
        sta WornMode
        stz WornSlot            ; (grid cells: no body slot)
        stz CellI
.c:     lda CellI
        cmp InvMax
        bcs .cd
        jsr CellPlace
        lda CellI
        clc
        adc BagFirst            ; (scrolled: from the first row shown)
        asl a
        tax
        lda >CellObj,x
        cmp #$FFFF
        beq .e
        jsr ObjAt
        jsr ShowOne
        bra .nx
.e:     jsr AddEmpty            ; an empty cell: in the list too - the cursor stops there (Move puts a thing there)
.nx:    inc CellI
        bra .c
.cd:    stz WornMode
.done:  jsr ShowWorn            ; what is worn, in its slot (wear.s)
        jsr OffEnd
        jsr BagArrows           ; more above / below (bagscroll.s)
        jsr DrawWeights         ; E and I in stones (weights.s, b847) - on the screen itself
        lda Mode
        cmp #5
        bne .out
        jmp DrawInvCursor
.out:   rts

; Carry set if the object at ItemPtr is in the grid: what is in the open bag, else what is carried.
Listed:
        lda OpenBag
        cmp #$FFFF
        beq .pack
        ldy #6
        lda [ItemPtr],y
        and #256+32
        cmp #256
        bne .no
        ldy #14
        lda [ItemPtr],y
        cmp OpenBag
        bne .no
        sec
        rts
.pack:  ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp #64                 ; carried, not gone, not in a bag, not worn
        bne .no
        ldy #14                 ; the shown member's (owner.s)
        lda [ItemPtr],y
        cmp CurOwner
        bne .no
        sec
        rts
.no:    clc
        rts

; The object at ItemPtr in the grid's next cell (its icon), and in InvList.
ShowOne:
        lda WornMode            ; (a worn thing: its slot, not the grid's room)
        bne .room
        lda InvCount            ; full grid: no more shown
        cmp InvMax
        bcs .out0
.room:  lda InvCount
        cmp #96
        bcc .in
.out0:  rts
.in:
        asl a
        asl a
        tax
        lda ItemPtr
        sta InvList,x
        lda ItemPtr+2
        sta InvList+2,x
        lda InvCount            ; its cell (the cursor's place)
        asl a
        tax
        lda CellX
        sta InvRX,x
        lda CellY
        sta InvRY,x
        lda WornSlot            ; its body slot (ShowWorn), 0 in the grid
        sta InvSlot,x
        inc InvCount
        jsr BoxLook             ; a box: its icon by its state - locked, open (bed.s, b845)
        ldy #12                 ; its icon
        lda [ItemPtr],y
        cmp #$FFFF
        beq .next
        sta SprId
        lda SprAnimSeen         ; its frame now (an animated thing moves in the grid and its slot as on the map - issues.odt
        sta InvSeenKeep         ; 2026-12-08); the view's own flag kept as it was
        stz SprAnimSeen
        jsr SprAnimSwap
        lda SprAnimSeen
        ora InvAnimSeen
        sta InvAnimSeen
        lda InvSeenKeep
        sta SprAnimSeen
        lda ItemPtr             ; (kept round DrawPic)
        pha
        lda ItemPtr+2
        pha
        lda Item
        pha
        jsr DrawPic
        pla
        sta Item
        pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        jsr QtyDrawGrid         ; a stack: how many under it (qty.s)
.next:  lda WornMode            ; a worn thing: in its slot, the grid's place unchanged
        bne .n
        lda CellX               ; the next cell: right, then the next row
        clc
        adc GridCell
        sta CellX
        inc InvCol
        lda InvCol
        cmp GridCols
        bne .n
        stz InvCol
        lda GridX
        sta CellX
        lda CellY
        clc
        adc GridCell
        sta CellY
.n:
.out:   rts

; No grid: how many things are carried (InvList filled all the same).
CountCarried:
        stz InvCount
        lda OpenBag
        cmp #$FFFF
        beq .list
        jsr ObjAt
        jsr CountOne
.list:  lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta Item
.l:     lda Item
        beq .done
        jsr Listed
        bcc .n
        jsr CountOne
.n:     lda #16
        jsr NextItem
        dec Item
        bra .l
.done:  jmp CountWorn          ; (wear.s)
CountOne:
        lda InvCount
        cmp #96
        bcs .out
        asl a
        asl a
        tax
        lda ItemPtr
        sta InvList,x
        lda ItemPtr+2
        sta InvList+2,x
        inc InvCount
.out:   rts

; A grid cell's entry with nothing in it (CellX, CellY; WornSlot its body slot, 0 a carried cell): the cursor stops there.
AddEmpty:
        lda InvCount
        cmp #96
        bcs .x
        asl a
        tax
        lda CellX
        sta InvRX,x
        lda CellY
        sta InvRY,x
        lda WornSlot
        sta InvSlot,x
        txa
        asl a
        tax
        stz InvList,x
        stz InvList+2,x
        inc InvCount
.x:     rts

; CellX, CellY = grid cell CellI's corner (GridCols across, GridCell each).
CellPlace:
        lda CellI
        ldx #0
.d:     cmp GridCols
        bcc .r
        sec
        sbc GridCols
        inx
        bra .d
.r:     phx
        jsr TimesCell
        clc
        adc GridX
        sta CellX
        pla
        jsr TimesCell
        clc
        adc GridY
        sta CellY
        rts

; CellObj: each grid cell's thing (its place in the objects list; $FFFF none) - the user, 2026-12-09: things go where they are put.
; A carried thing's cell is kept in its x ($C000 + the cell: a carried thing has no map place); the others go in the first free cells
; (and keep them). An open bag shown in the grid (no Character Sprite) is in the first cell.
LayoutCells:
        ldx #0
        lda #$FFFF
.f:     sta >CellObj,x
        inx
        inx
        cpx #128
        bcc .f
        lda BagTot              ; every cell of the open bag, scrolled or not (bagscroll.s)
        asl a
        sta CellMax2
        stz CellStart
        lda CsW
        bne .p1
        lda OpenBag
        cmp #$FFFF
        beq .p1
        sta >CellObj
        lda #1
        sta CellStart
.p1:    stz CellK               ; the ones with a cell of their own
.l1:    lda CellK
        cmp ObjCount
        bcs .p2
        jsr ObjAt
        jsr Listed
        bcc .n1
        lda [ItemPtr]
        and #$C000
        cmp #$C000
        bne .n1
        lda [ItemPtr]
        and #$3FFF
        cmp CellStart
        bcc .n1
        cmp BagTot
        bcs .n1
        asl a
        tax
        lda >CellObj,x
        cmp #$FFFF
        bne .n1
        lda CellK
        sta >CellObj,x
.n1:    inc CellK
        bra .l1
.p2:    stz CellK               ; the others: the first free cell - theirs from now on
.l2:    lda CellK
        cmp ObjCount
        bcs .d
        jsr ObjAt
        jsr Listed
        bcc .n2
        ldx #0                  ; placed already?
.in:    cpx CellMax2
        bcs .free
        lda >CellObj,x
        cmp CellK
        beq .n2
        inx
        inx
        bra .in
.free:  lda CellStart
        asl a
        tax
.fr:    cpx CellMax2
        bcs .n2                 ; (full: not shown)
        lda >CellObj,x
        cmp #$FFFF
        beq .put
        inx
        inx
        bra .fr
.put:   lda CellK
        sta >CellObj,x
        txa
        lsr a
        ora #$C000
        sta [ItemPtr]
.n2:    inc CellK
        bra .l2
.d:     rts

        .far                    ; (far data: long addresses only - b1167, room for the bag scroll)
CellObj:  .ds 128
        .near
CellI:    .dw 0
CellK:    .dw 0
CellStart: .dw 0
CellMax2: .dw 0

; A = A * GridCell
TimesCell:
        sta MulA
        lda GridCell
        sta MB0
        jsr Mul16
        lda MulR
        rts

; The grid's cursor: the crosshairs on the picked cell, else a frame round it.
DrawInvCursor:
        lda GridCols
        bne .go
        rts
.go:    lda InvSel              ; its cell, as RefreshInventory put it
        cmp #$FFFF              ; (the Character Sprite - charspr.s)
        bne .cell
        jsr CsCursorRect
        bra .frame
.cell:  cmp InvCount
        bcc .some
        lda GridX               ; nothing there: the first cell
        sta CurRect+2
        lda GridY
        sta CurRect
        bra .wh
.some:  asl a
        tax
        lda InvRX,x
        sta CurRect+2
        lda InvRY,x
        sta CurRect
.wh:    lda CurRect+2
        clc
        adc GridCell
        sta CurRect+6
        lda CurRect
        clc
        adc GridCell
        sta CurRect+4
.frame: lda CrossSpr             ; the crosshairs (System Settings > Mouse Pointers), as on the map - issues.odt 2026-12-08
        cmp #$FFFF
        beq .fr
        sta SprId
        lda CurRect+2           ; in the middle of the cell (or the Character Sprite)
        clc
        adc CurRect+6
        lsr a
        sec
        sbc #8
        and #$FFFE
        sta CellX
        lda CurRect
        clc
        adc CurRect+4
        lsr a
        sec
        sbc #8
        sta CellY
        jmp DrawPic
.fr:    lda KeyColor
        cmp #$FFFF
        bne .c
        lda Bright
.c:     pha
        tool $3704              ; SetSolidPenPat
        pea #bank(CurRect)
        pea #CurRect
        tool $5404              ; FrameRect
.out:   rts

; ---- Off the screen: RestoreRect and DrawPic draw in bank $01 (the screen-sized buffer the view uses - the panel's part is
; free) while OffOn; each rect restored is noted, and OffEnd copies them all onto the screen at once ----
OffBegin:
        lda #$0001
        sta DrawBank
        stz OffN
        lda #1
        sta OffOn
        rts

; RestoreRect's rect (RX, RY, RW, RH) noted (16 at most; more: the screen itself from then on)
OffNote:
        lda OffOn
        beq .o
        lda OffN
        cmp #16*2
        bcc .k
        jsr OffEnd              ; full: what is drawn so far copied on, the rest straight onto the screen
        rts
.k:     tax
        lda RX
        sta OffRX,x
        lda RY
        sta OffRY,x
        lda RW
        sta OffRW,x
        lda RH
        sta OffRH,x
        inx
        inx
        stx OffN
.o:     rts

; every rect noted: bank $01 onto the screen, a row at a time
OffEnd:
        lda OffOn
        beq .o
        stz OffOn
        jsr CurOff
        ldx #0
.r:     cpx OffN
        bcs .d
        stx OffI
        lda OffRH,x
        sta T5
        lda OffRW,x
        lsr a
        dec a
        sta T4                  ; bytes - 1
        lda OffRY,x             ; offset = y * 160 + x / 2
        asl a
        asl a
        asl a
        asl a
        asl a
        sta T3
        asl a
        asl a
        clc
        adc T3
        sta T3
        lda OffRX,x
        lsr a
        clc
        adc T3
        clc
        adc #$2000
        sta T3
.row:   lda T3
        tax
        tay
        lda T4
        phb
        mvn $01,$E1
        plb
        lda T3
        clc
        adc #160
        sta T3
        dec T5
        bne .row
        ldx OffI
        inx
        inx
        bra .r
.d:     stz OffN
.o:     lda #$00E1
        sta DrawBank
        rts

; *: the panel's other view.
ToggleView:
        lda PanW
        beq .out
        lda PanelView
        cmp #2                  ; (one of the maker's views: back to the inventory - Windows ToggleHudView, b1194)
        bcc .t
        lda #1
.t:     eor #1
        sta PanelView
        jmp DrawPanel
.out:   rts

; The panel as its view is: the inventory (the HUD's own picture, the words, the grid) or the portrait view (its
; picture with the member's portrait, the words, the stats).
DrawPanel:
        jsr CurOff              ; the pointer hidden while drawing (mouse.s)
        lda PanW
        bne .some
        jsr RefreshInventory
        jmp LiveAll             ; the live pieces and open panels over it (hudlive.s)
.some:  lda PanelView
        bne .portrait
        lda PanX
        sta RX
        lda PanY
        sta RY
        lda PanW
        sta RW
        lda PanH
        sta RH
        jsr RestoreRect
        jsr DrawLabels
        jsr RefreshInventory
        jsr PlForce             ; the Party List, if it shows in this view (b1194)
        jmp LiveAll
.portrait:
        lda PanY                ; its pixels, row by row
        sta RY
        lda PanH
        sta RH
        lda PanPix
        sta RSrc
        lda PanPix+2
        sta RSrc+2
        lda PanelView           ; one of the maker's views: its own picture (b1194)
        cmp #2
        bcc .row
        sec
        sbc #2
        asl a
        asl a
        tax
        lda VwPix,x
        sta RSrc
        lda VwPix+2,x
        sta RSrc+2
.row:   lda RY
        asl a
        asl a
        asl a
        asl a
        asl a
        sta T5
        asl a
        asl a
        clc
        adc T5
        sta T5
        lda PanX
        lsr a
        clc
        adc T5
        clc
        adc #$2000
        sta RScr
        lda #$00E1
        sta RScr+2
        lda PanW
        lsr a
        tax
        ldy #0
        sep #$20
        .a8
.b:     lda [RSrc],y
        sta [RScr],y
        iny
        dex
        bne .b
        rep #$20
        .a16
        lda PanW
        lsr a
        clc
        adc RSrc
        sta RSrc
        lda RSrc+2
        adc #0
        sta RSrc+2
        inc RY
        dec RH
        bne .row
        lda PanelView           ; (the maker's own view: only what is in it - its picture, the Party List - b1194)
        cmp #2
        bcs .own
        jsr DrawLabels
        jsr MemberOver          ; a member shown: its portrait and name (party.s)
        jsr DrawStats
.own:   jsr RefreshInventory
        jsr PlForce             ; the HUD's Party List over it all (partylist.s - b1106)
        jmp LiveAll

; D: "Drop-" and the grid's cursor on the first thing carried.
StartDrop:
        lda PanelView           ; the inventory view for it
        beq .inv
        stz PanelView
        jsr DrawPanel
.inv:
        lda #VERB_DROP
        sta Verb
        lda #$FFFF
        sta MoveIdx
        lda #15
        jsr PrintSaid
        lda #Dash
        jsr PrintMine
        jsr RefreshInventory
        lda InvCount
        bne .some
        lda #5                  ; nothing
        jsr PrintSaid
        jmp PromptLine
.some:  stz InvSel
        lda #5
        sta Mode
        jmp RefreshInventory

; A key while the grid's cursor is up.
InvKey:
        cmp #$1B
        bne .k0
        ldx Verb                ; Select Item: Escape - "" and -1 (cmds2.s)
        cpx #VERB_SELECT
        bne .ke
        jmp SelectNone
.ke:    lda #$FFFF
        sta MoveIdx
        stz Mode
        jsr RefreshInventory
        jmp PromptLine
.k0:    cmp #$09                ; Tab: the map's cursor (not for Drop's first pick)
        bne .k1
        lda Verb
        cmp #VERB_DROP
        beq .out
        lda PX
        sta CurX
        lda PY
        sta CurY
        lda #4
        sta Mode
        jsr RefreshInventory
        jmp DrawView
.k1:    cmp #$0D
        beq .pick
        cmp #' '
        beq .pick
        jsr GiveDigit           ; Move: a member's number gives it to them (owner.s) - in the grid too
        bcc .nd
        rts
.nd:    lda Key
        jsr ArrowDelta
        bcc .out
        jsr BagScrollKey        ; past the top / bottom row of a long bag: it scrolls (bagscroll.s)
        bcs .out
        jsr InvStep             ; the nearest cell that way (fight2.s)
        jmp RefreshInventory
.out:   rts
.pick:  lda InvSel                ; the Character Sprite picked (charspr.s)
        cmp #$FFFF
        bne .pk
        jmp CsPick
.pk:    stz GridHas              ; what is in the picked cell
        stz GridSlot
        lda InvSel
        cmp InvCount
        bcs .none
        asl a
        tax
        lda InvSlot,x            ; a body slot (empty or not): its code (wear.s ReadyIn)
        sta GridSlot
        txa
        asl a
        tax
        lda InvList,x
        sta GridRec
        lda InvList+2,x
        sta GridRec+2
        ora GridRec
        beq .none                ; an empty slot: nothing there
        lda #1
        sta GridHas
.none:  lda Verb
        cmp #VERB_DROP
        beq .drop
        jmp GridVerb            ; Look, Use, Move (verbs.s)
.drop:  lda GridHas
        beq .out
        lda GridRec             ; the thing: its name, "Where?", the map's cursor
        sta DropRec
        lda GridRec+2
        sta DropRec+2
        lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        lda FmtName
        sta TP
        lda FmtName+2
        sta TP+2
        lda TxtColor
        jsr SetColor
        jsr PrintWord
        lda PenX
        clc
        adc SpaceW
        sta PenX
        lda #$FFFF              ; a stack: how many first (Nuvie: Enter alone - all, 0 - none)
        sta DropCnt
        lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        jsr IndexOf
        jsr QtyOf
        cmp #2
        bcc DropWhere
        stz DcLen
        stz DcIn
        jsr NewLine
        lda #W_HOWMANY
        jsr PrintSaid
        lda #18
        sta Mode
        rts
; Drop's "Where?": the map's cursor
DropWhere:
        lda #16                 ; Where?
        jsr PrintSaid
        lda #VERB_DROP
        sta Verb
        lda PX
        sta CurX
        lda PY
        sta CurY
        lda #4
        sta Mode
        jsr RefreshInventory
        jmp DrawView

W_HOWMANY = 135

; Drop's "How many? " typed: digits, Delete; Return - that many (nothing typed: all of it), 0 or Escape - nothing dropped.
DropCntKey:
        cmp #$1B
        beq .none
        cmp #$0D
        beq .ok
        cmp #$7F
        beq .del
        cmp #8
        beq .del
        cmp #'0'
        bcc .o
        cmp #'9'+1
        bcs .o
        ldx DcLen
        cpx #5
        bcs .o
        sta DcCh
        sec
        sbc #'0'
        sta T4
        lda DcIn                ; x 10 + the figure
        asl a
        sta T5
        asl a
        asl a
        clc
        adc T5
        clc
        adc T4
        sta DcIn
        inc DcLen
        lda #DcCh
        jsr PrintMine
.o:     rts
.del:   lda DcLen
        beq .o
        dec DcLen
        lda DcIn                ; / 10
        sta ExA
        lda #10
        sta ExB
        lda ExA
        jsr SDiv
        lda ExQ
        sta DcIn
        rts
.none:  stz Mode
        stz MvAsk
        lda #$FFFF
        sta MoveIdx
        sta DropCnt
        jsr NewLine
        jsr RefreshInventory
        jmp PromptLine
.ok:    lda DcLen
        beq .all
        lda DcIn
        beq .none
        sta DropCnt
        bra .w
.all:   lda #$FFFF
        sta DropCnt
.w:     jsr NewLine
        lda MvAsk               ; Move, not Drop (fight2.s)
        beq .dw
        jmp MoveCounted
.dw:    jmp DropWhere

; Drop with a part of a stack (DropCnt less than it): a spare object (gone, no name) takes that many - DropRec on it - the rest stays.
DropSplit:
        lda DropCnt
        cmp #$FFFF
        bne .s
        brl .x
.s:     lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        jsr IndexOf
        sta DpFrom
        jsr QtyOf
        sta DpAll
        lda DropCnt
        cmp DpAll
        bcs .x                  ; all of it
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        stz DpI
.l:     lda DpI
        cmp ObjCount
        bcs .x                  ; no spare: all of it goes
        ldy #6
        lda [ItemPtr],y
        and #32
        beq .n
        ldy #8
        lda [ItemPtr],y
        cmp #$FFFF
        beq .got
.n:     lda #16
        jsr NextItem
        inc DpI
        bra .l
.got:   lda DropRec             ; the stack's record onto it
        sta Src
        lda DropRec+2
        sta Src+2
        ldy #14
.c:     lda [Src],y
        sta [ItemPtr],y
        dey
        dey
        bpl .c
        lda DpI                 ; that many on it, the rest on the stack
        ldx DropCnt
        jsr QtySet
        lda DpAll
        sec
        sbc DropCnt
        tax
        lda DpFrom
        jsr QtySet
        lda ItemPtr
        sta DropRec
        lda ItemPtr+2
        sta DropRec+2
.x:     lda #$FFFF
        sta DropCnt
        rts

DropCnt: .dw $FFFF
DcLen:   .dw 0
DcIn:    .dw 0
DcCh:    .dw 0
DpFrom:  .dw 0
DpAll:   .dw 0
DpI:     .dw 0

; The place picked for Drop: within 5, walkable ground, nothing solid and no one there.
DropHere:
        jsr NewLine
        bra .go
.fr:    brl .far
.nn:    brl .no
.go:    jsr SpotDropAt          ; onto a holder there: on one of its spots (spots.s - b1104)
        bcc .gsp
        rts
.gsp:
        lda CurX
        sec
        sbc PX
        jsr AbsX
        cmp #6
        bcs .fr
        lda CurY
        sec
        sbc PY
        jsr AbsY
        cmp #6
        bcs .fr
        ldx CurX
        ldy CurY
        jsr MapTile
        cmp #$FFFF
        beq .nn
        tay
        lda [FlagsPtr],y
        and #$0001
        beq .nn
        ldx CurX
        ldy CurY
        jsr OccAt
        bne .nn
        jsr LineClear           ; not through a wall (linetest.s - Nuvie's lineTest; b852)
        bcs .nn
        jsr DropSplit           ; a part of a stack: a spare takes it, the rest stays carried
        jsr DropFly             ; it flies there first (missile.s; Nuvie's DropEffect - b845)
        lda DropRec             ; the open bag shut if it goes
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        jsr IndexOf
        sta MoveIdx
        jsr CloseIfOpen
        lda #$FFFF
        sta MoveIdx
        lda DropRec             ; on the map again, here
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        lda CurX
        sta [ItemPtr]
        ldy #2
        lda CurY
        sta [ItemPtr],y
        ldy #14                 ; no one's now
        lda #$FFFF
        sta [ItemPtr],y
        ldy #6
        lda [ItemPtr],y
        and #$0EBF              ; carried no more, in no bag, on this map
        ora CurBits
        sta [ItemPtr],y
        and #1
        beq .free
        jsr TakeCell
.free:  ldy #8
        lda [ItemPtr],y
        pha
        ldx CurX                ; dropped here; what is carried changed (events.s)
        ldy CurY
        jsr DroppedEvents
        pla
        pha
        ldx #7                  ; its own By Drop event (ownev.s)
        jsr ObjEvQueue
        jsr NextToCursor        ; more than a square away: thrown - its own By Throw Away (27 - b1098)
        bcs .nthr
        pla
        pha
        ldx #27
        jsr ObjEvQueue
.nthr:  pla
        jsr NameNumber
        lda #17                 ; {1} drops {0}.
        jsr Format
        jsr DrawView
        jsr RefreshInventory
        jmp PromptLine
.far:   lda #10
        jsr Format
        jmp PromptLine
.no:    lda #9
        jsr Format
        jmp PromptLine

InvAnimSeen:  .dw 0             ; an animated thing is in the grid or a slot (sprite.s SprAnimRun draws them again)
InvSeenKeep:  .dw 0
DrawBank:     .dw $00E1         ; where RestoreRect and DrawPic draw: the screen, or bank $01 while the grid is drawn
OffOn:        .dw 0
OffN:         .dw 0
OffI:         .dw 0
OffRX:        .ds 32
OffRY:        .ds 32
OffRW:        .ds 32
OffRH:        .ds 32
