; Sandcastle RPG Maker - MEGA65 Ultima 6 player: more event and talk commands (the IIgs's cmds.s). b917: TIME, DOOR, GIVE, TAKE.

decgval:
        lda GVAL
        bne .d
        dec GVAL+1
.d:     dec GVAL
        rts
; a game minute on (cmds.s AddMinute): the hour, the day
addminute:
        inc MINUTE
        inc EGMIN               ; (weather eggs' minutes - overlay 45)
        lda MINUTE
        cmp #60
        bcc .x
        lda #0
        sta MINUTE
        inc PLANTHR             ; (the plants grow - overlay 41)
        inc HOUR
        lda HOUR
        cmp #24
        bcc .x
        lda #0
        sta HOUR
        inc DAY
        bne .x
        inc DAY+1
.x:     rts
