; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 23 - Rest (the IIgs's stats.s StartRest / RestKey / GuardKey / DoRest -
; U6GameWindow.U6Levels.cs Sleep, Nuvie's TimedRest): R - not in a fight ("Not while foes are near!"), nor with others about;
; "How many hours?" 0-9 (0 / Escape: none); with a party, who guards (0 no one, 1 the Avatar, 2... the members). Mealtime:
; each eats one food (Other $C4xx - their own, else anyone's in the party); the guard stands; the hours go by (the schedules
; then); those fed (not the guard) heal - once every 12 hours: half the hit points they lack and up to half again. b978.
; (Food's effects, the levelling's rest events, combat mode, solo mode, beds: with their ports.)
W_REST     = 41
W_NOTCOMBAT = 42
W_FOESNEAR = 43
W_HOURS    = 44
W_OTHERSNEAR = 72
W_WHOGUARDS = 73
W_MEALTIME = 75
W_HASFOOD  = 76
W_NOFOOD   = 77
W_STANDS   = 78
W_HEALED   = 61
P_MAP = 58
P_IDX = 60
        jmp startrest           ; +0 R
        jmp restkey             ; +3 the hours (MODE 8)
        jmp guardkey            ; +6 who guards (MODE 15)
        jmp eatuse              ; +9 Use on the food DROPREC (ailments.s EatIt): "{1} eats {0}.", its effects
        jmp xtbed               ; +12 EXT 8 BED: Sleep On Bed - the bed nearest the Avatar
        jmp usebed              ; +15 Use on DROPREC (a special): carry set if it was a bed (bed.s BedUse)

W_EATS = 70
eatuse: ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        jsr newline
        lda #0
        jsr slotwp
        jsr wpname
        ldz #8                  ; {0} the food
        lda [Q32],z
        pha
        inz
        lda [Q32],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.f:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .f
        lda #W_EATS
        ldx #0
        jsr tell
        ldz #10                 ; its effects' spell + 1 (0 none)
        lda [Q32],z
        sta FOODSP
        inz
        lda [Q32],z
        and #3
        sta FOODSP+1
        jsr qtytake             ; eaten (a stack: one of it - qty.s)
        bcs .kept
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
.kept:  lda FOODSP
        ora FOODSP+1
        beq .g
        lda FOODSP
        bne .d
        dec FOODSP+1
.d:     dec FOODSP
        lda #0
        jsr slotwp
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #17
        jsr ovcall
.g:     lda #<(OV+6)            ; the grid again (overlay 8)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jsr ovcall
        jmp promptline

startrest:
        lda SOLOCTL             ; "Not in solo mode!" (overlay 30)
        beq .rs
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
        rts
.rs:    lda COMBATON            ; "Not in combat mode!"
        beq .rs2
        lda #42
        ldx #0
        jsr printsaid
        jmp promptline
.rs2:   lda #W_REST
        ldx #0
        jsr printsaid
        jsr newline
        jsr foesnear
        bcc .others
        lda #W_FOESNEAR
        bra .say
.others: jsr othersnear
        bcc .ask
        lda #W_OTHERSNEAR
.say:   ldx #0
        jsr printsaid
        jmp promptline
.ask:   lda #W_HOURS
        ldx #0
        jsr printsaid
        lda #8
        sta MODE
        rts

; carry set: someone hostile (alive) within 8 of the Avatar
foesnear:
        jsr chrs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #2+4
        cmp #2
        bne .n
        jsr distq
        cmp #9
        bcc .yes
.n:     jsr chrs1
        bra .l
.no:    clc
        rts
.yes:   sec
        rts
; carry set: anyone living (not in the party) within 5 of the Avatar
othersnear:
        jsr chrs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #4+8
        bne .n
        jsr distq
        cmp #6
        bcc .yes
.n:     jsr chrs1
        bra .l
.no:    clc
        rts
.yes:   sec
        rts
distq:  ldz #0
        lda [Q32],z
        sec
        sbc PX
        jsr absa
        sta T6
        ldz #2
        lda [Q32],z
        sec
        sbc PY
        jsr absa
        cmp T6
        bcs .m
        lda T6
.m:     rts
absa:   bpl .p
        eor #$ff
        clc
        adc #1
.p:     rts
chrs0:  ldx #3
.p:     lda CHRS,x
        sta Q32,x
        dex
        bpl .p
        lda CHRN
        sta CNT
        lda CHRN+1
        sta CNT+1
        rts
chrs1:  clc
        lda Q32
        adc #64
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .d
        dec CNT+1
.d:     dec CNT
        rts

; ---- beds and bedrolls (bed.s): special kind 12 - +1 flags (1 asks the hours, 2 a bedroll, 4 till dawn), +2 its question
; ($FFFF "How many hours?"), +4 fewest, +5 most, +6 own hours, +7 its cancel line ($FFFF none) ----
SP_BED = 12
W_PUTDOWN  = 116
W_FOESREST = 117
W_ECHO     = 118
xtbed:  lda #1
        sta BDEVENT
        lda #$ff                ; the nearest bed on this map
        sta BDBEST
        lda #0
        sta BDGOT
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
        beq .found
        ldz #6
        lda [Q32],z
        and #96
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        jsr bedrec              ; a bed?
        bcc .n
        jsr distq               ; how far
        cmp BDBEST
        bcs .n
        sta BDBEST
        ldx #3
.k:     lda Q32,x
        sta DROPREC,x
        dex
        bpl .k
        inc BDGOT
.n:     jsr chrsn
        bra .l
.found: lda BDGOT
        beq .done
        lda #<AVREC             ; the Avatar walks up to it first (bed.s - acts.s AcBeside)
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        ldx #3
.kq:    lda DROPREC,x
        sta Q32,x
        dex
        bpl .kq
        ldz #0
        lda [Q32],z
        sta NX
        ldz #2
        lda [Q32],z
        sta NY
        lda #<(OV+3)            ; up to it first (overlay 19 - acts.s AcBeside)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #19
        jsr ovcall
        jsr beduse
.done:  lda #0
        sta BDEVENT
        lda #2
        jsr tpcadd
        jmp runtalk
; Use in play on the special DROPREC: carry set if it was a bed
usebed: lda #0
        sta BDEVENT
        ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        jsr bedrec
        bcs beduse
        rts
; the bed DROPREC (BDSP its record): carried - a bedroll to put down first; foes near - no; in play a bed that asks rests
; as R does (else just walked up to); Sleep On Bed or a bedroll - its own question / hours, rests with no guard
beduse: ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        jsr bedrec
        ldz #6
        lda [Q32],z
        and #64
        beq .laid
        lda #W_PUTDOWN
        ldx #0
        jsr printsaid
        jmp bdend
.laid:  jsr foesnear
        bcc .calm
        lda #W_FOESREST
        ldx #0
        jsr printsaid
        jmp bdend
.calm:  ldz #1                  ; flags
        lda [BDSP],z
        sta BDFL
        lda BDEVENT
        bne .old
        lda BDFL
        and #2
        bne .old
        lda BDFL
        and #1
        bne .rest
        jmp bdend
.rest:  jsr startrest
        sec
        rts
.old:   lda BDFL
        and #1
        beq .own
        ldz #2                  ; its question
        lda [BDSP],z
        sta T5
        inz
        lda [BDSP],z
        sta T6
        and T5
        cmp #$ff
        bne .q
        lda #W_HOURS
        ldx #0
        jsr printsaid
        bra .ask
.q:     lda T5
        ldx T6
        jsr bdsay
.ask:   jsr bdhours             ; A = 0-9
        cmp #0
        bne .h
        ldz #7                  ; no sleep: its cancel line
        lda [BDSP],z
        sta T5
        inz
        lda [BDSP],z
        sta T6
        and T5
        cmp #$ff
        beq .nl
        jsr newline
        lda T5
        ldx T6
        jsr bdsay
.nl:    jmp bdend
.h:     sta RESTH
        ldz #4                  ; at least its fewest, at most its most
        lda [BDSP],z
        cmp RESTH
        bcc .mx
        sta RESTH
.mx:    ldz #5
        lda [BDSP],z
        beq .go
        cmp RESTH
        bcs .go
        sta RESTH
        bra .go
.own:   lda BDFL                ; a bedroll that doesn't ask: its hours, or till dawn
        and #4
        beq .oh
        lda #30                 ; (6 - hour + 24) mod 24, 0: 24
        sec
        sbc HOUR
        cmp #24
        bcc .dw
        sbc #24
.dw:    cmp #0
        bne .set
        lda #24
        bra .set
.oh:    ldz #6
        lda [BDSP],z
        bne .set
        lda #8
.set:   sta RESTH
.go:    lda #$ff                ; no guard
        sta RGUARD
        jsr newline
        jsr dorest
        sec
        rts
bdend:  lda BDEVENT
        bne .e
        jsr promptline
.e:     sec
        rts
; name A / X written (W_ECHO {0})
bdsay:  ldy #1
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .c
        lda #W_ECHO
        ldx #0
        jmp format
; A = the hours typed: 0-9 (Escape: 0) - waited for here
bdhours:
.l:     jsr getkey
        beq .l
        cmp #27
        beq .esc
        cmp #3
        beq .esc
        cmp #'0'
        bcc .l
        cmp #'9'+1
        bcs .l
        pha
        jsr drawch
        pla
        sec
        sbc #'0'
        rts
.esc:   lda #0
        rts
; carry set: Q32 is a bed (Other $Dxxx: the specials part's record - kind 12); BDSP its record
bedrec: ldz #11
        lda [Q32],z
        and #$f0
        cmp #$d0
        lbne .no
        lda [Q32],z
        and #$0f
        sta BDN+1
        dez
        lda [Q32],z
        sta BDN
        lda #M_SPECIALS         ; count, offsets, size, the records
        jsr part
        ldz #1
        lda [P32],z
        cmp BDN+1
        lbcc .no
        bne .ok
        ldz #0
        lda [P32],z
        cmp BDN
        lbcc .no
        lbeq .no
.ok:    ldz #0
        lda [P32],z
        sta T5
        ldz #1
        lda [P32],z
        sta T6
        asl T5                  ; the blob: P32 + 4 + count x 2
        rol T6
        clc
        lda T5
        adc #4
        sta T5
        bcc .b
        inc T6
.b:     lda BDN                 ; its offset at 2 + n x 2
        asl a
        sta T3
        lda BDN+1
        rol a
        sta T4
        clc
        lda P32
        adc T3
        sta BDSP
        lda P32+1
        adc T4
        sta BDSP+1
        lda P32+2
        adc #0
        sta BDSP+2
        lda P32+3
        sta BDSP+3
        ldz #2
        lda [BDSP],z
        sta T3
        inz
        lda [BDSP],z
        sta T4
        clc
        lda P32
        adc T5
        sta BDSP
        lda P32+1
        adc T6
        sta BDSP+1
        lda P32+2
        adc #0
        sta BDSP+2
        clc
        lda BDSP
        adc T3
        sta BDSP
        lda BDSP+1
        adc T4
        sta BDSP+1
        bcc .c2
        inc BDSP+2
.c2:    ldz #0
        lda [BDSP],z
        cmp #SP_BED
        bne .no
        sec
        rts
.no:    clc
        rts
BDSP    = $bc                   ; (a bed's record)
BDEVENT: .byte 0
BDBEST: .byte 0
BDGOT:  .byte 0
BDFL:   .byte 0
BDN:    .word 0

; the hours: a figure 0-9 (Escape: none); with a party - who guards?
restkey:
        cmp #27
        beq .stop
        cmp #3
        beq .stop
        cmp #'0'
        bcc .out
        cmp #'9'+1
        bcs .out
        pha
        jsr drawch
        pla
        sec
        sbc #'0'
        sta RESTH
        beq .stop
        lda #$ff
        sta RGUARD
        lda PARTYN
        lbeq dorest
        jsr newline
        lda #W_WHOGUARDS
        ldx #0
        jsr printsaid
        lda #15
        sta MODE
        rts
.stop:  lda #0
        sta MODE
        jsr newline
        jmp promptline
.out:   rts
; who guards: 0 no one, 1 the Avatar, 2... the members
guardkey:
        cmp #27
        beq .none
        cmp #3
        beq .none
        cmp #'0'
        bcc .out
        sta RESTCH
        sec
        sbc #'0'
        sta T5
        lda PARTYN
        clc
        adc #1
        cmp T5
        bcc .out                ; more than there are
        lda RESTCH
        jsr drawch
        lda T5
        beq .none
        sec
        sbc #1
        sta RGUARD
        jmp dorest
.none:  lda #$ff
        sta RGUARD
        jmp dorest
.out:   rts

; WP = the party's member A (0 the Avatar)
slotwp: cmp #0
        bne .m
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        rts
.m:     sec
        sbc #1
        sta T5
        lda #0
        sta T6
        ldx #6
.s:     asl T5
        rol T6
        dex
        bne .s
        ldx #3
.p:     lda PARTYP,x
        sta WP,x
        dex
        bpl .p
        clc
        lda WP
        adc T5
        sta WP
        lda WP+1
        adc T6
        sta WP+1
        rts

; the rest itself
dorest: lda #0
        sta MODE
        jsr newline
        lda #W_MEALTIME
        ldx #0
        jsr printsaid
        jsr newline
        lda #0
        sta RFED
        sta RSLOT
.eat:   lda RSLOT
        cmp PARTYN
        beq .e1
        bcs .guard
.e1:    jsr eatone
        bcc .hungry
        ldx RSLOT
        lda BITS,x
        ora RFED
        sta RFED
        lda #W_HASFOOD
        bra .tl
.hungry: lda #W_NOFOOD
.tl:    pha
        lda RSLOT
        jsr slotwp
        jsr wpname
        pla
        ldx #0
        jsr tell
        inc RSLOT
        bra .eat
.guard: lda RGUARD
        cmp #$ff
        beq .time
        jsr slotwp
        jsr wpname
        lda #W_STANDS
        ldx #0
        jsr tell
.time:  lda RESTH               ; the hours go by
        sta RHRS
.hr:    inc HOUR
        lda HOUR
        cmp #24
        bcc .nd
        lda #0
        sta HOUR
        inc DAY
        bne .nd
        inc DAY+1
.nd:    dec RHRS
        bne .hr
        lda #<OV                ; the schedules for now (overlay 12)
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #12
        jsr ovcall
        lda DAY                 ; now in hours (day x 24 + hour): healing once every 12
        sta T5
        lda DAY+1
        sta T6
        ldx #3
.m8:    asl T5
        rol T6
        dex
        bne .m8
        lda T5                  ; x 8 ...
        sta NOWH
        lda T6
        sta NOWH+1
        asl T5
        rol T6
        clc                     ; ... + x 16 = x 24
        lda NOWH
        adc T5
        sta NOWH
        lda NOWH+1
        adc T6
        sta NOWH+1
        clc
        lda NOWH
        adc HOUR
        sta NOWH
        bcc .hc
        inc NOWH+1
.hc:    lda NOWH+1
        cmp RHEALAT+1
        bne .hk
        lda NOWH
        cmp RHEALAT
.hk:    lbcc .done
        clc
        lda NOWH
        adc #12
        sta RHEALAT
        lda NOWH+1
        adc #0
        sta RHEALAT+1
        lda #0
        sta RSLOT
.heal:  lda RSLOT
        cmp PARTYN
        beq .h1
        bcs .done
.h1:    cmp RGUARD
        beq .hn
        tax
        lda BITS,x
        and RFED
        beq .hn
        lda RSLOT
        jsr slotwp
        ldz #C_MAXHP            ; the missing hit points: half of them and up to half again
        sec
        lda [WP],z
        ldz #C_HP
        sbc [WP],z
        beq .hn
        bmi .hn
        cmp #1
        bne .d
        lda #2
.d:     lsr a
        sta T5
        sta EXC
        lda #0
        sta EXA
        sta EXA+1
        sta EXC+1
        jsr rand1
        clc
        lda EXA
        adc T5
        ldz #C_HP
        clc
        adc [WP],z
        ldz #C_MAXHP
        cmp [WP],z
        bcc .set
        lda [WP],z
.set:   ldz #C_HP
        sta [WP],z
        jsr wpname
        lda #W_HEALED
        ldx #0
        jsr tell
.hn:    inc RSLOT
        jmp .heal
.done:  jsr drawview
        lda BDEVENT             ; (Sleep On Bed in an event: the event goes on)
        bne .ev
        jsr promptline
        jmp runqueue
.ev:    rts

; carry set: member RSLOT ate one food - their own first, then anyone's in the party (carried)
eatone: lda RSLOT
        bne .m
        lda #$ff
        sta ROWN
        sta ROWN+1
        bra .go
.m:     jsr slotwp
        ldz #P_MAP              ; $8000 | map x 64 | place
        lda [WP],z
        sta T5
        ldz #P_IDX
        lda [WP],z
        sta T6
        lda T5
        lsr a
        lsr a
        ora #$80
        sta ROWN+1
        lda T5
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora T6
        sta ROWN
.go:    lda #0
        sta RPASS
.pass:  ldx #3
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
        beq .np
        ldz #6                  ; carried, not gone, not inside
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        ldz #11                 ; food: Other $C4xx
        lda [Q32],z
        and #$fc
        cmp #$c4
        bne .n
        ldz #14
        lda RPASS
        bne .any
        lda [Q32],z
        cmp ROWN
        bne .n
        inz
        lda [Q32],z
        cmp ROWN+1
        beq .eat
        bra .n
.any:   inz                     ; anyone in the party: the Avatar's or a member's ($80xx)
        lda [Q32],z
        bmi .eat
.n:     jsr chrsn
        bra .l
.np:    lda RPASS
        bne .no
        inc RPASS
        bra .pass
.no:    clc
        rts
.eat:   jsr qtytake             ; eaten (a stack: one of it - qty.s)
        bcs .ekept
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
.ekept:
        lda #<(OV+6)            ; the grid again (overlay 8)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jsr ovcall
        sec
        rts
chrsn:  clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .d
        dec CNT+1
.d:     dec CNT
        rts
BITS:   .byte 1, 2, 4, 8, 16, 32, 64, 128, 0
RESTH:  .byte 0
RESTCH: .byte 0
RGUARD: .byte $ff
RFED:   .byte 0
RSLOT:  .byte 0
RHRS:   .byte 0
NOWH:   .word 0
RHEALAT: .word 0
ROWN:   .word 0
RPASS:  .byte 0
