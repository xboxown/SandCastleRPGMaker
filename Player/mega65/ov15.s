; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 15 - night and light (the IIgs's look.s DarkCompute / DarkPaint /
; DarkLevel - Engine/U6Lighting.cs, Nuvie's original lighting): by day none; at dusk, night and dawn every cell of the view
; dark but for globes of light added up (at most 4): the Avatar's (the hour's level - night 4, dusk and dawn stepping it; a
; lit light carried: 8) and each lit light on the map's (a candle-sized one 2, brighter 3). A cell's 0-4: black, three
; quarters, half, a quarter dark, lit - a 2 x 2 dither. EXT 12 DAYNIGHT: this level till the hour is over. b962. (Caves,
; worn magic light, the Light spell, the line of sight: with their ports.)
        jmp darkpaint           ; +0 the drawn view shaded (the core's drawview, DKCHK on)
        jmp xtdaynight          ; +3 EXT 12

; EXT 12 DAYNIGHT level (3 bytes): Change Day/Night - the darkness this level (0 day, 7 dusk, 4 night) till the hour is over
xtdaynight:
        ldz #2
        lda [TALKW],z
        sta DNOVL
        lda HOUR
        sta DNOVH
        lda #1
        sta DKCHK
        jsr drawview
        lda #3
        jsr tpcadd
        jmp runtalk

; A = the darkness level now: 0 day; 10 - step at dusk, 5 + step at dawn (step 0-5); 4 night
darklevel:
        lda DNOVH               ; Change Day/Night: till the hour is over
        cmp HOUR
        bne .no
        lda DNOVL
        rts
.no:    lda #$ff
        sta DNOVH
        lda #M_DAYNIGHT         ; on, dawn, day, dusk, night (words)
        jsr part
        ldz #0
        lda [P32],z
        bne .on
        rts
.on:    ldz #2
        lda [P32],z
        jsr min60
        sta DAWN
        stx DAWN+1
        ldz #4
        lda [P32],z
        jsr min60
        sta DAY
        stx DAY+1
        ldz #6
        lda [P32],z
        jsr min60
        sta DUSK
        stx DUSK+1
        ldz #8
        lda [P32],z
        jsr min60
        sta NIGHT
        stx NIGHT+1
        lda DAY                 ; (the day after the dawn, the night after the dusk: at least a minute)
        ldx DAY+1
        jsr leq_dawn
        bcc .d2
        clc
        lda DAWN
        adc #1
        sta DAY
        lda DAWN+1
        adc #0
        sta DAY+1
.d2:    lda NIGHT
        ldx NIGHT+1
        jsr leq_dusk
        bcc .n2
        clc
        lda DUSK
        adc #1
        sta NIGHT
        lda DUSK+1
        adc #0
        sta NIGHT+1
.n2:    lda HOUR                ; now, in minutes
        jsr min60
        clc
        adc MINUTE
        sta NOW
        txa
        adc #0
        sta NOW+1
        jsr spanday             ; day: DAY <= now < DUSK
        bcc .ndy
        lda #0
        rts
.ndy:   jsr spandusk            ; dusk: 10 - step
        bcc .ndu
        jsr step
        sta T5
        sec
        lda #10
        sbc T5
        rts
.ndu:   jsr spandawn            ; dawn: 5 + step
        bcc .night
        jsr step
        clc
        adc #5
        rts
.night: lda #4
        rts
; A, X = A x 60
min60:  sta T5
        lda #0
        sta MN
        sta MN+1
        ldx T5
        beq .o
.l:     clc
        lda MN
        adc #60
        sta MN
        bcc .n
        inc MN+1
.n:     dex
        bne .l
.o:     lda MN
        ldx MN+1
        rts
; carry set: A, X <= DAWN / DUSK
leq_dawn:
        cpx DAWN+1
        bne .c
        cmp DAWN
        beq .y
.c:     bcc .y
        clc
        rts
.y:     sec
        rts
leq_dusk:
        cpx DUSK+1
        bne .c
        cmp DUSK
        beq .y
.c:     bcc .y
        clc
        rts
.y:     sec
        rts
; carry set: SA <= NOW < SB (SA, SB: the span's ends; SPAN0 kept: the start, SPANL: its length)
inspan: lda NOW+1
        cmp SA+1
        bne .a
        lda NOW
        cmp SA
.a:     bcc .no                 ; now < start
        lda NOW+1
        cmp SB+1
        bne .b
        lda NOW
        cmp SB
.b:     bcs .no                 ; now >= end
        sec
        rts
.no:    clc
        rts
spanday:
        lda DAY
        sta SA
        lda DAY+1
        sta SA+1
        lda DUSK
        sta SB
        lda DUSK+1
        sta SB+1
        jmp inspan
spandusk:
        lda DUSK
        sta SA
        lda DUSK+1
        sta SA+1
        lda NIGHT
        sta SB
        lda NIGHT+1
        sta SB+1
        jmp inspan
spandawn:
        lda DAWN
        sta SA
        lda DAWN+1
        sta SA+1
        lda DAY
        sta SB
        lda DAY+1
        sta SB+1
        jmp inspan
; A = the step 0-5 of NOW into SA..SB: (now - SA) x 6 / (SB - SA), at most 5
step:   sec
        lda NOW
        sbc SA
        sta T5
        lda NOW+1
        sbc SA+1
        sta T6
        lda T5                  ; x 6
        sta MN
        lda T6
        sta MN+1
        asl MN
        rol MN+1
        clc
        lda MN
        adc T5
        sta MN
        lda MN+1
        adc T6
        sta MN+1
        asl MN
        rol MN+1
        sec                     ; the span's length
        lda SB
        sbc SA
        sta T5
        lda SB+1
        sbc SA+1
        sta T6
        ldx #0
.l:     lda MN+1
        cmp T6
        bne .c
        lda MN
        cmp T5
.c:     bcc .d
        sec
        lda MN
        sbc T5
        sta MN
        lda MN+1
        sbc T6
        sta MN+1
        inx
        cpx #5
        bcc .l
.d:     txa
        rts

; ---- the view shaded ----
darkpaint:
        lda CAMON               ; the camera elsewhere: a cutscene - full light
        beq .dl
        rts
.dl:    jsr darklevel
        cmp #0
        bne .dark
        rts
.dark:  sta AVLVL
        lda LIGHTLEFT           ; the Light spell: as a light carried
        bne .lit
        lda MGLIGHT             ; a worn magic light (overlay 8 - worn.s): the same
        bne .lit
        jsr carried             ; a lit light carried: at least 8
        bcc .nl
.lit:
        lda AVLVL
        cmp #8
        bcs .nl
        lda #8
        sta AVLVL
.nl:    ldx #0                  ; no light yet
        lda #0
.z:     sta SHADE,x
        inx
        bne .z
        sec                     ; the Avatar's globe: its view cell
        lda PX
        sbc CX0
        sta GLX
        sec
        lda PY
        sbc CY0
        sta GLY
        lda AVLVL
        jsr addglobe
        jsr maplights           ; each lit light on the map
        lda #0                  ; the cells shaded
        sta ROW
.r:     lda #0
        sta COL
.c:     lda ROW                 ; its shade: SHADE + ROW x VCL + COL
        ldx VCL
        jsr mul8
        clc
        adc COL
        tax
        lda SHADE,x
        cmp #4
        bcs .n
        sta SH
        jsr shadecell
.n:     inc COL
        lda COL
        cmp VCL
        bne .c
        inc ROW
        lda ROW
        cmp VRL
        bne .r
        rts
; A = A x X (8 bits)
mul8:   sta T5
        lda #0
        cpx #0
        beq .o
.l:     clc
        adc T5
        dex
        bne .l
.o:     rts

; the cell COL, ROW darkened by SH (0 black; 1 a quarter lit; 2 half; 3 three quarters): its two 8-pixel columns, 16 lines
shadecell:
        jsr cellfb              ; T3, T4: its framebuffer offset
        lda T3
        sta L32
        lda T4
        sta L32+1
        jsr ptrbank             ; (the screen, or the hidden view while it is drawn - b1049)
        lda #0
        sta HALF
.h:     ldz #0
        lda #0
        sta LN
.y:     ldx #0
.x:     lda SH                  ; keep this pixel? (x: the cell's, parity; the line's parity)
        beq .blk
        cmp #2
        beq .s2
        bcs .s3
        lda LN                  ; 1: odd lines, even pixels
        and #1
        beq .blk
        txa
        and #1
        bne .blk
        bra .keep
.s2:    txa                     ; 2: a checker
        eor LN
        and #1
        beq .blk
        bra .keep
.s3:    lda LN                  ; 3: odd lines all, even lines odd pixels
        and #1
        bne .keep
        txa
        and #1
        bne .keep
.blk:   lda #0
        sta [L32],z
.keep:  inz
        inx
        cpx #8
        bne .x
        inc LN
        lda LN
        cmp #16
        bne .y
        lda HALF                ; the cell's right half: the next 8-pixel column (+1600)
        bne .o
        inc HALF
        clc
        lda L32
        adc #<1600
        sta L32
        lda L32+1
        adc #>1600
        sta L32+1
        bra .h
.o:     rts

; a globe of level A at the view's cell GLX, GLY (Nuvie's TileGlobe): added into SHADE (each cell at most 4)
addglobe:
        cmp #1
        bcs .a
        rts
.a:     cmp #11
        bcc .b
        lda #10
.b:     sta GLL
        sec
        sbc #1
        asl a
        tax
        lda GLOBEOFF,x
        sta GLP
        lda GLOBEOFF+1,x
        sta GLP+1
        lda GLL                 ; half-width: level - 1, at most 5
        cmp #6
        bcc .r
        lda #6
.r:     sec
        sbc #1
        sta GLR
        asl a
        clc
        adc #1
        sta GLS
        lda #0
        sta GLJ
.j:     lda GLJ
        cmp GLS
        bcc .j1
        rts
.j1:    clc                     ; its row in the view
        lda GLY
        adc GLJ
        sec
        sbc GLR
        bmi .nj
        cmp VRL
        bcs .nj
        ldx VCL
        jsr mul8
        sta GLROW
        lda #0
        sta GLI
.i:     lda GLI
        cmp GLS
        bcs .nj
        clc
        lda GLX
        adc GLI
        sec
        sbc GLR
        bmi .ni
        cmp VCL
        bcs .ni
        clc
        adc GLROW
        sta GLC
        clc                     ; GLOBEDATA + GLP + GLI
        lda #<GLOBEDATA
        adc GLP
        sta GPTR
        lda #>GLOBEDATA
        adc GLP+1
        sta GPTR+1
        clc
        lda GPTR
        adc GLI
        sta GPTR
        bcc .g
        inc GPTR+1
.g:     lda GPTR
        sta .rd+1
        lda GPTR+1
        sta .rd+2
.rd:    lda $ffff
        beq .ni
        ldx GLC
        clc
        adc SHADE,x
        cmp #5
        bcc .st
        lda #4
.st:    sta SHADE,x
.ni:    inc GLI
        bra .i
.nj:    inc GLJ
        clc                     ; the next row of the globe: GLP + GLS
        lda GLP
        adc GLS
        sta GLP
        lbcc .j
        inc GLP+1
        lbra .j

; carry set: the Avatar carries a lit light (Other $F000 - not a special $FFFx, bits 9-11 clear, lit $100)
carried:
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        ldz #14
        lda [Q32],z
        inz
        and [Q32],z
        cmp #$ff
        bne .n
        jsr islit
        bcs .y
.n:     jsr objs1
        bra .l
.no:    clc
        rts
.y:     sec
        rts
; carry set: Q32 is a lit light (Other: $Fxxx, not $FFFC+, bits 9-11 clear, bit 8 set) - A its reach (bits 0-3)
islit:  ldz #11
        lda [Q32],z
        cmp #$ff
        bne .a
        ldz #10
        lda [Q32],z
        cmp #$fc
        bcs .no
        ldz #11
        lda [Q32],z
.a:     and #$f0
        cmp #$f0
        bne .no
        lda [Q32],z
        and #$0e
        bne .no
        lda [Q32],z
        and #1
        beq .no
        ldz #10
        lda [Q32],z
        and #$0f
        sec
        rts
.no:    clc
        rts
; each lit light on this map in or near the view: a globe (reach 1-2: 2, more: 3)
maplights:
        jsr objs0
.l:     lda CNT
        ora CNT+1
        bne .one
        rts
.one:   ldz #6
        lda [Q32],z
        and #96
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        jsr islit
        bcc .n
        cmp #3
        lda #2
        bcc .lv
        lda #3
.lv:    sta GLV
        ldz #0                  ; its view cell (a globe reaches 2 beyond the view)
        lda [Q32],z
        sec
        sbc CX0
        sta GLX
        ldz #2
        lda [Q32],z
        sec
        sbc CY0
        sta GLY
        lda GLX
        clc
        adc #3
        cmp #24
        bcs .n
        lda GLY
        clc
        adc #3
        cmp #24
        bcs .n
        lda GLV
        jsr addglobe
.n:     jsr objs1
        bra .l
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

DAWN:   .word 0
DAY:    .word 0
DUSK:   .word 0
NIGHT:  .word 0
NOW:    .word 0
SA:     .word 0
SB:     .word 0
MN:     .word 0
AVLVL:  .byte 0
SH:     .byte 0
HALF:   .byte 0
LN:     .byte 0
GLX:    .byte 0
GLY:    .byte 0
GLL:    .byte 0
GLP:    .word 0
GLR:    .byte 0
GLS:    .byte 0
GLJ:    .byte 0
GLI:    .byte 0
GLROW:  .byte 0
GLC:    .byte 0
GLV:    .byte 0
GPTR:   .word 0
SHADE:  .fill 256
GLOBEOFF: .word 0,1,10,35,84,165,286,407,528,649
GLOBEDATA:
          .byte 1,1,1,1,1,2,1,1,1,1,0,1,1,1,0,1,2,2,2,1,1,2,3,2,1,1,2,2,2,1,0,1,1,1,0,0,0,1,1,1
          .byte 0,0,0,1,2,2,2,1,0,1,2,3,3,3,2,1,1,2,3,4,3,2,1,1,2,3,3,3,2,1,0,1,2,2,2,1,0,0,0,1
          .byte 1,1,0,0,0,0,0,1,1,1,0,0,0,0,1,1,2,2,2,1,1,0,0,1,2,3,3,3,2,1,0,1,2,3,4,4,4,3,2,1
          .byte 1,2,3,4,4,4,3,2,1,1,2,3,4,4,4,3,2,1,0,1,2,3,3,3,2,1,0,0,1,1,2,2,2,1,1,0,0,0,0,1
          .byte 1,1,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,1,1,2,2,2,1,1,0,0,0,1,2,2,3,3,3,2,2,1,0,0,1
          .byte 2,3,4,4,4,3,2,1,0,1,2,3,4,4,4,4,4,3,2,1,1,2,3,4,4,4,4,4,3,2,1,1,2,3,4,4,4,4,4,3
          .byte 2,1,0,1,2,3,4,4,4,3,2,1,0,0,1,2,2,3,3,3,2,2,1,0,0,0,1,1,2,2,2,1,1,0,0,0,0,0,0,1
          .byte 1,1,0,0,0,0,0,0,1,1,2,2,2,1,1,0,0,0,1,2,2,3,3,3,2,2,1,0,1,2,3,3,4,4,4,3,3,2,1,1
          .byte 2,3,4,4,4,4,4,3,2,1,2,3,4,4,4,4,4,4,4,3,2,2,3,4,4,4,4,4,4,4,3,2,2,3,4,4,4,4,4,4
          .byte 4,3,2,1,2,3,4,4,4,4,4,3,2,1,1,2,3,3,4,4,4,3,3,2,1,0,1,2,2,3,3,3,2,2,1,0,0,0,1,1
          .byte 2,2,2,1,1,0,0,2,2,2,2,3,3,3,2,2,2,2,2,2,3,3,4,4,4,3,3,2,2,2,3,4,4,4,4,4,4,4,3,2
          .byte 2,3,4,4,4,4,4,4,4,3,2,3,4,4,4,4,4,4,4,4,4,3,3,4,4,4,4,4,4,4,4,4,3,3,4,4,4,4,4,4
          .byte 4,4,4,3,2,3,4,4,4,4,4,4,4,3,2,2,3,4,4,4,4,4,4,4,3,2,2,2,3,3,4,4,4,3,3,2,2,2,2,2
          .byte 2,3,3,3,2,2,2,2,3,3,3,3,4,4,4,3,3,3,3,3,3,4,4,4,4,4,4,4,3,3,3,4,4,4,4,4,4,4,4,4
          .byte 3,3,4,4,4,4,4,4,4,4,4,3,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4
          .byte 4,4,4,4,4,3,4,4,4,4,4,4,4,4,4,3,3,4,4,4,4,4,4,4,4,4,3,3,3,4,4,4,4,4,4,4,3,3,3,3
          .byte 3,3,4,4,4,3,3,3,3,3,3,3,4,4,4,4,4,3,3,3,3,4,4,4,4,4,4,4,4,4,3,3,4,4,4,4,4,4,4,4
          .byte 4,3,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4
          .byte 4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,3,4,4,4,4,4,4,4,4,4,3,3,4,4,4,4,4,4,4,4,4,3,3
          .byte 3,3,4,4,4,4,4,3,3,3
