; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 43: shooting and throwing (the IIgs's missile.s - Exult's ranged weapons):
; a blow on someone further than a square flies its missile across the view first - the weapon's projectile, else its ammo, else
; the thrown weapon. The Avatar: his worn weapon's entry in GAME.DAT's Weapons (name, uses - 1 ammo, 2 thrown, 3 charges - ammo
; family, missile sprite): ammo of its family (Other $C800 + family) taken from what the party carries, or a bag it carries - a
; stack one at a time (none: "Out of ammo."); a thrown weapon lands by the target; charges: one used (none left: no shot). Next to
; it a sling still needs its stones. Characters (and the members, till they carry their own things): their missile, word 23
; (+62). b1018.
        jmp shoot               ; +0 before a blow (ATKP strikes DEFP): carry set - it can't be done (no ammo, no charges)
        jmp dropfly             ; +3 a dropped thing (DROPREC) flies from the Avatar to NX, NY
        jmp blowtype            ; +6 A = a blow's damage (ATKP on DEFP): A = it as the struck one's rule for its type makes it
        jmp risemaybe           ; +9 DEFP died (its body RBODY): one that gets back up starts its time
        jmp riseturn            ; +12 a turn: those whose time is up rise from their body

; ---- damage types and getting back up (tough.s): GAME.DAT after the worn magic - u16 weapons, each name, type; (the mark
; "responses") u16 responses, each name, type, kind (1 immune, 2 half, 3 adjust), amount; u16 risers, each name, least turns,
; most turns, the types that stop it (a bit each). b1020. ----
blowtype:
        sta DM
        jsr blowptrs
        lda #0
        sta HTYPE
        jsr strikercode         ; the striker's owner code (TWC; carry clear: none weighed)
        lbcc .resp
        lda #M_WORNMAGIC        ; the weapons' types: past the worn magic (16 bytes each)
        jsr part
        ldz #0
        lda [P32],z
        asl a
        asl a
        asl a
        asl a
        sta T3
        lda #0
        rol a
        sta T4
        ldz #1                  ; (count's high byte x 16 too)
        lda [P32],z
        asl a
        asl a
        asl a
        asl a
        clc
        adc T4
        sta T4
        clc
        lda T3
        adc #2
        sta T3
        bcc .a
        inc T4
.a:     clc
        lda P32
        adc T3
        sta WE32
        lda P32+1
        adc T4
        sta WE32+1
        lda P32+2
        adc #0
        sta WE32+2
        lda P32+3
        sta WE32+3
        jsr objs0               ; the striker's worn weapon with a type
.l:     lda CNT
        ora CNT+1
        beq .resp
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        lda [Q32],z
        and #$f0
        beq .n
        ldz #14
        lda [Q32],z
        cmp TWC
        bne .n
        inz
        lda [Q32],z
        cmp TWC+1
        bne .n
        jsr weapontype
        bcs .resp
.n:     jsr objnext
        bra .l
.resp:  lda HTYPE               ; the one struck: its rule for that type
        beq .o
        lda #M_RESPONSES
        jsr part
        ldz #0
        lda [P32],z
        sta WN
        lda #2
        jsr p32add
.r:     lda WN
        beq .o
        ldz #0
        lda [P32],z
        ldz #C_NAME
        cmp [DF32],z
        bne .rn
        ldz #1
        lda [P32],z
        ldz #C_NAME+1
        cmp [DF32],z
        bne .rn
        ldz #2
        lda [P32],z
        cmp HTYPE
        bne .rn
        ldz #4
        lda [P32],z
        cmp #1
        bne .half
        lda #0                  ; immune
        sta DM
        bra .o
.half:  cmp #2
        bne .adj
        lda DM
        clc
        adc #1
        lsr a
        sta DM
        bra .o
.adj:   ldz #6
        lda [P32],z
        clc
        adc DM
        bpl .ap
        lda #0
.ap:    sta DM
        bra .o
