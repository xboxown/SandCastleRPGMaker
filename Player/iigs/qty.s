; Sandcastle RPG Maker - Apple IIgs player: stacks (issues.odt 2026-12-08), as the Windows Ultima 6 engine - a stack of rocks,
; arrows... is one thing with how many under it in tiny digits (Sprite Editor > Fonts > Quantity Digits, or built-in ones);
; a shot takes one from the stack; the last one gone, the thing is gone. GAME.DAT version 75 (after the Character Sprite):
; the first of the ten digits' sprites ($FFFF none), u16 count, each (object, how many). The counts live in a handle, a word
; an object (1 for most) - SAVE.DAT keeps them after the objects (save.s).

QTY_W = 4                       ; a digit's step (its sprite: 6 x 7, its outline over the next)

; GAME.DAT (walk.s ParseWalk, after ParseCharSpr: Ptr + Y on it).
ParseQty:
        lda [Ptr],y
        sta QtyDigit
        iny
        iny
        lda [Ptr],y
        sta QtyT
        iny
        iny
        sty QtyY
        sty QtyY2
        jsr QtyMem
        bcs .out
        jsr QtyOn
        ldy QtyY
.l:     lda QtyT
        beq .done
        lda [Ptr],y             ; the object
        asl a
        sta QtyI
        iny
        iny
        lda [Ptr],y             ; how many
        iny
        iny
        sty QtyY2
        phy
        ldy QtyI
        sta [SvPtr],y
        ply
        dec QtyT
        bra .l
.done:  jsr QtyOff
        ldy QtyY2
        rts
.out:   ldy QtyY2
        rts

; SvPtr (a saved game's, the path search's - kept) on the counts while they are read or changed.
QtyOn:  lda SvPtr
        sta QtyKeep
        lda SvPtr+2
        sta QtyKeep+2
        lda QtyP
        sta SvPtr
        lda QtyP+2
        sta SvPtr+2
        rts
QtyOff: lda QtyKeep
        sta SvPtr
        lda QtyKeep+2
        sta SvPtr+2
        rts

; The counts' memory, every one 1 (once): carry set if there is none. QtyP on it.
QtyMem: lda QtyH
        ora QtyH+2
        bne .p
        pha
        pha
        pea 0
        lda ObjCount
        asl a
        inc a
        inc a
        pha
        lda UserId
        pha
        pea $C000               ; locked, fixed
        pea 0
        pea 0
        tool $0902              ; NewHandle
        pla
        sta QtyH
        pla
        sta QtyH+2
        bcc .p0
        stz QtyH
        stz QtyH+2
        sec
        rts
.p0:    jsr .ptr
        jsr QtyOn
        ldy #0                  ; every one 1
        lda #1
.f:     sta [SvPtr],y
        iny
        iny
        cpy QtyBytes
        bcc .f
        jsr QtyOff
        clc
        rts
.p:     jsr .ptr
        clc
        rts
.ptr:   lda QtyH
        sta Dst
        lda QtyH+2
        sta Dst+2
        lda [Dst]
        sta QtyP
        ldy #2
        lda [Dst],y
        sta QtyP+2
        lda ObjCount
        asl a
        sta QtyBytes
        rts

; GAME.DAT version 77: the things that stack - u16 count, each (name, the most in one stack: Object Editor > Bundle).
STK_MAX = 64
ParseStk:
        lda [Ptr],y
        cmp #STK_MAX+1
        bcc .n
        lda #STK_MAX
.n:     asl a
        asl a
        sta StkT
        iny
        iny
        ldx #0
.c:     cpx StkT
        bcs .d
        lda [Ptr],y
        sta StkTab,x
        iny
        iny
        inx
        inx
        bra .c
.d:     rts

; A = a name -> A = the most in one stack of it, 0: it doesn't stack.
StkMost:
        ldx #0
.f:     cpx StkT
        bcs .no
        cmp StkTab,x
        beq .y
        inx
        inx
        inx
        inx
        bra .f
