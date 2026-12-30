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
        jmp xtgiveto            ; +45 EXT 48 GIVETO
        jmp xtresetstat         ; +48 EXT 36 RESETSTAT
        jmp t_haggle            ; +51 op 31 HAGGLE
        jmp hagglekey           ; +54 a key while the offer is typed (MODE 14)
        jmp t_xchg              ; +57 op 47 XCHG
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
        cmp CURBITS             ; (this map: its bits - m65maps.s)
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
        lda DOORN               ; its sound, its motion, its double door (overlay 49 - door.s DoorMoved)
        beq .dmz
        ldx #3
.dmq:   lda Q32,x
        sta DROPREC,x
        dex
        bpl .dmq
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #49
        jsr ovcall
.dmz:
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
        lbeq .n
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
        ldz #14                 ; whose: the Avatar's (Give To: GOWN's)
        lda GOWN
        sta [Q32],z
        inz
        lda GOWN+1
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
.done:  jsr gridnow              ; (the grid drawn again - b1054)
        lda #$ff
        sta GOWN
        sta GOWN+1
        lda #11
        jsr tpcadd
        jmp runtalk
GOWN:   .word $ffff

; EXT 48 GIVETO who name sprite icon flags other (16 bytes): Give Item to someone other than the Avatar - carried by them
; (their owner code), as GIVE does for the Avatar: on as GIVE with its "op" the who's last byte
xtgiveto:
        jsr readwho2
        lda JMAP
        and JMAP+1
        cmp #$ff
        beq .g
        lda JMAP
        lsr a
        lsr a
        ora #$80
        sta GOWN+1
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta GOWN
.g:     lda #5
        jsr tpcadd
        jsr talkat
        jmp t_give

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
.done:  jsr gridnow              ; the grid drawn again (b1054: the cannonballs stayed in it till something else drew it)
        lda #5
        jsr tpcadd
        jmp runtalk
