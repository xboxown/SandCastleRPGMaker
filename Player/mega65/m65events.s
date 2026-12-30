; Sandcastle RPG Maker - MEGA65 Ultima 6 player: map events (the IIgs's events.s). A map's events (GAME.DAT: how many, then each
; x, y, its triggers' bits, its code's length, its code - AppleIIgsMap.WriteEvents): a queue of triggers (at most 8: trigger,
; cell - QALL every event), each event whose cell and trigger bit match runs its code (m65talk.s: its pages' TRIG / ITEM / HIT).
T_ENTER = 1
T_STAY  = 2
T_EXIT  = 3
T_USE   = 4
T_ARRIVE = 5
T_HAVE  = 6
T_DROP  = 7
T_PICK  = 8
M_EVENTS = 14
EVW    = $d4                    ; the event being looked at ([EVW],z)

; the first map's events: EVPTR, EVCOUNT
eventsinit:
        lda #M_EVENTS
        jsr part
        jsr countat
        sta EVCOUNT
        stx EVCOUNT+1
        jsr skip2
        ldx #3
.p:     lda P32,x
        sta EVPTR,x
        dex
        bpl .p
        lda #0
        sta QN
        sta EVRUN
        sta MODE
        sta KGN                 ; the fuses burning on the map left behind (keg.s)
        lda #1                  ; its eggs looked at afresh (overlay 45 - eggs.s EggsArrive)
        sta EGNEW
        lda KITN                ; its Object Kits' events where their bodies lie (overlay 46 - kit.s KitEvSync)
        beq .nk
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #46
        jsr ovcall
.nk:
        rts

; A = trigger, X, Y = the cell (QEALL set: every event)
queueevent:
        pha
        lda QN
        cmp #8
        bcs .full
        tax
        pla
        sta QT,x
        lda QEX
        sta QX,x
        lda QEY
        sta QY,x
        lda QEALL
        sta QALL,x
        inc QN
        lda #0
        sta QEALL
        rts
.full:  pla
        lda #0
        sta QEALL
        rts

; the Avatar stepped from (OLDX, OLDY) onto (PX, PY): stepped off there, onto here (events.s SteppedEvents)
steppedevents:
        lda FLOORON             ; tiles, traps, fires (overlay 44 - floor.s FloorAvatarStep)
        beq .nf
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #44
        jsr ovcall
.nf:    lda OLDX
        sta QEX
        lda OLDY
        sta QEY
        lda #T_EXIT
        jsr queueevent
        lda PX
        sta QEX
        lda PY
        sta QEY
        lda #T_ENTER
        jsr queueevent
        jmp runqueue

; on the map: its Always events (events.s ArriveEvents)
arriveevents:
        lda #1
        sta QEALL
        lda #T_ARRIVE
        jsr queueevent
        jmp runqueue

; the queue's next trigger: the next event it runs (events.s RunQueue)
runqueue:
        lda EVRUN
        bne .out
        lda MODE
        bne .out
.next:  lda QN
        cmp #9                  ; (a count past the queue's 8: none)
        bcc .qok
        lda #0
        sta QN
.qok:   lda QN
        bne .scan
.out:   rts
.scan:  lda QALL                ; a character's or thing's own event: its code at once (m65own.s)
        cmp #2
        bne .map
        jmp runown
.map:   lda #0                  ; (a map event - b1115)
        sta RUNISOWN
        lda EVSCAN              ; (the scan's place kept between runs of this trigger)
        ora EVSCAN+1
        bne .w
        ldx #3
.s0:    lda EVPTR,x
        sta EVWALK,x
        dex
        bpl .s0
.w:     lda EVSCAN+1            ; past the last event: this trigger done
        cmp EVCOUNT+1
        bcc .look
        lbne .pop
        lda EVSCAN
        cmp EVCOUNT
        bcs .pop
.look:  ldx #3
.l0:    lda EVWALK,x
        sta EVW,x
        dex
        bpl .l0
        lda QALL                ; every event, or its cell
        bne .any
        ldz #0
        lda [EVW],z
        cmp QX
        bne .skip
        ldz #2
        lda [EVW],z
        cmp QY
        bne .skip
.any:   ldx QT                  ; its trigger's bit
        lda BITLO,x
        ldz #4
        and [EVW],z
        bne .run
        lda BITHI,x
        ldz #5
        and [EVW],z
        beq .skip
.run:   jsr advance1            ; (the scan goes on after it next time)
        clc                     ; its code: the record + 8
        lda EVW
        adc #8
        sta TALKP
        lda EVW+1
        adc #0
        sta TALKP+1
        lda EVW+2
        adc #0
        sta TALKP+2
        lda EVW+3
        sta TALKP+3
        lda QT
        sta CURTRIG
        lda #0
        sta EVHIT
        sta TPC
        sta TPC+1
        lda #1
        sta EVRUN
        lda #3
        sta MODE
        jmp runtalk
.skip:  jsr advance1
        jmp .w
.pop:   ldx #0                  ; this trigger done: the next one
.sh:    lda QT+1,x
        sta QT,x
        lda QX+1,x
        sta QX,x
        lda QY+1,x
        sta QY,x
        lda QALL+1,x
        sta QALL,x
        inx
        cpx #7
        bne .sh
        lda #0                  ; (the last slot emptied; the count never below 0 - b1057: it wrapped to 255 and stale
        sta QALL+7              ; entries ran again - the cannon's Use page after it was loaded: "empty")
        sta QT+7
        lda QN
        beq .qz
        dec QN
.qz:
        lda #0
        sta EVSCAN
        sta EVSCAN+1
        jmp .next
; EVWALK on to the next event (its code's length + 8), EVSCAN + 1
advance1:
        ldz #6
        lda [EVW],z
        clc
        adc #8
        sta T3
        ldz #7
        lda [EVW],z
        adc #0
        sta T4
        clc
        lda EVWALK
        adc T3
        sta EVWALK
        lda EVWALK+1
        adc T4
        sta EVWALK+1
        bcc .a
        inc EVWALK+2
        bne .a
        inc EVWALK+3
.a:     inc EVSCAN
        bne .x
        inc EVSCAN+1
.x:     rts

; an event's code over: the prompt if it did something, then the queue goes on (events.s EndEvent)
endevent:
        lda #0
        sta EVRUN
        sta MODE
        lda AVDEAD              ; (b1073: the Avatar died in it - the cannon: dead stays dead, a key -> the title)
        beq .alive
        lda QN                  ; (b1125: his death events still queued: they run first - the core's deadwait after)
        bne .dq
        lda #7
        sta MODE
.dq:    rts
.alive:
        sta CINON               ; (Cinema Mode: till the event's code ends)
        lda INTROON             ; the title's event over: what Title Menu Action asked for (overlay 31)
        beq .ni
        lda #0
        sta INTROON
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #31
        jsr ovcall
        rts
.ni:
        lda EVHIT
        beq .q
        jsr promptline
.q:     jmp runqueue

EVPTR:  .fill 4
EVCOUNT: .word 0
EVWALK: .fill 4
EVSCAN: .word 0
EVRUN:  .byte 0
EVHIT:  .byte 0
CURTRIG: .byte 0
MODE:   .byte 0                 ; 0 walking, 2 typing a reply, 3 an event / a talk running
QN:     .byte 0
QT:     .fill 8
QX:     .fill 8
QY:     .fill 8
QALL:   .fill 8
QEX:    .byte 0
QEY:    .byte 0
QEALL:  .byte 0
OLDX:   .byte 0
OLDY:   .byte 0
BITLO:  .byte 1,2,4,8,16,32,64,128,0,0,0,0,0,0,0,0
BITHI:  .byte 0,0,0,0,0,0,0,0,1,2,4,8,16,32,64,128
