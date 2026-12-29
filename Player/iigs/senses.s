; Sandcastle RPG Maker - Apple IIgs player: what monsters see, and wandering, as the Windows Ultima 6 engine (the user, 2026-12-21:
; for these Windows is the reference). A hostile character goes about its day till it SEES someone of the party: within the view
; (5 squares) and nothing that stops sight between (sight.s StopsSight: walls, closed doors, forest, mountains). From then on it is
; after them, seen or not (U6GameWindow.Combat.cs StartCombat, CombatNowWhat), till one is dead - or no way there is found any more.
; Wander (Schedule_wander, .Schedules.cs WanderNowWhat): legs of up to 16 squares to a free spot, within 64 of its place.

SE_N = 128                      ; characters on a map that can be aware
RO_N = 64                       ; wanderers on a map

; On a map, or a game: nobody has seen anyone, nobody is on a leg.
SeForget:
        ldx #0
.l:     stz SeTab,x
        lda #$FFFF
        sta SeGX,x
        inx
        inx
        cpx #SE_N*2
        bcc .l
        ldx #0
.r:     stz RoN,x
        stz RoW,x
        inx
        inx
        cpx #RO_N*2
        bcc .r
        rts

; X = CP's place on the map, x 2; carry set if it is past the table.
SeIdx:
        lda CP
        sec
        sbc ChrPtr
        lsr a
        lsr a
        lsr a
        lsr a
        lsr a
        tax                     ; (/ 64 x 2)
        cpx #SE_N*2
        rts

; WorldTurn, CP hostile, after NearestFoe (DefP, T4 how far): carry set if it is after them.
SeAware:
        jsr SeIdx
        bcs .far
        stx SeI
        lda T4                  ; invisible, all gone: it has lost them - but it may hear them
        cmp #99
        bcs .lost
        lda SeTab,x
        beq .far
.jyes:  brl .yes
.lost:  stz SeTab,x
        lda AvDown
        bne .jno
        lda #AvRec
        sta DefP
        lda MyBank
        sta DefP+2
        jsr DistCP
        sta T4
        bra .ear
.jno:   brl .no
.far:   ldy #C_NAME             ; blind (Character Editor - b1095): never sees, only hears
        lda [CP],y
        jsr HearsHow
        and #$8000
        bne .ear
        lda T4                  ; in its view?
        cmp #6
        bcs .ear
        stz LcSound
        jsr SeLine
        bne .ear
        brl .aware
.ear:   lda NoiseT              ; heard: the party walked or fought in the last 2 seconds, near enough, nothing that stops sound between
        beq .jno
        ldy #C_NAME
        lda [CP],y
        jsr HearsHow
        and #$3FFF              ; (its squares; the blind bit off)
        beq .jno
        clc
        adc AvNoise             ; the Avatar's clanking gear: heard further (b1095)
        cmp T4
        bcc .jno
        lda #1
        sta LcSound
        lda #101
        sta LcMax
        jsr SeLine
        pha
        stz LcSound
        lda #6
        sta LcMax
        pla
        bne .jno
.aware: jsr SeIdx
        bcs .yes
        lda #1
        sta SeTab,x
.yes:   sec
        rts
.no:    clc
        rts

; Each turn of the world: the party walked: heard for 4 turns (2 seconds) more.
NoiseTurn:
        lda PX
        cmp SeLX
        bne .m
        lda PY
        cmp SeLY
        bne .m
        lda NoiseT
        beq .o
        dec NoiseT
.o:     rts
.m:     lda PX
        sta SeLX
        lda PY
        sta SeLY
        lda #4
        sta NoiseT
        jmp AvNoiseSum

