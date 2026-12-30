; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 60: the rest of the Advanced If game conditions (b1115 - the parity
; clean-up), the IIgs's gcmore.s (Windows' TestWorldCondition / .Conditions.cs): formula op 36 GAME, kinds 11-17 - overlay 4
; passes them on (A = the kind - 11). The formula's bytes read with exbyte; the truth / number pushed (m65expr.s).
;  11 In The Party   map, place, n      12 Character Is  map, place, what (0 knocked out, 1 in combat, 2 dead, 3 controlled, bits)
;  13 Enemy Nearby   map, place, cells  14 Objects In An Area  map, place, name, cells, lit only: pushes how many
;  15 Item Charges   map, place, name, a new one's, op, value   16 Weight On  name, flat, op, value (tenths)
;  17 It Has A Thing On It  name ($FFFF any)
        jmp gmgo                ; +0 kind A (0-6)

gmgo:   asl a
        tax
        lda GMJ,x
        sta .j+1
        lda GMJ+1,x
        sta .j+2
.j:     jmp $ffff
GMJ:    .word gminparty, gmstate, gmenemy, gmarea, gmcharges, gmweight, gmthingon

gmtrue: lda #1
        ldx #0
        bra gmpush
gmfalse:
        lda #0
        tax
gmpush: sta EXA
        stx EXA+1
        lda #0
        sta PTAG
        jmp push
gmword: jsr exbyte
        pha
        jsr exbyte
        tax
        pla
        rts
gmwho:  jsr gmword
        sta JMAP
        stx JMAP+1
        jsr gmword
        sta JIDX
        stx JIDX+1
        rts

; ---- 11 ----
gminparty:
        jsr gmwho
        jsr gmword
        sta GMN
        lda JMAP                ; anyone: at least n members (the Avatar not counted)
        cmp #$fe
        bne .one
        lda JMAP+1
        cmp #$ff
        bne .one
        lda GMN
        bne .n1
        lda #1
.n1:    cmp PARTYN
        beq .yes
        bcc .yes
        jmp gmfalse
.one:   jsr whorec
        bcs .no
        jsr wpinparty
        bcs .yes
.no:    jmp gmfalse
.yes:   jmp gmtrue

; carry set if WP is the Avatar or a member (PARTYT: 8 x 64)
wpinparty:
        jsr wpisav
        bcs .o
        sec
        lda WP
        sbc PARTYP
        sta T3
        lda WP+1
        sbc PARTYP+1
        sta T4
        lda WP+2
        sbc PARTYP+2
        bne .no
        lda T4
        cmp #2                  ; (under 512)
        bcs .no
        sec
.o:     rts
.no:    clc
        rts

; ---- 12 ----
gmstate:
        jsr gmwho
        jsr gmword
        sta GMN
        stx GMN+1
        jsr whorec
        lbcs .no
        jsr wpisav
        bcc .chr
        lda GMN+1               ; the Avatar
        bne .ail
        lda GMN
        bne .a1
        lda AVDOWN
        beq .no
        lda AVDEAD
        bne .no
        bra .yes
.a1:    cmp #1
        bne .a2
        lda COMBATON
        bne .yes
        bra .no
.a2:    cmp #2
        bne .a3
        lda AVDEAD
        bne .yes
        bra .no
.a3:    cmp #3
        beq .yes
        bra .ail
.chr:   lda GMN+1
        bne .ail
        lda GMN
        bne .c1
        ldz #6                  ; knocked out (32), not dead
        lda [WP],z
        and #32+4
        cmp #32
        beq .yes
        bra .no
.c1:    cmp #1                  ; in combat: after the party (senses - overlay 12's hostile chase)
        bne .c2
        jsr gmaware
        bcs .yes
        bra .no
.c2:    cmp #2
        bne .c3
        ldz #6
        lda [WP],z
        and #4
        bne .yes
        bra .no
.c3:    cmp #3
        beq .no
.ail:   lda GMN+1           ; (bits past the first 8: none on this machine)
        bne .no
        lda #<(OV+21)           ; its ailments (overlay 20 +21: A / X the bits)
        sta OVTGT
        lda #>(OV+21)
        sta OVTGT+1
        lda #20
        jsr ovcall
        and GMN
        bne .yes
