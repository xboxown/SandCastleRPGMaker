; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player (6502). Loaded at $1000 by the 1581's own code (marry.s), the game's
; data at $3000 (Engine/Commodore64Pack.cs). Multicolour bitmap mode in VIC bank 3: the screen matrix at $C000, the Avatar's
; sprite at $C800, the bitmap at $E000 (under the kernal ROM: the VIC sees the RAM; the CPU only writes there).
; The view: 11 x 11 squares, each a 16 x 16 tile (2 x 2 cells), the Avatar in the middle. The cursor keys walk (also W A S D
; and I J K L); a blocked square: the border flashes. Build: Player/build_c64.sh

DATA    = $3800
flags   = DATA+221              ; each tile's flags (256; right after the header - Commodore64Pack.cs)
EXTRA   = $0334                 ; extra.s: the event commands past main.s's own, the light, dungeons, disks, the SID player ($0334-$0F7F)
X4      = $b900                 ; extra4.s: doors, the last event commands (the map area ends there)
X3      = $6800                 ; extra3.s: Command Keys, the later event commands (after the looks are copied)
TXTBUF  = $6ce0                 ; the words typed (16 screen codes: text 255)
tlight  = $6cf1                 ; spells that last (extra2.s d2tick): light (minutes), protection, invisible, time stopped, a turn's half,
tprot   = $6cf2                 ; how often a foe's blow lands (of 256), the spells learned (a bit each, 64) - kept in saves (svlo)
tinvis  = $6cf3
tstop   = $6cf4
ails    = $6cf5                 ; the Avatar's: 1 poisoned, 2 asleep, 4 paralyzed
hitlim  = $6cf6
known   = $6cf7
restw   = $6cff                 ; hours till a camp heals again
lastok  = $6cf0                 ; the last command succeeded (formulas' op 36)
vtext   = $c4f0                 ; a bit a variable: it holds a text (variables 0-119 at vars)
shade   = $0f80                 ; the light of the 11 x 11 squares in view (0-4), from the 1581 (cop.s LIGHT) - after extra.s
pway    = $c7a0                 ; each person's way by its schedule, from the 1581 (cop.s TURN)
SCREEN  = $c000
BITMAP  = $e000
COLOUR  = $d800
SPRITE  = $c800                 ; sprite pointer 32 ($800 / 64)
GETIN   = $ffe4
VIEW    = 11
HALF    = 5

; tables kept in the free 1 KB between the screen matrix and the sprites ($C400-$C7FF), cleared at the start
vars     = $c400
defeated = $c500
taken    = $c580
carry    = $c600
rdy      = $c620
pex      = $c640
pey      = $c660
pelook   = $c680
peflag   = $c6a0
petalklo = $c6c0
petalkhi = $c6e0
pehp     = $c700
pestr    = $c720
pewpn    = $c740
pearm    = $c760
pename   = $c780

; zero page (BASIC's, free while the game runs)
src     = $22                   ; 2
dst     = $24                   ; 2
scr     = $26                   ; 2
col     = $28                   ; 2
tp      = $2a                   ; 2 a tile's record
mp      = $2c                   ; 2 a map row
tmp     = $2e
xp      = $38                   ; 2 (extra.s, the disks, Save Game)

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
        lda #167                ; the people's looks to $6800 (copied to the sprites; extra3.s goes there after)
        ldx #>X3
        jsr chunkto
        jsr looks
        jsr showname
        jsr startgear
        lda #$38                ; extra.s not there: sec, rts (every op past main.s's ends the talk)
        sta EXTRA
        lda #$60
        sta EXTRA+1
        lda DATA+52             ; extra.s's chunk (track, sector, key) - the 1581 sends it to $0334
        beq .nox
        lda #<(DATA+52)
        sta src
        lda #>(DATA+52)
        sta src+1
        lda #<EXTRA
        sta dst
        lda #>EXTRA
        sta dst+1
        jsr getchunk
        jsr EXTRA+18            ; extra.s: the RAM's NMI vector, extra2.s to $D000
.nox:   lda DATA+56             ; the clock: the hour the game starts (the minute of the day kept too)
        sta hour
        tax
        beq .h0
.hm:    lda mday
        clc
        adc #60
        sta mday
        bcc .hn
        inc mday+1
.hn:    dex
        bne .hm
.h0:    lda #$ff                ; no darkening yet
        sta dmask
        sta dmask+1
        jsr EXTRA+27            ; extra.s: a saved game on the disk - "Journey onward?" (Y: no way back here)
        lda DATA+4              ; the starting map, from the disk (the 1581 serves it)
        jsr loadmap
        lda DATA+5
        sta px
        lda DATA+6
        sta py
        jsr placeparty
        lda $d012               ; the random numbers start somewhere
        ora #1
        sta rnd
        jsr EXTRA+30            ; extra.s: the game's start kept on the disk (for one who dies before a Save)
        jsr drawview
        jsr drawpeople

main:   ldx #$ff                ; (a command that took over from an event left its way back on the stack)
        txs
.key:   lda ails
        and #6
        beq .awk
        jmp helpless
.awk:   lda earned              ; a level earned (extra3.s award): its event
        beq .k1
        lda #0
        sta earned
        lda #$fa
        jsr x3key
.k1:    jsr GETIN
        beq .k1
        cmp #$a0                ; (from $A0 on: the disk parts' own numbers, not keys)
        bcs .k1
        jsr X3+3                ; a Command Key: its Common Event
        bcs main
        ldx #0
        ldy #0
        cmp #$91                ; cursor up (SHIFT + CRSR down)
        beq .up
        cmp #$11                ; cursor down
        beq .down
        cmp #$9d                ; cursor left (SHIFT + CRSR right)
        beq .left
        cmp #$1d                ; cursor right
        beq .right
        cmp #'T'                ; Talk
        bne .nt
        jmp talkkey
.nt:    cmp #'G'                ; Get
        bne .ng
        jmp getkey
.ng:    cmp #'A'                ; Attack
        bne .na
        jmp attackkey
.na:    cmp #' '                ; Space: pass a turn
        bne .np
        lda #<mpass
        ldy #>mpass
        jsr say
        jsr aturn
        jmp main
.np:    cmp #'E'                ; Enter, Klimb: the square's Run Event Here pages
        beq .run
        cmp #'K'
        bne .nk
.run:   lda #4
        jsr squareevent
        bcs .ran
        lda #<mwhat
        ldy #>mwhat
        jsr say
.ran:   jmp main
.nk:    cmp #'U'                ; Use, Open: a door (extra4.s)
        beq .use
        cmp #'O'
        bne .no
.use:   jmp X4+3
.no:    cmp #'Q'                ; Quit & save
        bne .nq
        jsr EXTRA+33
.nq:    jmp main
.up:    dey
        jmp .go
.down:  iny
        jmp .go
.left:  dex
        jmp .go
.right: inx
.go:    stx dx
        sty dy
        jsr EXTRA+9             ; a 3D dungeon (extra.s): ahead / back by the facing, Left / Right turn, its walls
        bcc .step
        beq .turned
        jmp .blocked            ; (a wall)
.turned: jmp main               ; (turned)
.step:  lda px
        clc
        adc dx
        sta nx
        cmp mapw              ; off the map's edge (or below 0: 255): no step - on a combat map, escaped
        bcs .edge
        lda py
        clc
        adc dy
        sta ny
        cmp maph
        bcs .edge
        ldy nx
        ldx ny
        jsr tileat
        tax
        lda flags,x
        ldy ridek               ; aboard: land, water, air, sails and the wind (RIDECHK: extra2.s, copied to page 2)
        beq .walk
        sta tmp
        jsr RIDECHK
        jmp .way
.walk:  and #1
.way:   bne .blocked
        lda nx
        ldy ny
        jsr someone             ; someone standing there: no step - but the party's own (out of a fight): they swap
        bcc .free
        lda incombat
        bne .blocked
        lda peflag,x
        and #4
        beq .blocked
.free:  lda px
        sta oldx
        lda py
        sta oldy
        lda nx
        sta px
        lda ny
        sta py
        jsr followparty
        jsr saydir              ; North, South, East, West - as Ultima 5
        jsr drawview
        lda #1                  ; the square's event: stepped on
        jsr squareevent
        jsr aturn               ; a turn: the people take theirs (and a fight may start)
        jmp main
.edge:  lda incombat
        beq .blocked
        jsr saydir
        jmp escape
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
        jsr aturn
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
        jsr EXTRA+6             ; a 3D dungeon: extra.s draws it
        bcc .flat
        rts
.flat:  jsr setcam
        jsr lightview
        lda #0
        sta sidx
        sta vy
.row:   lda #0
        sta vx
.col:   lda camy                ; the square: (camx - 5 + vx, camy - 5 + vy)
        clc
        adc vy
        sec
        sbc #HALF
        sta ty
        lda camx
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
        cmp mapw
        bcs .draw               ; outside: the blank tile
        lda ty
        cmp maph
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
        lda #$ff                ; its darkness: Ultima 6's shading as a 2 x 2 dither (U6Lighting.DarkPixel)
        sta dmask
        sta dmask+1
        lda dark
        beq .lit
        ldx sidx
        lda shade,x
        tax
        lda maskeven,x
        sta dmask
        lda maskodd,x
        sta dmask+1
.lit:   inc sidx
        jsr drawtile
        inc vx
        lda vx
        cmp #VIEW
        beq .fb0305
        jmp .col
.fb0305:
        inc vy
        lda vy
        cmp #VIEW
        beq .fb1311
        jmp .row
.fb1311:
        lda #$ff
        sta dmask
        sta dmask+1
        rts
; the dither's rows (even, odd) for a square's light 0-4: a multicolour byte's 4 pixels, kept or black
maskeven: .byte $00, $00, $33, $33, $ff
maskodd:  .byte $00, $cc, $cc, $ff, $ff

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
        pha
        txa
        and #1
        tay
        pla
        and dmask,y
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
.t:     sta $c400,x             ; the tables at $C400-$C7FF
        sta $c500,x
        sta $c600,x
        sta $c700,x
        inx
        bne .t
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
        jmp tablestiles

; the map's rows (map + y * width) - for the map just loaded
maprows:
        lda MAPAREA+5
        sta src
        lda MAPAREA+6
        sta src+1
        ldx #0
.m:     lda src
        sta rowlo,x
        lda src+1
        sta rowhi,x
        lda src
        clc
        adc mapw
        sta src
        bcc .m2
        inc src+1
.m2:    inx
        bpl .m                  ; 128 rows (the most a map has)
        rts
        ; the tiles: tiles + n * 40
tablestiles: lda DATA+10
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

; the map's people (its chunk: the count at +2, the table at +3: x, y, look, wanders, talk address)
people: lda MAPAREA+2
        cmp #MAXPEOPLE+1
        bcc .n
        lda #MAXPEOPLE
.n:     sta npeople
        lda MAPAREA+3
        sta src
        lda MAPAREA+4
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
        lda (src),y
        sta petalklo,x
        iny
        lda (src),y
        sta petalkhi,x
        iny
        lda (src),y
        sta pehp,x
        iny
        lda (src),y
        sta pestr,x
        iny
        lda (src),y
        sta pewpn,x
        iny
        lda (src),y
        sta pearm,x
        iny
        lda (src),y
        sta pename,x
        iny
        inx
        bne .p
.looks: jsr gonepeople          ; the ones defeated (or who joined the party) before stay gone
        jmp addparty            ; the party with the Avatar

; the game's looks (DATA+37, 64 bytes each) into the sprites' memory - once
looks:  lda DATA+37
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
        jsr schedturn
        lda npeople
        sta who
.next:  dec who
        bpl .one
        rts
.one:   ldx who
        lda pex,x
        cmp #255
        beq .next               ; gone (killed)
        jsr d2who               ; asleep, afraid, or it can't see the Avatar
        bcs .next
        ldx who
        lda peflag,x
        and #2
        beq .wander
        jsr chaseway            ; hostile: toward the Avatar
        bcs .next
        jmp .try
.wander:
        lda peflag,x            ; the party's own: not by a schedule
        and #4
        bne .next
        lda pway,x              ; its schedule's way (the 1581's)
        cmp #4
        beq .next
        bcs .own
        tay
        jmp .try
.own:   lda peflag,x
        and #1
        beq .next
        jsr random
        bmi .next               ; half the time: stays
        and #3
        tay
.try:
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
        cmp mapw
        bcs .next
        lda ny
        cmp maph
        bcs .next
        ldy nx
        ldx ny
        jsr tileat
        tax
        lda flags,x             ; (a closed door not locked: people go through, as Windows' open it and close it behind them)
        and #1+2+8
        cmp #3
        beq .door
        and #1
        bne .nxt
.door:  lda nx
        ldy ny
        jsr someone
        bcc .fb2971
.nxt:   jmp .next
.fb2971:
        ldx who
        jsr EXTRA+12            ; a 3D dungeon's wall in the way (extra.s)
        bcc .mv
        jmp .next
.mv:    lda nx
        sta pex,x
        lda ny
        sta pey,x
        jmp .next
wayx:   .byte 0, 1, 0, 255
wayy:   .byte 255, 0, 1, 0

; the people in the view as sprites 1-7 (the nearest first found; more than 7 in view: the rest wait their turn on screen)
drawpeople:
        jsr EXTRA+15            ; a 3D dungeon: whoever stands ahead (extra.s)
        bcc .flat
        rts
.flat:  lda #1
        sta slot
        lda #1
        sta enable
        ldx #0
.each:  cpx npeople
        bne .in
        jmp .rest
.in:    lda pex,x               ; in the view: x - camx + 5 in 0..10
        sec
        sbc camx
        clc
        adc #HALF
        cmp #VIEW
        bcc .fb3999
        jmp .skip
.fb3999:
        sta tx
        lda pey,x
        sec
        sbc camy
        clc
        adc #HALF
        cmp #VIEW
        bcs .skip
        sta ty
        lda dark                ; in a black square: not seen
        beq .seen
        lda ty
        asl
        asl
        asl
        clc
        adc ty
        adc ty
        adc ty
        adc tx
        tay
        lda shade,y
        beq .skip
.seen:  ldy slot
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
lookcol: .fill 31

; ---- talking (T, a way): the character's talk, the editor's event code (Engine/AppleIIgsTalk.cs) run here ----
; Ops done: $00 END, $01 SAY, $02 ASK, $03 JUMP, $04 SETV, $05 IFV, $1B MORE; any other ends the talk (for now).
pc      = $32                   ; 2 where the talk is
cbase   = $34                   ; 2 its start (places are offsets from it)
tptr    = $36                   ; 2 a text being said

talkkey:
        lda #<mtalk
        ldy #>mtalk
        jsr say
        jsr askway
        bcc .w
        jmp main                ; anything else: not talking
.w:     jmp talkway

; which way (a walking key): dx, dy set and said, carry clear - any other key: carry set
askway:
.way:   jsr GETIN
        beq .way
        ldx #255
        ldy #0
        cmp #$91
        beq .n
        ldx #0
        ldy #1
        cmp #$11
        beq .w
        ldx #255
        ldy #0
        cmp #$9d
        beq .e
        ldx #1
        cmp #$1d
        beq .e
        sec
        rts
.n:     ldx #0
        ldy #255
        jmp .w
.e:     ldy #0
.w:     stx dx
        sty dy
        jsr saydir
        clc
        rts

talkway:
        lda px
        clc
        adc dx
        tax
        lda py
        clc
        adc dy
        tay
        txa
        jsr someone
        bcc .nobody
        cpx #255
        beq .nobody
        stx talker
        lda petalkhi,x
        beq .silent
        sta pc+1
        sta cbase+1
        lda petalklo,x
        sta pc
        sta cbase
        lda #0
        sta wanttrig
        jsr runtalk
        jsr afterrun
        jsr movepeople
        jsr drawview            ; (a portrait or a scene over it)
        jsr drawpeople
        jmp main
.silent:
        lda #<mnoresp
        ldy #>mnoresp
        jsr say
        jmp main
.nobody:
        lda #<mnothing
        ldy #>mnothing
        jsr say
        jmp main

; the talk's next byte: A (pc moves on)
fetch:  ldy #0
        lda (pc),y
        inc pc
        bne .f
        inc pc+1
.f:     rts

fetch16:
        jsr fetch
        sta tmp
        jsr fetch
        sta tmp+1
        rts

; pc = cbase + the place just read (tmp)
goto:   lda cbase
        clc
        adc tmp
        sta pc
        lda cbase+1
        adc tmp+1
        sta pc+1
        rts

runtalk:
        jsr fetch
        cmp #1
        bne .n1
        jmp .say
.n1:
        cmp #2
        bne .n2
        jmp .ask
.n2:    cmp #3
        bne .fb01093
        jmp .jump
.fb01093:
        cmp #4
        bne .n4
        jmp .setv
.n4:    cmp #5
        bne .n5
        jmp .ifv
.n5:    cmp #$1b
        bne .fb11103
        jmp .more
.fb11103:
        cmp #7
        beq .map
        cmp #9
        beq .trig
        cmp #11
        beq .pg
        cmp #8
        beq .party
        cmp #0
        beq .end                ; END
        jsr EXTRA               ; the others: extra.s ($0800) - carry set: not on the Commodore 64, the talk ends
        bcs .end
        jmp runtalk
.end:   rts
.party: jsr fetch16             ; PARTY u16 map, u16 who ($FFFF $FFFF: the one talked to), u8 1 join / 0 leave
        jsr fetch16
        lda tmp+1
        sta jwho
        jsr fetch
        ldx jwho
        cpx #$ff
        bne .pn
        sta jflag
        lda #$fc                ; join.s, from the disk
        jsr callpart
.pn:    jmp runtalk
.pg:    inc pageran             ; HIT: a page of the event runs
.hit:   jmp runtalk             ; the page's commands follow
.trig:  jsr fetch               ; TRIG u8 trigger, u16 the next page
        sta tsave
        jsr fetch16
        lda tsave
        cmp wanttrig
        beq .hit
        jsr goto                ; not this page's trigger: the next page
        jmp runtalk
.map:   jsr fetch16             ; MAP u16 map ($FFFF this one), u16 x, u16 y ($FFFF: its start) - after the talk / event
        lda tmp
        ldx tmp+1
        bpl .m1
        lda curmap
.m1:    sta gomap
        jsr fetch16
        lda tmp
        ldx tmp+1
        bpl .m2
        lda #255
.m2:    sta gox
        jsr fetch16
        lda tmp
        ldx tmp+1
        bpl .m3
        lda #255
.m3:    sta goy
        rts
.jump:  jsr fetch16
        jsr goto
        jmp runtalk
.more:  lda #<mmore
        ldy #>mmore
        jsr say
.mk:    jsr GETIN
        beq .mk
        jmp runtalk
.say:   jsr fetch16             ; its length (the text follows, then a 0)
        lda tmp
        sta slen
        lda tmp+1
        sta slen+1
        lda pc
        sta tptr
        lda pc+1
        sta tptr+1
        jsr saytext             ; (tmp is used up drawing letters: the length kept in slen)
        lda pc                  ; past the text and its 0
        clc
        adc slen
        sta pc
        lda pc+1
        adc slen+1
        sta pc+1
        jsr fetch
        jmp runtalk
.setv:  jsr fetch16             ; the variable
        lda tmp
        asl
        tax                     ; (variables 0-127: 2 bytes each)
        jsr fetch
        sta vop
        jsr fetch16             ; the value
        lda vop
        beq .set
        cmp #1
        beq .add
        lda vars,x              ; subtract
        sec
        sbc tmp
        sta vars,x
        lda vars+1,x
        sbc tmp+1
        sta vars+1,x
        jmp runtalk
.add:   lda vars,x
        clc
        adc tmp
        sta vars,x
        lda vars+1,x
        adc tmp+1
        sta vars+1,x
        jmp runtalk
.set:   lda tmp
        sta vars,x
        lda tmp+1
        sta vars+1,x
        jmp runtalk
.ifv:   jsr fetch16             ; the variable
        lda tmp
        asl
        tax
        jsr fetch
        sta vop                 ; the test
        jsr fetch16             ; the value
        lda tmp
        sta val
        lda tmp+1
        sta val+1
        jsr fetch16             ; the place if not
        jsr compare             ; carry set: the test holds
        bcs .holds
        jsr goto
.holds: jmp runtalk
.ask:   jmp asktalk

; vars[X] against val by vop (0 ==, 1 !=, 2 >, 3 <, 4 >=, 5 <=; signed): carry set if it holds
compare:
        lda vars,x
        sec
        sbc val
        sta tsave
        lda vars+1,x
        sbc val+1
        bvc .v
        eor #$80                ; (signed: overflow flips the sign)
.v:     ora #0
        php                     ; N: less than
        lda vars,x
        cmp val
        bne .ne
        lda vars+1,x
        cmp val+1
.ne:    php                     ; Z: equal
        pla
        and #2
        sta tsave               ; 2: equal
        pla
        and #$80                ; $80: less
        ora tsave
        ldy vop
        cpy #0
        beq .eq
        cpy #1
        beq .neq
        cpy #2
        beq .gt
        cpy #3
        beq .lt
        cpy #4
        beq .ge
        and #$82                ; <=: less or equal
        bne .yes
        beq .no
.eq:    and #2
        bne .yes
        beq .no
.neq:   and #2
        beq .yes
        bne .no
.gt:    and #$82
        beq .yes
        bne .no
.lt:    and #$80
        bne .yes
        beq .no
.ge:    and #$80
        beq .yes
.no:    clc
        rts
.yes:   sec
        rts

; ASK: u8 n, n x (u8 length, the keyword in lower case, u16 place) - "you say:", a word, the first 4 letters pick
asktalk:
        jsr fetch
        sta nkeys
        lda pc
        sta keys
        lda pc+1
        sta keys+1
.again: lda #<myousay
        ldy #>myousay
        jsr say
        jsr typeword
        lda wlen
        bne .find
        lda #<mbye              ; nothing typed: bye
        ldy #>mbye
        jsr say
        rts
.find:  lda keys
        sta src
        lda keys+1
        sta src+1
        lda nkeys
        sta tmp
.k:     lda tmp
        beq .none
        ldy #0
        lda (src),y             ; this keyword's length
        sta klen
        ldx #0
.c:     cpx #4
        beq .match              ; 4 letters alike: it
        cpx klen
        beq .end                ; the keyword is shorter: alike so far?
        cpx wlen
        beq .nomatch
        lda wbuf,x
        iny
        cmp (src),y
        bne .nomatch
        inx
        bne .c
.end:   cpx wlen
        beq .match
.nomatch:
        lda src                 ; the next keyword: past 1 + length + 2
        clc
        adc klen
        sta src
        bcc .k1
        inc src+1
.k1:    lda src
        clc
        adc #3
        sta src
        bcc .k2
        inc src+1
.k2:    dec tmp
        jmp .k
.none:  lda #<mcannot
        ldy #>mcannot
        jsr say
        jmp .again
.match: ldy klen                ; the place: after the keyword
        iny
        lda (src),y
        sta tmp
        iny
        lda (src),y
        sta tmp+1
        jsr goto
        jmp runtalk

; the player types a word on the bottom line (letters, Return ends, DEL takes one back): wbuf (lower case ASCII), wlen
typeline:                       ; (figures only)
        lda #$30
        bne tyany
typeword:                       ; (letters only)
        lda #'A'
tyany:  sta tylow
        lda #0
        sta wlen
        lda #<mblank
        ldy #>mblank
        jsr say
.key:   jsr GETIN
        beq .key
        cmp #13
        beq .done
        cmp #$14                ; DEL
        bne .letter
        ldx wlen
        beq .key
        dec wlen
        lda wlen
        clc
        adc #TXCOL
        sta tcol
        lda #TXBOT
        sta trow
        lda #32
        jsr putchar
        jmp .key
.letter:
        cmp tylow
        bcc .key
        cmp #'Z'+1
        bcs .key
        cmp #'9'+1              ; figures, or letters (lower case, as the keywords)
        bcs .al
        ldx wlen
        cpx #5
        bcs .key
        sta wbuf,x
        bcc .put
.al:    ldx tylow
        cpx #'A'
        bne .key
        ldx wlen
        cpx #12
        beq .key
        ora #$20                ; lower case, as the keywords
        sta wbuf,x
        and #$1f                ; its screen code (A = 1)
.put:
        pha
        txa
        clc
        adc #TXCOL
        sta tcol
        lda #TXBOT
        sta trow
        lda #1
        sta tcolour
        pla
        jsr putchar
        inc wlen
        jmp .key
.done:  rts

; words (tptr, tmp = length) into the scroll, wrapped at 16; \n a new line; the keyword marks (1, 2) left out
saytext:
        lda slen
        sta tleft
        lda slen+1
        sta tleft+1
        lda #0
        sta llen
        sta wlen
.ch:    lda tleft
        ora tleft+1
        beq .last
        ldy #0
        lda (tptr),y
        inc tptr
        bne .t1
        inc tptr+1
.t1:    pha
        lda tleft
        bne .t2
        dec tleft+1
.t2:    dec tleft
        pla
        cmp #1
        beq .ch
        cmp #2
        beq .ch
        cmp #10
        beq .nl
        cmp #32
        beq .sp
        ldx wlen
        cpx #16
        bcs .ch                 ; (a word longer than a line: cut)
        jsr screencode
        sta wbuf,x
        inc wlen
        jmp .ch
.sp:    jsr putword
        jmp .ch
.nl:    jsr putword
        jsr flushline
        jmp .ch
.last:  jsr putword
        jsr flushline
        rts

; the word so far onto the line (a new line first if it doesn't fit)
putword:
        lda wlen
        beq .done
        lda llen
        beq .fits
        clc
        adc wlen
        cmp #16                 ; a space and the word: still in 16?
        bcc .space
        jsr flushline
        jmp .fits
.space: ldx llen
        lda #32
        sta lbuf,x
        inc llen
.fits:  ldx llen
        ldy #0
.c:     lda wbuf,y
        sta lbuf,x
        inx
        iny
        cpy wlen
        bne .c
        stx llen
        lda #0
        sta wlen
.done:  rts

flushline:
        lda llen
        beq .done
        ldx llen
        lda #0
        sta lbuf,x
        lda #<lbuf
        ldy #>lbuf
        jsr say
        lda #0
        sta llen
.done:  rts

; ASCII to a screen code (letters either case: A = 1)
screencode:
        cmp #'a'
        bcc .u
        cmp #'z'+1
        bcs .o
        and #$1f
        rts
.u:     cmp #'A'
        bcc .o
        cmp #'Z'+1
        bcs .o
        and #$1f
        rts
.o:     cmp #'@'
        bne .p
        lda #0
.p:     and #$3f
        rts

mwhat:    .scr "what?"
          .byte 0
mtalk:    .scr "talk-"
          .byte 0
mnoresp:  .scr "no response!"
          .byte 0
mnothing: .scr "nobody there."
          .byte 0
myousay:  .scr "you say:"
          .byte 0
mbye:     .scr "bye."
          .byte 0
mcannot:  .scr "i cannot help"
          .byte 0
mmore:    .scr "<more>"
          .byte 0
mblank:   .byte 0
vop:      .byte 0
val:      .word 0
nkeys:    .byte 0
keys:     .word 0
klen:     .byte 0
wlen:     .byte 0
llen:     .byte 0
tleft:    .word 0
slen:     .word 0
wbuf:     .fill 17
tylow:    .byte 0
lbuf:     .fill 17
; ---- the maps: each loaded from the disk by the 1581's code (marry.s serves it) ----
MAPAREA = $7000

; load map A: its entry in the maps' list (8 bytes: track, sector, key, width, height, start x, y) asked of the drive, its chunk
; received at MAPAREA; then its rows, its people, its events
loadmap:
        jsr xdisk               ; the map's disk in the drive (asked for, checked)
        sta curmap
        asl
        asl
        asl
        clc
        adc DATA+12
        sta src
        lda DATA+13
        adc #0
        sta src+1
        ldy #4
        lda (src),y
        sta mapw
        iny
        lda (src),y
        sta maph
        iny
        lda (src),y
        sta mapsx
        iny
        lda (src),y
        sta mapsy
        lda #<MAPAREA
        sta dst
        lda #>MAPAREA
        sta dst+1
        jsr getchunk
        jsr maprows
        jsr thingsgone          ; what was taken here before is gone
        jsr rideset
        jsr X4+6                ; doors opened, things pushed (extra4.s)
        jsr people
        lda MAPAREA+7
        sta nevents
        lda MAPAREA+8
        sta evtab
        lda MAPAREA+9
        sta evtab+1
        lda MAPAREA+20
        sta mpt
        lda MAPAREA+16          ; the 1581 reads this map's schedules and lights into its own RAM (cop.s LOAD)
        sta hasdrv
        beq .nd
        sta cbuf+2
        lda MAPAREA+17
        sta cbuf+3
        lda MAPAREA+18
        sta cbuf+4
        lda MAPAREA+19
        sta cbuf+5
        lda #1
        ldx #6
        jsr drvcmd
        jsr getbyte             ; done
        cli
.nd:    jmp EXTRA+24            ; the map's music (extra.s)

; a command to the 1581 (cop.s): $FF, A, then cbuf+2 on - X bytes in all; interrupts off till its answer is read (then cli)
drvcmd: sta cbuf+1
        lda #$ff
        sta cbuf
        stx tsave
        jsr busup
        ldy #0
.c:     lda cbuf,y
        jsr csend
        iny
        cpy tsave
        bne .c
        rts

; a turn's minutes (the map's): the clock goes on
clocktick:
        lda mpt
        beq .d
        sta tsave
.m:     inc mday
        bne .m1
        inc mday+1
.m1:    inc minute
        lda minute
        cmp #60
        bcc .n
        lda #0
        sta minute
        inc hour
        lda hour
        cmp #24
        bcc .n
        lda #0
        sta hour
        sta mday
        sta mday+1
        inc dayn                ; (the days: the wind's own, as Windows - the hour of the game)
        bne .n
        inc dayn+1
.n:     dec tsave
        bne .m
.d:     rts

; each person's way by its schedule, from the 1581 (cop.s TURN): pway - 0-3 a step, 4 stays, 5 its own rule (no schedule,
; in a fight, no drive chunk)
schedturn:
        ldx #MAXPEOPLE-1
        lda #5
.c:     sta pway,x
        dex
        bpl .c
        lda hasdrv
        beq .d
        lda incombat
        bne .d
        lda hour
        sta cbuf+2
        lda npeople
        sta cbuf+3
        lda #2
        ldx #4
        jsr drvcmd
        ldy #0
.p:     cpy npeople
        beq .r
        lda pex,y
        jsr csend
        lda pey,y
        jsr csend
        iny
        bne .p
.r:     ldy #0
.g:     cpy npeople
        beq .e
        jsr getbyte
        sta pway,y
        iny
        bne .g
.e:     cli
.d:     rts

; the light of the squares in view, from the 1581 (cop.s LIGHT): dark (the level, 0 day) and shade
lightview:
        lda #0
        sta dark
        lda hasdrv
        beq .d
        jsr EXTRA+3             ; extra.s xlight: the Avatar's level, the view's middle, the Avatar from it
        lda #3
        ldx #8
        jsr drvcmd
        jsr getbyte
        sta dark
        beq .c
        ldy #0
.s:     jsr getbyte
        sta shade,y
        iny
        cpy #121
        bne .s
.c:     cli
.d:     rts

; the chunk whose request is at DATA + A, received at page X
chunkto:
        sta src
        lda #>DATA
        sta src+1
        lda #0
        sta dst
        stx dst+1
        jmp getchunk
; a hidden chunk of the disk: its request (src: track, sector, key) to the 1581; the chunk (counted sectors, a 0 at the end)
; received at dst
getchunk:
        jsr busup
        ldy #0
.req:   lda (src),y
        jsr csend
        iny
        cpy #4
        bne .req
        jmp gcrecv
busup:  sei
        lda $dd00
        and #$07
        sta busfree
        ora #$20
        sta busdata
        lda busfree
        ora #$10
        sta busclk
        rts
gcrecv: jsr getbyte
        beq .got
        sta count
        ldy #0
.b:     jsr getbyte
        sta (dst),y
        iny
        cpy count
        bne .b
        tya
        clc
        adc dst
        sta dst
        bcc gcrecv
        inc dst+1
        bne gcrecv
.got:   cli
        rts

; one byte to the 1581 (marry.s drecv): CLK low (attention) till DATA low, CLK released till DATA high; then 8 bits, each DATA
; set (low = 1), CLK low a while, CLK released a while
csend:  sta cbyte
        txa
        pha
        lda busclk
        sta $dd00
.a:     lda $dd00               ; DATA in (bit 7): until low
        bmi .a
        lda busfree
        sta $dd00
.h:     lda $dd00               ; until high again
        bpl .h
        jsr settle
        ldx #8
.c:     asl cbyte
        lda busfree
        bcc .z
        ora #$20                ; a 1: DATA low
.z:     sta $dd00
        ora #$10                ; CLK low: the bit is there
        sta $dd00
        jsr settle
        and #$ef                ; CLK released (DATA kept)
        sta $dd00
        jsr settle
        dex
        bne .c
        lda busfree
        sta $dd00
        pla
        tax
        rts

; one byte from the 1581 (as the boot program's getbyte; marry.s tells the protocol): DATA low - ready; the 1581 pulls CLK low
; when it has the byte; then each edge of DATA (8: high, low, ... low) asks for the next bit (the highest first), which the 1581 puts
; on CLK (low = 1); a 9th edge (high) - got it, and the 1581 lets CLK go. Twice as fast as a bit's own two-way handshake.
getbyte:
        lda busdata             ; DATA low: ready for a byte
        sta $dd00
.ready: bit $dd00               ; CLK in (bit 6): 0 = low - a byte ready
        bvs .ready
        txa
        pha
        ldx #4
.two:   lda busfree             ; an edge (DATA high): the next bit - the 1581 has it on CLK within ~9 of our cycles
        sta $dd00
        jsr bwait               ; (16 cycles from the edge to the read)
        lda $dd00               ; CLK in: 0 = low = a 1
        asl                     ; bit 6 to bit 7
        asl                     ; ... to the carry: 0 for a 1
        rol value
        lda busdata             ; an edge (DATA low): the next bit
        sta $dd00
        jsr bwait
        lda $dd00
        asl
        asl
        rol value
        dex
        bne .two
        lda busfree             ; the 9th edge (DATA high): got it
        sta $dd00
.free:  bit $dd00               ; until the 1581 lets CLK go
        bvc .free
        pla
        tax
        lda value
        eor #$ff                ; (the bits came in inverted)
bwait:  rts

settle: nop
        nop
        nop
        nop
        nop
        rts

; the event on the square (px, py) for a trigger (A: 1 stepped on, 4 E / K - Run Event Here); carry set if there was one
squareevent:                    ; (carry set: one of its pages ran)
        sta wanttrig
        lda #0
        sta pageran
        lda #255                ; no one is talked to
        sta talker
        ldx #0
        lda evtab
        sta src
        lda evtab+1
        sta src+1
.e:     cpx nevents
        beq .none
        ldy #0
        lda (src),y
        cmp px
        bne .next
        iny
        lda (src),y
        cmp py
        bne .next
        iny
        lda (src),y
        sta pc
        sta cbase
        iny
        lda (src),y
        sta pc+1
        sta cbase+1
        jsr runtalk
        jsr afterrun
        lda pageran
        cmp #1
        rts
.next:  lda src
        clc
        adc #4
        sta src
        bcc .n2
        inc src+1
.n2:    inx
        bne .e
.none:  clc                     ; nothing there
        rts

; after a talk or an event: a Change Map it asked for
afterrun:
        lda gomap
        cmp #255
        beq .done
        cmp curmap
        beq .same
        jsr loadmap
.same:  lda gox                 ; the spot ($FF: the map's start)
        cmp #255
        bne .x
        lda mapsx
.x:     sta px
        lda goy
        cmp #255
        bne .y
        lda mapsy
.y:     sta py
        jsr placeparty
        lda #255
        sta gomap
        jsr drawview
        jsr drawpeople
.done:  sec
        rts

busclk:  .byte 0
cbyte:   .byte 0
value:   .byte 0
count:   .byte 0
curmap:  .byte 0
mapw:    .byte 0
maph:    .byte 0
mapsx:   .byte 0
mapsy:   .byte 0
nevents: .byte 0
evtab:   .word 0
wanttrig: .byte 0
gomap:   .byte 255
gox:     .byte 0
goy:     .byte 0
busfree: .byte 0
busdata: .byte 0

; ---- things: Get (G and a way), the pack, Ztats (Z) ----
MAXCARRY = 32

; the chunk's things (MAPAREA+10: x, y, the tile without it, its name - 4 bytes) whose taken bit is set: their squares bare
thingsgone:
        lda MAPAREA+10
        sta tp
        lda MAPAREA+11
        sta tp+1
        lda #0
        sta thing
.t:     lda thing
        cmp MAPAREA+12
        bcs .done
        jsr istaken
        beq .n
        jsr bare
.n:     lda tp
        clc
        adc #4
        sta tp
        bcc .n2
        inc tp+1
.n2:    inc thing
        bne .t
.done:  rts

; the thing (tp) - its square shows the tile without it
bare:   ldy #2
        lda (tp),y
        pha
        ldy #1
        lda (tp),y
        tax                     ; its row
        lda rowlo,x
        sta mp
        lda rowhi,x
        sta mp+1
        ldy #0
        lda (tp),y
        tay
        pla
        sta (mp),y
        rts

; thing number (thing) of this map taken? - its bit in taken (4 bytes a map: 32 things): A not 0 if so
istaken:
        jsr takenbit
        and taken,x
        rts
takenbit:
        lda curmap
        asl
        asl
        sta tmp
        lda thing
        lsr
        lsr
        lsr
        clc
        adc tmp
        tax                     ; X: the byte
        lda thing
        and #7
        tay
        lda bitsof,y
        rts
bitsof: .byte 1, 2, 4, 8, 16, 32, 64, 128

getkey: lda #<mget
        ldy #>mget
        jsr say
        jsr askway
        bcc .w
        jmp main
.w:     lda px
        clc
        adc dx
        sta nx
        lda py
        clc
        adc dy
        sta ny
        lda MAPAREA+12          ; the things there not yet taken
        sta gend
        lda #0
        jsr gets
        bne .drew
        lda #<mnothing2
        ldy #>mnothing2
        jsr say
        jmp main
.drew:  lda #8                  ; By Pickup Item (extra3.s runat)
        jsr X3+12
        jsr movepeople
        jsr drawview
        jsr drawpeople
        jmp main

; the things A .. gend of square nx, ny not yet taken, into the pack (those past MAPAREA+12 lie in a container): A = 0 none
gets:   sta thing
        asl
        asl
        clc
        adc MAPAREA+10
        sta tp
        lda MAPAREA+11
        adc #0
        sta tp+1
        lda #0
        sta gotany
.t:     lda thing
        cmp gend
        bcs .end
        ldy #0
        lda (tp),y
        cmp nx
        bne .n
        iny
        lda (tp),y
        cmp ny
        bne .n
        ldy #3                  ; (255: a thing events put or take away - not one to pick up)
        lda (tp),y
        cmp #255
        beq .n
        jsr istaken
        bne .n
        ldy #3                  ; into the pack
        lda (tp),y
        jsr gain
        bcs .full
        jsr takenbit            ; taken from now on
        ora taken,x
        sta taken,x
        lda thing
        cmp MAPAREA+12
        bcs .in
        jsr bare
.in:    ldy #3
        lda (tp),y
        jsr sayname             ; "a lantern"
        inc gotany
.n:     lda tp
        clc
        adc #4
        sta tp
        bcc .n2
        inc tp+1
.n2:    inc thing
        bne .t
.end:   lda gotany
        rts
.full:  lda #<mfull
        ldy #>mfull
        jsr say
        jmp .end

; name number A said (a line of its 16 screen codes)
sayname:
        sta tmp
        lda #0
        sta tmp+1
        ldx #4
.m:     asl tmp                 ; * 16
        rol tmp+1
        dex
        bne .m
        lda DATA+42
        clc
        adc tmp
        sta src
        lda DATA+43
        adc tmp+1
        sta src+1
        ldy #15
.c:     lda (src),y
        sta lbuf,y
        dey
        bpl .c
        lda #0
        sta lbuf+16
        lda #<lbuf
        ldy #>lbuf
        jmp say

; Ztats: the name, the numbers, what is carried

; the number num (16 bits) in decimal at lbuf+llen
putnum: lda #0
        sta nlead
        ldx #4
.d:     ldy #0                  ; digit: how many times the power of ten goes in
.s:     lda num
        sec
        sbc tenlo,x
        pha
        lda num+1
        sbc tenhi,x
        bcc .done
        sta num+1
        pla
        sta num
        iny
        bne .s
.done:  pla
        tya
        bne .show
        lda nlead
        bne .show
        cpx #0
        bne .skip
.show:  tya
        ora #$30                ; '0'-'9' are screen codes $30-$39
        ldy llen
        sta lbuf,y
        inc llen
        inc nlead
.skip:  dex
        bpl .d
        rts
tenlo:  .byte <1, <10, <100, <1000, <10000
tenhi:  .byte >1, >10, >100, >1000, >10000

mget:     .scr "get-"
          .byte 0
mnothing2: .scr "nothing there."
          .byte 0
mfull:    .scr "pack is full."
          .byte 0
thing:    .byte 0
gotany:   .byte 0
gend:     .byte 0
pageran:  .byte 0
ncarry:   .byte 0
soff:     .byte 0
num:      .word 0
nlead:    .byte 0
; ---- combat, as Ultima 5: a hostile one reaches you - "Combat!" - the map's combat map with its own monsters; A and a way
; attacks; the monsters chase and strike; all dead: "Victory!" (the one that started it gone for good); off the edge: "Escaped!" ----

; a turn has passed: the people take theirs; in a fight the monsters strike; out of one, a hostile one next to you starts it
aturn:  jsr clocktick
        jsr d2tick              ; the spells' turn, hunger (carry: time stands still)
        bcs .still
        jsr hungry
        jsr movepeople
        lda incombat
        beq .d0
        jsr partyfight
.d0:    jsr drawpeople
        lda incombat
        beq .out
        jsr foesstrike
        jsr anyfoe
        bcs .done
        jmp victory
.done:  rts
.still: jmp drawpeople
.out:   lda grace               ; just escaped: a few turns' start
        beq .look
        dec grace
        rts
.look:  ldx #0
.f:     cpx npeople
        beq .done
        lda peflag,x
        and #2
        beq .n
        jsr nexttome
        bcc .n
        jmp startcombat
.n:     inx
        bne .f
        rts

; is person X right next to the Avatar (a square away, corners too)? carry set if so
nexttome:
        lda tinvis              ; nobody notices the invisible
        beq .see
        clc
        rts
.see:
        lda px
        sta tgx
        lda py
        sta tgy
; is person X a square from (tgx, tgy)? carry set if so
adjacent:
        lda pex,x
        cmp #255
        beq .no
        sec
        sbc tgx
        clc
        adc #1
        cmp #3
        bcs .no
        lda pey,x
        sec
        sbc tgy
        clc
        adc #1
        cmp #3
        bcs .no
        sec
        rts
.no:    clc
        rts

; any hostile one left? carry set if so
anyfoe: ldx #0
.f:     cpx npeople
        beq .none
        lda pex,x
        cmp #255
        beq .n
        lda peflag,x
        and #2+16               ; (16: afraid)
        bne .yes
.n:     inx
        bne .f
.none:  clc
        rts
.yes:   sec
        rts

; the way (Y: 0 north, 1 east, 2 south, 3 west) person X steps toward the Avatar - the longer way first; carry set: none
chaseway:
        lda px
        sta tgx
        lda py
        sta tgy
; the way person X steps toward (tgx, tgy)
chaseto:
        lda tgx
        sec
        sbc pex,x
        sta cdx
        lda tgy
        sec
        sbc pey,x
        sta cdy
        lda cdx                 ; |dx| and |dy|
        bpl .ax
        eor #$ff
        clc
        adc #1
.ax:    sta tmp
        lda cdy
        bpl .ay
        eor #$ff
        clc
        adc #1
.ay:    sta tmp+1
        ora tmp
        beq .none
        lda tmp
        cmp tmp+1
        bcc .vert
        lda cdx                 ; across
        bmi .w
        ldy #1
        clc
        rts
.w:     ldy #3
        clc
        rts
.vert:  lda cdy
        bmi .nn
        ldy #2
        clc
        rts
.nn:    ldy #0
        clc
        rts
.none:  sec
        rts

; the fight starts with person X: the party goes to the map's combat map, the monsters there the fight
startcombat:
        lda MAPAREA+13
        cmp #255
        beq .no                 ; this map has no combat map: no fight
        stx trigger
        lda curmap
        sta retmap
        lda px
        sta retx
        lda py
        sta rety
        lda #<mcombat
        ldy #>mcombat
        jsr say
        lda MAPAREA+13
        jsr loadmap
        lda MAPAREA+14
        sta px
        lda MAPAREA+15
        sta py
        lda #1
        sta incombat
        jsr placeparty
        jsr drawview
        jsr drawpeople
.no:    rts

; A and a way: strike whoever is there
attackkey:
        lda #<mattack
        ldy #>mattack
        jsr say
        jsr askway
        bcc .w
        jmp main
.w:     lda px
        clc
        adc dx
        sta nx
        lda py
        clc
        adc dy
        sta ny
        lda nx
        ldy ny
        jsr someone
        bcc .nothing
        cpx #255
        beq .nothing
        lda peflag,x
        and #4
        bne .nothing
        stx foe
        jsr random              ; about 5 in 8 land
        cmp #160
        bcs .miss
        jsr weaponpow           ; the damage (blow): strength, the readied weapon, less the foe's armour
        sta bw
        ldx foe
        lda pearm,x
        sta ba
        ldy #4
        jsr avatarstat
        jsr blow
        sta tmp
        bne .dmg
        lda #<mnoeffect
        ldy #>mnoeffect
        jsr say
        jmp .turn
.dmg:   jsr hurtfoe
        jmp .turn
.miss:  lda #<mmissed
        ldy #>mmissed
        jsr say
        jmp .turn
.nothing:
        lda #<mnothing2
        ldy #>mnothing2
        jsr say
.turn:  jsr aturn
        jmp main

; the foe loses tmp hit points: "hit!" or "killed!"
hurtfoe:
        ldx foe
        lda pehp,x
        sec
        sbc tmp
        sta pehp,x
        beq .killed
        bcc .killed
        lda #<mhit
        ldy #>mhit
        jmp say
.killed:
        lda #255
        jsr award               ; its experience (255: the Avatar's)
        lda #255
        sta pex,x
        sta pey,x
        lda #<mkilled
        ldy #>mkilled
        jmp say

; the monsters next to the Avatar strike: about half land, the damage a blow
foesstrike:
        ldx #0
.f:     cpx npeople
        beq .done
        lda peflag,x
        and #2+8                ; (8: asleep)
        cmp #2
        bne .n
        jsr nexttome
        bcs .me
        stx foe                 ; not next to the Avatar: next to one of the party?
        jsr strikeally
        ldx foe
        jmp .n
.me:    stx foe
        jsr random
        cmp hitlim
        bcs .miss
        jsr armourtotal         ; the damage (blow): its strength, its weapon, less the Avatar's readied armour
        sta ba
        ldx foe
        lda pewpn,x
        sta bw
        lda pestr,x
        jsr blow
        sta tmp
        bne .hurt
        lda #<mholds
        ldy #>mholds
        jsr say
        jmp .miss
.hurt:  jsr hurtavatar
        lda #<mhurt
        ldy #>mhurt
        jsr say
        lda #2                  ; the border flashes red
        sta $d020
        ldx #0
.w:     dex
        bne .w
        lda #0
        sta $d020
.miss:  ldx foe
.n:     inx
        bne .f
.done:  rts

; the Avatar loses tmp hit points (DATA+45's first word); at 0: dead
hurtavatar:
        lda DATA+45
        sta src
        lda DATA+46
        sta src+1
        ldy #0
        lda (src),y
        sec
        sbc tmp
        sta (src),y
        iny
        lda (src),y
        sbc #0
        sta (src),y
        bmi .dead
        dey
        ora (src),y
        beq .dead
        rts
.dead:  lda #0
        ldy #0
        sta (src),y
        iny
        sta (src),y
        lda #<mdied
        ldy #>mdied
        jsr say
        jmp EXTRA+36            ; extra.s: a key, then the last Save again

; the Avatar's number Y (DATA+45: 0 hits, 4 strength, 6 dexterity...): A (its low byte)
avatarstat:
        lda DATA+45
        sta src
        lda DATA+46
        sta src+1
        lda (src),y
        rts

; A / 3 (A up to 255)
div3:   ldx #0
.l:     cmp #3
        bcc .d
        sbc #3
        inx
        bne .l
.d:     txa
        rts

; a random number 0 .. A-1 (A at least 1)
randomupto:
        sta rmax
        jsr random
.l:     cmp rmax
        bcc .d
        sec
        sbc rmax
        jmp .l
.d:     rts

; all the monsters dead: back where the party was, the one that started it gone for good
victory:
        lda #<mvictory
        ldy #>mvictory
        jsr say
        lda retmap              ; its defeat bit (as a taken thing's: 4 bytes a map)
        asl
        asl
        sta tmp
        lda trigger
        lsr
        lsr
        lsr
        clc
        adc tmp
        tax
        lda trigger
        and #7
        tay
        lda bitsof,y
        ora defeated,x
        sta defeated,x
        jmp backout

; off the combat map's edge: back, the monster still there (a few turns' start)
escape: lda #<mescaped
        ldy #>mescaped
        jsr say
        lda #3
        sta grace
backout:
        lda #0
        sta incombat
        lda retmap
        jsr loadmap
        lda retx
        sta px
        lda rety
        sta py
        jsr placeparty
        jsr drawview
        jsr drawpeople
        jmp main

; after a map is loaded: the people defeated there before stay gone
gonepeople:
        ldx #0
.p:     cpx npeople
        beq .done
        stx thing
        lda curmap
        asl
        asl
        sta tmp
        txa
        lsr
        lsr
        lsr
        clc
        adc tmp
        tay
        lda thing
        and #7
        tax
        lda bitsof,x
        and defeated,y
        beq .n
        ldx thing
        lda #255
        sta pex,x
        sta pey,x
.n:     ldx thing
        inx
        bne .p
.done:  rts

mcombat:  .scr "combat!"
          .byte 0
mattack:  .scr "attack-"
          .byte 0
mhit:     .scr "hit!"
          .byte 0
mmissed:  .scr "missed!"
          .byte 0
mkilled:  .scr "killed!"
          .byte 0
mhurt:    .scr "you are hit!"
          .byte 0
mdied:    .scr "thou art dead!"
          .byte 0
mvictory: .scr "victory!"
          .byte 0
mescaped: .scr "escaped!"
          .byte 0
mpass:    .scr "pass"
          .byte 0
incombat: .byte 0
grace:    .byte 0
retmap:   .byte 0
retx:     .byte 0
rety:     .byte 0
trigger:  .byte 0
foe:      .byte 0
cdx:      .byte 0
cdy:      .byte 0
rmax:     .byte 0
; where the view looks: the Avatar - or, on a combat map, its middle (the whole fight in view, as Ultima 5); the Avatar's
; sprite where it stands in the view
setcam: lda px
        ldy py
        ldx incombat
        beq .set
        lda mapw
        lsr
        pha
        lda maph
        lsr
        tay
        pla
.set:   sta camx
        sty camy
        lda px                  ; the Avatar's sprite: 24 + (px - camx + 5) * 16 - 4
        sec
        sbc camx
        clc
        adc #HALF
        asl
        asl
        asl
        asl
        clc
        adc #20
        sta $d000
        lda py
        sec
        sbc camy
        clc
        adc #HALF
        asl
        asl
        asl
        asl
        clc
        adc #48
        sta $d001
        rts
camx:   .byte 0
camy:   .byte 0

; ---- equipment (Ultima 5's Ready): each thing carried has its readied bit (rdy); a weapon (one at a time) and armour ----
; the Avatar's starting things (DATA+49 how many, DATA+50 them: the name, 1 readied)
startgear:
        lda DATA+49
        cmp #MAXCARRY+1
        bcc .n
        lda #MAXCARRY
.n:     sta ncarry
        lda DATA+50
        sta src
        lda DATA+51
        sta src+1
        ldx #0
        ldy #0
.c:     cpx ncarry
        beq .d
        lda (src),y
        sta carry,x
        iny
        lda (src),y
        sta rdy,x
        iny
        inx
        bne .c
.d:     rts

; what the name A is (DATA+47, 2 bytes a name): ikind (0 a thing, 1 a weapon, 2 armour), ipow (its damage or points)
iteminfo:
        sta tmp
        lda #0
        sta tmp+1
        asl tmp
        rol tmp+1
        lda DATA+47
        clc
        adc tmp
        sta src
        lda DATA+48
        adc tmp+1
        sta src+1
        ldy #0
        lda (src),y
        sta ikind
        iny
        lda (src),y
        sta ipow
        rts

; the weapon readied: carry set, rj = its place in the pack, ipow its damage; carry clear: bare hands
findweapon:
        lda #0
        sta rj
.l:     lda rj
        cmp ncarry
        bcs .no
        tax
        lda rdy,x
        beq .n
        lda carry,x
        jsr iteminfo
        lda ikind
        cmp #1
        bne .n
        sec
        rts
.n:     inc rj
        bne .l
.no:    clc
        rts

; a thing named A for the Avatar: into the pack (carry set: full) - money (kinds 6, 7: x 10) to the gold
gain:   pha
        jsr iteminfo
        lda ikind
        cmp #6
        beq .m
        cmp #7
        beq .m10
        ldx ncarry
        cpx #MAXCARRY
        pla
        bcs .x
        sta carry,x
        lda #0
        sta rdy,x
        inc ncarry
.x:     rts
.m10:   ldx #10
        bne .g
.m:     ldx #1
.g:     pla
.a:     ldy #16                 ; the gold: the Avatar's number 8
        jsr avatarstat
        clc
        adc ipow
        sta (src),y
        iny
        lda (src),y
        adc #0
        sta (src),y
        dex
        bne .a
        clc
        rts

; ---- (moved here from extra2.s: b867) ----
; PAYV u16 variable, u16 else / PAY u16 price, u16 else: from the gold, or the else place
wpayv:  jsr fetch16
        lda tmp
        asl
        tax
        lda vars,x
        sta m_x
        lda vars+1,x
        sta m_y
        jmp wpaid
wpay:   jsr fetch16
        lda tmp
        sta m_x
        lda tmp+1
        sta m_y
wpaid:  jsr fetch16
        lda tmp
        sta m_t
        lda tmp+1
        sta m_h
        ldy #16
        jsr avatarstat
        sec
        sbc m_x
        tax
        iny
        lda (src),y
        sbc m_y
        bcc welse
        sta (src),y
        dey
        txa
        sta (src),y
        rts
welse:  lda m_t
        sta tmp
        lda m_h
        sta tmp+1
        jmp goto
; SELL u16 name, u16 price, u16 else: one not readied
wsell:  jsr fetch16
        lda tmp
        sta m_n
        jsr fetch16
        lda tmp
        sta m_x
        lda tmp+1
        sta m_y
        jsr fetch16
        lda tmp
        sta m_t
        lda tmp+1
        sta m_h
        ldx #0
.l:     cpx ncarry
        bcs welse
        lda carry,x
        cmp m_n
        bne .n
        lda rdy,x
        beq .got
.n:     inx
        bne .l
.got:   jsr dropat
        ldy #16
        jsr avatarstat
        clc
        adc m_x
        sta (src),y
        iny
        lda (src),y
        adc m_y
        sta (src),y
        rts

; ---- the lasting spells (magic1-3.s): the light by the clock, the others a half second a turn walking, more in a fight ----
d2tick: lda tlight
        sec
        sbc mpt
        bcs .l
        lda #0
.l:     sta tlight
        lda ails                ; poisoned: now and then it hurts (DATA+213 at most), and it wears off
        and #1
        beq .np
        jsr random
        cmp #6
        bcs .np
        lda DATA+213
        jsr randomupto
        clc
        adc #1
        sta poisn
        jsr random
        cmp #32
        bcs .np
        dec ails
.np:    inc tphase
        lda tphase
        and #1
        ldx incombat
        beq .w
        clc
        adc #1
.w:     sta m_n
        ldx #2
.t:     lda tprot,x
        sec
        sbc m_n
        bcs .s
        lda #0
.s:     sta tprot,x
        dex
        bpl .t
        lda tprot
        bne .p
        lda #128
        sta hitlim
.p:     ldx #0                  ; who sleeps wakes (one turn in 12), who is afraid or charmed gets over it (one in 50)
.f:     cpx npeople
        bcs .d
        jsr random
        cmp #5
        bcs .n1
        lda peflag,x
        and #16+32
        beq .n1
        lda peflag,x
        asl                     ; (64, it was a foe: 128)
        bpl .n0
        lda peflag,x
        and #255-16-32-64
        ora #2
        bne .st
.n0:    lda peflag,x
        and #255-16-32
        jmp .st
.n1:    cmp #0
        lda rnd
        cmp #21
        bcs .n
        lda peflag,x
        and #255-8
.st:    sta peflag,x
.n:     inx
        bne .f
.d:     lda hour                ; an hour later: food used up (0 .. DATA+199 of it), a camp heals sooner again
        cmp wh0
        beq .m
        sta wh0
        lda restw
        beq .nr
        dec restw
.nr:    lda DATA+199
        beq .m
        clc
        adc #1
        jsr randomupto
        sta m_n
        ldy #18
        jsr avatarstat
        sec
        sbc m_n
        bcs .fd
        lda #0
.fd:    sta (src),y
.m:     lda DATA+199            ; hungry (at or below DATA+200): said now and then; at 0 it hurts (DATA+201 in 100 a turn, DATA+202 points)
        beq .ts
        ldy #18
        jsr avatarstat
        cmp DATA+200
        beq .hu
        bcs .ts
.hu:    cmp #0
        bne .say
        lda #100
        jsr randomupto
        cmp DATA+201
        bcs .say
        lda #3
        bne .set
.say:   lda #8
        jsr randomupto
        cmp #0
        bne .ts
        ldy #18
        jsr avatarstat
        cmp #1
        lda #1
        bcs .set
        lda #2
.set:   sta hungf
.ts:    lda tstop
        cmp #1                  ; carry set: time stands still
        rts

wh0:    .byte 255
d2who:  ldx who
        lda peflag,x
        and #8
        bne .no
        lda peflag,x
        and #2
        beq .a
        lda tinvis
        bne .no
.a:     lda peflag,x
        and #16
        beq .yes
        jsr chaseway            ; afraid: the other way
        tya
        eor #2
        ldx who
        sta pway,x
.yes:   clc
        rts
.no:    sec
        rts
m_n:     .byte 0
m_t:     .byte 0
m_h:     .byte 0
m_x:     .byte 0
m_y:     .byte 0

; thing X out of the pack (the ones after it move up; X kept)
dropat: stx dropx
.s:     inx
        cpx ncarry
        bcs .e
        lda carry,x
        sta carry-1,x
        lda rdy,x
        sta rdy-1,x
        jmp .s
.e:     dec ncarry
        ldx dropx
        rts
dropx:  .byte 0

; ---- the parts the 1581 hands over (the Command Keys' table: DATA+162): a key's event, or machine code, at SCRIPT; a page at PGBUF ----
SCRIPT  = $6d00
PGBUF   = $6f00
ovpage: jsr findkey             ; the part A of the magic, to $6F00
        lda #>PGBUF
        bne ovget
x3key:  jsr findkey
        bcs .hit
        lda kk
        rts
.hit:   ldy #1
        lda (xp),y
        sta need                ; (254: machine code - the magic)
        cmp #254
        bcs .q
        jsr sayname
.q:     lda #>SCRIPT
        jsr ovget
        lda need
        cmp #254
        bne .ev
        jmp SCRIPT
.ev:    lda #<SCRIPT
        sta pc
        sta cbase
        lda #>SCRIPT
        sta pc+1
        sta cbase+1
        jmp keyrun
; the chunk of the table's entry xp to page A
ovget:  sta dst+1
        lda #0
        sta dst
        lda #2
        jsr xpplus
        lda xp
        sta src
        lda xp+1
        sta src+1
        jmp getchunk
findkey:
        sta kk
        lda DATA+162
        sta xp
        lda DATA+163
        sta xp+1
        ldx DATA+164
        beq .none
.l:     ldy #0
        lda (xp),y
        cmp kk
        beq .hit
        lda #6
        jsr xpplus
        dex
        bne .l
.none:  clc
.hit:   rts
keyrun: lda kk
        sta curscr
        lda #0
        sta wanttrig
        lda #1
        sta lastok
        lda #255
        sta talker
        jsr runtalk
        jsr afterrun
        jsr drawview
        jsr drawpeople
        jsr aturn               ; it is a turn, as Windows
        sec
        rts
xpplus: clc
        adc xp
        sta xp
        bcc .x
        inc xp+1
.x:     rts
; part A run from inside an event: an event that lies at SCRIPT itself is fetched again afterwards (pc kept)
callpart:
        tax
        lda curscr
        pha
        txa
        jsr x3key
        pla
        sta curscr
        lda pc+1
        and #$fe
        cmp #>SCRIPT
        bne .x
        lda curscr
        jsr findkey
        bcc .x
        lda #>SCRIPT
        jsr ovget
.x:     clc
        rts
kk:     .byte 0
need:   .byte 0
curscr: .byte 0
tphase: .byte 0
poisn:  .byte 0
earned: .byte 0

; AIL u16 map, u16 who, u8 what (1 poisoned, 2 asleep, 4 paralyzed, 32 invisible, 64 protected), u8 on - the Avatar's
wail:   jsr fetch16
        lda tmp+1
        pha
        jsr fetch16
        jsr fetch
        sta m_n
        jsr fetch
        tay
        pla
        bpl .x
        lda m_n
        cmp #32
        bcs .t
        cpy #0
        beq .cure
        ora ails
        bne .s
.cure:  eor #255
        and ails
.s:     sta ails
.x:     clc
        rts
.t:     ldx #1                  ; invisible: tinvis, protected: tprot
        cmp #32
        beq .u
        dex
.u:     tya
        beq .v
        lda #150
.v:     sta tprot,x
        cpx #0
        bne .x
        tay
        beq .x
        lda #90
        sta hitlim
        bne .x

; asleep, paralyzed: the turns go by without the Avatar
helpless:
        jsr random
        ldx ails
        cmp #21                 ; asleep: one turn in 12 he wakes
        bcs .p
        txa
        and #255-2
        tax
.p:     cmp #1
        bcs .q
        txa
        and #255-4
        tax
.q:     stx ails
        lda #<mzzz
        ldy #>mzzz
        jsr say
        jsr aturn
        jmp main
mzzz:   .scr "..."
        .byte 0

; foe X killed by A: what it is worth (its name's kind 11: the points, 12: x 10); past what the next level needs: earned
award:  sta kk
        stx foe
        lda pename,x
        jsr iteminfo
        ldy #1
        lda ikind
        cmp #11
        beq .one
        cmp #12
        bne .x
        ldy #10
.one:   sty need
        lda kk
        cmp #255
        bne .ally
        jsr needs               ; short of the next level before?
        php
        ldy #12
        jsr avatarstat          ; (his experience at src)
.a:     ldy #12
        lda (src),y
        clc
        adc ipow
        sta (src),y
        iny
        lda (src),y
        adc #0
        sta (src),y
        dec need
        bne .a
        plp
        bcs .x                  ; (earned already)
        jsr needs
        bcc .x
        inc earned
.x:     ldx foe
        rts
.ally:  tax                     ; one of the party: in 50s, the rest by chance
.b:     lda ipow
.c:     cmp #50
        bcc .d
        sbc #50
        inc ptexp,x
        bne .c
.d:     sta tmp2
        lda #50
        jsr randomupto
        cmp tmp2
        bcs .e
        inc ptexp,x
.e:     dec need
        bne .b
        beq .x
; carry set: the Avatar has more experience than his level needs for the next (DATA+203: a word a level, DATA+205 how many)
needs:  ldy #10
        jsr avatarstat
        sec
        sbc #1
        cmp DATA+205
        bcs .no
        asl
        tay
        lda DATA+203
        sta dst
        lda DATA+204
        sta dst+1
        lda (dst),y
        sta tmp
        iny
        lda (dst),y
        sta tmp+1
        ldy #12
        lda tmp
        cmp (src),y
        iny
        lda tmp+1
        sbc (src),y
        bcs .no                 ; needs >= has
        sec
        rts
.no:    clc
        rts
; the hero's sprite: himself, or what he rides (its look ridel)
rideset:
        lda ride
        beq .me
        ldy ridel
        lda DATA+40
        sta src
        lda DATA+41
        sta src+1
        lda (src),y
        tax
        tya
        clc
        adc #33
        bne .s
.me:    ldx DATA+7
        lda #32
.s:     sta SCREEN+$3f8
        stx $d027
        rts
ride:   .byte 0                 ; its name's number + 1 (0: on foot), 1 on land 2 on water 3 in the air, its look
ridek:  .byte 0
ridel:  .byte 0

; after a turn: hungry, starving (extra2.s d2tick: hungf)
hungry: lda poisn               ; the poison
        beq .np
        sta tmp
        lda #0
        sta poisn
        lda #<mpois
        ldy #>mpois
        jsr say
        jsr hurtavatar
.np:    lda hungf
        beq .x
        ldx #0
        stx hungf
        ldx #<mhungry
        ldy #>mhungry
        cmp #1
        beq .s
        ldx #<mstarve
        ldy #>mstarve
        cmp #3
        bcc .s
        txa
        jsr say
        lda DATA+202
        sta tmp
        jmp hurtavatar
.s:     txa
        jmp say
.x:     rts
mpois:    .scr "poison!"
          .byte 0
mhungry:  .scr "hungry!"
          .byte 0
mstarve:  .scr "starving!"
          .byte 0
hungf:    .byte 0

; a number typed (figures, DEL, Return): num, llen how many figures
typenum:
        jsr typeline
        lda #0
        sta num
        sta num+1
        ldx #0
.d:     cpx wlen
        beq .x
        lda num                 ; x 10 + the figure
        sta tmp
        lda num+1
        sta tmp+1
        ldy #9
.t:     lda num
        clc
        adc tmp
        sta num
        lda num+1
        adc tmp+1
        sta num+1
        dey
        bne .t
        lda wbuf,x
        and #15
        clc
        adc num
        sta num
        bcc .n
        inc num+1
.n:     inx
        bne .d
.x:     rts

; the damage of the Avatar's weapon: A (bare hands 1, as the Windows engine)
weaponpow:
        jsr findweapon
        bcc .bare
        lda ipow
        rts
.bare:  lda #1
        rts

; all the armour readied: A (at most 120)
armourtotal:
        lda #0
        sta atot
        sta rj
.l:     lda rj
        cmp ncarry
        bcs .d
        tax
        lda rdy,x
        beq .n
        lda carry,x
        jsr iteminfo
        lda ikind
        cmp #2
        bne .n
        lda atot
        clc
        adc ipow
        cmp #121
        bcc .s
        lda #120
.s:     sta atot
.n:     inc rj
        bne .l
.d:     lda atot
        rts

; a blow that landed (Exult's apply_damage, as U6GameWindow.Weapons.cs WeaponDamage): A = strength, bw the weapon's damage, ba
; the armour. 1 + random(strength / 3) (if any) + 1 + random(weapon), less 1 + random(armour) (if any); at least 0. A = it.
blow:   jsr div3
        sta bs
        lda #0
        sta bd
        lda bs
        beq .w
        jsr randomupto
        clc
        adc #1
        sta bd
.w:     lda bw
        bne .w2
        lda #1
.w2:    jsr randomupto
        sec
        adc bd
        sta bd
        lda ba
        beq .d
        jsr randomupto
        clc
        adc #1
        sta bs
        lda bd
        sec
        sbc bs
        bcs .s
        lda #0
.s:     sta bd
.d:     lda bd
        rts

mnoeffect: .scr "no effect!"
           .byte 0
mholds:    .scr "armour holds!"
           .byte 0
ikind:     .byte 0
ipow:      .byte 0
rj:        .byte 0
atot:      .byte 0
bw:        .byte 0
ba:        .byte 0
bs:        .byte 0
bd:        .byte 0

; ---- the party (Ultima 5): up to 5 with the Avatar - Join Party in a talk (the one talked to); they follow, fight, heal ----
; Each one: name, look, hit points, most, strength, weapon, armour; on a map they are people too (ptslot: their place in the
; people, 255 none) - flag 4, their pehp their place in the party.
MAXPARTY = 5

; after a map's people are read: the party's living ones are people too (placed by placeparty)
addparty:
        ldy #0
.m:     cpy nparty
        beq .d
        lda #255
        sta ptslot,y
        lda pthp,y
        beq .n
        ldx npeople
        cpx #MAXPEOPLE
        bcs .n
        txa
        sta ptslot,y
        lda #255
        sta pex,x
        sta pey,x
        lda ptlook,y
        sta pelook,x
        lda #4
        sta peflag,x
        lda #0
        sta petalklo,x
        sta petalkhi,x
        tya
        sta pehp,x
        lda ptstr,y
        sta pestr,x
        lda ptwpn,y
        sta pewpn,x
        lda ptarm,y
        sta pearm,x
        lda ptname,y
        sta pename,x
        inc npeople
.n:     iny
        bne .m
.d:     rts

; the party where the Avatar is (they step out behind) - in a fight, beside the Avatar where there is room
placeparty:
        ldx #0
.m:     cpx nparty
        bne .one
        rts
.one:   ldy ptslot,x
        cpy #255
        beq .n
        lda ride                ; aboard: out of sight with the Avatar
        beq .r
        lda #255
        sta pex,y
        sta pey,y
        bne .n
.r:     lda px
        sta pex,y
        lda py
        sta pey,y
        lda incombat
        beq .n
        stx pm
        sty pslot
        lda px
        clc
        adc offx,x
        sta nx
        lda py
        clc
        adc offy,x
        sta ny
        lda nx
        cmp mapw
        bcs .k
        lda ny
        cmp maph
        bcs .k
        ldy nx
        ldx ny
        jsr tileat
        tax
        lda flags,x
        and #1
        bne .k
        lda nx
        ldy ny
        jsr someone
        bcs .k
        ldx pslot
        lda nx
        sta pex,x
        lda ny
        sta pey,x
.k:     ldx pm
.n:     inx
        jmp .m
offx:   .byte 255, 1, 254, 2, 0
offy:   .byte 0, 0, 0, 0, 1

; the Avatar stepped (from oldx, oldy): each one of the party steps where the one before stood - not in a fight
followparty:
        lda incombat
        ora ride
        bne .d
        ldx #0
.m:     cpx nparty
        beq .d
        ldy ptslot,x
        cpy #255
        beq .n
        lda pex,y
        pha
        lda oldx
        sta pex,y
        pla
        sta oldx
        lda pey,y
        pha
        lda oldy
        sta pey,y
        pla
        sta oldy
.n:     inx
        bne .m
.d:     rts

; a fight's turn for the party: each one strikes a foe next to them, else steps toward one
partyfight:
        ldx #0
.m:     cpx nparty
        bne .one
        rts
.one:   stx pm
        ldy ptslot,x
        cpy #255
        bne .o2
        jmp .nx
.o2:    sty pslot
        lda pex,y
        sta tgx
        lda pey,y
        sta tgy
        ldx #0
.f:     cpx npeople
        beq .walk
        lda peflag,x
        and #2
        beq .fn
        jsr adjacent
        bcc .fn
        jmp .strike
.fn:    inx
        bne .f
.walk:  ldx #0                  ; toward the first foe still standing
.g:     cpx npeople
        bne .g2
        jmp .nx
.g2:    lda pex,x
        cmp #255
        beq .gn
        lda peflag,x
        and #2
        bne .go
.gn:    inx
        bne .g
.go:    lda pex,x
        sta tgx
        lda pey,x
        sta tgy
        ldx pslot
        jsr chaseto
        bcc .fb23284
        jmp .nx
.fb23284:
        ldx pslot
        lda pex,x
        clc
        adc wayx,y
        sta nx
        lda pey,x
        clc
        adc wayy,y
        sta ny
        lda nx
        cmp mapw
        bcc .fb33298
        jmp .nx
.fb33298:
        lda ny
        cmp maph
        bcs .nx
        ldy nx
        ldx ny
        jsr tileat
        tax
        lda flags,x
        and #1
        bne .nx
        lda nx
        ldy ny
        jsr someone
        bcs .nx
        ldx pslot
        lda nx
        sta pex,x
        lda ny
        sta pey,x
        jmp .nx
.strike:
        stx foe
        jsr random              ; about 5 in 8 land, as the Avatar's
        cmp #160
        bcs .nx
        ldx pm
        lda ptwpn,x
        sta bw
        ldx foe
        lda pearm,x
        sta ba
        ldx pm
        lda ptstr,x
        jsr blow
        beq .nx
        sta tmp
        ldx foe
        lda pehp,x
        sec
        sbc tmp
        sta pehp,x
        beq .kill
        bcs .nx
.kill:  ldx foe
        lda pm
        jsr award
        lda #255
        sta pex,x
        sta pey,x
        lda #<mkilled
        ldy #>mkilled
        jsr say
.nx:    ldx pm
        inx
        jmp .m

; the foe (foe) not next to the Avatar strikes one of the party next to it (about half land)
strikeally:
        ldx #0
.m:     cpx nparty
        bne .one
        rts
.one:   stx pm
        ldy ptslot,x
        cpy #255
        beq .n
        lda pex,y
        sta tgx
        lda pey,y
        sta tgy
        ldx foe
        jsr adjacent
        bcc .n
        jsr random
        bpl .hit
        rts
.hit:   ldx pm
        lda ptarm,x
        sta ba
        ldx foe
        lda pewpn,x
        sta bw
        lda pestr,x
        jsr blow
        bne .hurt
        rts
.hurt:  sta tmp2
        ldx pm
        lda ptname,x
        jsr sayname
        ldx pm
        lda pthp,x
        sec
        sbc tmp2
        beq .dead
        bcc .dead
        sta pthp,x
        lda #<mallyhit
        ldy #>mallyhit
        jmp say
.dead:  lda #0
        sta pthp,x
        ldy ptslot,x
        lda #255
        sta pex,y
        sta pey,y
        sta ptslot,x
        lda #<mkilled
        ldy #>mkilled
        jmp say
.n:     ldx pm
        inx
        jmp .m

; Hole up: the living ones heal as the Avatar (most / 3 + 1, at most the most)

mallyhit: .scr "is hit!"
          .byte 0
nparty:   .byte 0
ptname:   .fill MAXPARTY
ptlook:   .fill MAXPARTY
pthp:     .fill MAXPARTY
ptmax:    .fill MAXPARTY
ptstr:    .fill MAXPARTY
ptwpn:    .fill MAXPARTY
ptarm:    .fill MAXPARTY
ptlvl:    .fill MAXPARTY
ptexp:    .fill MAXPARTY          ; (in 50s)
ptslot:   .fill MAXPARTY
talker:   .byte 255
jflag:    .byte 0
jwho:     .byte 0
pm:       .byte 0
pslot:    .byte 0
oldx:     .byte 0
oldy:     .byte 0
tgx:      .byte 0
tgy:      .byte 0
tmp2:     .byte 0

hour:     .byte 6
minute:   .byte 0
mday:     .word 0
dayn:     .word 0                 ; the days gone by (saved with the clock)
mpt:      .byte 1
hasdrv:   .byte 0
dark:     .byte 0
sidx:     .byte 0
dmask:    .byte $ff, $ff
cbuf:     .fill 8

; ---- the disks and Save Game's parts extra.s has no room for ----
; map A's disk not the one in the drive: the words (Ultima 6 settings > Disk Swap screen) said, a key waited for, the disk's header
; (40/0, the chain read raw - key 0) read into MAPAREA and its ID checked ("D" and its number); asked again till it's the one. A kept.
xdisk:  pha
        tax
        lda DATA+111,x
        beq .ok                 ; (0: a game on one disk)
        jsr xdput               ; (the disk asked for, in the drive)
.ok:    pla
        rts
; disk A in the drive: at once, or asked for until it is
xdput:  ldx TWO81                ; a second 1581 with this disk in it: that one (marry.s)
        beq .one
        cmp d9disk
        bne .eight
        lda #9
        jmp xsel
.eight: pha
        lda #8
        jsr xsel
        pla
.one:   cmp xdcur
        bne .other
        jmp .ok
.other: sta xdwant
.ask:   lda #2                  ; (the border red while it waits)
        sta $d020
        lda DATA+143            ; the words for disk xdwant: past the lines of the ones before
        sta xp
        lda DATA+144
        sta xp+1
        ldx xdwant
.skip:  dex
        beq .say
.sk1:   ldy #0                  ; a line (or the end of a disk's: an empty one)
        lda (xp),y
        pha
.sk2:   lda (xp),y
        iny
        cmp #0
        bne .sk2
        jsr xpadd
        pla
        bne .sk1
        jmp .skip
.say:   ldy #0
        lda (xp),y
        beq .key
        lda xp
        ldy xp+1
        jsr say
        ldy #0
.sl:    lda (xp),y
        iny
        cmp #0
        bne .sl
        jsr xpadd
        jmp .say
.key:   jsr GETIN
        beq .key
        lda #0
        sta $d020
        sta BITMAP+$14          ; (a disk that couldn't be read leaves nothing to match)
        jsr xhead
        sei
        lda #$35                ; (the RAM under the kernal)
        sta $01
        lda BITMAP+$14          ; the header's ID (bytes $16, $17: sent from its third byte)
        ldx BITMAP+$15
        ldy #$36
        sty $01
        cli
        cmp #$44                ; "D"
        bne .again
        txa
        sec
        sbc #$30
        cmp xdwant
        beq .in
.again: jmp .ask
.in:    sta xdcur
        jsr xclean
.ok:    rts
; the disk's header and directory into the view's bitmap (drawn anew after: a Save must not lose the map)
xhead:  lda #<xdreq
        sta src
        lda #>xdreq
        sta src+1
        lda #0
        sta dst
        lda #>BITMAP
        sta dst+1
        jmp getchunk
; which disk is in the drive: the sum of its header (its name, its ID) - A
xwhich: jsr xhead
        sei
        lda #$35
        sta $01
        lda #>BITMAP
        ldx #1
        jsr xsumx
        ldy #$36
        sty $01
        cli
        rts
; the bitmap's top (1 KB) clean again after it held a piece of the disk; the name back
xclean: ldx #0
        txa
.c:     sta BITMAP,x
        sta BITMAP+$100,x
        sta BITMAP+$200,x
        sta BITMAP+$300,x
        inx
        bne .c
        jmp showname
xpadd:  tya                     ; xp + Y
        clc
        adc xp
        sta xp
        bcc .x
        inc xp+1
.x:     rts
xdreq:  .byte 40, 0, 0, 0       ; the header's chain (40/0, then the directory), not scrambled
; the 1581 that answers from now on (A: 8 or 9): ATN held 10 ms with CLK free, then its number (marry.s dcount, dtake)
xsel:   cmp cursel
        beq .x
        sta cursel
        jsr busup
        lda busfree
        ora #$08                ; ATN low
        jsr .hold
        lda busfree
        jsr .hold
        lda cursel
        jsr csend
        cli
.x:     rts
.hold:  sta $dd00
        ldy #10
.w:     dex
        bne .w
        dey
        bne .w
        rts
TWO81   = $02fe
RIDECHK = $02a7                 ; a vehicle's step (extra2.s d2init copies it there)
cursel: .byte 8
d9disk: .byte 0                 ; the disk in drive 9 (2 or more; 0: none)
xdcur:  .byte 1                 ; the disk in the drive (the first: the boot disk)
xdwant: .byte 0

SV      = pway                  ; (extra.s Save Game)
; the sum of the 1 KB at page A
xsum:   ldx #4
xsumx:  sta xp+1                ; (X pages)
        lda #0
        sta xp
        tay
.s:     clc
        adc (xp),y
        iny
        bne .s
        inc xp+1
        dex
        bne .s
        tay
        rts
; the loose numbers into (A 0) or out of (A 1) the block's free end
xloose: sta xdir
        lda #<(SV+4)
        sta xp
        lda #>(SV+4)
        sta xp+1
        ldx #NLOOSE-1
.e:     lda svlo,x
        sta src
        lda svhi,x
        sta src+1
        bne .a
        lda DATA+45             ; (0: the Avatar's numbers)
        sta src
        lda DATA+46
        sta src+1
.a:     ldy svlen,x
.c:     dey
        lda xdir
        bne .o
        lda (src),y
        sta (xp),y
        jmp .nx
.o:     lda (xp),y
        sta (src),y
.nx:    tya
        bne .c
        ldy svlen,x
        jsr xpadd
        dex
        bpl .e
        rts
NLOOSE = 10                      ; (89 bytes at most: SV+4 .. SVEND)
svlo:   .byte <px, <curmap, <hour, <ncarry, <nparty, <npeople, <dfac, <xnosave, <ride, 0
svhi:   .byte >px, >curmap, >hour, >ncarry, >nparty, >npeople, >dfac, >xnosave, >ride, 0
svlen:  .byte 2, 1, 6, 1, MAXPARTY*9+1, 1, 1, 1, 3, 20

xmsav:  .scr "saving..."
        .byte 0
xmok:   .scr "saved."
        .byte 0
xmbad:  .scr "disk error!"
        .byte 0
xmnot:  .scr "not now!"
        .byte 0
xmon:   .scr "journey on? y/n"
        .byte 0

; ---- data ----
mvmark: .byte 0                 ; the small map (extra2.s d2map): the party marked, squares a cell, its corner
mvs:    .byte 0
mvx0:   .byte 0
mvy0:   .byte 0
dfac:   .byte 0                 ; a dungeon's facing: 0 N, 1 E, 2 S, 3 W
xnosave: .byte 0                ; an event forbade saving
xdir:   .byte 0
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
rowlo:  .fill 128               ; (no map has more rows)
rowhi:  .fill 128
tilelo: .fill 256
tilehi: .fill 256
        .include "font.s"
