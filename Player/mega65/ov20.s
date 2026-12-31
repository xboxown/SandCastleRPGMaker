; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 20 - ailments (the IIgs's ailments.s - U6GameWindow.Vitals.cs, from
; Exult's timers): poisoned - 0..2 hit points every 10-20 s, wearing off after 60-180 s; asleep 5-10 s; paralyzed, charmed,
; cursed 60-120 s; invisible, protected 60-80 s. Asleep / paralyzed don't act (flag 16); charmed foes don't fight. AILTAB:
; 10 of the ailing, 24 bytes each - who (4: its record), bits, then their times in half seconds: poison, poison's next,
; asleep, paralyzed, charmed, cursed, invisible, protected. b974. (Cursed -3 to hit / protected +3 defence, invisible unseen,
; fear's running, withstand death: with their ports.)
A_POISON = 1
A_SLEEP  = 2
A_PARA   = 4
A_CHARM  = 8
A_CURSE  = 16
A_INVIS  = 32
A_PROT   = 64
A_WASFOE = 128
W_YOUPOISONED  = 136
W_YOUCURSED    = 137
W_YOUPROTECTED = 138
W_YOUINVISIBLE = 139
T_AILMENT = 11
AIL_N = 10                      ; (10 x 24 = 240: an 8-bit index)
        jmp ailrun0             ; +0 every half second: the times, poison's hurts (and fear's - b1147)
        jmp t_ail               ; +3 op 28 AIL
        jmp ailspell            ; +6 a spell's effect EFK (kind) on WP: carry set if it was an ailment's
        jmp ailon               ; +9 WP gets ailment A (a trap's)
        jmp reveal              ; +12 no one invisible any more (Reveal - spells2.s EReveal)
        jmp ailclear            ; +15 WP's ailments all gone (Heal Fully - b1046)
        jmp plshown             ; +18 A = the ailment WP shows in the Party List (the oldest still on; 0 none - b1113)
        jmp ailsofwp            ; +21 A = WP's ailments' bits (overlay 60's Character Is - b1115)
        jmp afraid              ; +24 carry set: WP is afraid (Fear - it runs from the Avatar: b1147)

reveal: ldy #0
.l:     cpy #AIL_N*24
        bcs .o
        lda AILTAB+4,y
        and #$ff-A_INVIS
        sta AILTAB+4,y
        tya
        clc
        adc #24
        tay
        bra .l
.o:     rts

; Y = WP's place in AILTAB (carry set), else carry clear
ailfind:
        ldy #0
.l:     cpy #AIL_N*24
        bcs .no
        lda AILTAB+4,y
        beq .n
        lda AILTAB,y
        cmp WP
        bne .n
        lda AILTAB+1,y
        cmp WP+1
        bne .n
        lda AILTAB+2,y
        cmp WP+2
        beq .yes
.n:     tya
        clc
        adc #24
        tay
        bra .l
.no:    clc
        rts
.yes:   sec
        rts
; A = A + 0..X-1 (random)
between:
        sta T5
        dex
        stx EXC
        lda #0
        sta EXA
        sta EXA+1
        sta EXC+1
        jsr rand1
        clc
        lda EXA
        adc T5
        rts

; WP gets ailment A: its time, its effect. Carry clear if no room.
ailon:  sta ABIT
        jsr ailfind
        bcs .have
        ldy #0                  ; a free place
.f:     cpy #AIL_N*24
        bcs .full
        lda AILTAB+4,y
        beq .take
        tya
        clc
        adc #24
        tay
        bra .f
.full:  clc
        rts
.take:  ldx #0
.c:     lda WP,x
        sta AILTAB,y
        iny
        inx
        cpx #4
        bne .c
        dey
        dey
        dey
        dey
        lda #0
        sta AILTAB+4,y
.have:  sty AY
        jsr plqadd              ; the Party List's queue (b1113)
        ldy AY
        lda ABIT
        ora AILTAB+4,y
        sta AILTAB+4,y
        lda ABIT                ; its time
        cmp #A_POISON
        bne .s
        lda #W_POISONED         ; "Rat is poisoned!" (issues.odt 2026-12-29, b1089)
        jsr saywp
        ldy AY
        lda #120                ; 120..359 half seconds (stored 0..255: capped), the first hurt in 10
        ldx #135
        jsr between
        ldy AY
        sta AILTAB+6,y
        lda #10
        sta AILTAB+8,y
        bra .eff
.s:     cmp #A_SLEEP
        bne .p
        lda ESECS+1             ; its own seconds (a sleep potion of 60 s - issues.odt 2026-12-29, b1088), half seconds, at most 255
        bne .sm
        lda ESECS
        beq .sr
        cmp #128
        bcs .sm
        asl a
        bra .ss
.sm:    lda #255
        bra .ss
.sr:    lda #10
        ldx #10
        jsr between
.ss:    ldy AY
        sta AILTAB+10,y
        bra .eff
.p:     ldx #12                 ; paralyzed, charmed, cursed: 120..239; invisible, protected: 120..159
        cmp #A_PARA
        beq .long
        ldx #14
        cmp #A_CHARM
        beq .long
        ldx #16
        cmp #A_CURSE
        beq .long
        ldx #18
        cmp #A_INVIS
        beq .short
        ldx #20
.short: stx T6
        lda #120
        ldx #40
        bra .set
.long:  stx T6
        lda #120
        ldx #120
.set:   jsr between
        pha
        lda AY
        clc
        adc T6
        tay
        pla
        sta AILTAB,y
.eff:   lda ABIT                ; its own By Ailment event (not invisible, protected)
        and #A_INVIS+A_PROT
        bne .eff2
        jsr wpisav
        bcs .eff2
        lda #T_AILMENT
        jsr charevqueue
.eff2:  lda ABIT                ; asleep / paralyzed: still; charmed: not hostile now
        and #A_SLEEP+A_PARA
        beq .ch
        jsr wpisav
        bcc .np2
        lda ABIT                ; the Avatar asleep: lying in his Body look (AVSLP - the core draws it; issues.odt 2026-12-29, b1088)
        and #A_SLEEP
        beq .ch
        sta AVSLP
        bra .ch
.np2:
        ldz #6
        lda [WP],z
        ora #16
        sta [WP],z
        lda ABIT                ; asleep: lying in its Body look (overlay 7 +21 - the IIgs's lying sleepers, b1109)
        and #A_SLEEP
        beq .ch
        lda #21
        jsr ov7look
.ch:    lda ABIT
        cmp #A_CHARM
        bne .ok
        jsr wpisav
        bcs .ok
        ldz #6
        lda [WP],z
        and #2
        beq .ok
        lda [WP],z
        and #$fd
        sta [WP],z
        ldy AY
        lda AILTAB+4,y
        ora #A_WASFOE
        sta AILTAB+4,y
.ok:    sec
        rts

; every ailment of WP's gone (each as its own ending)
ailclear:
        lda #1
        sta ACB
.l:     jsr ailfind
        bcc .o
        lda AILTAB+4,y
        and ACB
        beq .n
        lda ACB
        jsr ailoff
.n:     asl ACB
        lda ACB
        cmp #A_WASFOE
        bcc .l
.o:     rts
ACB:    .byte 0
; WP loses ailment A
ailoff: sta ABIT
        pha                     ; (the Party List drawn again - b1113)
        lda #1
        sta PLDIRTY
        pla
        jsr ailfind
        bcc .out
        sty AY
        lda ABIT
        eor #$ff
        and AILTAB+4,y
        sta AILTAB+4,y
        jmp undo
.out:   rts
; ABIT ending for the one at AILTAB, AY: awake, hostile again if it was; nothing left - the place free
undo:   ldy AY
        ldx #0
.w:     lda AILTAB,y
        sta WP,x
        iny
        inx
        cpx #4
        bne .w
        lda ABIT                ; the poison over: "Rat feels the poison wear off." (b1089)
        cmp #A_POISON
        bne .unp
        lda #W_POISONGONE
        jsr saywp
.unp:
        ldy AY
        lda ABIT                ; the Avatar awake again: up (AVSLP - b1088)
        and #A_SLEEP
        beq .us
        jsr wpisav
        bcc .us
        lda #0
        sta AVSLP
.us:    ldy AY
        lda ABIT
        and #A_SLEEP+A_PARA
        beq .ch
        lda AILTAB+4,y
        and #A_SLEEP+A_PARA
        bne .ch
        jsr wpisav
        bcs .ch
        lda #24                 ; up again: its own look (overlay 7 +24 - b1109)
        jsr ov7look
        ldz #6
        lda [WP],z
        and #$ef
        sta [WP],z
.ch:    ldy AY
        lda ABIT
        cmp #A_CHARM
        bne .out
        lda AILTAB+4,y
        and #A_WASFOE
        beq .out
        lda AILTAB+4,y
        and #$7f
        sta AILTAB+4,y
        jsr wpisav
        bcs .out
        ldz #6
        lda [WP],z
        ora #2
        sta [WP],z
.out:   ldy AY
        lda AILTAB+4,y
        and #$7f
        bne .r
        lda #0
        sta AILTAB+4,y
.r:     rts

; every half second: the times, poison's hurts
ailrun: lda #0
        sta AY
.l:     ldy AY
        cpy #AIL_N*24
        bcc .one
        rts
.one:   lda AILTAB+4,y
        bne .some
        jmp .n
.some:  ldx #0
.w:     lda AILTAB,y
        sta WP,x
        iny
        inx
        cpx #4
        bne .w
        ldy AY
        lda AILTAB+4,y          ; poisoned: the next hurt
        and #A_POISON
        beq .tm
        lda AILTAB+8,y
        sec
        sbc #1
        sta AILTAB+8,y
        bne .tm
        lda #20                 ; again in 10-20 s
        ldx #20
        jsr between
        ldy AY
        sta AILTAB+8,y
        lda #0                  ; 0..2: a hurt if not 0
        ldx #3
        jsr between
        beq .tm
        sta OVA                 ; (overlay 7's hurt: told; it can kill)
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #7
        jsr ovcall
.tm:    ldx #0                  ; the times: poison 6, asleep 10, paralyzed 12, charmed 14, cursed 16, invisible 18, protected 20
        lda #A_POISON
        sta ABIT
.t:     ldy AY
        lda AILTAB+4,y
        and ABIT
        beq .tn
        lda TIMEOF,x
        clc
        adc AY
        tay
        lda AILTAB,y
        sec
        sbc #1
        sta AILTAB,y
        bne .tn
        phx
        ldy AY
        lda ABIT
        eor #$ff
        and AILTAB+4,y
        sta AILTAB+4,y
        jsr undo
        plx
.tn:    asl ABIT
        inx
        lda ABIT
        cmp #A_WASFOE
        bcc .t
.n:     lda AY
        clc
        adc #24
        sta AY
        jmp .l
TIMEOF: .byte 6, 10, 12, 14, 16, 18, 20

; AIL who bit on/off (7 bytes: Change State, Modify Ailments)
t_ail:  jsr readwho
        ldz #5
        lda [TALKW],z
        sta AGW
        ldz #6
        lda [TALKW],z
        sta AGO
        jsr whorec
        bcs .skip
        lda AGW
        ldx AGO
        beq .off
        jsr ailon
        bra .skip
.off:   jsr ailoff
.skip:  jsr drawview
        lda #7
        jsr tpcadd
        jmp runtalk

; a spell's effect EFK on WP (magic.s AilEffect): poison, cure, curse, remove curse, protection, invisibility, sleep,
; paralyze, awaken, cure paralysis, charm. Carry set if it was one of them.
ailspell:
        lda EFK
        cmp #3
        bne .k2
        lda #A_POISON
        jsr ailon               ; (says "... is poisoned!" itself - b1089)
        sec
        rts
.k2:    cmp #2
        bne .k8
        lda #A_POISON
        jmp offy
.k8:    cmp #8
        bne .k9
        lda #A_CURSE
        jsr ailon
        lda #W_YOUCURSED
        jmp said
.k9:    cmp #9
        bne .k10
        lda #A_CURSE
        jmp offy
.k10:   cmp #10
        bne .k11
        lda #A_PROT
        jsr ailon
        lda #W_YOUPROTECTED
        jmp said
.k11:   cmp #11
        bne .k4
        lda #A_INVIS
        jsr ailon
        lda #W_YOUINVISIBLE
        jmp said
.k4:    cmp #4
        bne .k6
        lda #A_SLEEP
        jsr ailon
        sec
        rts
.k6:    cmp #6
        bne .k5
        lda #A_PARA
        jsr ailon
        sec
        rts
.k5:    cmp #5
        bne .k7
        lda #A_SLEEP
        jmp offy
.k7:    cmp #7
        bne .k29
        lda #A_PARA
        jmp offy
.k29:   cmp #29
        bne .k30
        lda #A_CHARM
        jsr ailon
        sec
        rts
.k30:   cmp #30                 ; Fear (b1147 - the IIgs's A_FEAR): it runs from the Avatar for its seconds (else 30)
        bne .no
        jmp fearon
.no:    clc
        rts
offy:   jsr ailoff
        sec
        rts
; "You are ..." - the Avatar's only (a line of its own)
; word A told about WP, its name for {0} (b1089)
saywp:  pha
        ldz #14
        lda [WP],z
        pha
        inz
        lda [WP],z
        tax
        pla
        cmp #$ff
        bne .n
        cpx #$ff
        beq .x
.n:     ldy #1
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .c
        jsr newline
        pla
        ldx #0
        jsr format
        jmp newline
.x:     pla
        rts
W_POISONED = 141
W_POISONGONE = 142

said:   sta ASAID
        jsr wpisav
        bcc .o
        jsr newline
        lda ASAID
        ldx #0
        jsr printsaid
.o:     sec
        rts
ABIT:   .byte 0
AY:     .byte 0
AGW:    .byte 0
AGO:    .byte 0
ASAID:  .byte 0
AILTAB: .fill AIL_N*24
; overlay 7's entry A (+21 lying, +24 up) for WP (b1109)
ov7look:
        clc
        adc #<OV
        sta OVTGT
        lda #>OV
        adc #0
        sta OVTGT+1
        lda #7
        jmp ovcall

; ---- the Party List's queue (b1113, the IIgs's partylist.s PlQAdd / PlShown): each AILTAB entry's ailments in the order they came ----
; Y = the entry (AY), ABIT the new one (before it is set): the ones still on kept in order, the new one last
plqadd: lda #1
        sta PLDIRTY
        lda AILTAB+4,y
        sta PQF
        ldx #0
.cp:    lda AILQ,y
        sta PQT,x
        iny
        inx
        cpx #8
        bcc .cp
        ldy AY
        ldx #0
.k:     cpx #8
        bcs .ap
        lda PQT,x
        beq .nk
        and PQF
        beq .nk
        lda PQT,x
        cmp ABIT
        beq .nk
        sta AILQ,y
        iny
.nk:    inx
        bra .k
.ap:    lda ABIT
        sta AILQ,y
        iny
        tya
        sec
        sbc AY
        tax
.z:     cpx #8
        bcs .d
        lda #0
        sta AILQ,y
        iny
        inx
        bra .z
.d:     rts
; WP: A = the ailment it shows (the oldest still on), 0 none
plshown:
        jsr ailfind
        bcs .have
        lda #0
        rts
.have:  lda AILTAB+4,y
        and #127
        sta PQF
        beq .o
        ldx #0
.l:     lda AILQ,y
        beq .n
        and PQF
        bne .o
.n:     iny
        inx
        cpx #8
        bcc .l
        lda #1                  ; (none queued: the lowest one on)
.lo:    bit PQF
        bne .o
        asl a
        bra .lo
.o:     rts
PQF:    .byte 0
PQT:    .fill 8
AILQ:   .fill AIL_N*24
; WP: A = its ailments' bits (0 none)
ailsofwp:
        jsr ailfind
        bcs .h
        lda #0
        rts
.h:     lda AILTAB+4,y
        rts

; ---- Fear (b1147 - the IIgs's A_FEAR, Windows' Fear effect): 8 afraid at most, each its record and half seconds left ----
ailrun0:
        ldx #0
.l:     lda FEARTAB+4,x
        ora FEARTAB+5,x
        beq .n
        lda FEARTAB+4,x
        bne .d
        dec FEARTAB+5,x
.d:     dec FEARTAB+4,x
.n:     txa
        clc
        adc #6
        tax
        cpx #48
        bcc .l
        jmp ailrun
; WP afraid for ESECS seconds (0: 30)
fearon: jsr fearfind
        bcs .set
        ldx #0                  ; a free one (its time over)
.f:     lda FEARTAB+4,x
        ora FEARTAB+5,x
        beq .set
        txa
        clc
        adc #6
        tax
        cpx #48
        bcc .f
        ldx #0
.set:   lda WP
        sta FEARTAB,x
        lda WP+1
        sta FEARTAB+1,x
        lda WP+2
        sta FEARTAB+2,x
        lda WP+3
        sta FEARTAB+3,x
        lda ESECS
        ora ESECS+1
        bne .s
        lda #60
        sta FEARTAB+4,x
        lda #0
        sta FEARTAB+5,x
        sec
        rts
.s:     lda ESECS
        asl a
        sta FEARTAB+4,x
        lda ESECS+1
        rol a
        sta FEARTAB+5,x
        sec
        rts
; carry set, X its place: WP in the table
fearfind:
        ldx #0
.l:     lda FEARTAB,x
        cmp WP
        bne .n
        lda FEARTAB+1,x
        cmp WP+1
        bne .n
        lda FEARTAB+2,x
        cmp WP+2
        bne .n
        sec
        rts
.n:     txa
        clc
        adc #6
        tax
        cpx #48
        bcc .l
        clc
        rts
afraid: jsr fearfind
        bcc .o
        lda FEARTAB+4,x
        ora FEARTAB+5,x
        bne .y
        clc
        rts
.y:     sec
.o:     rts
FEARTAB: .fill 48
