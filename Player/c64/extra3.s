; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player's fourth part, at $6800-$6CDF: Command Keys (System Settings > Command
; Keys: each key's Common Event is a hidden chunk of the disk, handed over by the 1581 when the key is pressed, run from $6D00) and
; the event commands of the later kind (EXT): Ask For Direction, Thing Info, Run Event Here, Do Verb, words with {formulas}. The
; people's looks lie at $6800 when the game is loaded; once main.s has copied them to the sprites the room is this part's (extra.s
; xinit loads it: DATA+158). Built by Player/build_c64.sh after extra.s.
; Text values: a variable or a value on the formulas' stack flagged as a text holds a name's number (DATA+42: 16 screen codes each;
; 255: the words typed, TXTBUF). vtext: a bit a variable.

        .include "mainsyms.s"
        .include "extrasyms.s"

SCRIPT  = $6d00                 ; a key's event (512 bytes at most)
BUF     = $6f00                 ; words being put together
D2WORLD = $d017                 ; extra2.s: the world commands (op kk)
D2EVAL  = $d011                 ; extra2.s: a formula at pc -> xr (xrt: a text)

* = $6800
        jmp x3op                ; an op extra.s doesn't know (A): carry set - not on the Commodore 64, the event ends
        jmp x3key               ; a key pressed (A): carry set - it was a Command Key; else A kept
        jmp tybit               ; variable A: its byte in vtext (Y), its bit (A)
        jmp nameptr             ; name A: its 16 letters at src
        jmp runat               ; the pages of square nx, ny for trigger A (main.s Get: 8)

x3op:   cmp #38
        bne .n
        jmp sayf
.n:     cmp #17                 ; PLACE, KILL, TIME
        beq world
        cmp #18
        beq world
        cmp #20
        beq world
        cmp #25                 ; PAY, SELL, PAYV (main.s)
        bne .p1
        jsr wpay
        clc
        rts
.p1:    cmp #26
        bne .p2
        jsr wsell
        clc
        rts
.p2:    cmp #32
        bne .p3
        jsr wpayv
        clc
        rts
.p3:
        cmp #31                 ; HAGGLE (haggle.s, from the disk)
        bne .nh
        lda #$f9
        jmp x3key
.nh:
        cmp #48
        bne .no
        jsr fetch
        ldx #NEXT-1
.l:     cmp exts,x
        beq .go
        dex
        bpl .l
        cmp #67                 ; IFTHERE (extra2.s): a page of a thing not there now: the next one
        beq there
        cmp #66                 ; WORLD
        beq world
        cmp #34                 ; LEARN a spell
        beq there
.no:    jmp X4                  ; extra4.s
.go:    lda exthi,x
        pha
        lda extlo,x
        pha
        rts
there:  sta kk
        ldx #<D2WORLD
        ldy #>D2WORLD
        jsr dbank
        clc
        rts
world:  jsr there
        jsr drawview
        jsr drawpeople
        clc
        rts
NEXT = 4
exts:   .byte 57, 32, 61, 58
extlo:  .byte <(askdir-1), <(thinginfo-1), <(runhere-1), <(verb-1)
exthi:  .byte >(askdir-1), >(thinginfo-1), >(runhere-1), >(verb-1)

