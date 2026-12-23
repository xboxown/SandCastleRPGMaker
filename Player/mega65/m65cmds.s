; Sandcastle RPG Maker - MEGA65 Ultima 6 player: more event and talk commands (the IIgs's cmds.s). b917: TIME, DOOR, GIVE, TAKE.

; TIME u8 0 set / 1 advance minutes / 2 advance hours, u16 hour or how many, u16 minute
t_time: ldz #1
        lda [TALKW],z
        sta GOP
        ldz #2
        jsr tword
        sta GVAL
        stx GVAL+1
        ldz #4
        jsr tword
        sta GWORD
        lda GOP
        bne .adv
        lda GVAL
        cmp #24
        bcc .h
        lda #0
.h:     sta HOUR
        lda GWORD
        sta MINUTE
        jmp .done
.adv:   cmp #2
        beq .hours
.min:   lda GVAL                ; minutes
        ora GVAL+1
        beq .done
        jsr decgval
        jsr addminute
        jmp .min
.hours: lda GVAL
        ora GVAL+1
        beq .done
        jsr decgval
        ldx #60
.hm:    stx GWORD
        jsr addminute
        ldx GWORD
        dex
        bne .hm
        jmp .hours
.done:  lda #6
        jsr tpcadd
        jmp runtalk
decgval:
        lda GVAL
        bne .d
        dec GVAL+1
.d:     dec GVAL
        rts
; a game minute on (cmds.s AddMinute): the hour, the day
addminute:
        inc MINUTE
        lda MINUTE
        cmp #60
        bcc .x
        lda #0
        sta MINUTE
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

; DOOR u16 x, u16 y, u8 value (0 locked, 1 unlocked, 2 closed, 3 open): the door there on this map (flags: 4 a door, 8 locked,
; 16 open - its solid bit 1 the other way; its other look at +10)
t_door: ldz #1
        jsr tword
        sta DGX
        ldz #3
        jsr tword
        sta DGY
        ldz #5
        lda [TALKW],z
        sta GOP
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        bne .one
        jmp .done
.one:   ldz #6                  ; on this map, not carried / gone / inside, a door
        lda [Q32],z
        and #$64
        cmp #4
        bne .n
        inz
        lda [Q32],z
        and #$f1
        bne .n
        ldz #0
        lda [Q32],z
        cmp DGX
        bne .n
        ldz #2
        lda [Q32],z
        cmp DGY
        beq .door
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda CNT
        bne .d1
        dec CNT+1
.d1:    dec CNT
        jmp .l
.door:  ldz #6
        lda GOP
        bne .g1
        lda [Q32],z             ; locked: shut first
        and #16
        beq .lk
        jsr toggledoor
.lk:    ldz #6
        lda [Q32],z
        ora #8
        sta [Q32],z
        jmp .drawn
.g1:    cmp #1
        bne .g2
        lda [Q32],z             ; unlocked
        and #$f7
        sta [Q32],z
        jmp .drawn
.g2:    cmp #2
        bne .g3
        lda [Q32],z             ; closed
        and #16
        beq .drawn
        jsr toggledoor
        jmp .drawn
.g3:    lda [Q32],z             ; open (and unlocked)
        and #$f7
        sta [Q32],z
        and #16
        bne .drawn
        jsr toggledoor
.drawn: jsr drawview
.done:  lda #6
        jsr tpcadd
        jmp runtalk
; the door at Q32 open <-> shut: its looks swap, its cell stops walkers only shut
toggledoor:
        ldz #6
        lda [Q32],z
        eor #16+1
        sta [Q32],z
        ldz #4
        lda [Q32],z
        sta T3
        ldz #5
        lda [Q32],z
        sta T4
        ldz #10
        lda [Q32],z
        ldz #4
        sta [Q32],z
        ldz #11
        lda [Q32],z
        ldz #5
        sta [Q32],z
        ldz #10
        lda T3
        sta [Q32],z
        ldz #11
        lda T4
        sta [Q32],z
        rts

; GIVE u16 name, u16 sprite, u16 icon, u16 flags, u16 other: a spare object (gone, no name) becomes the thing, carried
t_give: ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        lbeq .done
        ldz #6                  ; gone, its name $FFFF: a spare
        lda [Q32],z
        and #32
        beq .n
        ldz #8
        lda [Q32],z
        cmp #$ff
        bne .n
        inz
        lda [Q32],z
        cmp #$ff
        bne .n
        lda #$ff                ; carried: x, y $FFFF
        ldz #0
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        sta [Q32],z
        ldz #3                  ; sprite (+4) <- the op's +3
        jsr tword
        ldz #4
        sta [Q32],z
        inz
        txa
        sta [Q32],z
        ldz #7                  ; flags (+6) <- +7, carried (64)
        jsr tword
        ora #64
        ldz #6
        sta [Q32],z
        inz
        txa
        sta [Q32],z
        ldz #1                  ; name (+8) <- +1
        jsr tword
        ldz #8
        sta [Q32],z
        inz
        txa
        sta [Q32],z
        ldz #9                  ; other (+10) <- +9
        jsr tword
        ldz #10
        sta [Q32],z
        inz
        txa
        sta [Q32],z
        ldz #5                  ; icon (+12) <- +5
        jsr tword
        ldz #12
        sta [Q32],z
        inz
        txa
        sta [Q32],z
        ldz #14                 ; whose: the Avatar's
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
        jmp .done
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda CNT
        bne .d1
        dec CNT+1
.d1:    dec CNT
        jmp .l
.done:  lda #11
        jsr tpcadd
        jmp runtalk

; TAKE u16 name, u16 how many: that many of the Avatar's things of that name are gone
t_take: ldz #1
        jsr tword
        sta EVNAME
        stx EVNAME+1
        ldz #3
        jsr tword
        sta GVAL
        stx GVAL+1
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda GVAL
        ora GVAL+1
        beq .done
        lda CNT
        ora CNT+1
        beq .done
        ldz #8
        lda [Q32],z
        cmp EVNAME
        bne .n
        inz
        lda [Q32],z
        cmp EVNAME+1
        bne .n
        ldz #6                  ; carried, not gone (and not inside)
        lda [Q32],z
        and #$60
        cmp #$40
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        dez
        lda [Q32],z
        ora #32
        sta [Q32],z
        jsr decgval
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda CNT
        bne .d1
        dec CNT+1
.d1:    dec CNT
        jmp .l
.done:  lda #5
        jsr tpcadd
        jmp runtalk

GOP:    .byte 0
GVAL:   .word 0
GWORD:  .byte 0
DGX:     .byte 0
DGY:     .byte 0
DAY:    .word 0