.rn:    lda #8
        jsr p32add
        dec WN
        bra .r
.o:     lda DM
        rts
p32add: clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts
; carry set and HTYPE = its type: Q32 (a weapon) named in the weapons' types (WE32: count, then name / type)
weapontype:
        ldz #0
        lda [WE32],z
        sta WK
        ldx #0
        ldz #2
.l:     lda WK
        beq .no
        lda [WE32],z
        pha
        inz
        lda [WE32],z
        sta T6
        pla
        sta T5
        phz
        ldz #8
        lda [Q32],z
        cmp T5
        bne .n
        inz
        lda [Q32],z
        cmp T6
        bne .n
        plz
        inz
        lda [WE32],z
        sta HTYPE
        sec
        rts
.n:     plz
        inz
        inz
        inz
        dec WK
        bra .l
.no:    clc
        rts
; TWC = ATKP's owner code: the Avatar $FFFF, a map character $8000 + map x 64 + its place; carry clear - a member (not weighed)
strikercode:
        lda ATKP
        cmp #<AVREC
        bne .c
        lda ATKP+1
        cmp #>AVREC
        bne .c
        lda ATKP+2
        ora ATKP+3
        bne .c
        lda #$ff
        sta TWC
        sta TWC+1
        sec
        rts
.c:     lda ATKP+2              ; (a member: bank 5, PARTYT)
        cmp #5
        bne .ch
        clc
        rts
.ch:    sec                     ; its place: (ATKP - CHRS) / 64
        lda ATKP
        sbc CHRS
        sta T3
        lda ATKP+1
        sbc CHRS+1
        sta T4
        ldx #6
.d:     lsr T4
        ror T3
        dex
        bne .d
        lda CURBITS             ; map x 64 = CURBITS (map x 16) x 4
        lsr a
        lsr a
        lsr a
        lsr a
        sta T5
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora T3
        sta TWC
        lda T5
        lsr a
        lsr a
        ora #$80
        sta TWC+1
        sec
        rts

; DEFP died, its body RBODY: one that gets back up starts its time (least .. most turns), unless the type that killed it stops it
risemaybe:
        jsr blowptrs
        lda RBODY+1
        cmp #$ff
        beq .o                  ; no body to rise from
        lda #M_RESPONSES        ; the risers: past the responses (8 bytes each)
        jsr part
        ldz #0
        lda [P32],z
        asl a
        asl a
        asl a
        clc
        adc #2
        jsr p32add
        ldz #0
        lda [P32],z
        sta WN
        lda #2
        jsr p32add
.l:     lda WN
        beq .o
        ldz #0
        lda [P32],z
        ldz #C_NAME
        cmp [DF32],z
        bne .n
        ldz #1
        lda [P32],z
        ldz #C_NAME+1
        cmp [DF32],z
        beq .f
.n:     lda #8
        jsr p32add
        dec WN
        bra .l
.o:     rts
.f:     ldx HTYPE               ; killed by a type that stops it: no
        lda #1
        sta T5
        lda #0
        sta T6
.sh:    cpx #0
        beq .m
        asl T5
        rol T6
        dex
        bra .sh
.m:     ldz #6
        lda [P32],z
        and T5
        bne .o
        inz
        lda [P32],z
        and T6
        bne .o
        ldz #2                  ; its time: least .. most turns
        lda [P32],z
        sta EXA
        ldz #4
        lda [P32],z
        sta EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda RSN
        cmp #16
        bcs .o
        asl a
        asl a
        asl a
        tax
        ldy #0
.cp:    lda DEFP,y
        sta RSTAB,x
        inx
        iny
        cpy #4
        bne .cp
        lda RBODY
        sta RSTAB,x
        lda RBODY+1
        sta RSTAB+1,x
        lda EXA
        clc
        adc #1
        sta RSTAB+2,x
        inc RSN
        rts

; each turn: those whose time is up rise from their body (if it still lies on this map), with what it held, fully healed
riseturn:
        ldx #0
