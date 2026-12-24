; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 45: spawn points (eggs - the IIgs's eggs.s, U6GameWindow.Spawns.cs, Exult's
; egg.cc): looked at four times a second - who of the party is in each egg's area. Map entered: at the first look; party / Avatar
; near: when they come in; Avatar far: when he goes out; something put down: a thing dropped in its area; button eggs: only by a
; Button egg. Nocturnal: 21:00 - 04:59 only. Hatching: a roll of 1-100 within its chance does its kind's work; Once: gone after;
; auto-reset: it can hatch again once the party has left. Monster: its characters (absent copies) appear on a free cell by it;
; music, sound, usecode, teleport and weather run their code (weather clears after its minutes); missile: its projectile its way
; or at one of the party in range, again every delay while the Avatar stays in range; button: the button eggs near it hatch.
; GAME.DAT's eggs: u16, 36 bytes each (map, x, y, kind, when, distance, chance, flags - 1 nocturnal, 2 once, 4 auto-reset, 8
; continuous -, code, stop code, missile sprite, damage least, most, direction - $FFFF at the party -, delay, range, weather
; minutes), then the monster eggs' characters (u16, each map, place, egg, chance). States kept here (saved with the game). b1025.
        jmp eggrun              ; +0 four times a second
        jmp egginit             ; +3 the game starts: EGGN