; AvNoise = the Noise of all the Avatar wears and holds (weapons and armour in HrTab with $4000 - b1095).
AvNoiseSum:
        stz AvNoise
        lda HrN
        beq .d
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta SeT
.l:     lda SeT
        beq .d
        ldy #6                  ; carried and worn (as temp.s Protection)
        lda [ItemPtr],y
        and #64+256+32
        cmp #64
        bne .n
        ldy #14
        lda [ItemPtr],y
        cmp #$FFFF
        bne .n
        ldy #6
        lda [ItemPtr],y
        and #$F000              ; in a slot
        beq .n
        ldy #8
        lda [ItemPtr],y
        jsr HearsHow
        bit #$4000
        beq .n
        and #$3FFF
        clc
        adc AvNoise
        sta AvNoise
.n:     lda #16
        jsr NextItem
        dec SeT
        bra .l
.d:     rts
AvNoise: .dw 0

; A = a character's name: how far it hears, in squares (0: it doesn't), flags set by it. T4 kept.
HearsHow:
        ldx #0
        ldy HrN
.l:     cpy #0
        beq .n
        cmp HrTab,x
        beq .y
        inx
        inx
        inx
        inx
        dey
        bra .l
.y:     lda HrTab+2,x
        rts
.n:     lda #0
        rts

; Carry set if square X, Y stops sound: what stops sight (sight.s) but lets no sound pass (the square's bit 13, the ground's flag 8).
StopsSound:
        stx SX0
        sty SY0
        jsr MapTile
        cmp #$FFFF
        beq .yes
        sta SgTl
        lda [Ptr]
        sta SeW
        bpl .gr
        and #$2000
        beq .yes
.gr:    ldy SgTl
        lda [FlagsPtr],y
        and #$000B              ; walkable, water, or sound passes over it
        beq .yes
        jsr ClosedDoorAt
        bcc .no
        lda SeW
        and #$2000
        beq .yes
.no:    clc
        rts
.yes:   sec
        rts

; GAME.DAT version 81, its end (Ptr): who hears, how far.
ParseHear:
        lda [Ptr]
        cmp #33
        bcc .n
        lda #32
.n:     sta HrN
        asl a
        asl a
        sta SeT
        ldx #0
        ldy #2
.l:     cpx SeT
        bcs .d
        lda [Ptr],y
        sta HrTab,x
        inx
        inx
        iny
        iny
        bra .l
.d:     lda [Ptr],y             ; version 82: the hit's spark (fight2.s)
        sta SparkSpr
        iny                     ; version 83: Object Kits' bodies (kit.s)
        iny
        jmp ParseKits

; The line from DefP to CP (linetest.s goes from PX, PY to CurX, CurY): A 0 (and Z) if nothing is between.
SeLine: lda PX                  ; the line from DefP to it (linetest.s goes from PX, PY to CurX, CurY)
        pha
        lda PY
        pha
        lda CurX
        pha
        lda CurY
        pha
        lda [DefP]
        sta PX
        ldy #2
        lda [DefP],y
        sta PY
        lda [CP]
        sta CurX
        lda [CP],y
        sta CurY
        lda T4                  ; (LineClear uses the same temporaries)
        pha
        jsr LineClear
        pla
        sta T4
        lda #0
        rol a
        sta SeT
        pla
        sta CurY
        pla
        sta CurX
        pla
        sta PY
        pla
        sta PX
        lda SeT
        rts

; CP's step after the party (carry set if it stepped): straight at it while nothing is between, else a way round (path.s), as
; Windows' FindPath - sliding along the wall it never got there. The way's goal stays till the party is 4 squares from it or it
; is reached: a search is slow on this machine.
SeChase:
        lda #101
        sta LcMax
        jsr SeLine
        pha
        lda #6
        sta LcMax
        jsr SeIdx
        pla
        bcs .str
        cmp #0
        bne .wall
        lda #$FFFF
        sta SeGX,x
.str:   jmp StepToward
.wall:  lda SeGX,x
        cmp #$FFFF
        beq .new
        cmp [CP]
        bne .near
        ldy #2
        lda SeGY,x
        cmp [CP],y
        beq .new                ; there: on to where they are now
.near:  lda PX
        sec
        sbc SeGX,x
        bpl .a
        eor #$FFFF
        inc a
