; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 47: the rest of the spell effects (the IIgs's spells2.s - U6GameWindow.Spells.cs):
; 16 Teleport (the spot), 17 Mark / 18 Recall, 19 Summon (allies that join the party for their seconds), 20 Create Item, 21 Create
; Field (on the spot and its reach, for its seconds), 22 Magic Unlock / 23 Lock, 24 Douse / 25 Ignite lights within reach, 28
; Telekinesis (the thing used from afar), 32 Resurrect (the dead on the spot), 33 Clone, 34 Reveal (the invisible seen), 35 Time
; Stop (everyone but the party stands), 37 Locate, 38 Dispel Field, 39 a Common Event. A = the kind; WP the one it is cast on,
; CASTX / CASTY the spot, EAMT47 how many, ETHING its thing, ESECS its seconds. GAME.DAT: spells' items (M_ITEMS - 10 bytes each),
; summons (M_SUMMONS - 64 bytes each), codes (M_CODES). b1027.
        jmp moreeffect          ; +0 A = the effect's kind (16-43)
        jmp spelltimes          ; +3 every half second: time stop, summoned members', fields' times
W_LOCATE = 71
H_MAGIC  = 21
SQ32  = $b0
SR32  = $b4

moreeffect:
        sec
        sbc #16
        cmp #24
        bcs .o
        asl a
        tax
        lda EJ,x
        sta .j+1
        lda EJ+1,x
        sta .j+2
.j:     jmp $ffff
.o:     rts
EJ:     .word eteleport, emark, erecall, esummon, ecreate, efield, eunlock, elock, edouse, eignite, enone, enone
        .word etele, enone, enone, enone, eresurrect, eclone, ereveal, etimestop, enone, elocate, edispel, ecommon
enone:  rts

eteleport:
        lda #$ff
        sta GOMAP
        sta GOMAP+1
        lda CASTX
        sta GOX
        lda CASTY
        sta GOY
        lda #0
        sta GOX+1
        sta GOY+1
        jsr changemap
        jmp drawview
emark:  lda CURBITS
        lsr a
        lsr a
        lsr a
        lsr a
        sta MKMAP
        lda PX
        sta MKX
        lda PY
        sta MKY
        lda #1
        sta MKSET
        rts
erecall:
        lda MKSET
        beq .o
        lda MKMAP
        sta GOMAP
        lda #0
        sta GOMAP+1
        sta GOX+1
        sta GOY+1
        lda MKX
        sta GOX
        lda MKY
        sta GOY
        jsr changemap
        jmp drawview
.o:     rts

; Summon: EAMT47 (at least 1) of the kind ETHING join the party for ESECS (their P_MAP $FFFF, their time +62 in half seconds)
esummon:
        lda #M_SUMMONS
        jsr part
        ldz #0
        lda ETHING
        cmp [P32],z
        bcs .o
        sta T3                  ; its record: + 2 + n x 64
        lda #0
        sta T4
        ldx #6
.m:     asl T3
        rol T4
        dex
        bne .m
        clc
        lda P32
        adc #2
        sta SR32
        lda P32+1
        adc #0
        sta SR32+1
        lda P32+2
        adc #0
        sta SR32+2
        lda P32+3
        sta SR32+3
        clc
        lda SR32
        adc T3
        sta SR32
        lda SR32+1
        adc T4
        sta SR32+1
        bcc .c
        inc SR32+2
.c:     lda EAMT47
        bne .n
        lda #1
.n:     sta SN
.l:     lda SN
        beq .d
        jsr joincopy
        bcc .d
        dec SN
        bra .l
.d:     jmp drawview
.o:     rts
; Clone: a copy of the one it's cast on joins for ESECS
eclone: jsr wpisav
        bcs .o
        ldx #3
.c:     lda WP,x
        sta SR32,x
        dex
        bpl .c
        jsr joincopy
        jmp drawview
.o:     rts
; the 64 bytes at SR32 into the party, summoned (carry clear: no room)
joincopy:
        lda PARTYN
        cmp #8
        lbcs .no
        asl a                   ; PARTYT + n x 64
        asl a
        asl a
        asl a
        asl a
        asl a
        sta T3
        lda PARTYN
        lsr a
        lsr a
        sta T4
        clc
        lda PARTYP
        adc T3
        sta SQ32
        lda PARTYP+1
        adc T4
        sta SQ32+1
        lda PARTYP+2
        sta SQ32+2
        lda PARTYP+3
        sta SQ32+3
        ldz #0
.cp:    lda [SR32],z
        sta [SQ32],z
        inz
        cpz #64
        bne .cp
        ldz #6                  ; not hostile, not asleep, not dead; on
        lda [SQ32],z
        and #$e9
        ora #1
        sta [SQ32],z
        ldz #58                 ; summoned
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
        ldz #60
        sta [SQ32],z
        inz
        sta [SQ32],z
        lda ESECS               ; its time in half seconds (none: 60 s)
        ora ESECS+1
        bne .s
        lda #60
        sta ESECS
.s:     lda ESECS
        asl a
        ldz #62
        sta [SQ32],z
        lda ESECS+1
        rol a
        inz
        sta [SQ32],z
        ldz #0
        lda PX
        sta [SQ32],z
        inz
        lda #0
        sta [SQ32],z
        inz
        lda PY
        sta [SQ32],z
        inz
        lda #0
        sta [SQ32],z
        inc PARTYN
        inc SPTIMERS
        sec
        rts
.no:    clc
        rts

; the spells' item ETHING into GI (name, sprite, icon, flags, other): carry set if there is one
itemat: lda #M_ITEMS
        jsr part
        ldz #0
        lda ETHING
        cmp [P32],z
        bcs .no
        asl a
        sta T3
        asl a
        asl a
        clc
        adc T3
        clc
        adc #2
        taz
        ldx #0
.c:     lda [P32],z
        sta GI,x
        inz
        inx
        cpx #10
        bne .c
        sec
        rts
.no:    clc
        rts
; SQ32 = a spare object (gone, no name): carry clear - none left
spare:  jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #32
        beq .n
        ldz #9
        lda [Q32],z
        cmp #$ff
        bne .n
        dez
        lda [Q32],z
        cmp #$ff
        bne .n
        ldx #3
.k:     lda Q32,x
        sta SQ32,x
        dex
        bpl .k
        sec
        rts
.n:     jsr objnext
        bra .l
.no:    clc
        rts
; the spare SQ32 becomes the item GI
fillspare:
        ldz #4
        lda GI+2
        sta [SQ32],z
        inz
        lda GI+3
        sta [SQ32],z
        ldz #8
        lda GI
        sta [SQ32],z
        inz
        lda GI+1
        sta [SQ32],z
        inz
        lda GI+8
        sta [SQ32],z
        inz
        lda GI+9
        sta [SQ32],z
        inz
        lda GI+4
        sta [SQ32],z
        inz
        lda GI+5
        sta [SQ32],z
        ldz #14
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
        rts
; Create Item: EAMT47 (at least 1) given to the Avatar
ecreate:
        jsr itemat
        bcc .o
        lda EAMT47
        bne .n
        lda #1
.n:     sta SN
.l:     lda SN
        beq .d
        jsr spare
        bcc .d
        jsr fillspare
        ldz #6
        lda GI+6
        and #$ff-32
        ora #64
        sta [SQ32],z
        inz
        lda GI+7
        and #$0e
        sta [SQ32],z
        dec SN
        bra .l
.d:     jmp livedraw
.o:     rts
; Create Field: the item on the spot and every square of the spell's reach (EREACH), for ESECS
efield: jsr itemat
        bcc .o
        lda EREACH
        sta FR
        lda CASTY
        sec
        sbc FR
        sta FY0
.y:     lda CASTX
        sec
        sbc FR
        sta FX0
.x:     jsr spare
        bcc .d
        jsr fillspare
        ldz #0
        lda FX0
        sta [SQ32],z
        inz
        lda #0
        sta [SQ32],z
        inz
        lda FY0
        sta [SQ32],z
        inz
        lda #0
        sta [SQ32],z
        ldz #6
        lda GI+6
        and #$ff-32-64
        sta [SQ32],z
        inz
        lda GI+7
        and #$0e
        ora CURBITS
        sta [SQ32],z
        jsr addfield
        inc FX0
        lda CASTX
        clc
        adc FR
        cmp FX0
        bcs .x
        inc FY0
        lda CASTY
        clc
        adc FR
        cmp FY0
        bcs .y
.d:     jmp drawview
.o:     rts
; the field SQ32 kept for ESECS (32 at most)
addfield:
        ldx #0
.l:     cpx #64
        bcs .o
        lda FIELDT,x
        ora FIELDT+1,x
        beq .put
        inx
        inx
        bra .l
.put:   jsr objidx
        lda UOBJ
        sta FIELDI,x
        lda UOBJ+1
        sta FIELDI+1,x
        lda ESECS
        ora ESECS+1
        bne .s
        lda #30
        sta ESECS
.s:     lda ESECS
        asl a
        sta FIELDT,x
        lda ESECS+1
        rol a
        sta FIELDT+1,x
        inc SPTIMERS
.o:     rts
; field X gone: its object back to a spare (gone, no name)
fieldgone:
        lda FIELDI,x
        sta T5
        lda FIELDI+1,x
        sta T6
        phx
        jsr objat
        plx
        ldz #6
        lda #32
        sta [SQ32],z
        inz
        lda #0
        sta [SQ32],z
        ldz #8
        lda #$ff
        sta [SQ32],z
        inz
        sta [SQ32],z
        lda #0
        sta FIELDT,x
        sta FIELDT+1,x
        rts
; Dispel Field: the fields within reach of the spot
edispel:
        ldx #0
.l:     cpx #64
        bcs .d
        lda FIELDT,x
        ora FIELDT+1,x
        beq .n
        lda FIELDI,x
        sta T5
        lda FIELDI+1,x
        sta T6
        phx
        jsr objat
        plx
        ldz #0
        lda [SQ32],z
        sec
        sbc CASTX
        jsr absa
        cmp EREACH
        beq .y
        bcs .n
.y:     ldz #2
        lda [SQ32],z
        sec
        sbc CASTY
        jsr absa
        cmp EREACH
        beq .g
        bcs .n
.g:     jsr fieldgone
.n:     inx
        inx
        bra .l
.d:     jmp drawview

; a door or chest on the spot: unlocked (magically locked ones too) / locked
eunlock:
        jsr thingonspot
        bcc .o
        ldz #6
        lda [SQ32],z
        and #$f7
        sta [SQ32],z
        inz
        lda [SQ32],z
        and #$f7
        sta [SQ32],z
        jsr drawview
.o:     rts
elock:  jsr thingonspot
        bcc .o
        ldz #6
        lda [SQ32],z
        and #128                ; a container: shut, magically locked (8 + 2048)
        beq .door
        lda [SQ32],z
        and #$ef
        ora #8
        sta [SQ32],z
        inz
        lda [SQ32],z
        ora #8
        sta [SQ32],z
        rts
.door:  lda [SQ32],z
        and #16                 ; (an open door can't be locked)
        bne .o
        lda [SQ32],z
        ora #8
        sta [SQ32],z
.o:     rts
; SQ32 = a door or container on the spot (this map): carry set
thingonspot:
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #32+64
        bne .n
        lda [Q32],z
        and #4+128
        beq .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp CASTX
        bne .n
        ldz #2
        lda [Q32],z
        cmp CASTY
        bne .n
        ldx #3
.k:     lda Q32,x
        sta SQ32,x
        dex
        bpl .k
        sec
        rts
.n:     jsr objnext
        bra .l
.no:    clc
        rts

; Douse / Ignite: the lights within reach (3 if none set) of the spot
edouse: lda #0
        bra lights
eignite:
        lda #1
lights: sta LITTO
        lda EREACH
        bne .r
        lda #3
.r:     sta FR
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .d
        ldz #6
        lda [Q32],z
        and #32+64
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #11                 ; a light ($F0xx / $F1xx)
        lda [Q32],z
        and #$f0
        cmp #$f0
        bne .n
        lda [Q32],z
        and #$0e
        bne .n
        ldz #0
        lda [Q32],z
        sec
        sbc CASTX
        jsr absa
        cmp FR
        beq .y
        bcs .n
.y:     ldz #2
        lda [Q32],z
        sec
        sbc CASTY
        jsr absa
        cmp FR
        beq .g
        bcs .n
.g:     ldz #11
        lda [Q32],z
        and #$fe
        ora LITTO
        sta [Q32],z
.n:     jsr objnext
        bra .l
.d:     jmp drawview

; Telekinesis: the thing on the spot used, as from beside it (overlay 6 +9)
etele:  lda CASTX
        sta NX
        lda CASTY
        sta NY
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #3                  ; VERB_USE
        sta OVA
        lda #6
        jmp ovcall

; Resurrect: a dead character on the spot lives again (its most hit points)
eresurrect:
        ldx #3
.p:     lda CHRS,x
        sta SQ32,x
        dex
        bpl .p
        lda CHRN
        sta CN
        lda CHRN+1
        sta CN+1
.l:     lda CN
        ora CN+1
        beq .o
        ldz #6
        lda [SQ32],z
        and #4+8
        cmp #4
        bne .n
        ldz #0
        lda [SQ32],z
        cmp CASTX
        bne .n
        ldz #2
        lda [SQ32],z
        cmp CASTY
        bne .n
        ldz #6
        lda [SQ32],z
        and #$ff-4-32
        sta [SQ32],z
        ldz #C_MAXHP
        lda [SQ32],z
        ldz #C_HP
        sta [SQ32],z
        ldz #C_MAXHP+1
        lda [SQ32],z
        ldz #C_HP+1
        sta [SQ32],z
        jmp drawview
.n:     clc
        lda SQ32
        adc #64
        sta SQ32
        bcc .c
        inc SQ32+1
        bne .c
        inc SQ32+2
.c:     lda CN
        bne .c2
        dec CN+1
.c2:    dec CN
        bra .l
.o:     rts

; Reveal: no one invisible any more (overlay 20's AILTAB: the invisible bit off - its +4 flags)
ereveal:
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #20
        jsr ovcall
        jmp drawview
etimestop:
        lda ESECS
        bne .s
        lda #20
.s:     asl a
        sta TIMESTOP
        inc SPTIMERS
        rts
; Locate: "You are at x, y."
elocate:
        lda PX
        sta EXA
        lda #0
        sta EXA+1
        ldx #0
        jsr decimal
        ldx #0
.c:     lda NUMBUF,x
        beq .cm
        sta LBUF,x
        inx
        bra .c
.cm:    lda #','
        sta LBUF,x
        inx
        lda #' '
        sta LBUF,x
        inx
        stx T7
        lda PY
        sta EXA
        lda #0
        sta EXA+1
        ldx #0
        jsr decimal
        ldx T7
        ldy #0
.c2:    lda NUMBUF,y
        sta LBUF,x
        beq .e
        inx
        iny
        bra .c2
.e:     lda #<LBUF
        sta FMTNAME
        lda #>LBUF
        sta FMTNAME+1
        lda #0
        sta FMTNAME+2
        sta FMTNAME+3
        lda #<AVREC             ; "{1} stands at {0}." - the caster, the Avatar (Windows' Locate - b1124)
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        jsr wpname
        lda #W_LOCATE
        ldx #0
        jmp tell
; a Common Event: its code run (as an event - queueown)
ecommon:
        ldx ETHING
        ldy ETHING+1
        lda #18
        jsr queueown
        jmp runqueue

; ---- every half second: time stop; summoned members gone when their time is up; fields gone ----
spelltimes:
        lda #0
        sta LIVE
        lda TIMESTOP
        beq .sm
        dec TIMESTOP
        inc LIVE
.sm:    lda #0
        sta PK
.l:     lda PK
        cmp PARTYN
        bcs .f
        jsr memberat
        ldz #58                 ; summoned
        lda [SQ32],z
        and #$ff
        cmp #$ff
        bne .n
        inz
        lda [SQ32],z
        cmp #$ff
        bne .n
        inc LIVE
        ldz #62
        lda [SQ32],z
        sec
        sbc #1
        sta [SQ32],z
        inz
        lda [SQ32],z
        sbc #0
        sta [SQ32],z
        dez
        ora [SQ32],z
        bne .n
        jsr dropmember          ; its time up: gone
        jsr drawview
        bra .l
.n:     inc PK
        bra .l
.f:     ldx #0                  ; fields
.fl:    cpx #64
        bcs .d
        lda FIELDT,x
        ora FIELDT+1,x
        beq .fn
        inc LIVE
        lda FIELDT,x
        bne .fd
        dec FIELDT+1,x
.fd:    dec FIELDT,x
        lda FIELDT,x
        ora FIELDT+1,x
        bne .fn
        jsr fieldgone
        phx
        jsr drawview
        plx
.fn:    inx
        inx
        bra .fl
.d:     lda LIVE
        sta SPTIMERS
        rts
; SQ32 = member PK's record
memberat:
        lda PK
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        sta T3
        lda PK
        lsr a
        lsr a
        sta T4
        clc
        lda PARTYP
        adc T3
        sta SQ32
        lda PARTYP+1
        adc T4
        sta SQ32+1
        lda PARTYP+2
        sta SQ32+2
        lda PARTYP+3
        sta SQ32+3
        rts
; member PK out of the party (the ones after it moved down)
dropmember:
        lda PK
.l:     clc
        adc #1
        cmp PARTYN
        bcs .d
        pha
        jsr memberat            ; (SQ32: the next one; SR32: its place)
        ldx #3
.k:     lda SQ32,x
        sta SR32,x
        dex
        bpl .k
        sec
        lda SR32
        sbc #64
        sta SR32
        bcs .c
        dec SR32+1
.c:     ldz #0
.cp:    lda [SQ32],z
        sta [SR32],z
        inz
        cpz #64
        bne .cp
        pla
        bra .l
.d:     dec PARTYN
        rts

absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts
objidx: sec
        lda SQ32
        sbc OBJS
        sta UOBJ
        lda SQ32+1
        sbc OBJS+1
        sta UOBJ+1
        lda SQ32+2
        sbc OBJS+2
        ldx #4
.d:     lsr a
        ror UOBJ+1
        ror UOBJ
        dex
        bne .d
        rts
objat:  lda T5
        sta T3
        lda T6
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
        rts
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

MKSET:  .byte 0
MKMAP:  .byte 0
MKX:    .byte 0
MKY:    .byte 0
SN:     .byte 0
FR:     .byte 0
FX0:    .byte 0
FY0:    .byte 0
LITTO:  .byte 0
CN:     .word 0
PK:     .byte 0
LIVE:   .byte 0
UOBJ:   .word 0
GI:     .fill 10
LBUF:   .fill 12
FIELDI: .fill 64
FIELDT: .fill 64
