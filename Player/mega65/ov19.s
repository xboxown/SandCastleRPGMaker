; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 19 - what an event has a character do (the IIgs's acts.s - Windows'
; action chains, Exult's set_action_sequence): op 45 ACT who (4) what (1) a b c (words) - 12 bytes: 0 Walk To Location, 1 Turn
; To Face, 2 Pickup Item, 3 Drop Item, 4 Open Door, 5 Sit, 6 Stand, 7 Attack (the Avatar), 8 Change Pose (Sleeping). Each
; carried out on the spot, the view drawn as it goes: a walk steps till it is there (or blocked three times), a pickup or a
; door walks up to it first. b973. (9-12 - pets' Call, Order, Sniff: with the pets' port.)
C_SITBITS = 50
        jmp t_act               ; +0 op 45

t_act:  lda #1                  ; Last command succeeded: so, unless it fails
        sta LASTOK
        jsr readwho
        ldz #5
        lda [TALKW],z
        sta ACWHAT
        ldz #6
        jsr tword
        sta ACA
        stx ACA+1
        ldz #8
        jsr tword
        sta ACB
        stx ACB+1
        lda #12
        sta ACLEN
        lda ACWHAT
        cmp #11
        bcc .ln
        lda #20                 ; (Sniff And Lead: 20 bytes)
        sta ACLEN
.ln:    jsr whorec
        bcs .done
        lda ACWHAT
        cmp #9
        bcs .done
        asl a
        tax
        lda ACJUMP,x
        sta .j+1
        lda ACJUMP+1,x
        sta .j+2
.j:     jsr $ffff
.done:  jsr drawview
        lda ACLEN
        jsr tpcadd
        jmp runtalk
ACJUMP: .word acwalk, acface, acpickup, acdrop, acdoor, acsit, acstand, acattack, acsleep

; ---- walking: to ACA, ACB (acbeside: next to it); blocked three times or 80 steps - given up ----
acwalk: lda #0
        sta ACNEAR
        bra acgo
acbeside:
        lda #1
        sta ACNEAR
acgo:   lda #0
        sta ACSTUCK
        lda #80
        sta ACLEFT
.l:     jsr acwhere
        lda ACX
        sec
        sbc ACA
        jsr absa
        sta T5
        lda ACY
        sec
        sbc ACB
        jsr absa
        cmp T5
        bcs .m
        lda T5
.m:     cmp ACNEAR
        beq .o
        bcc .o
        dec ACLEFT
        beq .o
        jsr acstep
        bcs .moved
        inc ACSTUCK
        lda ACSTUCK
        cmp #3
        bcc .l
        lda #0                  ; stuck: not there - failed
        sta LASTOK
        bra .o
.moved: lda #0
        sta ACSTUCK
        jsr drawview
        lda #6                  ; a step's ticks
        sta ACW
.t:     jsr tick
        dec ACW
        bne .t
        bra .l
.o:     rts
; ACX, ACY: where WP is (the Avatar: PX, PY)
acwhere:
        jsr wpisav
        bcc .r
        lda PX
        sta ACX
        lda PY
        sta ACY
        rts
.r:     ldz #0
        lda [WP],z
        sta ACX
        ldz #2
        lda [WP],z
        sta ACY
        rts
; one step of WP toward ACA, ACB - carry set if it moved: the Avatar straight, else one way or the other; anyone else
; through overlay 12 (steptogoal)
acstep: jsr wpisav
        bcs .av
        ldx #3
.c:     lda WP,x
        sta DROPREC,x
        dex
        bpl .c
        lda ACA
        sta ACTGX
        lda ACB
        sta ACTGY
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #12
        jmp ovcall
.av:    lda ACA
        sec
        sbc PX
        jsr sign
        sta SDX
        lda ACB
        sec
        sbc PY
        jsr sign
        sta SDY
        jsr .try
        bcs .ok
        lda SDY
        pha
        lda #0
        sta SDY
        jsr .try
        pla
        bcs .ok
        sta SDY
        lda #0
        sta SDX
        jmp .try
.ok:    rts
.try:   lda SDX
        ora SDY
        beq .f
        clc
        lda PX
        adc SDX
        sta NX
        clc
        lda PY
        adc SDY
        sta NY
        jsr mayenter
        bcc .f
        lda PX
        sta OLDX
        lda PY
        sta OLDY
        lda NX
        sta PX
        lda NY
        sta PY
        sec
        rts
.f:     clc
        rts

; Turn To Face: ACA 0 south, 1 north, 2 east, 3 west; $FFFF towards the Avatar
acface: lda ACA
        and ACA+1
        cmp #$ff
        bne .set
        jsr acwhere
        lda PX
        sec
        sbc ACX
        sta T5
        lda PY
        sec
        sbc ACY
        sta T6
        lda T5
        jsr absa
        sta ACX
        lda T6
        jsr absa
        cmp ACX
        bcs .ud
        lda T5
        bmi .w
        lda #2
        bra .set
.w:     lda #3
        bra .set
.ud:    lda T6
        bmi .n
        lda #0
        bra .set
.n:     lda #1
.set:   and #3
        sta ACA
        jsr wpisav
        bcc .rec
        lda ACA
        sta FACING
        rts
.rec:   ldz #8
        lda ACA
        sta [WP],z
        rts

; ACCODE = WP's owner code (the Avatar $FFFF, else $8000 | map x 64 | place)
accode: jsr wpisav
        bcc .m
        lda #$ff
        sta ACCODE
        sta ACCODE+1
        rts
.m:     sec
        lda WP
        sbc CHRS
        sta T3
        lda WP+1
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
        sta ACCODE
        lda CURMAP
        lsr a
        lsr a
        ora #$80
        sta ACCODE+1
        rts

; Pickup Item: up to ACA, ACB; the thing on top there that can be taken - carried, its owner's
acpickup:
        jsr acbeside
        jsr accode
        lda #0
        sta ACFOUND
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .d
        jsr onmapq
        bcc .n
        jsr atab
        bcc .n
        ldz #6
        lda [Q32],z
        and #2
        beq .n
        ldx #3                  ; the last one there: on top
.k:     lda Q32,x
        sta ACP,x
        dex
        bpl .k
        inc ACFOUND
.n:     jsr objs1
        bra .l
.d:     lda ACFOUND
        beq .o
        ldx #3
.r:     lda ACP,x
        sta Q32,x
        dex
        bpl .r
        ldz #6
        lda [Q32],z
        ora #64
        sta [Q32],z
        inz
        lda [Q32],z
        and #$0e
        sta [Q32],z
        ldz #14
        lda ACCODE
        sta [Q32],z
        inz
        lda ACCODE+1
        sta [Q32],z
        jsr gridagain
.o:     rts

; Drop Item: the first thing named ACA that WP carries - down where WP stands
acdrop: jsr accode
        jsr acwhere
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .o
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        ldz #14
        lda [Q32],z
        cmp ACCODE
        bne .n
        inz
        lda [Q32],z
        cmp ACCODE+1
        bne .n
        ldz #8
        lda [Q32],z
        cmp ACA
        bne .n
        inz
        lda [Q32],z
        cmp ACA+1
        bne .n
        ldz #0                  ; at its feet, on this map
        lda ACX
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        inz
        lda ACY
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        ldz #6
        lda [Q32],z
        and #$ff-64
        sta [Q32],z
        inz
        lda [Q32],z
        and #$0e
        ora CURBITS
        sta [Q32],z
        ldz #14
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
        jmp gridagain
.n:     jsr objs1
        lbra .l
.o:     rts

; Open Door: up to ACA, ACB; the door there (shut, not locked) opens - its looks swap, it stops walkers no more
acdoor: jsr acbeside
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .o
        jsr onmapq
        bcc .n
        jsr atab
        bcc .n
        ldz #6
        lda [Q32],z
        and #4+8+16
        cmp #4
        bne .n
        lda [Q32],z             ; open: its looks swap
        eor #16+1
        sta [Q32],z
        ldz #4
        lda [Q32],z
        sta T3
        inz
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
        inz
        lda T4
        sta [Q32],z
        rts
.n:     jsr objs1
        bra .l
.o:     rts

; Sit: to ACA, ACB ($FFFF: where it is) - sits there (its schedule word's $80, the spot)
acsit:  lda ACA
        and ACA+1
        cmp #$ff
        beq .here
        jsr acwalk
.here:  jsr wpisav
        bcs .o
        jsr acwhere
        ldz #50
        lda [WP],z
        ora #$80
        sta [WP],z
        ldz #52
        lda ACX
        sta [WP],z
        ldz #54
        lda ACY
        sta [WP],z
.o:     rts
; Stand: up again, awake
acstand:
        jsr wpisav
        bcs .o
        ldz #50
        lda [WP],z
        and #$7f
        sta [WP],z
        ldz #6
        lda [WP],z
        and #$ef
        sta [WP],z
.o:     rts
; Attack: it turns on the Avatar (hostile, awake)
acattack:
        jsr wpisav
        bcs .o
        ldz #6
        lda [WP],z
        ora #2
        and #$ef
        sta [WP],z
.o:     rts
; Change Pose Sleeping (ACA 1) / any other (0): asleep or awake
acsleep:
        jsr wpisav
        bcs .o
        ldz #6
        lda [WP],z
        and #$ef
        ldx ACA
        beq .s
        ora #16
.s:     sta [WP],z
.o:     rts

; carry set: Q32 at ACA, ACB
atab:   ldz #0
        lda [Q32],z
        cmp ACA
        bne .no
        ldz #2
        lda [Q32],z
        cmp ACB
        bne .no
        sec
        rts
.no:    clc
        rts
onmapq: ldz #6
        lda [Q32],z
        and #96
        bne .no
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .no
        sec
        rts
.no:    clc
        rts
objs0:  ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
objs1:  clc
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
gridagain:
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jmp ovcall
absa:   bpl .p
        eor #$ff
        clc
        adc #1
.p:     rts
sign:   cmp #0
        beq .z
        bmi .m
        lda #1
        rts
.m:     lda #$ff
.z:     rts
ACWHAT: .byte 0
ACA:    .word 0
ACB:    .word 0
ACLEN:  .byte 12
ACNEAR: .byte 0
ACSTUCK: .byte 0
ACLEFT: .byte 0
ACW:    .byte 0
ACX:    .byte 0
ACY:    .byte 0
ACCODE: .word 0
ACFOUND: .byte 0
ACP:    .fill 4
SDX:    .byte 0
SDY:    .byte 0