E_SIZE = 36
EG32  = $b0                     ; (an egg's record)
EC32  = $b4                     ; (a character)

egginit:
        lda #M_EGGS
        jsr part
        ldz #0
        lda [P32],z
        cmp #64
        bcc .n
        lda #64
.n:     sta EGGN
        rts
; EG32 = egg A's record (M_EGGS + 2 + A x 36)
eggat:  sta T3
        lda #0
        sta T4
        asl T3                  ; x 4
        rol T4
        asl T3
        rol T4
        lda T3                  ; + x 32
        sta T5
        lda T4
        sta T6
        ldx #3
.m:     asl T5
        rol T6
        dex
        bne .m
        clc
        lda T3
        adc T5
        sta T3
        lda T4
        adc T6
        sta T4
        lda #M_EGGS
        jsr part
        clc
        lda P32
        adc #2
        sta EG32
        lda P32+1
        adc #0
        sta EG32+1
        lda P32+2
        adc #0
        sta EG32+2
        lda P32+3
        sta EG32+3
        clc
        lda EG32
        adc T3
        sta EG32
        lda EG32+1
        adc T4
        sta EG32+1
        bcc .o
        inc EG32+2
.o:     rts
; A = the egg's byte at Z (low byte of its word)
eb:     lda [EG32],z
        rts
abs:    cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts
; carry set: EPX, EPY within ER of egg EG32
within: lda EPX
        sec
        ldz #2
        sbc [EG32],z
        jsr abs
        cmp ER
        beq .y
        bcs .no
.y:     lda EPY
        sec
        ldz #4
        sbc [EG32],z
        jsr abs
        cmp ER
        beq .in
        bcs .no
.in:    sec
        rts
.no:    clc
        rts
; carry set: EPX, EPY in egg EG32's area (the footpads - kinds 4, 5 - only its own square)
inegg:  ldz #8
        lda [EG32],z
        cmp #4
        beq .z
        cmp #5
        beq .z
        ldz #10
        lda [EG32],z
        bra .r
.z:     lda #0
.r:     sta ER
        jmp within
; carry set: a member (not dead) in egg EG32's area
membersin:
        ldx #3
.p:     lda PARTYP,x
        sta EC32,x
        dex
        bpl .p
        lda PARTYN
        sta EK
.l:     lda EK
        beq .no
        ldz #6
        lda [EC32],z
        and #4
        bne .n
        ldz #0
        lda [EC32],z
        sta EPX
        ldz #2
        lda [EC32],z
        sta EPY
        jsr inegg
        bcs .y
.n:     clc
        lda EC32
        adc #64
        sta EC32
        bcc .c
        inc EC32+1
.c:     dec EK
        bra .l
.no:    clc
        rts
.y:     sec
        rts

; ---- four times a second ----
eggrun: lda EGNEW               ; a new map: its eggs looked at afresh (EggsArrive)
        beq .nn
        lda #0
        sta EGNEW
        sta STARTED
        ldx #63
.c:     lda EGGST,x
        and #$ff-4-8
        sta EGGST,x
        dex
        bpl .c
.nn:    lda EGMIN               ; minutes passed: weather eggs' minutes (EggMinute)
        beq .nm
        dec EGMIN
        jsr eggminute
.nm:    jsr launchers
        lda #0
        sta EI
        sta QUEUED
.l:     lda EI
        cmp EGGN
        bcs .d
        jsr egglook
        inc EI
        bra .l
.d:     lda #1
        sta STARTED
        lda #0
        sta EGDROP
        lda QUEUED              ; their commands: the events' queue
        beq .o
        jmp runqueue
.o:     rts

; egg EI looked at: who is in its area now, and what that sets off
egglook:
        lda EI
        jsr eggat
        ldz #0                  ; this map's
        lda [EG32],z
        sta T3
        lda CURBITS
        lsr a
        lsr a
        lsr a
        lsr a
        cmp T3
        beq .here
        rts
.here:  ldx EI
        lda EGGST,x
        and #2
        beq .live
        rts
.live:  lda #0
        sta ENOW
        lda PX
        sta EPX
        lda PY
        sta EPY
        jsr inegg
        bcc .a
        lda #4+8                ; the Avatar is of the party too
        sta ENOW
        bra .p
.a:     jsr membersin
        bcc .p
        lda #8
        sta ENOW
.p:     ldx EI
        lda EGGST,x
        sta EWAS
        and #$ff-4-8
        ora ENOW
        sta EGGST,x
        lda #0
        sta ERISE
        sta EFALL
        ldz #8
        lda [EG32],z
        sta EC
        bne .crit
        lda STARTED             ; map entered: at the first look
        bne .out
        lda EWAS
        and #1
        bne .out
        jmp hatch
.crit:  cmp #6
        bne .near
        lda EGDROP              ; something put down in its area
        beq .out
        lda EGDX
        sta EPX
        lda EGDY
        sta EPY
        jsr inegg
        bcc .out
        lda #1
        sta ERISE
        bra .fire
.near:  ldy #8
        cmp #1
        beq .m
        cmp #5
        beq .m
        ldy #4
        cmp #2
        beq .m
        cmp #3
        beq .m
        cmp #4
        beq .m
.out:   rts
.m:     sty EM
        lda EWAS
        eor #$ff
        and ENOW
        and EM
        sta ERISE
        lda ENOW
        eor #$ff
        and EWAS
        and EM
        sta EFALL
        lda EC
        cmp #3                  ; Avatar far: going out sets it off
        bne .fire
        lda ERISE
        ldx EFALL
        stx ERISE
        sta EFALL
.fire:  lda ERISE
        beq .left
        ldx EI
        lda EGGST,x
        and #1
        bne .left
        jsr hatch
.left:  lda EFALL
        beq .o2
        ldx EI
        lda EGGST,x
        and #1
        beq .o2
        lda EI
        jsr eggat
        ldz #14
        lda [EG32],z
        and #4
        beq .o2
        jmp unhatch
.o2:    rts

; egg EI hatches
hatch:  lda EI
        jsr eggat
        ldx EI
        lda EGGST,x
        and #2
        lbne .out
        ldz #14                 ; nocturnal: only 21:00 - 04:59
        lda [EG32],z
        and #1
        beq .day
        lda HOUR
        cmp #21
        bcs .day
        cmp #5
        bcs .out
.day:   lda EGGST,x
        ora #1
        sta EGGST,x
        ldz #14
        lda [EG32],z
        and #2
        beq .r
        lda EGGST,x
        ora #2
        sta EGGST,x
.r:     lda #1                  ; 1-100 within its chance
        sta EXA
        lda #100
        sta EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        ldz #12
        cmp [EG32],z
        beq .go
        bcs .out
.go:    ldz #6
        lda [EG32],z
        bne .nm
        jmp monsters
.nm:    cmp #4
        bne .nmi
        jmp missile
.nmi:   cmp #8
        bne .nb
        jmp button
.nb:    cmp #7
        beq .out                ; a path: only where teleports go
        cmp #6
        bne .code
        lda EI                  ; weather: cleared after its minutes
        asl a
        tax
        ldz #32
        lda [EG32],z
        sta EGGWM,x
        inz
        lda [EG32],z
        sta EGGWM+1,x
.code:  ldz #16
        bra eggcode
.out:   rts
; can hatch again; a continuous music egg stops (its stop code)
unhatch:
        ldx EI
        lda EGGST,x
        and #$ff-1-16
        sta EGGST,x
        ldz #18
; the code at the egg's Z ($FFFF none) into the events' queue (run at the end of the look)
eggcode:
        lda [EG32],z
        tax
        inz
        lda [EG32],z
        tay
        cmp #$ff
        bne .q
        cpx #$ff
        beq .o
.q:     lda #18
        jsr queueown
        lda #1
        sta QUEUED
.o:     rts

; a monster egg: its characters appear by it
monsters:
        lda #M_EGGS             ; the characters' list: past the eggs
        jsr part
        ldz #0
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        jsr x36
        clc
        lda P32
        adc T3
        sta EC32
        lda P32+1
        adc T4
        sta EC32+1
        lda P32+2
        adc #0
        sta EC32+2
        lda P32+3
        sta EC32+3
        clc                     ; (+2: the eggs' count)
        lda EC32
        adc #2
        sta EC32
        bcc .c0
        inc EC32+1
        bne .c0
        inc EC32+2
.c0:    ldz #0
        lda [EC32],z
        sta EJN
        inz
        lda [EC32],z
        sta EJN+1
        lda #2
        jsr ecadd
        lda #0
        sta EMADE
.l:     lda EJN
        ora EJN+1
        bne .t
        jmp .done
.t:     lda CURBITS             ; this map's, this egg's
        lsr a
        lsr a
        lsr a
        lsr a
        ldz #0
        cmp [EC32],z
        lbne .n
        ldz #4
        lda [EC32],z
        cmp EI
        lbne .n
        ldz #2                  ; its record: CHRS + place x 64
        lda [EC32],z
        sta T3
        inz
        lda [EC32],z
        sta T4
        lda T4
        cmp CHRN+1
        bcc .ok
        lbne .n
        lda T3
        cmp CHRN
        lbcs .n
.ok:    ldx #6
.x:     asl T3
        rol T4
        dex
        bne .x
        clc
        lda CHRS
        adc T3
        sta WP
        lda CHRS+1
        adc T4
        sta WP+1
        lda CHRS+2
        adc #0
        sta WP+2
        lda CHRS+3
        sta WP+3
        ldz #6                  ; absent (flag 4): may come
        lda [WP],z
        and #4
        beq .n
        lda #0                  ; its chance
        sta EXA
        sta EXA+1
        sta EXC+1
        lda #99
        sta EXC
        jsr rand1
        ldz #6
        lda EXA
        cmp [EC32],z
        bcs .n
        jsr spot
        bcc .n
        ldz #0
        lda EPX
        sta [WP],z
        ldz #2
        lda EPY
        sta [WP],z
        ldz #6                  ; about, awake, healed
        lda [WP],z
        and #$c3
        sta [WP],z
        ldz #C_MAXHP
        lda [WP],z
        ldz #C_HP
        sta [WP],z
        ldz #C_MAXHP+1
        lda [WP],z
        ldz #C_HP+1
        sta [WP],z
        inc EMADE
.n:     lda #8
        jsr ecadd
        lda EJN
        bne .d1
        dec EJN+1
.d1:    dec EJN
        jmp .l
.done:  lda EMADE
        beq .o
        jsr drawview
.o:     rts
ecadd:  clc
        adc EC32
        sta EC32
        bcc .o
        inc EC32+1
        bne .o
        inc EC32+2
.o:     rts
; T3 / T4 x= 36
x36:    asl T3
        rol T4
        asl T3
        rol T4
        lda T3
        sta T5
        lda T4
        sta T6
        ldx #3
.m:     asl T5
        rol T6
        dex
        bne .m
        clc
        lda T3
        adc T5
        sta T3
        lda T4
        adc T6
        sta T4
        rts
; a free cell by the egg (its own, then the rings round it, 3 out) -> EPX, EPY; carry clear if none
spot:   lda #0
        sta ERING
.r:     lda ERING
        cmp #4
        bcc .go
        clc
        rts
.go:    lda #0
        sec
        sbc ERING
        sta ESY
.yl:    lda #0
        sec
        sbc ERING
        sta ESX
.xl:    lda ESX
        jsr abs
        sta T7
        lda ESY
        jsr abs
        cmp T7
        bcs .m
        lda T7
.m:     cmp ERING
        bne .nx
        ldz #2
        lda [EG32],z
        clc
        adc ESX
        sta EPX
        ldz #4
        lda [EG32],z
        clc
        adc ESY
        sta EPY
        jsr free
        bcc .nx
        sec
        rts
.nx:    lda ESX
        cmp ERING
        beq .ny
        inc ESX
        bra .xl
.ny:    lda ESY
        cmp ERING
        beq .nr
        inc ESY
        bra .yl
.nr:    inc ERING
        bra .r
; carry set: EPX, EPY walkable, not the Avatar's, no one there
free:   lda EPX
        cmp PX
        bne .t
        lda EPY
        cmp PY
        beq .no
.t:     lda NX
        pha
        lda NY
        pha
        lda EPX
        sta NX
        sta MX
        lda EPY
        sta NY
        sta MY
        lda #0
        sta MX+1
        sta MY+1
        jsr cellat              ; the tile's flags: walkable
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta P32
        lda TFLAGS+1
        adc T4
        sta P32+1
        lda TFLAGS+2
        adc #0
        sta P32+2
        lda TFLAGS+3
        sta P32+3
        ldz #0
        lda [P32],z
        and #1
        beq .nw
        jsr solidat
        bcs .nw
        pla
        sta NY
        pla
        sta NX
        sec
        rts
.nw:    pla
        sta NY
        pla
        sta NX
.no:    clc
        rts

; ---- missiles ----
missile:
        jsr shoot
        lda EI
        jsr eggat
        ldz #8                  ; party / Avatar near: it goes on while the Avatar stays in range
        lda [EG32],z
        cmp #1
        beq .l
        cmp #2
        bne .o
.l:     ldx EI
        lda EGGST,x
        ora #16
        sta EGGST,x
        txa
        asl a
        tax
        ldz #28
        lda [EG32],z
        sta EGGLT,x
        inz
        lda [EG32],z
        sta EGGLT+1,x
.o:     rts
; the launching eggs: out of range they stop; else every delay (ticks, 15 a look) a shot
launchers:
        lda #0
        sta EI
.l:     lda EI
        cmp EGGN
        bcc .t
        rts
.t:     tax
        lda EGGST,x
        and #16
        beq .n
        lda EI
        jsr eggat
        ldx EI
        lda EGGST,x
        and #2
        bne .stop
        ldz #0
        lda [EG32],z
        sta T3
        lda CURBITS
        lsr a
        lsr a
        lsr a
        lsr a
        cmp T3
        bne .stop
        lda PX
        sta EPX
        lda PY
        sta EPY
        ldz #30
        lda [EG32],z
        sta ER
        jsr within
        bcc .stop
        lda EI
        asl a
        tax
        sec
        lda EGGLT,x
        sbc #15
        sta EGGLT,x
        lda EGGLT+1,x
        sbc #0
        sta EGGLT+1,x
        bmi .fire
        ora EGGLT,x
        bne .n
.fire:  ldz #28
        lda [EG32],z
        sta EGGLT,x
        inz
        lda [EG32],z
        sta EGGLT+1,x
        jsr shoot
        bra .n
.stop:  ldx EI
        lda EGGST,x
        and #$ff-16
        sta EGGST,x
.n:     inc EI
        lbra .l
; egg EG32's projectile: its way over its range, or at the Avatar within range (overlay 7 +12: the first one in its band hurt)
shoot:  ldz #21
        lda [EG32],z
        cmp #$ff
        bne .s
        rts
.s:     sta SHSPR+1
        dez
        lda [EG32],z
        sta SHSPR
        ldz #22
        lda [EG32],z
        sta SHMIN
        ldz #24
        lda [EG32],z
        sta SHMAX
        ldz #2
        lda [EG32],z
        sta SHX
        ldz #4
        lda [EG32],z
        sta SHY
        ldz #30
        lda [EG32],z
        sta SHK
        ldz #27
        lda [EG32],z
        cmp #$ff
        beq .aim
        dez
        lda [EG32],z
        and #7
        tax
        lda DXT,x
        sta SHDX
        lda DYT,x
        sta SHDY
        bra .go
.aim:   lda PX                  ; at the Avatar within range
        sta EPX
        lda PY
        sta EPY
        lda SHK
        sta ER
        jsr within
        bcs .a
        rts
.a:     lda PX
        sec
        sbc SHX
        jsr sign
        sta SHDX
        lda PY
        sec
        sbc SHY
        jsr sign
        sta SHDY
.go:    lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #7
        jmp ovcall
sign:   cmp #0
        beq .z
        bmi .m
        lda #1
        rts
.m:     lda #$ff
.z:     rts

; a button egg: the button eggs within its distance on this map hatch (not hatched yet, or auto-reset)
button: lda EI
        sta EBI
        ldz #0
        lda [EG32],z
        sta EBM
        ldz #2
        lda [EG32],z
        sta EBX
        ldz #4
        lda [EG32],z
        sta EBY
        ldz #10
        lda [EG32],z
        sta EBD
        lda #0
        sta EJ
.l:     lda EJ
        cmp EGGN
        lbcs .out
        cmp EBI
        lbeq .n
        jsr eggat
        ldz #8
        lda [EG32],z
        cmp #7
        bne .n
        ldz #0
        lda [EG32],z
        cmp EBM
        bne .n
        ldz #2
        lda [EG32],z
        sec
        sbc EBX
        jsr abs
        cmp EBD
        beq .a
        bcs .n
.a:     ldz #4
        lda [EG32],z
        sec
        sbc EBY
        jsr abs
        cmp EBD
        beq .b
        bcs .n
.b:     ldx EJ
        lda EGGST,x
        and #1
        beq .h
        ldz #14
        lda [EG32],z
        and #4
        beq .n
.h:     lda EBI                 ; (a button may set off another)
        pha
        lda EBM
        pha
        lda EBX
        pha
        lda EBY
        pha
        lda EBD
        pha
        lda EJ
        pha
        sta EI
        jsr hatch
        pla
        sta EJ
        pla
        sta EBD
        pla
        sta EBY
        pla
        sta EBX
        pla
        sta EBM
        pla
        sta EBI
.n:     inc EJ
        lbra .l
.out:   lda EBI
        sta EI
        rts

; a minute passed: weather eggs' minutes; run out, the weather clears (overlay 25 +12)
eggminute:
        ldx #0
.l:     txa
        lsr a
        cmp EGGN
        bcs .o
        lda EGGWM,x
        ora EGGWM+1,x
        beq .n
        lda EGGWM,x
        bne .d
        dec EGGWM+1,x
.d:     dec EGGWM,x
        lda EGGWM,x
        ora EGGWM+1,x
        bne .n
        phx
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #25
        jsr ovcall
        plx
.n:     inx
        inx
        bra .l
.o:     rts

DXT:    .byte 0, 1, 1, 1, 0, $ff, $ff, $ff      ; N NE E SE S SW W NW
DYT:    .byte $ff, $ff, 0, 1, 1, 1, 0, $ff
STARTED: .byte 0
QUEUED: .byte 0
EI:     .byte 0
EJ:     .byte 0
EK:     .byte 0
ER:     .byte 0
EPX:    .byte 0
EPY:    .byte 0
ENOW:   .byte 0
EWAS:   .byte 0
ERISE:  .byte 0
EFALL:  .byte 0
EC:     .byte 0
EM:     .byte 0
EJN:    .word 0
EMADE:  .byte 0
ERING:  .byte 0
ESX:    .byte 0
ESY:    .byte 0
EBI:    .byte 0
EBM:    .byte 0
EBX:    .byte 0
EBY:    .byte 0
EBD:    .byte 0
EGGST:  .fill 64
EGGLT:  .fill 128
EGGWM:  .fill 128
