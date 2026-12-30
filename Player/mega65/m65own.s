; Sandcastle RPG Maker - MEGA65 Ultima 6 player: characters' and objects' own events (the IIgs's ownev.s): their code is in
; GAME.DAT's Codes; the "charevents" table: a character's map, place, code; the "objevents" table: a thing's name, code.
; They go through the events' queue (QALL 2: QX, QY the code's number, QT the trigger). b931.
T_HIT   = 9
T_DEATH = 10
T_USED  = 12
T_USEON = 13

; A = trigger, X (low) Y (high) = a code's number: queued (an own event)
queueown:
        sta OQT
        stx OQX
        sty OQY
        ldx QN                  ; already waiting (the same trigger and code): not twice (b1059 - the cannon's load ran twice)
.dup:   dex
        bmi .new
        lda QT,x
        cmp OQT
        bne .dup
        lda QX,x
        cmp OQX
        bne .dup
        lda QY,x
        cmp OQY
        bne .dup
        rts
.new:   ldx QN
        cpx #8
        bcs .o
        lda OQT
        sta QT,x
        lda OQX
        sta QX,x
        lda OQY
        sta QY,x
        lda #2
        sta QALL,x
        inc QN
.o:     rts

; the thing (OEOBJ: its record) named OENAME: its own event for trigger A queued (SELFREC = it). Carry set if it has one.
objevqueue:
        sta OQT
        lda #M_OBJEVENTS
        jsr part
        jsr countat
        sta T6
        stx T7
        jsr skip2
.l:     lda T6
        ora T7
        beq .no
        ldz #0
        lda [P32],z
        cmp OENAME
        bne .n
        inz
        lda [P32],z
        cmp OENAME+1
        beq .got
.n:     clc
        lda P32
        adc #4
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     lda T6
        bne .d
        dec T7
.d:     dec T6
        bra .l
.no:    clc
        rts
.got:   ldx #3                  ; the thing whose event this is (Delete Object Self)
.s:     lda OEOBJ,x
        sta SELFREC,x
        dex
        bpl .s
        ldz #2
        lda [P32],z
        tax
        inz
        lda [P32],z
        tay
        lda OQT
        jsr queueown
        sec
        rts

; the character (WP: a map's record) - its own event for trigger A queued. Carry set if it has one.
charevqueue:
        sta OQT
        lda #0
        sta CEHI
        jsr wpisav
        bcc .chr
        lda #$ff                ; the Avatar: its own events under $FFFF $FFFF (Windows fires them too - b1125)
        sta CEHI
        sta CELO
        sta CEIL
        sta CEIH
        bra .find
.chr:   sec                     ; its place: (WP - CHRS) / 64
        lda WP
        sbc CHRS
        sta T3
        lda WP+1
        sbc CHRS+1
        sta T4
        lda WP+2
        sbc CHRS+2
        sta T5
        ldx #6
.dv:    lsr T5
        ror T4
        ror T3
        dex
        bne .dv
        lda T3                  ; (b1125: its own bytes - part uses T3, T4, T5)
        sta CEIL
        lda T4
        sta CEIH
        lda CURBITS             ; its map: this one
        lsr a
        lsr a
        lsr a
        lsr a
        sta CELO                ; (b1125: its own byte - part uses T5)
.find:  lda #M_CHAREVENTS
        jsr part
        jsr countat
        sta T6
        stx T7
        jsr skip2
.l:     lda T6
        ora T7
        beq .no
        ldz #0
        lda [P32],z
        cmp CELO
        bne .n
        inz
        lda [P32],z
        cmp CEHI
        bne .n
        inz
        lda [P32],z
        cmp CEIL
        bne .n
        inz
        lda [P32],z
        cmp CEIH
        beq .got
.n:     clc
        lda P32
        adc #6
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     lda T6
        bne .d
        dec T7
.d:     dec T6
        bra .l
.no:    clc
        rts
.got:   ldz #4
        lda [P32],z
        tax
        inz
        lda [P32],z
        tay
        lda OQT
        jsr queueown
        sec
        rts

; the queue's first entry is an own event: its code runs (the entry gone)
runown: lda #1                  ; (b1115: overlay 60's It Has A Thing On It - this thing's)
        sta RUNISOWN
        lda QT
        sta CURTRIG


        lda QX
        sta T3
        lda QY
        sta T4
        ldx #0                  ; the entry off the queue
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
        jsr codeat
        lda #0
        sta EVHIT
        sta TPC
        sta TPC+1
        lda #1
        sta EVRUN
        lda #3
        sta MODE
        jmp runtalk

; TALKP = code T3, T4 (GAME.DAT's Codes: how many, then each its length (2) and its code)
codeat: lda T3                  ; (kept apart: part uses the T's)
        sta CODEN
        lda T4
        sta CODEN+1
        lda #M_CODES
        jsr part
        jsr skip2
.w:     lda CODEN
        ora CODEN+1
        beq .got
        ldz #0                  ; on: + 2 + its length
        lda [P32],z
        clc
        adc #2
        sta T5
        inz
        lda [P32],z
        adc #0
        sta T6
        clc
        lda P32
        adc T5
        sta P32
        lda P32+1
        adc T6
        sta P32+1
        bcc .c
        inc P32+2
.c:     lda CODEN
        bne .d
        dec CODEN+1
.d:     dec CODEN
        bra .w
.got:   clc
        lda P32
        adc #2
        sta TALKP
        lda P32+1
        adc #0
        sta TALKP+1
        lda P32+2
        adc #0
        sta TALKP+2
        lda P32+3
        sta TALKP+3
        rts

OQT:    .byte 0
CODEN:  .word 0
OQX:    .byte 0
OQY:    .byte 0
OENAME: .word 0
OEOBJ:  .fill 4
CELO:   .byte 0
CEIL:   .byte 0
CEIH:   .byte 0
CEHI:   .byte 0                 ; (the map word's high byte: $FF the Avatar - b1125)
