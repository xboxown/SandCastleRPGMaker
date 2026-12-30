; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 40: liquid containers - buckets, bottles (the IIgs's liquid.s -
; U6GameWindow.Consumables.cs, Exult's bucket.uc, milking.uc). Use it, "On what?", the cursor: the Avatar - drunk ("Ahhh, how
; refreshing.", the liquid's spell on him; "No, thank thee." if it can't be drunk); someone who gives a liquid (a cow) - milked
; into it if empty and it holds that; anyone else - doused and woken ("Hey, stop that!"), the spill at their feet; another
; container - poured between them; a source (a well) - filled; a burning fuse or a lit light - put out if the liquid puts out
; fires; anywhere else - emptied, the spill left there. What it holds is its look. Used up when poured out (if set): gone.
; Special kind 11: empty sprite, icon, pour sound, fill sound, used up (1), the spill (name, sprite, icon, flags, other), how
; many liquids (1), each liquid (1), sprite, icon. GAME.DAT's liquids: u16 count, each name, flags (1 puts out fires, 2 can't
; be drunk), spell; u16 sources, each object name, liquid; u16 givers, each character name, liquid, sound, bark. b1009.
        jmp liquse              ; +0 Use on DROPREC: carry set - a liquid container ("On what?")
        jmp pouron              ; +3 the cursor's pick (VERB_POUR): A = KIND (1 the Avatar, 2 CHRREC, 3 OBJREC, 0 the ground)
SP_LIQUID  = 11
VERB_POUR  = 12
W_ONWHAT    = 46
W_LQEMPTY   = 104
W_LQFULL    = 105
W_LQDRUNK   = 106
W_LQNOTHANKS = 107
W_LQSTOP    = 108
W_LQFILL    = 109
W_LQDOUSE   = 110
W_LQSPILT   = 111
W_LQCANT    = 112
W_ECHO      = 118
W_LQPOUR    = 122
W_HOLDSTILL = 123
W_GOODGIRL  = 124
W_AQUEST    = 125
W_YOUMILK   = 126
W_KEGDOUSE  = 130
SQ32  = $b0                     ; (the container now looked at)
SR32  = $b4
TG32  = $b8                     ; (the target)
LQ32  = $bc                     ; (GAME.DAT's liquids)

specrec:
        ldz #11
        lda [SQ32],z
        and #$f0
        cmp #$d0
        lbne .no
        lda [SQ32],z
        and #$0f
        sta SN+1
        dez
        lda [SQ32],z
        sta SN
        lda #M_SPECIALS
        jsr part
        ldz #1
        lda [P32],z
        cmp SN+1
        lbcc .no
        bne .ok
        ldz #0
        lda [P32],z
        cmp SN
        lbcc .no
        lbeq .no
.ok:    ldz #0
        lda [P32],z
        sta T5
        inz
        lda [P32],z
        sta T6
        asl T5
        rol T6
        clc
        lda T5
        adc #4
        sta T5
        bcc .b
        inc T6
.b:     lda SN
        asl a
        sta T3
        lda SN+1
        rol a
        sta T4
        clc
        lda P32
        adc T3
        sta SR32
        lda P32+1
        adc T4
        sta SR32+1
        lda P32+2
        adc #0
        sta SR32+2
        lda P32+3
        sta SR32+3
        ldz #2
        lda [SR32],z
        sta T3
        inz
        lda [SR32],z
        sta T4
        clc
        lda P32
        adc T5
        sta SR32
        lda P32+1
        adc T6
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
.c:     ldz #0
        ldx #0
.cp:    lda [SR32],z
        sta SPREC,x
        inz
        inx
        cpx #64
        bne .cp
        lda SPREC
        sec
        rts
.no:    clc
        rts
sound:  cpx #$ff
        beq .o
        sta SREQ
        stx SREQ+1
        lda #0
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #24
        jmp ovcall
.o:     rts
; FMTNAME = the name A / X
nameof: ldy #1
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .c
        rts
; SQ32 = the container used (LQREC), SPREC its record, LQHAS what it holds + 1 (0 nothing)
lqself: ldx #3
.c:     lda LQREC,x
        sta SQ32,x
        dex
        bpl .c
        jsr specrec
; LQHAS = what SQ32 (SPREC its record) holds + 1: the liquid whose look it shows
lqhasnow:
        lda #0
        sta LQHAS
        ldz #4
        lda [SQ32],z
        sta T3
        inz
        lda [SQ32],z
        sta T4
        lda SPREC+20
        sta T5
        ldx #0
.l:     lda T5
        beq .o
        lda SPREC+22,x
        cmp T3
        bne .n
        lda SPREC+23,x
        cmp T4
        beq .y
.n:     inx
        inx
        inx
        inx
        inx
        dec T5
        bra .l
.y:     lda SPREC+21,x
        clc
        adc #1
        sta LQHAS
.o:     rts
; A = a liquid + 1 (0 empty): SQ32's look so (LQHAS too)
lqset:  sta LQNEW
        cmp #0
        bne .full
        lda SPREC+1
        sta T3
        lda SPREC+2
        sta T4
        lda SPREC+3
        sta T5
        lda SPREC+4
        sta T6
        bra .put
.full:  jsr canhold
        bcc .o
        lda SPREC+22,x
        sta T3
        lda SPREC+23,x
        sta T4
        lda SPREC+24,x
        sta T5
        lda SPREC+25,x
        sta T6
.put:   ldz #4
        lda T3
        sta [SQ32],z
        inz
        lda T4
        sta [SQ32],z
        ldz #12
        lda T5
        sta [SQ32],z
        inz
        lda T6
        sta [SQ32],z
        lda LQNEW
        sta LQHAS
        jsr livedraw
.o:     rts
; A = a liquid + 1: carry set if SPREC's container holds it (X its entry's offset)
canhold:
        sta T7
        lda SPREC+20
        sta T5
        ldx #0