.a:     cmp #4
        bcs .new
        lda PY
        sec
        sbc SeGY,x
        bpl .b
        eor #$FFFF
        inc a
.b:     cmp #4
        bcc .go
.new:   lda PX
        sta SeGX,x
        lda PY
        sta SeGY,x
.go:    lda SeGX,x
        sta GX
        lda SeGY,x
        sta GY
        jsr PathFollow
        bcs .o
        jmp PathStep
.o:     rts

; CP chased and couldn't step: 12 such turns and it gives up. SeStep: it stepped.
SeStuck:
        jsr SeIdx
        bcs .o
        lda SeTab,x
        beq .o
        inc a
        cmp #13
        bcc .s
        lda #0
.s:     sta SeTab,x
.o:     rts
SeStep:
        jsr SeIdx
        bcs .o
        lda SeTab,x
        beq .o
        lda #1
        sta SeTab,x
.o:     rts

; CP wanders round GX, GY: carry set if it stepped.
Roam:
        jsr SeIdx
        cpx #RO_N*2
        bcc .in
        clc
        rts
.in:    stx RoI
        lda RoW,x               ; a rest between two legs
        beq .nw
        dec a
        sta RoW,x
        clc
        rts
.nw:    lda RoN,x
        beq .pick
        brl .walk
.pick:  lda GX                  ; a new leg
        sta RoC
        lda [CP]
        sta RoP
        lda MapW
        sta RoM
        jsr RoPick
        ldx RoI
        sta RoX,x
        sta RoT
        lda GY
        sta RoC
        ldy #2
        lda [CP],y
        sta RoP
        lda MapH
        sta RoM
        jsr RoPick
        ldx RoI
        sta RoY,x
        tay
        ldx RoT
        jsr MapTile             ; ground that can be walked?
        cmp #$FFFF
        beq .no
        tay
        lda [FlagsPtr],y
        and #1
        beq .no
        ldx RoI
        lda #48
        sta RoN,x
.walk:  ldx RoI
        lda RoX,x
        sta GX
        lda RoY,x
        sta GY
        lda [CP]                ; there?
        cmp GX
        bne .on
        ldy #2
        lda [CP],y
        cmp GY
        bne .on
        stz RoN,x
        lda #5
        jsr Random
        ldx RoI
        sta RoW,x
.no:    clc
        rts
.on:    dec RoN,x
        jsr StepToGoal
        bcs .st
        ldx RoI                 ; in the way: not for long
        lda RoN,x
        sec
        sbc #12
        bcs .p
        lda #0
.p:     sta RoN,x
        clc
        rts
.st:    sec
        rts
; A = a place up to 16 from RoP, within 64 of RoC, 0 .. RoM - 1
RoPick:
        lda #33
        jsr Random
        clc
        adc RoP
        sec
        sbc #16
        sta RoV
        sec                     ; at least RoC - 64
        sbc RoC
        clc
        adc #64
        bpl .lo
        lda RoC
        sec
        sbc #64
        sta RoV
.lo:    lda RoC                 ; at most RoC + 64
        clc
        adc #64
        sec
        sbc RoV
        bpl .hi
        lda RoC
        clc
        adc #64
        sta RoV
.hi:    lda RoV
        bpl .z
        lda #0
.z:     cmp RoM
        bcc .ok
        lda RoM
        dec a
.ok:    rts

SeW:    .dw 0
SeLX:   .dw $FFFF
SeLY:   .dw $FFFF
NoiseT: .dw 0
HrN:    .dw 0
HrTab:  .ds 128
SeI:    .dw 0
SeT:    .dw 0
SeTab:  .ds SE_N*2
SeGX:   .ds SE_N*2
SeGY:   .ds SE_N*2
RoI:    .dw 0
RoC:    .dw 0
RoP:    .dw 0
RoM:    .dw 0
RoV:    .dw 0
RoT:    .dw 0
RoX:    .ds RO_N*2
RoY:    .ds RO_N*2
RoN:    .ds RO_N*2
RoW:    .ds RO_N*2
