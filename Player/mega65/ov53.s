; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 53: line of sight (the IIgs's sight.s - U6GameWindow.U6Sight.cs, Nuvie's boundary
; fill), when the game has it on (GAME.DAT's flag just before the weapons): from the Avatar's square sight spreads up, down, left and
; right to every square it can pass through, within the view and one square round it; a square that stops sight (its cell's mark -
; bit 15, a closed door, ground that can't be walked on and isn't water) is seen but not seen through; walls beside what is seen show
; too. Everything else in the view is painted black. After each drawing of the view (the core's SIGHTON). b1035.
        jmp drawsight           ; +0 after the view is drawn
        jmp sightinit           ; +3 the game starts: SIGHTON
SG_W = 32


sightinit:
        lda #M_WEAPONS          ; the flag: the word just before the weapons
        jsr part
        sec
        lda P32
        sbc #2
        sta P32
        bcs .s
        lda P32+1
        bne .s1
        dec P32+2
.s1:    dec P32+1
.s:     ldz #0
        lda [P32],z
        and #1
        sta SIGHTON
        rts

drawsight:
        lda CAMON               ; the camera elsewhere: all seen
        beq .on
        lda #1
        jmp fillvis
.on:    lda VCL                 ; the grid: the view and a square round it
        clc
        adc #2
        cmp #SG_W
        bcc .w
        lda #SG_W
.w:     sta GW
        lda VRL
        clc
        adc #2
        cmp #SG_W
        bcc .h
        lda #SG_W
.h:     sta GH
        sec                     ; its top left on the map
        lda CX0
        sbc #1
        sta GX0
        sec
        lda CY0
        sbc #1
        sta GY0
        jsr stopfill            ; each square's "stops sight" once
        ldx #0                  ; nothing seen yet
        lda #0
.z:     sta SEEN,x
        sta SEEN+256,x
        sta SEEN+512,x
        sta SEEN+768,x
        inx
        bne .z
        sec                     ; the Avatar's square: seen, the fill's start
        lda PX
        sbc GX0
        sta EX
        sec
        lda PY
        sbc GY0
        sta EY
        lda EX
        cmp GW
        lbcs .paint
        lda EY
        cmp GH
        lbcs .paint
        lda EX
        ldx EY
        jsr gidx
        lda #1
        sta (SNZ),y
        lda #0
        sta QH
        lda #2
        sta QT
        lda EX
        sta QX
        lda EY
        sta QY
.q:     lda QH                  ; the queue of squares to look from
        cmp QT
        lbeq .paint
        tax
        lda QX,x
        sta CXX
        lda QY,x
        sta CYY
        inc QH
        lda CXX                 ; a square that stops sight (not the Avatar's): seen, not seen through
        cmp EX
        bne .chk
        lda CYY
        cmp EY
        beq .spread
.chk:   lda CXX
        ldx CYY
        jsr gidx
        lda (SGZ),y
        bne .q
.spread:
        lda CXX                 ; left, right, up, down
        beq .r
        sec
        sbc #1
        ldx CYY
        jsr visit
.r:     lda CXX
        clc
        adc #1
        cmp GW
        bcs .u
        ldx CYY
        jsr visit
.u:     lda CYY
        beq .d
        sec
        sbc #1
        tax
        lda CXX
        jsr visit
.d:     lda CYY
        clc
        adc #1
        cmp GH
        bcs .dg
        tax
        lda CXX
        jsr visit
.dg:    lda CXX                 ; the diagonals too - Ultima 6's own fill goes all eight ways (Nuvie boundaryFill; issues.odt
        beq .dgr                ; 2026-12-29 - b1084)
        lda CYY
        beq .dl2
        sec
        sbc #1
        tax
        lda CXX
        sec
        sbc #1
        jsr visit
.dl2:   lda CYY
        clc
        adc #1
        cmp GH
        bcs .dgr
        tax
        lda CXX
        sec
        sbc #1
        jsr visit
.dgr:   lda CXX
        clc
        adc #1
        cmp GW
        bcs .dq
        lda CYY
        beq .dr2
        sec
        sbc #1
        tax
        lda CXX
        clc
        adc #1
        jsr visit
.dr2:   lda CYY
        clc
        adc #1
        cmp GH
        bcs .dq
        tax
        lda CXX
        clc
        adc #1
        jsr visit
.dq:    jmp .q
.paint:                         ; (b1084: no straight-line filter - Ultima 6 has none; it left ragged patches)
        lda #0                  ; every view square not seen (nor a wall beside what is seen): black
        sta PR
.pr:    lda PR
        cmp VRL
        bcs .o
        lda #0
        sta PC
.pc:    lda PC
        cmp VCL
        bcs .nr
        lda PC                  ; its grid square: + 1, + 1
        clc
        adc #1
        sta CXX
        lda PR
        clc
        adc #1
        sta CYY
        lda CXX
        ldx CYY
        jsr gidx
        lda (SNZ),y
        bne .np
        lda (SGZ),y              ; a wall beside an open seen square: shown
        beq .blk
        jsr wallshows
        bcs .np
.blk:   lda #0                  ; (b1045: into the table - the core draws it black, nothing on it)
        jsr setvis
        bra .np2
.np:    lda #1
        jsr setvis
.np2:   inc PC
        bra .pc
.nr:    inc PR
        bra .pr
.o:     rts
; the table ($5FD00 + PR x 32 + PC): A (1 seen, 0 not) for the view square PC, PR
setvis: pha
        lda PR
        lsr a
        lsr a
        lsr a
        clc
        adc #$fd
        sta VT32+1
        lda PR
        asl a
        asl a
        asl a
        asl a
        asl a
        ora PC
        sta VT32
        lda #5
        sta VT32+2
        lda #0
        sta VT32+3
        ldz #0
        pla
        sta [VT32],z
        rts
; every square of the table A (the camera elsewhere: all seen)
fillvis:
        sta T5
        lda #0
        sta VT32
        sta VT32+3
        lda #$fd
        sta VT32+1
        lda #5
        sta VT32+2
        ldz #0
.l:     lda T5
        sta [VT32],z
        inz
        bne .l
        inc VT32+1
        bne .l
        rts
; ---- true line of sight (U6GameWindow.U6Sight.cs SightRayReaches - b1050): every square the fill reached is seen only if the
; straight line (Bresenham's) from the Avatar gets there - nothing stopping sight on the squares between, and no slipping between
; two that meet at a corner. ----
rayfilter:
        lda #0
        sta RTY
.y:     lda RTY
        cmp GH
        bcs .o
        lda #0
        sta RTX
.x:     lda RTX
        cmp GW
        bcs .ny
        ldx RTY
        jsr gidx
        lda (SNZ),y
        beq .n
        lda RTX                 ; (the Avatar's own square: seen)
        cmp EX
        bne .t
        lda RTY
        cmp EY
        beq .n
.t:     jsr rayok
        bcs .n
        lda RTX
        ldx RTY
        jsr gidx
        lda #0
        sta (SNZ),y
.n:     inc RTX
        bra .x
.ny:    inc RTY
        bra .y
.o:     rts
; carry set: the line from EX, EY to RTX, RTY clear
rayok:  lda EX
        sta RX
        lda EY
        sta RY
        sec
        lda RTX
        sbc EX
        ldx #1
        bcs .xp
        eor #$ff
        adc #1
        ldx #$ff
.xp:    sta RDX
        stx RSX
        sec
        lda RTY
        sbc EY
        ldx #1
        bcs .yp
        eor #$ff
        adc #1
        ldx #$ff
.yp:    sta RDY
        stx RSY
        sec
        lda RDX
        sbc RDY
        sta RERR
.l:     lda RX
        sta RPX
        lda RY
        sta RPY
        lda RERR                ; e2 = 2 err
        asl a
        sta RE2
        clc                     ; e2 >= -dy: a step across
        adc RDY
        bmi .nxs
        sec
        lda RERR
        sbc RDY
        sta RERR
        clc
        lda RX
        adc RSX
        sta RX
.nxs:   sec                     ; e2 <= dx: a step down / up
        lda RDX
        sbc RE2
        bmi .nys
        clc
        lda RERR
        adc RDX
        sta RERR
        clc
        lda RY
        adc RSY
        sta RY
.nys:   lda RX                  ; a diagonal step between two that stop sight: blocked
        cmp RPX
        beq .nd
        lda RY
        cmp RPY
        beq .nd
        lda RX
        ldx RPY
        jsr gidx
        lda (SGZ),y
        beq .nd
        lda RPX
        ldx RY
        jsr gidx
        lda (SGZ),y
        beq .nd
        clc
        rts
.nd:    lda RX                  ; there: clear
        cmp RTX
        bne .mid
        lda RY
        cmp RTY
        bne .mid
        sec
        rts
.mid:   lda RX                  ; a square between that stops sight: blocked
        ldx RY
        jsr gidx
        lda (SGZ),y
        lbeq .l
        clc
        rts
RTX:    .byte 0
RTY:    .byte 0
RX:     .byte 0
RY:     .byte 0
RPX:    .byte 0
RPY:    .byte 0
RDX:    .byte 0
RDY:    .byte 0
RSX:    .byte 0
RSY:    .byte 0
RERR:   .byte 0
RE2:    .byte 0
; A, X: the grid square - seen it now and queued, if not yet
visit:  sta VX
        stx VY
        jsr gidx
        lda (SNZ),y
        bne .o
        lda #1
        sta (SNZ),y
        ldx QT
        cpx #255                ; (the queue full: seen, not looked from)
        beq .o
        lda VX
        sta QX,x
        lda VY
        sta QY,x
        inc QT
.o:     rts
; GP / SP = SEEN / STOPG rows, Y = the column, for grid square A, X (row X x 32 + A)
gidx:   sta T5
        txa
        sta T6
        lda #0
        sta T7
        ldy #5
.m:     asl T6
        rol T7
        dey
        bne .m
        clc
        lda #<SEEN
        adc T6
        sta SNZ
        lda #>SEEN
        adc T7
        sta SNZ+1
        clc
        lda #<STOPG
        adc T6
        sta SGZ
        lda #>STOPG
        adc T7
        sta SGZ+1
        ldy T5
        rts
; carry set: the stopping square CXX, CYY has an open seen square beside it (8 ways)
wallshows:
        ldx #7
.l:     lda CXX
        clc
        adc DX8,x
        cmp GW
        bcs .n
        sta T3
        lda CYY
        clc
        adc DY8,x
        cmp GH
        bcs .n
        phx
        tax
        lda T3
        jsr gidx
        plx
        lda (SNZ),y
        beq .n
        lda (SGZ),y
        bne .n
        sec
        rts
.n:     dex
        bpl .l
        clc
        rts
; the view square PC, PR painted black: its two 8-pixel columns of 16 lines (the core's cellfb: T3, T4; the right half +1600)
blackcell:
        lda PC
        sta COL
        lda PR
        sta ROW
        jsr cellfb
        lda T3
        sta L32
        lda T4
        sta L32+1
        jsr ptrbank             ; (the hidden view while it is drawn - b1049)
        ldx #2
.h:     ldz #0
        lda #0
.p:     sta [L32],z
        inz
        cpz #128
        bne .p
        clc
        lda L32
        adc #<1600
        sta L32
        lda L32+1
        adc #>1600
        sta L32+1
        dex
        bne .h
        rts

; STOPG: each grid square's "stops sight" (its cell's mark bit 15; not walkable and not water; a closed door; off the map)
stopfill:
        lda #0
        sta CYY
.r:     lda CYY
        cmp GH
        lbcs .doors
        lda #0
        sta CXX
.c:     lda CXX
        cmp GW
        lbcs .nr
        clc
        lda GX0
        adc CXX
        sta MX
        lda GX0+1
        adc #0
        sta MX+1
        clc
        lda GY0
        adc CYY
        sta MY
        lda GY0+1
        adc #0
        sta MY+1
        lda #1
        sta STV
        lda MX+1                ; off the map: stops
        bne .st
        lda MY+1
        bne .st
        lda MAPW+1
        bne .xw
        lda MX
        cmp MAPW
        bcs .st
.xw:    lda MAPH+1
        bne .yh
        lda MY
        cmp MAPH
        bcs .st
.yh:    jsr cellat              ; X its low byte, A its high (bit 7: the sight mark)
        sta T6
        and #$80
        bne .st
        lda T6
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
        and #3                  ; walkable or water: sight goes on
        bne .open
        bra .st
.open:  lda #0
        sta STV
.st:    lda CXX
        ldx CYY
        jsr gidx
        lda STV
        sta (SGZ),y
        inc CXX
        lbra .c
.nr:    inc CYY
        lbra .r
.doors: jsr objs0               ; the closed doors on this map in the grid: stop
.l:     lda CNT
        ora CNT+1
        beq .o
        ldz #6
        lda [Q32],z
        and #4+16+32+64
        cmp #4
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        sec
        sbc GX0
        cmp GW
        bcs .n
        sta T3
        ldz #2
        lda [Q32],z
        sec
        sbc GY0
        cmp GH
        bcs .n
        tax
        lda T3
        jsr gidx
        lda #1
        sta (SGZ),y
.n:     jsr objnext
        bra .l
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

VT32 = $b4                      ; (the table: far)
SNZ = $b0                       ; ((zp),y: the grids - bank 0, the overlay)
SGZ = $b2
DX8:    .byte 1, $ff, 0, 0, 1, 1, $ff, $ff
DY8:    .byte 0, 0, 1, $ff, 1, $ff, 1, $ff
STV:    .byte 0
GW:     .byte 0
GH:     .byte 0
GX0:    .word 0
GY0:    .word 0
EX:     .byte 0
EY:     .byte 0
CXX:    .byte 0
CYY:    .byte 0
VX:     .byte 0
VY:     .byte 0
QH:     .byte 0
QT:     .byte 0
PR:     .byte 0
PC:     .byte 0
MA:     .word 0
MB:     .word 0
MC:     .fill 3
MR:     .fill 3
QX:     .fill 256
QY:     .fill 256
SEEN:   .fill SG_W*SG_W
STOPG:  .fill SG_W*SG_W
