; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 0 - the commands (b920; was m65cmds.s, m65who.s, m65cmds2.s). Run at $A000
; (ovload); its variables are the core's (they outlive the overlay). The entries: a jump each, in OV0_* order (m65ov.s).
        jmp t_time
        jmp t_door
        jmp t_give
        jmp t_take
        jmp t_hp
        jmp t_stat
        jmp t_kill
        jmp t_place
        jmp t_pic
        jmp t_erase
        jmp t_game
        jmp t_pay
        jmp t_sell
        jmp t_payv
        jmp xtpurse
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


; ReadWho: JMAP, JIDX from TALKW + 1 (u16 map, u16 place in its list; $FFFF $FFFF the Avatar)
readwho:
        ldz #1
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #3
        jsr tword
        sta JIDX
        stx JIDX+1
        rts

; WP = the record (carry clear), or carry set: none (another map's not loaded yet / no such character)
whorec: lda JMAP
        and JMAP+1
        cmp #$ff
        bne .c
        lda #<AVREC             ; the Avatar: where it stands, its record in bank 0
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        lda PX
        sta AVREC
        lda PY
        sta AVREC+2
        clc
        rts
.c:     lda JMAP                ; a map's character: map 0 for now (the maps' port: the others)
        ora JMAP+1
        bne .no
        lda JIDX+1
        cmp CHRN+1
        bcc .in
        bne .no
        lda JIDX
        cmp CHRN
        bcs .no
.in:    lda JIDX                ; CHRS + JIDX x 64
        sta T3
        lda JIDX+1
        sta T4
        ldx #6
.s:     asl T3
        rol T4
        dex
        bne .s
        clc
        lda CHRS
        adc T3
        sta WP
        lda CHRS+1
        adc T4
        sta WP+1
        lda CHRS+2
        adc #0
        sta WP+2
        lda CHRS+3
        sta WP+3
        clc
        rts
.no:    sec
        rts
; carry set: WP is the Avatar
wpisav: lda WP+2
        ora WP+3
        bne .n
        lda WP+1
        cmp #>AVREC
        bne .n
        lda WP
        cmp #<AVREC
        bne .n
        sec
        rts
.n:     clc
        rts

; HP who, u8 op (0 add 1 subtract 2 set), i16 amount, u8 can kill
t_hp:   jsr readwho
        ldz #5
        lda [TALKW],z
        sta GOP
        ldz #6
        jsr tword
        sta GV16
        stx GV16+1
        ldz #8
        lda [TALKW],z
        sta GKILL
        jsr whorec
        bcs .skip
        lda #C_HP
        jsr apply               ; EXA = the new value (signed)
        lda EXA+1
        bmi .low
        ora EXA
        bne .clamp
.low:   lda GKILL               ; 0 or below: dead only if it may kill, else 1
        bne .dead
        lda #1
        sta EXA
        lda #0
        sta EXA+1
.clamp: ldz #C_MAXHP+1          ; at most its maximum
        lda [WP],z
        cmp EXA+1
        bcc .max
        bne .set
        dez
        lda [WP],z
        cmp EXA
        bcs .set
.max:   ldz #C_MAXHP
        lda [WP],z
        sta EXA
        inz
        lda [WP],z
        sta EXA+1
.set:   ldz #C_HP
        lda EXA
        sta [WP],z
        inz
        lda EXA+1
        sta [WP],z
.skip:  lda #9
        jsr tpcadd
        jmp runtalk
.dead:  ldz #C_HP
        lda #0
        sta [WP],z
        inz
        sta [WP],z
        jsr killwp
        lda MODE                ; the Avatar dead: the code is over
        cmp #7
        bne .skip
        rts

; EXA = WP's word at A by GOP (0 add, 1 subtract, 2 set) and GV16
apply:  taz
        lda GOP
        cmp #2
        beq .set
        cmp #1
        beq .sub
        clc
        lda [WP],z
        adc GV16
        sta EXA
        inz
        lda [WP],z
        adc GV16+1
        sta EXA+1
        rts
