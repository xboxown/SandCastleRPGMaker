; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 6 - the verbs (the IIgs's verbs.s, talk.s TalkAt): L Look, G Get,
; U Use, T Talk - "Look-" and a cursor on the Avatar; the cursor keys move it (as far as the view), Return or Space picks the
; cell, Escape (RUN/STOP) gives up. b930: Look ("You see {0}."), Get (a thing beside the Avatar that can be taken: carried;
; its Pick Up / Have events), Use (an event there with a Use page runs; a door beside opens / shuts, "Locked."), Talk (the
; one there talks). Their other cases (containers, books, lights, levers, vehicles, kits, own events) with their systems.
VERB_LOOK = 1
VERB_GET  = 2
VERB_USE  = 3
VERB_TALK = 4
VERB_ATTACK = 7
VERB_MOVE = 6
VERB_DROP = 5
VERB_KEY = 8
        jmp startverb           ; +0 A = the verb
        jmp cursorkey           ; +3 a key while the cursor is up (MODE 4)
        jmp movecounted         ; +6 Move's "How many?" answered: DROPREC the part (overlay 54)
        jmp farpick             ; +9 A = the verb on the cell NX, NY from afar (Telekinesis - spells2.s ETele)
        jmp mousepick           ; +12 the mouse (overlay 56): the cursor onto NX, NY - A 1: what is there (KIND back in OVA)
        jmp mapcursor           ; +15 A = the verb: the map's cursor on the Avatar, no word (Drop's "Where?")
        jmp gridpicked          ; +18 A = the verb: the grid's pick (DROPREC) - Look, Use, Move

; A = the verb: its word and "-", the cursor on the Avatar
startverb:
        sta VERB
        ldx #11
        cmp #VERB_LOOK
        beq .say
        ldx #12
        cmp #VERB_GET
        beq .say
        ldx #13
        cmp #VERB_USE
        beq .say
        ldx #25
        cmp #VERB_ATTACK
        beq .say
        ldx #18
        cmp #VERB_MOVE
        beq .say
        ldx #4
.say:   txa
        ldx #0
        jsr printsaid
        lda #'-'
        jsr drawch
        lda PX
        sta CURX
        lda PY
        sta CURY
        lda #4
        sta MODE
        jsr drawview
        jmp drawcursor

; the grid's pick (verbs.s GridVerb): its name; Look - "You see {0}."; Use - its own Use event, else "Not possible."
; (bags, keys, weapons, food, lights, books: with their ports); Move - "Where?" and the map's cursor (movetarget)
; Move's "How many?" answered (overlay 54): the part (DROPREC) is Move's thing - "Where?" and the map's cursor
movecounted:
        ldx #3
.c:     lda DROPREC,x
        sta MOVEREC,x
        sta OBJREC,x
        dex
        bpl .c
        lda #1
        sta MOVEST
        lda #16                 ; Where?
        ldx #0
        jsr printsaid
        lda #' '
        jsr drawch
        lda #VERB_MOVE
        jmp mapcursor

gridpicked:
        sta VERB
        ldx #3
.c:     lda DROPREC,x
        sta OBJREC,x
        sta FP32,x
        dex
        bpl .c
        lda #3
        sta KIND
        ldz #8
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jsr namenumber
        ldx #3
.n:     lda FMTNAME,x
        sta TP32,x
        dex
        bpl .n
        lda TXTCOL
        jsr setcolor
        jsr printword
        lda VERB
        cmp #VERB_MOVE
        bne .nm
        ldx #3
.m:     lda OBJREC,x
        sta MOVEREC,x
        dex
        bpl .m
        lda #1
        sta MOVEST
        ldx #3                  ; a stack: "How many?" first (overlay 54 - fight2.s MoveAsk)
.qa1:  lda MOVEREC,x
        sta DROPREC,x
        dex
        bpl .qa1
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #54
        jsr ovcall
        bcc .qb1
        rts
.qb1:
        lda #' '
        jsr drawch
        lda #16                 ; Where?
        ldx #0
        jsr printsaid
        lda #' '
        jsr drawch
        lda #VERB_MOVE
        jmp mapcursor
.nm:    jsr newline
        lda VERB
        cmp #VERB_LOOK
        bne .use
        lda #7                  ; You see {0}.
        ldx #0
        jsr format
        jmp promptline
.use:   lda #0                  ; the keychain: as a key (overlay 36 - travel.s)
        sta RINGON
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #36
        jsr ovcall
        bcc .nrg
        lda #1
        sta RINGON
        bra .key
.nrg:   ldx #3                  ; (FP32 again: the thing)
.f:     lda OBJREC,x
        sta FP32,x
        dex
        bpl .f
        ldz #7                  ; a key (512) or a lockpick (1024): "On what?" and the map's cursor (keys.s KeyPicked)
        lda [FP32],z
        and #2+4
        beq .nkey
.key:
        lda #' '
        jsr drawch
        lda #46
        ldx #0
        jsr printsaid
        lda #' '
        jsr drawch
        lda #VERB_KEY
        jmp mapcursor
.nkey:
        lda #<(OV+33)           ; a carried bag: open in the grid, or shut (overlay 8)
        sta OVTGT
        lda #>(OV+33)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jsr ovcall
        bcc .nbag
        rts
.nbag:  lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #36
        jsr ovcall
        bcs .spd2               ; a special thing (overlay 36: DROPREC the picked; 37 kegs, windows)
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #37
        jsr ovcall
        bcs .spd2
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #40
        jsr ovcall
        bcs .spd2
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #41
        jsr ovcall
        bcc .nsp2
.spd2:  rts
.nsp2:  ldx #3
.f2:    lda OBJREC,x
        sta FP32,x
        dex
        bpl .f2
        jsr islight              ; a light: lit / put out (overlay 16)
        bcc .nlt2
        jmp uselight
.nlt2:  jsr istext               ; a book: read (overlay 18)
        bcc .ntx2
        jsr newline
        jmp readit
.ntx2:  ldz #11                 ; food (Other $C4xx): eaten (overlay 23)
        lda [FP32],z
        and #$fc
        cmp #$c4
        bne .nfd
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #23
        jmp ovcall
.nfd:  ldz #11                 ; a weapon or armour (Other: kind bits 14-15, not a special $Dxxx): worn / put away
        lda [FP32],z
        cmp #$ff
        beq .own
        and #$c0
        beq .own
        lda [FP32],z
        and #$f0
        cmp #$d0
        beq .own
        jsr newline
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jmp ovcall
.own:   jsr ownthing            ; Execute On Use Self (26 - b1097), then its own Use event
        lda #26
        jsr objevqueue
        bcs .ogo
        jsr ownthing
        lda #T_USED
        jsr objevqueue
        bcs .ogo
        ldx #3                  ; a kite: up it goes (overlay 62 - b1147)
.kd1:   lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .kd1
        lda #<(OV+36)
        sta OVTGT
        lda #>(OV+36)
        sta OVTGT+1
        lda #1
        sta OVA
        lda #62
        jsr ovcall
        bcs .kgo
        jmp .uon
.kgo:   rts
.ogo:
        jsr promptline
        jmp runqueue
.uon:   ldx #3                  ; anything else: used on something - "On what?" (overlay 41 - ownev.s StartUseOn)
.uo:    lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .uo
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #41
        jsr ovcall
        rts
.np:    lda #9
        ldx #0
        jsr format
        jmp promptline

mapcursor:
        cmp #VERB_TALK          ; only the Avatar talks (overlay 30)
        bne .mc
        ldx SOLOCTL
        beq .mc
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
        rts
.mc:    sta VERB
        lda PX
        sta CURX
        lda PY
        sta CURY
        lda #4
        sta MODE
        jsr drawview
        jmp drawcursor

