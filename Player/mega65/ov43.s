; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 43: shooting and throwing (the IIgs's missile.s - Exult's ranged weapons):
; a blow on someone further than a square flies its missile across the view first - the weapon's projectile, else its ammo, else
; the thrown weapon. The Avatar: his worn weapon's entry in GAME.DAT's Weapons (name, uses - 1 ammo, 2 thrown, 3 charges - ammo
; family, missile sprite): ammo of its family (Other $C800 + family) taken from what the party carries, or a bag it carries - a
; stack one at a time (none: "Out of ammo."); a thrown weapon lands by the target; charges: one used (none left: no shot). Next to
; it a sling still needs its stones. Characters (and the members, till they carry their own things): their missile, word 23
; (+62). b1018.
        jmp shoot               ; +0 before a blow (ATKP strikes DEFP): carry set - it can't be done (no ammo, no charges)
        jmp dropfly             ; +3 a dropped thing (DROPREC) flies from the Avatar to NX, NY
SQ32  = $b0                     ; (a thing)
WE32  = $b4                     ; (GAME.DAT's Weapons)

shoot:  lda #$ff
        sta MSPR
        sta MSPR+1
        lda #0
        sta MUSES
        jsr dist
        cmp #2
        bcs .far
        jsr atkweapon           ; next to it: a sling still needs its stones
        bcc .near
        lda MUSES
        cmp #1
        beq .ammo
.near:  clc
        rts
.far:   jsr atkweapon           ; the Avatar's: its worn weapon's entry
        bcc .chr
        lda MUSES
        cmp #3                  ; charges: one used; none left - no shot
        bne .n3
        jsr usecharge
        bcc .fly
        lda #9                  ; Not possible.
        ldx #0
        jsr tell
        sec
        rts
.n3:    cmp #1
        bne .fly
.ammo:  jsr takeammo            ; one of its family's ammo
        bcc .fly
        lda #140                ; Out of ammo.
        ldx #0
        jsr tell
        sec
        rts
.chr:   lda ATKP                ; a character (not the Avatar): its own missile (word 23)
        cmp #<AVREC
        bne .cw
        lda ATKP+1
        cmp #>AVREC
        bne .cw
        lda ATKP+2
        ora ATKP+3
        beq .fly
.cw:    ldz #62
        lda [ATKP],z
        sta MSPR
        inz
        lda [ATKP],z
        sta MSPR+1
.fly:   lda MSPR+1
        cmp #$ff
        beq .done
        jsr fly
.done:  lda MUSES               ; thrown itself: it lands by the target
        cmp #2
        bne .ok
        jsr thrownlands
.ok:    clc
        rts

; A = how far ATKP is from DEFP (the larger of the two ways)
dist:   ldz #0
        lda [ATKP],z
        sec
        sbc [DEFP],z
        jsr absa
        sta T5
        ldz #2
        lda [ATKP],z
        sec
        sbc [DEFP],z
        jsr absa
        cmp T5
        bcs .o
        lda T5
.o:     rts
absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts

; carry set: ATKP is the Avatar wearing a weapon listed in Weapons - MSPR, MUSES, MFAM, MWEAP (the object)
atkweapon:
        lda ATKP
        cmp #<AVREC
        lbne .no
        lda ATKP+1
        cmp #>AVREC
        lbne .no
        lda ATKP+2
        ora ATKP+3
        lbne .no
        jsr objs0               ; his worn weapon (carried, worn - a slot -, his, Other's kind bits 14-15 = 1)
.l:     lda CNT
        ora CNT+1
        lbeq .no
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        lbne .n
        inz
        lda [Q32],z
        and #1
        lbne .n
        lda [Q32],z
        and #$f0
        lbeq .n
        ldz #14
        lda [Q32],z
        inz
        and [Q32],z
        cmp #$ff
        lbne .n
        ldz #11
        lda [Q32],z
        cmp #$ff
        lbeq .n
        and #$c0
        cmp #$40
        bne .n
        ldx #3
.k:     lda Q32,x
        sta MWEAP,x
        dex
        bpl .k
        ldz #8                  ; its name: in Weapons?
        lda [Q32],z
        sta T3
        inz
        lda [Q32],z
        sta T4
        lda #M_WEAPONS
        jsr part
        ldz #0
        lda [P32],z
        sta WN
        ldx #3
.p:     lda P32,x
        sta WE32,x
        dex
        bpl .p
.w:     lda WN
        beq .no
        ldz #2
        lda [WE32],z
        cmp T3
        bne .wn
        inz
        lda [WE32],z
        cmp T4
        bne .wn
        ldz #4
        lda [WE32],z
        sta MUSES
        ldz #6
        lda [WE32],z
        sta MFAM
        ldz #8
        lda [WE32],z
        sta MSPR
        inz
        lda [WE32],z
        sta MSPR+1
        sec
        rts
.wn:    clc
        lda WE32
        adc #8
        sta WE32
        bcc .wd
        inc WE32+1
        bne .wd
        inc WE32+2
.wd:    dec WN
        bra .w
.n:     jsr objnext
        lbra .l
.no:    clc
        rts

; one of the weapon's charges used (the core's charges table, as overlay 36's): carry set - none left
usecharge:
        sec
        lda MWEAP
        sbc OBJS
        sta UO
        lda MWEAP+1
        sbc OBJS+1
        sta UO+1
        lda MWEAP+2
        sbc OBJS+2
        ldx #4
.d:     lsr a
        ror UO+1
        ror UO
        dex
        bne .d
        ldx #0
.l:     cpx CHGN
        bcs .none
        lda CHGOBJ,x
        cmp UO
        bne .n
        lda CHGOBJ+1,x
        cmp UO+1
        beq .got
.n:     inx
        inx
        bra .l
.got:   lda CHGLEFT,x
        ora CHGLEFT+1,x
        beq .none
        lda CHGLEFT,x
        bne .dc
        dec CHGLEFT+1,x
.dc:    dec CHGLEFT,x
        clc
        rts
.none:  sec                     ; (never counted: its charges are its weapon's - here, none)
        rts

; one ammo of family MFAM ($C8xx in Other) taken from what the party carries (or a bag it carries): carry set - none
takeammo:
        lda MFAM
        sta AF
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .bags
        jsr isammo
        bcc .n
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        jsr partyowns
        bcc .n
.take:  jsr qtytake             ; a stack: one of it
        bcs .kept
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
.kept:  jsr livedraw
        clc
        rts
.n:     jsr objnext
        bra .l
.bags:  jsr objs0               ; inside a bag the party carries
.l2:    lda CNT
        ora CNT+1
        beq .none
        jsr isammo
        bcc .n2
        ldz #6
        lda [Q32],z
        and #32
        bne .n2
        inz
        lda [Q32],z
        and #1
        beq .n2
        jsr inpartybag
        bcs .take
.n2:    jsr objnext
        bra .l2
.none:  sec
        rts
; carry set: Q32 is ammo of family AF
isammo: ldz #11
        lda [Q32],z
        cmp #$c8
        bne .no
        dez
        lda [Q32],z
        cmp AF
        bne .no
        sec
        rts
.no:    clc
        rts
; carry set: Q32's owner (+14) is the Avatar or a member ($80xx)
partyowns:
        ldz #15
        lda [Q32],z
        cmp #$ff
        beq .y
        and #$80
        beq .no
.y:     sec
        rts
.no:    clc
        rts
; carry set: Q32 is inside bags whose outermost one the party carries (8 deep at most)
inpartybag:
        ldx #3
.k:     lda Q32,x
        sta SQ32,x
        dex
        bpl .k
        lda #8
        sta DEP
.up:    ldz #14                 ; up to its bag
        lda [SQ32],z
        sta T3
        inz
        lda [SQ32],z
        sta T4
        ldx #4
.m:     asl T3
        rol T4
        dex
        bne .m
        clc
        lda OBJS
        adc T3
        sta SQ32
        lda OBJS+1
        adc T4
        sta SQ32+1
        lda OBJS+2
        adc #0
        sta SQ32+2
        lda OBJS+3
        sta SQ32+3
        ldz #6
        lda [SQ32],z
        and #32
        bne .no
        inz
        lda [SQ32],z
        and #1
        beq .top
        dec DEP
        bne .up
.no:    clc
        rts
.top:   ldz #6
        lda [SQ32],z
        and #64
        beq .no
        ldz #15
        lda [SQ32],z
        cmp #$ff
        beq .y
        and #$80
        beq .no
.y:     sec
        rts

; the thrown weapon lands on the target's square: on this map, no one's
thrownlands:
        ldx #3
.k:     lda MWEAP,x
        sta SQ32,x
        dex
        bpl .k
        ldz #0
        lda [DEFP],z
        sta [SQ32],z
        ldz #2
        lda [DEFP],z
        sta [SQ32],z
        ldz #14
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
        ldz #6
        lda [SQ32],z
        and #$ff-64
        sta [SQ32],z
        inz
        lda [SQ32],z
        and #$0e
        ora CURBITS
        sta [SQ32],z
        jmp livedraw

; the missile (MSPR) flies from ATKP to DEFP, a square at a time (the view drawn, it over it)
fly:    ldz #0
        lda [ATKP],z
        sta FX
        ldz #2
        lda [ATKP],z
        sta FY
        ldz #0
        lda [DEFP],z
        sta TX
        ldz #2
        lda [DEFP],z
        sta TY
flyto:
.l:     lda TX                  ; a step toward the target
        sec
        sbc FX
        jsr sign
        clc
        adc FX
        sta FX
        lda TY
        sec
        sbc FY
        jsr sign
        clc
        adc FY
        sta FY
        lda FX                  ; there: done
        cmp TX
        bne .draw
        lda FY
        cmp TY
        beq .end
.draw:  jsr drawview
        lda FX
        sta MX
        lda FY
        sta MY
        lda #0
        sta MX+1
        sta MY+1
        jsr inview
        bcc .w0
        lda MSPR
        sta SPR
        lda MSPR+1
        sta SPR+1
        jsr drawspr
.w0:    ldx #3                  ; a moment
.w:     jsr tick
        dex
        bne .w
        bra .l
.end:   jmp drawview
sign:   cmp #0
        beq .z
        bmi .m
        lda #1
        rts
.m:     lda #$ff
.z:     rts

; Drop: the thing flies from the Avatar to the cell (NX, NY) before it lands (the Windows engine's FlyDrop)
dropfly:
        ldx #3
.k:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .k
        ldz #4
        lda [SQ32],z
        sta MSPR
        inz
        lda [SQ32],z
        sta MSPR+1
        lda PX
        sta FX
        lda PY
        sta FY
        lda NX
        sta TX
        lda NY
        sta TY
        jmp flyto

objs0:  ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
objnext:
        clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .d
        dec CNT+1
.d:     dec CNT
        rts

MSPR:   .word 0
MUSES:  .byte 0
MFAM:   .byte 0
MWEAP:  .fill 4
WN:     .byte 0
UO:     .word 0
AF:     .byte 0
DEP:    .byte 0
FX:     .byte 0
FY:     .byte 0
TX:     .byte 0
TY:     .byte 0
