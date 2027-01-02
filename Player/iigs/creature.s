; Sandcastle RPG Maker - Apple IIgs player: Character Kit trail creatures (b1171 - Windows U6GameWindow.Kit.cs): a leader (a placed
; character) whose body follows the path it took, like the Snake game - its pieces' pictures by their neighbours (straights, corners,
; the tail by the side it joins), the head facing away from its neck. GAME.DAT's creatures section (after the floating-text font):
; u16 how many; each u16 map, u16 place (in that map's characters), u16 segments, 18 sprites (heads N E S W, bites N E S W, tails
; N E S W, straights up-down / left-right, corners NE NW SE SW; $FFFF none). The bodies: KcTab (far), 72 bytes each - laid the
; first time the leader is seen, straight behind it.

CR_SIZE  = 102                   ; (b1182: + u16 parts, 4 x place, offset x ($7FFF stays put), offset y)
CT_SIZE  = 72
CT_ON    = 0                    ; laid out
CT_HX    = 2                    ; the head's square as last seen
CT_HY    = 4
CT_N     = 6                    ; segments now
CT_CELLS = 8                    ; each x, y

; Ptr + Y = the section: KcPtr its count; Y past it (gcmore.s FfParse, then ParseSpots).
KcParse:
        tya
        clc
        adc Ptr
        sta Src
        lda Ptr+2
        adc #0
        sta Src+2
        lda Src
        clc
        adc #2
        sta >KcPtr
        lda Src+2
        adc #0
        sta >KcPtr+2
        lda [Src]               ; its length
        sta T4
        lda >KcPtr
        sta Src
        lda >KcPtr+2
        sta Src+2
        lda [Src]
        cmp #9
        bcc .n
        lda #0
.n:     sta >KcN
        lda #0                  ; every body laid out afresh
        ldx #0
.z:     sta >KcTab,x
        inx
        inx
        cpx #8*CT_SIZE
        bcc .z
        tya
        clc
        adc #2
        clc
        adc T4
        tay
        rts

; Creature KcI: its entry copied to KcEnt (far), KcT = its KcTab offset; carry set if it is on this map: KcL = its leader's record,
; KcLX, KcLY its square, KcLF its flags, KcLFace its facing. (SvPtr borrowed - save.s only - and put back.)
KcOf:
        lda SvPtr
        sta KcSv
        lda SvPtr+2
        sta KcSv+2
        lda >KcPtr
        clc
        adc #2
        sta SvPtr
        lda >KcPtr+2
        adc #0
        sta SvPtr+2
        ldx KcI
.e:     cpx #0
        beq .got
        lda SvPtr
        clc
        adc #CR_SIZE
        sta SvPtr
        bcc .e1
        inc SvPtr+2
.e1:    dex
        bra .e
.got:   ldy #0                  ; the entry
.cp:    lda [SvPtr],y
        tyx
        sta >KcEnt,x
        iny
        iny
        cpy #CR_SIZE
        bcc .cp
        lda KcI                 ; x 72
        asl a
        asl a
        asl a
        sta KcT
        asl a
        asl a
        asl a
        clc
        adc KcT
        sta KcT
        lda >KcEnt              ; its map
        cmp CurMap
        bne .no
        lda >KcEnt+2            ; its place
        cmp ChrCount
        bcs .no
        asl a                   ; x 64
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc ChrPtr
        sta KcL
        sta SvPtr
        lda ChrPtr+2
        adc #0
        sta KcL+2
        sta SvPtr+2
        lda [SvPtr]
        sta KcLX
        ldy #2
        lda [SvPtr],y
        sta KcLY
        ldy #6
        lda [SvPtr],y
        sta KcLF
        ldy #8
        lda [SvPtr],y
        sta KcLFace
        jsr .back
        sec
        rts
.no:    jsr .back
        clc
        rts
.back:  lda KcSv
        sta SvPtr
        lda KcSv+2
        sta SvPtr+2
        rts

