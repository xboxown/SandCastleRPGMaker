; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 26: vehicles (the IIgs's vehicles.s - U6GameWindow.Vehicles.cs,
; VehicleTravel.cs; Exult's Barge_object). A vehicle is its pieces (objects) over a footprint of cells; everything on it -
; loose things, characters, the members, the Avatar - moves with it. Use on its controls or driver's seat takes the controls
; (someone carrying its deed, if it needs one) or lets go. The arrows drive it: it turns first if it faces another way
; (quarter turns, every piece round its middle showing its look for the new way), then moves a cell at its speed. Land rolls
; over walkable ground, Sea sails on water, Air flies over anything and comes down only on clear dry ground. Wheels show
; their moving look while it rolls; its start, moving (looping) and stop sounds. Op 37: Drive Vehicle, Stop Driving, Set
; Vehicle Speed, Travel Vehicle (by itself, a side at a time). b987.
        jmp vehuse              ; +0 Use on DROPREC: carry set if it was a vehicle's controls or seat
        jmp vehkey              ; +3 an arrow while driving (FACING, NX / NY the cell that way)
        jmp vehrun              ; +6 each 7 frames: stopped rolling, travelling by itself
        jmp t_veh               ; +9 op 37 VEHICLE sub template ...

VMAX  = 16
VP    = $b0                     ; (the pieces' table: far)
VQ32  = $b4                     ; (a record: far)

; ---- the vehicles from GAME.DAT, the first time ----
vinit:  lda VREADY
        beq .r
        rts
.r:     inc VREADY
        lda #M_VEHICLES
        jsr part
        ldz #0
        lda [P32],z
        cmp #VMAX+1
        bcc .c
        lda #VMAX
.c:     sta VCOUNT
        lda #2
        jsr vp32add
        ldx #0                  ; each 13 words: map tpl left top w d move ticks deed text s1 s2 s3
.v:     cpx VCOUNT
        bne .v1
        jmp .vd
.v1:    ldz #0
        lda [P32],z
        sta VMAP,x
        ldz #2
        lda [P32],z
        sta VTPL,x
        ldz #3
        lda [P32],z
        sta VTPLH,x
        ldz #4
        lda [P32],z
        sta VL,x
        ldz #6
        lda [P32],z
        sta VT,x
        ldz #8
        lda [P32],z
        sta VW,x
        ldz #10
        lda [P32],z
        sta VD,x
        ldz #12
        lda [P32],z
        sta VMOVE,x
        ldz #14
        lda [P32],z
        sta VTK,x
        sta VOWNTK,x
        txa
        asl a
        tay
        ldz #16
        lda [P32],z
        sta VDEED,y
        inz
        lda [P32],z
        sta VDEED+1,y
        inz
        lda [P32],z
        sta VDTXT,y
        inz
        lda [P32],z
        sta VDTXT+1,y
        inz
        lda [P32],z
        sta VS1,y
        inz
        lda [P32],z
        sta VS1+1,y
        inz
        lda [P32],z
        sta VS2,y
        inz
        lda [P32],z
        sta VS2+1,y
        inz
        lda [P32],z
        sta VS3,y
        inz
        lda [P32],z
        sta VS3+1,y
        lda #0
        sta VQ,x
        sta VFLY,x
        lda #26
        jsr vp32add
        inx
        jmp .v
.vd:    ldz #0                  ; the pieces: kept where they are (8 words each: veh obj role s0 s1 s2 s3 moving)
        lda [P32],z
        sta VPCOUNT
        inz
        lda [P32],z
        beq .pc
        lda #$ff
        sta VPCOUNT
.pc:    lda #2
        jsr vp32add
        ldx #3
.pp:    lda P32,x
        sta VPTAB,x
        dex
        bpl .pp
        lda VPCOUNT             ; past them: the deeds' words
        sta T3
        lda #0
        sta T4
        ldx #4
.m:     asl T3
        rol T4
        dex
        bne .m
        lda T3
        ldx T4
        jsr vp32addw
        lda #2
        jsr vp32add
        ldx #3
.ps:    lda P32,x
        sta VSTR,x
        dex
        bpl .ps
        lda #$ff
        sta DRVV
        sta VAUTO
        lda #0
        sta VMOVING
        rts
vp32add:
        ldx #0
vp32addw:
        clc
        adc P32
        sta P32
        txa
        adc P32+1
        sta P32+1
        lda P32+2
        adc #0
        sta P32+2
        lda P32+3
        adc #0
        sta P32+3
        rts

; VP = piece X's entry (16 bytes)
piece:  stx T5
        lda T5
        sta T3
        lda #0
        sta T4
        ldy #4
.m:     asl T3
        rol T4
        dey
        bne .m
        clc
        lda VPTAB
        adc T3
        sta VP
        lda VPTAB+1
        adc T4
        sta VP+1
        lda VPTAB+2
        adc #0
        sta VP+2
        lda VPTAB+3
        adc #0
        sta VP+3
        ldx T5
        rts

; VQ32 = object (T3, T4)'s record
objrec: ldy #4
.m:     asl T3
        rol T4
        dey
        bne .m
        clc
        lda OBJS
        adc T3
        sta VQ32
        lda OBJS+1
        adc T4
        sta VQ32+1
        lda OBJS+2
        adc #0
        sta VQ32+2
        lda OBJS+3
        sta VQ32+3
        rts

; ---- Use on a piece ----
vehuse: jsr vinit
        sec                     ; the object's number: (DROPREC - OBJS) / 16
        lda DROPREC
        sbc OBJS
        sta T3
        lda DROPREC+1
        sbc OBJS+1
        sta T4
        lda DROPREC+2
        sbc OBJS+2
        ldx #4
.d:     lsr a
        ror T4
        ror T3
        dex
        bne .d
        lda T3
        sta VOBJ
        lda T4
        sta VOBJ+1
        ldx #0
.l:     cpx VPCOUNT
        beq .no
        jsr piece
        ldz #2
        lda [VP],z
        cmp VOBJ
        bne .n
        inz
        lda [VP],z
        cmp VOBJ+1
        beq .got
.n:     inx
        bra .l
.no:    clc
        rts
.got:   lda #0
        sta VSEAT
        ldz #4                  ; role: 1 the driver's seat, 2 the controls
        lda [VP],z
        cmp #1
        bne .nseat
        inc VSEAT
        bra .ctl
.nseat: cmp #2
        bne .no
.ctl:   ldz #0
        lda [VP],z
        sta VCUR
        cmp DRVV
        bne .take
        jsr newline
        jsr vehrelease          ; its controls again: let go
        sec
        rts
.take:  tax
        lda VMAP,x
        cmp CURMAP
        bne .no
        jsr newline
        txa
        asl a
        tay
        lda VDEED+1,y           ; a deed needed: someone carries it
        cmp #$ff
        beq .ok
        jsr hasdeed
        bcs .ok
        lda VCUR
        asl a
        tay
        lda VDTXT,y
        ldx VDTXT+1,y
        jsr saydeed
        jsr promptline
        sec
        rts
.ok:    lda VSEAT
        beq .tk
        ldx #3                  ; sat in its seat
.sc:    lda DROPREC,x
        sta VQ32,x
        dex
        bpl .sc
        ldz #0
        lda [VQ32],z
        sta PX
        ldz #2
        lda [VQ32],z
        sta PY
        jsr drawview
.tk:    jsr takecontrols
        jsr promptline
        sec
        rts

; carry set: a carried thing named as VCur's deed
hasdeed:
        lda VCUR
        asl a
        tay
        lda VDEED,y
        sta T6
        lda VDEED+1,y
        sta T7
        ldx #3
.p:     lda OBJS,x
        sta VQ32,x
        dex
        bpl .p
        lda OBJN
        sta VCNT
        lda OBJN+1
        sta VCNT+1
.l:     lda VCNT
        ora VCNT+1
        beq .no
        ldz #6
        lda [VQ32],z
        and #$60
        cmp #$40                ; carried, not gone
        bne .n
        ldz #8
        lda [VQ32],z
        cmp T6
        bne .n
        inz
        lda [VQ32],z
        cmp T7
        bne .n
        sec
        rts
.n:     jsr vq16
        jmp .l
.no:    clc
        rts
vq16:   clc
        lda VQ32
        adc #16
        sta VQ32
        bcc .d
        inc VQ32+1
        bne .d
        inc VQ32+2
.d:     lda VCNT
        bne .d1
        dec VCNT+1
.d1:    dec VCNT
        rts

; the controls of VCUR: driven now (a flier goes up), its start sound
takecontrols:
        jsr tcquiet
        lda VCUR
        asl a
        tay
        lda VS1,y
        ldx VS1+1,y
        jsr sound
        lda #<STAKE
        ldx #>STAKE
        jmp vsay
tcquiet:
        lda VCUR
        sta DRVV
        lda #0
        sta VMOVING
        ldx VCUR
        lda VMOVE,x
        cmp #2
        bne .o
        lda #1
        sta VFLY,x
.o:     rts

; lets go of the controls (a flier comes down if it can; if not it stays up and the controls are kept)
vehrelease:
        lda DRVV
        cmp #$ff
        beq .o
        sta VCUR
        tax
        lda VFLY,x
        beq .let
        jsr oktoland
        bcs .down
        lda #<SNOLAND
        ldx #>SNOLAND
        jsr vsay
        jmp promptline
.down:  ldx VCUR
        lda #0
        sta VFLY,x
.let:   jsr vstopmoving
        lda #$ff
        sta DRVV
        lda #<SLET
        ldx #>SLET
        jsr vsay
        jmp promptline
.o:     rts
vrelquiet:
        lda DRVV
        cmp #$ff
        beq .o
        sta VCUR
        tax
        lda VFLY,x
        beq .let
        jsr oktoland
        bcc .let                ; (nowhere to land: it stays up)
        ldx VCUR
        lda #0
        sta VFLY,x
.let:   jsr vstopmoving
        lda #$ff
        sta DRVV
.o:     rts

; words of mine (A/X: a string in bank 0)
vsay:   sta TP32
        stx TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jmp saytext
; the deed's words (A/X: their place in the vehicles' words)
saydeed:
        clc
        adc VSTR
        sta TP32
        txa
        adc VSTR+1
        sta TP32+1
        lda VSTR+2
        adc #0
        sta TP32+2
        lda VSTR+3
        adc #0
        sta TP32+3
        jmp saytext

; sound A/X ($FFFF none) once; SLOOPQ: looping
sound:  cpx #$ff
        beq .o
        sta SREQ
        stx SREQ+1
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #24
        jmp ovcall
.o:     rts
soundstop:
        sta SREQ
        stx SREQ+1
        lda #<(OV+21)
        sta OVTGT
        lda #>(OV+21)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #24
        jmp ovcall

; ---- driving: an arrow (FACING 0 south 1 north 2 east 3 west; NX, NY that cell) ----
vehkey: jsr vinit
        ldx FACING
        lda FACQ,x
        sta VWANT
        sec
        lda NX
        sbc PX
        sta VDX
        sec
        lda NY
        sbc PY
        sta VDY
        lda DRVV
        sta VCUR
        tax
        lda VMAP,x
        cmp CURMAP
        beq .here
        lda #$ff                ; (another map: not driving)
        sta DRVV
        rts
.here:  sec                     ; its speed: a cell every so many frames
        lda FRAMES
        sbc VLASTT
        sta T3
        lda FRAMES+1
        sbc VLASTT+1
        bne .go
        lda T3
        cmp VTK,x
        bcs .go
        rts
.go:    lda FRAMES
        sta VLASTT
        lda FRAMES+1
        sta VLASTT+1
        lda VQ,x
        cmp VWANT
        beq .step
        lda VWANT               ; quarters to turn clockwise
        sec
        sbc VQ,x
        and #3
        sta VQS
        jsr vehturn
        bcs .o
        lda #<SNOTURN
        ldx #>SNOTURN
        jsr vsay
        jmp promptline
.step:  jsr vehstep
.o:     rts

; carry set if VCX, VCY is inside VCur's footprint now
infoot: ldx VCUR
        sec
        lda VCX
        sbc VL,x
        cmp VW,x
        bcs .no
        sec
        lda VCY
        sbc VT,x
        cmp VD,x
        bcs .no
        sec
        rts
.no:    clc
        rts

; A = the ground's flags at VCX, VCY (bit 0 walkable, bit 1 water); carry clear: off the map
groundat:
        lda MAPW+1
        bne .x
        lda VCX
        cmp MAPW
        bcs .no
.x:     lda MAPH+1
        bne .y
        lda VCY
        cmp MAPH
        bcs .no
.y:     lda VCX
        sta MX
        lda VCY
        sta MY
        jsr cellat
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta VQ32
        lda TFLAGS+1
        adc T4
        sta VQ32+1
        lda TFLAGS+2
        adc #0
        sta VQ32+2
        lda TFLAGS+3
        sta VQ32+3
        ldz #0
        lda [VQ32],z
        sec
        rts
.no:    clc
        rts

; carry set if VCur can cover the footprint NL, NT, NW, ND: its ground suits it (not while flying), and nothing that isn't
; aboard (a solid thing, someone) is in the cells it comes onto
vehcheck:
        ldx VCUR
        lda VFLY,x
        beq .g
        sec
        rts
.g:     lda VMOVE,x
        sta VKIND
        lda NT
        sta VCY
.r:     lda NL
        sta VCX
.c:     jsr groundat
        bcc .no
        and #3
        ldx VKIND
        cpx #1
        beq .sea
        cmp #1                  ; land: walkable, not water
        bne .no
        bra .t
.sea:   and #2                  ; sea: water
        beq .no
.t:     jsr infoot              ; outside where it is: nothing in the way
        bcs .n
        lda VCX
        sta NX
        lda VCY
        sta NY
        jsr solidat
        bcs .no
.n:     inc VCX
        sec
        lda VCX
        sbc NL
        cmp NW
        bcc .c
        inc VCY
        sec
        lda VCY
        sbc NT
        cmp ND
        bcc .r
        sec
        rts
.no:    clc
        rts

; a cell on (VDX, VDY): everything aboard with it; carry clear - blocked
vehstep:
        ldx VCUR
        clc
        lda VL,x
        adc VDX
        sta NL
        clc
        lda VT,x
        adc VDY
        sta NT
        lda VW,x
        sta NW
        lda VD,x
        sta ND
        jsr vehcheck
        bcs .ok
        rts
.ok:    lda #0
        sta VTURNQ
        jsr moveaboard
        ldx VCUR
        lda NL
        sta VL,x
        lda NT
        sta VT,x
        jsr rolling
        jsr drawview
        sec
        rts

; VQS quarter turns clockwise round its middle, if there's room; carry clear - no room
vehturn:
        ldx VCUR
        lda VL,x                ; the middle, doubled
        asl a
        clc
        adc VW,x
        sta VC2X
        lda VT,x
        asl a
        clc
        adc VD,x
        sta VC2Y
        lda VQS
        and #1
        beq .same
        lda VD,x
        sta NW
        lda VW,x
        sta ND
        bra .lt
.same:  lda VW,x
        sta NW
        lda VD,x
        sta ND
.lt:    sec
        lda VC2X
        sbc NW
        lsr a
        sta NL
        sec
        lda VC2Y
        sbc ND
        lsr a
        sta NT
        jsr vehcheck
        bcs .ok
        rts
.ok:    lda VQS
        sta VTURNQ
        jsr moveaboard
        ldx VCUR
        lda NL
        sta VL,x
        lda NT
        sta VT,x
        lda NW
        sta VW,x
        lda ND
        sta VD,x
        lda VQ,x
        clc
        adc VQS
        and #3
        sta VQ,x
        jsr piecelooks
        jsr drawview
        sec
        rts

; moves (VTURNQ 0: by VDX, VDY) or turns everything in the footprint: things, characters, members, the Avatar
moveaboard:
        ldx #3
.p:     lda OBJS,x
        sta VQ32,x
        dex
        bpl .p
        lda OBJN
        sta VCNT
        lda OBJN+1
        sta VCNT+1
.ol:    lda VCNT
        ora VCNT+1
        beq .chars
        ldz #6
        lda [VQ32],z
        and #$60
        bne .on
        inz
        lda [VQ32],z
        and #$f1
        cmp CURBITS
        bne .on
        jsr moverec
.on:    jsr vq16
        jmp .ol
.chars: ldx #3
.p2:    lda CHRS,x
        sta VQ32,x
        dex
        bpl .p2
        lda CHRN
        sta VCNT
        lda CHRN+1
        sta VCNT+1
.cl:    lda VCNT
        ora VCNT+1
        beq .mem
        ldz #6
        lda [VQ32],z
        and #4
        bne .cn
        jsr moverec
.cn:    lda #64
        jsr vq64
        jmp .cl
.mem:   ldx #3
.p3:    lda PARTYP,x
        sta VQ32,x
        dex
        bpl .p3
        lda PARTYN
        sta VCNT
        lda #0
        sta VCNT+1
.ml:    lda VCNT
        beq .av
        jsr moverec
        jsr vq64
        jmp .ml
.av:    lda PX                  ; the Avatar
        sta VCX
        lda PY
        sta VCY
        jsr infoot
        bcc .o
        jsr newplace
        lda VCX
        sta PX
        lda VCY
        sta PY
.o:     rts
; the record at VQ32 (x +0, y +2): moved when in the footprint
moverec:
        ldz #0
        lda [VQ32],z
        sta VCX
        ldz #2
        lda [VQ32],z
        sta VCY
        jsr infoot
        bcc .o
        jsr newplace
        ldz #0
        lda VCX
        sta [VQ32],z
        ldz #2
        lda VCY
        sta [VQ32],z
.o:     rts
vq64:   clc
        lda VQ32
        adc #64
        sta VQ32
        bcc .d
        inc VQ32+1
        bne .d
        inc VQ32+2
.d:     lda VCNT
        bne .d1
        dec VCNT+1
.d1:    dec VCNT
        rts

; VCX, VCY moved or turned (round the doubled middle VC2X, VC2Y, into the footprint NL, NT, NW, ND)
newplace:
        lda VTURNQ
        bne .turn
        clc
        lda VCX
        adc VDX
        sta VCX
        clc
        lda VCY
        adc VDY
        sta VCY
        rts
.turn:  lda VCX                 ; relative to the middle, doubled (signed bytes)
        asl a
        clc
        adc #1
        sec
        sbc VC2X
        sta VRX
        lda VCY
        asl a
        clc
        adc #1
        sec
        sbc VC2Y
        sta VRY
        lda VTURNQ
        cmp #1
        bne .q2
        lda #0                  ; a quarter right: (x, y) -> (-y, x)
        sec
        sbc VRY
        ldx VRX
        bra .set
.q2:    cmp #2
        bne .q3
        lda #0
        sec
        sbc VRY
        tax
        lda #0
        sec
        sbc VRX
        bra .set
.q3:    lda #0                  ; a quarter left: (x, y) -> (y, -x)
        sec
        sbc VRX
        tax
        lda VRY
.set:   stx VRY
        clc
        adc VC2X
        sec
        sbc #1
        lsr a
        sta VCX
        clc
        lda VRY
        adc VC2Y
        sec
        sbc #1
        lsr a
        sta VCY
        sec                     ; kept inside the new footprint
        lda VCX
        sbc NL
        bcs .x1
        lda NL
        sta VCX
        bra .y
.x1:    cmp NW
        bcc .y
        clc
        lda NL
        adc NW
        sec
        sbc #1
        sta VCX
.y:     sec
        lda VCY
        sbc NT
        bcs .y1
        lda NT
        sta VCY
        rts
.y1:    cmp ND
        bcc .o
        clc
        lda NT
        adc ND
        sec
        sbc #1
        sta VCY
.o:     rts

; VCur's pieces: their looks for the way it faces now (wheels rolling: their moving look)
piecelooks:
        ldx VCUR
        lda VQ,x
        asl a
        clc
        adc #6
        sta VQ2                 ; (its look's place in the entry: 6 + quarter x 2)
        ldx #0
.l:     cpx VPCOUNT
        beq .o
        jsr piece
        ldz #0
        lda [VP],z
        cmp VCUR
        bne .n
        ldz #2                  ; its object
        lda [VP],z
        sta T3
        inz
        lda [VP],z
        sta T4
        jsr objrec
        ldz VQ2
        lda [VP],z
        sta T6
        inz
        lda [VP],z
        sta T7
        lda VMOVING             ; a wheel rolling: its moving look
        beq .put
        ldz #4
        lda [VP],z
        cmp #3
        bne .put
        ldz #15
        lda [VP],z
        cmp #$ff
        beq .put
        ldz #14
        lda [VP],z
        sta T6
        inz
        lda [VP],z
        sta T7
.put:   ldz #4
        lda T6
        sta [VQ32],z
        inz
        lda T7
        sta [VQ32],z
.n:     inx
        bra .l
.o:     rts

; rolling: the wheels' moving look and the moving sound (looping)
rolling:
        lda VMOVING
        bne .o
        lda #1
        sta VMOVING
        jsr piecelooks
        lda VCUR
        sta VSNDV
        asl a
        tay
        lda #1
        sta SREQL
        lda VS2,y
        ldx VS2+1,y
        jsr sound
        lda #0
        sta SREQL
.o:     rts

; stopped: the wheels still, the moving sound off, the stop sound
vstopmoving:
        lda VMOVING
        beq .o
        lda #0
        sta VMOVING
        jsr piecelooks
        lda VCUR
        asl a
        tay
        lda VS2,y
        ldx VS2+1,y
        jsr soundstop
        lda VCUR
        asl a
        tay
        lda VS3,y
        ldx VS3+1,y
        jmp sound
.o:     rts

; carry set if the flier VCur can come down: every cell under it walkable ground, not water
oktoland:
        ldx VCUR
        lda VL,x
        sta NL
        lda VT,x
        sta NT
        lda VW,x
        sta NW
        lda VD,x
        sta ND
        lda NT
        sta VCY
.r:     lda NL
        sta VCX
.c:     jsr groundat
        bcc .no
        and #3
        cmp #1
        bne .no
        inc VCX
        sec
        lda VCX
        sbc NL
        cmp NW
        bcc .c
        inc VCY
        sec
        lda VCY
        sbc NT
        cmp ND
        bcc .r
        sec
        rts
.no:    clc
        rts

; ---- each 7 frames: stopped rolling, travelling by itself ----
vehrun: jsr vinit
        lda VMOVING             ; half a second without a cell: stopped
        beq .auto
        sec
        lda FRAMES
        sbc VLASTT
        sta T3
        lda FRAMES+1
        sbc VLASTT+1
        bne .st
        lda T3
        cmp #25
        bcc .auto
.st:    lda VSNDV
        sta VCUR
        jsr vstopmoving
        jsr drawview
.auto:  lda VAUTO
        cmp #$ff
        bne .a
        rts
.a:     sta VCUR
        tax
        lda VMAP,x
        cmp CURMAP
        beq .m
        lda #$ff                ; (another map: it stops)
        sta VAUTO
        rts
.m:     sec
        lda FRAMES
        sbc VLASTT
        sta T3
        lda FRAMES+1
        sbc VLASTT+1
        bne .s
        lda T3
        cmp VTK,x
        bcs .s
        rts
.s:     lda FRAMES
        sta VLASTT
        lda FRAMES+1
        sta VLASTT+1
        lda VW,x                ; its middle
        lsr a
        clc
        adc VL,x
        sta VCX
        lda VD,x
        lsr a
        clc
        adc VT,x
        sta VCY
        lda #0
        sta VDX
        sta VDY
        sec                     ; the longer way first, a side at a time
        lda VTX
        sbc VCX
        sta VRX
        jsr absa
        sta VT0
        sec
        lda VTY
        sbc VCY
        sta VRY
        jsr absa
        ora VT0
        bne .on
        lda #$ff                ; there: a flier comes down if it can
        sta VAUTO
        ldx VCUR
        lda VFLY,x
        beq .arr
        lda DRVV
        cmp VCUR
        beq .arr
        jsr oktoland
        bcc .arr
        ldx VCUR
        lda #0
        sta VFLY,x
.arr:   jmp vstopmoving
.on:    lda VRY
        jsr absa
        cmp VT0
        bcs .ydir
        lda VRX
        jsr signa
        sta VDX
        bra .dir
.ydir:  lda VRY
        jsr signa
        sta VDY
.dir:   lda VDY                 ; the way: south 0, west 1, north 2, east 3 (quarters)
        beq .h
        bmi .n
        lda #0
        bra .w
.n:     lda #2
        bra .w
.h:     lda VDX
        bmi .wst
        lda #3
        bra .w
.wst:   lda #1
.w:     sta VWANT
        ldx VCUR
        lda VQ,x
        cmp VWANT
        beq .step
        lda VWANT
        sec
        sbc VQ,x
        and #3
        sta VQS
        jsr vehturn
        bcs .o
        bra .stop
.step:  jsr vehstep
        bcs .o
.stop:  lda #$ff                ; blocked: it stops
        sta VAUTO
        jmp vstopmoving
.o:     rts
absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts
signa:  cmp #0
        beq .o
        bmi .m
        lda #1
        rts
.m:     lda #$ff
.o:     rts

; VCUR = the copy of vehicle (template) VTPLW on this map nearest the Avatar; carry clear if none
nearestveh:
        lda #$ff
        sta VCUR
        sta VBEST
        ldx #0
.l:     cpx VCOUNT
        beq .d
        lda VTPL,x
        cmp VTPLW
        bne .n
        lda VTPLH,x
        cmp VTPLW+1
        bne .n
        lda VMAP,x
        cmp CURMAP
        bne .n
        sec
        lda VL,x
        sbc PX
        jsr absa
        sta VRX
        sec
        lda VT,x
        sbc PY
        jsr absa
        clc
        adc VRX
        cmp VBEST
        bcs .n
        sta VBEST
        stx VCUR
.n:     inx
        bra .l
.d:     lda VCUR
        cmp #$ff
        beq .no
        sec
        rts
.no:    clc
        rts

; ---- op 37 VEHICLE sub (0 drive, 1 stop, 2 speed formula, 3 travel x y) u16 template ... ----
t_veh:  jsr vinit
        ldz #1
        lda [TALKW],z
        sta VSUB
        ldz #2
        jsr tword
        sta VTPLW
        stx VTPLW+1
        lda VSUB
        cmp #1
        bne .n1
        jsr vrelquiet           ; stop driving
        lda #4
        jmp .next
.n1:    jsr nearestveh
        bcs .got
        lda VSUB                ; none here: past it
        cmp #2
        bne .n3
        ldz #4
        jsr evalexpr
        tza
        jmp .next
.n3:    cmp #3
        bne .n0
        lda #8
        jmp .next
.n0:    lda #4
        jmp .next
.got:   lda VSUB
        bne .sp
        jsr tcquiet             ; drive
        lda #4
        jmp .next
.sp:    cmp #2
        bne .tr
        ldz #4                  ; speed: cells a second (0: its own)
        jsr evalexpr
        stz VZ
        lda EXV+1
        bmi .own
        bne .fast
        lda EXV
        beq .own
        sta T5                  ; 60 / it (ticks a cell; at least 1)
        lda #60
        ldx #0
.dv:    cmp T5
        bcc .dd
        sbc T5
        inx
        bra .dv
.dd:    txa
        bne .t
.fast:  lda #1
.t:     ldx VCUR
        sta VTK,x
        lda VZ
        jmp .next
.own:   ldx VCUR
        lda VOWNTK,x
        sta VTK,x
        lda VZ
        jmp .next
.tr:    ldz #4                  ; travel to x, y
        lda [TALKW],z
        sta VTX
        ldz #6
        lda [TALKW],z
        sta VTY
        lda VCUR
        sta VAUTO
        tax
        lda VTPL,x
        sta VAUTOT
        lda VTPLH,x
        sta VAUTOT+1
        lda VMOVE,x
        cmp #2
        bne .rt
        lda #1
        sta VFLY,x
.rt:    lda #8
.next:  jsr tpcadd
        jmp runtalk

FACQ:   .byte 0,2,3,1           ; the arrows' facings (south, north, east, west) as quarters from south, clockwise
STAKE:  .text "Thou hast the controls."
        .byte 0
SLET:   .text "Thou dost let go of the controls."
        .byte 0
SNOLAND: .text "There is nowhere to land here."
        .byte 0
SNOTURN: .text "There is no room to turn."
        .byte 0
VREADY: .byte 0
VCOUNT: .byte 0
VPCOUNT: .byte 0
VPTAB:  .fill 4
VSTR:   .fill 4
VOBJ:   .word 0
VSEAT:  .byte 0
VCUR:   .byte 0
VSNDV:  .byte 0
VLASTT: .word 0
VWANT:  .byte 0
VQS:    .byte 0
VQ2:    .byte 0
VTURNQ: .byte 0
VDX:    .byte 0
VDY:    .byte 0
VCX:    .byte 0
VCY:    .byte 0
VC2X:   .byte 0
VC2Y:   .byte 0
VRX:    .byte 0
VRY:    .byte 0
NL:     .byte 0
NT:     .byte 0
NW:     .byte 0
ND:     .byte 0
VKIND:  .byte 0
VCNT:   .word 0
VT0:    .byte 0
VTX:    .byte 0
VTY:    .byte 0
VBEST:  .byte 0
VSUB:   .byte 0
VTPLW:  .word 0
VZ:     .byte 0
VMAP:   .fill VMAX
VTPL:   .fill VMAX
VTPLH:  .fill VMAX
VL:     .fill VMAX
VT:     .fill VMAX
VW:     .fill VMAX
VD:     .fill VMAX
VMOVE:  .fill VMAX
VTK:    .fill VMAX
VOWNTK: .fill VMAX
VQ:     .fill VMAX
VFLY:   .fill VMAX
VDEED:  .fill VMAX*2
VDTXT:  .fill VMAX*2
VS1:    .fill VMAX*2
VS2:    .fill VMAX*2
VS3:    .fill VMAX*2