.l:     txa
        lsr a
        lsr a
        lsr a
        cmp RSN
        bcc .one
        rts
.one:   dec RSTAB+6,x
        beq .rise
        txa
        clc
        adc #8
        tax
        bra .l
.rise:  stx RX
        ldy #0
.c:     lda RSTAB,x
        sta WP,y
        inx
        iny
        cpy #4
        bne .c
        ldx RX
        lda RSTAB+4,x           ; the body
        sta T3
        lda RSTAB+5,x
        sta T4
        sta RBI+1
        lda T3
        sta RBI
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
        ldz #6                  ; still on this map?
        lda [SQ32],z
        and #32+64
        lbne .drop
        inz
        lda [SQ32],z
        and #$f1
        cmp CURBITS
        lbne .drop
        ldz #0                  ; up where its body lies
        lda [SQ32],z
        sta [WP],z
        ldz #2
        lda [SQ32],z
        sta [WP],z
        ldz #6                  ; the body gone
        lda [SQ32],z
        ora #32
        sta [SQ32],z
        ldz #6                  ; alive, awake, whole
        lda [WP],z
        and #$ff-4-32
        sta [WP],z
        ldz #C_MAXHP
        lda [WP],z
        ldz #C_HP
        sta [WP],z
        ldz #C_MAXHP+1
        lda [WP],z
        ldz #C_HP+1
        sta [WP],z
        lda #$80                ; what the body held: theirs again (their owner code - as strikercode)
        sta RCODE+1
        ldx #3
.wp:    lda WP,x
        sta ATKP,x
        dex
        bpl .wp
        jsr strikercode
        jsr objs0
.cl:    lda CNT
        ora CNT+1
        beq .cd
        ldz #6
        lda [Q32],z
        and #32
        bne .cn
        inz
        lda [Q32],z
        and #1
        beq .cn
        ldz #14
        lda [Q32],z
        cmp RBI
        bne .cn
        inz
        lda [Q32],z
        cmp RBI+1
        bne .cn
        ldz #7                  ; carried by them
        lda [Q32],z
        and #$0e
        sta [Q32],z
        ldz #6
        lda [Q32],z
        ora #64
        sta [Q32],z
        ldz #14
        lda TWC
        sta [Q32],z
        inz
        lda TWC+1
        sta [Q32],z
.cn:    jsr objnext
        bra .cl
.cd:    jsr drawview
.drop:  ldx RX                  ; off the list
.sh:    lda RSTAB+8,x
        sta RSTAB,x
        inx
        cpx #15*8
        bcc .sh
        dec RSN
        ldx RX
        jmp .l
SQ32  = $b0                     ; (a thing)
WE32  = $b4                     ; (GAME.DAT's Weapons)

shoot:  jsr blowptrs
        lda #$ff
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
        lda [AK32],z
        sta MSPR
        inz
        lda [AK32],z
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
        lda [AK32],z
        sec
        sbc [DF32],z
        jsr absa
        sta T5
        ldz #2
        lda [AK32],z
        sec
        sbc [DF32],z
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
        lda [DF32],z
        sta [SQ32],z
        ldz #2
        lda [DF32],z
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
        lda [AK32],z
        sta FX
        ldz #2
        lda [AK32],z
        sta FY
        ldz #0
        lda [DF32],z
        sta TX
        ldz #2
        lda [DF32],z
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

DM:     .byte 0
HTYPE:  .byte 0
TWC:    .word 0
WK:     .byte 0
RX:     .byte 0
RBI:    .word 0
RCODE:  .word 0
RSTAB:  .fill 16*8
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
AK32  = $b8                     ; (ATKP / DEFP's copies in zero page: [zp],z)
DF32  = $bc
blowptrs:
        ldx #3
.c:     lda ATKP,x
        sta AK32,x
        lda DEFP,x
        sta DF32,x
        dex
        bpl .c
        rts
