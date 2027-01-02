; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 12 - the people's turns (the IIgs's schedule.s, combat.s StepToGoal /
; TryCharStep / NearSpot): every 3 hours each scheduled character takes the activity of the latest entry of its schedule at
; or before now (none today: yesterday's last) - 0 stand, 1 wander, 2 sleep, 3 pace east-west, 4 pace north-south, 5 loiter -
; and walks to its spot, a step a turn. Its record: activity +50, spot +52 +54, which entry +56. b942. (Work, paths round
; things, hostile ones' fighting, the party: with their ports.)
S_ACT  = 50
S_TX   = 52
S_TY   = 54
S_KEY  = 56
        jmp applysch            ; +0 the schedules for the period now
        jmp worldturn           ; +3 everyone's turn: carry set if anyone moved
        jmp fighton             ; +6 carry set: a fight is on (someone hostile, alive, within 8)
        jmp xtfight             ; +9 EXT 47 FIGHT
        jmp xtfollow            ; +12 EXT 6 FOLLOW
        jmp actstep             ; +15 the character DROPREC: a step toward ACTGX, ACTGY (carry set: it moved)
        jmp turnworld           ; +18 a fight's world turn by points (turns.s TurnWorld): carry set if anyone moved
        jmp thhound             ; +21 theft (b1144): WP follows the Avatar (hounding)
        jmp thfollows           ; +24 theft: carry set if WP follows someone already

; ---- Ultima 6's turns in a fight (turns.s, Nuvie): each character gets its Dexterity in points every Avatar turn and acts once
; for each Avatar's Dexterity of them (the rest kept - no more than its own and a turn's worth); the world goes round while
; anyone still has a turn's worth (4 times at most). b1022. ----
TU_MAX = 128
turnworld:
        lda AVREC+C_DEX         ; a turn's worth: the Avatar's Dexterity
        bne .ad
        lda #1
.ad:    sta TUDEX
        jsr chrfirst            ; everyone's points
        ldx #0
.p:     lda CNT4
        ora CNT4+1
        beq .pd
        cpx #TU_MAX
        bcs .pd
        ldz #C_DEX
        lda [Q32],z
        bne .dx
        lda #1
.dx:    sta T5
        clc
        adc TUPTS,x
        bcc .s
        lda #255
.s:     sta TUPTS,x
        lda T5                  ; kept no more than its own and a turn's worth
        clc
        adc TUDEX
        bcs .ok
        cmp TUPTS,x
        bcs .ok
        sta TUPTS,x
.ok:    inx
        phx
        jsr chrnext
        plx
        bra .p
.pd:    lda #1
        sta TUON
        lda #0
        sta TUPASS
        sta TUMOVED
.r:     lda #0
        sta TUACTED
        jsr worldturn
        bcc .nm
        inc TUMOVED
.nm:    inc TUPASS
        lda TUACTED
        beq .d
        lda TUPASS
        cmp #4
        bcc .r
.d:     lda #0
        sta TUON
        lda TUMOVED
        cmp #1
        rts
; worldturn, the character Q32 (its place CHRN - CNT4): in a fight, its turn only with a turn's worth of points (taken). Carry
; set: it has its turn
tumay:  lda TUON
        bne .f
        sec
        rts
.f:     sec
        lda CHRN
        sbc CNT4
        cmp #TU_MAX
        bcs .y
        tax
        lda TUPTS,x
        cmp TUDEX
        bcc .no
        sbc TUDEX
        sta TUPTS,x
        inc TUACTED
.y:     sec
        rts
.no:    clc
        rts
TUON:   .byte 0
TUDEX:  .byte 1
TUPASS: .byte 0
TUACTED: .byte 0
TUMOVED: .byte 0
TUPTS:  .fill TU_MAX
C_DEX = 22

; P32 = this map's schedules (a count, then 10 bytes each: place, period, activity, x, y): map 0's - GAME.DAT's; another's -
; after its events in MAP.n
schedptr:
        lda CURMAP
        bne .other
        lda #M_SCHEDULES
        jmp part
.other: ldx #3                  ; past the events: each 8 + its length
.p:     lda EVPTR,x
        sta P32,x
        dex
        bpl .p
        lda EVCOUNT
        sta CNT4
        lda EVCOUNT+1
        sta CNT4+1
.l:     lda CNT4
        ora CNT4+1
        beq .x
        ldz #6
        clc
        lda [P32],z
        adc #8
        sta T3
        inz
        lda [P32],z
        adc #0
        sta T4
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .c
        inc P32+2
.c:     lda CNT4
        bne .d
        dec CNT4+1
.d:     dec CNT4
        bra .l
.x:     rts

; every scheduled character on this map: the activity and spot for the period now (HOUR / 3)
applysch:
        lda HOUR
        ldx #0
.dv:    cmp #3
        bcc .r
        sbc #3
        inx
        bra .dv
.r:     stx PERIOD
        jsr chrfirst            ; nothing picked yet (Change Behavior's - flag $0800 - left as it is)
.c:     lda CNT4
        ora CNT4+1
        beq .s
        ldz #7
        lda [Q32],z
        and #8
        bne .ch
        ldz #S_KEY
        lda #$ff
        sta [Q32],z
.ch:    jsr chrnext
        bra .c
.s:     jsr schedptr
        jsr countat
        sta CNT5
        stx CNT5+1
        jsr skip2
.e:     lda CNT5
        ora CNT5+1
        bne .one
        rts
.one:   ldz #0                  ; its character: CHRS + place x 64
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        lda T4
        cmp CHRN+1
        bcc .in
        lbne .n
        lda T3
        cmp CHRN
        lbcs .n
.in:    ldx #6
.sh:    asl T3
        rol T4
        dex
        bne .sh
        clc
        lda CHRS
        adc T3
        sta Q32
        lda CHRS+1
        adc T4
        sta Q32+1
        lda CHRS+2
        adc #0
        sta Q32+2
        lda CHRS+3
        sta Q32+3
        ldz #2                  ; today's (at or before now) outrank yesterday's: key = period (+ 8 today)
        lda [P32],z
        cmp PERIOD
        beq .today
        bcs .key
.today: clc
        adc #8
.key:   sta T5
        ldz #S_KEY
        lda [Q32],z
        cmp #$ff
        beq .take
        cmp T5
        beq .take
        bcs .n
.take:  ldz #7                  ; (Change Behavior's: left as it is)
        lda [Q32],z
        and #8
        bne .n
        ldz #S_KEY
        lda T5
        sta [Q32],z
        ldz #4                  ; activity, x, y
        lda [P32],z
        ldz #S_ACT
        sta [Q32],z
        ldz #6
        lda [P32],z
        ldz #S_TX
        sta [Q32],z
        ldz #8
        lda [P32],z
        ldz #S_TY
        sta [Q32],z
        ldz #6                  ; awake again
        lda [Q32],z
        and #$ef
        sta [Q32],z
.n:     clc
        lda P32
        adc #10
        sta P32
        bcc .nc
        inc P32+1
        bne .nc
        inc P32+2
.nc:    lda CNT5
        bne .nd
        dec CNT5+1
.nd:    dec CNT5
        jmp .e

; Q32 = the first character, CNT4 how many
chrfirst:
        ldx #3
.p:     lda CHRS,x
        sta Q32,x
        dex
        bpl .p
        lda CHRN
        sta CNT4
        lda CHRN+1
        sta CNT4+1
        rts
chrnext:
        clc
        lda Q32
        adc #64
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT4
        bne .d
        dec CNT4+1
.d:     dec CNT4
        rts

; everyone's turn: each one (alive, on the map, not asleep) by its schedule. Carry set if anyone moved.
worldturn:
        jsr fighton             ; a fight on: its onlookers may speak up (overlay 62 - b1147)
        bcc .nu
        lda #<(OV+27)
        sta OVTGT
        lda #>(OV+27)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #62
        jsr ovcall
.nu:    lda #0
        sta MOVED
        jsr chrfirst
.c:     lda CNT4
        ora CNT4+1
        beq .x
        ldz #6
        lda [Q32],z
        and #4+8+16             ; dead, gone, asleep
        bne .n
        lda AVDEAD
        bne .x
        lda TIMESTOP            ; time stopped (Time Stop - spells2.s): they stand
        bne .n
        jsr tumay               ; in a fight: only with a turn's worth of points (turns.s)
        bcc .n
        jsr fearrun             ; afraid (Fear): it runs from the Avatar (b1147)
        bcc .naf
        lda FTMOVED
        beq .n
        inc MOVED
        bra .n
.naf:   jsr fightturn           ; fighting someone (Fight - EXT 47): its turn
        bcc .nf
        lda FTMOVED
        beq .n
        inc MOVED
        bra .n
.nf:    jsr flstep              ; following someone (Follow Character): within 2 of its leader
        bcc .nfl
        lda FTMOVED
        beq .n
        inc MOVED
        bra .n
.nfl:   ldz #6                  ; hostile: after the Avatar - in reach, a blow; near (8), a step its way
        lda [Q32],z
        and #2
        beq .calm
        jsr hostile
        bcc .n
        inc MOVED
        bra .n
.calm:  ldz #44                 ; a pet (behaviour 3): keeps near the Avatar - two cells (pets.s PetFollow)
        lda [Q32],z
        cmp #3
        bne .sch
        jsr petfollow
        bcc .n
        inc MOVED
        bra .n
.sch:   jsr schstep
        bcc .n
        inc MOVED
.n:     jsr chrnext
        bra .c
.x:     lda #<(OV+3)            ; joined looks, the joining rules (overlay 52 - join.s)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #52
        jsr ovcall
        lda AVDEAD              ; the members strike foes within reach
        bne .x2
        jsr partyturn
.x2:    lda MOVED
        cmp #1
        rts                     ; (carry set: someone moved)

; carry set: the pet Q32 stepped toward the Avatar (3 or more cells away)
petfollow:
        ldz #0
        lda [Q32],z
        sec
        sbc PX
        bpl .x
        eor #$ff
        clc
        adc #1
.x:     sta T5
        ldz #2
        lda [Q32],z
        sec
        sbc PY
        bpl .y
        eor #$ff
        clc
        adc #1
.y:     cmp T5
        bcs .m
        lda T5
.m:     cmp #3
        bcc .no
        lda PX
        sta GX
        lda PY
        sta GY
        jmp steptogoal
.no:    clc
        rts

; ---- Fight (ext.s XtFightCmd / FightTurn): FIGHTTAB - pairs of owner codes (who, whom); a character of this map in it
; strikes its target in reach, steps toward it, or runs when badly hurt (under 3 HP); the target dead or gone: the pair (and
; the target's own) dropped. The one struck fights back.
; (FT_N: the core's)
; EXT 47 FIGHT attacker target (10 bytes)
xtfight:
        jsr readwho2
        jsr jcode
        sta FTA
        stx FTA+1
        ldz #6
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #8
        jsr tword
        sta JIDX
        stx JIDX+1
        jsr jcode
        sta FTT
        stx FTT+1
        cmp FTA
        bne .put
        cpx FTA+1
        beq .d
.put:   jsr ftput
.d:     lda #10
        jsr tpcadd
        jmp runtalk
; A, X = JMAP / JIDX's owner code ($FFFF the Avatar)
jcode:  lda JMAP
        and JMAP+1
        cmp #$ff
        bne .c
        lda #$ff
        tax
        rts
.c:     lda JMAP
        lsr a
        lsr a
        ora #$80
        tax
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        rts
; FTA fights FTT from now on (its own pair, else a free one)
ftput:  ldx #0
.f:     lda FIGHTTAB,x
        cmp FTA
        bne .fn
        lda FIGHTTAB+1,x
        cmp FTA+1
        beq .set
.fn:    inx
        inx
        inx
        inx
        cpx #FT_N*4
        bcc .f
        ldx #0
.e:     lda FIGHTTAB,x
        ora FIGHTTAB+1,x
        beq .set
        inx
        inx
        inx
        inx
        cpx #FT_N*4
        bcc .e
        rts
.set:   lda FTA
        sta FIGHTTAB,x
        lda FTA+1
        sta FIGHTTAB+1,x
        lda FTT
        sta FIGHTTAB+2,x
        lda FTT+1
        sta FIGHTTAB+3,x
        rts
; Q32 fighting someone? Its turn - carry set (FTMOVED: it stepped)
fightturn:
        lda #0
        sta FTMOVED
        sec                     ; its owner code: $8000 | map x 64 | (Q32 - CHRS) / 64
        lda Q32
        sbc CHRS
        sta T3
        lda Q32+1
        sbc CHRS+1
        sta T4
        ldx #6
.dv:    lsr T4
        ror T3
        dex
        bne .dv
        lda CURMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora T3
        sta FTA
        lda CURMAP
        lsr a
        lsr a
        ora #$80
        sta FTA+1
        ldx #0
.f:     lda FIGHTTAB,x
        cmp FTA
        bne .fn
        lda FIGHTTAB+1,x
        cmp FTA+1
        beq .got
.fn:    inx
        inx
        inx
        inx
        cpx #FT_N*4
        bcc .f
        clc
        rts
.got:   stx FTX
        lda FIGHTTAB+2,x
        sta FTT
        sta JIDX
        lda FIGHTTAB+3,x
        sta FTT+1
        ldx #3                  ; (whorec may use the pointers: Q32 kept)
.k:     lda Q32,x
        sta FTQ,x
        dex
        bpl .k
        lda FTT
        and FTT+1
        cmp #$ff
        bne .chr
        lda #$ff
        sta JMAP
        sta JMAP+1
        bra .rec
.chr:   lda FTT
        and #$3f
        sta JIDX
        lda #0
        sta JIDX+1
        lda FTT+1               ; the map: (code & $7FFF) >> 6
        and #$7f
        sta T4
        lda FTT
        sta T3
        ldx #6
.mv:    lsr T4
        ror T3
        dex
        bne .mv
        lda T3
        sta JMAP
        lda #0
        sta JMAP+1
.rec:   jsr whorec
        php
        ldx #3
.r:     lda FTQ,x
        sta Q32,x
        dex
        bpl .r
        plp
        lbcs .drop
        jsr wpisav
        bcc .alive
        lda AVDEAD
        lbne .drop
        lda PX
        sta AVREC
        lda PY
        sta AVREC+2
        bra .on
.alive: ldz #6                  ; dead or gone: it stops
        lda [WP],z
        and #4+8
        lbne .drop
.on:    ldz #C_HP+1             ; badly hurt: it runs from it
        lda [Q32],z
        bmi .run
        bne .fight
        dez
        lda [Q32],z
        cmp #3
        bcs .fight
.run:   lda #0                  ; its scream, the first time it runs (b1135 - overlay 62)
        sta OVA
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #62
        jsr ovcall
        ldz #0                  ; the goal: 2 x me - it
        lda [Q32],z
        asl a
        sec
        sbc [WP],z
        sta GX
        ldz #2
        lda [Q32],z
        asl a
        sec
        sbc [WP],z
        sta GY
        jsr steptogoal
        bcc .t
        inc FTMOVED
.t:     sec
        rts
.fight: ldz #0                  ; how far (the longer way)
        lda [WP],z
        sec
        sbc [Q32],z
        jsr absa
        sta T5
        ldz #2
        lda [WP],z
        sec
        sbc [Q32],z
        jsr absa
        cmp T5
        bcc .dd
        sta T5
.dd:    ldz #C_REACH
        lda [Q32],z
        bne .rc
        lda #1
.rc:    cmp T5
        bcs .strike
        ldz #0                  ; out of reach: a step toward it
        lda [WP],z
        sta GX
        ldz #2
        lda [WP],z
        sta GY
        jsr steptogoal
        bcc .t2
        inc FTMOVED
.t2:    sec
        rts
.strike:
        ldx #3
.s:     lda Q32,x
        sta ATKP,x
        lda WP,x
        sta DEFP,x
        dex
        bpl .s
        lda CNT4
        pha
        lda CNT4+1
        pha
        jsr strikec
        pla
        sta CNT4+1
        pla
        sta CNT4
        ldx #3
.b:     lda FTQ,x
        sta Q32,x
        dex
        bpl .b
        lda FTT                 ; the one struck fights back (a character - its own pair if it has none)
        and FTT+1
        cmp #$ff
        beq .sd
        lda FTA
        pha
        lda FTA+1
        pha
        lda FTT
        sta FTA
        lda FTT+1
        sta FTA+1
        pla
        sta FTT+1
        pla
        sta FTT
        jsr ftback
.sd:    sec
        rts
.drop:  ldx FTX
        lda #0
        sta FIGHTTAB,x
        sta FIGHTTAB+1,x
        sta FIGHTTAB+2,x
        sta FIGHTTAB+3,x
        sec
        rts
; FTA fights FTT unless FTA has a pair already
ftback: ldx #0
.f:     lda FIGHTTAB,x
        cmp FTA
        bne .n
        lda FIGHTTAB+1,x
        cmp FTA+1
        beq .o
.n:     inx
        inx
        inx
        inx
        cpx #FT_N*4
        bcc .f
        jmp ftput
.o:     rts
actstep:
        ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        lda ACTGX
        sta GX
        lda ACTGY
        sta GY
        jmp steptogoal

; ---- Follow Character (ext.s XtFollow, FlStep): FLTAB - 8 pairs of records (follower, leader); a follower keeps within 2
; cells of its leader (the Avatar too). A new map: none.
FL_N = 8
; EXT 6 FOLLOW who leader stop (11 bytes): stop 1 - it stops following
xtfollow:
        jsr readwho2
        jsr whorec              ; the follower (not the Avatar)
        bcs .done
        jsr wpisav
        bcs .done
        ldx #3
.f:     lda WP,x
        sta FLF,x
        dex
        bpl .f
        jsr flfind              ; X = its place, carry set if it is there; else a free one ($FF none)
        stx FLX
        ldz #10
        lda [TALKW],z
        beq .lead
        bcc .done               ; stop: not following anyway
        lda #0
        ldx FLX
        sta FLTAB,x
        sta FLTAB+1,x
        sta FLTAB+2,x
        sta FLTAB+3,x
        bra .done
.lead:  lda FLX
        cmp #$ff
        beq .done
        ldz #6                  ; the leader
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #8
        jsr tword
        sta JIDX
        stx JIDX+1
        jsr whorec
        bcs .done
        ldx #3                  ; (not itself)
.s:     lda WP,x
        cmp FLF,x
        bne .ok
        dex
        bpl .s
        bra .done
.ok:    ldx FLX
        ldy #0
.c:     lda FLF,y
        sta FLTAB,x
        lda WP,y
        sta FLTAB+4,x
        inx
        iny
        cpy #4
        bne .c
.done:  lda #11
        jsr tpcadd
        jmp runtalk
; X = FLF's place in FLTAB (carry set), else a free place (carry clear; $FF none)
flfind: ldx #0
.l:     lda FLTAB,x
        cmp FLF
        bne .n
        lda FLTAB+1,x
        cmp FLF+1
        bne .n
        lda FLTAB+2,x
        cmp FLF+2
        bne .n
        sec
        rts
.n:     txa
        clc
        adc #8
        tax
        cpx #FL_N*8
        bcc .l
        ldx #0
.e:     lda FLTAB,x
        ora FLTAB+1,x
        ora FLTAB+2,x
        beq .free
        txa
        clc
        adc #8
        tax
        cpx #FL_N*8
        bcc .e
        ldx #$ff
.free:  clc
        rts
; Q32 following someone? Within 2 of it: stays; else a step toward it. Carry set: its turn (FTMOVED: it stepped)
flstep: lda #0
        sta FTMOVED
        ldx #3
.f:     lda Q32,x
        sta FLF,x
        dex
        bpl .f
        jsr flfind
        bcs .got
        clc
        rts
.got:   lda FLTAB+4,x           ; the leader's record
        sta FP32
        lda FLTAB+5,x
        sta FP32+1
        lda FLTAB+6,x
        sta FP32+2
        lda FLTAB+7,x
        sta FP32+3
        lda FP32                ; the Avatar: where it stands
        cmp #<AVREC
        bne .xy
        lda FP32+1
        cmp #>AVREC
        bne .xy
        lda PX
        sta AVREC
        lda PY
        sta AVREC+2
.xy:    ldz #0
        lda [FP32],z
        sta GX
        sec
        ldz #0
        sbc [Q32],z
        jsr absa
        sta T5
        ldz #2
        lda [FP32],z
        sta GY
        sec
        sbc [Q32],z
        jsr absa
        cmp T5
        bcc .m
        sta T5
.m:     lda T5
        cmp #3
        bcc .stay
        jsr steptogoal
        bcc .stay
        inc FTMOVED
.stay:  sec
        rts
FLTAB:  .fill FL_N*8
FLF:    .fill 4
FLX:    .byte 0

; (FIGHTTAB: in the core - m65ov.s - overlay 21 starts fights too)
FTA:    .word 0
FTT:    .word 0
FTX:    .byte 0
FTQ:    .fill 4
FTMOVED: .byte 0

; carry set: a fight is on - someone hostile, alive and awake, within 8 of the Avatar (the world then waits for its turns)
fighton:
        lda COMBATON            ; combat mode: a fight is on
        beq .f
        sec
        rts
.f:     jsr chrfirst
.l:     lda CNT4
        ora CNT4+1
        beq .no
        ldz #6
        lda [Q32],z
        and #4+8+16
        bne .n
        lda [Q32],z
        and #2
        beq .n
        ldz #0
        lda [Q32],z
        sec
        sbc PX
        jsr absa
        cmp #9
        bcs .n
        ldz #2
        lda [Q32],z
        sec
        sbc PY
        jsr absa
        cmp #9
        bcs .n
        sec
        rts
.n:     jsr chrnext
        bra .l
.no:    clc
        rts

; Q32 hostile: the distance to the Avatar (the larger axis); within its reach (1 if none) - it strikes; within 8 - a step
; toward it (seeing and smelling, paths round things: with their ports). Carry set if it moved.
C_REACH = 42
hostile:
        jsr nearestfoe          ; the Avatar or the nearest member: DEFP, HTX / HTY, T5 how far
        jsr seaware             ; not after them till it sees or hears them (senses.s SeAware - b1120)
        bcs .aw
        clc
        rts
.aw:    ldz #C_REACH
        lda [Q32],z
        bne .r
        lda #1
.r:     cmp T5
        bcc .far
        ldx #3                  ; it strikes (overlay 7)
.c:     lda Q32,x
        sta ATKP,x
        sta SVQ,x
        dex
        bpl .c
        lda CNT4                ; (kept: overlay 7 may use the counters' places)
        pha
        lda CNT4+1
        pha
        jsr strikec
        pla
        sta CNT4+1
        pla
        sta CNT4
        ldx #3
.b:     lda SVQ,x
        sta Q32,x
        dex
        bpl .b
        clc
        rts
.far:   lda HTX                 ; after them: a step their way (seaware decided; a way round - steptogoal)
        sta GX
        lda HTY
        sta GY
        jsr steptogoal
        bcs .st
        jsr awidx               ; couldn't step: 12 such turns and it gives up (senses.s SeStuck)
        inc AWSTUCK,x
        lda AWSTUCK,x
        cmp #12
        bcc .ns
        lda #0
        sta AWARE,x
        sta AWSTUCK,x
.ns:    clc
        rts
.st:    jsr awidx
        lda #0
        sta AWSTUCK,x
        sec
        rts
.no:    clc
        rts
; ---- what monsters see and hear (the IIgs's senses.s SeAware - b1120): a hostile character goes about its day till it SEES
; one of the party (within 5 squares, nothing that stops sight between - overlay 61) or HEARS them (the party walked in the last
; 2 seconds, within its hearing + the Avatar's gear, nothing that stops sound between); then it is after them, seen or not,
; till they are gone or it can't find a way (12 turns stuck); a new map: nobody has seen anyone. Carry set: after them.
seaware:
        lda AWMAP               ; a new map: all forgotten
        cmp CURBITS
        beq .m
        lda CURBITS
        sta AWMAP
        ldx #0
        lda #0
.cl:    sta AWARE,x
        sta AWSTUCK,x
        inx
        bne .cl
.m:     jsr awidx
        lda AWARE,x
        beq .not
        sec
        rts
.not:   jsr hearof              ; blind (Character Editor): never sees, only hears (b1095)
        lda HRF
        and #$80
        bne .ear
        lda T5                  ; in its view?
        cmp #6
        bcs .ear
        lda #0
        sta LCSND
        lda #6
        sta LCMAX
        jsr seline
        bcs .ear
        bra .yes
.ear:   jsr noiseturn           ; heard: the party walked in the last 2 seconds, near enough (its squares + the Avatar's gear)
        lda NOISEON
        beq .no
        lda HRF
        and #$3f
        ora HRS
        beq .no
        clc
        lda HRS
        adc AVNOISE
        bcs .h
        cmp T5
        bcc .no
.h:     lda #1
        sta LCSND
        lda #101
        sta LCMAX
        jsr seline
        php
        lda #0
        sta LCSND
        lda #6
        sta LCMAX
        plp
        bcs .no
.yes:   jsr awidx
        lda #1
        sta AWARE,x
        sec
        rts
.no:    clc
        rts
; carry set if something between Q32 and its foe (HTX, HTY) stops sight / sound (overlay 61)
seline: ldz #0
        lda [Q32],z
        sta LCX0
        ldz #2
        lda [Q32],z
        sta LCY0
        lda HTX
        sta LCX1
        lda HTY
        sta LCY1
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #61
        jmp ovcall
; X = Q32's place in this map's characters (its record's number, 0-255)
awidx:  sec
        lda Q32
        sbc CHRS
        sta T3
        lda Q32+1
        sbc CHRS+1
        sta T4
        lda T3                  ; / 64
        asl a
        rol T4
        asl a
        rol T4
        lda T4
        tax
        rts
AWMAP:  .byte $ff
AWARE:  .fill 256
AWSTUCK: .fill 256
; DEFP = whom Q32 goes for - the Avatar, or a member nearer (party.s NearestFoe); HTX, HTY where; T5 how far
nearestfoe:
        lda PX
        sta AVREC
        sta HTX
        lda PY
        sta AVREC+2
        sta HTY
        lda #<AVREC
        sta DEFP
        lda #>AVREC
        sta DEFP+1
        lda #0
        sta DEFP+2
        sta DEFP+3
        lda PX
        ldx PY
        jsr distq
        sta T5
        lda PARTYN
        beq .o
        ldx #3
.p:     lda PARTYP,x
        sta MP,x
        dex
        bpl .p
        lda PARTYN
        sta NFK
.l:     ldz #6                  ; dead or knocked out: not gone for
        lda [MP],z
        and #4+32
        bne .n
        ldz #0
        lda [MP],z
        sta HTX2
        ldz #2
        lda [MP],z
        sta HTY2
        lda HTX2
        ldx HTY2
        jsr distq
        cmp T5
        bcs .n
        sta T5
        lda HTX2
        sta HTX
        lda HTY2
        sta HTY
        ldx #3
.k:     lda MP,x
        sta DEFP,x
        dex
        bpl .k
.n:     clc
        lda MP
        adc #64
        sta MP
        bcc .c
        inc MP+1
.c:     dec NFK
        bne .l
.o:     rts
; A = the distance (the larger way) from Q32 to A, X
distq:  sta HTX3
        stx HTY3
        ldz #0
        lda [Q32],z
        sec
        sbc HTX3
        jsr absa
        sta T6
        ldz #2
        lda [Q32],z
        sec
        sbc HTY3
        jsr absa
        cmp T6
        bcs .m
        lda T6
.m:     rts

; the members strike foes within their reach (party.s PartyTurn) - once each, after everyone's turn
partyturn:
        lda PARTYN
        bne .go
        rts
.go:    ldx #3
.p:     lda PARTYP,x
        sta MP,x
        dex
        bpl .p
        lda PARTYN
        sta NFK
.l:     ldz #6                  ; dead or knocked out: no blow
        lda [MP],z
        and #4+32
        lbne .n
        lda COMBATON            ; combat mode: a Command member is moved by the player; the others by their mode
        beq .mv
        ldz #C_MODE
        lda [MP],z
        cmp #MODE_COMMAND
        lbeq .n
        jsr membermoves
.mv:    jsr chrfirst
.c:     lda CNT4
        ora CNT4+1
        beq .n
        ldz #6                  ; hostile, alive, awake
        lda [Q32],z
        and #2+4+32
        cmp #2
        bne .cn
        ldz #0
        lda [MP],z
        sta HTX3
        ldz #2
        lda [MP],z
        tax
        lda HTX3
        jsr distq
        sta T5
        ldz #C_REACH
        lda [MP],z
        bne .r
        lda #1
.r:     cmp T5
        bcc .cn
        ldx #3                  ; it strikes
.k:     lda MP,x
        sta ATKP,x
        lda Q32,x
        sta DEFP,x
        dex
        bpl .k
        lda NFK
        pha
        lda MP
        pha
        lda MP+1
        pha
        jsr strikec
        pla
        sta MP+1
        pla
        sta MP
        pla
        sta NFK
        bra .n
.cn:    jsr chrnext
        bra .c
.n:     clc
        lda MP
        adc #64
        sta MP
        bcc .nc
        inc MP+1
.nc:    dec NFK
        lbne .l
        rts
MP      = $b8
C_MODE  = 56                    ; a member's combat mode (solo.s): 0 FRONT, 1 REAR, 2 FLANK, 3 BERSERK, 4 RETREAT, 5 ASSAULT,
MODE_REAR = 1                   ; 6 COMMAND
MODE_RETREAT = 4
MODE_ASSAULT = 5
MODE_COMMAND = 6
; in combat mode, before a member strikes: MP moves by its mode - FRONT, FLANK, BERSERK, ASSAULT step toward their foe (the
; nearest; ASSAULT the one with the most hit points), REAR holds, RETREAT steps away from the nearest foe (solo.s MemberMoves)
membermoves:
        ldz #C_MODE
        lda [MP],z
        cmp #MODE_REAR
        bne .go
        rts
.go:    sta MMODE
        lda #0                  ; its foe: a hostile character, awake, within 8
        sta MFOUND
        lda #$ff
        sta MBEST
        lda #0
        sta MBEST+1
        jsr chrfirst
.l:     lda CNT4
        ora CNT4+1
        beq .d
        ldz #6
        lda [Q32],z
        and #2+4+8+32
        cmp #2
        bne .n
        ldz #0
        lda [Q32],z
        ldz #0
        sec
        sbc [MP],z
        jsr absa
        sta T5
        ldz #2
        lda [Q32],z
        sec
        sbc [MP],z
        jsr absa
        cmp T5
        bcc .m
        sta T5
.m:     lda T5
        cmp #9
        bcs .n
        lda MMODE               ; ASSAULT: the most hit points; else the nearest
        cmp #MODE_ASSAULT
        bne .near
        ldz #16
        lda [Q32],z
        eor #$ff                ; (the most: the least of its complement)
        sta T5
.near:  lda T5
        cmp MBEST
        bcs .n
        sta MBEST
        inc MFOUND
        ldz #0
        lda [Q32],z
        sta MFX
        ldz #2
        lda [Q32],z
        sta MFY
.n:     jsr chrnext
        bra .l
.d:     lda MFOUND
        bne .f
        rts
.f:     ldz #0                  ; how far
        sec
        lda MFX
        sbc [MP],z
        sta MDX
        ldz #2
        sec
        lda MFY
        sbc [MP],z
        sta MDY
        lda MMODE
        cmp #MODE_RETREAT
        beq .away
        lda MDX                 ; already in reach (or next to it): no step
        jsr absa
        sta T5
        lda MDY
        jsr absa
        cmp T5
        bcs .mx
        lda T5
.mx:    cmp #2
        bcc .o
        sta T5
        ldz #C_REACH
        lda [MP],z
        cmp T5
        bcs .o
        lda MFX                 ; a step toward it
        sta GX
        lda MFY
        sta GY
        bra .st
.away:  ldz #0                  ; a step away: the cell the other way
        lda [MP],z
        sec
        sbc MDX
        sta GX
        ldz #2
        lda [MP],z
        sec
        sbc MDY
        sta GY
.st:    ldx #3
.c:     lda MP,x
        sta Q32,x
        dex
        bpl .c
        jmp steptogoal
.o:     rts
MMODE:  .byte 0
MFOUND: .byte 0
MBEST:  .word 0
MFX:    .byte 0
MFY:    .byte 0
MDX:    .byte 0
MDY:    .byte 0
HTX:    .byte 0
HTY:    .byte 0
HTX2:   .byte 0
HTY2:   .byte 0
HTX3:   .byte 0
HTY3:   .byte 0
NFK:    .byte 0

; Q32's turn by its schedule: to its spot, then its activity there. Carry set if it moved.
schstep:
        ldz #S_KEY
        lda [Q32],z
        cmp #$ff
        bne .some
        clc                     ; no entry: stays
        rts
.some:  ldz #S_TX
        lda [Q32],z
        sta GX
        ldz #S_TY
        lda [Q32],z
        sta GY
        ldz #S_ACT
        lda [Q32],z
        and #$7f
        sta ACT
        cmp #6                  ; at work (6 / 7): its work (overlay 41 - work.s), unless not at it yet
        bcc .nw
        ldx #3
.wq:    lda Q32,x
        sta DROPREC,x
        sta WKQ,x
        dex
        bpl .wq
        lda GX
        sta ACTGX
        lda GY
        sta ACTGY
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda ACT
        sta OVA
        lda #41
        jsr ovcall
        php
        ldx #3
.wr:    lda WKQ,x
        sta Q32,x
        dex
        bpl .wr
        plp
        cmp #0
        bne .nw
        rts                     ; (its turn taken; carry: it moved)
.nw:    lda #0                  ; how near is there: 0 (wander, loiter: 3)
        sta RADIUS
        lda ACT
        cmp #1
        beq .wide
        cmp #5
        bne .dist
.wide:  lda #3
        sta RADIUS
.dist:  ldz #0                  ; how far from its spot (the larger of the two)
        lda [Q32],z
        sec
        sbc GX
        jsr absa
        sta T5
        ldz #2
        lda [Q32],z
        sec
        sbc GY
        jsr absa
        cmp T5
        bcs .m
        lda T5
.m:     cmp RADIUS
        beq .there
        bcc .there
        jmp steptogoal          ; on its way
.there: lda ACT
        cmp #2
        bne .nsl
        ldz #6                  ; asleep
        lda [Q32],z
        ora #16
        sta [Q32],z
        clc
        rts
.nsl:   cmp #1
        beq .wan
        cmp #5
        beq .wan
        cmp #3
        beq .pace
        cmp #4
        beq .pace
        clc                     ; stands (work: with its port)
        rts
.wan:   lda #0                  ; wanders / loiters: a step now and then (1 in 3), within 3 of the spot
        ldx #2
        jsr random
        bne .no
        lda #0
        ldx #3
        jsr random
        tax
        lda DIRX,x
        sta SDX
        lda DIRY,x
        sta SDY
        lda #3
        jsr nearspot
        bcc .no
        jmp trystep
.pace:  lda #0                  ; paces: the way it faces, within 3; blocked or too far: turns round
        sta SDX
        sta SDY
        ldz #8
        lda [Q32],z
        tax
        lda ACT
        cmp #3
        bne .vp
        lda #1
        cpx #3
        bne .hp
        lda #$ff
.hp:    sta SDX
        bra .go
.vp:    lda #1
        cpx #1
        bne .vv
        lda #$ff
.vv:    sta SDY
.go:    lda #3
        jsr nearspot
        bcc .turn
        jsr trystep
        bcs .yes
.turn:  lda SDX
        eor #$ff
        clc
        adc #1
        sta SDX
        lda SDY
        eor #$ff
        clc
        adc #1
        sta SDY
        lda #3
        jsr nearspot
        bcc .no
        jmp trystep
.yes:   rts
.no:    clc
        rts

; A = a random number A..X (rand1: EXA..EXC)
random: sta EXA
        stx EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        rts

; toward GX, GY: straight, else along one way or the other (paths round things: with their port)
KLT = $10E0
steptogoal:
        ldx KLT                 ; a Character Kit creature's leader (overlay 63 lists them): as Windows, north / south / east / west (b1185)
        beq .pf
        ldy #0
.kl:    lda KLT+1,y
        cmp Q32
        bne .kn
        lda KLT+2,y
        cmp Q32+1
        bne .kn
        lda KLT+3,y
        cmp Q32+2
        bne .kn
        jmp kcstep
.kn:    iny
        iny
        iny
        dex
        bne .kl
.pf:    jsr pfollow             ; a way kept round something: its next step (overlay 35)
        bcc .st
        rts
.st:    lda GX
        ldz #0
        sec
        sbc [Q32],z
        jsr sign
        sta SDX
        sta TDX
        lda GY
        ldz #2
        sec
        sbc [Q32],z
        jsr sign
        sta SDY
        sta TDY
        jsr trystep
        bcs .out
        lda TDX
        beq .no
        lda TDY
        beq .no
        lda TDX
        sta SDX
        lda #0
        sta SDY
        jsr trystep
        bcs .out
        lda #0
        sta SDX
        lda TDY
        sta SDY
        jsr trystep
        bcs .out
        jmp pstep               ; blocked: a way round (overlay 35)
.no:    jsr pstep               ; in line with it and blocked: a way round, else one diagonal or the other
        bcs .out
        lda TDY
        bne .vert
        lda TDX
        sta SDX
        lda #1
        sta SDY
        jsr trystep
        bcs .out
        lda #$ff
        sta SDY
        jmp trystep
.vert:  lda TDY
        sta SDY
        lda #1
        sta SDX
        jsr trystep
        bcs .out
        lda #$ff
        sta SDX
        jmp trystep
.out:   rts
; a creature's leader toward GX, GY: straight along the longer way, then the other, then a way round, a diagonal only as the last resort
kcstep: lda GX
        ldz #0
        sec
        sbc [Q32],z
        sta KDX
        jsr sign
        sta TDX
        lda GY
        ldz #2
        sec
        sbc [Q32],z
        sta KDY
        jsr sign
        sta TDY
        lda KDX
        bpl .a1
        eor #$ff
        clc
        adc #1
.a1:    sta KDX
        lda KDY
        bpl .a2
        eor #$ff
        clc
        adc #1
.a2:    cmp KDX
        beq .hf
        bcs .vf
.hf:    jsr .h
        bcs .o
        jsr .v
        bcs .o
        bra .rd
.vf:    jsr .v
        bcs .o
        jsr .h
        bcs .o
.rd:    jmp pstep               ; a way round - none: it waits (Windows' FindPath is 4 ways only - never a diagonal, b1188)
.o:     rts
.h:     lda TDX
        bne .h1
        clc
        rts
.h1:    sta SDX
        lda #0
        sta SDY
        jmp trystep
.v:     lda TDY
        bne .v1
        clc
        rts
.v1:    sta SDY
        lda #0
        sta SDX
        jmp trystep
KDX:    .byte 0
KDY:    .byte 0
; ---- path finding (overlay 35: path.s) - Q32 toward GX, GY ----
pset:   ldx #3
.c:     lda Q32,x
        sta PQV,x
        dex
        bpl .c
        lda GX
        sta PGX
        lda GY
        sta PGY
        rts
p35:    sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #35
        jmp ovcall
; its kept way's next step taken: carry set if it stepped; a step that can't be made: the way forgotten
pfollow:
        jsr pset
        lda #<OV
        jsr p35
        bcc .no
        lda PDX
        sta SDX
        lda PDY
        sta SDY
        jsr trystep
        bcc .f
        jsr pset
        lda #<(OV+6)
        jsr p35
        sec
        rts
.f:     jsr pset
        lda #<(OV+9)
        jsr p35
.no:    clc
        rts
; stepping straight didn't work: a way round searched, kept, its first step taken
pstep:  jsr pset
        lda #<(OV+3)
        jsr p35
        bcc .no
        jmp pfollow
.no:    clc
        rts

; carry set if Q32's step SDX, SDY keeps it within A of GX, GY
nearspot:
        clc
        adc #1
        sta RADIUS
        ldz #0
        lda [Q32],z
        clc
        adc SDX
        sec
        sbc GX
        jsr absa
        cmp RADIUS
        bcs .no
        ldz #2
        lda [Q32],z
        clc
        adc SDY
        sec
        sbc GY
        jsr absa
        cmp RADIUS
        bcs .no
        sec
        rts
.no:    clc
        rts

; Q32 steps by SDX, SDY if the cell is ground that can be walked, free (no one, nothing solid), not the Avatar's. Carry set
; if it did (facing the way it went).
trystep:
        lda SDX
        ora SDY
        lbeq .no
        ldz #0
        lda [Q32],z
        clc
        adc SDX
        sta SNX
        ldz #2
        lda [Q32],z
        clc
        adc SDY
        sta SNY
        lda SNX                 ; the Avatar's cell: no
        cmp PX
        bne .nav
        lda SNY
        cmp PY
        lbeq .no
.nav:   lda MAPW+1              ; on the map (16-bit sizes: 256 has a 0 low byte), walkable (the tile's flag 1)
        bne .wok
        lda SNX
        cmp MAPW
        lbcs .no
.wok:   lda MAPH+1
        bne .hok
        lda SNY
        cmp MAPH
        lbcs .no
.hok:
        lda SNX
        sta MX
        lda #0
        sta MX+1
        sta MY+1
        lda SNY
        sta MY
        jsr cellat
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta FP32
        lda TFLAGS+1
        adc T4
        sta FP32+1
        lda TFLAGS+2
        adc #0
        sta FP32+2
        lda TFLAGS+3
        adc #0
        sta FP32+3
        ldz #0
        lda [FP32],z
        and #1
        lbeq .no
        lda SNX                 ; nothing solid, no one there
        sta NX
        lda SNY
        sta NY
        ldx #3                  ; (solidat uses Q32: kept)
.sv:    lda Q32,x
        sta SVQ,x
        dex
        bpl .sv
        jsr solidat
        php
        ldx #3
.rs:    lda SVQ,x
        sta Q32,x
        dex
        bpl .rs
        plp
        bcs .no
        ldz #0                  ; there now
        lda SNX
        sta [Q32],z
        ldz #2
        lda SNY
        sta [Q32],z
        lda SDX                 ; facing the way it went: 0 south, 1 north, 2 east, 3 west
        beq .vert
        bmi .w
        lda #2
        bra .f
.w:     lda #3
        bra .f
.vert:  lda SDY
        bmi .nth
        lda #0
        bra .f
.nth:   lda #1
.f:     ldz #8
        sta [Q32],z
        lda FLOORON             ; traps and fires where it stepped (overlay 44 - floor.s CharFloorStep)
        beq .fl
        lda Q32
        pha
        lda Q32+1
        pha
        lda Q32+2
        pha
        lda Q32+3
        pha
        lda CNT4
        pha
        lda CNT4+1
        pha
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #44
        jsr ovcall
        pla
        sta CNT4+1
        pla
        sta CNT4
        pla
        sta Q32+3
        pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
.fl:    sec
        rts
.no:    clc
        rts

sign:   cmp #0
        beq .z
        bmi .m
        lda #1
        rts
.m:     lda #$ff
.z:     rts
absa:   bpl .p
        eor #$ff
        clc
        adc #1
.p:     rts

DIRX:   .byte 0, 0, 1, $ff
DIRY:   .byte 1, $ff, 0, 0
PERIOD: .byte 0
CNT4:   .word 0
CNT5:   .word 0
MOVED:  .byte 0
GX:     .byte 0
GY:     .byte 0
ACT:    .byte 0
WKQ:    .fill 4
RADIUS: .byte 0
SDX:    .byte 0
SDY:    .byte 0
TDX:    .byte 0
TDY:    .byte 0
SNX:    .byte 0
SNY:    .byte 0
SVQ:    .fill 4

; ---- hearing (the IIgs's senses.s, b1110): GAME.DAT's "hear" - a count, then (name, flags) - flags $8000 blind, $4000 noisy gear,
; the rest how far in squares ----
; Q32's name: HRS its squares (0 deaf), HRF its flags' high byte
hearof: jsr hrload
        ldz #C_NAME
        lda [Q32],z
        sta HRA
        inz
        lda [Q32],z
        sta HRA+1
        jmp hrfind
; HRA = a name: HRS / HRF from the table (0 when not in it)
hrfind: lda #0
        sta HRS
        sta HRF
        ldx #0
.l:     cpx HRN4
        bcs .o
        lda HRTAB,x
        cmp HRA
        bne .n
        lda HRTAB+1,x
        cmp HRA+1
        bne .n
        lda HRTAB+2,x
        sta HRS
        lda HRTAB+3,x
        sta HRF
        and #$3f                ; (more than 255: 255)
        beq .o
        lda #$ff
        sta HRS
.o:     rts
.n:     inx
        inx
        inx
        inx
        bra .l
hrload: lda HRN4
        cmp #$ff
        bne .o
        lda #M_HEAR
        jsr part
        ldz #0
        lda [P32],z
        cmp #33
        bcc .c
        lda #32
.c:     asl a
        asl a
        sta HRN4
        ldx #0
        ldz #2
.l:     cpx HRN4
        bcs .o
        lda [P32],z
        sta HRTAB,x
        inz
        inx
        bra .l
.o:     rts
; the party walked: NOISEON for 2 seconds (100 frames) after; the Avatar's noisy gear summed then (AVNOISE)
noiseturn:
        lda PX
        cmp NSX
        bne .m
        lda PY
        cmp NSY
        bne .m
        sec
        lda FRAMES
        sbc NSF
        tax
        lda FRAMES+1
        sbc NSF+1
        bne .q
        cpx #100
        bcc .o
.q:     lda #0
        sta NOISEON
.o:     rts
.m:     lda PX
        sta NSX
        lda PY
        sta NSY
        lda FRAMES
        sta NSF
        lda FRAMES+1
        sta NSF+1
        lda #1
        sta NOISEON
        lda #0                  ; the Avatar's worn and held things with Noise
        sta AVNOISE
        lda HRN4
        beq .o
        ldx #3
.p:     lda OBJS,x
        sta S32,x
        dex
        bpl .p
        lda OBJN
        sta NSC
        lda OBJN+1
        sta NSC+1
.l:     lda NSC
        ora NSC+1
        beq .o
        ldz #6                  ; carried, not inside, worn (a slot)
        lda [S32],z
        and #64+32
        cmp #64
        bne .n
        inz
        lda [S32],z
        and #1
        bne .n
        lda [S32],z
        and #$f0
        beq .n
        ldz #14
        lda [S32],z
        inz
        and [S32],z
        cmp #$ff
        bne .n
        ldz #8
        lda [S32],z
        sta HRA
        inz
        lda [S32],z
        sta HRA+1
        jsr hrfind
        lda HRF
        and #$40
        beq .n
        clc
        lda AVNOISE
        adc HRS
        bcc .s
        lda #$ff
.s:     sta AVNOISE
.n:     clc
        lda S32
        adc #16
        sta S32
        bcc .d
        inc S32+1
        bne .d
        inc S32+2
.d:     lda NSC
        bne .d1
        dec NSC+1
.d1:    dec NSC
        bra .l
HRN4:   .byte $ff
HRTAB:  .fill 128
HRA:    .word 0
HRS:    .byte 0
HRF:    .byte 0
NOISEON: .byte 0
AVNOISE: .byte 0
NSX:    .byte $ff
NSY:    .byte $ff
NSF:    .word 0
NSC:    .word 0

; ---- theft (b1144 - overlay 62 thpost) ----
thfollows:
        ldx #3
.c:     lda WP,x
        sta FLF,x
        dex
        bpl .c
        jmp flfind
thhound:
        jsr thfollows
        bcs .o
        cpx #$ff
        beq .o
        lda WP
        sta FLTAB,x
        lda WP+1
        sta FLTAB+1,x
        lda WP+2
        sta FLTAB+2,x
        lda WP+3
        sta FLTAB+3,x
        lda #<AVREC
        sta FLTAB+4,x
        lda #>AVREC
        sta FLTAB+5,x
        lda #0
        sta FLTAB+6,x
        sta FLTAB+7,x
.o:     rts

; Q32 afraid (overlay 20 +24)? Its scream the first time (overlay 62), a step the other way from the Avatar. Carry set: its turn.
fearrun:
        lda #0
        sta FTMOVED
        ldx #3
.s:     lda WP,x
        sta FRWP,x
        lda Q32,x
        sta WP,x
        dex
        bpl .s
        lda #<(OV+24)
        sta OVTGT
        lda #>(OV+24)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #20
        jsr ovcall
        php
        ldx #3
.r:     lda FRWP,x
        sta WP,x
        dex
        bpl .r
        plp
        bcs .af
        rts
.af:    lda #<(OV+12)           ; its scream, the first time it runs
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #62
        jsr ovcall
        ldz #0                  ; the goal: the other way from the Avatar
        lda [Q32],z
        asl a
        sec
        sbc PX
        sta GX
        ldz #2
        lda [Q32],z
        asl a
        sec
        sbc PY
        sta GY
        jsr steptogoal
        bcc .st
        inc FTMOVED
.st:    sec
        rts
FRWP:   .fill 4
