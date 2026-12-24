; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 19 - what an event has a character do (the IIgs's acts.s - Windows'
; action chains, Exult's set_action_sequence): op 45 ACT who (4) what (1) a b c (words) - 12 bytes: 0 Walk To Location, 1 Turn
; To Face, 2 Pickup Item, 3 Drop Item, 4 Open Door, 5 Sit, 6 Stand, 7 Attack (the Avatar), 8 Change Pose (Sleeping). Each
; carried out on the spot, the view drawn as it goes: a walk steps till it is there (or blocked three times), a pickup or a
; door walks up to it first. b973. (9-12 - pets' Call, Order, Sniff: with the pets' port.)
C_SITBITS = 50
        jmp t_act               ; +0 op 45
        jmp walkbeside          ; +3 WP walks up beside NX, NY (Attack Object, Picklock, Take From Container, Sleep On Bed)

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
        sta ACA0                ; (as it came: pets' order / follows, the thing's name)
        stx ACA0+1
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
        ldz #10
        jsr tword
        sta ACC
        stx ACC+1
        lda ACWHAT
        cmp #13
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
ACJUMP: .word acwalk, acface, acpickup, acdrop, acdoor, acsit, acstand, acattack, acsleep, accall, acorder, acsniff, acsniff

; ---- pets (the IIgs's pets.s - U6GameWindow.Pets.cs): a creature that follows the Avatar without joining (its behaviour 3 -
; overlay 12), told what to do. b1013. ----
C_BEHAV = 44
; 9 Call Character (a: 1 it follows after): off the screen it is put at the view's edge on its side, then it walks up
accall: jsr wpisav
        bcc .c
        rts
.c:     jsr acwhere
        lda VCL                 ; on the screen: within half the view of the Avatar
        lsr a
        sta T6
        lda ACX
        sec
        sbc PX
        sta T3
        jsr absa
        cmp T6
        bcs .off
        lda VRL
        lsr a
        sta T7
        lda ACY
        sec
        sbc PY
        jsr absa
        cmp T7
        bcc .walk
.off:   lda VRL
        lsr a
        sta T7
        lda T3                  ; at the view's edge, on its side
        jsr sign
        sta T4
        lda ACY
        sec
        sbc PY
        jsr sign
        sta T5
        ora T4
        bne .e
        lda #1
        sta T4
.e:     lda T6
        sec
        sbc #1
        ldx T4
        jsr times
        clc
        adc PX
        ldz #0
        sta [WP],z
        lda T7
        sec
        sbc #1
        ldx T5
        jsr times
        clc
        adc PY
        ldz #2
        sta [WP],z
        jsr drawview
.walk:  lda PX
        sta ACA
        lda PY
        sta ACB
        jsr acbeside
        lda ACA0                ; it follows from now on
        beq .o
        ldz #C_BEHAV
        lda #3
        sta [WP],z
.o:     rts
; A x X (X -1, 0 or 1)
times:  cpx #0
        beq .z
        cpx #1
        beq .r
        eor #$ff
        clc
        adc #1
.r:     rts
.z:     lda #0
        rts
; 10 Order On A Target (a: 0 attack, 1 fetch, 2 go to; c: the prompt's name): the map's cursor - the player picks someone or
; something (Esc: no order) - it goes there and attacks it (blows till it is dead), takes it, or just goes
acorder:
        jsr wpisav
        bcc .c
        rts
.c:     ldx #3                  ; (the pet kept)
.k:     lda WP,x
        sta PTP,x
        dex
        bpl .k
        lda ACC+1               ; its prompt
        cmp #$ff
        beq .np
        lda ACC
        ldx ACC+1
        ldy #1
        jsr strof
        lda TXTCOL
        jsr setcolor
        jsr printword
        jsr newline
.np:    lda #0
        sta PTPICK
        lda MODE
        sta PTMODE
        lda #11                 ; the map's cursor (overlay 6), its keys here till picked or Esc
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #6
        jsr ovcall
.l:     jsr getkey
        beq .l
        sta OVA
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #6
        jsr ovcall
        lda MODE
        cmp #4
        beq .l
        lda PTMODE              ; (the event goes on)
        sta MODE
        ldx #3
.r:     lda PTP,x
        sta WP,x
        dex
        bpl .r
        lda PTPICK
        bne .go
        rts
.go:    lda NX                  ; the picked cell
        sta ACA
        lda NY
        sta ACB
        lda ACA0
        beq .atk
        cmp #1
        bne .to
        jmp acpickup            ; fetch
.to:    jmp acbeside            ; go to
.atk:   lda PTKIND              ; attack a character: up to it, blows till it is dead (20 at most)
        cmp #2
        bne .to
        jsr acbeside
        lda #20
        sta PTBLOWS
.b:     ldx #3
.s:     lda PTP,x
        sta ATKP,x
        lda DROPREC,x
        sta DEFP,x
        sta DF32,x
        dex
        bpl .s
        ldz #6
        lda [DF32],z
        and #4
        bne .o
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #7
        jsr ovcall
        jsr drawview
        ldx #20
.w:     jsr tick
        dex
        bne .w
        dec PTBLOWS
        bne .b
.o:     ldx #3
.r2:    lda PTP,x
        sta WP,x
        dex
        bpl .r2
        rts
; 11 / 12 Sniff And Lead (pets.s Lead - U6GameWindow.Pets.cs): to a character (a its map, b its place in that map's) or the nearest
; thing named a lying on this map - each quarter second the creature finds the scent and steps toward it; the Avatar more than
; c's low byte (2 at least) cells behind: it stops in its Sniffing look (the 4 words after c, by its facing) and waits; there
; (within 1), the scent cold, or c's high byte seconds (5 at least) gone: done. Meanwhile the arrows walk the Avatar.
acsniff:
        jsr wpisav              ; (the Avatar leads no one)
        bcc .go
        rts
.go:    ldx #3
.p:     lda WP,x
        sta LDP,x
        dex
        bpl .p
        lda ACWHAT
        cmp #12
        beq .thing
        lda ACA0                ; a character: on this map
        cmp CURMAP
        bne .no
        lda ACB+1
        bne .no
        lda ACB
        cmp CHRN
        bcs .no
        sta T3                  ; CHRS + b x 64
        lda #0
        sta T4
        ldx #6
.m:     asl T3
        rol T4
        dex
        bne .m
        clc
        lda CHRS
        adc T3
        sta LDC
        lda CHRS+1
        adc T4
        sta LDC+1
        lda CHRS+2
        adc #0
        sta LDC+2
        lda CHRS+3
        sta LDC+3
        lda #0
        sta LDKIND
        bra .set
.no:    rts
.thing: lda #1
        sta LDKIND
.set:   ldz #C_BEHAV            ; (not following while it leads)
        lda [WP],z
        sta LDBEH
        lda #0
        sta [WP],z
        lda ACC                 ; waits at this many behind
        cmp #2
        bcs .wc
        lda #2
.wc:    sta LDWAIT
        lda ACC+1               ; gives up after so many seconds: frames (50 a second)
        cmp #5
        bcs .gs
        lda #5
.gs:    sta T3
        lda #0
        sta LDGIVE
        sta LDGIVE+1
        ldx #50
.gm:    clc
        lda LDGIVE
        adc T3
        sta LDGIVE
        bcc .gn
        inc LDGIVE+1
.gn:    dex
        bne .gm
        ldz #12                 ; its sniffing looks
        ldx #0
.sl:    lda [TALKW],z
        sta LDSNIFF,x
        inz
        inx
        cpx #8
        bne .sl
        ldz #4                  ; its own look
        lda [WP],z
        sta LDOWN
        inz
        lda [WP],z
        sta LDOWN+1
        lda #0
        sta LDPOSED
        lda FRAMES
        sta LDT0
        sta LDTHINK
        lda FRAMES+1
        sta LDT0+1
        sta LDTHINK+1
.l:     jsr tick
        jsr ldkeys              ; the player walks the Avatar meanwhile
        sec                     ; given up?
        lda FRAMES
        sbc LDT0
        sta T3
        lda FRAMES+1
        sbc LDT0+1
        cmp LDGIVE+1
        bcc .t
        lbne .end
        lda T3
        cmp LDGIVE
        lbcs .end
.t:     sec                     ; a think each quarter second
        lda FRAMES
        sbc LDTHINK
        lda FRAMES+1
        sbc LDTHINK+1
        bmi .l
        clc
        lda FRAMES
        adc #12
        sta LDTHINK
        lda FRAMES+1
        adc #0
        sta LDTHINK+1
        jsr ldwp
        jsr scent               ; ACA, ACB: where the scent is
        lbcc .end
        jsr ldwp
        jsr acwhere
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
        bcs .m1
        lda T5
.m1:    cmp #2
        bcc .end                ; there
        lda ACX                 ; the Avatar fallen behind: it stops, sniffs and waits
        sec
        sbc PX
        jsr absa
        sta T5
        lda ACY
        sec
        sbc PY
        jsr absa
        cmp T5
        bcs .m2
        lda T5
.m2:    cmp LDWAIT
        beq .near
        bcc .near
        lda LDPOSED
        bne .l2
        lda #1
        sta LDPOSED
        jsr ldwp
        ldz #8                  ; its sniffing look, the way it faces
        lda [WP],z
        and #3
        asl a
        tax
        lda LDSNIFF+1,x
        cmp #$ff
        beq .l2
        ldz #5
        sta [WP],z
        dez
        lda LDSNIFF,x
        sta [WP],z
        jsr drawview
.l2:    jmp .l
.near:  jsr unpose              ; on again
        jsr ldwp
        jsr acstep
        jsr drawview
        jmp .l
.end:   jsr unpose
        jsr ldwp
        ldz #C_BEHAV
        lda LDBEH
        sta [WP],z
        rts
ldwp:   ldx #3
.p:     lda LDP,x
        sta WP,x
        dex
        bpl .p
        rts
; its own look again
unpose: lda LDPOSED
        beq .o
        lda #0
        sta LDPOSED
        jsr ldwp
        ldz #4
        lda LDOWN
        sta [WP],z
        inz
        lda LDOWN+1
        sta [WP],z
        jsr drawview
.o:     rts
; an arrow pressed while it leads: the Avatar a step that way (where he may go), the party behind
ldkeys: jsr getkey
        bne .k
        rts
.k:     ldx PX
        ldy PY
        cmp #145
        bne .k1
        dey
        bra .try
.k1:    cmp #17
        bne .k2
        iny
        bra .try
.k2:    cmp #29
        bne .k3
        inx
        bra .try
.k3:    cmp #157
        bne .o
        dex
.try:   stx NX
        sty NY
        jsr mayenter
        bcc .o
        lda PX
        sta OLDX
        lda PY
        sta OLDY
        lda NX
        sta PX
        lda NY
        sta PY
        jsr followparty
        jsr drawview
.o:     rts
; where the scent leads now (ACA, ACB); carry clear: nowhere (the one dead, no such thing lying here)
scent:  lda LDKIND
        bne .obj
        ldx #3
.c:     lda LDC,x
        sta Q32,x
        dex
        bpl .c
        ldz #6
        lda [Q32],z
        and #4
        bne .no
        ldz #0
        lda [Q32],z
        sta ACA
        ldz #2
        lda [Q32],z
        sta ACB
        lda #0
        sta ACA+1
        sta ACB+1
        sec
        rts
.no:    clc
        rts
.obj:   jsr acwhere             ; the nearest thing named a on this map
        jsr objs0
        lda #$ff
        sta PTBEST
.l:     lda CNT
        ora CNT+1
        beq .d
        ldz #8
        lda [Q32],z
        cmp ACA0
        bne .n
        inz
        lda [Q32],z
        cmp ACA0+1
        bne .n
        jsr onmapq
        bcc .n
        ldz #0
        lda [Q32],z
        sec
        sbc ACX
        jsr absa
        sta T3
        ldz #2
        lda [Q32],z
        sec
        sbc ACY
        jsr absa
        clc
        adc T3
        bcs .n
        cmp PTBEST
        bcs .n
        sta PTBEST
        ldz #0
        lda [Q32],z
        sta PTX
        ldz #2
        lda [Q32],z
        sta PTY
.n:     jsr objs1
        bra .l
.d:     lda PTBEST
        cmp #$ff
        beq .no
        lda PTX
        sta ACA
        lda PTY
        sta ACB
        lda #0
        sta ACA+1
        sta ACB+1
        sec
        rts
LDP:    .fill 4
LDC:    .fill 4
LDKIND: .byte 0
LDBEH:  .byte 0
LDWAIT: .byte 0
LDGIVE: .word 0
LDSNIFF: .fill 8
LDOWN:  .word 0
LDPOSED: .byte 0
LDT0:   .word 0
LDTHINK: .word 0
ACC:    .word 0
DF32  = $b8                     ; (DEFP's copy in zero page)
ACA0:   .word 0
PTP:    .fill 4
PTMODE: .byte 0
PTBLOWS: .byte 0
PTBEST: .byte 0
PTX:    .byte 0
PTY:    .byte 0

walkbeside:
        lda NX
        sta ACA
        lda NY
        sta ACB
        lda #0
        sta ACA+1
        sta ACB+1
        jmp acbeside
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