.no:    jmp gmfalse
.yes:   jmp gmtrue
; carry set if WP (a hostile character) is after the party: within 8 of the nearest (overlay 12 hostile), or marked aware
gmaware:
        ldz #6
        lda [WP],z
        and #2
        beq .no
        lda #8
        sta GMN
        jsr gmwhoxy
        jsr gmpartynear
        rts
.no:    clc
        rts

; ---- 13 ----
gmenemy:
        jsr gmwho
        jsr gmword
        bne .c
        lda #1
.c:     sta GMN
        jsr whorec
        lbcs .no
        jsr wpisav
        bcc .chr
        lda AVDEAD
        bne .no
        bra .party
.chr:   ldz #6
        lda [WP],z
        and #4
        bne .no
        jsr wpinparty           ; a member: the hostile ones near
        bcs .party
        ldz #6                  ; hostile: the party near
        lda [WP],z
        and #2
        beq .party
        jsr gmwhoxy
        jsr gmpartynear
        bcs .yes
        bra .no
.party: jsr gmwhoxy             ; a living hostile character near
        ldx #3
.p:     lda CHRS,x
        sta S32,x
        dex
        bpl .p
        lda CHRN
        sta GMK
        lda CHRN+1
        sta GMK+1
.f:     lda GMK
        ora GMK+1
        beq .no
        ldz #6
        lda [S32],z
        and #4+2
        cmp #2
        bne .fn
        ldz #0
        lda [S32],z
        tax
        ldz #2
        lda [S32],z
        tay
        txa
        jsr gmnear
        bcs .yes
.fn:    clc
        lda S32
        adc #64
        sta S32
        bcc .f2
        inc S32+1
        bne .f2
        inc S32+2
.f2:    lda GMK
        bne .f3
        dec GMK+1
.f3:    dec GMK
        bra .f
.no:    jmp gmfalse
.yes:   jmp gmtrue
; GMX, GMY = WP's square
gmwhoxy:
        ldz #0
        lda [WP],z
        sta GMX
        ldz #2
        lda [WP],z
        sta GMY
        rts
; A = x, Y = y: carry set if within GMN of (GMX, GMY) - the larger of the two distances
gmnear: sec
        sbc GMX
        bcs .x
        eor #$ff
        adc #1
.x:     cmp GMN
        beq .y
        bcs .no
.y:     tya
        sec
        sbc GMY
        bcs .y2
        eor #$ff
        adc #1
.y2:    cmp GMN
        beq .ok
        bcs .no
.ok:    sec
        rts
.no:    clc
        rts
; carry set if the Avatar or a living member is within GMN of (GMX, GMY)
gmpartynear:
        lda PX
        ldy PY
        jsr gmnear
        bcs .o
        ldx #3
.p:     lda PARTYP,x
        sta S32,x
        dex
        bpl .p
        lda PARTYN
        sta GMK
.m:     lda GMK
        beq .no
        ldz #6
        lda [S32],z
        and #4
        bne .mn
        ldz #0
        lda [S32],z
        tax
        ldz #2
        lda [S32],z
        tay
        txa
        jsr gmnear
        bcs .o
.mn:    clc
        lda S32
        adc #64
        sta S32
        bcc .m2
        inc S32+1
        bne .m2
        inc S32+2
.m2:    dec GMK
        bra .m
.no:    clc
.o:     rts

; ---- objects ----
gobj0:  ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta GMK
        lda OBJN+1
        sta GMK+1
        lda #0
        sta GMI
        sta GMI+1
        rts
gobjn:  clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda GMK
        bne .d
        dec GMK+1
.d:     dec GMK
        inc GMI
        bne .e
        inc GMI+1
.e:     rts
; carry set if Q32 lies on this map (not carried, gone or inside)
ghere:  ldz #6
        lda [Q32],z
        and #$60
        bne .no
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .no
        sec
        rts
.no:    clc
        rts
; carry set if Q32's name is GMNM ($FFFF: any)
gname:  lda GMNM
        and GMNM+1
        cmp #$ff
        beq .y
        ldz #8
        lda [Q32],z
        cmp GMNM
        bne .no
        inz
        lda [Q32],z
        cmp GMNM+1
        bne .no
.y:     sec
        rts
.no:    clc
        rts

