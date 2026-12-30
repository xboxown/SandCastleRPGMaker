; Sandcastle RPG Maker - Apple IIgs player: Object Kits as one body (Engine/ObjectKitBuilder.cs; Windows *GameWindow.ObjectKits.cs,
; the C player's world.c). GAME.DAT version 83: each body - its pieces (objects of the map, each its square from the first
; piece's), its events (the map's), the kit's own look, name and icon, whether it can be taken, the first piece's own fields.
;  - Get on any piece: the whole body folds into its first piece - that record becomes the kit (its look, name, icon) and is
;    what is taken; the other pieces and the events are hidden (KitGetFold).
;  - Lying on the map folded (put down - Drop; a Get refused): unfolded where it lies - the first piece itself again, every
;    piece and event round it (KitSettle, after each command: PromptLine).
;  - A blow on any piece is a blow on the body: the first piece under the kit's name (break.s: its hit points are the whole
;    body's); broken, every piece and event goes and every chest of it spills (KitBreakAfter).
; Folded is the first piece's name being the kit's - kept so in a saved game. On the IIgs pieces stand on whole squares.

KB_SIZE = 142
KB_NP   = 0                     ; how many pieces
KB_NE   = 2                     ; how many events
KB_SPR  = 4                     ; the kit's look, name, icon
KB_NAME = 6
KB_ICON = 8
KB_TAKE = 10                    ; 1: it can be taken (its Too Heavy off)
KB_RSPR = 12                    ; the first piece's own look, name, icon, other, flags
KB_RNAM = 14
KB_RICO = 16
KB_ROTH = 18
KB_RFL  = 20
KB_P    = 22                    ; 12 pieces: object, dx, dy (the first: the first piece, 0, 0)
KB_E    = 94                    ; 6 events: map, event, dx, dy

; GAME.DAT version 83 at [Ptr],y: the bodies.
ParseKits:
        lda [Ptr],y
        cmp #21
        bcc .n
        lda #20
.n:     sta KitN
        iny
        iny
        stz KbI
        stz KbBase
.b:     lda KbI
        cmp KitN
        bcc .one
        jmp PlParse             ; then the HUD's Party List and things on it (partylist.s, spots.s - b1106)
.one:   lda [Ptr],y             ; its pieces, its events
        sta KbNP
        iny
        iny
        lda [Ptr],y
        sta KbNE
        dey
        dey
        ldx KbBase              ; the 11 words
        lda #11
        sta KbT
.h:     lda [Ptr],y
        sta KitTab,x
        inx
        inx
        iny
        iny
        dec KbT
        bne .h
        lda KbBase              ; the pieces: 3 words each
        clc
        adc #KB_P
        tax
        lda KbNP
        asl a
        clc
        adc KbNP
        beq .e
        sta KbT
.p:     lda [Ptr],y
        sta KitTab,x
        inx
        inx
        iny
        iny
        dec KbT
        bne .p
.e:     lda KbBase              ; the events: 4 words each
        clc
        adc #KB_E
        tax
        lda KbNE
        asl a
        asl a
        beq .nx
        sta KbT
.ev:    lda [Ptr],y
        sta KitTab,x
        inx
        inx
        iny
        iny
        dec KbT
        bne .ev
.nx:    lda KbBase
        clc
        adc #KB_SIZE
        sta KbBase
        inc KbI
        brl .b

; A = an object's number: carry set if it is a piece of a body - KbBase its body's place in KitTab.
KitFind:
        sta KbO
        stz KbI
        stz KbBase
.b:     lda KbI
        cmp KitN
        bcc .one
        clc
        rts
.one:   ldx KbBase
        lda KitTab+KB_NP,x
        beq .nb
        sta KbT
.p:     lda KitTab+KB_P,x
        cmp KbO
        beq .yes
        inx
        inx
        inx
        inx
        inx
        inx
        dec KbT
        bne .p
.nb:    lda KbBase
        clc
        adc #KB_SIZE
        sta KbBase
        inc KbI
        bra .b
.yes:   sec
        rts

; ItemPtr = the first piece of the body at KbBase.
KitRep:
        ldx KbBase
        lda KitTab+KB_P,x
        jmp ObjAddr

