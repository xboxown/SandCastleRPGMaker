; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 44: what lies on the floor (the IIgs's floor.s - U6GameWindow.ObjectsTick.cs):
; tiles with events - stepping onto one runs its By Step On, standing on it By Stand On each turn, stepping off By Step Off (the
; Avatar's steps); traps - stepping onto one sets it off (its own By Step On, its sound, "{0} goes off!", damage and its ailment;
; a hidden one shows itself; a one-shot one is spent, others re-arm after their turns; explosive ones blast everyone round them;
; shooting ones fire along their way at whoever stands in their line); fires (a lit light that burns): whoever stands in one is
; burnt each turn. GAME.DAT's traps: u16, each 24 bytes - name, damage least, most, ailment, flags (1 hidden, 2 one-shot, 4 its
; own way + 8 x the way), re-arm turns, sound, kind (0 ground, 1 explosive, 2 shooting), radius / range, flight sprite, shoots
; by itself, removed after; the lights (8 bytes): name, burn minutes, fire damage least, most. b1024.
        jmp avstep              ; +0 the Avatar stepped from OLDX, OLDY onto PX, PY
        jmp chrstep             ; +3 the character Q32 stepped onto its square
        jmp floorturn           ; +6 a turn: traps re-arm, shooting traps fire, Stand On, fires burn
        jmp floorinit           ; +9 the game starts: hidden traps not drawn, FLOORON
