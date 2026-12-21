; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player's fifth part, at $B900-$BF7F (over the map area, whose top is $B900): doors
; (U or O and a way: open, close, locked, its key), and the commands Move Object (Push), Picklock Door (Jimmy), Scene Type Text
; (Yell), Show Map View (View), Fire Missile (Fire). Squares changed in play (a door opened, a thing pushed) are kept in CHG - 32 of
; (map, x, y, tile) - put back when the map is loaded again, and saved. Loaded by extra.s xinit (DATA+177).
; A tile's flags (Commodore64Pack.cs): 1 blocked, 2 a door, 4 it is open, 8 locked, 16 by magic, 32 a thing that can be moved, 64 stops
; a missile. Its other tile (DATA+172): a locked door - the same closed; closed - open; open - closed; a movable thing - its ground.

        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"

CHG     = $bf80
D2MAP   = $d014
STATICS = pestr                 ; (128 bytes the map's loading makes again: their place in a saved game holds CHG)

* = $b900
        jmp x4op                ; an EXT command extra3.s doesn't know (A): carry set - not on the Commodore 64
        jmp usekey              ; U, O (main.s)
        jmp applychg            ; the map just loaded: its changed squares
        jmp chgswap             ; CHG and STATICS change places (extra.s xwrite, xload)
        jmp setsq               ; square nx, ny shows tile A from now on (extra2.s)
        jmp putsq               ; ... on the map in memory only

x4op:   ldx #N4-1
.l:     cmp subs,x
        beq .go
        dex
        bpl .l
        sec
        rts
.go:    lda #0
        sta lastok
        lda subhi,x
        pha
        lda sublo,x
        pha
        rts
N4 = 8
subs:   .byte 21, 64, 4, 65, 40, 45, 55, 60
sublo:  .byte <(move-1), <(movef-1), <(pick-1), <(pickv-1), <(log-1), <(scene-1), <(view-1), <(fire-1)
subhi:  .byte >(move-1), >(movef-1), >(pick-1), >(pickv-1), >(log-1), >(scene-1), >(view-1), >(fire-1)

chgswap:
        ldx #127
.l:     lda CHG,x
        ldy STATICS,x
        sta STATICS,x
        tya
        sta CHG,x
        dex
        bpl .l
        ldx #31                 ; the words typed, the lasting spells, those learned ($6CE0-$6CFF) and the talks' places (petalklo) too
.m:     cpx #16                 ; (the Avatar's name in petalkhi's)
        bcs .m2
        lda DATA+18,x
        ldy petalkhi,x
        sta petalkhi,x
        tya
        sta DATA+18,x
.m2:    lda TXTBUF,x
        ldy petalklo,x
        sta petalklo,x
        tya
        sta TXTBUF,x
        dex
        bpl .m
        rts

; the squares changed on this map (curmap) - after its loading
applychg:
        ldx #0
.l:     lda CHG,x
        cmp curmap
        bne .n
        ldy CHG+2,x             ; its row
        lda rowlo,y
        sta mp
        lda rowhi,y
        sta mp+1
        ldy CHG+1,x
        lda CHG+3,x
        sta (mp),y
.n:     inx
        inx
        inx
        inx
        bpl .l
        rts
; square nx, ny shows tile A from now on
setsq:  jsr putsq
        jmp keepsq
putsq:  sta stile
        ldy ny
        lda rowlo,y
        sta mp
        lda rowhi,y
        sta mp+1
        ldy nx
        lda stile
        sta (mp),y
        rts
keepsq: ldx #0                  ; its entry, or a free one (all 32 used: the first gives way)
        stx sfree
        ldy #1                  ; (no free one yet)
.l:     lda CHG,x
        cmp #255
        bne .u
        dey
        bne .n
        stx sfree
        beq .n
.u:     cmp curmap
        bne .n
        lda CHG+1,x
        cmp nx
        bne .n
        lda CHG+2,x
        cmp ny
        beq .put
.n:     inx
        inx
        inx
        inx
        bpl .l
        ldx sfree
.put:   lda curmap
        sta CHG,x
        lda nx
        sta CHG+1,x
        lda ny
        sta CHG+2,x
        lda stile
        sta CHG+3,x
        rts

; square nx, ny: its tile (A, X), its flags (sflag); off the map: carry set
sqat:   lda nx
        cmp mapw
        bcs .x
        lda ny
        cmp maph
        bcs .x
        ldy nx
        ldx ny
        jsr tileat
        tax
        lda flags,x
        sta sflag
        txa
        clc
.x:     rts
; tile A's other tile
altof:  tay
        lda DATA+172
        sta src
        lda DATA+173
        sta src+1
        lda (src),y
        rts
redraw: jsr drawview
        jmp drawpeople
sayx:   ldx #0                  ; (words number A of msgs)
        tay
        beq .s
.l:     lda msgs,x
        inx
        cmp #0
        bne .l
        dey
        bne .l
.s:     txa
        clc
        adc #<msgs
        pha
        lda #>msgs
        adc #0
        tay
        pla
        jmp say

; ---- U, O: the thing's own By Use Item pages, a door, a container ----
usekey: lda #0
        jsr sayx
        jsr askway
        bcc .w
        lda #$f5                ; no way: a thing carried (useitem.s)
        jmp x3key
.w:     jsr ahead
        jsr sqat
        bcs .nf
        lda #12                 ; its By Use Item pages first, as Windows (extra3.s)
        jsr runat
        lda lastok
        bne .ne
        jsr sqat                ; (what the pages' looking changed)
        lda sflag
        and #2
        beq .box
        lda sflag
        and #4
        bne .shut
        lda sflag
        and #8
        beq .turn
.lkd:   lda sflag
        and #16
        bne .lock
        jsr sqat                ; locked: its key carried?
        jsr doorrec
        ldy #1
        lda (src),y
        cmp #255
        beq .lock
        jsr havecount
        beq .lock
        jsr flip
        lda #1                  ; "unlocked!"
        bne .say
.lock:  lda #2
        bne .say
.nf:    jmp .no
.ne:    jmp .end
.box:   lda sflag               ; 128: a container
        bpl .no
        and #8
        bne .lkd
        lda #9                  ; "you find:"
        jsr sayx
        lda MAPAREA+35
        sta gend
        lda MAPAREA+12
        jsr gets
        bne .end
        lda #10                 ; "nothing."
        bne .say
.shut:  lda nx                  ; someone in the doorway: it stays open
        ldy ny
        jsr someone
        lda #3
        bcs .say
        jsr flip
        lda #4                  ; "closed."
        bne .say
.turn:  jsr flip
        lda #5                  ; "opened."
        bne .say
.no:    lda #$fd                ; a vehicle? (ride.s - or nothing to use)
        jmp x3key
.say:   jsr sayx
.end:   jsr redraw
        jsr aturn
        jmp main
; the door at nx, ny to its other tile
flip:   jsr sqat
        jsr altof
        jmp setsq
ahead:  lda px
        clc
        adc dx
        sta nx
        lda py
        clc
        adc dy
        sta ny
        rts
; the locked door A's record at src (DATA+174: tile, its key's name - 255 none -, how hard its lock is)
doorrec:
        sta stile
        lda DATA+174
        sta src
        lda DATA+175
        sta src+1
.l:     ldy #0
        lda (src),y
        cmp stile
        beq .x
        lda src
        clc
        adc #3
        sta src
        bcc .l
        inc src+1
        bne .l
.x:     rts

; ---- PICK who (2 words), x, y / PICKV who, the thing's variable: lockpicks against the lock till it opens or none is left ----
pick:   lda #4
        jsr params
        lda pvl+2
        sta nx
        lda pvl+3
        sta ny
        jmp dopick
pickv:  lda #3
        jsr params
        ldx #2
        jsr handle
        bcc dopick
pkbad:  jmp done
pkok:   jmp ok
dopick: jsr sqat
        bcs pkbad
        lda sflag
        and #2+128
        beq pkbad               ; not a door, nor a container
        lda sflag
        and #8
        beq pkok                ; not locked: done
        lda sflag
        and #16
        bne .magic
        txa
        jsr doorrec
        ldy #6                  ; Dexterity (his fourth number) less how hard it is, x 5, + 50: 5 - 95 in 100
        lda DATA+45
        sta dst
        lda DATA+46
        sta dst+1
        lda (dst),y
        ldy #2
        sec
        sbc (src),y
        bcc .less
        cmp #9
        bcc .mul
        lda #9
        bne .mul
.less:  cmp #<(0-9)
        bcs .mul
        lda #<(0-9)
.mul:   sta chance
        asl
        asl
        clc
        adc chance
        clc
        adc #50
        sta chance
.try:   ldx ncarry              ; a lockpick (the names' kind 4)
.f:     dex
        bmi .none
        stx sfree
        lda carry,x
        jsr iteminfo
        ldx sfree
        lda ikind
        cmp #4
        bne .f
        lda #100
        jsr randomupto
        cmp chance
        bcc .open
        ldx sfree
        jsr dropat              ; it breaks
        lda #7
        jsr sayx
        jmp .try
.open:  jsr flip
        jsr redraw
        lda #1
        jsr sayx
        jmp ok
.none:  lda #8
.s:     jsr sayx
        clc
        rts
.magic: lda #2
        bne .s
ok:     inc lastok
done:   clc
        rts

; nx, ny = where the thing in variable pvl,X stands; carry set: nothing, or someone
handle: lda pvl,x
        asl
        tay
        lda vars+1,y
        cmp #$40
        bcs .x                  ; ($40xx someone, $FFFF nothing)
        sta ny
        lda vars,y
        asl
        rol ny
        lsr
        sta nx
        clc
.x:     rts

; ---- MOVEOBJ x, y, name, to x, to y / MOVEF the same, to x and to y variables, u8 only if free ----
move:   lda #5
        jsr params
        lda pvl+3
        sta mx
        lda pvl+4
        sta my
        jmp domove
movef:  lda #5
        jsr params
        jsr fetch
        lda pvl+3
        asl
        tax
        lda vars,x
        sta mx
        lda pvl+4
        asl
        tax
        lda vars,x
        sta my
        jmp domove
mvbad:  jmp done
domove: lda pvl
        sta nx
        lda pvl+1
        sta ny
        lda pvh+2
        bpl .at
        lda pvl+2
        cmp #$fe
        bne mvbad                ; ("This object": not on the Commodore 64)
        ldx #0
        jsr handle
        bcs mvbad
.at:    jsr sqat
        bcs mvbad
        lda sflag
        and #32
        beq mvbad
        stx mt                  ; it, its ground
        txa
        jsr altof
        sta mg
        lda nx                  ; there: free ground, with a tile of it on that ground
        pha
        lda ny
        pha
        lda mx
        sta nx
        lda my
        sta ny
        jsr sqat
        bcs .bad
        sta md
        lda sflag
        and #1+2+32
        bne .bad
        lda nx
        ldy ny
        jsr someone
        bcs .bad
        lda DATA+165
        sta dst
        lda DATA+166
        sta dst+1
        ldx #0
.f:     lda flags,x
        and #32
        beq .n
        txa
        jsr altof
        cmp md
        bne .n
        lda (dst),y             ; the same thing (its name)
        ldy mt
        cmp (dst),y
        beq .found
.n:     inx
        cpx DATA+2
        bne .f
.bad:   pla
        pla
        jmp done
.found: txa
        jsr setsq
        pla
        sta ny
        pla
        sta nx
        lda mg
        jsr setsq
        jsr redraw
        jmp ok

; ---- LOG u8: a scene's words about to be said (they go into the text area) ----
log:    jsr fetch
        jmp ok
; ---- SCENE 6 variable, letters, x, y, a formula: words typed (12 letters) into the variable ----
scene:  jsr fetch
        cmp #6
        beq .t
        sec
        rts
.t:     lda #1
        jsr params
        jsr fetch
        jsr fetch16
        jsr fetch16
        ldx #<D2EVAL
        ldy #>D2EVAL
        jsr dbank
        jsr typeword
        ldx #15
.c:     lda #32
        cpx wlen
        bcs .p
        lda wbuf,x
        and #$1f
.p:     sta TXTBUF,x
        dex
        bpl .c
        lda #255
        sta xv
        lda #0
        sta xv+1
        tax
        lda #1
        sta xty
        jsr setpv
        jmp ok

; ---- MAPVIEW u8 the party marked, u8 round the party, u16 how many squares: the map small, a colour a square, till a key ----
view:   jsr fetch
        sta mvmark
        jsr fetch
        sta chance
        jsr fetch16
        lda chance
        bne .size
        lda mapw                ; the whole map: the longer side
        cmp maph
        bcs .m
        lda maph
.m:     sta tmp
.size:  lda tmp                 ; squares a cell: / 22, up
        ldx #0
.d:     inx
        sec
        sbc #22
        beq .got
        bcs .d
.got:   stx mvs
        lda #0
        sta mvx0
        sta mvy0
        lda chance
        beq .show
        lda #0                  ; round the party: 11 cells before it
        ldy #11
.x:     clc
        adc mvs
        dey
        bne .x
        sta tmp
        lda px
        sec
        sbc tmp
        bcc .y
        sta mvx0
.y:     lda py
        sec
        sbc tmp
        bcc .show
        sta mvy0
.show:  lda #0
        sta $d015
        ldx #<D2MAP
        ldy #>D2MAP
        jsr dbank
.k:     jsr GETIN
        beq .k
        jsr redraw
        jmp ok

; ---- FIRE sprite, least, most, x, y (variables), who (2 words), range, u8 from this object, u8 the way chosen ----
fire:   lda #8
        jsr params
        jsr fetch
        jsr fetch
        cmp #0
        bne .chosen             ; (dx, dy: as Ask For Direction left them)
        ldx pvl+3
        lda px
        jsr signof
        sta dx
        ldx pvl+4
        lda py
        jsr signof
        sta dy
.chosen:
        lda px
        sta nx
        lda py
        sta ny
.fly:   lda dx
        ora dy
        beq .end
        lda nx
        clc
        adc dx
        sta nx
        lda ny
        clc
        adc dy
        sta ny
        jsr sqat
        bcs .end
        lda sflag
        and #64
        bne .end
        jsr flash
        lda nx
        ldy ny
        jsr someone
        bcc .n
        lda peflag,x
        and #4                  ; one of the party: it stops there
        bne .end
        stx foe
        lda pvl+2               ; least + 0 .. (most - least)
        sec
        sbc pvl+1
        clc
        adc #1
        jsr randomupto
        clc
        adc pvl+1
        sta tmp
        jsr hurtfoe
        jmp .end
.n:     dec pvl+7
        bne .fly
.end:   jsr redraw
        jmp ok
; the way (1, 0, -1) from A to the value of variable X
signof: sta tmp
        txa
        asl
        tax
        lda vars+1,x
        bmi .m
        lda vars,x
        cmp tmp
        beq .z
        bcs .p
.m:     lda #255
        rts
.p:     lda #1
        rts
.z:     lda #0
        rts
; the ball on square nx, ny, if it is in view: its 4 cells white for 4 frames
flash:  lda nx
        sec
        sbc camx
        clc
        adc #HALF
        cmp #VIEW
        bcs .x
        asl
        sta mx
        lda ny
        sec
        sbc camy
        clc
        adc #HALF
        cmp #VIEW
        bcs .x
        asl
        tax
        jsr .row
        inx
        jsr .row
        ldx #4
.w:     lda $d012
        cmp #250
        bne .w
.w2:    lda $d012
        cmp #250
        beq .w2
        dex
        bne .w
.x:     rts
.row:   lda rowsclo,x
        sta scr
        lda rowschi,x
        sta scr+1
        ldy mx
        lda #$11
        sta (scr),y
        iny
        sta (scr),y
        rts

; ---- a spell's next effect (magic2.s, magic3.s), or it is done: a turn passes ----
mnext:  ldx $6ff0               ; (its record's place in the page: magic1.s)
        lda $6f00+36,x
        beq mdone
        pha
        lda #0
        sta $6f00+36,x
        ldy #4
.c:     lda $6f00+31,x
        sta $6f00+27,x
        inx
        dey
        bne .c
        pla
        jmp x3key
mdone:  jsr redraw
        jsr aturn
        jmp main

msgs:   .scr "use-"
        .byte 0
        .scr "unlocked!"
        .byte 0
        .scr "locked!"
        .byte 0
        .scr "someone's there"
        .byte 0
        .scr "closed."
        .byte 0
        .scr "opened."
        .byte 0
        .scr "-"
        .byte 0
        .scr "it broke!"
        .byte 0
        .scr "no lockpicks!"
        .byte 0
        .scr "you find:"
        .byte 0
        .scr "nothing."
        .byte 0
stile:  .byte 0
sfree:  .byte 0
sflag:  .byte 0
chance: .byte 0
mx:     .byte 0
my:     .byte 0
mt:     .byte 0
mg:     .byte 0
md:     .byte 0
