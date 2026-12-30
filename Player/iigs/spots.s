; Sandcastle RPG Maker - Apple IIgs player: THINGS ON IT (b1104, the user 2026-12-29 - a hook with meat on it, a rack with
; swords): as the Windows Ultima 6 engine (U6GameWindow.ThingsOn.cs). GAME.DAT's last section: the holder kinds by name, each its
; spots (x, y on its picture - its top-left; the names it takes, none: anything) - copied into HkTab. A thing on a spot is an
; object "inside" its holder: flag 256, In (+14) = the holder's number, x (+0) = the spot, y (+2) = $FFFE. Get on the holder takes
; the last one off; Drop or Use a thing on it puts it on the first free spot that takes it. Drawn on the holder's picture.

SPOT_Y   = $FFFE
SPTAB_N  = 2048

; Ptr + Y = the section (after the Object Kits - kit.s ParseKits): its first 2 KB into HkTab.
ParseSpots:
        ldx #0
.c:     lda [Ptr],y
        sta HkTab,x
        iny
        iny
        inx
        inx
        cpx #SPTAB_N
        bcc .c
        lda HkTab
        cmp #33
        bcc .n
        lda #0                  ; (not a spots section: none)
.n:     sta HkN
        rts

; A = a holder's name: carry set, X = its first spot in HkTab (6 + 2 x takes bytes each), HkCnt its spots.
SpotKind:
        sta HkNm
        lda HkN
        sta HkK
        ldx #2
.k:     lda HkK
        bne .one
        clc
        rts
.one:   cpx #SPTAB_N-8
        bcc .in
        clc
        rts
.in:    lda HkTab+2,x
        sta HkCnt
        lda HkTab,x
        inx
        inx
        inx
        inx
        cmp HkNm
        bne .skip
        sec
        rts
.skip:  lda HkCnt               ; past its spots
        sta HkJ
.s:     lda HkJ
        beq .nk
        jsr HkNext
        dec HkJ
        bra .s
.nk:    dec HkK
        bra .k

; X past the spot at X.
HkNext: lda HkTab+4,x
        asl a
        clc
        adc #6
        stx HkXo
        clc
        adc HkXo
        tax
        rts

; X = spot A of the kind whose first spot is HkFirst.
SpotAt:
        sta HkJ
        ldx HkFirst
.l:     lda HkJ
        beq .o
        jsr HkNext
        dec HkJ
        bra .l
.o:     rts

; Carry set if the spot at X takes the name A.
SpotTakes:
        sta HkNm
        lda HkTab+4,x
        bne .list
        sec                     ; none listed: anything
        rts
.list:  sta HkJ
.l:     lda HkTab+6,x
        cmp HkNm
        beq .yes
        inx
        inx
        dec HkJ
        bne .l
        clc
        rts
.yes:   sec
        rts

; The thing on holder HkH's spot A: carry set, HkT its object number. ItemPtr kept.
SpotThing:
        sta HkWant
        lda ItemPtr
        pha
        lda ItemPtr+2
        pha
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        stz HkT
.l:     lda HkT
        cmp ObjCount
        bcs .no
        ldy #6
        lda [ItemPtr],y
        and #256+32
        cmp #256
        bne .n
        ldy #2
        lda [ItemPtr],y
        cmp #SPOT_Y
        bne .n
        ldy #14
        lda [ItemPtr],y
        cmp HkH
        bne .n
        lda [ItemPtr]
        cmp HkWant
        bne .n
        pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        sec
        rts
.n:     lda #16
        jsr NextItem
        inc HkT
        bra .l
.no:    pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        clc
        rts

; The holder at ItemPtr: carry set if it is a holder - HkH its number, HkFirst / HkCnt its spots.
SpotHolder:
        lda HkN
        bne .go
        clc
        rts
.go:    ldy #8
        lda [ItemPtr],y
        jsr SpotKind
        bcs .kind
        rts
.kind:  stx HkFirst
        jsr IndexOf
        sta HkH
        sec
        rts

; ---- drawing (DrawObjects, after the holder at ItemPtr was drawn: SX, SY its top-left) ----
SpotsDraw:
        jsr SpotHolder
        bcs .go
        rts
.go:    lda SX
        sta HkHX
        lda SY
        sta HkHY
        stz HkI
.s:     lda HkI
        cmp HkCnt
        bcs .done
        jsr SpotThing
        bcc .nx
        lda HkI                 ; its place on the holder's picture
        jsr SpotAt
        lda HkTab,x
        clc
        adc HkHX
        sta HkFX
        lda HkTab+2,x
        clc
        adc HkHY
        sta HkFY
        lda HkT
        jsr ObjAt
        ldy #4
        lda [ItemPtr],y
        sta SprId
        lda #1
        sta HkForce
        jsr DrawSprite
        stz HkForce
        lda HkH
        jsr ObjAt
.nx:    inc HkI
        bra .s
.done:  rts

; ---- Get on a holder (ItemPtr): its last thing off, to the Avatar. Carry set: done (said); clear: nothing on it. ----
SpotTakeOff:
        jsr SpotHolder
        bcs .go
        rts
.go:    lda HkCnt               ; the last spot with something on it
        sta HkI