.sub:   sec
        lda [WP],z
        sbc GV16
        sta EXA
        inz
        lda [WP],z
        sbc GV16+1
        sta EXA+1
        rts
.set:   lda GV16
        sta EXA
        lda GV16+1
        sta EXA+1
        rts

; STAT who, u8 the stat's word (0 hit points ... 10 experience), u8 op, i16 value (never below 0)
t_stat: jsr readwho
        ldz #5
        lda [TALKW],z
        sta GWORD
        ldz #6
        lda [TALKW],z
        sta GOP
        ldz #7
        jsr tword
        sta GV16
        stx GV16+1
        jsr whorec
        bcs .skip
        lda GWORD               ; (word 20: a combat mode - with the party)
        cmp #20
        beq .skip
        asl a
        clc
        adc #16
        sta T3
        jsr apply
        lda EXA+1
        bpl .ok
        lda #0
        sta EXA
        sta EXA+1
.ok:    ldz T3
        lda EXA
        sta [WP],z
        inz
        lda EXA+1
        sta [WP],z
.skip:  lda #9
        jsr tpcadd
        jmp runtalk

; KILL who
t_kill: jsr readwho
        jsr whorec
        bcs .skip
        jsr killwp
        lda MODE
        cmp #7
        bne .skip
        rts
.skip:  lda #5
        jsr tpcadd
        jmp runtalk

; WP dies: a character - dead (flags 4), off the map; the Avatar - "press a key", the game over (MODE 7)
killwp: jsr wpisav
        bcc .other
        lda #0
        sta AVREC+C_HP
        sta AVREC+C_HP+1
        lda #1
        sta AVDEAD
        jsr newline
        lda #W_PRESSKEY
        jsr printsaid
        lda #0
        sta EVRUN
        sta QN
        lda #7
        sta MODE
        rts
.other: ldz #C_FLAGS
        lda [WP],z
        ora #4
        sta [WP],z
        jmp drawview

; PLACE who, u8 1 place / 0 remove, u16 x, u16 y: a map's character put at x, y or taken off its map
t_place:
        jsr readwho
        ldz #5
        lda [TALKW],z
        sta GOP
        ldz #6
        jsr tword
        sta GVAL
        ldz #8
        jsr tword
        sta GVAL+1
        jsr whorec
        bcs .skip
        jsr wpisav
        bcs .skip
        lda GOP
        bne .put
        ldz #C_FLAGS            ; removed: gone
        lda [WP],z
        ora #4+8
        sta [WP],z
        jmp .drawn
.put:   ldz #C_FLAGS
        lda [WP],z
        and #$f3
        sta [WP],z
        ldz #0
        lda GVAL
        sta [WP],z
        inz
        lda #0
        sta [WP],z
        ldz #2
        lda GVAL+1
        sta [WP],z
        inz
        lda #0
        sta [WP],z
.drawn: jsr drawview
.skip:  lda #10
        jsr tpcadd
        jmp runtalk


; PIC u16 sprite, u16 x, u16 y: the picture as it is, its corner there, over the game till Erase Picture
t_pic:  ldz #1
        jsr tword
        sta SPR
        stx SPR+1
        ldz #3
        jsr tword
        sta X0
        stx X0+1
        ldz #5
        jsr tword
        sta Y0
        stx Y0+1
        jsr sprsetup
        lda #0                  ; the clip: the whole screen
        sta XBEG
        sta XBEG+1
        sta YBEG
        lda #<320
        sta XEND
        lda #>320
        sta XEND+1
        lda #200
        sta YEND
        jsr blit
        lda #7
        jsr tpcadd
        jmp runtalk

; ERASE: the game drawn again (the HUD, the view)
t_erase:
        jsr hudback
        jsr drawview
        lda #1
        jsr tpcadd
        jmp runtalk

