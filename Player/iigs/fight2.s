; Sandcastle RPG Maker - Apple IIgs player: the user's issues.odt of 2026-12-21. A hit's spark on whoever is struck (Sprite Editor > Hit Spark, as
; the Windows engine's FlashHit): shown a moment, no key to press. The grid's cursor goes to the nearest cell the arrow's way, from anywhere
; (U6GameWindow.U6Verbs.cs MoveHudCursor): it went strictly one after the other. Use readies a weapon with no slot of its own in a free hand,
; ammo in its own slot. Move of a stack asks "How many?" first.

; DefP was struck - anyone: the Avatar, a monster, a villager; a blow, a shot, a trap, a cannon, a spell, poison: the spark over it, about a
; sixth of a second. (WP, AtkP, DefP, CP kept for whoever goes on with them.)
HitSpark:
        lda SparkSpr
        cmp #$FFFF
        bne .go
        rts
.go:    ldx #14
.sv:    lda SpKeepA,x
        phx
        tax
        lda $00,x
        plx
        sta SpKeep,x
        dex
        dex
        bpl .sv
        lda #1
        sta NoBlit
        jsr DrawView
        jsr ViewCorner
        ldy #2
        lda [DefP],y
        pha
        lda [DefP]
        tax
        ply
        jsr CellOnScreen
        bcc .e
        lda SparkSpr
        sta SprId
        jsr DrawSprite
.e:     jsr BlitView
        jsr SpTick
        sta SpT
.w:     jsr SpTick
        sec
        sbc SpT
        cmp #10
        bcc .w
        stz NoBlit
        jsr DrawView
        ldx #14
.rs:    lda SpKeep,x
        phx
        pha
        lda SpKeepA,x
        tax
        pla
        sta $00,x
        plx
        dex
        dex
        bpl .rs
        rts
; the spark on WP
SparkWP:
        lda DefP
        pha
        lda DefP+2
        pha
        lda WP
        sta DefP
        lda WP+2
        sta DefP+2
        jsr HitSpark
        pla
        sta DefP+2
        pla
        sta DefP
        rts
SpKeepA: .dw WP, WP+2, AtkP, AtkP+2, DefP, DefP+2, CP, CP+2
SpKeep:  .ds 16
SpTick: pha
        pha
        tool $2503              ; TickCount
        pla
        plx
        rts

; Carry set if a fight's words are for the player: the one who strikes or the one struck is in the view, or one of the party (U6GameWindow.U6Combat.cs
; TellAttack, InView).
TellSeen:
        jsr ViewCorner
        lda DefP
        ldx DefP+2
        jsr .one
        bcs .o
        lda AtkP
        ldx AtkP+2
        jsr .one
.o:     rts
.one:   sta TsP
        stx TsP+2
        ora TsP+2
        beq .no
        lda TsP
        cpx MyBank              ; the Avatar's record
        bne .ch
        cmp #AvRec
        beq .yes
.ch:    lda DefP                ; (read through DefP, put back)
        pha
        lda DefP+2
        pha
        lda TsP
        sta DefP
        lda TsP+2
        sta DefP+2
        ldy #2                  ; (the party walks beside the Avatar: in the view)
        lda [DefP],y
        pha
        lda [DefP]
        tax
        ply
        jsr CellOnScreen
        pla
        sta DefP+2
        pla
        sta DefP                ; (carry kept)
        rts
.yes:   sec
        rts
.no:    clc
        rts
TsP:    .dd 0

; The arrow (T2 across, T3 down): InvSel = the nearest cell that way, by their middles: how far that way + 2 x how far beside it.
InvStep:
        lda InvSel
        jsr CellMid
        lda CmX
        sta IsX
        lda CmY
        sta IsY
        lda #$7FFF
        sta IsBest
        lda InvSel
        sta IsTo
        lda CsW                 ; the Character Sprite is one too ($FFFF)
        beq .n0
        lda #$FFFF
        bra .f0
