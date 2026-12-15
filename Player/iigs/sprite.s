; Animated sprites (b745, GAME.DAT version 69) - as the Windows Ultima 6 engine's SpriteAnimator: an object's, a character's,
; a wall's sprite with frames plays them, at its own speed (at most 10 a second here), looping or once.
; GAME.DAT: the top byte of a sprite's offset (SprTab +3) is its record's number + 1 (0: not animated); the records after the
; sprites, 10 bytes each: +0 its first other frame (a sprite), +2 frames (bit 15: once, stays on the last), +4 ticks a frame,
; +6 the frame now (0: the sprite itself), +8 the tick of the next frame. The editor puts the other frames after every sprite.

; SprId -> the frame of it shown now; notes SprAnimSeen (an animated sprite drawn: the view is drawn again when it changes).
SprAnimSwap:
        lda SprId
        asl a
        asl a
        tay
        iny
        iny
        lda [SprTab],y
        and #$FF00
        bne .anim
        rts
.anim:  xba
        dec a
        sta SaT                 ; its record: SprAnimPtr + n * 10
        asl a
        sta SaT2
        asl a
        asl a
        clc
        adc SaT2
        clc
        adc SprAnimPtr
        sta Src
        lda SprAnimPtr+2
        adc #0
        sta Src+2
        lda #1
        sta SprAnimSeen
        ldy #6
        lda [Src],y             ; its frame now
        beq .out
        dec a
        ldy #0
        clc
        adc [Src],y
        sta SprId
.out:   rts

; A = a sprite: its animation from its first frame again, the next frame its ticks from now (Windows: a new SpriteAnimator).
SprAnimRestart:
        asl a
        asl a
        tay
        iny
        iny
        lda [SprTab],y
        and #$FF00
        bne .anim
        rts
.anim:  xba
        dec a
        asl a
        sta SaT2
        asl a
        asl a
        clc
        adc SaT2
        clc
        adc SprAnimPtr
        sta Src
        lda SprAnimPtr+2
        adc #0
        sta Src+2
        ldy #6
        lda #0
        sta [Src],y
        pha
        pha
        tool $2503              ; GetTick
        pla
        sta SaT2
        pla
        ldy #4
        lda [Src],y
        clc
        adc SaT2
        ldy #8
        sta [Src],y
        rts

; Each animated sprite's next frame when its time comes (SaTick: now); one drawn in the view: the view drawn again.
SprAnimRun:
        lda SprAnimN
        bne .go
        rts
.go:    lda SprAnimPtr
        sta Src
        lda SprAnimPtr+2
        sta Src+2
        stz SaChanged
        ldx SprAnimN
.l:     ldy #8
        lda SaTick
        sec
        sbc [Src],y
        bmi .n                  ; not yet
        ldy #4
        lda [Src],y             ; its next tick: a frame on
        ldy #8
        clc
        adc [Src],y
        sta [Src],y
        lda SaTick              ; far behind (the first time, a long wait): from now
        sec
        sbc [Src],y
        bmi .adv
        ldy #4
        lda [Src],y
        clc
        adc SaTick
        ldy #8
        sta [Src],y
.adv:   ldy #2
        lda [Src],y
        and #$7FFF
        sta SaT
        ldy #6
        lda [Src],y
        inc a
        cmp SaT
        bcc .set
        ldy #2
        lda [Src],y
        bmi .n                  ; once: stays on its last frame
        lda #0
.set:   ldy #6
        sta [Src],y
        inc SaChanged
.n:     clc
        lda Src
        adc #10
        sta Src
        lda Src+2
        adc #0
        sta Src+2
        dex
        bne .l
        lda SaChanged
        beq .out
        lda InvAnimSeen         ; an animated thing in the grid or a slot: they again (inventory.s)
        beq .noinv
        lda SceneOn
        bne .noinv
        lda Mode
        cmp #7
        bcs .noinv
        jsr RefreshInventory
.noinv: lda SceneOn             ; a scene with an animated picture: the scene again (scene.s); a scene up: never the world
        beq .view
        lda SceneAnim
        beq .out
        jmp SceneDraw
.view:  lda SprAnimSeen         ; none in sight: nothing to draw
        beq .out
        lda SaDrawn             ; the tiles' animation has just drawn it
        bne .out
        lda Mode                ; (not over a question's cursor or a screen of its own)
        cmp #7
        bcs .out
        jsr DrawView
.out:   rts

SprAnimN:   .dw 0
SprAnimPtr: .dd 0
SprAnimSeen: .dw 0
SaTick:     .dw 0
SaDrawn:    .dw 0
SaChanged:  .dw 0
SaT:        .dw 0
SaT2:       .dw 0

; The game's font (the Sprite Editor's InGameFont, made a QuickDraw II font by the editor): every word drawn with it - the talk,
; the HUD, the title, the questions (QuickDraw draws them all). None in GAME.DAT: the IIgs's own font, as before. Once.
FontSetUp:
        lda FontLen
        beq .out
        lda FontHdl
        ora FontHdl+2
        bne .set
        pha
        pha
        pea 0
        lda FontLen
        pha
        lda UserId
        pha
        pea $C000               ; locked, fixed
        pea 0
        pea 0
        tool $0902              ; NewHandle
        pla
        sta FontHdl
        pla
        sta FontHdl+2
        bcs .no
        lda FontPtr+2           ; its bytes from GAME.DAT
        pha
        lda FontPtr
        pha
        lda FontHdl+2
        pha
        lda FontHdl
        pha
        pea 0
        lda FontLen
        pha
        tool $2802              ; PtrToHand (Memory Manager: $28 of tool set $02 - $2828 was no tool at all, so the real
                                ; IIgs left its 12 bytes on the stack: the crash at the start of a game with its own font)