.y:     lda StkTab+2,x
        rts
.no:    lda #0
        rts

; Get (verbs.s): the thing at ItemPtr - a stack of the same thing the Avatar carries with room for it (Windows:
; TryCombineIntoContents)? Carry set: QtyJoinTo = that one. ItemPtr kept.
QtyCanJoin:
        lda #$FFFF
        sta QtyJoinTo
        ldy #8
        lda [ItemPtr],y
        sta QtyNm
        jsr StkMost
        bne .s
        clc
        rts
.s:     sta QtyMost
        lda ItemPtr
        sta QtyKp
        lda ItemPtr+2
        sta QtyKp+2
        jsr IndexOf
        sta QtyMe
        jsr QtyOf
        sta QtyCnt
        stz QtyI2
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
.l:     lda QtyI2
        cmp ObjCount
        bcs .none
        cmp QtyMe
        beq .n
        ldy #8
        lda [ItemPtr],y
        cmp QtyNm
        bne .n
        ldy #6                  ; carried, not gone, not in a bag
        lda [ItemPtr],y
        and #$F000+96+256
        cmp #64
        bne .n
        ldy #14                 ; the Avatar's
        lda [ItemPtr],y
        cmp #$FFFF
        bne .n
        lda QtyI2
        jsr QtyOf
        clc
        adc QtyCnt
        cmp QtyMost
        beq .yes
        bcs .n
.yes:   lda QtyI2
        sta QtyJoinTo
        jsr .back
        sec
        rts
.n:     inc QtyI2
        lda #16
        jsr NextItem
        bra .l
.none:  jsr .back
        clc
        rts
.back:  lda QtyKp
        sta ItemPtr
        lda QtyKp+2
        sta ItemPtr+2
        rts

; The thing at ItemPtr joins stack QtyJoinTo: its count added there, the thing gone.
QtyJoinApply:
        jsr IndexOf
        jsr QtyOf
        sta QtyCnt
        ldy #6
        lda [ItemPtr],y
        ora #32
        sta [ItemPtr],y
        ldy #8                  ; (a spare again: Drop's part of a stack, Give, Create Object use it)
        lda #$FFFF
        sta [ItemPtr],y
        lda QtyH
        ora QtyH+2
        beq .o
        lda QtyJoinTo
        asl a
        tay
        jsr QtyOn
        lda [SvPtr],y
        clc
        adc QtyCnt
        sta [SvPtr],y
        jsr QtyOff
.o:     rts

; Object A's count = X.
QtySet: asl a
        tay
        lda QtyH
        ora QtyH+2
        beq .x
        jsr QtyOn
        txa
        sta [SvPtr],y
        jsr QtyOff
.x:     rts

; GAME.DAT version 78: the slot rules (u16 count, each a name and its rule: bit 15 two-handed, bits 0-3 its own slot - ammo, bags).
ParseSlotRules:
        lda [Ptr],y
        cmp #65
        bcc .n
        lda #64
.n:     asl a
        asl a
        sta SrT
        iny
        iny
        ldx #0
.c:     cpx SrT
        bcs .d
        lda [Ptr],y
        sta SrTab,x
        iny
        iny
        inx
        inx
        bra .c