; Carry set if the body at KbBase is folded (its first piece's name the kit's).
KitFolded:
        jsr KitRep
        ldy #8
        lda [ItemPtr],y
        ldx KbBase
        cmp KitTab+KB_NAME,x
        bne .no
        sec
        rts
.no:    clc
        rts

; The object at ItemPtr out of its cell, if it is solid (the cell map: verbs.s FreeCell) - the cursor kept.
KitFreeIt:
        ldy #6
        lda [ItemPtr],y
        and #1+32+64+256
        cmp #1
        bne .x
        lda CurX
        pha
        lda CurY
        pha
        lda [ItemPtr]
        sta CurX
        ldy #2
        lda [ItemPtr],y
        sta CurY
        jsr FreeCell
        pla
        sta CurY
        pla
        sta CurX
.x:     rts

; ... into its cell, if it is solid and on the map.
KitTakeIt:
        ldy #6
        lda [ItemPtr],y
        and #1+32+64+256
        cmp #1
        bne .x
        lda CurX
        pha
        lda CurY
        pha
        lda [ItemPtr]
        sta CurX
        ldy #2
        lda [ItemPtr],y
        sta CurY
        jsr TakeCell
        pla
        sta CurY
        pla
        sta CurX
.x:     rts

; The body at KbBase's other pieces hidden (or out of the way for good - broken), its events away.
KitHideRest:
        ldx KbBase
        lda KitTab+KB_NP,x
        dec a
        beq .ev
        bmi .ev
        sta KbT
        txa
        clc
        adc #KB_P+6
        sta KbPO
.p:     ldx KbPO
        lda KitTab,x
        jsr ObjAddr
        jsr KitFreeIt
        ldy #6
        lda [ItemPtr],y
        ora #32
        sta [ItemPtr],y
        lda KbPO
        clc
        adc #6
        sta KbPO
        dec KbT
        bne .p
.ev:    lda #$FFFF              ; its events: on no square
        sta KbEX
        sta KbEY
        stz KbPlace
        jmp KitMoveEvents

; Its events (those of this map) to KbEX, KbEY + their dx, dy (KbPlace 1) or nowhere ($FFFF).
KitMoveEvents:
        ldx KbBase
        lda KitTab+KB_NE,x
        bne .go
        rts
.go:    sta KbT
        txa
        clc
        adc #KB_E
        sta KbEO
.e:     ldx KbEO
        lda KitTab,x            ; its map: this one?
        cmp CurMap
        bne .nx
        lda EvCount             ; event number n of the map
        sta KbN
        lda KitTab+2,x
        cmp KbN
        bcs .nx
        sta KbN
        lda EvPtr
        sta ItemPtr
        lda EvPtr+2
        sta ItemPtr+2
.w:     lda KbN
        beq .at
        ldy #6
        lda [ItemPtr],y
        clc
        adc #8
        jsr NextItem
        dec KbN
        bra .w
.at:    lda KbPlace
        bne .pl
        lda #$FFFF
        sta [ItemPtr]
        ldy #2
        sta [ItemPtr],y
        bra .nx
.pl:    ldx KbEO
        lda KbEX
        clc
        adc KitTab+4,x
        sta [ItemPtr]
        lda KbEY
        clc
        adc KitTab+6,x
        ldy #2
        sta [ItemPtr],y
.nx:    lda KbEO
        clc
        adc #8
        sta KbEO
        dec KbT
        bne .e
        rts

; Get on the object at ItemPtr: a piece of a body - the whole body folds into its first piece (ItemPtr then: it).
KitGetFold:
        jsr IndexOf
        jsr KitFind
        bcs .kit
        rts
.kit:   jsr KitFolded
        bcs .rep
        jsr KitRep              ; the first piece becomes the kit
        jsr KitFreeIt
        ldx KbBase
        ldy #4
        lda KitTab+KB_SPR,x
        sta [ItemPtr],y
        ldy #8
        lda KitTab+KB_NAME,x
        sta [ItemPtr],y
        ldy #10
        lda #$FFFF
        sta [ItemPtr],y
        ldy #12
        lda KitTab+KB_ICON,x
        sta [ItemPtr],y
        ldy #6                  ; not solid, nothing special; taken if its Too Heavy is off
        lda [ItemPtr],y
        and #$F000
        sta KbT
        lda KitTab+KB_TAKE,x
        and #1
        asl a
        ora KbT
        sta [ItemPtr],y
        jsr KitHideRest