; X, Y = a square: carry set if a creature's body lies there (its leader alive) - KcL = the leader's record.
KcBodyAt:
        stx KcQX
        sty KcQY
        lda >KcN
        bne .go
        clc
        rts
.go:    lda KcI
        pha
        stz KcI
.l:     lda KcI
        cmp >KcN
        bcs .none
        jsr KcOf
        bcc .nx
        lda KcLF                ; dead or gone: no body
        and #4+8
        bne .nx
        ldx KcT
        lda >KcTab+CT_ON,x
        beq .nx
        lda >KcTab+CT_N,x
        tay
        txa
        clc
        adc #CT_CELLS
        tax
.c:     cpy #0
        beq .nx
        lda >KcTab,x
        cmp KcQX
        bne .cn
        lda >KcTab+2,x
        cmp KcQY
        bne .cn
        lda KcL                 ; (found: kept apart - the caller's creature put back)
        sta KcHit
        lda KcL+2
        sta KcHit+2
        pla
        sta KcI
        jsr .back
        sec
        rts
.cn:    inx
        inx
        inx
        inx
        dey
        bra .c
.nx:    inc KcI
        bra .l
.none:  pla
        sta KcI
        jsr .back
        clc
        rts
.back:  lda KcI                 ; the creature being worked on: its entry, offset and leader again
        cmp >KcN
        bcs .bk
        jsr KcOf
.bk:    rts

; The leader's glued parts: each one beside it at its place, turned the way it faces (0 S: as is, 1 N: -x -y, 2 E: -y x, 3 W: y -x);
; $7FFF: it stays where it was put. (SvPtr borrowed and put back.)
KcParts:
        lda >KcEnt+42
        beq .out0
        cmp #5
        bcc .go0
.out0:  rts
.go0:
        sta KcM
        lda SvPtr
        sta KcSv
        lda SvPtr+2
        sta KcSv+2
        ldx #44
        stx KcMO
.l:     lda KcM
        bne .go
        brl .done
.go:    ldx KcMO
        lda >KcEnt+2,x          ; its offset x ($7FFF: stays put)
        cmp #$7FFF
        bne .mv
        brl .n
.mv:
        sta KcGX
        lda >KcEnt+4,x
        sta KcGY
        lda KcLFace             ; turned with the leader
        and #3
        beq .rot
        cmp #1
        bne .e
        lda #0                  ; north: -x, -y
        sec
        sbc KcGX
        sta KcGX
        lda #0
        sec
        sbc KcGY
        sta KcGY
        bra .rot
.e:     cmp #2
        bne .w
        lda KcGX                ; east: (-y, x)
        pha
        lda #0
        sec
        sbc KcGY
        sta KcGX
        pla
        sta KcGY
        bra .rot
.w:     lda KcGX                ; west: (y, -x)
        pha
        lda KcGY
        sta KcGX
        pla
        eor #$FFFF
        inc a
        sta KcGY
.rot:   ldx KcMO
        lda >KcEnt,x            ; its record: ChrPtr + place x 64
        cmp ChrCount
        bcc .rec
        brl .n
.rec:
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc ChrPtr
        sta SvPtr
        lda ChrPtr+2
        adc #0
        sta SvPtr+2
        lda KcLX
        clc
        adc KcGX
        sta [SvPtr]
        ldy #2
        lda KcLY
        clc
        adc KcGY
        sta [SvPtr],y
        ldy #8
        lda KcLFace
        sta [SvPtr],y
.n:     lda KcMO
        clc
        adc #6
        sta KcMO
        dec KcM
        brl .l
.done:  lda KcSv
        sta SvPtr
        lda KcSv+2
        sta SvPtr+2
.out:   rts

; Each drawing: the body's squares taken (OccPtr 2, a character - nobody walks through it; its leader neither: it curls round)
KcMark:
        lda KcLF
        and #4+8
        bne .out
        ldx KcT
        lda >KcTab+CT_N,x
        beq .out
        dec a                   ; (not the tail: it moves on next step - Windows lets the head into it, so it never boxes itself in)
        sta KcM
        txa
        clc
        adc #CT_CELLS
        sta KcMO
.l:     lda KcM
        beq .out
        ldx KcMO
        lda >KcTab+2,x
        tay
        lda >KcTab,x
        tax
        jsr OccAt
        cmp #0
        bne .n
        sep #$20
        .a8
        lda #2
        sta [Ptr]
        rep #$20
        .a16
.n:     lda KcMO
        clc
        adc #4
        sta KcMO
        dec KcM
        bra .l
.out:   rts

; Before the characters are drawn: each creature's body follows its leader (a new square: the old head joins the body, the tail
; end goes past its length); the first time, laid straight behind it.
KcUpdate:
        stz KcI
