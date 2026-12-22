; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player's third part, at $D000-$DFFF: the RAM under the I/O chips (the VIC sees
; nothing there in bank 3 - no character ROM; the people's looks end at $CFFF). It runs with the I/O and the kernal switched out and
; no interrupts (extra.s dbank calls it; the NMI vector in RAM is an RTI), so it never touches a chip: the 3D dungeons' drawing
; and walls. Loaded at the start through MAPAREA (extra.s xinit) - a hidden chunk of the disk (DATA+107). Built after extra.s:
; mainsyms.s and extrasyms.s hold their labels.

        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"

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
        jmp d2calc              ; $D009: CALC (extra.s xcalc)
        jmp d2ifx               ; $D00C: IFX (extra.s xifx)
        .word 0                 ; $D00F: the music bank's address (written by the packer: Engine/Commodore64Pack.cs)
        jmp eval                ; $D011: a formula at pc -> xr, xrt (extra3.s)
        jmp d2map               ; $D014: the map small (extra4.s view)
        jmp d2world             ; $D017: the world commands (extra3.s; op kk)
        jmp d2ride              ; $D01A: a vehicle steps to nx, ny (tmp: the square's flags): A 0 yes (its look turned that way), 1 no, 2 calm, 3 into the wind
        jmp d2wind              ; $D01D: the wind now: A 0-7 (N, NE ... NW: where it blows from), 8 calm
        jmp d2init              ; $D020: at the start - RIDECHK into page 2

; ---- the wind (U6GameWindow.U6Hud.cs HudWindOwn, Wind.cs SailsRefuse): the game's hour / 3 times 2654435761, its top byte, mod 10 -
; 0 calm, else the way (mod 8) it blows from; three hours alike. A ship with sails never sails into it (the way it blows from, or half of it).
d2wind: lda hour                ; h3 = days * 8 + hour / 3
        ldx #0
.d3:    cmp #3
        bcc .h
        sbc #3
        inx
        bne .d3
.h:     stx wnk
        lda dayn
        sta wnh
        lda dayn+1
        sta wnh+1
        ldx #3
.x8:    asl wnh
        rol wnh+1
        dex
        bne .x8
        lda wnh
        clc
        adc wnk
        sta wnh
        bcc .k
        inc wnh+1
.k:     ldx #3                  ; wnp = 0; wnk = 2654435761 ($9E3779B1)
        lda #0
.z:     sta wnp,x
        lda wnkon,x
        sta wnk,x
        lda #0
        dex
        bpl .z
        ldy #16
.b:     lsr wnh+1
        ror wnh
        bcc .s
        clc
        ldx #0
.a:     lda wnp,x
        adc wnk,x
        sta wnp,x
        inx
        txa
        eor #4
        bne .a
.s:     asl wnk
        rol wnk+1
        rol wnk+2
        rol wnk+3
        dey
        bne .b
        lda wnp+3                ; mod 10
.m10:   cmp #10
        bcc .r
        sbc #10
        bcs .m10
.r:     cmp #0
        beq .calm
        and #7
        rts
.calm:  lda #8
        rts
d2ride: lda ridek
        and #127
        sta wkind
        cmp #3                  ; in the air: anywhere
        beq .ok
        lda tmp
        ldx wkind
        cpx #1
        bne .w
        and #1                  ; on land: where one walks
        bne .no
        beq .ok
.w:     and #1+8+16             ; on water (blocked and 16, not locked)
        eor #1+16
        bne .no
        cpx #4                  ; with sails: the wind
        bne .ok
        jsr d2wind
        cmp #8
        bne .wd
        lda #2
        rts
.wd:    tax
        lda nx
        sec
        sbc px
        beq .y
        cmp wfx,x
        beq .into
.y:     lda ny
        sec
        sbc py
        beq .ok
        cmp wfy,x
        beq .into
.ok:    lda ridek               ; four looks (bit 7): the one for the way - N, E, S, W
        bpl .z
        ldx #1
        lda nx
        sec
        sbc px
        beq .v
        bpl .t
        ldx #3
        bne .t
.v:     ldx #0
        lda ny
        sec
        sbc py
        bmi .t
        ldx #2
.t:     txa
        clc
        adc ridel
        adc #33
        sta SCREEN+$3f8
.z:     lda #0
        rts
.no:    lda #1
        rts
.into:  lda #3
        rts
wkind:  .byte 0
wfx:    .byte 0, 1, 1, 1, 0, 255, 255, 255
wfy:    .byte 255, 255, 0, 1, 1, 1, 0, 255
wnkon:   .byte $b1, $79, $37, $9e
wnk:     .fill 4
wnp:     .fill 4
wnh:     .word 0
d2init: ldx #rideend-ridecode-1
.c:     lda ridecode,x
        sta RIDECHK,x
        dex
        bpl .c
        rts
; the vehicle's step, in page 2 (here's copy): A (tmp) the square's flags, Y ridek - A not 0: not that way (said)
ridecode:
        .logical RIDECHK
        ldx #<$d01a             ; the step (d2ride, in the music bank)
        ldy #>$d01a
        jsr dbank
        cmp #2
        bcc .x                  ; 0 yes, 1 no ("Blocked!")
        asl                     ; its words (DATA+217: no wind, DATA+219: into the wind - wrapped), not "Blocked!": the way, a turn
        tax
        lda DATA+213,x
        sta tptr
        lda DATA+214,x
        sta tptr+1
        pla
        pla
        jsr saydir
        ldy #0
