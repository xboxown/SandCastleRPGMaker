; ---- The 1581 as the game's second computer (the user, 2026-12-08: "the 1581 the second computer that runs 50% of the
; game"). Included in marry.s's drive code ($0500 in the 1581's RAM). Between its loads the drive serves commands - a request
; whose first byte is $FF, then the command:
;   1 LOAD  track, sector, key (2): the map's drive chunk (its schedules, its lights, the day's light) read from the disk
;           into the drive's own RAM ($0900-$0AFF) - the C64 never holds it. Answer: 0 when done.
;   2 TURN  hour, n, then n x (x, y) of the map's people: each one's way by its schedule - 0-3 a step N E S W, 4 stays,
;           5 no schedule (the C64's own rule) - each sent as soon as it is known. As the Windows Ultima 6 engine and the Apple IIgs (schedule.s): the latest
;           entry at or before the period now (none today: yesterday's last); to its spot, then: stands / sleeps, wanders or
;           loiters (a step now and then within 3), paces (turns round when blocked or 3 away). Answer: n ways.
;   3 LIGHT the minute of the day (2 bytes), the view's middle x, y, the Avatar's x, y: the light, as Windows and the Apple IIgs (Nuvie's
;           globes - Engine/U6Lighting.cs): the hour's level (the packer's steps through the day, exact to the minute); 0
;           day. Else the Avatar's globe and every lit light's added over the 11 x 11 view, each square 0-4. Answer: the
;           level, then (not 0) the 121 squares.
;   4 SAVE  track, sector, key (2) of a chain made with the disk (Save Game: Engine/Commodore64Pack.cs): for each of its sectors
;           the C64 sends the sector's bytes; the drive scrambles them and writes the sector. Answer after each: the job's
;           result (2 or more: an error - nothing more is written), at the end a 0.
; The globes are radial (each square's light depends only on dx * dx + dy * dy): a level's 4 thresholds give Nuvie's tables.

CHUNK   = $0A00                 ; a map's drive chunk (512 bytes, Engine/Commodore64Pack.cs DriveChunk) - in the 1581's BAM buffers
                                ; ($0A00-$0BFF: the DOS never writes the disk again once our code runs)
CN      = CHUNK                 ; the people with a schedule (the map's people, in the C64's order)
CFI     = CHUNK+1               ; [32] each one's first entry
CC      = CHUNK+33              ; [32] how many entries
CM      = CHUNK+65              ; the lit lights
CLX     = CHUNK+66              ; [16] x
CLY     = CHUNK+82              ; [16] y
CLL     = CHUNK+98              ; [16] its globe's level
CNB     = CHUNK+114             ; the light's steps through the day
CBLO    = CHUNK+115             ; [16] from the minute (of the day)
CBHI    = CHUNK+131
CBLV    = CHUNK+147             ; [16] the level (0: day)
dsq     = CHUNK+163             ; [6] 0 1 4 9 16 25
dthr    = CHUNK+169             ; [40] each level's 4 thresholds (from Nuvie's TileGlobe tables: a square gets 1 for each
                                ; one its dx * dx + dy * dy is under)
CEPA    = CHUNK+210             ; [100] an entry: the period * 16 + the activity (0 stays, 1 wanders, 3 / 4 paces)
CEX     = CHUNK+310             ; [100] its spot
CEY     = CHUNK+410
SHADE   = $0300                 ; buffer 0: LIGHT's squares (121)
OX      = $0300                 ; TURN's positions (the same place: one command at a time)
OY      = $0320
PD      = $03A0                 ; [32] pacing: bit 0 the way back, bit 7 a pace step given
LSX     = $03C0                 ; [32] where each one stood the turn before
LSY     = $03E0
; the variables: $0379-$039F
dmode   = $0379
dper    = $037A
dn      = $037B
di      = $037C
dpd     = $037D
dcnt    = $037E
dkb     = $037F
dbest   = $0380
dact    = $0381
dgx     = $0382
dgy     = $0383
ddx     = $0384
ddy     = $0385
dax     = $0386
day     = $0387
dt      = $0388
drad    = $0389
dw      = $038A
dmax    = $038B
drnd    = $038C
dnl     = $038D                 ; LIGHT's 6 values: the Avatar's level, -, the view's middle, the Avatar from it
dnh     = $038E
dcx     = $038F
dcy     = $0390
dpx     = $0391
dpy     = $0392
dlev    = $0393
dli     = $0394
gcx     = $0395
gcy     = $0396
gx      = $0397
gy      = $0398
dsy     = $0399
dto     = $039A
dv      = $039B
dsb     = $039C                 ; marry.s dsend: bits to go (two at a time)

dcmd:   jsr drecv
        cmp #1
        bne .n1
        jsr dwhere              ; LOAD: the chunk's track, sector, key
        ldx #31                 ; a new map: no one paces yet
        lda #0
.c:     sta PD,x
        dex
        bpl .c
        sta dstore+1            ; (0: <CHUNK)
        lda #>CHUNK
        sta dstore+2
        lda #$80                ; kept here, not sent
.md:    sta dmode
        jmp dstart
.n1:    cmp #2
        beq dturn
        cmp #3
        bne .n3
        jmp dlight
.n3:    cmp #4
        bne .n4
        jsr dwhere              ; SAVE
        lda #$40
        bne .md
.n4:    jmp dserve
dwhere: ldx #0
dwhere1:
.k:     jsr drecv
        sta dtrack,x
        inx
        cpx #4
        bne .k
        rts


; a byte of a chunk: sent to the C64, or (LOAD) kept in the drive's RAM
dout:   bit dmode
        bmi dstore
        jmp dsend
dstore: sta CHUNK               ; (the address moves on)
        inc dstore+1
        bne .x
        inc dstore+2
.x:     rts

; ---- TURN ----
dturn:  jsr drecv               ; the hour: its period (hour / 3)
        ldx #0
.p:     cmp #3
        bcc .pd
        sbc #3
        inx
        bne .p
.pd:    stx dper
        jsr drecv
        cmp #33
        bcc .nn
        lda #32
.nn:    sta dn
        ldx #0
.r:     cpx dn
        beq .calc
        jsr drecv
        sta OX,x
        jsr drecv
        sta OY,x
        inx
        bne .r
.calc:  ldx #0                  ; each one's way, sent as soon as known
.c:     cpx dn
        beq .d
        stx di
        jsr dway
        jsr dsend
        ldx di
        lda OX,x
        sta LSX,x
        lda OY,x
        sta LSY,x
        inx
        bne .c
.d:     jmp dserve

; person X's way (A)
dway:   lda PD,x                ; (the pace step before: kept apart, cleared - set again only by a pace step)
        sta dpd
        and #$7f
        sta PD,x
        lda OX,x
        cmp #255
        bne .h
        lda #4                  ; gone
        rts
.h:     cpx CN
        bcs .none0
        lda CC,x
        bne .h2
.none0: lda #5                  ; no schedule: the C64's own rule
        rts
.h2:    sta dcnt
        lda CFI,x
        tay
        lda #0
        sta dkb
.e:     lda CEPA,y              ; today's (at or before now) outrank yesterday's: key period + 8
        lsr
        lsr
        lsr
        lsr
        cmp dper
        beq .td
        bcs .yd
.td:    clc
        adc #8
.yd:    clc
        adc #1
        cmp dkb
        bcc .nx
        beq .nx
        sta dkb
        sty dbest
.nx:    iny
        dec dcnt
        bne .e
        ldy dbest
        lda CEPA,y
        and #7
        sta dact
        lda CEX,y
        sta dgx
        lda CEY,y
        sta dgy
        lda dgx                 ; how far from its spot
        sec
        sbc OX,x
        sta ddx
        jsr dabs
        sta dax
        lda dgy
        sec
        sbc OY,x
        sta ddy
        jsr dabs
        sta day
        cmp dax
        bcs .m
        lda dax
.m:     sta dt
        lda #0
        sta drad
        lda dact
        cmp #1
        bne .rr
        lda #3
        sta drad
.rr:    lda dt
        cmp drad
        beq .there
        bcc .there
        lda dax                 ; on its way: the longer way first
        cmp day
        bcc .vert
        lda ddx
        bmi .w
        lda #1
        rts
.w:     lda #3
        rts
.vert:  lda ddy
        bmi .nn
        lda #2
        rts
.nn:    lda #0
        rts
.none:  lda #5
        rts
.there: lda dact
        cmp #1
        beq .wan
        cmp #3
        bcs .pace
.stay:  lda #4                  ; stands, sleeps
        rts
.wan:   lda #3                  ; now and then a step, within 3 of its spot
        jsr drandto
        bne .stay
        lda #4
        jsr drandto
        sta dw
        jsr dnear
        bcc .stay
        lda dw
        rts
.pace:  lda dpd                 ; its pace step not taken (still where it stood): it turns round
        bpl .p1
        lda OX,x
        cmp LSX,x
        bne .p1
        lda OY,x
        cmp LSY,x
        bne .p1
        lda PD,x
        eor #1
        sta PD,x
.p1:    jsr dpw
        jsr dnear
        bcs .go
        lda PD,x                ; 3 away that way: the other way
        eor #1
        sta PD,x
        jsr dpw
        jsr dnear
        bcc .stay
.go:    lda PD,x
        ora #$80
        sta PD,x
        lda dw
        rts

; the pace's way (dw): east-west 1 / 3, north-south 2 / 0
dpw:    lda dact                ; 3: 0, 4: 2
        lsr
        lsr
        asl
        sta dt
        lda PD,x
        and #1
        ora dt
        tay
        lda dpwt,y
        sta dw
        rts
dpwt:   .byte 1, 3, 2, 0

; person X's step dw: still within 3 of its spot? carry set if so
dnear:  ldy dw
        lda OX,x
        clc
        adc dwx,y
        sec
        sbc dgx
        jsr dabs
        cmp #4
        bcs .no
        lda OY,x
        clc
        adc dwy,y
        sec
        sbc dgy
        jsr dabs
        cmp #4
        bcs .no
        sec
        rts
.no:    clc
        rts
dwx:    .byte 0, 1, 0, 255
dwy:    .byte 255, 0, 1, 0

; |A| (signed)
dabs:   cmp #$80
        bcc .p
        eor #$ff
        clc
        adc #1
.p:     rts

; a random number 0 .. A-1 (flags by it): the drive's own (an 8-bit LFSR, as the C64's)
drandto:
        sta dmax
        lda drnd
        bne .r
        lda $4004               ; the first time: the 1581's timer
        ora #1
