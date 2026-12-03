; Sandcastle RPG Maker - Apple IIgs player: the objects near the view (b769, speed - the user: 13 fps, 10 near the slimes).
; A redraw (DrawView) walked every object of every map five times (objects, doors for the sight, lights, roofs twice); now
; one pass makes two lists of those lying on this map: the ones on the view's cells (and one round it, as CellOnScreen) -
; drawn; and, within NEAR_R cells of the view's middle (a light's reach 15 + the view's half 10, a roof's picture up to 20
; cells), the doors, lights, roofs and special things (windows) - the sight's doors, the lights, the roofs. Outside a
; redraw (NearLive 0) the same walks go through every object, as before.

NEAR_R   = 32
NEAR_MAX = 1024                 ; (a map's objects at most - AppleIIgsLimits.MaxObjectsPerMap)

BuildNear:
        stz NearN
        stz ViewN
        lda #1
        sta NearLive
        jsr ViewCorner          ; (main.s: ViewX0, ViewY0)
        lda ViewX0
        dec a
        sta NvX0
        lda ViewY0
        dec a
        sta NvY0
        lda VCols
        inc a
        inc a
        sta NvW
        lda VRows
        inc a
        inc a
        sta NvH
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda CvX                 ; (the square's corner: x - corner below 2R + 1, unsigned)
        sec
        sbc #NEAR_R
        sta NearX0
        lda CvY
        sec
        sbc #NEAR_R
        sta NearY0
        lda ObjCount
        sta NearK
        bne .l
        rts
.l:     jsr NearOne
        lda ItemPtr
        clc
        adc #16
        sta ItemPtr
        bcc .k
        inc ItemPtr+2
.k:     dec NearK
        bne .l
        rts

; The object at ItemPtr: on the lists if it belongs (BuildNear).
NearOne:
        ldy #6                  ; on this map, lying free (not carried, gone or inside something)
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n0
        lda MapWrap             ; a map that wraps around: the short way round (moves.s)
        bne .wr
        lda [ItemPtr]
        sec
        sbc NearX0
        cmp #NEAR_R*2+1
        bcs .n0
        ldy #2
        lda [ItemPtr],y
        sec
        sbc NearY0
        cmp #NEAR_R*2+1
        bcs .n0
        bra .in
.wr:    lda [ItemPtr]
        sec
        sbc CvX
        jsr AbsX
        cmp #NEAR_R+1
        bcs .n0
        ldy #2
        lda [ItemPtr],y
        sec
        sbc CvY
        jsr AbsY
        cmp #NEAR_R+1
        bcs .n0
        bra .in
.n0:    rts
.in:    ldy #6                  ; a door, a light, a roof or a special thing (other $Fxxx / $Dxxx): the wide list
        lda [ItemPtr],y
        and #4
        bne .sp
        ldy #10
        lda [ItemPtr],y
        cmp #$FFFD              ; a roof
        beq .sp
        cmp #$FFFC              ; ($FFFC-$FFFF: none of them)
        bcs .vw
        and #$F000
        cmp #$D000              ; a special thing (a window...)
        beq .sp
        cmp #$F000              ; a light
        bne .vw
.sp:    ldx NearN
        cpx #NEAR_MAX*4
        bcs .vw
        lda ItemPtr
        sta >NearTab,x
        lda ItemPtr+2
        sta >NearTab+2,x
        txa
        clc
        adc #4
        sta NearN
.vw:    lda MapWrap             ; on the view's cells (or one round it): the drawn list
        bne .vwr
        lda [ItemPtr]
        sec
        sbc NvX0
        cmp NvW
        bcs .n1
        ldy #2
        lda [ItemPtr],y
        sec
        sbc NvY0
        cmp NvH
        bcs .n1
        bra .add
.vwr:   lda [ItemPtr]
        sec
        sbc ViewX0
        jsr ShortX
        inc a
        cmp NvW
        bcs .n1
        ldy #2
        lda [ItemPtr],y
        sec
        sbc ViewY0
        jsr ShortY
        inc a
        cmp NvH
        bcs .n1
        bra .add
.n1:    rts
.add:   ldx ViewN
        cpx #NEAR_MAX*4
        bcs .n
        lda ItemPtr
        sta >ViewTab,x
        lda ItemPtr+2
        sta >ViewTab+2,x
        txa
        clc
        adc #4
        sta ViewN
.n:     rts

; As NearAt, the drawn list: the objects on the view's cells in a redraw.
ViewAt:
        lda NearLive
        beq NearAt
        cpx ViewN
        bcs .end
        lda >ViewTab,x
        sta ItemPtr
        lda >ViewTab+2,x
        sta ItemPtr+2
        sec
        rts
.end:   clc
        rts

; X = a place in the walk (0, 4, 8...): ItemPtr = that object, carry set; carry clear past the end. In a redraw, the
; doors, lights, roofs and special things near the view; else every object (the walk's own checks pick).
NearAt:
        lda NearLive
        beq .all
        cpx NearN
        bcs .end
        lda >NearTab,x
        sta ItemPtr
        lda >NearTab+2,x
        sta ItemPtr+2
        sec
        rts
.all:   txa
        lsr a
        lsr a
        cmp ObjCount
        bcs .end
        stz NrHi                ; x 16 = X x 4 (past 64 KB: the bank too)
        txa
        asl a
        rol NrHi
        asl a
        rol NrHi
        clc
        adc ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        adc NrHi
        sta ItemPtr+2
        sec
        rts
.end:   clc
        rts

NearN:    .dw 0
NearK:    .dw 0
NearLive: .dw 0
NrHi:     .dw 0
NearX0:   .dw 0
NearY0:   .dw 0
ViewN:    .dw 0
NvX0:     .dw 0
NvY0:     .dw 0
NvW:      .dw 0
NvH:      .dw 0
DoI:      .dw 0
FdI:      .dw 0
LmI:      .dw 0
UrI:      .dw 0
RfI:      .dw 0
        .far
NearTab:  .ds NEAR_MAX*4
ViewTab:  .ds NEAR_MAX*4
        .near