; GAME u8 0 over / 1 quit / 2 save / 3 load / 4-5 the title / 6 forbid / 7 allow saving
t_game: ldz #1
        lda [TALKW],z
        bne .g1
        lda #<AVREC             ; game over: as the Avatar's death
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        jmp killwp
.g1:    cmp #1
        bne .g6
        jmp quit
.g6:    cmp #6
        bcc .later
        sbc #6                  ; 6 forbid (1), 7 allow (0)
        eor #1
        sta SAVEOFF
.later: lda #2                  ; (save, load, the title: with their ports)
        jsr tpcadd
        jmp runtalk

; quit the game: the MEGA65 reset (as the IIgs's Quit back to GS/OS)
quit:   jmp ($fffc)

; the gold of purse PAYPURSE (0 the Avatar's) in EXA / set from EXA
purseget:
        ldx PAYPURSE
        bne .p
        lda AVREC+GOLD
        sta EXA
        lda AVREC+GOLD+1
        sta EXA+1
        rts
.p:     lda PURSE,x
        sta EXA
        lda PURSE+1,x
        sta EXA+1
        rts
purseset:
        ldx PAYPURSE
        bne .p
        lda EXA
        sta AVREC+GOLD
        lda EXA+1
        sta AVREC+GOLD+1
        rts
.p:     lda EXA
        sta PURSE,x
        lda EXA+1
        sta PURSE+1,x
        rts

; PAY u16 price, u16 place if the gold is short (gold taken)
t_pay:  ldz #1
        jsr tword
        sta GV16
        stx GV16+1
        jsr purseget
        lda EXA+1               ; short: the place
        cmp GV16+1
        bcc .short
        bne .ok
        lda EXA
        cmp GV16
        bcs .ok
.short: ldz #3
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.ok:    sec
        lda EXA
        sbc GV16
        sta EXA
        lda EXA+1
        sbc GV16+1
        sta EXA+1
        jsr purseset
        lda #5
        jsr tpcadd
        jmp runtalk

; PAYV u16 the variable holding the price, u16 the place if short
t_payv: ldz #1
        jsr tword
        sta T3
        stx T4
        asl T3
        rol T4
        clc
        lda #<VARS
        adc T3
        sta STRT
        lda #>VARS
        adc T4
        sta STRT+1
        ldy #0
        lda (STRT),y
        sta GV16
        iny
        lda (STRT),y
        sta GV16+1
        jsr purseget
        lda EXA+1
        cmp GV16+1
        bcc .short
        bne .ok
        lda EXA
        cmp GV16
        bcs .ok
.short: ldz #3
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.ok:    sec
        lda EXA
        sbc GV16
        sta EXA
        lda EXA+1
        sbc GV16+1
        sta EXA+1
        jsr purseset
        lda #5
        jsr tpcadd
        jmp runtalk

; SELL u16 name, u16 price, u16 place if the Avatar has none: one taken, gold given
t_sell: ldz #1
        jsr tword
        sta EVNAME
        stx EVNAME+1
        jsr hasitem
        bcs .has
        ldz #5
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.has:   ldz #6                  ; the thing found (Q32): gone
        lda [Q32],z
        ora #32
        sta [Q32],z
        ldz #3
        jsr tword
        sta GV16
        stx GV16+1
        jsr purseget
        clc
        lda EXA
        adc GV16
        sta EXA
        lda EXA+1
        adc GV16+1
        sta EXA+1
        bcc .g
        lda #$ff
        sta EXA
        sta EXA+1
.g:     jsr purseset
        lda #7
        jsr tpcadd
        jmp runtalk

; EXT 51 PURSE n (3 bytes): a shop's currency - PAY, PAYV and SELL use purse n till the talk ends
xtpurse:
        ldz #2
        lda [TALKW],z
        and #7
        asl a
        sta PAYPURSE
        lda #3
        jsr tpcadd
        jmp runtalk