.r:     asl
        bcc .s
        eor #$1d
.s:     sta drnd
.l:     cmp dmax
        bcc .d
        sec
        sbc dmax
        jmp .l
.d:     ora #0
        rts

; ---- LIGHT ----
dlight: ldx #0                  ; the Avatar's globe level (worked out by the C64: extra.s xlight), -, the view's middle x, y,
.v:     jsr drecv               ; the Avatar from it x, y
        sta dnl,x
        inx
        cpx #6
        bne .v
        lda dnl
        sta dlev
.got:   lda dlev
        jsr dsend
        lda dlev
        bne .dark
        jmp dserve
.dark:  ldx #120
        lda #0
.z:     sta SHADE,x
        dex
        bpl .z
        lda dpx                 ; the Avatar's globe
        sta gcx
        lda dpy
        sta gcy
        lda dlev
        jsr dglobe
        ldx #0                  ; every lit light's
.l:     cpx CM
        beq .send
        stx dli
        lda CLX,x
        sec
        sbc dcx
        sta gcx
        lda CLY,x
        sec
        sbc dcy
        sta gcy
        lda CLL,x
        jsr dglobe
        ldx dli
        inx
        bne .l
.send:  ldx #0
.s:     lda SHADE,x
        jsr dsend
        inx
        cpx #121
        bne .s
        jmp dserve