.l:     lda KcI
        cmp >KcN
        bcc .go
        rts
.go:    jsr KcOf
        bcc .nx
        lda >KcEnt+4            ; its length
        sta KcLen
        lda KcLX                ; the leader's square
        sta KcX
        lda KcLY
        sta KcY
        ldx KcT
        lda >KcTab+CT_ON,x
        bne .on
        jsr KcLay
        bra .nx
.on:    lda KcX
        cmp >KcTab+CT_HX,x
        bne .mv
        lda KcY
        cmp >KcTab+CT_HY,x
        beq .nx
.mv:    jsr KcUnmarkAll         ; (its old squares free again - then the new ones taken, below: no square left blocked behind it)
        jsr KcFill              ; (more than a square since last time: the squares between too)
        jsr KcStep
.nx:    jsr KcOf                ; its body's squares taken
        bcc .nx2
        jsr KcMark
        jsr KcParts             ; its glued parts beside it (b1182)
.nx2:   inc KcI
        bra .l

; laid straight behind it (its facing at +8: 0 south, 1 north, 2 east, 3 west - behind: the other way)
KcLay:
        ldx KcT
        lda #1
        sta >KcTab+CT_ON,x
        lda KcX
        sta >KcTab+CT_HX,x
        lda KcY
        sta >KcTab+CT_HY,x
        lda KcLen
        sta >KcTab+CT_N,x
        lda >KcEnt+68           ; laid as the Map Editor shows it (the editor worked it out: free squares, round trees - b1184)
        beq .str
        lda >KcEnt+70           ; - only while the head is still where it was put: its first square beside it (b1186)
        and #$00FF
        sec
        sbc KcX
        bpl .ax
        eor #$FFFF
        inc a
.ax:    sta KcD
        lda >KcEnt+70
        xba
        and #$00FF
        sec
        sbc KcY
        bpl .ay
        eor #$FFFF
        inc a
.ay:    clc
        adc KcD
        cmp #1
        beq .pk
        brl .str
.pk:    lda >KcEnt+68
        cmp KcLen
        bcc .nn0
        lda KcLen
.nn0:   sta >KcTab+CT_N,x
        sta KcM
        txa
        clc
        adc #CT_CELLS
        tax
        ldy #0
.pc:    cpy KcM
        bcs .pd
        phx
        tya
        asl a
        tax
        lda >KcEnt+70,x         ; x, y bytes
        plx
        pha
        and #$00FF
        sta >KcTab,x
        pla
        xba
        and #$00FF
        sta >KcTab+2,x
        inx
        inx
        inx
        inx
        iny
        bra .pc
.pd:    rts
.str:   stz KcDX
        stz KcDY
        lda KcLFace
        and #3
        beq .s
        cmp #1
        beq .nn
        cmp #2
        beq .e
        lda #1                  ; facing west: behind is east
        sta KcDX
        bra .go
.e:     lda #$FFFF
        sta KcDX
        bra .go
.nn:    lda #1                  ; facing north: behind is south
        sta KcDY
        bra .go