.set:   lda FontHdl+2
        pha
        lda FontHdl
        pha
        tool $9404              ; SetFont
.out:   rts
.no:    stz FontHdl
        stz FontHdl+2
        rts

FontLen:    .dw 0
FontPtr:    .dd 0
FontHdl:    .dd 0

; The text area's cursor sprite (HUD Editor > Text Area), as the Windows Ultima 6 engine: after the prompt and what is typed;
; its frames play (it is an animated sprite), one frame blinks every half second. None ($FFFF): nothing, as before.
CaretShow:
        lda CaretSpr
        cmp #$FFFF
        beq .out
        lda LogOn               ; (a line being logged: nothing on the screen)
        bne .out
        lda CaretOn
        beq .new
        jsr CaretHide
.new:   lda CaretW              ; its size, once
        bne .sz
        jsr CaretSize
.sz:    lda PenX
        inc a
        and #$FFFE
        sta CaretX
        lda PenY
        sec
        sbc #8
        sta CaretY
        lda #1
        sta CaretOn
        stz CaretGone
        jmp CaretDraw
.out:   rts

; The cursor at the text area's bottom right: words waiting for a key (a Show Text's screenful - talk.s; the user, 2026-12-09).
CaretCorner:
        lda CaretSpr
        cmp #$FFFF
        beq .out
        lda CaretOn
        beq .new
        jsr CaretHide
.new:   lda CaretW
        bne .sz
        jsr CaretSize
.sz:    lda TextX
        clc
        adc TextW
        sec
        sbc CaretW
        sbc #2
        and #$FFFE
        sta CaretX
        lda TextY
        clc
        adc TextH
        sec
        sbc CaretH
        sbc #1
        sta CaretY
        lda #1
        sta CaretOn
        stz CaretGone
        jmp CaretDraw
.out:   rts

; The cursor off (the HUD's picture or the box's colour back where it was).
CaretHide:
        lda CaretOn
        beq .out
        stz CaretOn
        jmp CaretErase
.out:   rts

CaretErase:
        lda T4
        pha
        lda T5
        pha
        lda CaretX
        sta RX
        lda CaretY
        sta RY
        lda CaretW
        sta RW
        lda CaretH
        sta RH
        jsr ClearText
        pla
        sta T5
        pla
        sta T4
        rts

CaretDraw:
        lda SprId
        pha
        lda CellX
        pha
        lda CellY
        pha
        lda CaretSpr
        sta SprId
        jsr SprAnimSwap         ; its frame now
        lda CaretX
        sta CellX
        lda CaretY
        sta CellY
        jsr DrawPic
        pla
        sta CellY
        pla
        sta CellX
        pla
        sta SprId
        rts

CaretSize:
        lda T4
        pha
        lda T5
        pha
        lda SprId
        pha
        lda CaretSpr
        sta SprId
        jsr SpriteSize
        lda T4
        inc a
        and #$FFFE
        sta CaretW
        lda T5
        sta CaretH
        pla
        sta SprId
        pla
        sta T5
        pla
        sta T4
        rts

; Each AnimRun: an animated cursor drawn again when its frame changed; one of a single frame on and off every 30 ticks.
CaretTick:
        lda CaretOn
        beq .out
        lda Mode                ; (not over a question's cursor or a screen of its own)
        cmp #19                 ; words waiting for a key (a Show Text's or a book's screenful - talk.s): it plays on
        beq .go                 ; (b845: it stood still until a key, the user - issues.odt 2026-12-14)
        cmp #10                 ; ("<more>", read.s)
        beq .go
        cmp #7
        bcs .out
.go:
        lda CaretSpr
        asl a
        asl a
        tay
        iny
        iny
        lda [SprTab],y
        and #$FF00
        beq .blink
        lda SaChanged           ; the animations moved on: its frame again
        beq .out
        jsr CaretErase
        jmp CaretDraw
.blink: lda SaTick
        sec
        sbc CaretTk
        cmp #30
        bcc .out
        lda SaTick
        sta CaretTk
        lda CaretGone
        eor #1
        sta CaretGone
        beq .on
        jmp CaretErase
.on:    jmp CaretDraw
.out:   rts

CaretSpr:   .dw $FFFF
CaretOn:    .dw 0
CaretGone:  .dw 0
CaretX:     .dw 0
CaretY:     .dw 0
CaretW:     .dw 0
CaretH:     .dw 0
CaretTk:    .dw 0