; a globe of level A (1-10) at (gcx, gcy) from the view's middle added to the squares (each at most 4)
dglobe: cmp #11
        bcc .ok
        lda #10
.ok:    sta dt
        sec
        sbc #1
        asl
        asl
        sta dto                 ; its thresholds
        lsr
        lsr
        cmp #5                  ; its half-width: level - 1, at most 5
        bcc .r
        lda #5
.r:     sta drad
        lda gcx                 ; out of reach of the view: nothing
        jsr dabs
        cmp #11
        bcc .in1
        rts
.in1:   lda gcy
        jsr dabs
        cmp #11
        bcc .in2
        rts
.in2:   lda #0
        sta gy
        ldx #0
.row:   lda gy                  ; dy = the row - 5 - gcy
        sec
        sbc #5
        sec
        sbc gcy
        jsr dabs
        cmp drad
        beq .ry
        bcs .skip
.ry:    tay
        lda dsq,y
        sta dsy
        lda #0
        sta gx
.col:   lda gx
        sec
        sbc #5
        sec
        sbc gcx
        jsr dabs
        cmp drad
        beq .cx
        bcs .nc
.cx:    tay
        lda dsq,y
        clc
        adc dsy                 ; dx * dx + dy * dy
        ldy dto
        sta dt
        lda #0
        sta dv
        lda dt
        cmp dthr,y
        bcs .v1
        inc dv
.v1:    cmp dthr+1,y
        bcs .v2
        inc dv
.v2:    cmp dthr+2,y
        bcs .v3
        inc dv
.v3:    cmp dthr+3,y
        bcs .v4
        inc dv
.v4:    lda SHADE,x
        clc
        adc dv
        cmp #5
        bcc .st
        lda #4
.st:    sta SHADE,x
.nc:    inx
        inc gx
        lda gx
        cmp #11
        bne .col
        jmp .nrow
.skip:  txa
        clc
        adc #11
        tax
.nrow:  inc gy
        lda gy
        cmp #11
        beq .out
        jmp .row
.out:   rts