.l:     lda (tptr),y
        beq .e
        iny
        bne .l
.e:     sty slen
        lda #0
        sta slen+1
        jsr saytext
        jsr aturn
        jmp main
.x:     cmp #0                  ; (the main program reads Z: not 0 - no)
        rts
        .endlogical
rideend:

; ---- the world commands. WORLD u8 n, n x u8 (a change: DATA+181's table - map, x, y, tile, thing): Change Tile, Create / Delete
; Object, Set Door State, worked out by the packer; only those of this map are made. thing 255: the square itself (kept with the
; doors'); + 64 the thing is there now, + 128 it is gone (its taken bit). IFTHERE u8 thing, u16 else. PLACE / KILL u16 map, u16 who (their place in the
; map's people) [u8 there, u16 x, u16 y]. TIME u8 (0 to, 1 minutes, 2 hours), u16, u16.
d2world:
        lda #1
        sta lastok
        lda kk
        cmp #67
        bne .n1
        jmp wthere
.n1:    cmp #66
        bne .fb044
        jmp world2
.fb044:
        cmp #34
        bne .n34
        jsr fetch16             ; LEARN u16 spell
        lda tmp
        lsr
        lsr
        lsr
        tay
        lda tmp
        and #7
        tax
        lda bitsof,x
        ora known,y
        sta known,y
        rts
.n34:   lda kk
        cmp #20
        bne .n2
        jmp wtime
.n2:    jmp wperson

world2: jsr fetch
        sta wn
.l:     jsr fetch
        sta src                 ; x 5
        ldx #0
        stx src+1
        sta tmp
        asl src
        rol src+1
        asl src
        rol src+1
        clc
        adc src
        sta src
        bcc .c
        inc src+1
.c:     clc
        lda src
        adc DATA+181
        sta src
        lda src+1
        adc DATA+182
        sta src+1
        ldy #0
        lda (src),y
        cmp curmap
        bne .n
        iny
        lda (src),y
        sta nx
        iny
        lda (src),y
        sta ny
        iny
        lda (src),y
        sta wt
        iny
        lda (src),y
        cmp #255
        beq .sq
        sta wh
        and #31
        sta thing
        jsr takenbit            ; A its bit, X its byte
        bit wh
        bmi .gone
        eor #$ff
        and taken,x
        jmp .s
.gone:  ora taken,x
.s:     sta taken,x
        lda wt
        jsr X4+15
        jmp .n
.sq:    lda wt
        jsr X4+12
.n:     dec wn
        bne .l
        rts

wthere: jsr fetch
        sta thing
        jsr fetch16
        lda thing
        pha
        lda tmp                 ; (takenbit uses tmp)
        sta wt
        lda tmp+1
        sta wh
        pla
        jsr takenbit
        and taken,x
        beq .x
        lda wt
        sta tmp
        lda wh
        sta tmp+1
        jsr goto
.x:     rts

wperson:
        jsr fetch16
        lda tmp
        sta wn                  ; the map
        lda tmp+1
        sta wh                  ; ($FF: the party's - left alone)
        jsr fetch16
        lda tmp
        sta wp
        lda #0
        sta wt                  ; killed: not there
        lda kk
        cmp #18
        beq .got
        jsr fetch
        sta wt
        jsr fetch16
        lda tmp
        sta wx
        jsr fetch16
        lda tmp
        sta wy
.got:   lda wh
        bne .x
        lda wn                  ; their gone bit
        asl
        asl
        sta tmp
        lda wp
        lsr
        lsr
        lsr
        clc
        adc tmp
        tax
        lda wp
        and #7
        tay
        lda bitsof,y
        ldy wt
        beq .gone
        eor #$ff
        and defeated,x
        jmp .s
.gone:  ora defeated,x
.s:     sta defeated,x
        lda wn
        cmp curmap
        bne .x
        ldx wp
        lda wt
        bne .at
        lda #255
        sta wx
        sta wy
.at:    lda wx
        sta pex,x
        lda wy
        sta pey,x
.x:     rts

wtime:  jsr fetch
        sta wt
        jsr fetch16
        lda tmp
        sta wx
        lda tmp+1
        sta wy
        jsr fetch16
        lda tmp
        sta wh
        lda mpt                 ; a minute at a time
        pha
        lda #1
        sta mpt
        lda wt
        beq .to
.m:     lda wx                  ; so many minutes, or hours
        ora wy
        beq .d
        lda #1
        ldx wt
        dex
        beq .k
        lda #60
.k:     sta wn
.t:     jsr clocktick
        dec wn
        bne .t
        lda wx
        bne .lo
        dec wy
.lo:    dec wx
        jmp .m
.to:    lda hour
        cmp wx
        bne .on
        lda minute
        cmp wh
        beq .d
.on:    jsr clocktick
        jmp .to
.d:     pla
        sta mpt
        rts
wn:     .byte 0
wt:     .byte 0
wh:     .byte 0
wp:     .byte 0
wx:     .byte 0
wy:     .byte 0

; the map in the view's 22 x 22 cells: mvs squares a cell from (mvx0, mvy0), each its tile's first colour; the party white
d2map:  lda mvy0
        sta ty
        lda #0
        sta dcy
.r:     lda mvx0
        sta tx
        lda #0
        sta dcx
.c:     lda #0
        ldx tx
        cpx mapw
        bcs .put
        ldx ty
        cpx maph
        bcs .put
        ldy tx
        jsr tileat
        tax
        lda tilelo,x
        clc
        adc #32
        sta src
        lda tilehi,x
        adc #0
        sta src+1
        ldy #0
        lda (src),y
        lsr
        lsr
        lsr
        lsr
        ldx mvmark
        beq .put
        tay
        lda px
        sec
        sbc tx
        cmp mvs
        bcs .no
        lda py
        sec
        sbc ty
        cmp mvs
        bcs .no
        ldy #1
.no:    tya
.put:   jsr dsolid
        lda tx
        clc
        adc mvs
        sta tx
        inc dcx
        lda dcx
        cmp #dvw
        bne .c
        lda ty
        clc
        adc mvs
        sta ty
        inc dcy
        lda dcy
        cmp #dvw
        beq .d
        jmp .r
.d:     rts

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

; ---- formulas (moved from extra.s: only RAM - run with the I/O switched out) ----
; CALC u16 variable, a formula
d2calc: jsr fetch16
        lda tmp
        asl
        sta xvar
        jsr eval
        bcs .bad
        ldx xvar
        lda xr
        sta vars,x
        lda xr+1
        sta vars+1,x
        lda xvar                ; a text or a number
        lsr
        jsr X3+6
        sta xt
        ora vtext,y
        ldx xrt
        bne .s
        eor xt
.s:     sta vtext,y
        clc
.bad:   rts

; IFX a formula, u16 the place if it is 0
d2ifx:  jsr eval
        bcs .bad
        jsr fetch16
        lda xr
        ora xr+1
        bne .ok
        jsr goto
.ok:    clc
.bad:   rts

; ---- a formula: its ops (each a byte, some with values after it), 0 at the end - xr; carry set: an op not on the C64 ----
eval:   lda #0
        sta xsp
elp:    jsr fetch
        cmp #0
        bne .op
        jsr popa
        lda xa
        sta xr
        lda xa+1
        sta xr+1
        lda xta
        sta xrt
        clc
        rts
.op:    cmp #35
        bne .t
        jmp egame
.t:     cmp #36
        beq ehap
        cmp #37
        beq etext
        cmp #34
        beq efn
        cmp #27
        bcs .bad
        tax
        lda ehi-1,x
        beq .bad                ; (25: not on the Commodore 64)
        pha
        lda elo-1,x
        pha
        rts
.bad:   sec
        rts
elo:    .byte <(e1-1), <(e2-1), <(e3-1), <(e4-1), <(e5-1), <(e6-1), <(e7-1), <(e8-1), <(e9-1), <(e10-1), <(e11-1), <(e12-1), <(e13-1)
        .byte <(e14-1), <(e15-1), <(e16-1), <(e17-1), <(e18-1), <(e19-1), <(e20-1), <(e21-1), <(e22-1), <(e23-1), <(e24-1), 0, <(e26-1)
ehi:    .byte >(e1-1), >(e2-1), >(e3-1), >(e4-1), >(e5-1), >(e6-1), >(e7-1), >(e8-1), >(e9-1), >(e10-1), >(e11-1), >(e12-1), >(e13-1)
        .byte >(e14-1), >(e15-1), >(e16-1), >(e17-1), >(e18-1), >(e19-1), >(e20-1), >(e21-1), >(e22-1), >(e23-1), >(e24-1), 0, >(e26-1)

;  the last command succeeded (36, kind 8); a text (37, a name's number); a text's upper, lower, trim (34, 6 - 8): the same text
ehap:   jsr fetch
        cmp #8
        bne ebad
        lda lastok
        jmp pushbool
etext:  jsr fetch16
        lda tmp
        sta xa
        lda #0
        sta xa+1
        lda #1
        sta xty
        jmp pushgo
efn:    jsr fetch
        sta xi
        jsr fetch
        lda xi
        cmp #6
        bcc ebad
        cmp #9
        bcs ebad
        jmp elp
ebad:   sec
        rts
; xa against xb as = and != want it: two texts by their letters
eqab:   lda xta
        and xtb
        bne .txt
        jmp cmpab
.txt:   lda #0
        sta xeq
        lda xb
        jsr X3+9
        lda src
        sta dst
        lda src+1
        sta dst+1
        lda xa
        jsr X3+9
        ldy #15
.c:     lda (src),y
        cmp (dst),y
        bne .ne
        dey
        bpl .c
        inc xeq
.ne:    rts

pusha:  ldx xsp
        cpx #16
        bcs .f
        lda xa
        sta xslo,x
        lda xa+1
        sta xshi,x
        lda xty
        sta xsty,x
        lda #0
        sta xty
        inc xsp
.f:     rts
pop1:   ldx xsp
        beq .z
        dex
        stx xsp
        lda xsty,x
        sta xpt
        lda xslo,x
        ldy xshi,x
        rts
.z:     lda #0
        sta xpt
        tay
        rts
popa:   jsr pop1
        sta xa
        sty xa+1
        lda xpt
        sta xta
        rts
popb:   jsr pop1
        sta xb
        sty xb+1
        lda xpt
        sta xtb
        rts
bin:    jsr popb
        jmp popa
; push A (0 / 1) as a truth
pushbool:
        sta xa
        lda #0
        sta xa+1
        jsr pusha
        jmp elp
pushgo: jsr pusha
        jmp elp

e1:     jsr fetch16             ; a number
        lda tmp
        sta xa
        lda tmp+1
        sta xa+1
        jmp pushgo
e2:     jsr fetch16             ; a variable
        lda tmp
        jsr X3+6                ; (a text?)
        and vtext,y
        beq .n
        lda #1
.n:     sta xty
        lda tmp
        asl
        tax
        lda vars,x
        sta xa
        lda vars+1,x
        sta xa+1
        jmp pushgo
e3:     jsr bin                 ; +
        lda xa
        clc
        adc xb
        sta xa
        lda xa+1
        adc xb+1
        sta xa+1
        jmp pushgo
e4:     jsr bin                 ; -
        lda xa
        sec
        sbc xb
        sta xa
        lda xa+1
        sbc xb+1
        sta xa+1
        jmp pushgo
e5:     jsr bin                 ; *
        jsr mul
        jmp pushgo
e6:     jsr bin                 ; /
        jsr div
        jmp pushgo
e7:     jsr bin                 ; %
        jsr div
        lda xm
        sta xa
        lda xm+1
        sta xa+1
        jmp pushgo
e8:     jsr popa                ; - (negative)
        jsr nega
        jmp pushgo
e9:     jsr bin                 ; =
        jsr eqab
        lda xeq
        jmp pushbool
e10:    jsr bin                 ; !=
        jsr eqab
        lda xeq
        eor #1
        jmp pushbool
e11:    jsr bin                 ; <
        jsr cmpab
        lda xlt
        jmp pushbool
e12:    jsr bin                 ; >
        jsr cmpab
        lda xlt
        ora xeq
        eor #1
        jmp pushbool
e13:    jsr bin                 ; <=
        jsr cmpab
        lda xlt
        ora xeq
        jmp pushbool
e14:    jsr bin                 ; >=
        jsr cmpab
        lda xlt
        eor #1
        jmp pushbool
e15:    jsr bin                 ; and
        jsr truths
        and xt
        jmp pushbool
e16:    jsr bin                 ; or
        jsr truths
        ora xt
        jmp pushbool
e17:    jsr popa                ; not
        lda xa
        ora xa+1
        beq .t
        lda #0
        jmp pushbool
.t:     lda #1
        jmp pushbool
e18:    jsr bin                 ; random(a, b): a to b
        lda xb
        sec
        sbc xa
        sta xt
        lda xb+1
        sbc xa+1
        bmi .a                  ; b below a: a
        bne .big
        lda xt
        cmp #255
        bcs .big
        adc #1
        jmp .r
.big:   lda #255
.r:     jsr randomupto
        clc
        adc xa
        sta xa
        bcc .a
        inc xa+1
.a:     jmp pushgo
e19:    jsr popa                ; chance(p): p in 100
        lda #100
        jsr randomupto
        sta xb
        lda #0
        sta xb+1
        jsr cmpab               ; p < r: no
        lda xlt
        ora xeq
        eor #1
        jmp pushbool
e20:    jsr bin                 ; min
        jsr cmpab
        lda xlt
        bne .k
        jsr bina
.k:     jmp pushgo
e21:    jsr bin                 ; max
        jsr cmpab
        lda xlt
        beq .k
        jsr bina
.k:     jmp pushgo
e22:    jsr popa                ; abs
        lda xa+1
        bpl .k
        jsr nega
.k:     jmp pushgo
e23:    jsr popb                ; clamp(x, low, high)
        lda xb
        sta xc
        lda xb+1
        sta xc+1
        jsr bin                 ; xa x, xb low
        jsr cmpab
        lda xlt
        beq .hi
        jsr bina                ; below low: low
        jmp pushgo
.hi:    lda xc
        sta xb
        lda xc+1
        sta xb+1
        jsr cmpab
        lda xlt
        ora xeq
        bne .k
        jsr bina                ; above high: high
.k:     jmp pushgo
e24:    jsr fetch               ; STAT u8 the Avatar's number
        jsr statof
        jmp pushgo
e26:    jsr fetch16             ; HAVE u16 name
        lda tmp
        jsr havecount
        beq .n
        lda #1
.n:     jmp pushbool

; the game's (op 35): u8 what, who (u16 map, u16 place: $FFFF the Avatar); 15 stat + u8 the number; 16 items + u16 name
egame:  jsr fetch
        sta xw
        jsr fetch16
        lda tmp+1
        sta xwho
        jsr fetch16
        lda xw
        cmp #15
        bne .n15
        jsr fetch
        sta xi
        jmp .who
.n15:   cmp #16
        bne .who
        jsr fetch16
        lda tmp
        sta xi
.who:   lda #0
        sta xa
        sta xa+1
        lda xwho
        cmp #$ff
        beq .me
        jmp .go                 ; someone else's: 0 on the Commodore 64
.me:
        lda xw
        cmp #1                  ; hp
        bne .f2
        lda #0
        jsr statof
        jmp .go
.f2:    cmp #2                  ; maxhp
        bne .f3
        lda #1
        jsr statof
        jmp .go
.f3:    cmp #3                  ; x
        bne .f4
        lda px
        sta xa
        jmp .go
.f4:    cmp #4                  ; y
        bne .f10
        lda py
        sta xa
        jmp .go
.f10:   cmp #7                  ; the hour
        bne .f8
        lda hour
        sta xa
        jmp .go
.f8:    cmp #8                  ; the minute
        bne .f17
        lda minute
        sta xa
        jmp .go
.f17:   cmp #17                 ; the floor
        bne .f18
        inc xa
        jmp .go
.f18:   cmp #18                 ; in a fight
        bne .f20
        lda incombat
        beq .z18
        inc xa
.z18:   jmp .go
.f20:   cmp #20                 ; Self_X, Self_Y of a talk: whoever talks
        beq .selfx
        cmp #21
        bne .fp
        ldx talker
        lda pey,x
        sta xa
        jmp .go
.selfx: ldx talker
        lda pex,x
        sta xa
        jmp .go
.fp:    cmp #5                  ; gold
        bne .f6
        lda #8
        jsr statof
        jmp .go
.f6:    cmp #6                  ; food
        bne .fq
        lda #9
        jsr statof
        jmp .go
.fq:    cmp #10                 ; party size
        bne .f15
        ldx nparty
        inx
        stx xa
        jmp .go
.f15:   cmp #15                 ; stat
        bne .f16
        lda xi
        jsr statof
        jmp .go
.f16:   cmp #16                 ; items
        bne .go
        lda xi
        jsr havecount
        sta xa
.go:    jmp pushgo

; the Avatar's number A into xa (0 past the 8)
statof: cmp #8
        bcs .z
        jsr statp
        ldy #0
        lda (xp),y
        sta xa
        iny
        lda (xp),y
        sta xa+1
        rts
.z:     lda #0
        sta xa
        sta xa+1
        rts

bina:   lda xb
        sta xa
        lda xb+1
        sta xa+1
        rts
; xa and xb as truths: A (xa) and xt (xb), 0 or 1
truths: lda xb
        ora xb+1
        beq .b
        lda #1
.b:     sta xt
        lda xa
        ora xa+1
        beq .a
        lda #1
.a:     rts
; xa against xb (signed): xlt 1 if less, xeq 1 if equal
cmpab:  lda #0
        sta xlt
        sta xeq
        lda xa
        cmp xb
        lda xa+1
        sbc xb+1
        bvc .v
        eor #$80
.v:     bpl .ge
        inc xlt
.ge:    lda xa
        cmp xb
        bne .ne
        lda xa+1
        cmp xb+1
        bne .ne
        inc xeq
.ne:    rts
nega:   lda #0
        sec
        sbc xa
        sta xa
        lda #0
        sbc xa+1
        sta xa+1
        rts
; xa * xb (the low 16 bits: signed as well)
mul:    lda #0
        sta xm
        sta xm+1
        ldx #16
.l:     lsr xb+1
        ror xb
        bcc .s
        lda xm
        clc
        adc xa
        sta xm
        lda xm+1
        adc xa+1
        sta xm+1
.s:     asl xa
        rol xa+1
        dex
        bne .l
        lda xm
        sta xa
        lda xm+1
        sta xa+1
        rts
; xa / xb (signed, toward 0): xa, the remainder xm (the sign of xa); by 0: 0
div:    lda xb
        ora xb+1
        bne .ok
        sta xa
        sta xa+1
        sta xm
        sta xm+1
        rts
.ok:    lda xa+1
        sta xsa
        eor xb+1
        sta xsq
        lda xa+1
        bpl .pa
        jsr nega
.pa:    lda xb+1
        bpl .pb
        lda #0
        sec
        sbc xb
        sta xb
        lda #0
        sbc xb+1
        sta xb+1
.pb:    lda #0
        sta xm
        sta xm+1
        ldx #16
.l:     asl xa
        rol xa+1
        rol xm
        rol xm+1
        lda xm
        sec
        sbc xb
        tay
        lda xm+1
        sbc xb+1
        bcc .s
        sta xm+1
        sty xm
        inc xa
.s:     dex
        bne .l
        lda xsq
        bpl .q
        jsr nega
.q:     lda xsa
        bpl .r
        lda #0
        sec
        sbc xm
        sta xm
        lda #0
        sbc xm+1
        sta xm+1
.r:     rts