.s:     lda #$FFFF              ; facing south: behind is north
        sta KcDY
.go:    lda KcX
        sta KcPX
        lda KcY
        sta KcPY
        ldy #0                  ; cell k at KcTab + CT_CELLS + 4k
        txa
        clc
        adc #CT_CELLS
        tax
.c:     cpy KcLen
        bcs .d
        lda KcPX
        clc
        adc KcDX
        sta KcPX
        sta >KcTab,x
        lda KcPY
        clc
        adc KcDY
        sta KcPY
        sta >KcTab+2,x
        inx
        inx
        inx
        inx
        iny
        bra .c
.d:     rts

; the leader more than a square from its old head (moved twice between two drawings): a step to each square between first,
; across then down, so the neck never leaves a gap (Windows UpdateCreatureBodies)
KcFill:
        lda KcX
        sta KcGX
        lda KcY
        sta KcGY
        ldx KcT
        lda >KcTab+CT_HX,x
        sta KcX
        lda >KcTab+CT_HY,x
        sta KcY
        lda #8
        sta KcGuard
.l:     lda KcGX                ; |dx| + |dy|
        sec
        sbc KcX
        bpl .a1
        eor #$FFFF
        inc a
.a1:    sta KcD
        lda KcGY
        sec
        sbc KcY
        bpl .a2
        eor #$FFFF
        inc a
.a2:    clc
        adc KcD
        cmp #2
        bcc .done
        dec KcGuard
        beq .done
        lda KcX                 ; one square nearer: across first
        cmp KcGX
        beq .dy
        bcc .xr
        dec KcX
        bra .st
.xr:    inc KcX
        bra .st
.dy:    lda KcY
        cmp KcGY
        bcc .yd
        dec KcY
        bra .st
.yd:    inc KcY
.st:    jsr KcStep
        bra .l
.done:  lda KcGX
        sta KcX
        lda KcGY
        sta KcY
        rts

; every cell: its square free again (where it is marked a character and no real one stands there)
KcUnmarkAll:
        ldx KcT
        lda >KcTab+CT_N,x
        sta KcM
        txa
        clc
        adc #CT_CELLS
        sta KcMO
.l:     lda KcM
        beq .o
        ldx KcMO
        lda >KcTab+2,x
        tay
        lda >KcTab,x
        tax
        phx
        phy
        jsr KcRealAt            ; (someone really there: it stays taken)
        ply
        plx
        bcs .n
        jsr OccAt
        cmp #2
        bne .n
        sep #$20
        .a8
        lda #0
        sta [Ptr]
        rep #$20
        .a16
.n:     lda KcMO
        clc
        adc #4
        sta KcMO
        dec KcM
        bra .l
.o:     rts
; X, Y: a real character (not a body) stands there - carry set
KcRealAt:
        stx KcQX
        sty KcQY
        lda ChrPtr
        sta SvPtr
        lda ChrPtr+2
        sta SvPtr+2
        lda ChrCount
        sta KcGuard
.l:     lda KcGuard
        beq .no
        ldy #C_FLAGS
        lda [SvPtr],y
        and #4+8
        bne .n
        lda [SvPtr]
        cmp KcQX
        bne .n
        ldy #2
        lda [SvPtr],y
        cmp KcQY
        bne .n
        sec
        rts
.n:     lda SvPtr
        clc
        adc #64
        sta SvPtr
        lda SvPtr+2
        adc #0
        sta SvPtr+2
        dec KcGuard
        bra .l
.no:    clc
        rts
; the last cell: its square free again (if it is marked a character there - not a real one standing on it)
KcUnmarkTail:
        ldx KcT
        lda >KcTab+CT_N,x
        beq .out
        dec a
        asl a
        asl a
        clc
        adc #CT_CELLS
        clc
        adc KcT
        tax
        lda >KcTab+2,x
        tay
        lda >KcTab,x
        tax
        phx
        phy
        jsr FindChrAt           ; (someone really there: it stays taken)
        ply
        plx
        bcs .out
        jsr OccAt
        cmp #2
        bne .out
        sep #$20
        .a8
        lda #0
        sta [Ptr]
        rep #$20
        .a16
