; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 63: Character Kit trail creatures (b1173 - the IIgs's creature.s; Windows
; U6GameWindow.Kit.cs): a leader whose body follows the path it took - its pieces' pictures by their neighbours, the head facing
; away from its neck. GAME.DAT M_CREATURES: u16 bytes after it; u16 how many; each u16 map, place, segments, 18 sprites (heads
; N E S W, bites N E S W, tails N E S W, straights up-down / left-right, corners NE NW SE SW; $FFFF none).
        jmp crupdate            ; +0 before the characters are drawn: the bodies follow, the leaders' head pictures
        jmp crdraw              ; +3 after them: the bodies
        jmp crbodyat            ; +6 MX, MY = a square: carry set if a body lies there - WP its leader

CRSZ = 102                      ; (b1182: + u16 parts, 4 x place, offset x ($7FFF stays put), offset y)
BP   = $b0                  ; (zero page: this overlay's own, as the others use $b0-$bf)
CL   = $b4                  ; the leader's record (4 bytes)
CTSZ = 70                       ; on, hx (2), hy (2), n, 16 cells of x (2), y (2)

; P32 = entry CI, carry set if on this map: CL = its leader's record, its square in LX / LY, its flags LF
crof:   lda #M_CREATURES
        jsr part
        lda #4                  ; past the bytes and the count
        jsr add32
        ldx CI
.e:     cpx #0
        beq .got
        lda #CRSZ
        jsr add32
        dex
        bra .e
.got:   lda CURBITS             ; its map: this one?
        lsr a
        lsr a
        lsr a
        lsr a
        ldz #0
        cmp [P32],z
        lbne .no
        inz
        lda [P32],z
        lbne .no
        ldz #2                  ; its place: CHRS + place x 64
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        cmp CHRN+1              ; (in the list)
        bcc .in
        bne .no
        lda T3
        cmp CHRN
        bcs .no
.in:    lda #0
        sta T5
        ldx #6
.m:     asl T3
        rol T4
        rol T5
        dex
        bne .m
        clc
        lda CHRS
        adc T3
        sta CL
        lda CHRS+1
        adc T4
        sta CL+1
        lda CHRS+2
        adc T5
        sta CL+2
        lda CHRS+3
        sta CL+3
        ldz #0
        lda [CL],z
        sta LX
        inz
        lda [CL],z
        sta LX+1
        inz
        lda [CL],z
        sta LY
        inz
        lda [CL],z
        sta LY+1
        ldz #6
        lda [CL],z
        sta LF
        lda CI                  ; its body: CT = CI x 70
        asl a
        tax
        lda CTOFF,x
        sta CT
        lda CTOFF+1,x
        sta CT+1
        sec
        rts
.no:    clc
        rts
add32:  clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts

; CTAB + CT + A into BP (a 16-bit pointer into the bodies)
bptr:   clc
        adc CT
        sta BP
        lda CT+1
        adc #0
        sta BP+1
        clc
        lda BP
        adc #<CTAB
        sta BP
        lda BP+1
        adc #>CTAB
        sta BP+1
        rts

crn:    lda #M_CREATURES        ; how many (8 at most)
        jsr part
        ldz #2
        lda [P32],z
        cmp #9
        bcc .o
        lda #0
.o:     sta CN
        rts

KLT = $10E0                     ; the leaders on this map, for the monster chase (overlay 12): a count, then 8 x 3 bytes of their records (b1185)
crupdate:
        jsr crn
        lda #0
        sta KLT
        sta CI
.l:     lda CI
        cmp CN
        bcc .go
        rts
.go:    jsr crof
        bcs .on
        jmp .nx
.on:    ldz #4                  ; its length
        lda [P32],z
        cmp #17
        bcc .ln
        lda #16
.ln:    sta LEN
        lda #0
        jsr bptr
        ldy #0
        lda (BP),y              ; laid out yet?
        bne .laid
        jsr crlay
        jmp .hd
.laid:  ldy #1                  ; the leader moved?
        lda (BP),y
        cmp LX
        bne .mv
        iny
        lda (BP),y
        cmp LX+1
        bne .mv
        iny
        lda (BP),y
        cmp LY
        bne .mv
        iny
        lda (BP),y
        cmp LY+1
        beq .hd
.mv:    jsr crfill
.hd:    lda KLT                 ; (listed: it walks north / south / east / west like Windows)
        cmp #8
        bcs .hk
        asl a
        clc
        adc KLT
        tax
        lda CL
        sta KLT+1,x
        lda CL+1
        sta KLT+2,x
        lda CL+2
        sta KLT+3,x
        inc KLT
.hk:    jsr crhead
        jsr crparts             ; its glued parts beside it (b1182)
.nx:    inc CI
        jmp .l

; laid straight behind it (its facing at +8: 0 south, 1 north, 2 east, 3 west)
crlay:  lda #0
        jsr bptr
        ldy #0
        lda #1
        sta (BP),y
        iny
        lda LX
        sta (BP),y
        iny
        lda LX+1
        sta (BP),y
        iny
        lda LY
        sta (BP),y
        iny
        lda LY+1
        sta (BP),y
        iny
        lda LEN
        sta (BP),y
        ldz #68                 ; laid as the Map Editor shows it (worked out by the editor - b1184)
        lda [P32],z
        beq .str
        ldz #70                 ; - only if the head is still where it was put: its first square beside it (b1186; else laid behind it now)
        lda [P32],z
        sec
        sbc LX
        bcs .ax
        eor #$ff
        adc #1
.ax:    sta T3
        inz
        lda [P32],z
        sec
        sbc LY
        bcs .ay
        eor #$ff
        adc #1
.ay:    clc
        adc T3
        cmp #1
        bne .str
        lda LX+1
        ora LY+1
        bne .str
        ldz #68
        lda [P32],z
        cmp LEN
        bcc .nn
        lda LEN
.nn:    ldy #5
        sta (BP),y
        sta N
        ldx #0
        ldy #6
        ldz #70
.pc:    cpx N
        bcs .pd
        lda [P32],z
        sta (BP),y
        iny
        lda #0
        sta (BP),y
        iny
        inz
        lda [P32],z
        sta (BP),y
        iny
        lda #0
        sta (BP),y
        iny
        inz
        inx
        bra .pc
.pd:    rts
.str:   lda #0
        sta DX
        sta DY
        ldz #8
        lda [CL],z
        and #3
        beq .s
        cmp #1
        beq .n
        cmp #2
        beq .e
        lda #1
        sta DX
        bra .go
.e:     lda #$ff
        sta DX
        bra .go
.n:     lda #1
        sta DY
        bra .go
.s:     lda #$ff
        sta DY
.go:    lda LX
        sta PXX
        lda LX+1
        sta PXX+1
        lda LY
        sta PYY
        lda LY+1
        sta PYY+1
        ldy #6
        ldx #0
.c:     cpx LEN
        bcs .d
        lda DX                  ; PXX += DX (signed)
        jsr .sx
        clc
        adc PXX
        sta PXX
        lda T5
        adc PXX+1
        sta PXX+1
        lda DY
        jsr .sx
        clc
        adc PYY
        sta PYY
        lda T5
        adc PYY+1
        sta PYY+1
        lda PXX
        sta (BP),y
        iny
        lda PXX+1
        sta (BP),y
        iny
        lda PYY
        sta (BP),y
        iny
        lda PYY+1
        sta (BP),y
        iny
        inx
        bra .c
.d:     rts
.sx:    pha                     ; T5 = the sign byte of A
        lda #0
        sta T5
        pla
        bpl .sp
        dec T5
.sp:    rts

; the leader on a new square: a step to each square between (across then down), then to it
crfill: lda #0
        jsr bptr
        ldy #1
        lda (BP),y
        sta PXX
        iny
        lda (BP),y
        sta PXX+1
        iny
        lda (BP),y
        sta PYY
        iny
        lda (BP),y
        sta PYY+1
        lda #9
        sta GUARD
.l:     dec GUARD
        beq .last
        lda PXX                 ; next square toward LX, LY
        cmp LX
        bne .x
        lda PXX+1
        cmp LX+1
        bne .x
        lda PYY
        cmp LY
        bne .y
        lda PYY+1
        cmp LY+1
        bne .y
        rts                     ; (there)
.x:     lda PXX+1               ; across: one nearer
        cmp LX+1
        bcc .xr
        bne .xl
        lda PXX
        cmp LX
        bcc .xr
.xl:    lda PXX
        bne .x1
        dec PXX+1
.x1:    dec PXX
        bra .st
.xr:    inc PXX
        bne .st
        inc PXX+1
        bra .st
.y:     lda PYY+1
        cmp LY+1
        bcc .yd
        bne .yu
        lda PYY
        cmp LY
        bcc .yd
.yu:    lda PYY
        bne .y1
        dec PYY+1
.y1:    dec PYY
        bra .st
.yd:    inc PYY
        bne .st
        inc PYY+1
.st:    jsr crstep
        jmp .l
.last:  lda LX
        sta PXX
        lda LX+1
        sta PXX+1
        lda LY
        sta PYY
        lda LY+1
        sta PYY+1
; a step to PXX, PYY: the cells one place down (the last goes), the old head first, the head the new square
crstep: lda #0
        jsr bptr
        ldy #5
        lda (BP),y
        cmp LEN                 ; (laid shorter: one more each step till its length, as Windows)
        bcs .full
        clc
        adc #1
        sta (BP),y
.full:  sta N
        tax                     ; (tax sets the flags - a store does not: b1186) from the last cell down to the second: cell k = cell k-1
        beq .h
        dex
.sh:    cpx #0
        beq .first
        txa                     ; offset 6 + 4k
        asl a
        asl a
        clc
        adc #6
        tay
        lda #0
        sta T3
.cp:    dey                     ; (cell k-1's 4 bytes, 4 before)
        dey
        dey
        dey
        lda (BP),y
        iny
        iny
        iny
        iny
        sta (BP),y
        iny
        inc T3
        lda T3
        cmp #4
        bne .cp
        dex
        bra .sh
.first: ldy #1                  ; cell 0 = the old head
        lda (BP),y
        ldy #6
        sta (BP),y
        ldy #2
        lda (BP),y
        ldy #7
        sta (BP),y
        ldy #3
        lda (BP),y
        ldy #8
        sta (BP),y
        ldy #4
        lda (BP),y
        ldy #9
        sta (BP),y
.h:     ldy #1
        lda PXX
        sta (BP),y
        iny
        lda PXX+1
        sta (BP),y
        iny
        lda PYY
        sta (BP),y
        iny
        lda PYY+1
        sta (BP),y
        rts

; the leader's look: its head picture facing away from its neck (its record's first sprite, facing south - the core draws it)
crhead: lda #0
        jsr bptr
        ldy #5
        lda (BP),y
        lbeq .o
        ldy #1                  ; head x vs neck x
        lda (BP),y
        ldy #6
        cmp (BP),y
        beq .v
        ldy #2
        lda (BP),y
        ldy #7
        sbc (BP),y              ; (high bytes: the sign of the difference)
        ldy #1
        lda (BP),y
        ldy #6
        cmp (BP),y
        bcc .w
        ldz #8                  ; east
        bra .pic
.w:     ldz #12
        bra .pic
.v:     ldy #3
        lda (BP),y
        ldy #8
        cmp (BP),y
        bcc .n
        ldz #10                 ; south
        bra .pic
.n:     ldz #6
.pic:   lda CL                  ; striking (overlay 7 marks it): its bite picture, the heads' + 8, till its frame (b1187)
        cmp $10D8
        bne .pp
        lda CL+1
        cmp $10D9
        bne .pp
        lda CL+2
        cmp $10DA
        bne .pp
        lda $10DB
        sec
        sbc FRAMES
        beq .pp
        bmi .pp
        tza
        clc
        adc #8
        taz
.pp:    lda [P32],z
        sta SPR
        inz
        lda [P32],z
        sta SPR+1
        and SPR
        cmp #$ff
        beq .o
        ldz #4                  ; the record: first sprite = the head, facing 0
        lda SPR
        sta [CL],z
        inz
        lda SPR+1
        sta [CL],z
        ldz #8
        lda #0
        sta [CL],z
.o:     rts

; the leader's glued parts: each beside it at its place, turned the way it faces (0 S as is, 1 N -x -y, 2 E -y x, 3 W y -x); $7FFF stays put
crparts:
        ldz #42
        lda [P32],z
        beq .o
        cmp #5
        bcs .o
        sta PN
        lda #44
        sta PZ
.l:     lda PN
        bne .go
.o:     rts
.go:    ldz PZ                  ; offset x, y (16-bit signed)
        inz
        inz
        lda [P32],z
        sta OXX
        inz
        lda [P32],z
        sta OXX+1
        inz
        lda [P32],z
        sta OYY
        inz
        lda [P32],z
        sta OYY+1
        lda OXX
        cmp #$ff
        bne .mv
        lda OXX+1
        cmp #$7f
        bne .mv
        jmp .nx                 ; (stays put)
.mv:    ldz #8                  ; turned with the leader
        lda [CL],z
        and #3
        beq .rot
        cmp #1
        bne .e
        jsr negx
        jsr negy
        bra .rot
.e:     cmp #2
        bne .w
        jsr swap                ; east: (-y, x)
        jsr negx
        bra .rot
.w:     jsr swap                ; west: (y, -x)
        jsr negy
.rot:   ldz PZ                  ; its record: CHRS + place x 64
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        lda #0
        sta T5
        ldx #6
.m:     asl T3
        rol T4
        rol T5
        dex
        bne .m
        clc
        lda CHRS
        adc T3
        sta Q32
        lda CHRS+1
        adc T4
        sta Q32+1
        lda CHRS+2
        adc T5
        sta Q32+2
        lda CHRS+3
        sta Q32+3
        clc                     ; x = the leader's + offset x
        lda LX
        adc OXX
        ldz #0
        sta [Q32],z
        lda LX+1
        adc OXX+1
        inz
        sta [Q32],z
        clc
        lda LY
        adc OYY
        inz
        sta [Q32],z
        lda LY+1
        adc OYY+1
        inz
        sta [Q32],z
        ldz #8                  ; its facing: the leader's
        lda [CL],z
        sta [Q32],z
.nx:    lda PZ
        clc
        adc #6
        sta PZ
        dec PN
        jmp .l
negx:   sec
        lda #0
        sbc OXX
        sta OXX
        lda #0
        sbc OXX+1
        sta OXX+1
        rts
negy:   sec
        lda #0
        sbc OYY
        sta OYY
        lda #0
        sbc OYY+1
        sta OYY+1
        rts
swap:   ldx OXX
        lda OYY
        sta OXX
        stx OYY
        ldx OXX+1
        lda OYY+1
        sta OXX+1
        stx OYY+1
        rts

crdraw: jsr crn
        lda #0
        sta CI
.l:     lda CI
        cmp CN
        bcc .go
        rts
.go:    jsr crof
        bcc .nx
        lda LF                  ; dead: no body
        and #4+8
        bne .nx
        lda #0
        jsr bptr
        ldy #0
        lda (BP),y
        beq .nx
        ldy #5
        lda (BP),y
        sta N
        lda #0
        sta K
.k:     lda K
        cmp N
        bcs .nx
        jsr crpiece
        inc K
        bra .k
.nx:    inc CI
        bra .l
; piece K: its square, the one before (the head for the first), the one after (none: the tail)
crpiece:
        lda K
        asl a
        asl a
        clc
        adc #6
        tay
        lda (BP),y
        sta PXX
        iny
        lda (BP),y
        sta PXX+1
        iny
        lda (BP),y
        sta PYY
        iny
        lda (BP),y
        sta PYY+1
        lda K                   ; the one before: cell K-1 (4 bytes back) or the head (bytes 1-4)
        beq .hd
        asl a
        asl a
        clc
        adc #2                  ; 6 + 4(K-1)
        bra .bf
.hd:    lda #1
.bf:    tay
        lda (BP),y
        sta QX
        iny
        lda (BP),y
        sta QX+1
        iny
        lda (BP),y
        sta QY
        iny
        lda (BP),y
        sta QY+1
        jsr side
        sta SD
        lda K
        clc
        adc #1
        cmp N
        bcc .mid
        ldz #22                 ; the tail by its side: N 1 -> 22, E 4 -> 24, S 2 -> 26, W 8 -> 28
        lda SD
        cmp #1
        beq .put
        ldz #24
        cmp #4
        beq .put
        ldz #26
        cmp #2
        beq .put
        ldz #28
        bra .put
.mid:   asl a                   ; the one after: 6 + 4(K+1)
        asl a
        clc
        adc #6
        tay
        lda (BP),y
        sta QX
        iny
        lda (BP),y
        sta QX+1
        iny
        lda (BP),y
        sta QY
        iny
        lda (BP),y
        sta QY+1
        jsr side
        ora SD
        ldz #30                 ; NS
        cmp #3
        beq .put
        ldz #32                 ; EW
        cmp #12
        beq .put
        ldz #34                 ; NE
        cmp #5
        beq .put
        ldz #36                 ; NW
        cmp #9
        beq .put
        ldz #38                 ; SE
        cmp #6
        beq .put
        ldz #40                 ; SW
.put:   lda [P32],z
        sta SPR
        inz
        lda [P32],z
        sta SPR+1
        and SPR
        cmp #$ff
        beq .o
        lda PXX
        sta MX
        lda PXX+1
        sta MX+1
        lda PYY
        sta MY
        lda PYY+1
        sta MY+1
        jsr inview
        bcc .o
        jsr drawspr
.o:     rts
; QX, QY next to PXX, PYY: which side - N 1, S 2, E 4, W 8
side:   lda QX
        cmp PXX
        bne .h
        lda QX+1
        cmp PXX+1
        beq .v
.h:     lda QX+1
        cmp PXX+1
        bcc .w
        bne .e
        lda QX
        cmp PXX
        bcc .w
.e:     lda #4
        rts
.w:     lda #8
        rts
.v:     lda QY+1
        cmp PYY+1
        bcc .n
        bne .s
        lda QY
        cmp PYY
        bcc .n
.s:     lda #2
        rts
.n:     lda #1
        rts

; MX, MY: carry set if a living creature's body lies there - WP = its leader
crbodyat:
        lda MX
        sta QX
        lda MX+1
        sta QX+1
        lda MY
        sta QY
        lda MY+1
        sta QY+1
        jsr crn
        lda #0
        sta CI
.l:     lda CI
        cmp CN
        bcc .go
        clc
        rts
.go:    jsr crof
        bcc .nx
        lda LF
        and #4+8
        bne .nx
        lda #0
        jsr bptr
        ldy #0
        lda (BP),y
        beq .nx
        ldy #5
        lda (BP),y
        tax
        ldy #6
.c:     cpx #0
        beq .nx
        lda (BP),y
        cmp QX
        bne .cn
        iny
        lda (BP),y
        cmp QX+1
        bne .cn1
        iny
        lda (BP),y
        cmp QY
        bne .cn2
        iny
        lda (BP),y
        cmp QY+1
        bne .cn3
        ldx #3
.w:     lda CL,x
        sta WP,x
        dex
        bpl .w
        sec
        rts
.cn:    iny
.cn1:   iny
.cn2:   iny
.cn3:   iny
        dex
        bra .c
.nx:    inc CI
        bra .l

CI:     .byte 0
CN:     .byte 0
K:      .byte 0
N:      .byte 0
LEN:    .byte 0
SD:     .byte 0
DX:     .byte 0
DY:     .byte 0
GUARD:  .byte 0
LF:     .byte 0
CT:     .word 0
LX:     .word 0
LY:     .word 0
PXX:    .word 0
PYY:    .word 0
QX:     .word 0
OXX:    .word 0
OYY:    .word 0
PN:     .byte 0
PZ:     .byte 0
QY:     .word 0
CTOFF:  .word 0, 70, 140, 210, 280, 350, 420, 490
CTAB = KCTAB                    ; (in the core: this overlay is loaded again after others and would forget the bodies - b1186)