; ---- Command Keys: DATA+162 their table (the key, its name's number - 255 none -, track, sector, key: 6 bytes each), +164 how many ----
ovpage: jsr findkey             ; the part A of the magic, to $6F00
        lda #>BUF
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
keyrun:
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

; ---- SAYF: words (1, letters, 0), a formula's value (2, the formula), 0 the end ----
sayf:   lda #0
        sta blen
.p:     jsr fetch
        cmp #0
        bne .part
        jmp .done
.part:
        cmp #1
        beq .words
        cmp #2
        beq .form
        jsr fetch               ; (3: who rose a level, the guard - not on the Commodore 64: left out)
        jmp .p
.words: jsr fetch
        cmp #0
        beq .p
        jsr put
        jmp .words
.form:  ldx #<D2EVAL
        ldy #>D2EVAL
        jsr dbank
        bcc .good
        rts
.good:
        lda xrt
        beq .num
        lda xr
        jsr nameptr
        ldy #15                 ; its last letter
.t:     lda (src),y
        cmp #32
        bne .len
        dey
        bpl .t
        jmp .p
.len:   sty kk
        ldy #0
.c:     lda (src),y
        jsr ascii
        jsr put
        cpy kk
        beq .pp
        iny
        bne .c
.pp:    jmp .p
.num:   lda xr
        sta num
        lda xr+1
        sta num+1
        bpl .pos
        lda #0
        sec
        sbc num
        sta num
        lda #0
        sbc num+1
        sta num+1
        lda #'-'
        jsr put
.pos:   lda #0
        sta llen
        jsr putnum
        ldy #0
.d:     cpy llen
        beq .pp
        lda lbuf,y
        jsr put
        iny
        bne .d
.done:  lda blen
        beq .x
        sta slen
        lda #0
        sta slen+1
        sta tptr
        lda #>BUF
        sta tptr+1
        jsr saytext
.x:     clc
        rts
put:    ldx blen
        cpx #255
        beq .f
        sta BUF,x
        inc blen
.f:     rts
; a screen code as saytext's ASCII
ascii:  cmp #0
        beq .at
        cmp #27
        bcs .k
        ora #$60
.k:     rts
.at:    lda #'@'
        rts

; ---- the values of the commands below: n x u16 (a variable, $FFFF none) into pvl, pvh ----
params: sta kk
        ldx #0
.l:     jsr fetch
        sta pvl,x
        jsr fetch
        sta pvh,x
        inx
        cpx kk
        bne .l
        rts
; the variable pvl/pvh,X = xv, its kind xty (1 a text)
setpv:  lda pvh,x
        bmi .x
        lda pvl,x
        pha
        asl
        tay
        lda xv
        sta vars,y
        lda xv+1
        sta vars+1,y
        pla
        jsr tybit
        sta tmp
        ora vtext,y             ; its bit on
        ldx xty
        bne .s
        eor tmp                 ; (a number: off)
.s:     sta vtext,y
        lda #0
        sta xty
.x:     rts
tybit:  pha
        lsr
        lsr
        lsr
        tay
        pla
        and #7
        tax
        lda bitsof,x
        rts
nameptr:
        cmp #255
        beq .typed
        sta src
        lda #0
        sta src+1
        ldx #4
.m:     asl src
        rol src+1
        dex
        bne .m
        lda src
        clc
        adc DATA+42
        sta src
        lda src+1
        adc DATA+43
        sta src+1
        rts
.typed: lda #<TXTBUF
        sta src
        lda #>TXTBUF
        sta src+1
        rts

; ASKDIR x, y, direction (a word), thing (u16 variables), u8 it needs a thing: a walking key; anything else: cancelled
askdir: lda #4
        jsr params
        jsr fetch
        sta need
        lda #0
        sta lastok
        jsr askway
        bcs .out                ; cancelled: it didn't succeed
        lda px
        clc
        adc dx
        sta nx
        sta xv
        lda #0
        sta xv+1
        sta xty
        ldx #0
        jsr setpv
        lda py
        clc
        adc dy
        sta ny
        sta xv
        ldx #1
        jsr setpv
        ldx #0                  ; the way's word: DATA+171 "North", then East, South, West
        lda dy
        bmi .w
        ldx #2
        cmp #1
        beq .w
        ldx #1
        lda dx
        bpl .w
        ldx #3
.w:     txa
        clc
        adc DATA+171
        sta xv
        lda #1
        sta xty
        ldx #2
        jsr setpv
        jsr thingat
        ldx #3
        jsr setpv
        lda xv+1
        bpl .yes
        lda need
        bne .out
.yes:   inc lastok
.out:   clc
        rts
; xv = what stands at nx, ny: someone ($4000 + who), a thing (y * 128 + x), nothing (-1)
thingat:
        lda nx
        ldy ny
        jsr someone
        bcc .no1
        stx xv
        lda #$40
        sta xv+1
        rts
.no1:   lda nx
        cmp mapw
        bcs .none
        lda ny
        cmp maph
        bcs .none
        jsr namehere
        cmp #255
        beq .none
        lda ny
        lsr
        sta xv+1
        lda #0
        ror
        ora nx
        sta xv
        rts
.none:  lda #255
        sta xv
        sta xv+1
        rts
; the name of the thing drawn on square nx, ny (DATA+165: a name a tile, 255 nothing)
namehere:
        lda DATA+165
        sta src
        lda DATA+166
        sta src+1
        ldy nx
        ldx ny
        jsr tileat
        tay
        lda (src),y
        rts

; THINGINFO handle, x, y, floor, name (u16 variables)
thinginfo:
        lda #5
        jsr params
        lda #0
        sta lastok
        lda pvl
        asl
        tax
        lda vars,x
        sta tmp
        lda vars+1,x
        bmi .out                ; -1: nothing
        cmp #$40
        bcc .thing
        ldx tmp                 ; someone
        lda pex,x
        sta nx
        lda pey,x
        sta ny
        lda pename,x
        jmp .got
.thing: asl tmp
        rol
        sta ny
        lda tmp
        lsr
        sta nx
        jsr namehere
.got:   sta kk
        lda #0
        sta xv+1
        sta xty
        lda nx
        sta xv
        ldx #1
        jsr setpv
        lda ny
        sta xv
        ldx #2
        jsr setpv
        lda #1
        sta xv
        ldx #3
        jsr setpv
        lda kk
        cmp #255
        beq .out
        sta xv
        lda #1
        sta xty
        ldx #4
        jsr setpv
        inc lastok
.out:   clc
        rts

; RUNHERE x, y (u16 variables; $FFFF the party's square): the square's By Run Event Here pages
runhere:
        lda #2
        jsr params
        lda px
        sta nx
        lda py
        sta ny
        lda pvh
        bmi .here
        lda pvl
        asl
        tax
        lda vars,x
        sta nx
        lda pvl+1
        asl
        tax
        lda vars,x
        sta ny
.here:  lda #4
; the pages for trigger A of square nx, ny: lastok 1 if one ran
runat:  sta kk
        lda px
        sta hx
        lda py
        sta hy
        lda nx                  ; (the events look at the party's square: it stands there meanwhile)
        sta px
        lda ny
        sta py
        lda pc
        pha
        lda pc+1
        pha
        lda cbase
        pha
        lda cbase+1
        pha
        lda wanttrig
        pha
        lda curmap
        pha
        lda nx
        pha
        lda ny
        pha
        lda kk
        jsr squareevent
        lda #0
        rol
        sta lastok
        pla
        sta ny
        pla
        sta nx
        pla
        cmp curmap              ; moved by it (Change Map): there it stays
        bne .moved
        lda px
        cmp nx
        bne .moved
        lda py
        cmp ny
        bne .moved
        lda hx
        sta px
        lda hy
        sta py
.moved: pla
        sta wanttrig
        pla
        sta cbase+1
        pla
        sta cbase
        pla
        sta pc+1
        pla
        sta pc
        clc
        rts

; VERB u8 key: one of the player's own - it takes over (the event ends there)
verb:   jsr fetch
        cmp #'r'
        beq .rest
        cmp #'a'
        beq .att
        cmp #'t'
        beq .talk
        cmp #'g'
        beq .get
        cmp #'c'
        beq .cast
        lda #0
        sta lastok
        clc
        rts
.rest:  lda #$f7
        jmp x3key
.att:   jmp attackkey
.talk:  jmp talkkey
.get:   jmp getkey
.cast:  lda #$f1
        jmp x3key

kk:     .byte 0
blen:   .byte 0
need:   .byte 0
hx:     .byte 0
hy:     .byte 0
pvl:    .fill 8
pvh:    .fill 8