.out:   rts

; a step: the cells one place down (the last one goes), the old head first, the head its new square (squares skipped between are
; not filled here - the IIgs moves a square at a time)
KcStep:
        ldx KcT
        lda >KcTab+CT_N,x       ; (laid shorter - not enough room: one more each step till its length, as Windows)
        cmp KcLen
        bcs .full
        inc a
        sta >KcTab+CT_N,x
.full:  lda >KcTab+CT_N,x       ; the last cell's offset: CT_CELLS + 4 (n - 1)
        beq .h
        sta KcM
        dec a
        asl a
        asl a
        clc
        adc #CT_CELLS
        clc
        adc KcT
        tax
        ldy KcM
.sh:    dey
        beq .first
        lda >KcTab-4,x
        sta >KcTab,x
        lda >KcTab-2,x
        sta >KcTab+2,x
        dex
        dex
        dex
        dex
        bra .sh
.first: ldx KcT
        lda >KcTab+CT_HX,x
        sta >KcTab+CT_CELLS,x
        lda >KcTab+CT_HY,x
        sta >KcTab+CT_CELLS+2,x
.h:     ldx KcT
        lda KcX
        sta >KcTab+CT_HX,x
        lda KcY
        sta >KcTab+CT_HY,x
        rts

; DrawCharacters, a character's look in A: a creature's leader - its head picture facing away from its neck instead (A kept else)
KcHeadLook:
        sta KcSave
        lda >KcN
        bne .any
        rts                     ; (none: A as it was)
.any:   stz KcI
.l:     lda KcI
        cmp >KcN
        bcc .one
.kpt:   brl .keep
.nxt:   brl .nx
.one:   jsr KcOf
        bcc .nxt
        lda KcL
        cmp ItemPtr
        bne .nxt
        lda KcL+2
        cmp ItemPtr+2
        bne .nxt
        ldx KcT
        lda >KcTab+CT_ON,x
        beq .kpt
        lda >KcTab+CT_N,x
        beq .keep
        lda >KcTab+CT_HX,x      ; away from the neck (cell 0)
        sta KcPX
        lda >KcTab+CT_HY,x
        sta KcPY
        lda >KcTab+CT_CELLS,x
        sta KcX
        lda >KcTab+CT_CELLS+2,x
        sta KcY
        ldy #6                  ; 0 N 1 E 2 S 3 W: sprite 6 + 2 dir
        lda KcPX
        cmp KcX
        beq .v
        bmi .w
        ldy #8                  ; east
        bra .pic
.w:     ldy #12                 ; west
        bra .pic
.v:     lda KcPY
        cmp KcY
        bmi .nrt
        ldy #10                 ; south
        bra .pic