.n0:    lda #0
.f0:    sta IsI
.l:     lda IsI
        cmp InvSel
        beq .n
        jsr CellMid
        lda CmX
        sec
        sbc IsX
        sta CmX
        lda CmY
        sec
        sbc IsY
        sta CmY
        lda T2                  ; along the arrow, beside it
        beq .ver
        bpl .r
        lda #0
        sec
        sbc CmX
        sta CmX
.r:     lda CmX
        sta IsA
        lda CmY
        bra .sc
.ver:   lda T3
        bpl .d
        lda #0
        sec
        sbc CmY
        sta CmY
.d:     lda CmY
        sta IsA
        lda CmX
.sc:    bpl .p
        eor #$FFFF
        inc a
.p:     asl a
        clc
        adc IsA
        sta IsS
        lda IsA
        beq .n
        bmi .n
        lda IsS
        cmp IsBest
        bcs .n
        sta IsBest
        lda IsI
        sta IsTo
.n:     inc IsI
        lda IsI
        cmp InvCount
        bcs .dn
        brl .l
.dn:    lda IsTo
        sta InvSel
        rts
; cell A's middle ($FFFF the Character Sprite)
CellMid:
        cmp #$FFFF
        bne .c
        jsr CsCursorRect
        lda CurRect+2
        clc
        adc CurRect+6
        lsr a
        sta CmX
        lda CurRect
        clc
        adc CurRect+4
        lsr a
        sta CmY
        rts
.c:     asl a
        tax
        lda GridCell
        lsr a
        pha
        clc
        adc InvRX,x
        sta CmX
        pla
        clc
        adc InvRY,x
        sta CmY
        rts

; The body slot Use readies Src in: A (0: none). Its own; ammo's by its rule; none of its own: the right hand if free, else the left, else the right.
WearSlot:
        ldy #10
        lda [Src],y
        and #$FC00
        cmp #$C800
        bne .w
        ldy #8
        lda [Src],y
        jsr SlotRuleOf
        and #$000F
        bne .x
        bra .hand
.w:     ldy #10
        lda [Src],y
        xba
        lsr a
        lsr a
        and #$000F
        bne .x
.hand:  lda #10
        jsr WornIn
        bcs .left
        lda #10
        rts
.left:  lda #11
        jsr WornIn
        lda #10
        bcs .x
        lda #11
.x:     cmp #0
        rts

; Src, about to be worn, out of whatever bag it is in: the shown member's own.
OutOfBag:
        ldy #6
        lda [Src],y
        and #256
        beq .o
        lda [Src],y
        and #$FEFF
        ora #64
        sta [Src],y
        ldy #14
        lda CurOwner
        sta [Src],y
.o:     rts

; Move's thing (GridRec) is a stack: how many first. Carry set: asked (DropCntKey goes on to MoveCounted).
MoveAsk:
        lda MoveIdx
        jsr QtyOf
        cmp #2
        bcs .ask
        clc
        rts
.ask:   lda GridRec
        sta DropRec
        lda GridRec+2
        sta DropRec+2
        lda #1
        sta MvAsk
        lda #$FFFF
        sta DropCnt
        stz DcLen
        stz DcIn
        jsr NewLine
        lda #W_HOWMANY
        jsr PrintSaid
        lda #18
        sta Mode
        sec
        rts
; ... so many: the part on its own, still where the stack is; then "Where?"
MoveCounted:
        stz MvAsk
        lda DropRec
        pha
        jsr DropSplit
        pla
        cmp DropRec
        beq .all
        lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        lda #$FFFF              ; (no cell of its own yet)
        sta [ItemPtr]
.all:   lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        jsr IndexOf
        sta MoveIdx
        jmp MoveWhere

MvAsk:    .dw 0
SparkSpr: .dw $FFFF
SpT:      .dw 0
CmX:      .dw 0
CmY:      .dw 0
IsX:      .dw 0
IsY:      .dw 0
IsI:      .dw 0
IsA:      .dw 0
IsS:      .dw 0
IsBest:   .dw 0
IsTo:     .dw 0