.d:     lda [Ptr],y             ; version 79: the body slots while two-handed (wear.s CovTab: mode, sprite - BodySlots' order)
        cmp #17
        bcc .cn
        lda #16
.cn:    asl a
        asl a
        sta CovT
        iny
        iny
        ldx #0
.cc:    cpx CovT
        bcs .cd
        lda [Ptr],y
        sta CovTab,x
        iny
        iny
        inx
        inx
        bra .cc
.cd:    lda [Ptr],y             ; version 80: containers' looks by state (bed.s BoxLook: 8 words each)
        cmp #33
        bcc .bn
        lda #32
.bn:    sta BxCount
        asl a
        asl a
        asl a
        asl a
        sta BxT
        iny
        iny
        ldx #0
.bc:    cpx BxT
        bcs .bd
        lda [Ptr],y
        sta BxTab,x
        iny
        iny
        inx
        inx
        bra .bc
.bd:    lda [Ptr],y             ; version 80: solid things' squares (bed.s OccMark: name, dx0, dx1, dy0, dy1)
        cmp #65
        bcc .fn
        lda #64
.fn:    sta FpCount
        asl a
        asl a
        clc
        adc FpCount             ; x 5 words
        asl a
        sta BxT
        iny
        iny
        ldx #0
.fc:    cpx BxT
        bcs .fd
        lda [Ptr],y
        sta FpTab,x
        iny
        iny
        inx
        inx
        bra .fc
.fd:    lda [Ptr],y             ; version 80: traps' icons (bed.s BoxLook: name, icon)
        cmp #33
        bcc .tn
        lda #32
.tn:    sta TrIcoN
        asl a
        asl a
        sta BxT
        iny
        iny
        ldx #0
.tc:    cpx BxT
        bcs .td
        lda [Ptr],y
        sta TrIcoTab,x
        iny
        iny
        inx
        inx
        bra .tc
.td:    lda [Ptr],y             ; version 80: the Weights piece (weights.s): x ($FFFF none), y, w, h, colour, its words
        sta WtX
        cmp #$FFFF
        beq .wd
        iny
        iny
        ldx #0
.wp:    lda [Ptr],y
        sta WtY,x
        iny
        iny
        inx
        inx
        cpx #8
        bcc .wp
        lda [Ptr],y             ; the words: a length byte, the text, 0
        and #$00FF
        cmp #41
        bcc .wl
        lda #40
.wl:    sta WtLen
        iny
        ldx #0
        sep #$20
        .a8
.wc:    cpx WtLen
        bcs .we
        lda [Ptr],y
        sta WtPat,x
        iny
        inx
        bra .wc
.we:    lda #0
        sta WtPat,x
        rep #$20
        .a16
        iny                     ; (past its 0)
        bra .he
.wd:    iny
        iny
.he:    tya                     ; version 81: who hears (senses.s)
        jsr AddPtr
        jmp ParseHear
BxT:    .dw 0
CovT:   .dw 0
CovTab: .ds 64

; A = a name -> A = its slot rule (0 none; flags set by it: minus - two-handed).
SlotRuleOf:
        ldx #0
.f:     cpx SrT
        bcs .no
        cmp SrTab,x
        beq .y
        inx
        inx
        inx
        inx
        bra .f
.y:     lda SrTab+2,x
        rts
.no:    lda #0
        rts
SrT:    .dw 0
SrTab:  .ds 256

; A = object -> A = how many (1 with no memory).
QtyOf:  asl a
        tay
        lda QtyH
        ora QtyH+2
        bne .r
        lda #1
        rts
.r:     jsr QtyOn
        lda [SvPtr],y
        pha
        jsr QtyOff
        pla
        rts

; One less of the object at ItemPtr: carry set if some are left (the thing stays), clear if that was the last.
QtyTakeOne:
        jsr IndexOf
        asl a
        tay
        lda QtyH
        ora QtyH+2
        beq .last
        jsr QtyOn
        lda [SvPtr],y
        cmp #2
        bcc .last0
        dec a
        sta [SvPtr],y
        jsr QtyOff
        sec
        rts
.last0: jsr QtyOff
.last:  clc
        rts

; The object at ItemPtr's count under it, if more than one: on the map (DrawObjects: CellX, CellY its cell's screen place) -
; QtyCell 16 - or in a grid's cell (ShowOne: CellX, CellY its corner) - QtyCell GridCell, drawn with DrawPic.
QtyDrawMap:
        lda #16
        sta QtyCell
        stz QtyGrid
        bra QtyDraw
QtyDrawGrid:
        lda GridCell
        sta QtyCell
        lda #1
        sta QtyGrid