; the crosshairs sprite on the cursor's cell (System Settings > Mouse Pointers - verbs.s DrawCursor, b1049); none: a frame round
; it in the keyword colour
drawcursor:
        lda CURX
        sta MX
        lda #0
        sta MX+1
        lda CURY
        sta MY
        lda #0
        sta MY+1
        jsr inview
        bcs .in
        rts
.in:    lda CROSSSPR+1
        cmp #$ff
        beq .fr
        lda CROSSSPR
        sta SPR
        lda CROSSSPR+1
        sta SPR+1
        jmp drawspr
.fr:    lda KWCOL
        jsr colmap16
        sta PIX
        lda COL                 ; its corner: VX + COL x 16, VY + ROW x 16
        asl a
        asl a
        asl a
        asl a
        clc
        adc VXL
        sta FX0
        lda #0
        adc #0
        sta FX0+1
        lda ROW
        asl a
        asl a
        asl a
        asl a
        clc
        adc VYL
        sta FY0
        ldx #0                  ; the top and bottom rows
.h:     txa
        clc
        adc FX0
        sta XX
        lda FX0+1
        adc #0
        sta XX+1
        lda FY0
        sta YY
        phx
        jsr plot
        plx
        lda FY0
        clc
        adc #15
        sta YY
        phx
        jsr plot
        plx
        inx
        cpx #16
        bne .h
        ldx #0                  ; the left and right columns
.v:     txa
        clc
        adc FY0
        sta YY
        lda FX0
        sta XX
        lda FX0+1
        sta XX+1
        phx
        jsr plot
        plx
        clc
        lda FX0
        adc #15
        sta XX
        lda FX0+1
        adc #0
        sta XX+1
        phx
        jsr plot
        plx
        inx
        cpx #16
        bne .v
        rts
; the MEGA65 colour of IIgs colour A ($FF: the brightest)
colmap16:
        cmp #16
        bcc .m
        lda #1
        rts
.m:     tax
        lda COLMAP,x
        rts

; a key while the cursor is up
cursorkey:
        cmp #27                 ; Escape / RUN-STOP: given up
        beq .esc
        cmp #3
        bne .k1