.rep:   ldx KbBase              ; "Avatar gets" the kit
        lda KitTab+KB_NAME,x
        jsr NameNumber
        jmp KitRep

; After each command (PromptLine): every folded body lying on the map unfolded where it lies.
KitSettle:
        lda KitN
        bne .go
        rts
.go:    stz KbDrew
        stz KbI
        stz KbBase
.b:     lda KbI
        cmp KitN
        bcs .x
        jsr KitFolded
        bcc .nb
        ldy #6
        lda [ItemPtr],y
        and #32+64+256          ; on the map
        bne .nb
        jsr KitUnfold
        inc KbDrew
.nb:    lda KbBase
        clc
        adc #KB_SIZE
        sta KbBase
        inc KbI
        bra .b
.x:     lda KbDrew
        beq .r
        jmp DrawView
.r:     rts

; The folded body at KbBase unfolded where its first piece lies.
KitUnfold:
        jsr KitRep
        lda [ItemPtr]
        sta KbEX
        ldy #2
        lda [ItemPtr],y
        sta KbEY
        ldy #6
        lda [ItemPtr],y
        and #$F000
        sta KbBits
        ldx KbBase              ; the first piece itself again
        ldy #4
        lda KitTab+KB_RSPR,x
        sta [ItemPtr],y
        ldy #8
        lda KitTab+KB_RNAM,x
        sta [ItemPtr],y
        ldy #10
        lda KitTab+KB_ROTH,x
        sta [ItemPtr],y
        ldy #12
        lda KitTab+KB_RICO,x
        sta [ItemPtr],y
        ldy #14
        lda #$FFFF
        sta [ItemPtr],y
        ldy #6
        lda KitTab+KB_RFL,x
        and #$0FFF-32-64-256
        ora KbBits
        sta [ItemPtr],y
        jsr KitTakeIt
        ldx KbBase              ; the others round it
        lda KitTab+KB_NP,x
        dec a
        beq .ev
        bmi .ev
        sta KbT
        txa
        clc
        adc #KB_P+6
        sta KbPO
.p:     ldx KbPO
        lda KitTab,x
        jsr ObjAddr
        ldx KbPO
        lda KbEX
        clc
        adc KitTab+2,x
        sta [ItemPtr]
        lda KbEY
        clc
        adc KitTab+4,x
        ldy #2
        sta [ItemPtr],y
        ldy #14
        lda #$FFFF
        sta [ItemPtr],y
        ldy #6
        lda [ItemPtr],y
        and #$0FFF-32-64-256
        ora KbBits
        sta [ItemPtr],y
        jsr KitTakeIt
        lda KbPO
        clc
        adc #6
        sta KbPO
        dec KbT
        bne .p
.ev:    lda #1                  ; its events round it
        sta KbPlace
        jmp KitMoveEvents

; A new map (maps.s): its bodies' events where the bodies lie now - nowhere while folded, carried or broken.
KitEvSync:
        lda KitN
        bne .go
        rts
.go:    stz KbI
        stz KbBase
.b:     lda KbI
        cmp KitN
        bcs .x
        jsr KitRep
        lda [ItemPtr]
        sta KbEX
        ldy #2
        lda [ItemPtr],y
        sta KbEY
        ldy #6
        lda [ItemPtr],y
        and #32+64+256
        beq .on
        stz KbPlace
        bra .mv
.on:    jsr KitFolded
        lda #0
        bcs .pl
        inc a
.pl:    sta KbPlace
.mv:    jsr KitMoveEvents
        lda KbBase
        clc
        adc #KB_SIZE
        sta KbBase
        inc KbI
        bra .b
.x:     rts

; break.s BreakHit: a blow on a piece is a blow on the body - the first piece under the kit's name (its hit points: the whole
; body's). KbStruck: the body hit (0 none).
KitBreakRedirect:
        stz KbStruck
        jsr IndexOf
        jsr KitFind
        bcs .kit
        rts
.kit:   jsr KitFolded
        bcc .on
        rts                     ; (folded: it is the kit already)
