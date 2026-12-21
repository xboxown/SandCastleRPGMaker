; Sandcastle RPG Maker - Apple IIgs player: nothing dropped or moved through a wall, as the Windows Ultima 6 engine
; (U6GameWindow.U6Sight.cs SightLineClear - Nuvie MapWindow::can_drop_or_move_obj's lineTest; the user, issues.odt
; 2026-12-19: caltrops were dropped through a wall into a house). The squares between the Avatar (PX, PY) and the place
; (CurX, CurY) are stepped as Bresenham's line, the two ends not counted; any that stops sight (sight.s StopsSight: a wall,
; something that Occludes, a closed door, a mountain) refuses it.

; Carry set if something between PX, PY and CurX, CurY stops sight.
LineClear:
        lda PX
        sta LcX
        cmp CurX
        bne .go
        lda PY
        cmp CurY
        bne .go
        brl .ok
.far:   brl .ok
.go:    lda PY
        sta LcY
        lda #1
        sta LcSx
        lda CurX
        sec
        sbc PX
        bpl .px
        eor #$FFFF
        inc a
        ldx #$FFFF
        stx LcSx
.px:    sta LcDx
        cmp LcMax               ; (over the seam of a map that wraps around: the drop's own range check decided)
        bcs .far
        lda #1
        sta LcSy
        lda CurY
        sec
        sbc PY
        bpl .py
        eor #$FFFF
        inc a
        ldx #$FFFF
        stx LcSy
.py:    cmp LcMax
        bcs .far
        eor #$FFFF              ; dy = -|dy|
        inc a
        sta LcDy
        clc
        adc LcDx
        sta LcErr               ; err = dx + dy
.l:     lda LcErr
        asl a
        sta LcE2
        sec                     ; e2 >= dy: a step across
        sbc LcDy
        bvc .v1
        eor #$8000
.v1:    bmi .s1
        lda LcErr
        clc
        adc LcDy
        sta LcErr
        lda LcX
        clc
        adc LcSx
        sta LcX
.s1:    lda LcDx                ; e2 <= dx: a step down
        sec
        sbc LcE2
        bvc .v2
        eor #$8000
.v2:    bmi .s2
        lda LcErr
        clc
        adc LcDx
        sta LcErr
        lda LcY
        clc
        adc LcSy
        sta LcY
.s2:    lda LcX
        cmp CurX
        bne .chk
        lda LcY
        cmp CurY
        beq .ok
.chk:   ldx LcX
        ldy LcY
        lda LcSound             ; a sound's way (senses.s) or a look's
        beq .look
        jsr StopsSound
        bra .st
.look:  jsr StopsSight
.st:    bcs .no
        brl .l
.ok:    clc
        rts
.no:    sec
        rts

LcMax:    .dw 6                 ; the farthest asked for, + 1
LcSound:  .dw 0
LcX:      .dw 0
LcY:      .dw 0
LcDx:     .dw 0
LcDy:     .dw 0
LcSx:     .dw 0
LcSy:     .dw 0
LcErr:    .dw 0
LcE2:     .dw 0