.nrt:   ldy #6                  ; north
.pic:   lda KcL                 ; striking: its bite picture (the heads' + 8) till the time is up (b1187)
        cmp KcBiteL
        bne .pk
        lda KcL+2
        cmp KcBiteL+2
        bne .pk
        phy
        pha
        pha
        tool $2503              ; GetTick
        pla
        plx
        sec
        sbc KcBiteT
        ply
        bpl .pk
        tya
        clc
        adc #8
        tay
.pk:    tyx
        lda >KcEnt,x
        cmp #$FFFF
        beq .keep
        rts
.nx:    inc KcI
        brl .l
.keep:  lda KcSave
        rts

; After the characters: every creature's body on this map, its pieces by their neighbours.
KcDraw:
        stz KcI
.l:     lda KcI
        cmp >KcN
        bcc .go
        rts
.go:    jsr KcOf
        bcc .nx
        lda KcLF                ; (a dead leader: no body)
        and #4
        bne .nx
        ldx KcT
        lda >KcTab+CT_ON,x
        beq .nx
        lda >KcTab+CT_N,x
        sta KcLen
        stz KcK
.k:     lda KcK
        cmp KcLen
        bcs .nx
        jsr KcPiece
        inc KcK
        bra .k
.nx:    inc KcI
        bra .l
; piece KcK: its square, the one before (the head for the first), the one after (none: the tail)
KcPiece:
        lda KcK                 ; its offset
        asl a
        asl a
        clc
        adc #CT_CELLS
        clc
        adc KcT
        tax
        lda >KcTab,x
        sta KcX
        lda >KcTab+2,x
        sta KcY
        lda KcK
        bne .pp
        ldx KcT
        lda >KcTab+CT_HX,x
        sta KcPX
        lda >KcTab+CT_HY,x
        sta KcPY
        bra .pd
.pp:    lda >KcTab-4,x
        sta KcPX
        lda >KcTab-2,x
        sta KcPY
.pd:    lda KcPX                ; the side toward the one before: N 1 S 2 E 4 W 8
        ldy KcPY
        jsr KcSide
        sta KcSp
        lda KcK
        inc a
        cmp KcLen
        bcc .mid
        lda KcSp                ; the tail: by the side it joins - N 1 -> 8, E 4 -> 9, S 2 -> 10, W 8 -> 11
        ldy #0
        cmp #1
        beq .tl
        ldy #2
        cmp #4
        beq .tl
        ldy #4
        cmp #2
        beq .tl
        ldy #6
.tl:    tya
        clc
        adc #22                 ; (sprites from byte 6: tail N = 6 + 2 x 8)
        tay
        bra .put
.mid:   lda KcK                 ; the one after
        inc a
        asl a
        asl a
        clc
        adc #CT_CELLS
        clc
        adc KcT
        tax
        lda >KcTab,x
        pha
        lda >KcTab+2,x
        tay
        pla
        jsr KcSide
        ora KcSp                ; the pair: NS 3, EW 12, NE 5, NW 9, SE 6, SW 10
        ldy #30                 ; straight up-down (sprite 12)
        cmp #3
        beq .put
        ldy #32                 ; left-right
        cmp #12
        beq .put
        ldy #34                 ; NE
        cmp #5
        beq .put
        ldy #36                 ; NW
        cmp #9
        beq .put
        ldy #38                 ; SE
        cmp #6
        beq .put
        ldy #40                 ; SW
.put:   tyx
        lda >KcEnt,x
        cmp #$FFFF
        beq .out
        sta KcSp
        ldx KcX
        ldy KcY
        jsr CellOnScreen
        bcc .out
        lda KcSp
        sta SprId
        jsr DrawSprite
.out:   rts
; A, Y = a square next to KcX, KcY: which side it is - N 1, S 2, E 4, W 8
KcSide:
        cmp KcX
        beq .v
        bmi .w
        lda #4
        rts
.w:     lda #8
        rts
.v:     tya
        cmp KcY
        bmi .n
        lda #2
        rts
.n:     lda #1
        rts

; Strike: AtkP a creature's leader - its bite picture for 27 ticks (Windows: 450 ms), the view drawn with it now.
KcBiteMark:
        lda >KcN
        bne .go
        rts
.go:    lda CP
        pha
        lda CP+2
        pha
        lda AtkP
        sta CP
        lda AtkP+2
        sta CP+2
        jsr KcIsLeader
        bcc .no
        lda AtkP
        sta KcBiteL
        lda AtkP+2
        sta KcBiteL+2
        pha
        pha
        tool $2503              ; GetTick
        pla
        plx
        clc
        adc #27
        sta KcBiteT
        pla
        sta CP+2
        pla
        sta CP
        jmp DrawView
.no:    pla
        sta CP+2
        pla
        sta CP
        rts
KcBiteL: .dw 0,0
KcBiteT: .dw 0

; Carry set if CP is a creature's leader (KcOf's on this map, laid out).
KcIsLeader:
        lda >KcN
        bne .go
        clc
        rts