; ---- 14 ----
gmarea: jsr gmwho
        jsr gmword
        sta GMNM
        stx GMNM+1
        jsr gmword
        sta GMN
        jsr gmword
        sta GMLIT
        lda #0
        sta GMC
        sta GMC+1
        jsr whorec
        bcs .d
        jsr gmwhoxy
        jsr gsaveq
        jsr gobj0
.l:     lda GMK
        ora GMK+1
        beq .dq
        jsr ghere
        bcc .n
        jsr gname
        bcc .n
        lda GMLIT               ; lit ones only: a light, lit (look.s IsLight + $0100)
        beq .al
        jsr glit
        bcc .n
.al:    ldz #0
        lda [Q32],z
        tax
        ldz #2
        lda [Q32],z
        tay
        txa
        jsr gmnear
        bcc .n
        jsr qtyof               ; a stack: all of it
        clc
        adc GMC
        sta GMC
        txa
        adc GMC+1
        sta GMC+1
.n:     jsr gobjn
        bra .l
.dq:    jsr grestq
.d:     lda GMC
        ldx GMC+1
        jmp gmpush
; carry set if Q32 is a lit light: Other below $FFFC, $Fxxx, not $0E00, $0100 set
glit:   ldz #11
        lda [Q32],z
        cmp #$ff
        bne .h
        dez
        lda [Q32],z
        cmp #$fc
        bcs .no
        inz
        lda [Q32],z
.h:     and #$f0
        cmp #$f0
        bne .no
        lda [Q32],z
        and #$0e
        bne .no
        lda [Q32],z
        and #$01
        beq .no
        sec
        rts
.no:    clc
        rts
; Q32 and the count (GMK, GMI) kept / back
gsavek: ldx #3
.c:     lda Q32,x
        sta GMH,x
        dex
        bpl .c
        lda GMK
        sta GMKS
        lda GMK+1
        sta GMKS+1
        lda GMI
        sta GMKS+2
        lda GMI+1
        sta GMKS+3
        rts
grestk: ldx #3
.c:     lda GMH,x
        sta Q32,x
        dex
        bpl .c
        lda GMKS
        sta GMK
        lda GMKS+1
        sta GMK+1
        lda GMKS+2
        sta GMI
        lda GMKS+3
        sta GMI+1
        rts
gsaveq: ldx #3
.c:     lda Q32,x
        sta GMSQ,x
        dex
        bpl .c
        rts
grestq: ldx #3
.c:     lda GMSQ,x
        sta Q32,x
        dex
        bpl .c
        rts

; ---- 15 ----
gmcharges:
        jsr gmwho
        jsr gmword
        sta GMNM
        stx GMNM+1
        jsr gmword
        sta GMDEF
        stx GMDEF+1
        jsr exbyte
        sta GMOP
        jsr exbyte
        jsr gmword
        sta GMV
        stx GMV+1
        jsr whorec
        bcs .none
        lda #$ff                ; the owner code: $FFFF the Avatar, else the character's
        sta GMOW
        sta GMOW+1
        jsr wpisav
        bcs .ow
        lda JMAP
        and JMAP+1
        cmp #$ff
        beq .ow
        jsr gowncode
.ow:    jsr gsaveq
        jsr gobj0
.l:     lda GMK
        ora GMK+1
        beq .nq
        jsr gname
        bcc .n
        jsr gowned
        bcc .n
        jsr chargeof            ; its charges left (CHGOBJ / CHGLEFT - items.s ChargeGet)
        jsr gcmp
        php
        jsr grestq
        plp
        bcc .none
        jmp gmtrue
.n:     jsr gobjn
        bra .l
.nq:    jsr grestq
.none:  jmp gmfalse
; GMOW = JMAP / JIDX's owner code ($8000 | map x 64 | place)
gowncode:
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta GMOW
        lda JMAP
        lsr a
        lsr a
        ora #$80
        sta GMOW+1
        rts
