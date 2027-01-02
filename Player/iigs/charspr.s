; Sandcastle RPG Maker - Apple IIgs player: the HUD's Character Sprite (issues.odt 2026-12-08; U6GameWindow.HudPanels.cs
; CharacterSpritePicked) - Savage Empire's and Martian Dreams' picture over the inventory: the member shown (their look), or
; the open bag's while one is open (then the grid holds only what is in it). The grid's cursor steps onto it (InvSel $FFFF -
; up or left from the first cell): picked, a thing being moved - the bag closes so it can go among the member's things;
; else its On Activate Common Event (CsCode), or by itself the open bag closes, else the stats show.
; Also the keys' then-run events (System Settings > Ultima 6 > keys): Option + 1-9 (Windows' F1-F9) - the member shown,
; then its event. GAME.DAT version 74 (after the crosshairs): x, y, w, h (w 0: none), its code ($FFFF none), 9 codes.

W_CARRYFULL = 133

; Carry set if the Avatar can take one more thing: what it carries loose (not in a bag, not worn) is fewer than the grid's
; cells (Windows: the HUD's Carried Items, issues.odt 2026-12-08). No grid: no limit.
AvatarHasRoom:
        lda InvMax
        bne .count
        sec
        rts
.count: lda ItemPtr
        pha
        lda ItemPtr+2
        pha
        lda Item
        pha
        stz CsN
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta Item
.l:     lda Item
        beq .done
        ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp #64                 ; carried, not gone, not in a bag (inventory.s Listed)
        bne .n
        ldy #14
        lda [ItemPtr],y
        cmp #$FFFF              ; the Avatar's
        bne .n
        inc CsN
.n:     lda #16
        jsr NextItem
        dec Item
        bra .l
.done:  pla
        sta Item
        pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        lda CsN
        cmp InvMax              ; carry clear: full
        bcc .room
        clc
        rts
.room:  sec
        rts
CsN:    .dw 0

; GAME.DAT (walk.s ParseWalk, Ptr + Y on it).
ParseCharSpr:
        ldx #0
.l:     lda [Ptr],y
        sta CsX,x
        iny
        iny
        inx
        inx
        cpx #2*14
        bcc .l
        rts

; The inventory view drawn (inventory.s RefreshInventory): the Character Sprite - the open bag's icon, else the member's look.
DrawCharSpr:
        lda CsW
        bne .go
        rts
.go:    lda CsX
        sta RX
        lda CsY
        sta RY
        lda CsW
        sta RW
        lda CsH
        sta RH
        jsr RestoreRect
        lda OpenBag
        cmp #$FFFF
        beq .member
        jsr ObjAt               ; the bag's own icon
        ldy #12
        lda [ItemPtr],y
        bra .draw
.member:
        lda ViewIdx             ; the member shown: the Avatar's look, or the member's (+4: its sprite)
        bne .m
        lda AvRec+4
        bra .draw
.m:     dec a
        jsr MemberAt
        ldy #4
        lda [MP],y
.draw:  cmp #$FFFF
        beq .out
        sta SprId
        lda SprAnimSeen         ; its frame now; animated, the grid is drawn again as it moves (sprite.s)
        sta InvSeenKeep
        stz SprAnimSeen
        jsr SprAnimSwap
        lda SprAnimSeen
        ora InvAnimSeen
        sta InvAnimSeen
        lda InvSeenKeep
        sta SprAnimSeen
        lda CellX
        pha
        lda CellY
        pha
        lda CsX
        sta CellX
        lda CsY
        sta CellY
        jsr DrawPic
        pla
        sta CellY
        pla
        sta CellX
.out:   rts

; The grid's cursor on the Character Sprite (inventory.s DrawInvCursor): CurRect round it.
CsCursorRect:
        lda CsX
        sta CurRect+2
        clc
        adc CsW
        sta CurRect+6
        lda CsY
        sta CurRect
        clc
        adc CsH
        sta CurRect+4
        rts

; Picked with the grid's cursor (inventory.s InvKey).
CsPick:
        lda Verb
        cmp #VERB_MOVE
        bne .act
        lda MoveIdx             ; a thing being moved out of the open bag: the bag closes - then a cell of the member's things
        cmp #$FFFF
        beq .act
        lda OpenBag
        cmp #$FFFF
        beq .act
        lda #$FFFF
        sta OpenBag
        stz InvSel
        jmp RefreshInventory
.act:   stz Mode
        lda #$FFFF
        sta MoveIdx
        jsr NewLine
        lda CsCode              ; its On Activate: the Common Event
        cmp #$FFFF
        beq .own
        jsr RefreshInventory
        jsr PromptLine
        lda #17
        ldx #$FFFE
        ldy CsCode
        jsr QueueEvent
        jmp RunQueue
.own:   lda OpenBag             ; by itself: the open bag closes, else the stats
        cmp #$FFFF
        beq .stats
        lda #$FFFF
        sta OpenBag
        stz InvSel
        jsr RefreshInventory
        jmp PromptLine
.stats: jsr ToggleView
        jmp PromptLine

; Option + a digit showed member A (1-9): its key's then-run event (solo.s SoloKey).
MemberKeyEvent:
        cmp #1
        bcc .out
        cmp #10
        bcs .out
        dec a
        asl a
        tax
        lda CsKeys,x
        cmp #$FFFF
        beq .out
        tay
        lda #17
        ldx #$FFFE
        jsr QueueEvent
        jmp RunQueue
.out:   rts

; EXT 46 HUD 6 action (4 bytes): HUD Panel - 0 the open bag closed, else the other view; 1 the inventory; 2 the portrait and
; stats; 3 the other view; 4 the open bag closed.
XtPanelAct:
        lda HlLvIdx
        cmp #5                  ; (b1151) 5 a member shown, 6 a carried bag opened (gcmore.s)
        bcc .old
        jmp XtPanelMore
.old:   lda HlLvIdx
        beq .own
        cmp #4
        beq .close
        cmp #3
        beq .flip
        dec a                   ; 1 -> view 0, 2 -> view 1
        cmp PanelView
        beq .done
        sta PanelView           ; (b1194: straight there - from one of the maker's views a flip is not enough)
        jsr DrawPanel
        bra .done
.flip:  jsr ToggleView
        bra .done
.own:   lda OpenBag
        cmp #$FFFF
        beq .flip
.close: lda OpenBag
        cmp #$FFFF
        beq .done
        lda #$FFFF
        sta OpenBag
        stz InvSel
        jsr RefreshInventory
.done:  lda #4
        jmp Next

CsX:    .dw 0
CsY:    .dw 0
CsW:    .dw 0
CsH:    .dw 0
CsCode: .dw $FFFF
CsKeys: .dw $FFFF,$FFFF,$FFFF,$FFFF,$FFFF,$FFFF,$FFFF,$FFFF,$FFFF
