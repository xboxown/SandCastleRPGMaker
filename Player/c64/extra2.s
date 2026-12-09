; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player's third part, at $D000-$DFFF: the RAM under the I/O chips (the VIC sees
; nothing there in bank 3 - no character ROM; the people's looks end at $CFFF). It runs with the I/O and the kernal switched out and
; no interrupts (extra.s dbank calls it; the NMI vector in RAM is an RTI), so it never touches a chip: the 3D dungeons' drawing
; and walls. Loaded at the start through MAPAREA (extra.s xinit) - a hidden chunk of the disk (DATA+107). Built after extra.s:
; mainsyms.s and extrasyms.s hold their labels.

        .include "mainsyms.s"
        .include "extrasyms.s"

; ---- Ultima 5's 3D dungeons on the Commodore 64 (U6GameWindow.Dungeon3D.cs, Editor/DungeonRenderer.cs; flat colours - the
; C64's limit): a map marked "3D dungeon" is seen from the party's eyes - its walls on the edges between squares (the map chunk:
; MAPAREA+24 a dungeon, +25 the north edges, +27 the west edges - (width + 1) x (height + 1) slots each, +29 the 48 slots: look
; (bit 7 seen, the low 4 its colour), kind, key's name; +31 the ceiling's colour * 16 + the floor's). The view's 22 x 22 cells:
; each in a ring of depth (planes 11, 8, 5, 3, 1 cells from the middle - 45 degrees) and a zone (a side wall, the ceiling or floor,
; or the diagonal between them - two colours, a triangle each). Up walks ahead, Down steps back, Left and Right turn.

dvw     = 22                    ; the view: 22 x 22 cells

* = $d000
        jmp d2view              ; $D000: the view's 22 x 22 cells
        jmp dgather             ; $D003: the walls round the party (dfront, dsides, dlat, dfk)
        jmp dstops              ; $D006: does the edge on way A of (dex, dey) stop dwho? A 1 yes, 0 no

d2view: jsr dgather
        lda #0
        sta dcy
.row:   lda dcy                 ; ay: the cell's rows from the middle (0 - 10)
        cmp #11
        bcs .ylo
        eor #$ff
        clc
        adc #11
        jmp .ys
.ylo:   sec
        sbc #11
.ys:    sta day
        lda #0
        sta dcx
.col:   lda dcx
        cmp #11
        bcs .xlo
        eor #$ff
        clc
        adc #11
        jmp .xs
.xlo:   sec
        sbc #11
.xs:    sta dax
        jsr dcell
        inc dcx
        lda dcx
        cmp #dvw
        bne .col
        inc dcy
        lda dcy
        cmp #dvw
        bne .row
        rts

; one cell (dcx, dcy; dax, day): its colours and pattern, then put

dcell:  lda dax                 ; m = the larger: its ring
        cmp day
        bcs .m
        lda day
.m:     tax
        lda dring,x
        sta dr
        cmp dfk
        beq .near
        bcc .near
        ldx dfk                 ; behind the nearest wall ahead: that wall
        lda dfront,x
        jmp dsolid
.near:  cmp #4
        bne .zone
        lda #0                  ; the far dark
        jmp dsolid
.zone:  lda dax
        cmp day
        beq .diag
        bcc .cf
        jsr dside
        jmp dsolid
.cf:    jsr dceil
        jmp dsolid
.diag:  jsr dside               ; the side's colour (hi), the ceiling's / floor's (lo) - a triangle each
        asl
        asl
        asl
        asl
        sta dt
        jsr dceil
        ora dt
        sta dt
        ldx #1                  ; which triangle: the quadrant
        lda dcx
        cmp #11
        bcc .ql
        inx
.ql:    lda dcy
        cmp #11
        bcc .qu
        inx
        inx
.qu:    lda dt
        jmp dput

dsolid: asl                     ; one colour: pattern 0 (all %01 - the screen matrix's high nibble)
        asl
        asl
        asl
        ldx #0
; put cell (dcx, dcy): pattern X (0 solid, 1 - 4 a triangle), screen matrix A
dput:   pha
        ldy dcy
        lda rowsclo,y
        clc
        adc dcx
        sta scr
        lda rowschi,y
        adc #0
        sta scr+1
        pla
        ldy #0
        sta (scr),y
        lda dcx                 ; the bitmap: row + column * 8
        asl
        asl
        asl
        ldy dcy
        clc
        adc rowbmlo,y
        sta dst
        lda rowbmhi,y
        adc #0
        sta dst+1
        txa
        asl
        asl
        asl
        tax
        ldy #0
.b:     lda dpats,x
        sta (dst),y
        inx
        iny
        cpy #8
        bne .b
        rts

; a side zone cell: its side wall (depth dr, left or right), else the square beside's wall ahead (below its plane), else the
; ceiling / floor - A a colour
dside:  ldx dr
        lda dcx
        cmp #11
        bcc .l
        inx
        inx
        inx
        inx
.l:     lda dsides,x
        bpl .x
        lda dlat,x
        bmi dceil
        ldy dr
        lda day
        cmp dplane+1,y
        bcs dceil
        lda dlat,x
.x:     rts
; the ceiling's (above the middle) or the floor's colour
dceil:  lda MAPAREA+31
        ldy dcy
        cpy #11
        bcc .c
        and #$0f
        rts
.c:     lsr
        lsr
        lsr
        lsr
        rts

; the walls round the party, depths 0 - 3: ahead (dfront), each side (dsides: 4 left, 4 right), the squares beside's ahead
; (dlat); a colour, or $FF none. dfk: the nearest wall ahead (4: none)

dgather:
        ldx dfac
        lda wayx,x
        sta dfx
        lda wayy,x
        sta dfy
        txa
        clc
        adc #1
        and #3
        tax
        lda wayx,x
        sta drx
        lda wayy,x
        sta dry
        lda #4
        sta dfk
        lda px
        sta dsx
        lda py
        sta dsy
        ldx #0
.k:     stx dk
        lda dfac                ; ahead
        ldy #0
        jsr dlook
        ldx dk
        sta dfront,x
        cmp #$80                ; ($FF: no wall ahead)
        bcs .nf
        cpx dfk
        bcs .nf
        stx dfk
.nf:    lda dfac                ; left
        clc
        adc #3
        and #3
        ldy #0
        jsr dlook
        ldx dk
        sta dsides,x
        lda dfac                ; right
        clc
        adc #1
        and #3
        ldy #0
        jsr dlook
        ldx dk
        sta dsides+4,x
        lda dfac                ; the square to the left: its wall ahead
        ldy #255
        jsr dlook
        ldx dk
        sta dlat,x
        lda dfac                ; to the right
        ldy #1
        jsr dlook
        ldx dk
        sta dlat+4,x
        lda dsx                 ; the next square ahead
        clc
        adc dfx
        sta dsx
        lda dsy
        clc
        adc dfy
        sta dsy
        inx
        cpx #4
        bne .k
        rts

; the edge on way A (0 N, 1 E, 2 S, 3 W) of square (dsx, dsy) + Y * right: its colour ($FF none / not seen)
dlook:  sta dway
        lda dsx
        sta dex
        lda dsy
        sta dey
        cpy #0
        beq .e
        tya                     ; (+1 or -1 times right)
        bmi .m
        lda dex
        clc
        adc drx
        sta dex
        lda dey
        clc
        adc dry
        sta dey
        jmp .e
.m:     lda dex
        sec
        sbc drx
        sta dex
        lda dey
        sec
        sbc dry
        sta dey
.e:     lda dway
        jsr dedge
        beq .none
        jsr dslot
        ldy #0
        lda (xp),y              ; its look: bit 7 seen
        bpl .none
        and #$0f
        rts
.none:  lda #$ff
        rts

; the slot (A, flags) on way A of square (dex, dey): N - its north edge; S - the next one down's; W - its west edge; E - the next one's
dedge:  ldx dex
        ldy dey
        cmp #1
        beq .east
        cmp #2
        beq .south
        cmp #3
        beq .west
        lda #0                  ; north: its north edge
        beq .look
.south: iny                     ; south: the north edge of the one below
        lda #0
        beq .look
.east:  inx                     ; east: the west edge of the one beside
.west:  lda #2
.look:  sta dsel                ; 0: the north edges (MAPAREA+25), 2: the west edges (+27)
        cpx dw1                 ; past the map's edges (or below 0: 255): none
        bcs .out
        cpy dh1
        bcs .out
        stx dcol
        tya                     ; y * (width + 1) + x
        jsr dmul
        ldx dsel
        lda dprod
        clc
        adc dcol
        sta xp
        lda dprod+1
        adc #0
        sta xp+1
        lda xp
        clc
        adc MAPAREA+25,x
        sta xp
        lda xp+1
        adc MAPAREA+26,x
        sta xp+1
        ldy #0
        lda (xp),y
        rts
.out:   lda #0
        rts

; xp -> slot A's 3 bytes (look, kind, key)
dslot:  sec
        sbc #1
        sta dt
        asl
        clc
        adc dt
        clc
        adc MAPAREA+29
        sta xp
        lda MAPAREA+30
        adc #0
        sta xp+1
        rts

; dprod = A * (width + 1)
dmul:   sta dt
        lda #0
        sta dprod
        sta dprod+1
        ldx #8
.l:     asl dprod
        rol dprod+1
        asl dt
        bcc .n
        lda dprod
        clc
        adc dw1
        sta dprod
        bcc .n
        inc dprod+1
.n:     dex
        bne .l
        rts

; whether the edge on way A of square (dex, dey) stops whoever steps over it (carry set); the Avatar (dwho 255) passes a key-locked
; one while it carries the key
dstops: jsr dedge
        beq .go
        jsr dslot
        ldy #1
        lda (xp),y              ; the kind: Open 0, Open secret 1 - no
        cmp #2
        bcc .go
        cmp #6
        bne .stop
        lda dwho
        cmp #255
        bne .stop
        ldy #2
        lda (xp),y              ; Locked, a key opens it: the party carries the key
        sta dt
        ldx #0
.k:     cpx ncarry
        beq .stop
        lda carry,x
        cmp dt
        beq .go
        inx
        bne .k
.stop:  lda #1
        rts
.go:    lda #0
        rts

; EXTRA+9 (main.s walking, dx / dy set): a dungeon - Up ahead, Down back, Left / Right turn (A 0, carry set: done), a wall (A 1,
; carry set: blocked); else carry clear - the step goes on (dx / dy the way)

dplane: .byte 11, 8, 5, 3, 1    ; the planes' half-sizes, depth 0 (the screen's edge) to 4
dring:  .byte 4, 3, 3, 2, 2, 1, 1, 1, 0, 0, 0   ; a cell's ring by its distance from the middle (0 - 10)
dpats:  .byte $55, $55, $55, $55, $55, $55, $55, $55   ; one colour
        .byte $aa, $6a, $6a, $5a, $5a, $56, $56, $55   ; upper left: the wall below the diagonal
        .byte $aa, $a9, $a9, $a5, $a5, $95, $95, $55   ; upper right
        .byte $55, $56, $56, $5a, $5a, $6a, $6a, $aa   ; lower left: the wall above it
        .byte $55, $95, $95, $a5, $a5, $a9, $a9, $aa   ; lower right