; the Carried Items grid drawn again (overlay 8 +6)
gridnow:
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jmp ovcall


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
.set:   lda EXA                 ; "Ouch!" maybe (b1134 - overlay 62 hurtwp, Windows' Damage)
        sta $1150
        lda EXA+1
        sta $1151
        lda #0
        sta OVA
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #62
        jsr ovcall
        ldz #C_HP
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
        lda GWORD               ; (word 20: a member's combat mode - +56, b997)
        asl a
        clc
        adc #16
        sta T3
        taz                     ; (as it was: Reset Stat takes the change back)
        lda [WP],z
        sta STOLD
        inz
        lda [WP],z
        sta STOLD+1
        lda T3                  ; (apply: A the offset)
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
        sec                     ; logged: by how much
        lda EXA
        sbc STOLD
        sta STBY
        lda EXA+1
        sbc STOLD+1
        sta STBY+1
        jsr stlogadd
.skip:  lda #9
        jsr tpcadd
        jmp runtalk

; ---- Reset Stat (ext.s StLogAdd / XtResetStat): Change Stat's changes - owner code, word, by how much (6 bytes, 16 at most,
; the oldest dropped) - taken back, newest first ----
stlogadd:
        lda STBY
        ora STBY+1
        beq .o
        lda STLOGN
        cmp #16
        bcc .room
        ldx #0                  ; full: the oldest out
.sh:    lda STLOG+6,x
        sta STLOG,x
        inx
        cpx #15*6
        bcc .sh
        dec STLOGN
.room:  lda STLOGN
        asl a
        sta T5
        asl a
        clc
        adc T5
        tax
        jsr jcode
        sta STLOG,x
        tya
        sta STLOG+1,x
        lda GWORD
        sta STLOG+2,x
        lda #0
        sta STLOG+3,x
        lda STBY
        sta STLOG+4,x
        lda STBY+1
        sta STLOG+5,x
        inc STLOGN
.o:     rts
; A (low) Y (high) = JMAP / JIDX's owner code ($FFFF the Avatar)
jcode:  lda JMAP
        and JMAP+1
        cmp #$ff
        bne .c
        lda #$ff
        tay
        rts
.c:     lda JMAP
        lsr a
        lsr a
        ora #$80
        tay
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        rts
; EXT 36 RESETSTAT who word (7 bytes): every logged change of that stat ($FF: all) of the one taken back, newest first
xtresetstat:
        jsr readwho2
        ldz #6
        lda [TALKW],z
        sta STWORD
        jsr whorec
        bcs .done
        jsr jcode
        sta STCODE
        sty STCODE+1
        lda STLOGN
        sta STI
.l:     lda STI
        beq .done
        dec STI
        lda STI
        asl a
        sta T5
        asl a
        clc
        adc T5
        tax
        lda STLOG,x
        cmp STCODE
        bne .l
        lda STLOG+1,x
        cmp STCODE+1
        bne .l
        lda STWORD
        cmp #$ff
        beq .m
        cmp STLOG+2,x
        bne .l
.m:     lda STLOG+2,x           ; its stat back by what it moved (never below 0)
        asl a
        clc
        adc #16
        taz
        sec
        lda [WP],z
        sbc STLOG+4,x
        sta T5
        inz
        lda [WP],z
        sbc STLOG+5,x
        bpl .p
        lda #0
        sta T5
.p:     sta [WP],z
        dez
        lda T5
        sta [WP],z
.sh:    lda STLOG+6,x           ; off the log
        sta STLOG,x
        inx
        cpx #15*6
        bcc .sh
        dec STLOGN
        bra .l
.done:  lda #7
        jsr tpcadd
        jmp runtalk
STOLD:  .word 0
STBY:   .word 0
STWORD: .byte 0
STCODE: .word 0
STI:    .byte 0
STLOGN: .byte 0
STLOG:  .fill 16*6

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
        lda KWGAME              ; (Game Over: none)
        pha
        lda #0
        sta KWGAME
        pla
        bne .pk
        lda #10                 ; his own By Death events decide, as Windows (b1125)
        jsr charevqueue
        bcc .pk
        jmp drawview
.pk:    jsr newline
        lda #W_PRESSKEY
        jsr printsaid
        lda #0
        sta EVRUN
        sta QN
        lda #7
        sta MODE
        lda #<(OV+18)           ; lying in his Body look, the death music (overlay 7 - b1073)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #7
        jsr ovcall
        jmp drawview            ; (b1073: the Avatar's death pose, at once)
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
        jsr hudall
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
        lda #1                  ; (no death events: Windows' Game Over - b1125)
        sta KWGAME
        jmp killwp
.g1:    cmp #1
        bne .g6
        jmp quit
.g6:    cmp #6
        bcs .g67
        cmp #4                  ; 4 Return To Title, 5 the title menu in play (overlay 31)
        bcc .later
        lda #31
        jsr ovload
        jmp OV+12
.g67:   sbc #6                  ; 6 forbid (1), 7 allow (0)
        eor #1
        sta SAVEOFF
.later: cmp #2                  ; 2 save, 3 load (overlay 34)
        bcc .lt
        cmp #4
        bcs .lt
        pha
        lda #34
        jsr ovload
        pla
        cmp #3
        beq .ld
        jmp OV+6
.ld:    jmp OV+9
.lt:    lda #2
        jsr tpcadd
        jmp runtalk

; ---- HAGGLE var asking lowest tries accepted gaveup declined, then 5 C strings (haggle.s - Serpent Isle's ShopHaggle.Offer):
; an offer at or above his asking price - he takes his asking price; below his lowest - refused; else he meets the player
; half way (rounded up), never below his lowest, and once that is within one of the offer he takes the offer. Each refusal or
; counter is a try; when they are used up he names his last price (yes / no in the talk). The strings: 0 the question, 1 too
; low, 2 a counter, 3 accepted, 4 gives up ({0} the price).
t_haggle:
        lda TPC                 ; (the op's place: its strings found again from it)
        sta HGPC
        lda TPC+1
        sta HGPC+1
        ldz #1
        jsr tword
        sta HGVAR
        stx HGVAR+1
        ldz #3
        jsr tword
        sta HGASK
        stx HGASK+1
        ldz #5
        jsr tword
        sta HGLOW
        stx HGLOW+1
        ldz #7
        lda [TALKW],z
        sta HGTRIES
        ldz #8
        jsr tword
        sta HGACC
        stx HGACC+1
        ldz #10
        jsr tword
        sta HGGIVE
        stx HGGIVE+1
        ldz #12
        jsr tword
        sta HGDECL
        stx HGDECL+1
        lda #0
        sta HGUSED
hgask2: lda #0                  ; the question, the offer typed
        jsr hgsay
        lda #0
        sta HGIN
        sta HGIN+1
        sta HGLEN
        lda #14
        sta MODE
        rts
; haggling string A said, {0} = HGPRICE
hgsay:  sta T5
        lda HGPC                ; TALKW at the op again
        sta TPC
        lda HGPC+1
        sta TPC+1
        jsr talkat
        ldz #14                 ; to the string
.s:     lda T5
        beq .got
.c:     lda [TALKW],z
        inz
        cmp #0
        bne .c
        dec T5
        bra .s
.got:   tza
        clc
        adc TALKW
        sta TP32
        lda TALKW+1
        adc #0
        sta TP32+1
        lda TALKW+2
        adc #0
        sta TP32+2
        lda TALKW+3
        adc #0
        sta TP32+3
        lda HGPRICE             ; the price in figures ({0})
        sta EXA
        lda HGPRICE+1
        sta EXA+1
        ldx #0
        jsr decimal
        lda #<NUMBUF
        sta FMTNAME
        lda #>NUMBUF
        sta FMTNAME+1
        lda #0
        sta FMTNAME+2
        sta FMTNAME+3
        jsr fillfmtp
        lda #<FMTBUF
        sta TP32
        lda #>FMTBUF
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jsr saytext
        jmp newline
; a key while the offer is typed: figures, Delete, Return; Escape declines
hagglekey:
        cmp #27
        beq .decl
        cmp #3
        bne .k1
.decl:  lda HGDECL
        ldx HGDECL+1
        jmp .go
.k1:    cmp #13
        bne .k2
        jmp .offer
.k2:    cmp #20
        beq .del
        cmp #8
        beq .del
        cmp #'0'
        bcc .o
        cmp #'9'+1
        bcs .o
        ldx HGLEN
        cpx #5
        bcs .o
        pha
        sec                     ; x 10 + the figure
        sbc #'0'
        sta T5
        lda HGIN
        sta T3
        lda HGIN+1
        sta T4
        asl HGIN
        rol HGIN+1
        asl HGIN
        rol HGIN+1
        clc
        lda HGIN
        adc T3
        sta HGIN
        lda HGIN+1
        adc T4
        sta HGIN+1
        asl HGIN
        rol HGIN+1
        clc
        lda HGIN
        adc T5
        sta HGIN
        bcc .f
        inc HGIN+1
.f:     inc HGLEN
        pla
        jmp drawch
.o:     rts
.del:   lda HGLEN               ; (start the number again)
        beq .o
        lda #0
        sta HGIN
        sta HGIN+1
        sta HGLEN
        rts
.go:    sta TPC
        stx TPC+1
        lda #3
        sta MODE
        jsr newline
        jmp runtalk
.offer: jsr newline
        lda #3
        sta MODE
        lda HGIN+1              ; at or above his asking price: his asking price
        cmp HGASK+1
        bne .a1
        lda HGIN
        cmp HGASK
.a1:    bcc .under
        lda HGASK
        ldx HGASK+1
        jmp .accept
.under: lda HGUSED              ; the last try?
        clc
        adc #1
        cmp HGTRIES
        lda #0
        rol a
        sta HGLAST
        lda HGIN+1              ; below his lowest: refused
        cmp HGLOW+1
        bne .l1
        lda HGIN
        cmp HGLOW
.l1:    bcs .mid
        lda HGASK
        sta HGPRICE
        lda HGASK+1
        sta HGPRICE+1
        lda HGLAST
        lbne .giveup
        lda #1                  ; too low
        jsr hgsay
        inc HGUSED
        jmp hgask2
.mid:   clc                     ; half way, rounded up, not below his lowest
        lda HGASK
        adc HGIN
        sta T3
        lda HGASK+1
        adc HGIN+1
        sta T4
        inc T3
        bne .m1
        inc T4
.m1:    lsr T4
        ror T3
        lda T4
        cmp HGLOW+1
        bne .m2
        lda T3
        cmp HGLOW
.m2:    bcs .c
        lda HGLOW
        sta T3
        lda HGLOW+1
        sta T4
.c:     lda T3
        sta HGPRICE
        lda T4
        sta HGPRICE+1
        clc                     ; the offer + 1 below the price: a counter
        lda HGIN
        adc #1
        sta T5
        lda HGIN+1
        adc #0
        cmp HGPRICE+1
        bne .c2
        lda T5
        cmp HGPRICE
.c2:    bcc .counter
        lda HGIN                ; within one: the offer
        ldx HGIN+1
.accept: sta HGPRICE
        stx HGPRICE+1
        jsr hgset
        lda #3
        jsr hgsay
        lda HGACC
        sta TPC
        lda HGACC+1
        sta TPC+1
        jmp runtalk
.counter:
        lda HGLAST
        bne .giveup
        lda #2
        jsr hgsay
        lda HGPRICE
        sta HGASK
        lda HGPRICE+1
        sta HGASK+1
        inc HGUSED
        jmp hgask2
.giveup: jsr hgset              ; his last price: yes or no
        lda #4
        jsr hgsay
        lda HGGIVE
        sta TPC
        lda HGGIVE+1
        sta TPC+1
        jmp runtalk
; var = HGPRICE
hgset:  lda HGVAR
        sta T3
        lda HGVAR+1
        sta T4
        lda HGPRICE
        sta EXA
        lda HGPRICE+1
        sta EXA+1
        jmp setvarnum
HGPC:   .word 0
HGVAR:  .word 0
HGASK:  .word 0
HGLOW:  .word 0
HGTRIES: .byte 0
HGUSED: .byte 0
HGLAST: .byte 0
HGACC:  .word 0
HGGIVE: .word 0
HGDECL: .word 0
HGIN:   .word 0
HGLEN:  .byte 0
HGPRICE: .word 0

; XCHG from to amount rate (7 bytes; money.s OpXchg): Exchange Currency - as many as asked for of purse "from" (or all there
; is; $FFFF all) given, rate (8.8) times that into purse "to"
t_xchg: ldz #1
        lda [TALKW],z
        asl a
        sta MOFROM
        ldz #2
        lda [TALKW],z
        asl a
        sta MOTO
        ldz #3
        jsr tword
        sta MON
        stx MON+1
        ldz #5
        jsr tword
        sta MORATE
        stx MORATE+1
        lda PAYPURSE
        pha
        lda MOFROM              ; give: as many as asked for, or all there is
        sta PAYPURSE
        jsr purseget
        lda MON+1
        cmp EXA+1
        bne .g1
        lda MON
        cmp EXA
.g1:    bcc .g
        lda EXA
        sta MON
        lda EXA+1
        sta MON+1
.g:     lda MON
        ora MON+1
        lbeq .done
        sec
        lda EXA
        sbc MON
        sta EXA
        lda EXA+1
        sbc MON+1
        sta EXA+1
        jsr purseset
        lda #0                  ; get: given x rate (8.8) - MON x MORATE >> 8
        sta PR0
        sta PR1
        sta PR2
        sta PR3
        ldx #16                 ; (shift and add: the multiplier's bits, low first; the 32-bit product rotated down)
.ml:    lsr MORATE+1
        ror MORATE
        bcc .ns
        clc
        lda PR2
        adc MON
        sta PR2
        lda PR3
        adc MON+1
        sta PR3
.ns:    ror PR3
        ror PR2
        ror PR1
        ror PR0
        dex
        bne .ml
        lda PR3                 ; >> 8: PR3 PR2 PR1 - more than 16 bits: the most
        bne .big
        lda PR1
        sta MON
        lda PR2
        sta MON+1
        bra .add
.big:   lda #$ff
        sta MON
        sta MON+1
.add:   lda MOTO
        sta PAYPURSE
        jsr purseget
        clc
        lda EXA
        adc MON
        sta EXA
        lda EXA+1
        adc MON+1
        sta EXA+1
        bcc .s
        lda #$ff
        sta EXA
        sta EXA+1
.s:     jsr purseset
.done:  pla
        sta PAYPURSE
        lda #7
        jsr tpcadd
        jmp runtalk
MOFROM: .byte 0
MOTO:   .byte 0
MON:    .word 0
MORATE: .word 0
PR0:    .byte 0
PR1:    .byte 0
PR2:    .byte 0
PR3:    .byte 0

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
        jsr varptr
        ldz #0
        lda [VP32],z
        sta GV16
        inz
        lda [VP32],z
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
KWGAME: .byte 0
