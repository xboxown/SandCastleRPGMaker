; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 1 - Say Text with numbers and names (SAYF), Rise Level (RISE)
; (the IIgs's levels.s). b921. Its variables: the core's (m65who.s), or a moment's (here).
W_NEWLEVEL  = 40
W_GAINS     = 79
W_NOTREADY  = 80
W_STRENGTH  = 81
W_DEXTERITY = 82
W_INTEL     = 83
TA32 = $e4                      ; (overlay 4: a text slot's letters)
        jmp t_sayf
        jmp t_rise
        jmp expgained           ; +6 WP gained experience: a level taken at once (Rise by themselves), or only noticed -
                                ;    either way the "When someone earns a level" events (levels.s ExpGained)

; SAYF parts: 1 a text (C string), 2 a formula (its value), 3 u8 a name (1 the leveling event's who, 2 a rest's / gain's), 0 the end
t_sayf: lda #1
        jsr tpcadd
.l:     jsr talkat
        ldz #0
        lda [TALKW],z
        cmp #1
        beq .txt
        cmp #2
        beq .num
        cmp #3
        lbeq .name
        lda #1                  ; the end
        jsr tpcadd
        jsr newline
        jmp runtalk
.txt:   clc                     ; the text: TALKW + 1
        lda TALKW
        adc #1
        sta TP32
        lda TALKW+1
        adc #0
        sta TP32+1
        lda TALKW+2
        adc #0
        sta TP32+2
        lda TALKW+3
        sta TP32+3
        jsr saytext
        jsr talkat              ; past it (TPC on, a byte at a time: any length)
        lda #1
        jsr tpcadd
.sk:    jsr talkat
        ldz #0
        lda [TALKW],z
        pha
        lda #1
        jsr tpcadd
        pla
        bne .sk
        bra .l
.num:   ldz #1
        jsr evalexpr
        bcs .nok
        jmp endtalk
.nok:   stz SFZ
        lda PTAG                ; a text: its letters (overlay 4's slot)
        cmp #1
        bne .nnum
        lda SFZ                 ; (kept on the stack: overlay 1 is copied in again after overlay 4 - its own variables
        pha                     ; as they were on the disk)
        lda EXV
        ldx #18
        jsr txcall
        ldx #3
.tc:    lda TA32,x
        sta TP32,x
        dex
        bpl .tc
        jsr saytext
        pla
        jsr tpcadd
        jmp .l
.nnum:  lda EXV
        sta EXA
        lda EXV+1
        sta EXA+1
        jsr decimals
        lda #<NUMBUF
        ldx #>NUMBUF
        jsr saybuf
        lda SFZ
        jsr tpcadd
        lbra .l
.name:  ldz #1
        lda [TALKW],z
        ldx #0
        cmp #1
        beq .n1
        ldx #RGNAME-LVNAME
.n1:    lda LVNAME,x
        sta TP32
        lda LVNAME+1,x
        sta TP32+1
        lda LVNAME+2,x
        sta TP32+2
        lda LVNAME+3,x
        sta TP32+3
        ora TP32
        ora TP32+1
        ora TP32+2
        beq .nn                 ; (no one yet)
        jsr saytext
.nn:    lda #2
        jsr tpcadd
        jmp .l

; the C string at A (low), X (high) in bank 0, wrapped
saybuf: sta TP32
        stx TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jmp saytext

; RISE who, u8 flags (1 every member, 2 only if earned, 4 tell, 8 the hits a level back, 16 the "not ready" word), 4 formulas
; (strength, dexterity, intelligence, hits), the "not ready" text (C string)
t_rise: jsr readwho
        ldz #5
        lda [TALKW],z
        sta RFLAGS
        ldz #6
        jsr evalexpr
        bcc .bad
        jsr .take
        sta RSTR
        stx RSTR+1
        jsr evalexpr
        bcc .bad
        jsr .take
        sta RDEX
        stx RDEX+1
        jsr evalexpr
        bcc .bad
        jsr .take
        sta RINT
        stx RINT+1
        jsr evalexpr
        bcc .bad
        jsr .take
        sta RHITS
        stx RHITS+1
        stz RNOTZ               ; the "not ready" text: here
        bra .go
.bad:   jmp endtalk
.take:  lda EXV+1
        tax
        lda EXV
        rts
.go:    lda RFLAGS
        and #8
        beq .h
        lda LVLHITS
        sta RHITS
        lda LVLHITS+1
        sta RHITS+1
.h:     lda RFLAGS
        and #4
        sta RTELL
        lda #0
        sta RANY
        jsr whorec              ; (every member: the Avatar, then each living member - b1046)
        bcs .after
        lda #0
        sta RALL
        lda RFLAGS
        and #1
        beq .one
        jsr wpisav
        bcc .one
        inc RALL
        lda AVDEAD
        bne .mem
.one:   jsr tryrise
.mem:   lda RALL
        beq .after
        lda #0
        sta RK
.ml:    lda RK
        cmp PARTYN
        bcs .after
        sta T3                  ; WP = PARTYT + k x 64
        lda #0
        sta T4
        ldx #6
.mx:    asl T3
        rol T4
        dex
        bne .mx
        clc
        lda PARTYP
        adc T3
        sta WP
        lda PARTYP+1
        adc T4
        sta WP+1
        lda PARTYP+2
        adc #0
        sta WP+2
        lda PARTYP+3
        sta WP+3
        ldz #6                  ; living
        lda [WP],z
        and #4
        bne .mn
        jsr tryrise
.mn:    inc RK
        bra .ml
.after: lda RANY
        bne .done
        lda RFLAGS              ; no one ready
        and #16
        beq .own
        jsr avrecwp
        jsr wpname
        lda #W_NOTREADY
        ldx #0
        jsr tell
        bra .done
.own:   ldz RNOTZ
        lda [TALKW],z
        beq .done
        clc
        lda TALKW
        adc RNOTZ
        sta TP32
        lda TALKW+1
        adc #0
        sta TP32+1
        lda TALKW+2
        adc #0
        sta TP32+2
        lda TALKW+3
        sta TP32+3
        jsr saytext
        jsr newline
.done:  lda RNOTZ               ; past the text
        jsr tpcadd
.sk:    jsr talkat
        ldz #0
        lda [TALKW],z
        pha
        lda #1
        jsr tpcadd
        pla
        bne .sk
        jmp runtalk

RALL:   .byte 0
RK:     .byte 0
; WP = the Avatar's record
avrecwp:
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        rts

; WP up a level if it may (not past the highest; earned, if asked)
tryrise:
        ldz #C_LEVEL
        lda [WP],z
        cmp LVLCOUNT
        beq .ok
        bcs .no
.ok:    lda RFLAGS
        and #2
        beq .go
        jsr hasearned
        bcc .no
.go:    jsr riseone
        lda #1
        sta RANY
.no:    rts

; carry set: WP has earned a level (below the highest, more experience than its level's step)
hasearned:
        ldz #C_LEVEL
        lda [WP],z
        beq .no
        cmp LVLCOUNT
        beq .ok
        bcs .no
.ok:    sec
        sbc #1
        asl a
        tax
        ldz #C_EXP+1
        lda [WP],z
        cmp LVLNEEDS+1,x
        bcc .no
        bne .yes
        dez
        lda [WP],z
        cmp LVLNEEDS,x
        beq .no
        bcc .no
.yes:   sec
        rts
.no:    clc
        rts

; one level up for WP: RSTR, RDEX, RINT points (0 .. STATCAP), the most hits = level x hits a level (at most LVLMOST), RHITS
; back; told if RTELL
riseone:
        ldz #C_LEVEL
        lda [WP],z
        clc
        adc #1
        sta T3
        lda LVLCOUNT
        clc
        adc #1
        cmp T3
        bcs .l
        sta T3
.l:     lda T3
        sta [WP],z
        lda #0
        sta GAINN
        lda #0                  ; (RSTR)
        ldx #C_STR
        ldy #W_STRENGTH
        jsr raisestat
        lda #2                  ; (RDEX)
        ldx #C_DEX
        ldy #W_DEXTERITY
        jsr raisestat
        lda #4                  ; (RINT)
        ldx #C_INT
        ldy #W_INTEL
        jsr raisestat
        ldz #C_LEVEL            ; the most hits: level x hits a level (16-bit), at most LVLMOST
        lda [WP],z
        tax
        lda #0
        sta EXA
        sta EXA+1
.m:     cpx #0
        beq .md
        clc
        lda EXA
        adc LVLHITS
        sta EXA
        lda EXA+1
        adc LVLHITS+1
        sta EXA+1
        dex
        bra .m
.md:    lda EXA+1
        cmp LVLMOST+1
        bcc .mx
        bne .mm
        lda EXA
        cmp LVLMOST
        bcc .mx
.mm:    lda LVLMOST
        sta EXA
        lda LVLMOST+1
        sta EXA+1
.mx:    ldz #C_MAXHP
        lda EXA
        sta [WP],z
        inz
        lda EXA+1
        sta [WP],z
        lda RHITS+1             ; hits back (never below 0), at most the most
        bpl .hp
        lda #0
        sta RHITS
        sta RHITS+1
.hp:    ldz #C_HP
        clc
        lda [WP],z
        adc RHITS
        sta EXA
        inz
        lda [WP],z
        adc RHITS+1
        sta EXA+1
        ldz #C_MAXHP+1
        lda EXA+1
        cmp [WP],z
        bcc .hs
        bne .hm
        dez
        lda EXA
        cmp [WP],z
        bcc .hs
.hm:    ldz #C_MAXHP
        lda [WP],z
        sta EXA
        inz
        lda [WP],z
        sta EXA+1
.hs:    ldz #C_HP
        lda EXA
        sta [WP],z
        inz
        lda EXA+1
        sta [WP],z
        ldz #C_LEVEL
        lda [WP],z
        jsr setnoticedmax
        lda RTELL
        beq .o
        jsr wpname              ; "Avatar is now level 2!"
        ldz #C_LEVEL
        lda [WP],z
        sta EXA
        lda #0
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
        lda #W_NEWLEVEL
        ldx #0
        jsr tell
        lda GAINN               ; "Avatar gains 3 strength."
        beq .o
        jsr joingains
        jsr wpname
        lda #<GAINBUF
        sta FMTNAME
        lda #>GAINBUF
        sta FMTNAME+1
        lda #0
        sta FMTNAME+2
        sta FMTNAME+3
        lda #W_GAINS
        ldx #0
        jsr tell
.o:     rts

; WP's stat at X up by RSTR + A (0 strength, 2 dexterity, 4 intelligence: signed, 0 .. STATCAP); a gain "n word" (word Y)
; kept if it moved
raisestat:
        stx RSX
        sty RWORD
        tax
        lda RSTR,x
        sta RBY
        lda RSTR+1,x
        sta RBY+1
        ora RBY
        beq .o
        ldz RSX
        lda [WP],z
        sta RWAS
        clc
        adc RBY
        sta EXA
        inz
        lda [WP],z
        sta RWAS+1
        adc RBY+1
        bpl .p
        lda #0
        sta EXA
.p:     bne .cap                ; (above 255: the cap)
        lda EXA
        cmp STATCAP
        bcc .s
.cap:   lda STATCAP
        sta EXA
.s:     ldz RSX
        lda EXA
        sta [WP],z
        inz
        lda #0
        sta [WP],z
        sec
        lda EXA
        sbc RWAS
        beq .o
        bcs .pos
        eor #$ff                ; (a loss: its size)
        clc
        adc #1
.pos:   ldx GAINN
        sta GAINV,x
        lda RWORD
        sta GAINW,x
        inc GAINN
.o:     rts

; GAINBUF = the gains: "3 strength", "1 strength and 1 dexterity", "1 strength, 1 dexterity, 1 intelligence"
joingains:
        lda #0
        sta GLEN
        sta GI
.l:     ldx GI
        cpx GAINN
        bcs .end
        cpx #0
        beq .first
        lda GAINN               ; two: " and ", more: ", "
        cmp #2
        bne .comma
        lda #<ANDTXT
        ldx #>ANDTXT
        bra .sep
.comma: lda #<COMMATXT
        ldx #>COMMATXT
.sep:   jsr appendmine
.first: ldx GI
        lda GAINV,x
        sta EXA
        lda #0
        sta EXA+1
        ldx #0
        jsr decimal
        lda #' '
        sta NUMBUF,x
        lda #0
        sta NUMBUF+1,x
        lda #<NUMBUF
        ldx #>NUMBUF
        jsr appendmine
        ldx GI
        lda GAINW,x
        ldx #0
        ldy #0
        jsr strof
        jsr appendtp
        inc GI
        bra .l
.end:   rts
; GAINBUF += the C string at A, X (bank 0) / at TP32
appendmine:
        sta TP32
        stx TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
appendtp:
        ldx GLEN
        ldz #0
.l:     lda [TP32],z
        beq .d
        cpx #70
        bcs .d
        sta GAINBUF,x
        inx
        inz
        bra .l
.d:     lda #0
        sta GAINBUF,x
        stx GLEN
        rts

; ---- experience gained (levels.s ExpGained, QueueLevel, LevelVarsNow) ----
expgained:
        lda LVLON
        bne .on
        rts
.on:    lda RISEBY
        beq .earned
.rise:  jsr hasearned
        bcc .done
        lda #0
        sta RSTR
        sta RSTR+1
        sta RDEX
        sta RDEX+1
        sta RINT
        sta RINT+1
        lda LVLHITS
        sta RHITS
        lda LVLHITS+1
        sta RHITS+1
        lda #1
        sta RTELL
        jsr riseone
        ldz #C_LEVEL
        lda [WP],z
        sta LEARN
        lda #1
        sta LROSE
        jsr queuelevel
        bra .rise
.earned: jsr hasearned
        bcc .done
        jsr getnoticed
        sta T5
        ldz #C_LEVEL
        lda [WP],z
        clc
        adc #1
        cmp T5
        beq .done
        bcc .done
        sta LEARN
        jsr setnoticedmax
        lda #0
        sta LROSE
        jsr queuelevel
.done:  rts

; A = the level noticed for WP (0: none)
getnoticed:
        ldx #0
        ldy #0
.l:     cpx NOTN
        bcs .no
        lda NOTP,y
        cmp WP
        bne .n
        lda NOTP+1,y
        cmp WP+1
        bne .n
        lda NOTP+2,y
        cmp WP+2
        bne .n
        lda NOTLV,x
        rts
.n:     inx
        iny
        iny
        iny
        bra .l
.no:    lda #0
        rts

; the "When someone earns a level" events (the levels part: rise-by, cap, 5 variables, the Avatar's id, then the events -
; trigger, code - then the characters' ids by name): each queued, its variables set now (who's id, level now, earned, rose)
; and its {name}
queuelevel:
        lda #M_LEVELS
        jsr part
        ldz #16
        lda [P32],z
        sta LQN
        lbeq .o
        jsr wpname              ; {SAYF name 1}
        ldx #3
.nm:    lda WHONAME,x
        sta LVNAME,x
        dex
        bpl .nm
        jsr whoid
        sta T5
        stx T6
        ldx #0                  ; LevelWhoId
        jsr setlv
        ldz #C_LEVEL            ; LevelNow
        lda [WP],z
        sta T5
        lda #0
        sta T6
        ldx #2
        jsr setlv
        lda LEARN               ; LevelEarned
        sta T5
        lda #0
        sta T6
        ldx #4
        jsr setlv
        lda LROSE               ; LevelRose
        sta T5
        lda #0
        sta T6
        ldx #6
        jsr setlv
        lda #M_LEVELS
        jsr part
        ldz #18
.e:     lda LQN
        beq .o
        lda [P32],z
        cmp #21
        bne .n
        inz
        inz
        lda [P32],z
        tax
        inz
        lda [P32],z
        tay
        dez
        dez
        dez
        phz
        lda #21
        jsr queueown
        lda #M_LEVELS
        jsr part
        plz
.n:     inz
        inz
        inz
        inz
        dec LQN
        bra .e
.o:     rts
; the levels part's variable X/2 (offset 4 + X) = T5 T6, if the game has it ($FFFF: none)
setlv:  lda T5
        sta EXA
        lda T6
        sta EXA+1
        txa
        clc
        adc #4
        taz
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        and T3
        cmp #$ff
        beq .no
        jsr setvarnum
        lda #M_LEVELS
        jmp part
.no:    rts
; A (low) X (high) = WP's character id: the Avatar's (levels part +14), or by its name in the ids table after the events
whoid:  lda #M_LEVELS
        jsr part
        jsr wpisav
        bcc .c
        ldz #14
        lda [P32],z
        pha
        inz
        lda [P32],z
        tax
        pla
        rts
.c:     ldz #16                 ; past the events: 18 + 4 x count
        lda [P32],z
        asl a
        asl a
        clc
        adc #18
        sta T3
        lda #0
        adc #0
        sta T4
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .c2
        inc P32+2
.c2:    ldz #C_NAME
        lda [WP],z
        sta T3
        inz
        lda [WP],z
        sta T4
        ldz #0
        lda [P32],z
        sta LQN
        ldz #2
.l:     lda LQN
        beq .none
        lda [P32],z
        cmp T3
        bne .n
        inz
        lda [P32],z
        dez
        cmp T4
        bne .n
        inz
        inz
        lda [P32],z
        pha
        inz
        lda [P32],z
        tax
        pla
        rts
.n:     inz
        inz
        inz
        inz
        dec LQN
        bra .l
.none:  lda #0
        tax
        rts
LEARN:  .byte 0
LROSE:  .byte 0
LQN:    .byte 0

; the level noticed for WP = the larger of it and A
setnoticedmax:
        sta T5
        ldx #0
        ldy #0
.l:     cpx NOTN
        bcs .new
        lda NOTP,y
        cmp WP
        bne .n
        lda NOTP+1,y
        cmp WP+1
        bne .n
        lda NOTP+2,y
        cmp WP+2
        beq .set
.n:     inx
        iny
        iny
        iny
        bra .l
.new:   cpx #32
        bcs .o
        lda WP
        sta NOTP,y
        lda WP+1
        sta NOTP+1,y
        lda WP+2
        sta NOTP+2,y
        lda #0
        sta NOTLV,x
        inc NOTN
.set:   lda T5
        cmp NOTLV,x
        bcc .o
        sta NOTLV,x
.o:     rts

ANDTXT: .text " and "
        .byte 0
COMMATXT: .text ", "
        .byte 0
SFZ:    .byte 0
RFLAGS: .byte 0
RTELL:  .byte 0
RANY:   .byte 0
RNOTZ:  .byte 0
RSTR:   .word 0
RDEX:   .word 0
RINT:   .word 0
RHITS:  .word 0
RSX:    .byte 0
RWORD:  .byte 0
RBY:    .word 0
RWAS:   .word 0
GAINN:  .byte 0
GI:     .byte 0
GLEN:   .byte 0
GAINV:  .fill 4
GAINW:  .fill 4
GAINBUF: .fill 72
