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
        inc EGMIN
        inc HUDMIN              ; (the HUD's date, compass, sun and moons - overlay 8)
        inc TPMIN               ; (the cold and the heat - overlay 51)               ; (weather eggs' minutes - overlay 45)
        lda MINUTE
        cmp #60
        bcc .x
        lda #0
        sta MINUTE
        inc PLANTHR             ; (the plants grow - overlay 41)
        lda WINDHRS             ; Set Wind's hours run down
        ora WINDHRS+1
        beq .wh
        lda WINDHRS
        bne .wd
        dec WINDHRS+1
.wd:    dec WINDHRS
        lda WINDHRS
        ora WINDHRS+1
        bne .wh
        lda #$ff
        sta WINDDIR
.wh:    inc HOUR
        lda HOUR
        cmp #24
        bcc .x
        lda #0
        sta HOUR
        inc DAY
        bne .x
        inc DAY+1
.x:     rts