.on:    lda KbBase
        inc a
        sta KbStruck
        jsr KitRep
        ldy #8
        ldx KbBase
        lda KitTab+KB_NAME,x
        sta [ItemPtr],y
        rts

; After the blow: broken - every piece and event of it goes, every chest of it spills; else the first piece's own name back.
KitBreakAfter:
        lda KbStruck
        bne .go
        rts
.go:    dec a
        sta KbBase
        stz KbStruck
        jsr KitRep
        ldy #6
        lda [ItemPtr],y
        and #32
        bne .broken
        ldy #8
        ldx KbBase
        lda KitTab+KB_RNAM,x
        sta [ItemPtr],y
        rts
.broken:
        ldy #8                  ; (its own name again, gone)
        ldx KbBase
        lda KitTab+KB_RNAM,x
        sta [ItemPtr],y
        ldx KbBase              ; its chests spill where they stand
        lda KitTab+KB_NP,x
        sta KbT
        txa
        clc
        adc #KB_P
        sta KbPO
.c:     ldx KbPO
        lda KitTab,x
        sta BrIdx
        jsr ObjAddr
        ldy #6
        lda [ItemPtr],y
        and #128
        beq .nc
        lda [ItemPtr]
        sta BrX
        ldy #2
        lda [ItemPtr],y
        sta BrY
        jsr BrSpill
.nc:    lda KbPO
        clc
        adc #6
        sta KbPO
        dec KbT
        bne .c
        jsr KitHideRest
        jmp DrawView

KitN:     .dw 0
KbI:      .dw 0
KbBase:   .dw 0
KbT:      .dw 0
KbNP:     .dw 0
KbNE:     .dw 0
KbO:      .dw 0
KbN:      .dw 0
KbPO:     .dw 0
KbEO:     .dw 0
KbEX:     .dw 0
KbEY:     .dw 0
KbBits:   .dw 0
KbPlace:  .dw 0
KbDrew:   .dw 0
KbStruck: .dw 0
KitTab:   .ds 20*KB_SIZE        ; (20 bodies a game: the program's data is one 64 KB segment)

; AoName $FFFC (ext.s AoFind; b905): piece number AoX of the Object Kit copy whose event runs - wherever the copy is now.
; A map event: the body listing it (event EvScan - 1 of this map); a thing's own event: the body its thing (SelfRec) is a
; piece of. ItemPtr on the piece, carry set if it is on this map (not gone, carried or inside); AoX, AoY, AoName its own.
KitPieceThing:
        lda RunIsOwn
        beq .map
        lda SelfRec+2
        bne .sr
        brl .no
.sr:    sta ItemPtr+2
        lda SelfRec
        sta ItemPtr
        jsr IndexOf
        jsr KitFind
        bcs .gotj
        brl .no
.gotj:  brl .got
.map:   lda EvScan
        dec a
        sta KbRun
        stz KbI
        stz KbBase
.b:     lda KbI
        cmp KitN
        bcc .bb
        brl .no
.bb:    ldx KbBase
        lda KitTab+KB_NE,x
        beq .nb
        sta KbT
        txa
        clc
        adc #KB_E
        tax
.e:     lda KitTab,x            ; its map, its event number
        cmp CurMap
        bne .ne
        lda KitTab+2,x
        cmp KbRun
        bne .ne
        brl .got
.ne:    txa
        clc
        adc #8
        tax
        dec KbT
        bne .e
.nb:    lda KbBase
        clc
        adc #KB_SIZE
        sta KbBase
        inc KbI
        bra .b
.got:   ldx KbBase
        lda AoX
        cmp KitTab+KB_NP,x
        bcs .no
        asl a                   ; 6 bytes a piece
        sta KbT
        asl a
        clc
        adc KbT
        clc
        adc KbBase
        tax
        lda KitTab+KB_P,x
        cmp ObjCount
        bcs .no
        jsr ObjAt
        ldy #6
        lda [ItemPtr],y
        and #$F000+32+64+256
        cmp CurBits
        bne .no
        lda [ItemPtr]
        sta AoX
        ldy #2
        lda [ItemPtr],y
        sta AoY
        ldy #8
        lda [ItemPtr],y
        sta AoName
        sec
        rts
.no:    clc
        rts

KbRun:    .dw 0
RunIsOwn: .dw 0
