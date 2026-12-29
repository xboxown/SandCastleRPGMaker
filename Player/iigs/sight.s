; Sandcastle RPG Maker - Apple IIgs player: line of sight, as the Windows Ultima 6 engine (U6GameWindow.U6Sight.cs, Nuvie's
; boundary fill): from the Avatar's square sight spreads (up, down, left, right) to every square it can pass through,
; within the view and one more round it; a square that stops sight is seen but not seen through. Walls at the corners of
; what is seen show too; walls', doors' and windows' squares always show. Everything else in the view is black.
; Sight is stopped by a cell's mark (bit 15: a wall or something that Occludes), a closed door, and ground that can't be
; walked on and isn't water.

SG_W = 40                       ; the fill's grid: up to 40 x 40 squares (the view and a square round it)

; The cell's sight marks: A = bits 14-15 of its tile number (0 off the map).
CellMarks:
        cpx MapW
        bcs .off
        cpy MapH
        bcs .off
        jsr MapTile             ; (Ptr on it)
        lda [Ptr]
        and #$C000
        rts
.off:   lda #0
        rts

; Carry set if square X, Y stops sight.
StopsSight:
        stx SX0
        sty SY0
        jsr MapTile             ; (once: the marks and the tile from it - b767; over a wrapping map's seam too)
        cmp #$FFFF
        beq .yes
        sta SgTl
        lda [Ptr]
        and #$8000
        bne .yes
        ldy SgTl
        lda [FlagsPtr],y
        and #$0003              ; walkable or water: sight goes on
        beq .yes
        jsr ClosedDoorAt
        rts
.yes:   sec
        rts

; Carry set if a closed door stands at SX0, SY0 (DoorList, made for this drawing).
ClosedDoorAt:
        ldx #0
.l:     cpx DoorN
        bcs .no
        lda DoorX,x
        cmp SX0
        bne .n
        lda DoorY,x
        cmp SY0
        beq .yes
.n:     inx
        inx
        bra .l
.no:    clc
        rts
.yes:   sec
        rts

; The closed doors on this map near the Avatar (32 at most).
FindDoors:
        stz DoorN
        stz FdI                 ; the objects near the view in a redraw (near.s)
.l:     ldx FdI
        jsr NearAt
        bcs .go
        brl .d
.go:    ldy #6
        lda [ItemPtr],y
        and #$F000+96+256+4+16
        sec
        sbc CurBits
        cmp #4                  ; a door on this map, shut
        beq .near
        and #$F000+96+256       ; on this map: a window whose shut shutters stop sight (window.s)
        bne .n
        jsr WinStopsSight
        bcc .n
.near:  lda [ItemPtr]
        sec
        sbc CvX
        jsr AbsX
        cmp #20
        bcs .n
        ldy #2
        lda [ItemPtr],y
        sec
        sbc CvY
        jsr AbsY
        cmp #20
        bcs .n
        lda DoorN
        cmp #64
        bcs .d
        tax
        lda [ItemPtr]
        sta DoorX,x
        ldy #2
        lda [ItemPtr],y
        sta DoorY,x
        inc DoorN
        inc DoorN
.n:     lda FdI
        clc
        adc #4
        sta FdI
        brl .l
.d:     rts

; The fill (b769: before the tiles are drawn - the view's squares it blacks are marked in CoverTab, bit 0: no tile drawn
; there; SightPaint blacks them after everything else is drawn, before the darkness).
DrawSight:
        lda SightOn
        beq .off
        lda CamOn               ; the camera elsewhere (ext.s): a cutscene - all seen (the user, 2026-11-25)
        beq .on
.off:   rts
.on:    jsr FindDoors
        jsr ViewEye
        jsr SgSame              ; nothing changed since the last fill (an animation's redraw): its Seen as it is (b767)
        bcc .fill
        brl .black
.fill:  lda VCols               ; the grid: the view and a square round it
        clc
        adc #2
        cmp #SG_W
        bcc .w
        lda #SG_W
.w:     sta SGW
        lda VRows
        clc
        adc #2
        cmp #SG_W
        bcc .h
        lda #SG_W
.h:     sta SGH
        lda CvX                 ; its top left on the map (round the view - main.s ViewCenter)
        sec
        sbc HalfC
        dec a
        sta SGX
        lda CvY
        sec
        sbc HalfR
        dec a
        sta SGY
        jsr StopFill            ; each square's "stops sight" once (b769: the fill and the corners asked up to 9 times a square)
        ldx #0                  ; nothing seen yet
        lda #0
.z:     sta Seen,x
        inx
        inx
        cpx #SG_W*SG_W
        bcc .z
        jsr ViewEye             ; the eye's square (the Avatar's, or the one Camera Follows): seen, the fill's start
        lda EyeX
        sec
        sbc SGX
        sta GQX
        sta SgEX
        lda EyeY
        sec
        sbc SGY
        sta GQY
        sta SgEY
        lda GQX                 ; outside the grid (Move Camera far away): nothing seen but walls, as Windows
        cmp SGW
        bcc .in
        brl .corners
.in:    lda GQY
        cmp SGH
        bcc .in2
        brl .corners
.in2:   jsr SgIndex
        tax
        sep #$20
        .a8
        lda #1
        sta Seen,x
        rep #$20
        .a16
        stz GHead
        lda #4
        sta GTail
        lda GQX                 ; the queue: x, y bytes and the square's index (b769: neighbours by index, StopG)
        sep #$20
        .a8
        sta >FQ
        lda GQY
        sta >FQ+1
        rep #$20
        .a16
        txa
        sta >FQ+2
.q:     lda GHead               ; the queue of squares to look from
        cmp GTail
        bcc .take
        brl .corners
.take:  tax
        lda >FQ,x
        and #$00FF
        sta GQX
        lda >FQ+1,x
        and #$00FF
        sta GQY
        lda >FQ+2,x
        sta GI
        txa
        clc
        adc #4
        sta GHead
        lda GQX                  ; a square that stops sight (not the eye's): seen, not seen through
        cmp SgEX
        bne .chk
        lda GQY
        cmp SgEY
        beq .spread
.chk:   ldx GI
        lda StopG,x
        lsr a
        bcs .q
.spread:
        lda GQX                 ; left
        beq .r
        dec a
        sta GNX
        lda GQY
        sta GNY
        lda GI
        dec a
        jsr SgVisit
.r:     lda GQX                 ; right
        inc a
        cmp SGW
        bcs .u
        sta GNX
        lda GQY
        sta GNY
        lda GI
        inc a
        jsr SgVisit
.u:     lda GQY                 ; up
        beq .dn
        dec a
        sta GNY
        lda GQX
        sta GNX
        lda GI
        sec
        sbc #SG_W
        jsr SgVisit
.dn:    lda GQY                 ; down
        inc a
        cmp SGH
        bcs .qq
        sta GNY
        lda GQX
        sta GNX
        lda GI
        clc
        adc #SG_W
        jsr SgVisit
.qq:    lda GQX                 ; the diagonals too - Ultima 6's own fill goes all eight ways (Nuvie boundaryFill; issues.odt
        beq .dr                 ; 2026-12-29 - b1084)
        lda GQY
        beq .dl
        lda GQX                 ; up-left
        dec a
        sta GNX
        lda GQY
        dec a
        sta GNY
        lda GI
        sec
        sbc #SG_W+1
        jsr SgVisit
.dl:    lda GQY                 ; down-left
        inc a
        cmp SGH
        bcs .dr
        sta GNY
        lda GQX
        dec a
        sta GNX
        lda GI
        clc
        adc #SG_W-1
        jsr SgVisit
.dr:    lda GQX
        inc a
        cmp SGW
        bcs .qz
        lda GQY
        beq .drd
        lda GQX                 ; up-right
        inc a
        sta GNX
        lda GQY
        dec a
        sta GNY
        lda GI
        sec
        sbc #SG_W-1
        jsr SgVisit
.drd:   lda GQY                 ; down-right
        inc a
        cmp SGH
        bcs .qz
        sta GNY
        lda GQX
        inc a
        sta GNX
        lda GI
        clc
        adc #SG_W+1
        jsr SgVisit
.qz:    brl .q
.corners:
                                ; (b1084: no straight-line filter - Ultima 6 has none; it left ragged patches)
                                ; walls at the corners of what is seen show too: an unseen square that stops sight, next to
        stz GQY                 ; (8 ways) a seen one that doesn't
        stz GI
.cy:    stz GQX
        lda GI
        sta GJ
.cx:    ldx GJ
        lda StopG,x
        and #$00FF
        bne .s1
        brl .cn
.s1:    lda Seen,x
        and #$00FF
        beq .s2
        brl .cn
.s2:
        lda GQX                 ; which neighbours lie in the grid
        beq .nl
        txa                     ; left column
        dec a
        jsr SgOpen
        bcs .mark
        lda GQY
        beq .nul
        txa
        sec
        sbc #SG_W+1
        jsr SgOpen
        bcs .mark
.nul:   lda GQY
        inc a
        cmp SGH
        bcs .nl
        txa
        clc
        adc #SG_W-1
        jsr SgOpen
        bcs .mark
.nl:    lda GQY                 ; up, down
        beq .nu
        txa
        sec
        sbc #SG_W
        jsr SgOpen
        bcs .mark
.nu:    lda GQY
        inc a
        cmp SGH
        bcs .nd
        txa
        clc
        adc #SG_W
        jsr SgOpen
        bcs .mark
.nd:    lda GQX                 ; right column
        inc a
        cmp SGW
        bcs .cn
        txa
        inc a
        jsr SgOpen
        bcs .mark
        lda GQY
        beq .nur
        txa
        sec
        sbc #SG_W-1
        jsr SgOpen
        bcs .mark
.nur:   lda GQY
        inc a
        cmp SGH
        bcs .cn
        txa
        clc
        adc #SG_W+1
        jsr SgOpen
        bcc .cn
.mark:  sep #$20                ; (2: a corner wall - not spread from)
        .a8
        lda #2
        sta Seen,x
        rep #$20
        .a16
.cn:    inc GJ
        inc GQX
        lda GQX
        cmp SGW
        bcs .cxe
        brl .cx
.cxe:
        lda GI
        clc
        adc #SG_W
        sta GI
        inc GQY
        lda GQY
        cmp SGH
        bcs .black
        brl .cy
.black: stz Row                 ; the view's squares not seen (and not walls): marked black
        stz CvI
        lda #SG_W+1             ; (the view's square Col, Row: the fill's Col + 1, Row + 1)
        sta GI
.row:   stz Col
        lda GI
        sta GJ
.col:   ldx GJ
        inc GJ
        lda Seen,x
        and #$00FF
        bne .next
        lda CvX                 ; a wall's, door's or window's square always shows
        sec
        sbc HalfC
        clc
        adc Col
        tax
        lda CvY
        sec
        sbc HalfR
        clc
        adc Row
        tay
        jsr CellMarks
        and #$4000
        beq .blk
        lda #4                  ; a wall's square: the wall shows, the ground under it stays black - nothing of the room behind
        bra .put                ; shows through the wall picture's clear parts (the user, issues.odt 2026-12-19; b852)
.blk:   lda #1
.put:   ldx CvI
        sep #$20
        .a8
        sta CoverTab,x
        rep #$20
        .a16
.next:  inc CvI
        inc Col
        lda Col
        cmp VCols
        bcc .col
        lda GI
        clc
        adc #SG_W
        sta GI
        inc Row
        lda Row
        cmp VRows
        bcc .row
        rts

; True line of sight (U6GameWindow.U6Sight.cs SightRayReaches - b1050): a square the fill reached is seen only if the straight
; line (Bresenham's) from the eye gets there - nothing stopping sight on the squares between, no slipping between two that meet at
; a corner. Else a gap anywhere in the view (a row of trees' end, a house's far door) showed everything behind it.
RayFilter:
        stz RfY
.y:     lda RfY
        cmp SGH
        bcs .o
        stz RfX
.x:     lda RfX
        cmp SGW
        bcs .ny
        jsr RfIdx
        tax
        lda Seen,x
        and #$00FF
        beq .n
        lda RfX                 ; (the eye's own square: seen)
        cmp SgEX
        bne .t
        lda RfY
        cmp SgEY
        beq .n
.t:     jsr RayOk
        bcs .n
        jsr RfIdx
        tax
        sep #$20
        .a8
        lda #0
        sta Seen,x
        rep #$20
        .a16
.n:     inc RfX
        bra .x
.ny:    inc RfY
        bra .y
.o:     rts
; A = the index of RfX, RfY
RfIdx:  lda RfX
        sta T4
        lda RfY
        jmp SgIdxOf
; A = the index of RaX, RaY
RaIdx:  sta T4
        txa
        jmp SgIdxOf
; carry set: the line from the eye (SgEX, SgEY) to RfX, RfY clear
RayOk:  lda SgEX
        sta RaX
        lda SgEY
        sta RaY
        lda #1
        sta RaSX
        sta RaSY
        lda RfX
        sec
        sbc SgEX
        bpl .xp
        eor #$FFFF
        inc a
        ldx #$FFFF
        stx RaSX
.xp:    sta RaDX
        lda RfY
        sec
        sbc SgEY
        bpl .yp
        eor #$FFFF
        inc a
        ldx #$FFFF
        stx RaSY
.yp:    sta RaDY
        lda RaDX
        sec
        sbc RaDY
        sta RaErr
.l:     lda RaX
        sta RaPX
        lda RaY
        sta RaPY
        lda RaErr               ; e2 = 2 err
        asl a
        sta RaE2
        clc                     ; e2 >= -dy: a step across
        adc RaDY
        bmi .nxs
        lda RaErr
        sec
        sbc RaDY
        sta RaErr
        lda RaX
        clc
        adc RaSX
        sta RaX
.nxs:   lda RaDX                ; e2 <= dx: a step up / down
        sec
        sbc RaE2
        bmi .nys
        lda RaErr
        clc
        adc RaDX
        sta RaErr
        lda RaY
        clc
        adc RaSY
        sta RaY
.nys:   lda RaX                 ; a diagonal step between two that stop sight: blocked
        cmp RaPX
        beq .nd
        lda RaY
        cmp RaPY
        beq .nd
        lda RaX
        ldx RaPY
        jsr RaIdx
        tax
        lda StopG,x
        lsr a
        bcc .nd
        lda RaPX
        ldx RaY
        jsr RaIdx
        tax
        lda StopG,x
        lsr a
        bcc .nd
        clc
        rts
.nd:    lda RaX                 ; there: clear
        cmp RfX
        bne .mid
        lda RaY
        cmp RfY
        bne .mid
        sec
        rts
.mid:   lda RaX                 ; a square between that stops sight: blocked
        ldx RaY
        jsr RaIdx
        tax
        lda StopG,x
        lsr a
        bcs .bl
        brl .l
.bl:    clc
        rts
RfX:      .dw 0
RfY:      .dw 0
RaX:      .dw 0
RaY:      .dw 0
RaPX:     .dw 0
RaPY:     .dw 0
RaDX:     .dw 0
RaDY:     .dw 0
RaSX:     .dw 0
RaSY:     .dw 0
RaErr:    .dw 0
RaE2:     .dw 0

; The fill's square A (index; GNX, GNY its place): not seen yet - seen, on the queue. X kept.
SgVisit:
        tay
        lda Seen,y
        and #$00FF
        bne .o
        sep #$20
        .a8
        lda #1
        sta Seen,y
        rep #$20
        .a16
        phx
        ldx GTail
        cpx #SG_W*SG_W*2
        bcs .f
        lda GNX
        sep #$20
        .a8
        sta >FQ,x
        lda GNY
        sta >FQ+1,x
        rep #$20
        .a16
        tya
        sta >FQ+2,x
        txa
        clc
        adc #4
        sta GTail
.f:     plx
.o:     rts

; Carry set if the fill's square A (index) is seen and doesn't stop sight (corners). X kept.
SgOpen:
        tay
        lda Seen,y
        and #$00FF
        cmp #1
        bne .no
        lda StopG,y
        lsr a
        bcs .no
        sec
        rts
.no:    clc
        rts
GI:       .dw 0
GJ:       .dw 0

; The squares DrawSight marked: black (after everything is drawn, before the darkness).
SightPaint:
        stz CvI
        stz Row
.row:   stz Col
.col:   ldx CvI
        lda CoverTab,x
        and #1
        beq .next
        jsr BlackCell
.next:  inc CvI
        inc Col
        lda Col
        cmp VCols
        bcc .col
        inc Row
        lda Row
        cmp VRows
        bcc .row
        rts

; Each redraw: no square covered yet (bit 0 black by sight, bit 1 dark - no tile drawn under either).
CoverClear:
        ldx #254
.z:     stz CoverTab,x
        dex
        dex
        bpl .z
        rts
CoverTab: .ds 256
CvI:      .dw 0

; Carry set if the fill's square GQX, GQY stops sight (StopG, made for this fill).
SgStops:
        jsr SgIndex
        tax
        lda StopG,x
        lsr a
        rts

; StopG: each square of the fill's grid, 1 if it stops sight (StopsSight), at its Seen index.
StopFill:
        stz SfR
        stz SfRow
.r:     stz SfC
.c:     lda SGX
        clc
        adc SfC
        tax
        lda SGY
        clc
        adc SfR
        tay
        jsr StopsSight
        lda #0
        rol a
        pha
        lda SfRow
        clc
        adc SfC
        tax
        pla
        sep #$20
        .a8
        sta StopG,x
        rep #$20
        .a16
        inc SfC
        lda SfC
        cmp SGW
        bcc .c
        lda SfRow
        clc
        adc #SG_W
        sta SfRow
        inc SfR
        lda SfR
        cmp SGH
        bcc .r
        rts
SfR:      .dw 0
SfC:      .dw 0
SfRow:    .dw 0
StopG:    .ds SG_W*SG_W+2

; A = the fill's index of square GQX, GQY (row x SG_W + column).
SgIndex:
        lda GQX
        sta T4
        lda GQY
; A = row A, column T4.
SgIdxOf:
        asl a                   ; x 40 (SG_W) = x 32 + x 8, by shifts (b762: Mul16 here cost the walk)
        asl a
        asl a
        sta SgT8
        asl a
        asl a
        clc
        adc SgT8
        clc
        adc T4
        rts
SgT8:     .dw 0

; The view's square Col, Row: black (in VIEWBUF).
BlackCell:
        lda Row
        xba
        asl a
        sta T0
        asl a
        asl a
        clc
        adc T0
        clc
        adc ViewOff
        sta T0
        lda Col
        asl a
        asl a
        asl a
        clc
        adc T0
        tax
        lda #0                  ; (unrolled - b769)
        sta >VIEWBUF+0,x
        sta >VIEWBUF+2,x
        sta >VIEWBUF+4,x
        sta >VIEWBUF+6,x
        sta >VIEWBUF+160,x
        sta >VIEWBUF+162,x
        sta >VIEWBUF+164,x
        sta >VIEWBUF+166,x
        sta >VIEWBUF+320,x
        sta >VIEWBUF+322,x
        sta >VIEWBUF+324,x
        sta >VIEWBUF+326,x
        sta >VIEWBUF+480,x
        sta >VIEWBUF+482,x
        sta >VIEWBUF+484,x
        sta >VIEWBUF+486,x
        sta >VIEWBUF+640,x
        sta >VIEWBUF+642,x
        sta >VIEWBUF+644,x
        sta >VIEWBUF+646,x
        sta >VIEWBUF+800,x
        sta >VIEWBUF+802,x
        sta >VIEWBUF+804,x
        sta >VIEWBUF+806,x
        sta >VIEWBUF+960,x
        sta >VIEWBUF+962,x
        sta >VIEWBUF+964,x
        sta >VIEWBUF+966,x
        sta >VIEWBUF+1120,x
        sta >VIEWBUF+1122,x
        sta >VIEWBUF+1124,x
        sta >VIEWBUF+1126,x
        sta >VIEWBUF+1280,x
        sta >VIEWBUF+1282,x
        sta >VIEWBUF+1284,x
        sta >VIEWBUF+1286,x
        sta >VIEWBUF+1440,x
        sta >VIEWBUF+1442,x
        sta >VIEWBUF+1444,x
        sta >VIEWBUF+1446,x
        sta >VIEWBUF+1600,x
        sta >VIEWBUF+1602,x
        sta >VIEWBUF+1604,x
        sta >VIEWBUF+1606,x
        sta >VIEWBUF+1760,x
        sta >VIEWBUF+1762,x
        sta >VIEWBUF+1764,x
        sta >VIEWBUF+1766,x
        sta >VIEWBUF+1920,x
        sta >VIEWBUF+1922,x
        sta >VIEWBUF+1924,x
        sta >VIEWBUF+1926,x
        sta >VIEWBUF+2080,x
        sta >VIEWBUF+2082,x
        sta >VIEWBUF+2084,x
        sta >VIEWBUF+2086,x
        sta >VIEWBUF+2240,x
        sta >VIEWBUF+2242,x
        sta >VIEWBUF+2244,x
        sta >VIEWBUF+2246,x
        sta >VIEWBUF+2400,x
        sta >VIEWBUF+2402,x
        sta >VIEWBUF+2404,x
        sta >VIEWBUF+2406,x
        rts

SightOn:  .dw 1
SGW:      .dw 0
SGH:      .dw 0
SGX:      .dw 0
SGY:      .dw 0
SX0:      .dw 0
SY0:      .dw 0
GQX:       .dw 0
GQY:       .dw 0
GNX:      .dw 0
GNY:      .dw 0
GHead:    .dw 0
GTail:    .dw 0
; Carry set if the sight's fill would come out as last time: the view, the eye, the map, the shut doors and shutters the
; same (an animation's redraw - b767, the user's speed). The key kept for the next time.
SgSame:
        lda DoorN               ; the doors' places added up
        sta SgT
        ldx #0
.d:     cpx DoorN
        bcs .k
        lda DoorX,x
        asl a
        asl a
        asl a
        clc
        adc DoorY,x
        clc
        adc SgT
        sta SgT
        inx
        inx
        bra .d
.k:     lda CvX                 ; what the fill depends on, now
        sta SgNow
        lda CvY
        sta SgNow+2
        lda EyeX
        sta SgNow+4
        lda EyeY
        sta SgNow+6
        lda CurMap
        sta SgNow+8
        lda VCols
        sta SgNow+10
        lda VRows
        sta SgNow+12
        lda SgT
        sta SgNow+14
        lda MapW
        sta SgNow+16
        lda MapPtr
        sta SgNow+18
        ldx #0
        stz SgDiff
.c:     lda SgNow,x             ; each part against what was kept
        cmp SgKey,x
        beq .s
        inc SgDiff
.s:     sta SgKey,x
        inx
        inx
        cpx #20
        bcc .c
        lda SgDiff
        bne .no
        lda SgValid
        beq .no
        sec
        rts
.no:    lda #1
        sta SgValid
        clc
        rts
SgNow:    .ds 20
SgTl:     .dw 0
SgT:      .dw 0
SgDiff:   .dw 0
SgValid:  .dw 0
SgKey:    .ds 20

DoorN:    .dw 0
DoorX:    .ds 64
DoorY:    .ds 64
SgDX:     .dw 1,$FFFF,0,0,1,1,$FFFF,$FFFF
SgDY:     .dw 0,0,1,$FFFF,1,$FFFF,1,$FFFF
Seen:     .ds SG_W*SG_W+2
        .far                    ; (far data: its own bank - long addresses only, b769)
FQ:       .ds SG_W*SG_W*2+4
        .near
SgEX:     .dw 0
SgEY:     .dw 0

; Carry set if the cursor's cell (CurX, CurY) can be seen (issues.odt 2026-11-30: looking at, talking to what is inside a house
; from outside it): not black in the view's sight, and not under a roof unless the Avatar is under one too (the roof hides it).
CursorSeen:
        lda PX                  ; under a roof (look.s UnderRoof - for the cursor's cell)
        pha
        lda PY
        pha
        lda CurX
        sta PX
        lda CurY
        sta PY
        jsr UnderRoof
        pla
        sta PY
        pla
        sta PX
        bcc .sight
        jsr UnderRoof           ; the Avatar under one too: inside, it is seen
        bcc .no
.sight: lda SightOn
        beq .yes
        lda CamOn
        bne .yes
        lda CurX                ; the fill's square (DrawSight, the last view drawn)
        sec
        sbc SGX
        cmp SGW
        bcs .no
        sta T4
        lda CurY
        sec
        sbc SGY
        cmp SGH
        bcs .no
        jsr SgIdxOf
        tax
        lda Seen,x
        and #$00FF
        bne .yes
        ldx CurX                ; walls', doors' and windows' squares always show
        ldy CurY
        jsr CellMarks
        and #$4000
        bne .yes
.no:    clc
        rts
.yes:   sec
        rts
