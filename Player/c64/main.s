; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player (6502). Loaded at $1000 by the 1581's own code (marry.s), the game's
; data at $3000 (Engine/Commodore64Pack.cs). Multicolour bitmap mode in VIC bank 3: the screen matrix at $C000, the Avatar's
; sprite at $C800, the bitmap at $E000 (under the kernal ROM: the VIC sees the RAM; the CPU only writes there).
; The view: 11 x 11 squares, each a 16 x 16 tile (2 x 2 cells), the Avatar in the middle. The cursor keys walk (also W A S D
; and I J K L); a blocked square: the border flashes. Build: Player/build_c64.sh

DATA    = $3000
SCREEN  = $c000
BITMAP  = $e000
COLOUR  = $d800
SPRITE  = $c800                 ; sprite pointer 32 ($800 / 64)
GETIN   = $ffe4
VIEW    = 11
HALF    = 5

; zero page (BASIC's, free while the game runs)
src     = $22                   ; 2
dst     = $24                   ; 2
scr     = $26                   ; 2
col     = $28                   ; 2
tp      = $2a                   ; 2 a tile's record
mp      = $2c                   ; 2 a map row
tmp     = $2e

* = $1000
start:  sei
        lda #$36                ; BASIC out, the kernal and I/O in
        sta $01
        lda $dd00
        and #$fc                ; VIC bank 3 ($C000-$FFFF)
        sta $dd00
        lda #$08                ; screen matrix $C000, bitmap $E000
        sta $d018
        lda #$3b                ; bitmap mode, the screen on
        sta $d011
        lda #$18                ; multicolour
        sta $d016
        lda #0
        sta $d020
        sta $d021
        sta $d015
        jsr clearall
        jsr tables
        jsr sprite
        jsr people
        jsr showname
        lda DATA+5
        sta px
        lda DATA+6
        sta py
        lda $d012               ; the random numbers start somewhere
        ora #1
        sta rnd
        cli
        jsr drawview
        jsr drawpeople

main:   jsr GETIN
        beq main
        ldx #0
        ldy #0
        cmp #$91                ; cursor up
        beq .up
        cmp #'W'
        beq .up
        cmp #'I'
        beq .up
        cmp #$11                ; cursor down
        beq .down
        cmp #'S'
        beq .down
        cmp #'K'
        beq .down
        cmp #$9d                ; cursor left
        beq .left
        cmp #'A'
        beq .left
        cmp #'J'
        beq .left
        cmp #$1d                ; cursor right
        beq .right
        cmp #'D'
        beq .right
        cmp #'L'
        beq .right
        jmp main
.up:    dey
        jmp .go
.down:  iny
        jmp .go
.left:  dex
        jmp .go
.right: inx
.go:    stx dx
        sty dy
        lda px
        clc
        adc dx
        sta nx
        cmp DATA+3              ; off the map's edge (or below 0: 255): no step
        bcs .blocked
        lda py
        clc
        adc dy
        sta ny
        cmp DATA+4
        bcs .blocked
        ldy nx
        ldx ny
        jsr tileat
        tax
        lda flags,x
        and #1
        bne .blocked
        lda nx
        ldy ny
        jsr someone             ; someone standing there: no step
        bcs .blocked
        lda nx
        sta px
        lda ny
        sta py
        jsr saydir              ; North, South, East, West - as Ultima 5
        jsr movepeople          ; a turn: the people take theirs
        jsr drawview
        jsr drawpeople
        jmp main
.blocked:
        jsr saydir
        lda #<mblocked
        ldy #>mblocked
        jsr say
        lda #2                  ; the border flashes red: "Blocked!"
        sta $d020
        ldx #0
        ldy #40
.w:     dex
        bne .w
        dey
        bne .w
        lda #0
        sta $d020
        jsr movepeople
        jsr drawpeople
        jmp main

; the tile number at square (Y, X = row): A
tileat: lda rowlo,x
        sta mp
        lda rowhi,x
        sta mp+1
        lda (mp),y
        rts

; ---- the view ----
drawview:
        lda #0
        sta vy
.row:   lda #0
        sta vx
.col:   lda py                  ; the square: (px - 5 + vx, py - 5 + vy)
        clc
        adc vy
        sec
        sbc #HALF
        sta ty
        lda px
        clc
        adc vx
        sec
        sbc #HALF
        sta tx
        lda #<blank
        sta tp
        lda #>blank
        sta tp+1
        lda tx
        cmp DATA+3
        bcs .draw               ; outside: the blank tile
        lda ty
        cmp DATA+4
        bcs .draw
        ldx ty
        ldy tx
        jsr tileat
        tax
        lda tilelo,x
        sta tp
        lda tilehi,x
        sta tp+1
.draw:  lda vx
        asl
        sta cx
        lda vy
        asl
        sta cy
        jsr drawtile
        inc vx
        lda vx
        cmp #VIEW
        bne .col
        inc vy
        lda vy
        cmp #VIEW
        bne .row
        rts

; a tile (tp) at cell column cx, row cy: its 4 cells
drawtile:
        lda #0
        sta q
.cell:  lda q
        and #1
        clc
        adc cx
        sta cc
        lda q
        lsr
        clc
        adc cy
        tax                     ; X = the cell's row
        ; the bitmap: rowbm[row] + column * 8
        lda cc
        asl
        asl
        asl
        sta tmp
        lda #0
        rol
        sta tmp+1               ; (column * 8: up to 312)
        lda cc
        cmp #32
        bcc .lo
        lda #1                  ; columns 32 and up: carry into the high byte
        sta tmp+1
.lo:    lda rowbmlo,x
        clc
        adc tmp
        sta dst
        lda rowbmhi,x
        adc tmp+1
        sta dst+1
        lda q
        asl
        asl
        asl
        tay                     ; Y = q * 8 in the record
        sty tmp
        ldx #0
.byte:  ldy tmp
        lda (tp),y
        ldy #0
        sta (dst),y
        inc dst
        inc tmp
        inx
        cpx #8
        bne .byte
        ; the screen matrix and the colour RAM: row * 40 + column
        lda q
        lsr
        clc
        adc cy
        tax
        lda rowsclo,x
        clc
        adc cc
        sta scr
        lda rowschi,x
        adc #0
        sta scr+1
        lda rowcllo,x
        clc
        adc cc
        sta col
        lda rowclhi,x
        adc #0
        sta col+1
        lda q
        clc
        adc #32
        tay
        lda (tp),y
        ldy #0
        sta (scr),y
        lda q
        clc
        adc #36
        tay
        lda (tp),y
        ldy #0
        sta (col),y
        inc q
        lda q
        cmp #4
        beq .done
        jmp .cell
.done:  rts

; ---- setting up ----
clearall:
        lda #<BITMAP
        sta dst
        lda #>BITMAP
        sta dst+1
        ldx #32                 ; 32 pages: $E000-$FFFF
        lda #0
        tay
.b:     sta (dst),y
        iny
        bne .b
        inc dst+1
        dex
        bne .b
        ldx #0
.s:     sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        sta COLOUR,x
        sta COLOUR+$100,x
        sta COLOUR+$200,x
        sta COLOUR+$2e8,x
        inx
        bne .s
        rts

; the row tables (25 screen rows: bitmap, screen, colour), the map's rows, the tiles' records
tables: lda #<BITMAP
        sta src
        lda #>BITMAP
        sta src+1
        lda #<SCREEN
        sta scr
        lda #>SCREEN
        sta scr+1
        lda #<COLOUR
        sta col
        lda #>COLOUR
        sta col+1
        ldx #0
.r:     lda src
        sta rowbmlo,x
        lda src+1
        sta rowbmhi,x
        lda scr
        sta rowsclo,x
        lda scr+1
        sta rowschi,x
        lda col
        sta rowcllo,x
        lda col+1
        sta rowclhi,x
        lda src                 ; + 320
        clc
        adc #<320
        sta src
        lda src+1
        adc #>320
        sta src+1
        lda scr                 ; + 40
        clc
        adc #40
        sta scr
        sta col                 ; ($C000 and $D800: the same low byte)
        bcc .n
        inc scr+1
        inc col+1
.n:     inx
        cpx #25
        bne .r
        ; the map's rows: map + y * width
        lda DATA+12
        sta src
        lda DATA+13
        sta src+1
        ldx #0
.m:     lda src
        sta rowlo,x
        lda src+1
        sta rowhi,x
        lda src
        clc
        adc DATA+3
        sta src
        bcc .m2
        inc src+1
.m2:    inx
        bne .m                  ; 256 rows (more than any map has)
        ; the tiles: tiles + n * 40
        lda DATA+10
        sta src
        lda DATA+11
        sta src+1
        ldx #0
.t:     lda src
        sta tilelo,x
        lda src+1
        sta tilehi,x
        lda src
        clc
        adc #40
        sta src
        bcc .t2
        inc src+1
.t2:    inx
        bne .t
        ; the flags
        lda DATA+14
        sta src
        lda DATA+15
        sta src+1
        ldy #0
.f:     lda (src),y
        sta flags,y
        iny
        bne .f
        rts

; the Avatar: a multicolour sprite in the middle of the view
sprite: lda DATA+16
        sta src
        lda DATA+17
        sta src+1
        ldy #63
.c:     lda (src),y
        sta SPRITE,y
        dey
        bpl .c
        lda #(SPRITE-SCREEN)/64
        sta SCREEN+$3f8
        lda DATA+7
        sta $d027
        lda DATA+8
        sta $d025
        lda DATA+9
        sta $d026
        lda #1
        sta $d01c               ; multicolour
        lda #24+HALF*16-4       ; (the 16-pixel picture sits 4 pixels into the sprite)
        sta $d000
        lda #50+HALF*16-2
        sta $d001
        lda #0
        sta $d010
        lda #1
        sta $d015
        rts

; ---- the text area (Ultima 5's scroll): columns 24-39, rows 8-23 ----
TXCOL   = 24
TXTOP   = 8
TXBOT   = 23

; the way the step went, said
saydir: lda dy
        beq .h
        bmi .n
        lda #<msouth
        ldy #>msouth
        jmp say
.n:     lda #<mnorth
        ldy #>mnorth
        jmp say
.h:     lda dx
        bmi .w
        lda #<meast
        ldy #>meast
        jmp say
.w:     lda #<mwest
        ldy #>mwest
        jmp say

; a line (A/Y: screen codes, 0 at the end) at the bottom of the text area, the rest moved up
say:    sta msg
        sty msg+1
        sei                     ; the bitmap is under the kernal ROM: read, it would be the ROM - the RAM while scrolling
        lda #$35
        sta $01
        ldx #TXTOP
.up:    lda rowbmlo,x           ; row x <- row x+1 (columns 24-39: 128 bitmap bytes in a row)
        clc
        adc #TXCOL*8
        sta dst
        lda rowbmhi,x
        adc #0
        sta dst+1
        lda rowbmlo+1,x
        clc
        adc #TXCOL*8
        sta src
        lda rowbmhi+1,x
        adc #0
        sta src+1
        ldy #127
.c:     lda (src),y
        sta (dst),y
        dey
        bpl .c
        inx
        cpx #TXBOT
        bne .up
        lda rowbmlo+TXBOT           ; the bottom row cleared
        clc
        adc #TXCOL*8
        sta dst
        lda rowbmhi+TXBOT
        adc #0
        sta dst+1
        lda #0
        ldy #127
.z:     sta (dst),y
        dey
        bpl .z
        lda #$36                ; the kernal back (the keyboard)
        sta $01
        cli
        lda #TXCOL
        sta tcol
        lda #TXBOT
        sta trow
        lda #1                  ; white
        sta tcolour
        ldy #0
.p:     lda (msg),y
        beq .done
        jsr putchar
        inc tcol
        iny
        cpy #16
        bne .p
.done:  rts

; one letter (A: a screen code) at tcol, trow in tcolour; Y kept
putchar:
        sty tsave
        and #63
        sta tmp
        lda #0
        sta tmp+1
        asl tmp                 ; the glyph: font + code * 8
        asl tmp
        asl tmp
        rol tmp+1
        lda tmp
        clc
        adc #<font
        sta src
        lda tmp+1
        adc #>font
        sta src+1
        ldx trow
        lda tcol                ; tcol * 8 (16 bits)
        asl
        asl
        asl
        sta tmp
        lda tcol
        lsr
        lsr
        lsr
        lsr
        lsr
        sta tmp+1
        lda rowbmlo,x
        clc
        adc tmp
        sta dst
        lda rowbmhi,x
        adc tmp+1
        sta dst+1
        ldy #7
.g:     lda (src),y
        sta (dst),y
        dey
        bpl .g
        lda rowsclo,x           ; screen byte 0, the colour RAM: the letter's colour (pairs 11)
        clc
        adc tcol
        sta scr
        lda rowschi,x
        adc #0
        sta scr+1
        lda rowcllo,x
        clc
        adc tcol
        sta col
        lda rowclhi,x
        adc #0
        sta col+1
        ldy #0
        tya
        sta (scr),y
        lda tcolour
        sta (col),y
        ldy tsave
        rts

; the Avatar's name at the top of the text area (16 screen codes at DATA+18); the scroll's colour (white) set once - a letter's
; colour is the colour RAM's, which doesn't move when the lines do
showname:
        ldx #TXTOP
.r:     lda rowcllo,x
        clc
        adc #TXCOL
        sta col
        lda rowclhi,x
        adc #0
        sta col+1
        lda #1
        ldy #15
.w:     sta (col),y
        dey
        bpl .w
        inx
        cpx #TXBOT+1
        bne .r
        lda #TXCOL
        sta tcol
        lda #1
        sta trow
        lda #7                  ; yellow
        sta tcolour
        ldy #0
.n:     lda DATA+18,y
        jsr putchar
        inc tcol
        iny
        cpy #16
        bne .n
        rts

mnorth:   .scr "north"
          .byte 0
msouth:   .scr "south"
          .byte 0
meast:    .scr "east"
          .byte 0
mwest:    .scr "west"
          .byte 0
mblocked: .scr "blocked!"
          .byte 0
msg      = $30                  ; 2
tcol:     .byte 0
trow:     .byte 0
tcolour:  .byte 0
tsave:    .byte 0

; ---- the people (the map's characters): hardware sprites 1-7, a wander a turn ----
MAXPEOPLE = 32
LOOKS   = SPRITE+64           ; their looks: sprite pointers 33 on

; the table (DATA+35: x, y, look, wanders) and the looks (DATA+37, 64 bytes each) into place
people: lda DATA+34
        cmp #MAXPEOPLE+1
        bcc .n
        lda #MAXPEOPLE
.n:     sta npeople
        lda DATA+35
        sta src
        lda DATA+36
        sta src+1
        ldx #0
        ldy #0
.p:     cpx npeople
        beq .looks
        lda (src),y
        sta pex,x
        iny
        lda (src),y
        sta pey,x
        iny
        lda (src),y
        sta pelook,x
        iny
        lda (src),y
        sta peflag,x
        iny
        inx
        bne .p
.looks: lda DATA+37
        sta src
        lda DATA+38
        sta src+1
        lda #<LOOKS
        sta dst
        lda #>LOOKS
        sta dst+1
        lda DATA+39             ; pages of 64 bytes: copy 64 * looks
        sta tmp
        beq .done
.l:     ldy #63
.b:     lda (src),y
        sta (dst),y
        dey
        bpl .b
        lda src
        clc
        adc #64
        sta src
        bcc .l2
        inc src+1
.l2:    lda dst
        clc
        adc #64
        sta dst
        bcc .l3
        inc dst+1
.l3:    dec tmp
        bne .l
.done:  lda DATA+40             ; their colours
        sta src
        lda DATA+41
        sta src+1
        ldy #30
.c:     lda (src),y
        sta lookcol,y
        dey
        bpl .c
        lda #$ff
        sta $d01c               ; all sprites multicolour
        rts

; is someone at (A, Y)? carry set: yes (X: who - 255 the Avatar)
someone:
        sta tmp
        sty tmp+1
        ldx #255
        cmp px
        bne .o
        cpy py
        beq .yes
.o:     ldx npeople
.l:     dex
        bmi .no
        lda pex,x
        cmp tmp
        bne .l
        lda pey,x
        cmp tmp+1
        bne .l
.yes:   sec
        rts
.no:    clc
        rts

; the next random number (an 8-bit LFSR): A
random: lda rnd
        asl
        bcc .r
        eor #$1d
.r:     sta rnd
        rts

; each one who wanders: half the turns a square in a random way - not into a wall, off the map, or anyone
movepeople:
        lda npeople
        sta who
.next:  dec who
        bpl .one
        rts
.one:   ldx who
        lda peflag,x
        and #1
        beq .next
        jsr random
        bmi .next               ; half the time: stays
        and #3
        tay
        ldx who
        lda pex,x
        clc
        adc wayx,y
        sta nx
        lda pey,x
        clc
        adc wayy,y
        sta ny
        lda nx
        cmp DATA+3
        bcs .next
        lda ny
        cmp DATA+4
        bcs .next
        ldy nx
        ldx ny
        jsr tileat
        tax
        lda flags,x
        and #1
        bne .next
        lda nx
        ldy ny
        jsr someone
        bcs .next
        ldx who
        lda nx
        sta pex,x
        lda ny
        sta pey,x
        jmp .next
wayx:   .byte 0, 1, 0, 255
wayy:   .byte 255, 0, 1, 0

; the people in the view as sprites 1-7 (the nearest first found; more than 7 in view: the rest wait their turn on screen)
drawpeople:
        lda #1
        sta slot
        lda #1
        sta enable
        ldx #0
.each:  cpx npeople
        bne .in
        jmp .rest
.in:    lda pex,x               ; in the view: x - px + 5 in 0..10
        sec
        sbc px
        clc
        adc #HALF
        cmp #VIEW
        bcs .skip
        sta tx
        lda pey,x
        sec
        sbc py
        clc
        adc #HALF
        cmp #VIEW
        bcs .skip
        sta ty
        ldy slot
        lda pelook,x
        clc
        adc #(LOOKS-SCREEN)/64
        sta SCREEN+$3f8,y
        lda pelook,x
        stx who
        tax
        lda lookcol,x
        sta $d027,y
        ldx who
        tya
        asl
        tay                     ; Y = slot * 2: its x, y registers
        lda tx                  ; x = 24 + tx * 16 - 4
        asl
        asl
        asl
        asl
        clc
        adc #20
        sta $d000,y
        lda ty                  ; y = 50 + ty * 16 - 2
        asl
        asl
        asl
        asl
        clc
        adc #48
        sta $d001,y
        ldy slot
        lda bits,y
        ora enable
        sta enable
        inc slot
        lda slot
        cmp #8
        beq .rest
.skip:  inx
        jmp .each
.rest:  lda enable
        sta $d015
        rts
bits:   .byte 1, 2, 4, 8, 16, 32, 64, 128

npeople: .byte 0
who:     .byte 0
slot:    .byte 0
enable:  .byte 0
rnd:     .byte 1
pex:     .fill MAXPEOPLE
pey:     .fill MAXPEOPLE
pelook:  .fill MAXPEOPLE
peflag:  .fill MAXPEOPLE
lookcol: .fill 31

; ---- data ----
px:     .byte 0
py:     .byte 0
nx:     .byte 0
ny:     .byte 0
dx:     .byte 0
dy:     .byte 0
vx:     .byte 0
vy:     .byte 0
tx:     .byte 0
ty:     .byte 0
cx:     .byte 0
cy:     .byte 0
cc:     .byte 0
q:      .byte 0
blank:  .fill 40, 0
rowbmlo: .fill 25
rowbmhi: .fill 25
rowsclo: .fill 25
rowschi: .fill 25
rowcllo: .fill 25
rowclhi: .fill 25
rowlo:  .fill 256
rowhi:  .fill 256
tilelo: .fill 256
tilehi: .fill 256
flags:  .fill 256
        .include "font.s"