; A / X = the charges left of object GMI (a new one's GMDEF when not counted yet)
chargeof:
        ldx #0
.l:     cpx CHGN
        bcs .new
        txa
        asl a
        tay
        lda CHGOBJ,y
        cmp GMI
        bne .n
        lda CHGOBJ+1,y
        cmp GMI+1
        bne .n
        lda CHGLEFT+1,y
        tax
        lda CHGLEFT,y
        rts
.n:     inx
        bra .l
.new:   lda GMDEF
        ldx GMDEF+1
        rts
; carry set if Q32 is carried by GMOW - or inside what they carry (up to 4 bags deep); Q32 kept
gowned: ldx #3
.c:     lda Q32,x
        sta L32,x
        dex
        bpl .c
        lda #5
        sta GMD
.u:     ldz #6
        lda [L32],z
        and #32
        bne .no
        inz
        lda [L32],z
        and #1
        beq .top
        dec GMD                 ; inside: its bag (In +14: its number)
        beq .no
        ldz #14
        lda [L32],z
        sta T3
        inz
        lda [L32],z
        sta T4
        ldx #4                  ; OBJS + number x 16
.x:     asl T3
        rol T4
        dex
        bne .x
        clc
        lda OBJS
        adc T3
        sta L32
        lda OBJS+1
        adc T4
        sta L32+1
        lda OBJS+2
        adc #0
        sta L32+2
        lda OBJS+3
        sta L32+3
        bra .u
.top:   ldz #6
        lda [L32],z
        and #64
        beq .no
        ldz #14
        lda [L32],z
        cmp GMOW
        bne .no
        inz
        lda [L32],z
        cmp GMOW+1
        bne .no
        sec
        rts
.no:    clc
        rts
; carry set if A / X (unsigned) compares to GMV by GMOP (0 =, 1 !=, 2 >, 3 >=, 4 <, 5 <=)
gcmp:   cpx GMV+1
        bne .ne
        cmp GMV
        beq .eq
.ne:    bcc .lt
        lda GMOP                ; greater
        cmp #1
        beq .y
        cmp #2
        beq .y
        cmp #3
        beq .y
        bra .n
.eq:    lda GMOP
        cmp #0
        beq .y
        cmp #3
        beq .y
        cmp #5
        beq .y
        bra .n
.lt:    lda GMOP
        cmp #1
        beq .y
        cmp #4
        beq .y
        cmp #5
        beq .y
.n:     clc
        rts
.y:     sec
        rts

; ---- 16 ----
gmweight:
        jsr gmword
        sta GMNM
        stx GMNM+1
        jsr gmword
        sta GMFLAT
        jsr exbyte
        sta GMOP
        jsr exbyte
        jsr gmword
        sta GMV
        stx GMV+1
        lda #0
        sta GMHIT
        jsr gsaveq
        jsr gobj0
.l:     lda GMK
        ora GMK+1
        beq .d
        jsr ghere
        bcc .n
        jsr gname
        bcc .n
        lda #0                  ; (neither flat nor elevating: nothing rests on it - 0, as Windows)
        tax
        ldy GMFLAT
        beq .w0
        jsr gweighcell
.w0:    jsr gcmp
        bcc .n
        lda #1
        sta GMHIT
.n:     jsr gobjn
        bra .l
.d:     jsr grestq
        lda GMHIT
        beq .f
        jmp gmtrue
.f:     jmp gmfalse
; A / X = the weight (tenths) on Q32's square of this map but Q32 itself: things lying there (stacks whole), who stands there
gweighcell:
        ldz #0
        lda [Q32],z
        sta GMX
        ldz #2
        lda [Q32],z
        sta GMY
        jsr gsavek
        lda #0
        sta GMW
        sta GMW+1
        jsr gobj0
.l:     lda GMK
        ora GMK+1
        beq .c
        lda Q32
        cmp GMH
        bne .t
        lda Q32+1
        cmp GMH+1
        bne .t
        lda Q32+2
        cmp GMH+2
        beq .n
.t:     jsr ghere
        bcc .n
        ldz #0
        lda [Q32],z
        cmp GMX
        bne .n
        ldz #2
        lda [Q32],z
        cmp GMY
        bne .n
        ldz #8                  ; its weight x how many
        lda [Q32],z
        pha
        inz
        lda [Q32],z
        tax
        pla
        jsr gnamewt
        sta GMTW
        stx GMTW+1
        jsr qtyof
        sta GMQC
        stx GMQC+1
.m:     lda GMQC
        ora GMQC+1
        beq .n
        clc
        lda GMW
        adc GMTW
        sta GMW
        lda GMW+1
        adc GMTW+1
        sta GMW+1
        lda GMQC
        bne .m1
        dec GMQC+1
.m1:    dec GMQC
        bra .m
.n:     jsr gobjn
        lbra .l
.c:     jsr grestk
        lda PX                  ; who stands there: the Avatar, the members, the characters
        cmp GMX
        bne .mb
        lda PY
        cmp GMY
        bne .mb
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        jsr gbody
.mb:    ldx #3
.p:     lda PARTYP,x
        sta WP,x
        dex
        bpl .p
        lda PARTYN
        sta GMQN
.ml:    lda GMQN
        beq .ch
        jsr gstands
        clc
        lda WP
        adc #64
        sta WP
        bcc .m2
        inc WP+1
        bne .m2
        inc WP+2
.m2:    dec GMQN
        bra .ml
.ch:    ldx #3
.cp:    lda CHRS,x
        sta WP,x
        dex
        bpl .cp
        lda CHRN
        sta GMC
        lda CHRN+1
        sta GMC+1
.cl:    lda GMC
        ora GMC+1
        beq .o
        ldz #6
        lda [WP],z
        and #4
        bne .cn
        jsr gstands
.cn:    clc
        lda WP
        adc #64
        sta WP
        bcc .c2
        inc WP+1
        bne .c2
        inc WP+2
.c2:    lda GMC
        bne .c3
        dec GMC+1
.c3:    dec GMC
        bra .cl
.o:     lda GMW
        ldx GMW+1
        rts
; WP on (GMX, GMY): its Body weight added
gstands:
        ldz #0
        lda [WP],z
        cmp GMX
        bne .o
        ldz #2
        lda [WP],z
        cmp GMY
        bne .o
        jmp gbody
.o:     rts
gbody:  ldz #C_NAME
        lda [WP],z
        pha
        inz
        lda [WP],z
        tax
        pla
        jsr gnamewt
        clc
        adc GMW
        sta GMW
        txa
        adc GMW+1
        sta GMW+1
        rts
; A / X = a name: A / X its weight in tenths (overlay 8 +42 - moves.s NameWt)
gnamewt:
        sta OVA
        stx NWHI
        lda #<(OV+42)
        sta OVTGT
        lda #>(OV+42)
        sta OVTGT+1
        lda #8
        jsr ovcall
        lda NWRES
        ldx NWRES+1
        rts

; ---- 17 ----
gmthingon:
        jsr gmword
        sta GMNM
        stx GMNM+1
        lda RUNISOWN            ; a thing's own event: that thing's spots (SELFREC); else any holder on this map
        beq .any
        lda SELFREC+2
        ora SELFREC+3
        beq .any
        jsr gsaveq
        ldx #3
.s:     lda SELFREC,x
        sta Q32,x
        dex
        bpl .s
        jsr spidx
        jsr grestq
        jsr ghasthing
        bcs .yes
        bra .no
.any:   jsr gsaveq
        jsr gobj0
.l:     lda GMK
        ora GMK+1
        beq .nq
        jsr ghere
        bcc .n
        jsr spidx               ; (HIX: its number)
        jsr gsavek
        jsr ghasthing
        php
        jsr grestk
        plp
        bcs .yq
.n:     jsr gobjn
        bra .l
.yq:    jsr grestq
.yes:   jmp gmtrue
.nq:    jsr grestq
.no:    jmp gmfalse
; carry set if a thing lies on holder HIX's spots (its name GMNM, $FFFF any)
ghasthing:
        jsr gobj0
.l:     lda GMK
        ora GMK+1
        beq .no
        jsr spis
        bcc .n
        jsr gname
        bcs .y
.n:     jsr gobjn
        bra .l
.y:     sec
        rts
.no:    clc
        rts

GMN:    .word 0
GMK:    .word 0
GMKS:   .fill 4
GMI:    .word 0
GMD:    .byte 0
GMX:    .byte 0
GMY:    .byte 0
GMNM:   .word 0
GMC:    .word 0
GMLIT:  .word 0
GMDEF:  .word 0
GMOP:   .byte 0
GMV:    .word 0
GMOW:   .word 0
GMFLAT: .word 0
GMHIT:  .byte 0
GMW:    .word 0
GMTW:   .word 0
GMQN:   .byte 0
GMQC:   .word 0
GMH:    .fill 4
GMSQ:   .fill 4