.go:    lda KcI
        pha
        stz KcI
.l:     lda KcI
        cmp >KcN
        bcs .no
        jsr KcOf
        bcc .nx
        lda KcL
        cmp CP
        bne .nx
        lda KcL+2
        cmp CP+2
        bne .nx
        pla
        sta KcI
        sec
        rts
.nx:    inc KcI
        bra .l
.no:    pla
        sta KcI
        clc
        rts

; A creature's leader toward GX, GY as Windows moves it (FindPathAStar: north / south / east / west only, its own body a wall - the
; squirm of the Snake game): straight along the longer way first, then the other, then a way round (path.s); a diagonal only when
; nothing else is left (the user, 2027-01-01: "diagonal only when it is the only available choice").
KcStepToGoal:
        lda GX
        sec
        sbc [CP]
        jsr ShortX
        sta KcGX                ; dx
        jsr Sign
        sta TDX
        ldy #2
        lda GY
        sec
        sbc [CP],y
        jsr ShortY
        sta KcGY                ; dy
        jsr Sign
        sta TDY
        lda KcGX                ; |dx|, |dy|
        bpl .ax
        eor #$FFFF
        inc a
.ax:    sta KcD
        lda KcGY
        bpl .ay
        eor #$FFFF
        inc a
.ay:    cmp KcD                 ; |dy| > |dx|: up / down first
        beq .hfirst
        bcs .vfirst
.hfirst:
        jsr .h
        bcs .out
        jsr .v
        bcs .out
        bra .round
.vfirst:
        jsr .v
        bcs .out
        jsr .h
        bcs .out
.round: jmp PathStep            ; a way round - none: it waits (Windows' FindPath is 4 ways only - never a diagonal, b1188)
.out:   rts
.h:     lda TDX
        bne .h1
        clc
        rts
.h1:    sta SDX
        stz SDY
        jmp TryCharStep
.v:     lda TDY
        bne .v1
        clc
        rts
.v1:    sta SDY
        stz SDX
        jmp TryCharStep

; EXT 69 CHMOVE map idx kind (8 bytes): Change Movement (Windows ChangeMovementCommand) - its flags' sea / air bits ($1000 / $2000;
; 0 land, 1 sea, 2 air, 3 stationary, 4 ghost - the last two: on foot here)
XtChMove:
        jsr ReadWho
        lda [TalkPtr],y
        sta KcQX
        jsr WhoRec
        bcs .o
        ldy #C_FLAGS
        lda [WP],y
        and #$CFFF
        ldx KcQX
        cpx #1
        bne .a
        ora #$1000
        bra .s
.a:     cpx #2
        bne .s
        ora #$2000
.s:     sta [WP],y
.o:     lda #8
        jmp Next

KcI:    .dw 0
KcK:    .dw 0
KcT:    .dw 0
KcL:    .dd 0
KcHit:  .dd 0
KcSv:   .dd 0
KcLX:   .dw 0
KcLY:   .dw 0
KcLF:   .dw 0
KcLFace: .dw 0
KcLen:  .dw 0
KcX:    .dw 0
KcY:    .dw 0
KcPX:   .dw 0
KcPY:   .dw 0
KcDX:   .dw 0
KcDY:   .dw 0
KcSp:   .dw 0
KcSave: .dw 0
KcQX:   .dw 0
KcQY:   .dw 0
KcM:    .dw 0
KcMO:   .dw 0
KcGX:   .dw 0
KcGY:   .dw 0
KcD:    .dw 0
KcGuard: .dw 0
        .far
PwOrder: .dw 2,8,16,1,4,0          ; (combat.s BlowPowers - b1196: Windows' order, far data for the room)
KcPtr:  .dd 0
KcN:    .dw 0
KcTab:  .ds 8*CT_SIZE
KcEnt:  .ds CR_SIZE
        .near