T_ENTER = 1
T_STAY  = 2
T_EXIT  = 3
W_TRAPOFF = 89
SQ32  = $b0                     ; (a thing on the floor)
TR32  = $b4                     ; (the trap's record)
WH32  = $b8                     ; (whom it hurts)

; carry set: SQ32's name is a trap's (TR32 its record, TRK its kind)
trapnamed:
        lda #M_TRAPS
        jsr part
        ldz #0
        lda [P32],z
        sta FN
        clc
        lda P32
        adc #2
        sta TR32
        lda P32+1
        adc #0
        sta TR32+1
        lda P32+2
        adc #0
        sta TR32+2
        lda P32+3
        sta TR32+3
.l:     lda FN
        beq .no
        ldz #8
        lda [SQ32],z
        ldz #0
        cmp [TR32],z
        bne .n
        ldz #9
        lda [SQ32],z
        ldz #1
        cmp [TR32],z
        beq .y
.n:     clc
        lda TR32
        adc #24
        sta TR32
        bcc .c
        inc TR32+1
        bne .c
        inc TR32+2
.c:     dec FN
        bra .l
.y:     ldz #14
        lda [TR32],z
        sta TRK
        sec
        rts
.no:    clc
        rts
; carry set: SQ32 is a lit fire (a light with fire damage) - FMIN, FMAX
firenamed:
        ldz #11                 ; a light ($F0xx / $F1xx), lit (bit 0)
        lda [SQ32],z
        and #$f0
        cmp #$f0
        bne .no
        lda [SQ32],z
        and #$0e
        bne .no
        lda [SQ32],z
        and #1
        beq .no
        lda #M_LIGHTS
        jsr part
        ldz #0
        lda [P32],z
        sta FN
        lda #2
        jsr padd
.l:     lda FN
        beq .no
        ldz #0
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        ldz #8
        lda [SQ32],z
        cmp T3
        bne .n
        inz
        lda [SQ32],z
        cmp T4
        bne .n
        ldz #6                  ; fire damage most (0: not a fire)
        lda [P32],z
        beq .no
        sta FMAX
        ldz #4
        lda [P32],z
        sta FMIN
        sec
        rts
.n:     lda #8
        jsr padd
        dec FN
        bra .l
.no:    clc
        rts
padd:   clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts
; UOBJ = SQ32's number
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

; ---- the game starts: the hidden traps (not drawn till they go off); whether there is anything on the floor at all ----
floorinit:
        lda #0
        sta HIDN
        sta FLOORON
        lda #M_TRAPS
        jsr part
        ldz #0
        lda [P32],z
        ora FLOORON
        sta FLOORON
        lda #M_LIGHTS
        jsr part
        ldz #0
        lda [P32],z
        ora FLOORON
        sta FLOORON
        lda OBJN                ; (tiles with events: any thing's own events - always looked at)
        ora #1
        sta FLOORON
        jsr fobjs0
.l:     lda CNT
        ora CNT+1
        beq .o
        ldz #6
        lda [Q32],z
        and #32+64
        bne .n
        ldx #3
.k:     lda Q32,x
        sta SQ32,x
        dex
        bpl .k
        lda CNT
        pha
        lda CNT+1
        pha
        jsr trapnamed
        pla
        sta CNT+1
        pla
        sta CNT
        bcc .n
        ldz #8                  ; hidden?
        lda [TR32],z
        and #1
        beq .n
        lda HIDN
        cmp #32
        bcs .n
        jsr objidx
        lda HIDN
        asl a
        tax
        lda UOBJ
        sta HIDTAB,x
        lda UOBJ+1
        sta HIDTAB+1,x
        inc HIDN
.n:     jsr fobjnext
        bra .l
.o:     rts

; ---- the Avatar's step: tiles' Step Off / Step On, then traps and fires where he is ----
avstep: lda #<AVREC
        sta WH32
        lda #>AVREC
        sta WH32+1
        lda #0
        sta WH32+2
        sta WH32+3
        lda #T_EXIT
        sta FTRIG
        lda OLDX
        ldx OLDY
        jsr tiles
        lda #T_ENTER
        sta FTRIG
        lda PX
        ldx PY
        jsr tiles
        lda #0
        sta FFIRE
        lda PX
        ldx PY
        jsr harm
        jmp runqueue
; a character's step (Q32): traps and fires there
chrstep:
        ldx #3
.c:     lda Q32,x
        sta WH32,x
        dex
        bpl .c
        lda #0
        sta FFIRE
        ldz #0
        lda [WH32],z
        pha
        ldz #2
        lda [WH32],z
        tax
        pla
        jmp harm

; ---- a turn ----
floorturn:
        sta JM                  ; (1: the Avatar just stepped - his Step On done, no Stand On / fire this turn)
        ldx #0                  ; re-arming
.r:     txa
        lsr a
        lsr a
        cmp TRSN
        bcs .rd
        lda TRST+3,x
        beq .rn
        dec TRST+3,x
.rn:    inx
        inx
        inx
        inx
        bra .r
.rd:    jsr traplines           ; shooting traps at whoever stands in their line
        lda JM
        bne .chf
        lda #<AVREC             ; the Avatar standing: Stand On, the fire under him
        sta WH32
        lda #>AVREC
        sta WH32+1
        lda #0
        sta WH32+2
        sta WH32+3
        lda #T_STAY
        sta FTRIG
        lda PX
        ldx PY
        jsr tiles
        lda #1
        sta FFIRE
        lda PX
        ldx PY
        jsr harm
.chf:   lda #1
        sta FFIRE
        ldx #3                  ; the characters standing in fires
.p:     lda CHRS,x
        sta WH32,x
        dex
        bpl .p
        lda CHRN
        sta FC
        lda CHRN+1
        sta FC+1
.cl:    lda FC
        ora FC+1
        beq .cd
        ldz #6
        lda [WH32],z
        and #4+8
        bne .cn
        ldz #0
        lda [WH32],z
        pha
        ldz #2
        lda [WH32],z
        tax
        pla
        jsr harm
.cn:    clc
        lda WH32
        adc #64
        sta WH32
        bcc .c2
        inc WH32+1
        bne .c2
        inc WH32+2
.c2:    lda FC
        bne .c3
        dec FC+1
.c3:    dec FC
        bra .cl
.cd:    lda #0
        sta FFIRE
        jmp runqueue

; the things at A, X with their own pages: trigger FTRIG (a trap's own By Step On: only when it goes off)
tiles:  sta FX
        stx FY
        jsr fobjs0
.l:     jsr fnext
        bcc .o
        jsr trapnamed
        bcs .l
        ldx #3
.k:     lda SQ32,x
        sta OEOBJ,x
        dex
        bpl .k
        ldz #8
        lda [SQ32],z
        sta OENAME
        inz
        lda [SQ32],z
        sta OENAME+1
        lda CNT
        pha
        lda CNT+1
        pha
        lda Q32
        pha
        lda Q32+1
        pha
        lda Q32+2
        pha
        lda FTRIG
        jsr objevqueue
        pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
        pla
        sta CNT+1
        pla
        sta CNT
        bra .l
.o:     rts
; traps and lit fires at A, X hurt WH32 (FFIRE: only fires - standing still)
harm:   sta FX
        stx FY
        jsr fobjs0
.l:     jsr fnext
        bcc .o
        lda FFIRE
        bne .fire
        jsr trapnamed
        bcc .fire
        jsr spring
        bra .l
.fire:  jsr firenamed
        bcc .l
        lda FMIN
        sta HMIN
        lda FMAX
        sta HMAX
        jsr harmwho
        bra .l
.o:     rts
; after fobjs0: the next thing on this map at FX, FY (not gone, carried or inside) - SQ32, carry set
fnext:
.l:     lda CNT
        ora CNT+1
        bne .go
        clc
        rts
.go:    ldx #3
.k:     lda Q32,x
        sta SQ32,x
        dex
        bpl .k
        jsr fobjnext
        ldz #6
        lda [SQ32],z
        and #32+64
        bne .l
        inz
        lda [SQ32],z
        and #$f1
        cmp CURBITS
        bne .l
        ldz #0
        lda [SQ32],z
        cmp FX
        bne .l
        ldz #2
        lda [SQ32],z
        cmp FY
        bne .l
        sec
        rts

; ---- springing ----
; X = the trap's state place (TRST: object number, sprung, re-arm turns), carry set; a new one made if needed
trapstate:
        jsr objidx
        ldx #0
.l:     txa
        lsr a
        lsr a
        cmp TRSN
        bcs .new
        lda TRST,x
        cmp UOBJ
        bne .n
        lda TRST+1,x
        cmp UOBJ+1
        beq .y
.n:     inx
        inx
        inx
        inx
        bra .l
.new:   lda TRSN
        cmp #32
        bcs .no
        asl a
        asl a
        tax
        lda UOBJ
        sta TRST,x
        lda UOBJ+1
        sta TRST+1,x
        lda #0
        sta TRST+2,x
        sta TRST+3,x
        inc TRSN
.y:     sec
        rts
.no:    clc
        rts
; the trap SQ32 (TR32) goes off under WH32
spring: jsr trapstate
        bcs .h
        rts
.h:     lda TRST+2,x            ; one-shot and spent: nothing
        beq .arm
        ldz #8
        lda [TR32],z
        and #2
        beq .arm
        rts
.arm:   lda TRST+3,x            ; not re-armed yet
        beq .fire
        rts
.fire:  lda #1                  ; sprung (a hidden one shows itself)
        sta TRST+2,x
        ldz #10                 ; re-arms after its turns
        lda [TR32],z
        sta TRST+3,x
        jsr unhide
        ldz #12                 ; its sound
        lda [TR32],z
        sta SREQ
        inz
        lda [TR32],z
        sta SREQ+1
        cmp #$ff
        beq .ns
        lda #0
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #24
        jsr ovcall
.ns:    jsr newline             ; "Spike trap goes off!"
        ldz #8
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.fn:    lda TP32,x
        sta FMTNAME,x
        dex
        bpl .fn
        lda #W_TRAPOFF
        ldx #0
        jsr format
        ldx #3                  ; its own By Step On
.oe:    lda SQ32,x
        sta OEOBJ,x
        dex
        bpl .oe
        ldz #8
        lda [SQ32],z
        sta OENAME
        inz
        lda [SQ32],z
        sta OENAME+1
        lda #T_ENTER
        jsr objevqueue
        lda TRK                 ; explosive: its blast; shooting: its shot
        cmp #1
        bne .nx
        jmp trapblast
.nx:    cmp #2
        bne .gr
        jmp trapshoot
.gr:    ldz #2
        lda [TR32],z
        sta HMIN
        ldz #4
        lda [TR32],z
        sta HMAX
        jsr harmwho
        ldz #6                  ; and its ailment, if still alive
        lda [TR32],z
        beq .o
        sta T7
        ldz #6
        lda [WH32],z
        and #4
        bne .o
        ldx #3
.w:     lda WH32,x
        sta WP,x
        dex
        bpl .w
        lda T7
        sta OVA
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #20
        jsr ovcall
.o:     jmp drawview
; the sprung trap UOBJ off the hidden list (drawn from now on)
unhide: ldx #0
.l:     txa
        lsr a
        cmp HIDN
        bcs .o
        lda HIDTAB,x
        cmp UOBJ
        bne .n
        lda HIDTAB+1,x
        cmp UOBJ+1
        bne .n
        dec HIDN                ; (the last into its place)
        lda HIDN
        asl a
        tay
        lda HIDTAB,y
        sta HIDTAB,x
        lda HIDTAB+1,y
        sta HIDTAB+1,x
        rts
.n:     inx
        inx
        bra .l
.o:     rts
; a random harm HMIN..HMAX on WH32 (overlay 7's hurt)
harmwho:
        lda HMAX
        beq .o
        cmp HMIN
        bcs .k
        lda HMIN
        sta HMAX
.k:     lda HMIN
        sta EXA
        lda HMAX
        sta EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        beq .o
        sta OVA
        ldx #3
.w:     lda WH32,x
        sta WP,x
        dex
        bpl .w
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #7
        jsr ovcall
.o:     rts
; an explosive trap: everyone within its radius hurt (as a powder keg - overlay 37's blast), gone after if set so
trapblast:
        ldz #2
        lda [TR32],z
        sta BMIN
        ldz #4
        lda [TR32],z
        sta BMAX
        ldz #16
        lda [TR32],z
        sta BR
        ldz #0
        lda [SQ32],z
        sta BX
        ldz #2
        lda [SQ32],z
        sta BY
        lda #<AVREC             ; the Avatar
        sta WH32
        lda #>AVREC
        sta WH32+1
        lda #0
        sta WH32+2
        sta WH32+3
        lda PX
        ldx PY
        jsr .hit
        ldx #3                  ; the members
.mp:    lda PARTYP,x
        sta WH32,x
        dex
        bpl .mp
        lda PARTYN
        sta FC
.m:     lda FC
        beq .ch
        jsr .whhit
        clc
        lda WH32
        adc #64
        sta WH32
        bcc .m2
        inc WH32+1
.m2:    dec FC
        bra .m
.ch:    ldx #3                  ; everyone else on the map
.cp:    lda CHRS,x
        sta WH32,x
        dex
        bpl .cp
        lda CHRN
        sta FC
        lda CHRN+1
        sta FC+1
.cl:    lda FC
        ora FC+1
        beq .gone
        ldz #6
        lda [WH32],z
        and #4+8
        bne .cn
        jsr .whhit
.cn:    clc
        lda WH32
        adc #64
        sta WH32
        bcc .c2
        inc WH32+1
        bne .c2
        inc WH32+2
.c2:    lda FC
        bne .c3
        dec FC+1
.c3:    dec FC
        bra .cl
.gone:  ldz #22                 ; removed after it goes off
        lda [TR32],z
        beq .stay
        ldz #6
        lda [SQ32],z
        ora #32
        sta [SQ32],z
.stay:  jmp drawview
.whhit: ldz #0
        lda [WH32],z
        pha
        ldz #2
        lda [WH32],z
        tax
        pla
.hit:   sec                     ; A, X within BR of BX, BY: hurt
        sbc BX
        jsr absa
        cmp BR
        beq .h1
        bcs .ho
.h1:    txa
        sec
        sbc BY
        jsr absa
        cmp BR
        beq .h2
        bcs .ho
.h2:    lda BMIN
        sta HMIN
        lda BMAX
        sta HMAX
        jmp harmwho
.ho:    rts
absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts
; a shooting trap fires its projectile its way (its own way: flags 4 + 8 x the way; else its facing - the object's +12) over
; its range: the first one in its band hurt; anything solid stops it (overlay 7 +12)
trapshoot:
        jsr trapway
        ldz #2
        lda [TR32],z
        sta SHMIN
        ldz #4
        lda [TR32],z
        sta SHMAX
        ldz #18
        lda [TR32],z
        sta SHSPR
        inz
        lda [TR32],z
        sta SHSPR+1
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #7
        jmp ovcall
; SHX, SHY, SHDX, SHDY, SHK: the trap SQ32's line
trapway:
        ldz #12                 ; its facing (more than 3: its icon - south)
        lda [SQ32],z
        cmp #4
        bcc .fc
        lda #0
.fc:    sta T5
        ldz #8                  ; its own way for every copy
        lda [TR32],z
        and #4
        beq .cp
        lda [TR32],z
        lsr a
        lsr a
        lsr a
        sta T5
.cp:    lda T5
        and #3
        tax
        lda TRDX,x
        sta SHDX
        lda TRDY,x
        sta SHDY
        ldz #0
        lda [SQ32],z
        sta SHX
        ldz #2
        lda [SQ32],z
        sta SHY
        ldz #16
        lda [TR32],z
        sta SHK
        rts
; each turn: shooting traps that shoot by themselves fire at whoever stands in their line
traplines:
        jsr fobjs0
.l:     lda CNT
        ora CNT+1
        beq .o
        ldx #3
.k:     lda Q32,x
        sta SQ32,x
        dex
        bpl .k
        jsr fobjnext
        ldz #6
        lda [SQ32],z
        and #32+64
        bne .l
        inz
        lda [SQ32],z
        and #$f1
        cmp CURBITS
        bne .l
        lda CNT
        pha
        lda CNT+1
        pha
        lda Q32
        pha
        lda Q32+1
        pha
        lda Q32+2
        pha
        jsr trapnamed
        bcc .r
        lda TRK
        cmp #2
        bne .r
        ldz #20                 ; shoots by itself
        lda [TR32],z
        beq .r
        jsr inline              ; someone in its line: it goes off
        bcc .r
        jsr spring
.r:     pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
        pla
        sta CNT+1
        pla
        sta CNT
        bra .l
.o:     rts
; carry set: the Avatar (WH32 = him) stands in the trap SQ32's line within its range
inline: jsr trapway
.s:     lda SHK
        beq .no
        dec SHK
        clc
        lda SHX
        adc SHDX
        sta SHX
        clc
        lda SHY
        adc SHDY
        sta SHY
        lda SHX
        cmp PX
        bne .s
        lda SHY
        cmp PY
        bne .s
        lda #<AVREC
        sta WH32
        lda #>AVREC
        sta WH32+1
        lda #0
        sta WH32+2
        sta WH32+3
        sec
        rts
.no:    clc
        rts

fobjs0: ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
fobjnext:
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

TRDX:   .byte 0, 0, 1, $ff
TRDY:   .byte 1, $ff, 0, 0
FN:     .byte 0
JM:     .byte 0
TRK:    .byte 0
FMIN:   .byte 0
FMAX:   .byte 0
HMIN:   .byte 0
HMAX:   .byte 0
FTRIG:  .byte 0
FFIRE:  .byte 0
FX:     .byte 0
FY:     .byte 0
FC:     .word 0
UOBJ:   .word 0
BMIN:   .byte 0
BMAX:   .byte 0
BR:     .byte 0
BX:     .byte 0
BY:     .byte 0
TRSN:   .byte 0
TRST:   .fill 32*4
