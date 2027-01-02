; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 56: the mouse (the IIgs's mouse.s - U6GameWindow.U6Levels.cs "The mouse"): a
; 1351-style mouse in port 1 (the SID's POT X / POT Y for its moves, the port's fire line for the left button - documented
; registers only), every 2 frames from the core's idle loop. Its pointer: VIC sprite 7 (an arrow at $5FC00, its pointer table at
; $5FC40 - the VIC-IV's sprite pointer address, 16-bit pointers), shown once the mouse first moves (no mouse: nothing at all).
; A click: walking - a HUD command button (its verb's key), the map: Look at that square (a double click on the same square
; within half a second: someone - Talk, in combat Attack; a thing - Use); a verb's cursor up: that square picked; "<more>",
; Press a key, Acknowledgments: go on. b1044.
        jmp mousepoll           ; +0 every 2 frames
SPRIMG = $5fc00
SPRTAB = $5fc40
XOFF   = 24                     ; (the screen's left edge in sprite coordinates)
YOFF   = 50
VERB_LOOK = 1
VERB_USE  = 3
VERB_TALK = 4
VERB_ATTACK = 7
MP32 = $b0

mousepoll:
        lda $d419               ; no mouse (b1045): the lines float - $FF, or $00 after the disk's work; not a move
        beq .nom
        cmp #$ff
        beq .nom
        lda $d41a
        beq .nom
        cmp #$ff
        bne .yes
.nom:   jmp .btn
.yes:   lda $d419               ; the moves since the last time (1351: 7-bit counters, bit 0 noise)
        ldy OLDX
        jsr movchk
        sty OLDX
        sta DX
        lda $d41a
        ldy OLDY
        jsr movchk
        sty OLDY
        eor #$ff                ; (up is +)
        clc
        adc #1
        sta DY
        lda DX
        ora DY
        beq .btn
        lda SEEN                ; the first move: the pointer shown
        bne .mv
        jsr pointeron
.mv:    lda DX                  ; x: 0-319
        jsr sx16
        clc
        lda MX0
        adc T3
        sta MX0
        lda MX0+1
        adc T4
        sta MX0+1
        bpl .x1
        lda #0
        sta MX0
        sta MX0+1
.x1:    lda MX0+1
        beq .x2
        lda MX0
        cmp #<320
        bcc .x2
        lda #<319
        sta MX0
.x2:    lda DY                  ; y: 0-199
        clc
        adc MY0
        bit DY
        bpl .yp
        bcs .y2                 ; (still above 0)
        lda #0
        bra .y2
.yp:    bcs .yb
        cmp #200
        bcc .y2
.yb:    lda #199
.y2:    sta MY0
        jsr pointerat
.btn:   lda SEEN
        bne .b
        rts
.b:     lda $dc03               ; the left button: port 1's fire line (the keyboard's columns off, port B an input - the
        pha                     ; disk's work can leave it an output - a moment)
        lda #0
        sta $dc03
        lda $dc00
        pha
        lda #$ff
        sta $dc00
        lda $dc01
        tax
        pla
        sta $dc00
        pla
        sta $dc03
        txa
        and #$10
        eor #$10                ; 1: down
        cmp BDOWN
        beq .o
        sta BDOWN
        cmp #0
        beq .o
        jmp click
.o:     rts
; the 1351's counter A against the last Y: A = the move (signed), Y = the new
movchk: sta NEWV
        sty OLDV
        sec
        sbc OLDV
        and #%01111111
        cmp #%01000000
        bcs .neg
        lsr a
        beq .zero
        ldy NEWV
        rts
.neg:   ora #%11000000
        cmp #$ff
        beq .zero
        sec
        ror a
        ldy NEWV
        rts
.zero:  lda #0
        ldy NEWV
        rts
; T3 / T4 = A sign-extended
sx16:   sta T3
        lda #0
        bit T3
        bpl .p
        lda #$ff
.p:     sta T4
        rts

; the pointer: an arrow in sprite 7
pointeron:
        lda #1
        sta SEEN
        lda #<SPRIMG            ; the arrow
        sta MP32
        lda #>SPRIMG
        sta MP32+1
        lda #(SPRIMG >> 16)
        sta MP32+2
        lda #0
        sta MP32+3
        ldz #0
        ldx #0
.c:     lda ARROW,x
        sta [MP32],z
        inz
        inx
        cpx #64
        bne .c
        lda #<SPRTAB            ; sprite 7's pointer: $5FC00 / 64 (16-bit pointers)
        sta MP32
        lda #>SPRTAB
        sta MP32+1
        ldz #14
        lda #<(SPRIMG / 64)
        sta [MP32],z
        inz
        lda #>(SPRIMG / 64)
        sta [MP32],z
        lda #<SPRTAB            ; the VIC-IV's sprite pointer address
        sta $d06c
        lda #>SPRTAB
        sta $d06d
        lda #((SPRTAB >> 16) | $80)
        sta $d06e
        lda #1                  ; white
        sta $d02e
        lda $d01c               ; one colour, not expanded, in front
        and #$7f
        sta $d01c
        lda $d017
        and #$7f
        sta $d017
        lda $d01d
        and #$7f
        sta $d01d
        lda $d01b
        and #$7f
        sta $d01b
        lda #160
        sta MX0
        lda #0
        sta MX0+1
        lda #100
        sta MY0
        jsr pointerat
        lda $d015
        ora #$80
        sta $d015
        rts
pointerat:
        clc
        lda MX0
        adc #XOFF
        sta $d00e
        lda MX0+1
        adc #0
        beq .lo
        lda $d010
        ora #$80
        bra .hi
.lo:    lda $d010
        and #$7f
.hi:    sta $d010
        clc
        lda MY0
        adc #YOFF
        sta $d00f
        rts

; ---- a click (the left button down) ----
click:  lda MODE                ; walking, a verb's cursor, the grid's: a long bag's arrows clicked - it scrolls a row (b1191: no wheel)
        beq .bk
        cmp #4
        beq .bk
        cmp #5
        bne .bn
.bk:    jsr bagarrow
        bcc .bn
        rts
.bn:    lda MODE
        cmp #13                 ; Acknowledgments, Press a key, <more>: go on
        beq .any
        cmp #7
        beq .any
        cmp #10
        beq .any
        cmp #4
        beq .cursor
        cmp #0
        beq .walk
        rts
.any:   lda #' '
        sta PENDKEY
        rts
.cursor: jsr inview             ; a verb's cursor: that square picked
        bcs .cv
        rts
.cv:    lda #0
        jsr pickcell
        lda #13
        sta PENDKEY
        rts
.walk:  jsr button              ; a HUD command button: its verb's key
        bcc .nb
        sta PENDKEY
        rts
.nb:    jsr inview
        bcs .map
        rts
.map:   sec                     ; a double click: the same square within half a second
        lda FRAMES
        sbc CTICK
        sta T5
        lda FRAMES
        sta CTICK
        lda T5
        cmp #25
        bcs .single
        lda NX
        cmp LCX
        bne .single
        lda NY
        cmp LCY
        bne .single
        lda #$ff                ; (no triple)
        sta LCX
        lda #1                  ; what is there: someone - talk (in combat: attack), a thing - use
        jsr pickcell
        cmp #2
        bne .thing
        lda #VERB_TALK
        ldx COMBATON
        beq .verb
        lda #VERB_ATTACK
        bra .verb
.thing: cmp #3
        bne .look
        lda #VERB_USE
        bra .verb
.single: lda NX
        sta LCX
        lda NY
        sta LCY
.look:  lda #VERB_LOOK          ; a click: Look at that square
.verb:  sta VB
        lda NX                  ; (startverb puts the cursor on the Avatar)
        pha
        lda NY
        pha
        lda #6
        jsr ovload
        lda VB
        jsr OV+0
        pla
        sta NY
        pla
        sta NX
        lda #0
        jsr pickcell
        lda #13
        sta PENDKEY
        rts
; overlay 6 +12: the cursor onto NX, NY (A 1: KIND of what is there, back in A)
pickcell:
        sta OVA
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #6
        jmp ovcall
; carry set: the pointer is on the view - NX, NY its square
inview: sec
        lda MX0
        sbc VXL
        sta T3
        lda MX0+1
        sbc #0
        bmi .no
        bne .no
        lda T3
        lsr a
        lsr a
        lsr a
        lsr a
        cmp VCL
        bcs .no
        clc
        adc CX0
        sta NX
        sec
        lda MY0
        sbc VYL
        bcc .no
        lsr a
        lsr a
        lsr a
        lsr a
        cmp VRL
        bcs .no
        clc
        adc CY0
        sta NY
        sec
        rts
.no:    clc
        rts
; carry set: the pointer is on one of the HUD's command buttons - A its key (GAME.DAT: after the weapons, 16 at most: key, x, y,
; w, h words)
; the click on the arrows' column just right of the grid (overlay 8 keeps it at $10D4-$10D7): its top half a row up, the bottom half
; down ($10C0 the first row shown, $10C1 the last it can be); carry set if it was on it - the grid drawn again ($10D0)
bagarrow:
        lda $10d7
        beq .no
        lda $10c1
        beq .no
        sec
        lda MX0
        sbc $10d4
        sta T5
        lda MX0+1
        sbc $10d5
        bne .no
        lda T5
        cmp #12
        bcs .no
        sec
        lda MY0
        sbc $10d6
        bcc .no
        cmp $10d7
        bcs .no
        sta T5
        lda $10d7
        lsr a
        cmp T5
        bcc .dn
        beq .dn
        lda $10c0
        beq .yes
        dec $10c0
        bra .set
.dn:    lda $10c0
        cmp $10c1
        bcs .yes
        inc $10c0
.set:   lda #1
        sta $10d0
.yes:   sec
        rts
.no:    clc
        rts
button: lda #M_WEAPONS
        jsr part
        ldz #0                  ; past the weapons (8 bytes each)
        lda [P32],z
        asl a
        asl a
        asl a
        clc
        adc #2
        sta T3
        lda #0
        rol a
        sta T4
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .a
        inc P32+2
.a:     ldz #0
        lda [P32],z
        sta BN
        clc
        lda P32
        adc #2
        sta P32
        bcc .l
        inc P32+1
        bne .l
        inc P32+2
.l:     lda BN
        beq .no
        sec                     ; x - its x within its w
        lda MX0
        ldz #2
        sbc [P32],z
        sta T3
        lda MX0+1
        inz
        sbc [P32],z
        bne .n
        lda T3
        ldz #6
        cmp [P32],z
        bcs .n
        sec
        lda MY0
        ldz #4
        sbc [P32],z
        bcc .n
        ldz #8
        cmp [P32],z
        bcs .n
        ldz #0
        lda [P32],z
        sec
        rts
.n:     clc
        lda P32
        adc #10
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     dec BN
        bra .l
.no:    clc
        rts

ARROW:  .byte %11000000,0,0
        .byte %11100000,0,0
        .byte %11110000,0,0
        .byte %11111000,0,0
        .byte %11111100,0,0
        .byte %11111110,0,0
        .byte %11111111,0,0
        .byte %11111111,%10000000,0
        .byte %11111100,0,0
        .byte %11011100,0,0
        .byte %10001110,0,0
        .byte %00001110,0,0
        .byte %00000111,0,0
        .byte %00000111,0,0
        .fill 22
SEEN:   .byte 0
OLDX:   .byte 0
OLDY:   .byte 0
NEWV:   .byte 0
OLDV:   .byte 0
DX:     .byte 0
DY:     .byte 0
MX0:    .word 160
MY0:    .byte 100
BDOWN:  .byte 0
CTICK:  .byte 0
LCX:    .byte $ff
LCY:    .byte $ff
VB:     .byte 0
BN:     .byte 0