QtyDraw:
        lda QtyDigit
        cmp #$FFFF
        bne .some
.out:   rts
.some:  jsr IndexOf
        jsr QtyOf
        cmp #2
        bcc .out
        cmp #1000
        bcc .n
        lda #999
.n:     sta QtyN                ; its digits, the first last
        stz QtyD
.dg:    lda QtyN
        ldx #0                  ; QtyN / 10
.div:   cmp #10
        bcc .rem
        sbc #10
        inx
        bra .div
.rem:   ldy QtyD
        sta QtyDs,y
        iny
        iny
        sty QtyD
        stx QtyN
        txa
        bne .dg
        lda CellX               ; kept round the drawing
        pha
        lda CellY
        pha
        lda SprId
        pha
        lda QtyD                ; the first digit's left: the cell's middle less half the number's width (digits * 2)
        lsr a                   ; (digits)
        asl a
        asl a                   ; digits * 4
        lsr a                   ; / 2
        sta QtyT
        lda QtyCell
        lsr a
        sec
        sbc QtyT
        and #$FFFE              ; (an even pixel)
        clc
        adc 5,s                 ; the cell's left (CellX kept: SprId 1,s, CellY 3,s, CellX 5,s)
        sta QtyX
        lda 3,s                 ; (CellY)
        clc
        adc QtyCell
        sec
        sbc #7                  ; the bottom row of the cell
        sta QtyYy
.each:  lda QtyD
        beq .done
        dec a
        dec a
        sta QtyD
        tay
        lda QtyDs,y
        clc
        adc QtyDigit
        sta SprId
        lda QtyGrid
        bne .grid
        jsr SprAnimSwap         ; the built-in digits pulse: its frame now (the view drawn again as it moves - sprite.s)
        lda QtyX                ; the map: DrawSprite stands it on CellX + 8 - 3, CellY + 16 - 7
        sec
        sbc #5
        sta CellX
        lda QtyYy
        sec
        sbc #9
        sta CellY
        jsr DrawSprite0
        bra .next
.grid:  lda SprAnimSeen           ; in the grid: its frame now, the grid drawn again as it moves (as ShowOne's icons)
        sta QtySeen
        stz SprAnimSeen
        jsr SprAnimSwap
        lda SprAnimSeen
        ora InvAnimSeen
        sta InvAnimSeen
        lda QtySeen
        sta SprAnimSeen
        lda QtyX
        sta CellX
        lda QtyYy
        sta CellY
        jsr DrawPic
.next:  lda QtyX
        clc
        adc #QTY_W
        sta QtyX
        bra .each
.done:  pla
        sta SprId
        pla
        sta CellY
        pla
        sta CellX
        rts

; SAVE.DAT: the counts (save.s) - A, X: where; Y: how many bytes. No memory: none.
QtySaveBlock:
        lda QtyH
        ora QtyH+2
        bne .y
        sec
        rts
.y:     jsr QtyMem
        lda QtyP
        ldx QtyP+2
        ldy QtyBytes
        clc
        rts

QtyH:     .dd 0
QtySeen:  .dw 0
QtyKeep:  .dd 0
QtyP:     .dd 0
QtyBytes: .dw 0
QtyDigit: .dw $FFFF
QtyT:     .dw 0
QtyY:     .dw 0
StkT:     .dw 0
StkTab:   .ds STK_MAX*4
QtyJoinTo: .dw $FFFF
QtyNm:    .dw 0
QtyMost:  .dw 0
QtyMe:    .dw 0
QtyCnt:   .dw 0
QtyI2:    .dw 0
QtyKp:    .dd 0
QtyY2:    .dw 0
QtyI:     .dw 0
QtyN:     .dw 0
QtyD:     .dw 0
QtyX:     .dw 0
QtyYy:    .dw 0
QtyCell:  .dw 0
QtyGrid:  .dw 0
QtyDs:    .ds 8