.f:     lda HkI
        bne .t
        clc                     ; nothing on it: as before
        rts
.t:     dec HkI
        lda HkI
        jsr SpotThing
        bcc .f
        jsr AvatarHasRoom       ; every cell full: not taken (charspr.s)
        bcs .room
        lda #W_CARRYFULL
        jsr Format
        jsr PromptLine
        sec
        rts
.room:  lda HkT                 ; carried now: the Avatar's
        jsr ObjAt
        ldy #6
        lda [ItemPtr],y
        and #$FFFF-256-32
        ora #64
        sta [ItemPtr],y
        lda #$FFFF
        ldy #14
        sta [ItemPtr],y
        sta [ItemPtr]
        ldy #2
        sta [ItemPtr],y
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber          ; "{1} gets {0}." - the thing
        lda HkH
        jsr ObjAt
        ldy #8                  ; the holder's own By Item Taken Off (29)
        lda [ItemPtr],y
        ldx #29
        jsr ObjEvQueue
        lda #8
        jsr Format
        jsr DrawView
        jsr RefreshInventory
        jsr PromptLine
        jsr RunQueue
        sec
        rts

; ---- the carried thing number HkThing put on the holder at ItemPtr. Carry set: done (said); clear: no spot takes it. ----
SpotPutOn:
        jsr SpotHolder
        bcs .go
        rts
.go:    lda HkThing
        jsr ObjAt
        ldy #8                  ; the thing's name
        lda [ItemPtr],y
        sta HkTN
        stz HkI
.s:     lda HkI
        cmp HkCnt
        bcc .one
        lda HkH                 ; no free spot takes it
        jsr ObjAt
        clc
        rts
.one:   lda HkI
        jsr SpotThing
        bcs .nx                 ; taken
        lda HkI
        jsr SpotAt
        lda HkTN
        jsr SpotTakes
        bcs .put
.nx:    inc HkI
        bra .s
.put:   lda HkThing             ; one of a stack goes on the spot, the rest stays carried (Windows' UseUpOne - b1123)
        jsr ObjAt
        lda ItemPtr
        sta DropRec
        lda ItemPtr+2
        sta DropRec+2
        lda #1
        sta DropCnt
        jsr DropSplit           ; (inventory.s: a spare takes the one)
        lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        jsr IndexOf
        sta HkThing
        lda HkH                 ; the holder's map
        jsr ObjAt
        ldy #6
        lda [ItemPtr],y
        and #$F000
        sta HkTF
        lda HkThing             ; on the spot: inside the holder
        jsr ObjAt
        ldy #6
        lda [ItemPtr],y
        and #$0FFF-64-32
        ora #256
        ora HkTF
        sta [ItemPtr],y
        ldy #14
        lda HkH
        sta [ItemPtr],y
        lda HkI
        sta [ItemPtr]
        ldy #2
        lda #SPOT_Y
        sta [ItemPtr],y
        lda HkTN
        jsr NameNumber
        lda HkH
        jsr ObjAt
        ldy #8                  ; the holder's own By Item Put On (28)
        lda [ItemPtr],y
        ldx #28
        jsr ObjEvQueue
        lda #17                 ; {1} drops {0}. (on it)
        jsr Format
        jsr DrawView
        jsr RefreshInventory
        jsr PromptLine
        jsr RunQueue
        sec
        rts

; ---- Drop (inventory.s DropHere): the thing at DropRec onto a holder on the cell CurX, CurY. Carry set: put on (said). ----
SpotDropAt:
        lda HkN
        bne .go
        clc
        rts
.go:    lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        jsr IndexOf
        sta HkThing
        stz HkD
.l:     lda HkD
        cmp ObjCount
        bcs .no
        jsr ObjAt
        ldy #6                  ; on this map, not gone, carried or inside anything
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        lda [ItemPtr]
        cmp CurX
        bne .n
        ldy #2
        lda [ItemPtr],y
        cmp CurY
        bne .n
        jsr SpotPutOn
        bcc .n
        rts
.n:     inc HkD
        bra .l
.no:    lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        clc
        rts

; ---- Use on (ownev.s UseOnCell): the carried thing at UseRec on the thing at ObjRec. Carry set: put on (said). ----
SpotUseOn:
        lda HkN
        bne .go
        clc
        rts
.go:    lda UseRec
        sta ItemPtr
        lda UseRec+2
        sta ItemPtr+2
        jsr IndexOf
        sta HkThing
        jsr ObjFlags            ; ItemPtr = the thing used on
        jmp SpotPutOn

HkD:     .dw 0
HkForce: .dw 0                  ; DrawSprite0: draw at HkFX, HkFY (the sprite's top-left) instead of its cell (b1104)
HkFX:      .dw 0
HkFY:      .dw 0
HkN:     .dw 0
HkNm:    .dw 0
HkK:     .dw 0
HkXo:     .dw 0
HkCnt:   .dw 0
HkFirst: .dw 0
HkJ:     .dw 0
HkI:     .dw 0
HkH:     .dw 0
HkT:     .dw 0
HkWant:  .dw 0
HkHX:    .dw 0
HkHY:    .dw 0
HkThing: .dw 0
HkTN:    .dw 0
HkTF:    .dw 0
HkTab:   .ds SPTAB_N
