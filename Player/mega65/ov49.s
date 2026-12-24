; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 49: doors beyond the plain swing (the IIgs's door.s - U6GameWindow.Doors.cs):
; a door with an opening animation plays its frames as it opens and backwards (or its closing frames) as it shuts - who can pass
; changes at once, only the look takes its time; double doors open and shut together (the same door next to it, by hand); a door
; that opens by itself does when anyone comes within its cells and shuts once nobody has been near for its time; one set Not by
; hand (a sliding or laser door) isn't opened with Use - a lever, an event or itself does it. GAME.DAT's doors (M_DOORS): u16, 24
; bytes each - name, opening frames' first sprite, how many, closing frames' first, how many (0: the opening ones backwards),
; flags (1 with neighbours, 2 by itself, 4 not by hand), within cells, stays open turns, open sound, close sound, ticks a frame.
; b1030.
        jmp doormoved           ; +0 the door DROPREC has just opened or shut (DRHAND 1: by hand - its double door follows)
        jmp notbyhand           ; +3 Use on the door DROPREC: carry set - it can't be opened by hand ("Not possible." told)
        jmp doorturn            ; +6 a turn: doors that open by themselves
        jmp doorinit            ; +9 the game starts: DOORN
DQ32  = $b0                     ; (the door)
DR32  = $b4                     ; (its kind's record)
CQ32  = $b8

doorinit:
        lda #M_DOORS
        jsr part
        ldz #0
        lda [P32],z
        sta DOORN
        rts
; carry set: DQ32's name is a door kind's (DR32 its record)
doorkind:
        lda #M_DOORS
        jsr part
        ldz #0
        lda [P32],z
        sta DK
        clc
        lda P32
        adc #2
        sta DR32
        lda P32+1
        adc #0
        sta DR32+1
        lda P32+2
        adc #0
        sta DR32+2
        lda P32+3
        sta DR32+3
.l:     lda DK
        beq .no
        ldz #8
        lda [DQ32],z
        ldz #0
        cmp [DR32],z
        bne .n
        ldz #9
        lda [DQ32],z
        ldz #1
        cmp [DR32],z
        beq .y
.n:     clc
        lda DR32
        adc #24
        sta DR32
        bcc .c
        inc DR32+1
        bne .c
        inc DR32+2
.c:     dec DK
        bra .l
.y:     sec
        rts
.no:    clc
        rts
dropq:  ldx #3
.c:     lda DROPREC,x
        sta DQ32,x
        dex
        bpl .c
        rts

notbyhand:
        jsr dropq
        jsr doorkind
        bcc .no
        ldz #10
        lda [DR32],z
        and #4
        beq .no
        lda #9                  ; Not possible.
        ldx #0
        jsr format
        jsr promptline
        sec
        rts
.no:    clc
        rts

; its sound, its motion, and (by hand) its double door
doormoved:
        jsr dropq
        jsr moved
        lda DRHAND
        beq .o
        lda #0
        sta DRHAND
        jsr doorkind
        bcc .o
        ldz #10
        lda [DR32],z
        and #1
        beq .o
        jsr partner
.o:     rts
moved:  jsr doorkind
        bcs .k
        rts
.k:     ldz #6                  ; opening (now open) or shutting
        lda [DQ32],z
        and #16
        sta OPEN
        beq .cs
        ldz #18
        bra .snd
.cs:    ldz #20
.snd:   lda [DR32],z
        sta SREQ
        inz
        lda [DR32],z
        sta SREQ+1
        cmp #$ff
        beq .anim
        lda #0
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #24
        jsr ovcall
        jsr doorkind            ; (DR32 again: the sound's overlay used P32)
.anim:  ldz #4                  ; frames to play
        lda [DR32],z
        bne .has
        rts
.has:   ldz #4                  ; its look when done
        lda [DQ32],z
        sta FIN
        inz
        lda [DQ32],z
        sta FIN+1
        lda OPEN
        bne .fwd
        ldz #8                  ; shutting: its closing frames, else the opening ones backwards
        lda [DR32],z
        beq .back
        sta FC
        ldz #6
        lda [DR32],z
        sta FF
        inz
        lda [DR32],z
        sta FF+1
        lda #1
        sta STEP
        bra .play
.back:  ldz #4
        lda [DR32],z
        sta FC
        ldz #2                  ; the last opening frame
        clc
        lda [DR32],z
        adc FC
        sta FF
        inz
        lda [DR32],z
        adc #0
        sta FF+1
        lda FF
        bne .bd
        dec FF+1
.bd:    dec FF
        lda #$ff
        sta STEP
        bra .play
.fwd:   ldz #4
        lda [DR32],z
        sta FC
        ldz #2
        lda [DR32],z
        sta FF
        inz
        lda [DR32],z
        sta FF+1
        lda #1
        sta STEP
.play:  ldz #22                 ; ticks a frame (as frames)
        lda [DR32],z
        bne .tk
        lda #4
.tk:    sta TK
.pl:    ldz #4
        lda FF
        sta [DQ32],z
        inz
        lda FF+1
        sta [DQ32],z
        jsr drawview
        ldx TK
.w:     jsr tick
        dex
        bne .w
        lda STEP
        bmi .bk
        inc FF
        bne .nf
        inc FF+1
        bra .nf
.bk:    lda FF
        bne .bk2
        dec FF+1
.bk2:   dec FF
.nf:    dec FC
        bne .pl
        ldz #4
        lda FIN
        sta [DQ32],z
        inz
        lda FIN+1
        sta [DQ32],z
        jmp drawview
; the door beside DQ32 (one cell away) of the same name, not yet as DQ32 is now: it moves too
partner:
        ldz #0
        lda [DQ32],z
        sta PXX
        ldz #2
        lda [DQ32],z
        sta PYY
        ldz #8
        lda [DQ32],z
        sta NM
        inz
        lda [DQ32],z
        sta NM+1
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .o
        ldz #6                  ; a door on this map, on the ground
        lda [Q32],z
        and #4+32+64
        cmp #4
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #8
        lda [Q32],z
        cmp NM
        bne .n
        inz
        lda [Q32],z
        cmp NM+1
        bne .n
        ldz #0                  ; next to it (one cell away)
        lda [Q32],z
        sec
        sbc PXX
        jsr absa
        sta T5
        ldz #2
        lda [Q32],z
        sec
        sbc PYY
        jsr absa
        clc
        adc T5
        cmp #1
        bne .n
        ldz #6                  ; not yet as the first is; a locked one stays
        lda [Q32],z
        and #16
        cmp OPEN
        beq .n
        lda [Q32],z
        and #8
        bne .n
        ldx #3
.k:     lda Q32,x
        sta DQ32,x
        dex
        bpl .k
        jsr swapdoor
        jmp moved
.n:     jsr objnext
        bra .l
.o:     rts
; the door DQ32: open <-> shut - its looks swap, it stops walkers only shut
swapdoor:
        ldz #6
        lda [DQ32],z
        eor #16+1
        sta [DQ32],z
        ldz #4
        lda [DQ32],z
        sta T3
        inz
        lda [DQ32],z
        sta T4
        ldz #10
        lda [DQ32],z
        ldz #4
        sta [DQ32],z
        ldz #11
        lda [DQ32],z
        ldz #5
        sta [DQ32],z
        ldz #10
        lda T3
        sta [DQ32],z
        inz
        lda T4
        sta [DQ32],z
        rts

; ---- each turn: doors that open by themselves - anyone within their cells: open; nobody near for their time: shut ----
doorturn:
        lda #0
        sta DI
        sta DI+1
        jsr objs0
.l:     lda CNT
        ora CNT+1
        bne .one
        rts
.one:   ldx #3
.k:     lda Q32,x
        sta DQ32,x
        dex
        bpl .k
        lda CNT
        pha
        lda CNT+1
        pha
        lda Q32
        pha
        lda Q32+1
        pha
        lda Q32+2
        pha
        ldz #6                  ; an unlocked door on this map
        lda [DQ32],z
        and #4+8+32+64
        cmp #4
        bne .n
        inz
        lda [DQ32],z
        and #$f1
        cmp CURBITS
        bne .n
        jsr doorkind
        bcc .n
        ldz #10
        lda [DR32],z
        and #2
        beq .n
        jsr anyonenear
        ldz #6
        lda [DQ32],z
        and #16
        bne .isopen
        lda NEAR                ; shut: someone near opens it
        beq .n
        jsr swapdoor
        jsr moved
        jsr idleset
        bra .n
.isopen:
        lda NEAR                ; open: someone near keeps it so
        beq .idle
        jsr idleset
        bra .n
.idle:  jsr idletick            ; nobody near: its time runs; then it shuts (the Avatar not on it)
        bcc .n
        ldz #0
        lda [DQ32],z
        cmp PX
        bne .shut
        ldz #2
        lda [DQ32],z
        cmp PY
        beq .n
.shut:  jsr swapdoor
        jsr moved
.n:     pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
        pla
        sta CNT+1
        pla
        sta CNT
        jsr objnext
        inc DI
        lbne .l
        inc DI+1
        jmp .l
; NEAR = 1 if the Avatar or anyone alive on this map is within the door's cells
anyonenear:
        lda #0
        sta NEAR
        ldz #12
        lda [DR32],z
        sta RR
        ldz #0
        lda [DQ32],z
        sta PXX
        ldz #2
        lda [DQ32],z
        sta PYY
        lda PX
        ldx PY
        jsr within
        bcs .y
        ldx #3
.p:     lda CHRS,x
        sta CQ32,x
        dex
        bpl .p
        lda CHRN
        sta CN
        lda CHRN+1
        sta CN+1
.l:     lda CN
        ora CN+1
        beq .o
        ldz #6
        lda [CQ32],z
        and #4+8
        bne .nx
        ldz #0
        lda [CQ32],z
        pha
        ldz #2
        lda [CQ32],z
        tax
        pla
        jsr within
        bcs .y
.nx:    clc
        lda CQ32
        adc #64
        sta CQ32
        bcc .c
        inc CQ32+1
        bne .c
        inc CQ32+2
.c:     lda CN
        bne .c2
        dec CN+1
.c2:    dec CN
        bra .l
.y:     lda #1
        sta NEAR
.o:     rts
; carry set: A, X within RR of PXX, PYY
within: sec
        sbc PXX
        jsr absa
        cmp RR
        beq .a
        bcs .no
.a:     txa
        sec
        sbc PYY
        jsr absa
        cmp RR
        beq .y
        bcs .no
.y:     sec
        rts
.no:    clc
        rts
; the door's idle turns (IDLE: number, turns), by its number DI: set to its stays-open time
idleset:
        jsr idlefind
        lda DI
        sta IDLE,x
        lda DI+1
        sta IDLE+1,x
        ldz #14
        lda [DR32],z
        sta IDLE+2,x
        rts
; one idle turn: carry set when its time is up
idletick:
        jsr idlefind
        lda IDLE,x
        cmp DI
        bne .up
        lda IDLE+1,x
        cmp DI+1
        bne .up                 ; (not known: shut now)
        lda IDLE+2,x
        beq .up
        dec IDLE+2,x
        clc
        rts
.up:    sec
        rts
idlefind:
        ldx #0
.l:     cpx #16*4
        bcs .first
        lda IDLE,x
        cmp DI
        bne .n
        lda IDLE+1,x
        cmp DI+1
        beq .f
.n:     inx
        inx
        inx
        inx
        bra .l
.first: lda RING                ; not there: the next place round
        clc
        adc #4
        and #63
        sta RING
        tax
.f:     rts

absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts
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
objnext:
        clc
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

DK:     .byte 0
OPEN:   .byte 0
FIN:    .word 0
FF:     .word 0
FC:     .byte 0
STEP:   .byte 0
TK:     .byte 0
PXX:    .byte 0
PYY:    .byte 0
NM:     .word 0
DI:     .word 0
NEAR:   .byte 0
RR:     .byte 0
CN:     .word 0
RING:   .byte 0
IDLE:   .fill 64