.l:     lda T5
        beq .no
        lda SPREC+21,x
        clc
        adc #1
        cmp T7
        beq .y
        inx
        inx
        inx
        inx
        inx
        dec T5
        bra .l
.y:     sec
        rts
.no:    clc
        rts
; A = a liquid + 1: {1} its name (b1130 - Windows' "\"jug\" can't hold water."); USEWHO cleared after the words
cantwho:
        sec
        sbc #1
        pha
        lda #M_LIQUIDS
        jsr part
        pla                     ; 2 + n x 6
        asl a
        sta T3
        asl a
        clc
        adc T3
        clc
        adc #2
        taz
        lda [P32],z
        pha
        inz
        lda [P32],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta WHONAME,x
        dex
        bpl .c
        lda #1
        sta USEWHO
        rts
; A = a liquid + 1: LQFLAGS, LQSPELL (GAME.DAT's liquids)
liqinfo:
        sec
        sbc #1
        sta T5
        lda #M_LIQUIDS
        jsr part
        lda T5                  ; 2 + n x 6
        asl a
        sta T3
        asl a
        clc
        adc T3
        clc
        adc #2
        taz
        inz
        inz
        lda [P32],z
        sta LQFLAGS
        inz
        inz
        lda [P32],z
        sta LQSPELL
        inz
        lda [P32],z
        sta LQSPELL+1
        rts
; A / X = a name, Y = 1 the sources / 2 the givers: carry set, A = its liquid + 1 (a giver: GVSND, GVBARK)
lookup: sta T3
        stx T4
        sty T7
        lda #M_LIQUIDS
        jsr part
        ldx #3
.c:     lda P32,x
        sta LQ32,x
        dex
        bpl .c
        jsr past                ; the liquids' count x 6 + 2
        lda #6
        jsr skipn
        lda T7
        cmp #1
        beq .src
        jsr past                ; the sources' count x 4 + 2
        lda #4
        jsr skipn
        jsr past
.g:     lda CNTL
        ora CNTL+1
        beq .no
        ldz #0
        lda [LQ32],z
        cmp T3
        bne .gn
        inz
        lda [LQ32],z
        cmp T4
        bne .gn
        ldz #4
        lda [LQ32],z
        sta GVSND
        inz
        lda [LQ32],z
        sta GVSND+1
        inz
        lda [LQ32],z
        sta GVBARK
        inz
        lda [LQ32],z
        sta GVBARK+1
        ldz #2
        lda [LQ32],z
        clc
        adc #1
        sec
        rts
.gn:    lda #8
        jsr adv
        jsr cntdec
        bra .g
.src:   jsr past
.s:     lda CNTL
        ora CNTL+1
        beq .no
        ldz #0
        lda [LQ32],z
        cmp T3
        bne .sn
        inz
        lda [LQ32],z
        cmp T4
        bne .sn
        ldz #2
        lda [LQ32],z
        clc
        adc #1
        sec
        rts
.sn:    lda #4
        jsr adv
        jsr cntdec
        bra .s
.no:    clc
        rts
; CNTL = the count at LQ32, LQ32 past it
past:   ldz #0
        lda [LQ32],z
        sta CNTL
        inz
        lda [LQ32],z
        sta CNTL+1
        lda #2
; LQ32 += A
adv:    clc
        adc LQ32
        sta LQ32
        bcc .o
        inc LQ32+1
        bne .o
        inc LQ32+2
.o:     rts
; LQ32 past CNTL entries of A bytes
skipn:  sta T6
.l:     lda CNTL
        ora CNTL+1
        beq .o
        lda T6
        jsr adv
        jsr cntdec
        bra .l
.o:     rts
cntdec: lda CNTL
        bne .d
        dec CNTL+1
.d:     dec CNTL
        rts

; ---- Use: "On what?" and the cursor ----
liquse: ldx #3
.c:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .c
        jsr specrec
        bcc .no
        cmp #SP_LIQUID
        bne .no
        ldx #3
.k:     lda SQ32,x
        sta LQREC,x
        dex
        bpl .k
        lda #W_ONWHAT
        ldx #0
        jsr printsaid
        lda #' '
        jsr drawch
        lda #VERB_POUR          ; the map's cursor (overlay 6)
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #6
        jsr ovcall
        sec
        rts
.no:    clc
        rts

; ---- the pick ----
pouron: sta LQKIND
        cmp #2
        bne .k3
        ldx #3
.c2:    lda DROPREC,x
        sta TG32,x
        dex
        bpl .c2
        jsr lqself
        jmp lqonchar
.k3:    cmp #3
        bne .k1
        ldx #3
.c3:    lda DROPREC,x
        sta TG32,x
        dex
        bpl .c3
        jsr lqself
        jsr lqonthing
        bcc .floor
        rts
.k1:    jsr lqself
        lda LQKIND
        cmp #1
        bne .floor
        jmp lqdrink
.floor: lda LQHAS               ; the floor: spilt
        bne .sp
        jmp sayempty
.sp:    lda NX
        sta LQX
        lda NY
        sta LQY
        jsr lqpour
        lda #W_LQSPILT
        jmp sayname

; poured out at LQX, LQY: its sound, empty (or gone), the spill there (SPREC+11 $FF: none)
lqpour: lda SPREC+5
        ldx SPREC+6
        jsr sound
        lda #0
        jsr lqset
        lda SPREC+9             ; used up: gone
        beq .sp
        ldz #6
        lda [SQ32],z
        ora #32
        sta [SQ32],z
        jsr livedraw
.sp:    lda SPREC+11            ; the spill
        cmp #$ff
        bne .s
        rts
.s:     jsr objs0               ; a spare place (gone, no name)
.l:     lda CNT
        ora CNT+1
        lbeq .o
        ldz #6
        lda [Q32],z
        and #32
        lbeq .n
        ldz #9
        lda [Q32],z
        cmp #$ff
        bne .n
        dez
        lda [Q32],z
        cmp #$ff
        bne .n
        ldz #0
        lda LQX
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        inz
        lda LQY
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        ldz #4
        lda SPREC+12
        sta [Q32],z
        inz
        lda SPREC+13
        sta [Q32],z
        inz
        lda SPREC+16
        and #$ff-64-32
        sta [Q32],z
        inz
        lda SPREC+17
        and #$0f
        ora CURBITS
        sta [Q32],z
        inz
        lda SPREC+10
        sta [Q32],z
        inz
        lda SPREC+11
        sta [Q32],z
        inz
        lda SPREC+18
        sta [Q32],z
        inz
        lda SPREC+19
        sta [Q32],z
        inz
        lda SPREC+14
        sta [Q32],z
        inz
        lda SPREC+15
        sta [Q32],z
        inz
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
        jmp drawview
.n:     jsr objnext
        lbra .l
.o:     rts
; poured out with no spill (into something, on a fire)
lqpour0:
        lda SPREC+11
        pha
        lda #$ff
        sta SPREC+11
        jsr lqpour
        pla
        sta SPREC+11
        rts

; A = a liquid + 1: filled with it (if empty and it holds it) - "You fill {0}."
lqfill: sta LQNEW
        lda LQHAS
        beq .e
        lda #W_LQFULL
        jmp sayname
.e:     lda LQNEW
        jsr canhold
        bcs .ok
        lda LQNEW
        jsr cantwho
        lda #W_LQCANT
        jsr sayname
        lda #0
        sta USEWHO
        rts
.ok:    lda SPREC+7             ; its fill sound
        ldx SPREC+8
        jsr sound
        lda LQNEW
        jsr lqset
        lda #W_LQFILL
        jmp sayname

; the Avatar drinks it
lqdrink:
        lda LQHAS
        bne .h
        jmp sayempty
.h:     jsr liqinfo
        lda LQFLAGS
        and #2
        beq .d
        lda #W_LQNOTHANKS
        jmp say
.d:     lda #0
        jsr lqset
        lda #W_LQDRUNK
        ldx #0
        jsr printsaid
        lda LQSPELL+1           ; its spell on the Avatar (overlay 17)
        cmp #$ff
        beq .o
        lda LQSPELL
        sta FOODSP
        lda LQSPELL+1
        sta FOODSP+1
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #17
        jsr ovcall
.o:     jsr drawview
        jmp promptline

; on a character (TG32): a giver fills it, anyone else is doused and woken
lqonchar:
        ldz #C_NAME
        lda [TG32],z
        pha
        inz
        lda [TG32],z
        tax
        pla
        ldy #2
        jsr lookup
        bcc .douse
        jmp lqmilk
.douse: lda LQHAS
        bne .h
        jmp sayempty
.h:     ldz #C_FLAGS            ; awake
        lda [TG32],z
        and #$ff-16
        sta [TG32],z
        ldz #0
        lda [TG32],z
        sta LQX
        ldz #2
        lda [TG32],z
        sta LQY
        jsr lqpour
        lda #W_LQSTOP
        jmp say

; on a thing (TG32): another container - poured between them; a source fills it; a burning fuse or a lit light put out.
; carry clear: none of them (spilt there)
lqonthing:
        jsr lqtocont
        bcc .nc
        rts
.nc:    ldz #8                  ; a source
        lda [TG32],z
        pha
        inz
        lda [TG32],z
        tax
        pla
        ldy #1
        jsr lookup
        bcc .keg
        jsr lqfill
        sec
        rts
.keg:   ldx #3                  ; a burning fuse (overlay 37 +15): put out, if the liquid puts out fires
.d:     lda TG32,x
        sta DROPREC,x
        dex
        bpl .d
        lda LQHAS
        beq .light
        jsr liqinfo
        lda LQFLAGS
        and #1
        beq .light
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #37
        jsr ovcall
        bcc .light
        jsr lqself
        jsr lqpour0
        lda #W_KEGDOUSE
        jmp .said
.light: ldz #11                 ; a lit light ($F0xx / $F1xx with bit 0)
        lda [TG32],z
        and #$f0
        cmp #$f0
        bne .no
        lda [TG32],z
        and #$0e
        bne .no
        lda [TG32],z
        and #1
        beq .no
        lda LQHAS
        bne .h
        jsr sayempty
        sec
        rts
.h:     jsr liqinfo
        lda LQFLAGS
        and #1
        beq .no
        ldz #11
        lda [TG32],z
        and #$fe
        sta [TG32],z
        jsr lqpour0
        lda #W_LQDOUSE
.said:  pha
        ldz #8
        lda [TG32],z
        pha
        inz
        lda [TG32],z
        tax
        pla
        jsr nameof
        pla
        ldx #0
        jsr format
        jsr drawview
        jsr promptline
        sec
        rts
.no:    clc
        rts

; poured between two containers (the full one into the empty one). Carry set if TG32 is a liquid container (done)
lqtocont:
        ldx #3                  ; itself: the floor under it
.s:     lda TG32,x
        cmp LQREC,x
        bne .d
        dex
        bpl .s
        bra .no
.d:     ldx #3
.c:     lda TG32,x
        sta SQ32,x
        dex
        bpl .c
        jsr specrec
        bcc .no
        cmp #SP_LIQUID
        beq .yes
.no:    jsr lqself
        clc
        rts
.yes:   jsr lqhasnow            ; what the other holds
        lda LQHAS
        sta LQTHEM
        jsr lqself
        lda LQHAS
        ora LQTHEM
        bne .some
        jsr sayempty            ; both empty
        sec
        rts
.some:  lda LQHAS
        beq .theirs
        lda LQTHEM
        beq .mine
        lda #W_LQFULL           ; both full: "The {other} is full."
        jmp tgsay
.mine:  lda LQHAS               ; from this one into the other
        sta LQL
        ldx #3
.m:     lda LQREC,x
        sta FROM,x
        lda TG32,x
        sta INTO,x
        dex
        bpl .m
        bra .pour
.theirs:
        lda LQTHEM              ; from the other into this one
        sta LQL
        ldx #3
.t:     lda TG32,x
        sta FROM,x
        lda LQREC,x
        sta INTO,x
        dex
        bpl .t
.pour:  ldx #3                  ; the empty one: can it hold it?
.i:     lda INTO,x
        sta SQ32,x
        dex
        bpl .i
        jsr specrec
        lda LQL
        jsr canhold
        bcs .can
        ldz #8
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        jsr nameof
        lda LQL
        jsr cantwho
        lda #W_LQCANT
        ldx #0
        jsr format
        lda #0
        sta USEWHO
        jsr drawview
        jsr promptline
        sec
        rts
.can:   lda SPREC+7             ; its fill sound
        ldx SPREC+8
        jsr sound
        lda LQL
        jsr lqset
        ldx #3                  ; the full one: poured out, no spill
.f:     lda FROM,x
        sta SQ32,x
        dex
        bpl .f
        jsr specrec
        jsr lqpour0
        ldz #8                  ; "You pour {from} into {into}." ({1} the one poured into)
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        jsr nameof
        ldx #3
.w:     lda INTO,x
        sta SQ32,x
        dex
        bpl .w
        lda FMTNAME             ; (the from's name kept)
        pha
        lda FMTNAME+1
        pha
        lda FMTNAME+2
        pha
        lda FMTNAME+3
        pha
        ldz #8
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        jsr nameof
        ldx #3
.wn:    lda FMTNAME,x
        sta WHONAME,x
        dex
        bpl .wn
        pla
        sta FMTNAME+3
        pla
        sta FMTNAME+2
        pla
        sta FMTNAME+1
        pla
        sta FMTNAME
        lda #1
        sta USEWHO
        lda #W_LQPOUR
        ldx #0
        jsr format
        lda #0
        sta USEWHO
        jsr drawview
        jsr promptline
        sec
        rts

; milking (milking.uc): A = the liquid + 1, TG32 the animal
lqmilk: sta LQNEW
        lda LQHAS
        beq .e
        lda #W_LQFULL
        jmp sayname
.e:     lda LQNEW
        jsr canhold
        bcs .ok
        lda LQNEW
        jsr cantwho
        lda #W_LQCANT
        jsr sayname
        lda #0
        sta USEWHO
        rts
.ok:    lda #0                  ; "Hold still..." 3 in 10
        ldx #9
        jsr random
        cmp #3
        bcs .m
        lda #W_HOLDSTILL
        ldx #0
        jsr printsaid
        jsr newline
.m:     ldz #C_NAME             ; "You milk {0}..."
        lda [TG32],z
        pha
        inz
        lda [TG32],z
        tax
        pla
        jsr nameof
        lda #W_YOUMILK
        ldx #0
        jsr format
        jsr drawview
        lda #3                  ; its sound three times, 0.8 seconds apart
        sta BEAT
.b:     lda GVSND
        ldx GVSND+1
        jsr sound
        ldx #48
.w:     jsr tick
        dex
        bne .w
        dec BEAT
        bne .b
        jsr lqself              ; full
        lda LQNEW
        jsr lqset
        jsr newline
        lda #W_GOODGIRL
        ldx #0
        jsr printsaid
        lda GVBARK+1            ; its bark
        cmp #$ff
        beq .q
        jsr newline
        lda GVBARK
        ldx GVBARK+1
        jsr nameof
        lda #W_ECHO
        ldx #0
        jsr format
.q:     lda PARTYN              ; 1 in 3, a member: "Don't we have a quest?"
        beq .o
        lda #0
        ldx #2
        jsr random
        cmp #0
        bne .o
        lda PARTYN
        sec
        sbc #1
        tax
        lda #0
        jsr random
        sta T5
        ldx #3
.p:     lda PARTYP,x
        sta WP,x
        dex
        bpl .p
.pm:    lda T5
        beq .pg
        clc
        lda WP
        adc #64
        sta WP
        bcc .pc
        inc WP+1
.pc:    dec T5
        bra .pm
.pg:    ldz #C_FLAGS
        lda [WP],z
        and #4+32               ; (gone or knocked out: quiet)
        bne .o
        ldz #C_NAME
        lda [WP],z
        pha
        inz
        lda [WP],z
        tax
        pla
        jsr nameof
        ldx #3
.wn:    lda FMTNAME,x
        sta WHONAME,x
        dex
        bpl .wn
        lda #1
        sta USEWHO
        jsr newline
        lda #W_AQUEST
        ldx #0
        jsr format
        lda #0
        sta USEWHO
.o:     jsr drawview
        jmp promptline

sayempty:
        lda #W_LQEMPTY
; A = a word with {0} = the container's name: said, the prompt
sayname:
        pha
        ldx #3
.c:     lda LQREC,x
        sta SQ32,x
        dex
        bpl .c
        ldz #8
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        jsr nameof
        pla
        ldx #0
        jsr format
        jsr drawview
        jmp promptline
; A = a word with {0} = the target's name
tgsay:  pha
        ldz #8
        lda [TG32],z
        pha
        inz
        lda [TG32],z
        tax
        pla
        jsr nameof
        pla
        ldx #0
        jsr format
        jsr drawview
        jsr promptline
        sec
        rts
; A = a word: said, the prompt
say:    ldx #0
        jsr printsaid
        jsr drawview
        jmp promptline

random: sta EXA
        stx EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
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

SN:     .word 0
LQKIND: .byte 0
LQHAS:  .byte 0
LQNEW:  .byte 0
LQTHEM: .byte 0
LQL:    .byte 0
LQX:    .byte 0
LQY:    .byte 0
LQFLAGS: .byte 0
LQSPELL: .word 0
CNTL:   .word 0
GVSND:  .word 0
GVBARK: .word 0
BEAT:   .byte 0
FROM:   .fill 4
INTO:   .fill 4
SPREC:  .fill 64