.esc:   lda #0
        sta MODE
        sta MOVEST              ; (Move's thing let go)
        jsr drawview
        jmp promptline
.k1:    cmp #9                  ; Tab: the grid's cursor (Look, Use, Move's first pick - overlay 8)
        bne .k1b
        lda VERB
        cmp #VERB_LOOK
        beq .tab
        cmp #VERB_USE
        beq .tab
        cmp #VERB_MOVE
        bne .kx
        lda MOVEST
        bne .kx
.tab:   lda VERB
        sta GVERB
        lda #0
        sta MODE
        jsr drawview
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jmp ovcall
.kx:    rts
.k1b:   cmp #13
        beq .pick
        cmp #' '
        beq .pick
        ldx #0                  ; the cursor keys: dx, dy
        ldy #$ff
        cmp #145
        beq .mv
        ldy #1
        cmp #17
        beq .mv
        ldy #0
        ldx #1
        cmp #29
        beq .mv
        ldx #$ff
        cmp #157
        beq .mv
        rts
.mv:    stx T3
        sty T4
        clc                     ; as far as the view
        lda CURX
        adc T3
        sta T5
        sec
        sbc PX
        jsr absa
        cmp HALFC
        beq .x
        bcs .y
.x:     lda T5
        sta CURX
.y:     clc
        lda CURY
        adc T4
        sta T5
        sec
        sbc PY
        jsr absa
        cmp HALFR
        beq .yy
        bcs .draw
.yy:    lda T5
        sta CURY
.draw:  jsr drawview
        jmp drawcursor
.pick:  lda #0
        sta MODE
        jsr drawview            ; the cursor gone
        jmp pickcell
absa:   bpl .p
        eor #$ff
        clc
        adc #1
.p:     rts

; what is on the cursor's cell: KIND (0 the ground, 1 the Avatar, 2 a character - CHRREC, 3 an object - OBJREC), FMTNAME
whatisthere:
        lda CURX
        cmp PX
        bne .chars
        lda CURY
        cmp PY
        bne .chars
        lda #1
        sta KIND
        jsr avname
        jmp fmtfp
.chars: jsr chrat               ; a character there (not dead)
        bcc .objs
        lda #2
        sta KIND
        ldx #3
.cr:    lda FP32,x
        sta CHRREC,x
        dex
        bpl .cr
        ldz #14
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jmp namenumber
.objs:  lda #0                  ; the topmost thing: the last one there
        sta KIND
        ldx #3
.p:     lda OBJS,x
        sta FP32,x
        dex
        bpl .p
        lda OBJN
        sta CNT2
        lda OBJN+1
        sta CNT2+1
.o:     lda CNT2
        ora CNT2+1
        beq .found
        ldz #6                  ; not carried, gone, inside, on another map
        lda [FP32],z
        and #96
        bne .on
        inz
        lda [FP32],z
        and #$f1
        cmp CURBITS
        bne .on
        ldz #0
        lda [FP32],z
        cmp CURX
        bne .on
        inz
        lda [FP32],z
        bne .on
        inz
        lda [FP32],z
        cmp CURY
        bne .on
        inz
        lda [FP32],z
        bne .on
        lda #3
        sta KIND
        ldx #3
.ok:    lda FP32,x
        sta OBJREC,x
        dex
        bpl .ok
.on:    clc
        lda FP32
        adc #16
        sta FP32
        bcc .oc
        inc FP32+1
        bne .oc
        inc FP32+2
.oc:    lda CNT2
        bne .od
        dec CNT2+1
.od:    dec CNT2
        bra .o
.found: lda KIND
        beq .ground
        ldx #3
.f:     lda OBJREC,x
        sta FP32,x
        dex
        bpl .f
        ldz #8                  ; the thing's name
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jmp namenumber
.ground:
        lda CURX                ; the tile's own name, or "nothing"
        sta MX
        lda #0
        sta MX+1
        lda CURY
        sta MY
        lda #0
        sta MY+1
        jsr cellat              ; X low, A high: the tile = A & $1F, X
        and #$1f
        sta T4
        txa
        asl a
        sta T3
        rol T4
        clc                     ; TFLAGS + TILEN + tile x 2
        lda TFLAGS
        adc TILEN
        sta FP32
        lda TFLAGS+1
        adc TILEN+1
        sta FP32+1
        lda TFLAGS+2
        adc #0
        sta FP32+2
        lda TFLAGS+3
        adc #0
        sta FP32+3
        clc
        lda FP32
        adc T3
        sta FP32
        lda FP32+1
        adc T4
        sta FP32+1
        bcc .tn
        inc FP32+2
.tn:    ldz #0
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
; A (low), X (high) = a name's number ($FFFF: "nothing") -> FMTNAME
namenumber:
        cmp #$ff
        bne .n
        cpx #$ff
        bne .n
        lda #5                  ; (word 5: nothing)
        ldx #0
        ldy #0
        jsr strof
        bra .t
.n:     ldy #1
        jsr strof
.t:     ldx #3
.c:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .c
        rts
fmtfp:  ldx #3
.c:     lda FP32,x
        sta FMTNAME,x
        dex
        bpl .c
        rts

; carry set: a character (not dead) at CURX, CURY - FP32 its record
chrat:  ldx #3
.p:     lda CHRS,x
        sta FP32,x
        dex
        bpl .p
        lda CHRN
        sta CNT2
        lda CHRN+1
        sta CNT2+1
.l:     lda CNT2
        ora CNT2+1
        beq .no
        ldz #6
        lda [FP32],z
        and #4
        bne .n
        ldz #0
        lda [FP32],z
        cmp CURX
        bne .n
        inz
        lda [FP32],z
        bne .n
        inz
        lda [FP32],z
        cmp CURY
        bne .n
        inz
        lda [FP32],z
        bne .n
        sec
        rts
.n:     clc
        lda FP32
        adc #64
        sta FP32
        bcc .c
        inc FP32+1
        bne .c
        inc FP32+2
.c:     lda CNT2
        bne .d
        dec CNT2+1
.d:     dec CNT2
        bra .l
.no:    lda CURX                ; a Character Kit creature's body there: its leader (overlay 63 +6 - b1178)
        sta MX
        lda #0
        sta MX+1
        sta MY+1
        lda CURY
        sta MY
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #63
        jsr ovcall
        bcc .no2
        ldx #3
.wp:    lda WP,x
        sta FP32,x
        dex
        bpl .wp
        sec
        rts
.no2:   clc
        rts

; carry set: the cursor is beside the Avatar (or on it)
nextto: lda FARUSE              ; (from afar: as if beside it)
        beq .nt
        sec
        rts
.nt:    lda CURX
        sec
        sbc PX
        jsr absa
        cmp #2
        bcs .no
        lda CURY
        sec
        sbc PY
        jsr absa
        cmp #2
        bcs .no
        sec
        rts
.no:    clc
        rts

farpick:
        sta VERB
        lda NX
        sta CURX
        lda NY
        sta CURY
        lda #1
        sta FARUSE
        jsr pickcell
        lda #0
        sta FARUSE
        rts
; the cursor's cell picked: the verb on what is there
pickcell:
        jsr whatisthere
        lda VERB
        cmp #VERB_TALK
        bne .named
        lda KIND
        cmp #2
        bne .named
        jmp talkat
.named: ldx #3                  ; "Look-" and the name
.c:     lda FMTNAME,x
        sta TP32,x
        dex
        bpl .c
        lda TXTCOL
        jsr setcolor
        lda VERB                ; (Drop: the thing's name is up already)
        cmp #VERB_DROP
        bne .pw
        jsr newline
        jmp drophere
.pw:    jsr printword
        lda VERB
        cmp #VERB_MOVE
        bne .nl
        lda MOVEST
        bne .mt
        jmp movefirst
.mt:    jsr newline
        jmp movetarget
.nl:    jsr newline
        lda VERB
        cmp #9                  ; Cast's target (overlay 17: the character in DEFP)
        bne .ncs
        lda CURX                ; (its spot: NX, NY)
        sta NX
        lda CURY
        sta NY
        ldx #3
.cd:    lda CHRREC,x
        sta DEFP,x
        dex
        bpl .cd
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda KIND
        sta OVA
        lda #17
        jmp ovcall
.ncs:   lda VERB
        cmp #11                 ; a pet's order (overlay 19 waits for it): what is there, where
        bne .nor
        ldx #3
.oq:    lda OBJREC,x
        ldy KIND
        cpy #2
        bne .oq2
        lda CHRREC,x
.oq2:   sta DROPREC,x
        dex
        bpl .oq
        lda CURX
        sta NX
        lda CURY
        sta NY
        lda KIND
        sta PTKIND
        lda #1
        sta PTPICK
        lda #0
        sta MODE
        rts
.nor:   lda VERB
        cmp #12                 ; a liquid poured (overlay 40), Use On (10 - overlay 41): on DROPREC - the character or thing there
        beq .pqo
        cmp #10
        lbne .npo
.pqo:
        ldx #3
.pq:    lda OBJREC,x
        ldy KIND
        cpy #2
        bne .pq2
        lda CHRREC,x
.pq2:   sta DROPREC,x
        dex
        bpl .pq
        lda CURX                ; (and the cell: NX, NY)
        sta NX
        lda CURY
        sta NY
        lda KIND                ; used on someone or a thing: within reach, else Out of range! (issues.odt 2026-12-29 - b1085)
        cmp #2
        bcc .pqr
        cmp #4
        bcs .pqr
        jsr nextto
        bcs .pqr
        lda #10
        ldx #0
        jsr format
        jmp promptline
.pqr:   lda VERB
        cmp #10
        bne .pq40
        lda KIND                ; Use a thing on a holder: on one of its spots (spots.s SpotUseOn - b1121)
        cmp #3
        bne .pqt
        ldx #3
.sux:   lda DROPREC,x
        sta SUHOLD,x
        lda USEREC,x
        sta DROPREC,x
        dex
        bpl .sux
        jsr spdropat
        bcc .sun
        ldx #3
.sum:   lda DROPREC,x
        sta MOVEREC,x
        dex
        bpl .sum
        jsr dropsaid
        jsr drawview
        jsr invagain
        jsr promptline
        jmp runqueue
.sun:   ldx #3
.suq:   lda SUHOLD,x
        sta DROPREC,x
        dex
        bpl .suq
.pqt:   lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda KIND
        sta OVA
        lda #41
        jsr ovcall
        rts
.pq40:
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda KIND
        sta OVA
        lda #40
        jsr ovcall
        rts
.npo:   lda VERB
        cmp #VERB_KEY
        bne .nk
        jmp keypicked
.nk:    lda VERB
        cmp #VERB_ATTACK
        bne .nat
        jmp attackpicked
.nat:   lda VERB
        cmp #VERB_LOOK
        bne .get
        lda #7                  ; You see {0}.
        ldx #0
        jsr format
        lda KIND                ; a thing beside the Avatar: searched too (Nuvie lookAtCursor) - a container spills
        cmp #3
        bne .lpp
        jsr nextto
        bcc .lpp
        jsr newline
        jsr objflags
        and #128+8
        cmp #128
        bne .lnone
        jmp searchspill
.lnone: lda #20                 ; Searching here, you find nothing.
        ldx #0
        jsr format
.lpp:   jmp promptline
.get:   cmp #VERB_GET
        lbne .use
        lda KIND
        cmp #3
        lbne .np
        lda KITN                ; a piece of an Object Kit: the whole body folded into its first piece (overlay 46)
        beq .nkit
        ldx #3
.kq:    lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .kq
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #46
        jsr ovcall
        ldx #3
.kr:    lda DROPREC,x
        sta OBJREC,x
        dex
        bpl .kr
.nkit:
        jsr nextto              ; (only beside it: else the usual answers below)
        bcc .nspg
        jsr spgetoff            ; a holder with things on it: its last thing laid on its cell - Get goes on with that (b1110)
        bcc .nspg
        ldx #3                  ; the holder's own By Item Taken Off (29)
.sh:    lda OBJREC,x
        pha
        lda SPHREC,x
        sta OBJREC,x
        dex
        bpl .sh
        jsr ownthing
        lda #29
        jsr objevqueue
        ldx #0
.sr:    pla
        sta OBJREC,x
        inx
        cpx #4
        bne .sr
        jsr objflags            ; "{1} gets {0}." - the thing's name, not the holder's
        ldz #8
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jsr namenumber
.nspg:
        jsr objflags
        and #2                  ; can be taken
        lbeq .np
        jsr nextto
        lbcc .rg
        ldx #3                  ; too heavy for him? (overlay 8 - moves.s WeightCheck, b1045)
.lq:    lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .lq
        lda #$ff
        sta ACTGX
        sta ACTGY
        lda #<(OV+36)
        sta OVTGT
        lda #>(OV+36)
        sta OVTGT+1
        lda #8
        jsr ovcall
        bcs .light
        jsr newline
        jmp promptline
.light: lda #<(OV+21)           ; whose is it? (theft - overlay 62, b1144)
        sta OVTGT
        lda #>(OV+21)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #62
        jsr ovcall
        jsr objflags            ; carried now (the Avatar's): off the map (no map bits, no slot)
        ora #64
        sta [FP32],z
        inz
        lda [FP32],z
        and #$0e
        sta [FP32],z
        ldz #14
        lda #$ff
        sta [FP32],z
        inz
        sta [FP32],z
        ldz #8                  ; its Pick Up and Have events (events.s PickedEvents)
        lda [FP32],z
        sta EVITEM
        inz
        lda [FP32],z
        sta EVITEM+1
        lda CURX
        sta QEX
        lda CURY
        sta QEY
        lda #T_PICK
        jsr queueevent
        lda #1
        sta QEALL
        lda #T_HAVE
        jsr queueevent
        jsr ownthing            ; its own By Pickup event (ownev.s)
        lda #T_PICK
        jsr objevqueue
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #54
        jsr ovcall          ; a stack of it carried: joins that (overlay 54 - qty.s QtyCanJoin)
        lda #8                  ; {1} gets {0}.
        ldx #0
        jsr format
        jsr drawview
        jsr invagain
        lda #<(OV+24)           ; seen taking what isn't ours? (overlay 62 - b1144)
        sta OVTGT
        lda #>(OV+24)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #62
        jsr ovcall
        jsr promptline
        jmp runqueue
.np:    lda #9                  ; Not possible.
        bra .say
.rg:    lda #10                 ; Out of range.
.say:   ldx #0
        jsr format
        jmp promptline
.use:   cmp #VERB_USE
        lbne .talk
        jsr useevent            ; an event there with a Use page: it, not the thing
        bcc .nuse
        rts
.nuse:  lda KIND                ; on yourself while riding: off, beside it (overlay 39)
        cmp #1
        bne .nme
        lda RIDEON
        beq .nme
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #39
        jsr ovcall
        rts
.nme:   lda KIND
        cmp #2                  ; someone: its own Use event, else Not possible
        bne .nchr
        ldx #3
.cw:    lda CHRREC,x
        sta WP,x
        dex
        bpl .cw
        lda #T_USED
        jsr charevqueue
        bcc .np
        jmp runqueue
.nchr:  cmp #3
        bne .np
        jsr nextto
        bcc .rg
        jsr ownthing            ; Execute On Use Self (26 - b1097), then its own Use event
        lda #26
        jsr objevqueue
        bcs .sgo
        jsr ownthing
        lda #T_USED
        jsr objevqueue
        bcs .sgo
        ldx #3                  ; a kite: up it goes (overlay 62 - b1147)
.kd2:   lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .kd2
        lda #<(OV+36)
        sta OVTGT
        lda #>(OV+36)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #62
        jsr ovcall
        bcc .nown
        rts
.sgo:   jmp runqueue
.nown:  ldx #3                  ; a vehicle's controls or seat (overlay 26)
.vh:    lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .vh
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #26
        jsr ovcall
        bcc .nveh
        rts
.nveh:  jsr chairuse             ; a chair: onto it - or "You can't get to ... from here." (b1147)
        bcc .nchr2
        rts
.nchr2: ldx #3                  ; a special thing: a wand, potion, sextant, clock, map (overlay 36)
.sp:    lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .sp
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #36
        jsr ovcall
        bcs .spd
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #37
        jsr ovcall
        bcs .spd
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #38
        jsr ovcall
        bcs .spd
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #39
        jsr ovcall
        bcs .spd
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #40
        jsr ovcall
        bcs .spd
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #41
        jsr ovcall
        lbcc .nsp
.spd:   rts
.nsp:   jsr objflags            ; a special ($Dxxx): a bed? (overlay 23)
        ldz #11
        lda [FP32],z
        and #$f0
        cmp #$d0
        bne .nbd
        ldx #3
.bd:    lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .bd
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #23
        jsr ovcall
        bcc .nbd
        rts
.nbd:   jsr islight              ; a light: lit / put out (overlay 16)
        bcc .nlt
        jmp uselight
.nlt:   jsr istext               ; a book or sign: read (overlay 18)
        bcc .ntx
        jmp readit
.ntx:   jsr objflags            ; a container: locked, else it spills
        and #128
        beq .ndoor
        jsr objflags
        and #8
        beq .spill
        lda #14
        lbra .say
.spill: jmp searchspill
.ndoor: jsr objflags            ; a door
        and #4
        lbeq .np
        jsr objflags
        and #8
        beq .open
        lda #14                 ; Locked.
        lbra .say
.open:  lda DOORN               ; one that isn't opened by hand (overlay 49)
        beq .obh
        ldx #3
.nbq:   lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .nbq
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #49
        jsr ovcall
        bcc .obh
        rts
.obh:   jsr objflags            ; open <-> shut: its looks swap, it stops walkers only shut
        eor #16+1
        sta [FP32],z
        ldz #4
        lda [FP32],z
        sta T3
        inz
        lda [FP32],z
        sta T4
        ldz #10
        lda [FP32],z
        ldz #4
        sta [FP32],z
        ldz #11
        lda [FP32],z
        ldz #5
        sta [FP32],z
        ldz #10
        lda T3
        sta [FP32],z
        inz
        lda T4
        sta [FP32],z
        lda #1
        sta DRHAND
        lda DOORN               ; its sound, its motion, its double door (overlay 49 - door.s DoorMoved)
        beq .dmz
        ldx #3
.dmq:   lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .dmq
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #49
        jsr ovcall
.dmz:
        jsr drawview
        jmp promptline
.talk:  lda KIND                ; Talk at no one
        cmp #1
        lbne .np
        lda #6                  ; talking to yourself?
        lbra .say

; OEOBJ / OENAME = the picked thing (OBJREC) and its name (for objevqueue)
ownthing:
        jsr objflags
        ldx #3
.c:     lda OBJREC,x
        sta OEOBJ,x
        dex
        bpl .c
        ldz #8
        lda [FP32],z
        sta OENAME
        inz
        lda [FP32],z
        sta OENAME+1
        rts

; Attack: someone there within the Avatar's reach (1 if none) - the Avatar strikes them (overlay 7); else "Not possible."
; / "Out of range." (weapons from afar, things: with combat's port)
attackpicked:
        lda KIND
        cmp #2
        beq .who
        cmp #3                  ; a thing within reach: struck (overlay 14 - break.s)
        bne .np
        jsr nextto
        bcc .far
        ldx #3
.dr:    lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .dr
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #14
        jsr ovcall
        jmp fightturn
.far:   lda #10
        bra .say
.np:    lda #9
        bra .say
.who:   lda CURX
        sec
        sbc PX
        jsr absa
        sta T5
        lda CURY
        sec
        sbc PY
        jsr absa
        cmp T5
        bcs .m
        lda T5
.m:     sta T5
        lda AVREC+C_REACH
        bne .r
        lda #1
.r:     cmp T5
        bcs .go
        lda #10
.say:   ldx #0
        jsr format
        jmp promptline
.go:    lda #1                  ; Attack starts combat (as Windows)
        sta COMBATON
        lda #<AVREC
        sta ATKP
        lda #>AVREC
        sta ATKP+1
        lda #0
        sta ATKP+2
        sta ATKP+3
        ldx #3
.c:     lda CHRREC,x
        sta DEFP,x
        dex
        bpl .c
        jsr strikec
        jsr drawview
        jsr promptline
        jmp fightturn           ; (the world's turn after the Avatar's)
C_REACH = 42

; the mouse's click (mouse.s): the verb's cursor onto NX, NY, drawn there; A = 1: only what is there - KIND back
mousepick:
        pha
        lda NX
        sta CURX
        lda NY
        sta CURY
        pla
        cmp #1
        bne .c
        jsr whatisthere
        lda KIND
        rts
.c:     jsr drawview
        jsr drawcursor
        lda #0
        rts

; ---- Move (verbs.s MapFirst / MapTarget): a thing beside the Avatar that can be taken, "Where?", then one square on from it
; (a carried thing: within 5 of the Avatar) - onto the Avatar (carried), into a container there, or onto ground that can be
; walked with nothing solid and no one there ("{1} drops {0}." if it was carried or inside). (A member's: with the party;
; By Pushed / Moved own events: with the kits' port.)
movefirst:
        lda KIND
        cmp #3
        bne .np
        jsr objflags
        and #2
        beq .np
        jsr nextto
        bcc .far
        ldx #3
.k:     lda OBJREC,x
        sta MOVEREC,x
        dex
        bpl .k
        ldx #3                  ; a stack: "How many?" first (overlay 54 - fight2.s MoveAsk)
.qa2:  lda MOVEREC,x
        sta DROPREC,x
        dex
        bpl .qa2
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #54
        jsr ovcall
        bcc .qb2
        rts
.qb2:
        lda #' '
        jsr drawch
        lda #16                 ; Where?
        ldx #0
        jsr printsaid
        lda #' '
        jsr drawch
        lda #1
        sta MOVEST
        lda #4
        sta MODE
        jsr drawview
        jmp drawcursor
.np:    jsr newline
        lda #9
        bra .say
.far:   jsr newline
        lda #10
.say:   ldx #0
        jsr format
        jmp promptline

movetarget:
        lda #0
        sta MOVEST
        jsr moverec             ; FP32 = the thing
        ldz #6
        lda [FP32],z
        and #64
        sta WASIN
        inz
        lda [FP32],z
        and #1
        ora WASIN
        sta WASIN
        bne .carried
        ldz #0                  ; on the map: one square on from it
        lda [FP32],z
        sec
        sbc CURX
        jsr absa
        cmp #2
        bcs .far
        ldz #2
        lda [FP32],z
        sec
        sbc CURY
        jsr absa
        cmp #2
        bcs .far
        bra .near
.carried:
        lda CURX
        sec
        sbc PX
        jsr absa
        cmp #6
        bcs .far
        lda CURY
        sec
        sbc PY
        jsr absa
        cmp #6
        bcs .far
.near:  lda KIND
        cmp #1
        bne .k2
        jmp topack
.k2:    cmp #2
        bne .k3
        jmp givetochr           ; onto a member: theirs (owner.s GiveToChr)
.k3:    cmp #3
        bne .ground
        jsr objflags            ; a container there (not the thing itself)
        and #128
        beq .ground
        ldx #3
.s:     lda OBJREC,x
        cmp MOVEREC,x
        bne .into
        dex
        bpl .s
        bra .ground
.into:  jmp intocontainer
.far:   lda #10
        bra .say
.np:    lda #9
.say:   ldx #0
        jsr format
        jmp movedone
.ground:
        lda CURX                ; ground that can be walked, nothing solid, no one there
        sta MX
        sta NX
        lda #0
        sta MX+1
        sta MY+1
        lda CURY
        sta MY
        sta NY
        jsr cellat
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta P32
        lda TFLAGS+1
        adc T4
        sta P32+1
        lda TFLAGS+2
        adc #0
        sta P32+2
        lda TFLAGS+3
        sta P32+3
        ldz #0
        lda [P32],z
        and #1
        beq .np
        jsr solidat
        bcs .np
        jsr moverec
        ldz #0                  ; there: on this map, neither carried nor inside
        lda CURX
        sta [FP32],z
        inz
        lda #0
        sta [FP32],z
        inz
        lda CURY
        sta [FP32],z
        inz
        lda #0
        sta [FP32],z
        ldz #6
        lda [FP32],z
        and #$ff-64
        sta [FP32],z
        inz
        lda [FP32],z
        and #$0e
        ora CURBITS
        sta [FP32],z
        ldz #14
        lda #$ff
        sta [FP32],z
        inz
        sta [FP32],z
        lda WASIN
        beq movedone
        jsr dropsaid            ; {1} drops {0}.
movedone:
        lda #0
        sta MOVEST
        jsr drawview
        jsr invagain
        jmp promptline
; the Carried Items grid drawn again (overlay 8)
invagain:
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jmp ovcall

; onto the Avatar: carried (not if it is already)
topack: jsr moverec
        ldz #6
        lda [FP32],z
        and #64
        beq .ok
        ldz #14
        lda [FP32],z
        inz
        and [FP32],z
        cmp #$ff
        bne .ok
        lda #9
        ldx #0
        jsr format
        jmp movedone
.ok:    ldz #6
        lda [FP32],z
        ora #64
        sta [FP32],z
        inz
        lda [FP32],z
        and #$0e
        sta [FP32],z
        ldz #14
        lda #$ff
        sta [FP32],z
        inz
        sta [FP32],z
        jmp movedone

; Move onto a character (CHRREC): a member gets it - "{1} gets {0}."; anyone else: Not possible
givetochr:
        lda CHRREC+2            ; a member: bank 5, PARTYT .. + 8 x 64
        cmp #5
        bne .np
        lda CHRREC+1
        cmp #>PARTYT
        bcc .np
        cmp #(>PARTYT)+2
        bcs .np
        jsr moverec
        ldz #6                  ; carried, not worn, not in a bag
        lda [FP32],z
        ora #64
        sta [FP32],z
        inz
        lda [FP32],z
        and #$0e
        sta [FP32],z
        ldx #3
.c:     lda CHRREC,x
        sta WP,x
        dex
        bpl .c
        ldz #58                 ; their code
        lda [WP],z
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ldz #60
        ora [WP],z
        ldz #14
        sta [FP32],z
        ldz #58
        lda [WP],z
        lsr a
        lsr a
        ora #$80
        ldz #15
        sta [FP32],z
        jsr wpname              ; {1} them, {0} the thing
        ldz #8
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jsr namenumber
        lda #1
        sta USEWHO
        lda #69                 ; {1} gets {0}.
        ldx #0
        jsr format
        lda #0
        sta USEWHO
        jmp movedone
.np:    lda #9
        ldx #0
        jsr format
        jmp movedone

; into the container OBJREC (not locked; never into itself or what it holds)
intocontainer:
        jsr objflags
        and #8
        beq .ok
        lda #14                 ; Locked.
        ldx #0
        jsr format
        jmp movedone
.ok:    sec                     ; its number: (OBJREC - OBJS) / 16
        lda OBJREC
        sbc OBJS
        sta INTO
        lda OBJREC+1
        sbc OBJS+1
        sta INTO+1
        ldx #4
.dv:    lsr INTO+1
        ror INTO
        dex
        bne .dv
        lda OBJREC              ; what holds the container, up the chain: never the thing
        sta FP32
        lda OBJREC+1
        sta FP32+1
        lda OBJREC+2
        sta FP32+2
        lda OBJREC+3
        sta FP32+3
        ldy #16
.up:    ldx #3
.cmp:   lda FP32,x
        cmp MOVEREC,x
        bne .nx
        dex
        bpl .cmp
        lda #9
        ldx #0
        jsr format
        jmp movedone
.nx:    ldz #7
        lda [FP32],z
        and #1
        beq .in
        ldz #14                 ; its holder: OBJS + in x 16
        lda [FP32],z
        sta T3
        inz
        lda [FP32],z
        sta T4
        ldx #4
.ml:    asl T3
        rol T4
        dex
        bne .ml
        clc
        lda OBJS
        adc T3
        sta FP32
        lda OBJS+1
        adc T4
        sta FP32+1
        lda OBJS+2
        adc #0
        sta FP32+2
        lda OBJS+3
        sta FP32+3
        dey
        bne .up
.in:    jsr moverec
        ldz #6
        lda [FP32],z
        and #$ff-64
        sta [FP32],z
        inz
        lda [FP32],z
        ora #1
        sta [FP32],z
        ldz #0
        lda #$ff
        sta [FP32],z
        inz
        sta [FP32],z
        inz
        sta [FP32],z
        inz
        sta [FP32],z
        ldz #14
        lda INTO
        sta [FP32],z
        inz
        lda INTO+1
        sta [FP32],z
        jmp movedone

; {1} drops {0}: {1} the Avatar, {0} the thing
dropsaid:
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        jsr wpname
        jsr moverec
        ldz #8
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jsr namenumber
        lda #17
        ldx #0
        jmp format
; the key's (DROPREC) cell picked (keys.s KeyOn): a door or container beside the Avatar - overlay 14 (DEFP: it)
keypicked:
        lda RINGON              ; the keychain on the Avatar: every key carried onto it (overlay 36)
        beq .kp
        lda KIND
        cmp #1
        bne .kp
        lda #0
        sta RINGON
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #36
        jsr ovcall
        rts
.kp:    lda KIND
        cmp #3
        bne .np
        jsr objflags
        and #4+128
        beq .np
        jsr nextto
        bcs .near
        lda #10                 ; Out of range!
        bra .say
.np:    lda #9
.say:   ldx #0
        jsr format
        jmp promptline
.near:  ldx #3
.c:     lda OBJREC,x
        sta DEFP,x
        dex
        bpl .c
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #14
        jmp ovcall

; ---- Drop's pick on the map (inventory.s DropHere): within 5 of the Avatar, ground that can be walked, nothing solid and no
; one there - on the map there, no one's; its Drop events (the map's, its own); "{1} drops {0}."
drophere:
        lda CURX
        sec
        sbc PX
        jsr absa
        cmp #6
        lbcs .far
        lda CURY
        sec
        sbc PY
        jsr absa
        cmp #6
        lbcs .far
        jsr spdropat            ; onto a holder there: a free spot that takes it (spots.s SpotDropAt - b1112)
        bcc .nspd
        ldx #3                  ; "{1} drops {0}." - the thing (dropsaid reads MOVEREC)
.spm:   lda DROPREC,x
        sta MOVEREC,x
        dex
        bpl .spm
        jsr dropsaid
        jsr drawview
        jsr invagain
        jsr promptline
        jmp runqueue
.nspd:  lda CURX
        sta MX
        sta NX
        lda #0
        sta MX+1
        sta MY+1
        lda CURY
        sta MY
        sta NY
        jsr cellat
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta P32
        lda TFLAGS+1
        adc T4
        sta P32+1
        lda TFLAGS+2
        adc #0
        sta P32+2
        lda TFLAGS+3
        sta P32+3
        ldz #0
        lda [P32],z
        and #1
        lbeq .no
        lda CURX                ; not onto the Avatar
        cmp PX
        bne .ok
        lda CURY
        cmp PY
        lbeq .no
.ok:    jsr solidat
        lbcs .no
        lda PX                  ; not through a wall (linetest.s LineClear - overlay 61, b1120)
        sta LCX0
        lda PY
        sta LCY0
        lda CURX
        sta LCX1
        lda CURY
        sta LCY1
        lda #0
        sta LCSND
        lda #6
        sta LCMAX
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #61
        jsr ovcall
        lbcs .no
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #54
        jsr ovcall          ; a part of a stack: a spare takes it (overlay 54 - DropSplit)
        lda #1                  ; something put down: the spawn points see it (overlay 45 - eggs.s EggDropped)
        sta EGDROP
        lda CURX
        sta EGDX
        lda CURY
        sta EGDY
        lda #<(OV+3)            ; it flies there first (overlay 43 - missile.s DropFly)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #43
        jsr ovcall
        ldx #3
.r:     lda DROPREC,x
        sta MOVEREC,x
        dex
        bpl .r
        jsr moverec
        ldz #0
        lda CURX
        sta [FP32],z
        inz
        lda #0
        sta [FP32],z
        inz
        lda CURY
        sta [FP32],z
        inz
        lda #0
        sta [FP32],z
        ldz #6
        lda [FP32],z
        and #$ff-64
        sta [FP32],z
        inz
        lda [FP32],z
        and #$0e
        ora CURBITS
        sta [FP32],z
        ldz #14
        lda #$ff
        sta [FP32],z
        inz
        sta [FP32],z
        ldz #8                  ; its Drop events: the map's there, its own
        lda [FP32],z
        sta EVITEM
        inz
        lda [FP32],z
        sta EVITEM+1
        lda CURX
        sta QEX
        lda CURY
        sta QEY
        lda #T_DROP
        jsr queueevent
        ldx #3
.o:     lda DROPREC,x
        sta OBJREC,x
        dex
        bpl .o
        jsr ownthing
        lda #T_DROP
        jsr objevqueue
        jsr nextto              ; more than a square away: thrown - its own By Throw Away (27 - b1098)
        bcs .nthr
        jsr ownthing
        lda #27
        jsr objevqueue
.nthr:  jsr dropsaid
        jsr drawview
        jsr invagain
        jsr promptline
        jmp runqueue
.far:   lda #10
        bra .say
.no:    lda #9
.say:   ldx #0
        jsr format
        jmp promptline

; ---- the container OBJREC (on the map, beside the Avatar): what is in it spills out (verbs.s SearchSpill) - "Searching
; here, you find {0}." (their names, ", " between) or "... nothing."
searchspill:
        sec                     ; its number
        lda OBJREC
        sbc OBJS
        sta INTO
        lda OBJREC+1
        sbc OBJS+1
        sta INTO+1
        ldx #4
.dv:    lsr INTO+1
        ror INTO
        dex
        bne .dv
        ldx #3
.c:     lda OBJREC,x
        sta FP32,x
        dex
        bpl .c
        ldz #0
        lda [FP32],z
        sta SPX
        ldz #2
        lda [FP32],z
        sta SPY
        lda #0
        sta LISTLEN
        sta LISTBUF
        ldx #3
.p:     lda OBJS,x
        sta FP32,x
        dex
        bpl .p
        lda OBJN
        sta CNT2
        lda OBJN+1
        sta CNT2+1
.l:     lda CNT2
        ora CNT2+1
        bne .one
        jmp .done
.one:   ldz #6                  ; inside (not gone), in this one
        lda [FP32],z
        and #32
        bne .n
        inz
        lda [FP32],z
        and #1
        beq .n
        ldz #14
        lda [FP32],z
        cmp INTO
        bne .n
        inz
        lda [FP32],z
        cmp INTO+1
        bne .n
        ldz #7                  ; out, on this map, at the container's square
        lda [FP32],z
        and #$0e
        ora CURBITS
        sta [FP32],z
        ldz #0
        lda SPX
        sta [FP32],z
        inz
        lda #0
        sta [FP32],z
        inz
        lda SPY
        sta [FP32],z
        inz
        lda #0
        sta [FP32],z
        ldz #14
        lda #$ff
        sta [FP32],z
        inz
        sta [FP32],z
        ldx #3                  ; its name onto the list
.k:     lda FP32,x
        sta SPQ,x
        dex
        bpl .k
        ldz #8
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jsr namenumber
        jsr addtolist
        ldx #3
.r:     lda SPQ,x
        sta FP32,x
        dex
        bpl .r
.n:     clc
        lda FP32
        adc #16
        sta FP32
        bcc .nc
        inc FP32+1
        bne .nc
        inc FP32+2
.nc:    lda CNT2
        bne .nd
        dec CNT2+1
.nd:    dec CNT2
        jmp .l
.done:  lda LISTLEN
        bne .some
        lda #20                 ; Searching here, you find nothing.
        ldx #0
        jsr format
        bra .shown
.some:  lda #<LISTBUF
        sta FMTNAME
        lda #>LISTBUF
        sta FMTNAME+1
        lda #0
        sta FMTNAME+2
        sta FMTNAME+3
        lda #19                 ; Searching here, you find {0}.
        ldx #0
        jsr format
.shown: jsr drawview
        jmp promptline
; FMTNAME's name (at TP32) added to LISTBUF, ", " between, up to 100 letters
addtolist:
        ldx LISTLEN
        beq .first
        cpx #96
        bcs .full
        lda #','
        sta LISTBUF,x
        inx
        lda #' '
        sta LISTBUF,x
        inx
.first: ldz #0
.c:     lda [TP32],z
        beq .end
        cpx #100
        bcs .end
        sta LISTBUF,x
        inx
        inz
        bra .c
.end:   stx LISTLEN
        lda #0
        sta LISTBUF,x
.full:  rts
SPX:    .byte 0
SPY:    .byte 0
SPQ:    .fill 4
LISTLEN: .byte 0
LISTBUF: .fill 102

moverec:
        ldx #3
.c:     lda MOVEREC,x
        sta FP32,x
        dex
        bpl .c
        rts
MOVEST: .byte 0
MOVEREC: .fill 4
WASIN:  .byte 0
INTO:   .word 0

; carry set: OBJREC is a light (Other $Fxxx, below $FFFC, bits 9-11 clear)
islight:
        ldx #3
.c:     lda OBJREC,x
        sta FP32,x
        dex
        bpl .c
        ldz #11
        lda [FP32],z
        cmp #$ff
        bne .a
        ldz #10
        lda [FP32],z
        cmp #$fc
        bcs .no
        ldz #11
        lda [FP32],z
.a:     and #$f0
        cmp #$f0
        bne .no
        lda [FP32],z
        and #$0e
        bne .no
        sec
        rts
.no:    clc
        rts
; carry set: OBJREC is a book or sign (Other: kind 3, slot 0, below $FFFE)
istext: ldx #3
.c:     lda OBJREC,x
        sta FP32,x
        dex
        bpl .c
        ldz #11
        lda [FP32],z
        cmp #$ff
        beq .no
        and #$fc
        cmp #$c0
        bne .no
        sec
        rts
.no:    clc
        rts
; read the book OBJREC: overlay 18 (DROPREC)
readit: ldx #3
.c:     lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .c
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #18
        jmp ovcall

; Use on the light OBJREC: overlay 16 (DROPREC)
uselight:
        ldx #3
.c:     lda OBJREC,x
        sta DROPREC,x
        dex
        bpl .c
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #16
        jmp ovcall

; FP32 = the picked thing (OBJREC), A = its flags' low byte, Z = 6
objflags:
        ldx #3
.c:     lda OBJREC,x
        sta FP32,x
        dex
        bpl .c
        ldz #6
        lda [FP32],z
        rts

; carry set if an event at the cursor's cell has a Use page (it runs, not the thing)
useevent:
        ldx #3
.p:     lda EVPTR,x
        sta FP32,x
        dex
        bpl .p
        lda EVCOUNT
        sta CNT2
        lda EVCOUNT+1
        sta CNT2+1
.l:     lda CNT2
        ora CNT2+1
        beq .no
        ldz #0
        lda [FP32],z
        cmp CURX
        bne .n
        ldz #2
        lda [FP32],z
        cmp CURY
        bne .n
        ldz #4
        lda [FP32],z
        and #1<<T_USE
        beq .n
        lda CURX
        sta QEX
        lda CURY
        sta QEY
        lda #T_USE
        jsr queueevent
        jsr runqueue
        sec
        rts
.n:     ldz #6                  ; on: 8 + its code
        clc
        lda [FP32],z
        adc #8
        sta T3
        inz
        lda [FP32],z
        adc #0
        sta T4
        clc
        lda FP32
        adc T3
        sta FP32
        lda FP32+1
        adc T4
        sta FP32+1
        bcc .c
        inc FP32+2
.c:     lda CNT2
        bne .d
        dec CNT2+1
.d:     dec CNT2
        bra .l
.no:    clc
        rts

TKNO:   .word 0
; Talk at the cursor: the character there (CHRREC) talks (talk.s TalkAt)
talkat: ldx #3
.c:     lda CHRREC,x
        sta FP32,x
        dex
        bpl .c
        ldz #6                  ; asleep or hostile: no response
        lda [FP32],z
        and #16+2
        beq .awake
        jsr chrname
        lda #39                 ; No response.
        ldx #0
        jsr printsaid
        jsr newline
        jmp promptline
.awake: ldz #10                 ; its talk ($FFFF: none - "funny, no response")
        lda [FP32],z
        sta T3
        inz
        lda [FP32],z
        sta T4
        and T3
        cmp #$ff
        bne .talks
        jsr chrname
        lda #3
        ldx #0
        jsr printsaid
        jsr newline
        jmp promptline
.talks: lda T3                  ; (its talk: kept apart - part takes T3-T5)
        sta TKNO
        lda T4
        sta TKNO+1
        ldx #3                  ; (the one talked to: op 8's $FFFF - overlay 22)
.tk:    lda CHRREC,x
        sta TALKER,x
        dex
        bpl .tk
        lda #M_TALKS            ; TALKP = the talks' base + its offset: count, (count + 1) offsets (4 bytes), then the talks
        jsr part
        jsr countat
        sta T5
        stx T6
        inc T5                  ; (count + 1) x 4 + 2
        bne .i
        inc T6
.i:     asl T5
        rol T6
        asl T5
        rol T6
        clc
        lda T5
        adc #2
        sta T5
        bcc .i2
        inc T6
.i2:    lda TKNO
        sta T3
        lda TKNO+1
        sta T4
        asl T3                  ; the offset: P32 + 2 + talk x 4
        rol T4
        asl T3
        rol T4
        clc
        lda P32
        adc #2
        sta Q32
        lda P32+1
        adc #0
        sta Q32+1
        lda P32+2
        adc #0
        sta Q32+2
        lda P32+3
        sta Q32+3
        clc
        lda Q32
        adc T3
        sta Q32
        lda Q32+1
        adc T4
        sta Q32+1
        bcc .i3
        inc Q32+2
.i3:    clc                     ; TALKP = P32 + base + offset
        lda P32
        adc T5
        sta TALKP
        lda P32+1
        adc T6
        sta TALKP+1
        lda P32+2
        adc #0
        sta TALKP+2
        lda P32+3
        sta TALKP+3
        ldz #0
        clc
        lda TALKP
        adc [Q32],z
        sta TALKP
        inz
        lda TALKP+1
        adc [Q32],z
        sta TALKP+1
        inz
        lda TALKP+2
        adc [Q32],z
        sta TALKP+2
        clc                     ; their name: a C string after its length
        lda TALKP
        adc #1
        sta TP32
        lda TALKP+1
        adc #0
        sta TP32+1
        lda TALKP+2
        adc #0
        sta TP32+2
        lda TALKP+3
        sta TP32+3
        lda TXTCOL
        jsr setcolor
        jsr printword           ; Talk-Name
        jsr newline
        ldx #3                  ; (TALKP: P32's bank)
.tp:    lda TALKP,x
        sta Q32,x
        dex
        bpl .tp
        ldz #0                  ; the code after the name: + length + 2
        lda [Q32],z
        clc
        adc #2
        clc
        adc TALKP
        sta TALKP
        bcc .tc
        inc TALKP+1
        bne .tc
        inc TALKP+2
.tc:    ldx #3                  ; the talker's portrait (Ultima 6: the HUD's; Conversation Style: the box or none - overlay 27)
.tq:    lda CHRREC,x
        sta FP32,x
        dex
        bpl .tq
        ldz #12
        lda [FP32],z
        sta TALKPORT
        inz
        lda [FP32],z
        sta TALKPORT+1
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #27
        jsr ovcall
        lda #0
        sta TPC
        sta TPC+1
        sta EVRUN
        lda #3
        sta MODE
        jmp runtalk
; the character's (FP32) name, as a line
chrname:
        ldz #14
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jsr namenumber
        ldx #3
.c:     lda FMTNAME,x
        sta TP32,x
        dex
        bpl .c
        lda TXTCOL
        jsr setcolor
        jsr printword
        jmp newline

VERB:   .byte 0
CURX:   .byte 0
CURY:   .byte 0
KIND:   .byte 0
OBJREC: .fill 4
CHRREC: .fill 4
CNT2:   .word 0
FX0:    .word 0
FY0:    .byte 0
; (b1110: things on it - the core has the spots; spot helpers spkind, spidx, spfirst, spadv, spis)
; Get on OBJREC: a holder with things on it - the last one (its highest spot) laid on the holder's cell, OBJREC now it (Get
; goes on with it as with anything on the map); SPHREC the holder. Carry clear: not a holder, or nothing on it.
spgetoff:
        lda SPTAB
        lbeq .no0
        jsr spsave
        ldx #3
.c:     lda OBJREC,x
        sta Q32,x
        sta SPHREC,x
        dex
        bpl .c
        ldz #8
        lda [Q32],z
        sta SPNM
        inz
        lda [Q32],z
        sta SPNM+1
        jsr spkind
        bcc .no
        jsr spidx
        lda #$ff
        sta SPBS
        jsr spfirst
.l:     lda SPK
        ora SPK+1
        beq .d
        jsr spis
        bcc .n
        ldz #0
        lda [Q32],z
        ldx SPBS
        cpx #$ff
        beq .b
        cmp SPBS
        bcc .n
.b:     sta SPBS
        ldx #3
.k:     lda Q32,x
        sta SPBEST,x
        dex
        bpl .k
.n:     jsr spadv
        bra .l
.d:     lda SPBS
        cmp #$ff
        beq .no
        ldx #3
.k2:    lda SPBEST,x
        sta Q32,x
        sta OBJREC,x
        dex
        bpl .k2
        ldz #6                  ; on the map, at the holder's cell
        lda [Q32],z
        and #$ff-64-32
        sta [Q32],z
        inz
        lda [Q32],z
        and #$0e
        ora CURBITS
        sta [Q32],z
        ldz #14
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
        jsr .pos
        jsr sprest
        sec
        rts
.no:    jsr sprest
.no0:   clc
        rts
; the thing (Q32) at the holder's place: +0..+3 from the holder's
.pos:   ldx #3
.p:     lda SPHREC,x
        sta S32,x
        dex
        bpl .p
        ldz #0
.p2:    lda [S32],z
        sta [Q32],z
        inz
        cpz #4
        bne .p2
        rts

; DROPREC onto a holder at CURX, CURY (this map): its first free spot that takes the thing's name - the thing inside it there
; (flag 256, In the holder, x the spot, y $FFFE), the holder's By Item Put On (28). Carry clear: no holder there, or no spot.
spdropat:
        lda SPTAB
        bne .go
        clc
        rts
.go:    jsr spsave
        ldx #3
.t:     lda DROPREC,x
        sta FP32,x
        dex
        bpl .t
        ldz #8
        lda [FP32],z
        sta SPTN
        inz
        lda [FP32],z
        sta SPTN+1
        jsr spfirst             ; a holder at the cell
.l:     lda SPK
        ora SPK+1
        lbeq .no
        ldz #6
        lda [Q32],z
        and #$60
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp CURX
        bne .n
        inz
        lda [Q32],z
        bne .n
        inz
        lda [Q32],z
        cmp CURY
        bne .n
        inz
        lda [Q32],z
        bne .n
        ldz #8
        lda [Q32],z
        sta SPNM
        inz
        lda [Q32],z
        sta SPNM+1
        jsr spkind
        bcs .h
.n:     jsr spadv
        bra .l
.h:     ldx #3
.hk:    lda Q32,x
        sta SPHREC,x
        dex
        bpl .hk
        jsr spidx
        lda #0                  ; the spots taken (the first 16)
        sta SPMASK
        sta SPMASK+1
        jsr spfirst
.m:     lda SPK
        ora SPK+1
        beq .md
        jsr spis
        bcc .mn
        ldz #0
        lda [Q32],z
        cmp #16
        bcs .mn
        tax
        lda #1
        cpx #8
        bcc .lo
        txa
        sec
        sbc #8
        tax
        lda #1
.sh2:   cpx #0
        beq .s2
        asl a
        dex
        bra .sh2
.s2:    ora SPMASK+1
        sta SPMASK+1
        bra .mn
.lo:    cpx #0
        beq .s1
        asl a
        dex
        bra .lo
.s1:    ora SPMASK
        sta SPMASK
.mn:    jsr spadv
        bra .m
.md:    lda #0                  ; the first free spot that takes it
        sta SPI
        lda SPP0
        sta SPP
        lda SPP0+1
        sta SPP+1
.f:     lda SPI
        cmp SPC
        lbcs .no
        cmp #16
        lbcs .no
        jsr .taken
        bne .nx
        jsr .takes
        bcs .put
.nx:    jsr spnext
        inc SPI
        bra .f
.put:   ldx #3                  ; one of a stack goes on the spot, the rest stays carried (Windows' UseUpOne - overlay 54, b1123)
.pc:    lda DROPREC,x
        sta Q32,x
        dex
        bpl .pc
        jsr qtyof               ; (just one: nothing to split - overlay 54 would leave an empty stack)
        cpx #0
        bne .sp2
        cmp #2
        bcc .pk0
.sp2:   lda #1
        sta DROPCNT
        lda #0
        sta DROPCNT+1
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #54
        jsr ovcall
.pk0:   ldx #3
.pk:    lda DROPREC,x
        sta Q32,x
        dex
        bpl .pk
        ldx #3                  ; the holder's map bits
.pq:    lda SPHREC,x
        sta FP32,x
        dex
        bpl .pq
        ldz #7
        lda [FP32],z
        and #$f0
        ora #1
        sta [Q32],z
        dez
        lda [Q32],z
        and #$ff-64-32
        sta [Q32],z
        ldz #14
        lda HIX
        sta [Q32],z
        inz
        lda HIX+1
        sta [Q32],z
        ldz #0
        lda SPI
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        inz
        lda #$fe
        sta [Q32],z
        inz
        lda #$ff
        sta [Q32],z
        jsr sprest
        ldx #3                  ; the holder's own By Item Put On (28)
.e:     lda SPHREC,x
        sta OBJREC,x
        dex
        bpl .e
        jsr ownthing
        lda #28
        jsr objevqueue
        sec
        rts
.no:    jsr sprest
        clc
        rts
; Z clear if spot SPI is taken (SPMASK)
.taken: ldx SPI
        lda SPMASK
        cpx #8
        bcc .tb
        lda SPMASK+1
        pha
        txa
        sec
        sbc #8
        tax
        pla
.tb:    cpx #0
        beq .tt
        lsr a
        dex
        bra .tb
.tt:    and #1
        rts
; carry set if the spot at SPP takes SPTN (none listed: anything)
.takes: lda #4
        jsr sprd
        sta SPJ
        beq .ty
        lda #6
        sta SPO
.tl:    lda SPO
        clc
        adc #1
        jsr sprd
        sta T4
        lda SPO
        jsr sprd
        cmp SPTN
        bne .tn
        lda T4
        cmp SPTN+1
        beq .ty
.tn:    inc SPO
        inc SPO
        dec SPJ
        bne .tl
        clc
        rts
.ty:    sec
        rts
SPTN:   .word 0
SUHOLD: .fill 4
SPMASK: .word 0
SPI:    .byte 0
SPJ:    .byte 0
SPO:    .byte 0

; ---- a chair used (b1147 - Windows' CantReachSeat; the IIgs's gcmore.s ChairUse): Other $FFF0 + its way. Someone on it: "You
; can't get to "chair" from here." and the Avatar's Can't Sit line; else a step onto it (whoever stands still on it sits). Carry set.
W_CANTSEAT = 144
chairuse:
        jsr objflags            ; (FP32: the thing)
        ldz #11
        lda [FP32],z
        cmp #$ff
        bne .no
        dez
        lda [FP32],z
        and #$f0
        cmp #$f0
        beq .ch
.no:    clc
        rts
.ch:    ldz #0                  ; its square
        lda [FP32],z
        sta CURX
        ldz #2
        lda [FP32],z
        sta CURY
        jsr chrat               ; someone on it
        bcs .cant
        lda PX                  ; a step onto it
        sta OLDX
        lda PY
        sta OLDY
        lda CURX
        sta PX
        lda CURY
        sta PY
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #44
        jsr ovcall
        jsr drawview
        jsr promptline
        sec
        rts
.cant:  jsr objflags
        ldz #8
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        jsr namenumber
        jsr newline
        lda #W_CANTSEAT
        ldx #0
        jsr format
        jsr newline
        lda #16                 ; Can't Sit (overlay 62)
        sta OVA
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #62
        jsr ovcall
        jsr promptline
        sec
        rts
