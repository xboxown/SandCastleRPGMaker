; Sandcastle RPG Maker - Apple IIgs player: Self_X and Self_Y (b855) - the square, now, of the thing whose own event runs
; (ownev.s SelfRec; even one just broken: where it was). Carried or inside something, or no thing's event: the Avatar's square.
; A map event's square and a character's are settled as the game is built (ScriptExpression.cs IIgsSelfSquare / IIgsSelfWho).
; A = it.
SelfSqX:
        lda #0
        bra SelfSq
SelfSqY:
        lda #2
SelfSq:
        sta SqAt
        lda SelfRec+2
        beq .av
        sta WP+2
        lda SelfRec
        sta WP
        ldy #6
        lda [WP],y
        and #64+256             ; carried, or in something
        bne .av
        ldy SqAt
        lda [WP],y
        rts
.av:    lda SqAt
        bne .y
        lda PX
        rts
.y:     lda PY
        rts
SqAt:   .dw 0
