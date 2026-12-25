; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 41: plants, tools, crafting stations, musical instruments (the IIgs's
; crafting.s - U6GameWindow.Crafting.cs) and Use On (ownev.s StartUseOn / UseOnCell): a plain carried thing used - "On what?",
; the map's cursor (VERB 10) - fires the picked one's By Use Item On (13): someone's, a thing's (a tool on a plant or station
; works it), or the square's map event with an item page. Plants grow a stage every so many game hours (their stage in the
; object's Icon: low byte the stage, high the hours); ripe, Use harvests them (by hand, or the tool they need): the produce
; where the plant is, the plant back a stage - or taken whole, its soil left. Its By Grown event (14). Stations: the first
; recipe the party has the ingredients (and the tool) for - used up, the work plays (its sound, the working look) and what it
; makes appears on the station after its time (By Made Something, 16); nothing to make: its hint. Instruments: a tune. b1010.
        jmp specuse             ; +0 Use on DROPREC (the map, or carried): carry set - a plant, station, instrument, tool
        jmp useonstart          ; +3 a plain carried thing (DROPREC) used: "On what?"
        jmp useoncell           ; +6 the cursor's pick (VERB 10): A = KIND, DROPREC the one there (2 a character, 3 a thing)
        jmp growplants          ; +9 a game hour on: every plant
        jmp craftrun            ; +12 the idle loop while JOBN: a job's time up
        jmp workturn            ; +15 a worker's turn (activity 6 / 7 - work.s, b1043)
SP_PLANT   = 1
SP_TOOL    = 2
SP_STATION = 3
SP_INSTR   = 4
VERB_USEON = 10
T_GROWN    = 14
T_TOOLED   = 15
T_MADE     = 16
JOBS       = 4
SQ32  = $b0
SR32  = $b4
TG32  = $b8

; A = SQ32's special kind (its record, up to 255 bytes, in SPREC); carry clear: not a special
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
        lda HONLY               ; (the head only: SPHEAD - SPREC kept)
        beq .cp
        lda [SR32],z
        sta SPHEAD
        inz
        lda [SR32],z
        sta SPHEAD+1
        lda SPHEAD
        sec
        rts
.cp:    lda [SR32],z
        sta SPREC,x
        inz
        inx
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
; my words A / X ({0} FMTNAME, {2} NUMBUF) on a line, then the prompt; carry set
sayend: jsr say
        jsr drawview
        jsr promptline
        sec
        rts
say:    sta TP32
        stx TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jsr fillfmtp
        lda #<FMTBUF
        sta TP32
        lda #>FMTBUF
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        lda TXTCOL
        jsr setcolor
        jsr saytext
        jmp newline
; NUMBUF = CRQTY in figures
qtynum: lda CRQTY
        sta EXA
        lda #0
        sta EXA+1
        ldx #0
        jmp decimal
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
; SQ32 = object T5 / T6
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

; ---- Use ----
specuse:
        ldx #3
.c:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .c
        jsr specrec
        bcc .no
        ldx #0                  ; by hand
        stx UKIND
        cmp #SP_PLANT
        bne .s
        jmp useplant
.s:     cmp #SP_STATION
        bne .i
        jmp usestation
.i:     cmp #SP_INSTR
        bne .t
        jmp playinstr
.t:     cmp #SP_TOOL            ; a tool: used on something
        bne .no
        jmp useonstart
.no:    clc
        rts

; ---- Use On ----
useonstart:
        ldx #3
.c:     lda DROPREC,x
        sta USEREC,x
        dex
        bpl .c
        lda #46                 ; On what?
        ldx #0
        jsr printsaid
        lda #' '
        jsr drawch
        lda #VERB_USEON         ; the map's cursor (overlay 6)
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #6
        jsr ovcall
        sec
        rts

useoncell:
        sta UKN
        ldx #3
.c:     lda DROPREC,x
        sta TG32,x
        lda USEREC,x
        sta SQ32,x
        dex
        bpl .c
        ldz #8                  ; (pages waiting for this item: ITEM kind 2)
        lda [SQ32],z
        sta EVITEM
        inz
        lda [SQ32],z
        sta EVITEM+1
        lda #0
        sta UHIT
        lda UKN
        cmp #2
        bne .thing
        ldx #3                  ; someone's By Use Item On
.w:     lda TG32,x
        sta WP,x
        dex
        bpl .w
        lda #T_USEON
        jsr charevqueue
        bcc .sq
        inc UHIT
        bra .sq
.thing: cmp #3
        bne .sq
        jsr toolonthing         ; a tool on a plant, a station, a thing
        bcc .tev
        rts
.tev:   ldx #3                  ; the thing's By Use Item On
.o:     lda TG32,x
        sta OEOBJ,x
        dex
        bpl .o
        ldz #8
        lda [TG32],z
        sta OENAME
        inz
        lda [TG32],z
        sta OENAME+1
        lda #T_USEON
        jsr objevqueue
        bcs .hit
        lda #T_TOOLED           ; none: its By Tool Used On It (a thing used on it that isn't a tool kind - the cannonballs on
        jsr objevqueue          ; the cannon: Windows fires it for any tool - b1054)
        bcc .sq
.hit:   inc UHIT
.sq:    jsr eventhere           ; a map event on the square with an item page
        bcc .run
        lda NX
        sta QEX
        lda NY
        sta QEY
        lda #T_USEON
        jsr queueevent
        inc UHIT
.run:   lda UHIT
        bne .go
        lda #9                  ; Not possible.
        ldx #0
        jsr format
        jmp promptline
.go:    jmp runqueue
; carry set: a map event on NX, NY has a page for an item used on it (bit 13)
eventhere:
        ldx #3
.p:     lda EVPTR,x
        sta SR32,x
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
        lda [SR32],z
        cmp NX
        bne .n
        ldz #2
        lda [SR32],z
        cmp NY
        bne .n
        ldz #5
        lda [SR32],z
        and #$20
        beq .n
        sec
        rts
.n:     ldz #6                  ; on: 8 + its code
        clc
        lda [SR32],z
        adc #8
        sta T3
        inz
        lda [SR32],z
        adc #0
        sta T4
        clc
        lda SR32
        adc T3
        sta SR32
        lda SR32+1
        adc T4
        sta SR32+1
        bcc .c
        inc SR32+2
.c:     lda CNT2
        bne .d
        dec CNT2+1
.d:     dec CNT2
        bra .l
.no:    clc
        rts

; a tool (SQ32 - USEREC) on TG32: a plant, a station, else its By Tool Used event (15). Carry set if done.
toolonthing:
        jsr specrec
        bcc .no
        cmp #SP_TOOL
        bne .no
        lda SPREC+1             ; its kind, its sound
        sta UKIND
        lda SPREC+2
        ldx SPREC+3
        jsr sound
        ldx #3
.c:     lda TG32,x
        sta SQ32,x
        dex
        bpl .c
        jsr specrec
        bcc .event
        cmp #SP_PLANT
        bne .st
        jmp useplant
.st:    cmp #SP_STATION
        bne .event
        jmp usestation
.event: ldx #3                  ; By Tool Used On It
.o:     lda TG32,x
        sta OEOBJ,x
        dex
        bpl .o
        ldz #8
        lda [TG32],z
        sta OENAME
        inz
        lda [TG32],z
        sta OENAME+1
        lda #T_TOOLED
        jsr objevqueue
        bcs .ran
        lda #<CRNOTHING
        ldx #>CRNOTHING
        jmp sayend
.ran:   sec                     ; (run by the core's loop once the command is over - b1063: run from here, deep in the cursor's
        rts                     ; pick, the event's code went on past its END into the next page - the cannon set back to empty)
.no:    clc
        rts

; ---- plants ----
useplant:
        ldx #3
.k:     lda SQ32,x
        sta CROBJ,x
        dex
        bpl .k
        lda SPREC+13            ; no produce: nothing happens
        cmp #$ff
        bne .p
        lda #<CRNOTHING
        ldx #>CRNOTHING
        jmp sayend
.p:     lda SPREC+24            ; the tool it needs
        beq .ripe
        cmp UKIND
        beq .ripe
        lda #<CRNEEDTOOL
        ldx #>CRNEEDTOOL
        jmp sayend
.ripe:  lda SPREC+25            ; only when ripe
        beq .go
        ldz #12
        lda [SQ32],z
        clc
        adc #1
        cmp SPREC+1
        bcs .go
        lda #<CRNOTRIPE
        ldx #>CRNOTRIPE
        jmp sayend
.go:    lda SPREC+28            ; its sound
        ldx SPREC+29
        jsr sound
        ldz #0                  ; the produce where it is
        lda [SQ32],z
        sta CRX
        ldz #2
        lda [SQ32],z
        sta CRY
        ldz #7
        lda [SQ32],z
        and #$f0
        sta SPBITS
        lda SPREC+22
        sta CRQTY
        sta T7
.mk:    lda T7
        beq .made
        ldx #12
        jsr spawnrec
        dec T7
        bra .mk
.made:  ldx #3
.r:     lda CROBJ,x
        sta SQ32,x
        dex
        bpl .r
        lda SPREC+27            ; taken whole: gone, its soil left
        beq .back
        ldz #6
        lda [SQ32],z
        ora #32
        sta [SQ32],z
        lda SPREC+31
        cmp #$ff
        beq .told
        ldx #30
        jsr spawnrec
        bra .told
.back:  ldz #12                 ; back a stage
        lda SPREC+26
        sta [SQ32],z
        inz
        lda #0
        sta [SQ32],z
        jsr plantlook
.told:  lda SPREC+12            ; "You harvest 3 wheat."
        ldx SPREC+13
        jsr nameof
        lda CRQTY
        cmp #2
        bcc .one
        jsr qtynum
        lda #<CRHARVESTN
        ldx #>CRHARVESTN
        bra .say
.one:   lda #<CRHARVEST
        ldx #>CRHARVEST
.say:   jsr livedraw
        jmp sayend
; SQ32 (a plant, SPREC): its sprite for its stage
plantlook:
        ldz #12
        lda [SQ32],z
        asl a
        tax
        ldz #4
        lda SPREC+2,x
        sta [SQ32],z
        inz
        lda SPREC+3,x
        sta [SQ32],z
        rts

; each game hour: every plant (every map) an hour on; a stage when its hours are up - By Grown
growplants:
        lda #0
        sta GRSEEN
        lda OBJN
        sta GRN
        lda OBJN+1
        sta GRN+1
        lda #0
        sta T5
        sta T6
.l:     lda GRN
        ora GRN+1
        bne .one
        lda GRSEEN
        beq .r
        jsr drawview
        jsr runqueue
.r:     rts
.one:   lda T5
        pha
        lda T6
        pha
        jsr objat
        ldz #6
        lda [SQ32],z
        and #32+64
        bne .n
        inz
        lda [SQ32],z
        and #1
        bne .n
        jsr specrec
        bcc .n
        cmp #SP_PLANT
        bne .n
        ldz #12                 ; ripe: no more
        lda [SQ32],z
        clc
        adc #1
        cmp SPREC+1
        bcs .n
        inz                     ; an hour on
        lda [SQ32],z
        clc
        adc #1
        sta [SQ32],z
        cmp SPREC+10
        bcc .n
        lda #0                  ; a stage on, the hours from 0
        sta [SQ32],z
        dez
        lda [SQ32],z
        clc
        adc #1
        sta [SQ32],z
        jsr plantlook
        ldz #7
        lda [SQ32],z
        and #$f0
        cmp CURBITS
        bne .n
        lda #1
        sta GRSEEN
        ldx #3                  ; its By Grown event
.o:     lda SQ32,x
        sta OEOBJ,x
        dex
        bpl .o
        ldz #8
        lda [SQ32],z
        sta OENAME
        inz
        lda [SQ32],z
        sta OENAME+1
        lda #T_GROWN
        jsr objevqueue
.n:     pla
        sta T6
        pla
        sta T5
        inc T5
        bne .d
        inc T6
.d:     lda GRN
        bne .d2
        dec GRN+1
.d2:    dec GRN
        jmp .l

; ---- crafting stations ----
usestation:
        ldx #3
.k:     lda SQ32,x
        sta CROBJ,x
        dex
        bpl .k
        jsr objidx
        ldx #0                  ; busy?
.b:     cpx JOBN
        bcs .free
        txa
        asl a
        tay
        lda JOBOBJ,y
        cmp UOBJ
        bne .bn
        lda JOBOBJ+1,y
        cmp UOBJ+1
        bne .bn
        lda #<CRBUSY
        ldx #>CRBUSY
        jmp sayend
.bn:    inx
        bra .b
.free:  lda SPREC+5             ; the recipes
        sta CRN
        ldx #6
.r:     lda CRN
        bne .try
        jmp .none
.try:   stx CRAT
        lda SPREC,x             ; its tool kind
        cmp UKIND
        bne .skip
        lda SPREC+1,x           ; its ingredients: all there?
        sta CRIN
        inx
        inx
.in:    lda CRIN
        beq .found
        lda SPREC,x
        sta RGNAME
        lda SPREC+1,x
        sta RGNAME+1
        phx
        jsr countitem
        plx
        cmp SPREC+2,x
        bcc .skip
        inx
        inx
        inx
        dec CRIN
        bra .in
.skip:  ldx CRAT                ; past this recipe
        jsr recipesize
        dec CRN
        bra .r
.found: stx CROUT               ; (its output there)
        ldx CRAT                ; the ingredients used up
        lda SPREC+1,x
        sta CRIN
        inx
        inx
.use:   lda CRIN
        beq .used
        lda SPREC,x
        sta RGNAME
        lda SPREC+1,x
        sta RGNAME+1
        lda SPREC+2,x
        sta RGLEFT
        phx
        jsr takeitems
        plx
        inx
        inx
        inx
        dec CRIN
        bra .use
.used:  jsr livedraw
        lda JOBN                ; the work: a job (4 at once)
        cmp #JOBS
        bcc .job
        lda #<CRBUSY
        ldx #>CRBUSY
        jmp sayend
.job:   asl a
        tay                     ; (words)
        lda UOBJ
        sta JOBOBJ,y
        lda UOBJ+1
        sta JOBOBJ+1,y
        ldx CROUT
        lda SPREC+10,x          ; how many, the time (ticks: as frames), the sound
        sta JOBQTY,y
        clc
        lda FRAMES
        adc SPREC+11,x
        sta JOBEND,y
        lda FRAMES+1
        adc SPREC+12,x
        sta JOBEND+1,y
        lda SPREC+13,x
        sta CRSND
        lda SPREC+14,x
        sta CRSND+1
        ldz #4                  ; its look while working kept
        lda [SQ32],z
        sta JOBLOOK,y
        inz
        lda [SQ32],z
        sta JOBLOOK+1,y
        lda JOBN                ; the output's item: JOBITEM + job x 10
        asl a
        sta T3
        asl a
        asl a
        clc
        adc T3
        tay
        ldx CROUT
        lda #10
        sta T7
.it:    lda SPREC,x
        sta JOBITEM,y
        inx
        iny
        dec T7
        bne .it
        inc JOBN
        lda SPREC+2             ; the working look
        cmp #$ff
        beq .snd
        ldz #4
        lda SPREC+1
        sta [SQ32],z
        inz
        lda SPREC+2
        sta [SQ32],z
.snd:   lda CRSND
        ldx CRSND+1
        jsr sound
        ldz #8                  ; "You set to work on the millstone..."
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        jsr nameof
        lda #<CRWORK
        ldx #>CRWORK
        jmp sayend
.none:  lda SPREC+4             ; nothing to make: its hint
        cmp #$ff
        beq .nh
        lda SPREC+3
        ldx SPREC+4
        jsr nameof
        lda #<CRHINT
        ldx #>CRHINT
        jmp sayend
.nh:    lda #<CRNOMAKE
        ldx #>CRNOMAKE
        jmp sayend
; X past the recipe at X (tool, count, count x 3, output 10, qty 1, ticks 2, sound 2)
recipesize:
        lda SPREC+1,x
        sta T3
        asl a
        clc
        adc T3
        clc
        adc #17
        stx T3
        clc
        adc T3
        tax
        rts

; the idle loop: a job's time up - its look back, what it made on it, By Made Something
craftrun:
        ldx #0
.l:     cpx JOBN
        bcc .t
        rts
.t:     txa
        asl a
        tay
        sec
        lda FRAMES
        sbc JOBEND,y
        lda FRAMES+1
        sbc JOBEND+1,y
        bpl .done
        inx
        bra .l
.done:  stx CRJ
        lda JOBOBJ,y
        sta T5
        lda JOBOBJ+1,y
        sta T6
        jsr objat
        ldx CRJ
        txa
        asl a
        tay
        ldz #4                  ; its own look again
        lda JOBLOOK,y
        sta [SQ32],z
        inz
        lda JOBLOOK+1,y
        sta [SQ32],z
        ldz #0
        lda [SQ32],z
        sta CRX
        ldz #2
        lda [SQ32],z
        sta CRY
        ldz #7
        lda [SQ32],z
        and #$f0
        sta SPBITS
        lda JOBQTY,y
        sta CRQTY
        sta T7
        lda CRJ                 ; its item into SPREC+200 (spawnrec reads it there)
        asl a
        sta T3
        asl a
        asl a
        clc
        adc T3
        tay
        ldx #0
.ci:    lda JOBITEM,y
        sta SPREC+200,x
        iny
        inx
        cpx #10
        bne .ci
.mk:    lda T7
        beq .made
        ldx #200
        jsr spawnrec
        dec T7
        bra .mk
.made:  ldx CRJ
        txa
        asl a
        tay
        lda JOBOBJ,y
        sta T5
        lda JOBOBJ+1,y
        sta T6
        jsr objat
        ldz #7                  ; told only on this map
        lda [SQ32],z
        and #$f0
        cmp CURBITS
        bne .gone
        ldx #3                  ; By Made Something
.o:     lda SQ32,x
        sta OEOBJ,x
        dex
        bpl .o
        ldz #8
        lda [SQ32],z
        sta OENAME
        inz
        lda [SQ32],z
        sta OENAME+1
        lda #T_MADE
        jsr objevqueue
        lda SPREC+200           ; "Made: 3 flour."
        ldx SPREC+201
        jsr nameof
        lda MODE
        bne .q
        jsr newline
        lda CRQTY
        cmp #2
        bcc .one
        jsr qtynum
        lda #<CRMADEN
        ldx #>CRMADEN
        bra .sy
.one:   lda #<CRMADE
        ldx #>CRMADE
.sy:    jsr say
        jsr promptline
.q:     jsr drawview
.gone:  ldx CRJ                 ; the job off the list (the ones after it moved up)
.sh:    inx
        cpx JOBN
        bcs .sd
        txa
        asl a
        tay
        lda JOBOBJ,y
        sta JOBOBJ-2,y
        lda JOBOBJ+1,y
        sta JOBOBJ-1,y
        lda JOBEND,y
        sta JOBEND-2,y
        lda JOBEND+1,y
        sta JOBEND-1,y
        lda JOBQTY,y
        sta JOBQTY-2,y
        lda JOBLOOK,y
        sta JOBLOOK-2,y
        lda JOBLOOK+1,y
        sta JOBLOOK-1,y
        txa
        asl a
        sta T3
        asl a
        asl a
        clc
        adc T3
        tay
        lda #10
        sta T7
.si:    lda JOBITEM,y
        sta JOBITEM-10,y
        iny
        dec T7
        bne .si
        bra .sh
.sd:    dec JOBN
        jmp runqueue

; ---- instruments ----
playinstr:
        lda SPREC+1             ; its tunes: one of them
        bne .t
        lda #<CRNOTHING
        ldx #>CRNOTHING
        jmp sayend
.t:     sec
        sbc #1
        tax
        lda #0
        sta EXA
        sta EXA+1
        stx EXC
        lda #0
        sta EXC+1
        jsr rand1
        lda EXA
        asl a
        tax
        lda SPREC+2,x
        pha
        lda SPREC+3,x
        tax
        pla
        jsr sound
        ldz #8                  ; "You play the lute."
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        jsr nameof
        lda #<CRPLAY
        ldx #>CRPLAY
        jmp sayend

; ---- making things: the item at SPREC + X (name, sprite, icon, flags, other) at CRX, CRY on map SPBITS - a spare object ----
spawnrec:
        stx SPK
        jsr objs0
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
        ldx SPK
        ldz #0
        lda CRX
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        inz
        lda CRY
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        inz
        lda SPREC+2,x           ; sprite
        sta [Q32],z
        inz
        lda SPREC+3,x
        sta [Q32],z
        inz
        lda SPREC+6,x           ; flags (not carried, not gone, not inside), the map
        and #$ff-64-32
        sta [Q32],z
        inz
        lda SPREC+7,x
        and #$0e
        ora SPBITS
        sta [Q32],z
        inz
        lda SPREC,x             ; name
        sta [Q32],z
        inz
        lda SPREC+1,x
        sta [Q32],z
        inz
        lda SPREC+8,x           ; other
        sta [Q32],z
        inz
        lda SPREC+9,x
        sta [Q32],z
        inz
        lda SPREC+4,x           ; icon
        sta [Q32],z
        inz
        lda SPREC+5,x
        sta [Q32],z
        inz
        lda #$ff                ; (in nothing)
        sta [Q32],z
        inz
        sta [Q32],z
.o:     rts
.n:     jsr objnext
        lbra .l

; carry set: Q32 named RGNAME, carried by the Avatar (not gone, not inside); count / take (as overlay 17's)
countitem:
        lda #0
        sta CCOUNT
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .d
        jsr mine
        bcc .n
        inc CCOUNT
.n:     jsr objnext
        bra .l
.d:     lda CCOUNT
        rts
takeitems:
        jsr objs0
.l:     lda RGLEFT
        beq .d
        lda CNT
        ora CNT+1
        beq .d
        jsr mine
        bcc .n
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
        dec RGLEFT
.n:     jsr objnext
        bra .l
.d:     rts
mine:   ldz #8
        lda [Q32],z
        cmp RGNAME
        bne .no
        inz
        lda [Q32],z
        cmp RGNAME+1
        bne .no
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .no
        sec
        rts
.no:    clc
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

CRNOTHING:  .text "Nothing happens."
        .byte 0
CRNEEDTOOL: .text "Perhaps we could use a tool on that."
        .byte 0
CRNOTRIPE:  .text "It isn't ripe yet."
        .byte 0
CRHARVEST:  .text "You harvest {0}."
        .byte 0
CRHARVESTN: .text "You harvest {2} {0}."
        .byte 0
CRBUSY:     .text "Someone is working there."
        .byte 0
CRWORK:     .text "You set to work on {0}..."
        .byte 0
CRHINT:     .text "{0}"
        .byte 0
CRNOMAKE:   .text "Thou hast not what it takes."
        .byte 0
CRMADE:     .text "Made: {0}."
        .byte 0
CRMADEN:    .text "Made: {2} {0}."
        .byte 0
CRPLAY:     .text "You play {0}."
        .byte 0
SN:     .word 0
UKIND:  .byte 0
UKN:    .byte 0
UHIT:   .byte 0
UOBJ:   .word 0
CROBJ:  .fill 4
; ---- the work schedules (the IIgs's work.s - U6GameWindow.Work.cs, Exult's schedule.cc): nothing faked - a worker (activity 6:
; Bake, Sew, Blacksmith, Lab; 7: Farm, Miner) does what the player would, within 8 squares of its schedule's spot. 6: a free
; crafting station there and a recipe whose ingredients (and tool) it carries or the chests there hold - it walks to the
; station, takes them, works (the station's working look, its time), and what it made goes into a chest there or onto the
; station (By Made Something). 7: a ripe plant there - walked to, harvested (its tool if it needs one), the produce into a chest
; there or where the plant was; soil with a seed at hand is sown. A worker's job (16 at once): what it does (0 looking, 1 walking
; to it, 2 working), its target, the recipe, the time, the station's look. b1043.
; +15: A = the activity, DROPREC the worker, ACTGX / ACTGY its spot - A back 0 (its turn taken; carry set: it moved) or 1 (not
; at work: the schedule's own walk)
WK32 = $bc
WSLOTS = 16
workturn:
        sta WACT
        ldx #3
.c:     lda DROPREC,x
        sta WK32,x
        dex
        bpl .c
        lda ACTGX
        sta WSX
        lda ACTGY
        sta WSY
        jsr wslot
        stx WS
        lda WPHASE,x
        bne .busy
        jsr wdist               ; not at work yet: at its spot?
        beq .busy
        lda #1                  ; (the schedule walks it there)
        clc
        rts
.busy:  ldx WS
        lda WPHASE,x
        cmp #1
        beq .walk
        cmp #2
        lbeq .work
        jsr rnd16               ; looking: now and then (1 in 4) something to do?
        lda RND
        and #3
        beq .find
.no0:   lda #0
        clc
        rts
.find:  lda WACT
        cmp #7
        beq .field
        jsr findstation
        bcc .no0
        bra .got
.field: jsr findplant
        bcc .no0
.got:   ldx WS
        lda WFOUND
        sta WTGTL,x
        lda WFOUND+1
        sta WTGTH,x
        lda WRECIPE
        sta WREC,x
        lda #1
        sta WPHASE,x
        bra .no0
.walk:  jsr wtarget             ; next to it: the work; else a step there
        ldz #6
        lda [SQ32],z
        and #32
        beq .there
        ldx WS                  ; (gone: something else)
        lda #0
        sta WPHASE,x
        bra .no0
.there: ldz #0
        lda [SQ32],z
        sta ACTGX
        ldz #2
        lda [SQ32],z
        sta ACTGY
        jsr wdistgoal
        cmp #2
        bcc .arrive
        ldx #3                  ; a step there (overlay 12 +15)
.d:     lda WK32,x
        sta DROPREC,x
        dex
        bpl .d
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #12
        jsr ovcall
        lda #0
        rts                     ; (carry: moved)
.arrive: lda WACT
        cmp #7
        bne .station
        ldx WS
        lda #0
        sta WPHASE,x
        jsr fieldwork
        jmp .no0
.station:
        jsr startwork
        jmp .no0
.work:  dec WTIMER,x            ; working: done when its time is up
        lbne .no0
        lda #0
        sta WPHASE,x
        jsr finishwork
        jmp .no0

; X = the worker's slot (a free one taken - the record's address)
wslot:  ldx #0
.l:     cpx #WSLOTS
        bcs .new
        lda WLO,x
        cmp WK32
        bne .n
        lda WMI,x
        cmp WK32+1
        bne .n
        lda WHI,x
        cmp WK32+2
        beq .o
.n:     inx
        bra .l
.new:   ldx #0
.f:     cpx #WSLOTS
        bcs .full
        lda WHI,x
        beq .take
        inx
        bra .f
.full:  ldx #0
.take:  lda WK32
        sta WLO,x
        lda WK32+1
        sta WMI,x
        lda WK32+2
        sta WHI,x
        lda #0
        sta WPHASE,x
.o:     rts
; Z set: the worker is at its spot
wdist:  ldz #0
        lda [WK32],z
        cmp WSX
        bne .o
        ldz #2
        lda [WK32],z
        cmp WSY
.o:     rts
; A = how far the worker is from ACTGX, ACTGY (the larger of across and down)
wdistgoal:
        ldz #0
        lda [WK32],z
        sec
        sbc ACTGX
        jsr wabs
        sta T5
        ldz #2
        lda [WK32],z
        sec
        sbc ACTGY
        jsr wabs
        cmp T5
        bcs .o
        lda T5
.o:     rts
wabs:   bpl .o
        eor #$ff
        clc
        adc #1
.o:     rts
; SQ32 = the slot's target
wtarget:
        ldx WS
        lda WTGTL,x
        sta T5
        lda WTGTH,x
        sta T6
        jmp objat
; carry set: SQ32 on this map (not carried, gone or inside) within 8 of the spot
inarea: ldz #6
        lda [SQ32],z
        and #96
        bne .no
        inz
        lda [SQ32],z
        and #$f1
        cmp CURBITS
        bne .no
        ldz #0
        lda [SQ32],z
        sec
        sbc WSX
        jsr wabs
        cmp #9
        bcs .no
        ldz #2
        lda [SQ32],z
        sec
        sbc WSY
        jsr wabs
        cmp #9
        bcs .no
        sec
        rts
.no:    clc
        rts
; carry set: object WJ is some worker's target already
claimed:
        ldx #0
.l:     cpx #WSLOTS
        bcs .no
        lda WHI,x
        beq .n
        lda WPHASE,x
        beq .n
        lda WTGTL,x
        cmp WJ
        bne .n
        lda WTGTH,x
        cmp WJ+1
        beq .y
.n:     inx
        bra .l
.no:    clc
        rts
.y:     sec
        rts
; WCODE = the worker's owner code ($8000 | map x 64 | its place)
workercode:
        sec
        lda WK32
        sbc CHRS
        sta T3
        lda WK32+1
        sbc CHRS+1
        sta T4
        ldx #6
.d:     lsr T4
        ror T3
        dex
        bne .d
        lda CURMAP
        lsr a
        lsr a
        ora #$80
        sta WCODE+1
        lda CURMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora T3
        sta WCODE
        rts
; carry set: Q32 is a thing named WNAME the worker can use - carried by it, or in a chest in its area
usable: ldz #8
        lda [Q32],z
        cmp WNAME
        bne .no
        inz
        lda [Q32],z
        cmp WNAME+1
        bne .no
        ldz #6
        lda [Q32],z
        and #32
        bne .no
        inz
        lda [Q32],z
        and #1
        bne .in
        dez
        lda [Q32],z
        and #64
        beq .no
        ldz #14                 ; carried: by it
        lda [Q32],z
        cmp WCODE
        bne .no
        inz
        lda [Q32],z
        cmp WCODE+1
        bne .no
        sec
        rts
.in:    ldz #14                 ; in something: a chest in its area
        lda [Q32],z
        sta T5
        inz
        lda [Q32],z
        sta T6
        ldx #3
.k:     lda SQ32,x
        sta WKEEP,x
        dex
        bpl .k
        jsr objat
        jsr inarea
        php
        ldx #3
.r:     lda WKEEP,x
        sta SQ32,x
        dex
        bpl .r
        plp
        rts
.no:    clc
        rts
; A = how many things named WNAME the worker can have (255 at most)
avail:  jsr workercode
        lda #0
        sta WCOUNT
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .o
        jsr usable
        bcc .n
        inc WCOUNT
        bne .n
        dec WCOUNT
.n:     jsr objnext
        bra .l
.o:     lda WCOUNT
        rts
; WCOUNT things named WNAME the worker can use: gone (spares again)
takeavail:
        jsr workercode
        jsr objs0
.l:     lda WCOUNT
        beq .o
        lda CNT
        ora CNT+1
        beq .o
        jsr usable
        bcc .n
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
        ldz #8
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
        dec WCOUNT
.n:     jsr objnext
        bra .l
.o:     rts
; carry set: the worker can use a tool of kind A (0: none needed)
hastool:
        cmp #0
        bne .k
        sec
        rts
.k:     sta WKIND
        jsr workercode
        ldx #3
.s:     lda SQ32,x
        sta WKEEP2,x
        dex
        bpl .s
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #11                 ; a special?
        lda [Q32],z
        and #$f0
        cmp #$d0
        bne .n
        ldz #8
        lda [Q32],z
        sta WNAME
        inz
        lda [Q32],z
        sta WNAME+1
        jsr usable
        bcc .n
        ldx #3                  ; a tool of that kind? (its record's head: SPREC untouched)
.q:     lda Q32,x
        sta SQ32,x
        dex
        bpl .q
        lda #1
        sta HONLY
        jsr specrec
        lda #0
        sta HONLY
        bcc .n
        lda SPHEAD
        cmp #SP_TOOL
        bne .n
        lda SPHEAD+1
        cmp WKIND
        beq .yes
.n:     jsr objnext
        bra .l
.no:    clc
        bra .x
.yes:   sec
.x:     php
        ldx #3
.r:     lda WKEEP2,x
        sta SQ32,x
        dex
        bpl .r
        plp
        rts

; ---- stations ----
; carry set: WFOUND a free station in the area, WRECIPE (its place in the record) one the worker can make
findstation:
        lda #0
        sta WJ
        sta WJ+1
.l:     lda WJ+1
        cmp OBJN+1
        bne .c
        lda WJ
        cmp OBJN
.c:     bcc .one
        clc
        rts
.one:   lda WJ
        sta T5
        lda WJ+1
        sta T6
        jsr objat
        jsr inarea
        bcc .n
        jsr specrec
        bcc .n
        cmp #SP_STATION
        bne .n
        jsr claimed
        bcs .n
        jsr playerjob
        bcs .n
        jsr pickrecipe
        bcc .n
        lda WJ
        sta WFOUND
        lda WJ+1
        sta WFOUND+1
        sec
        rts
.n:     inc WJ
        bne .l
        inc WJ+1
        bra .l
; carry set: the player has a job on station WJ
playerjob:
        ldx #0
.l:     cpx JOBN
        bcs .no
        txa
        asl a
        tay
        lda JOBOBJ,y
        cmp WJ
        bne .n
        lda JOBOBJ+1,y
        cmp WJ+1
        beq .y
.n:     inx
        bra .l
.no:    clc
        rts
.y:     sec
        rts
; carry set: WRECIPE = the first recipe in SPREC the worker has the tool and the ingredients for
pickrecipe:
        lda SPREC+5
        sta WN
        ldx #6
.r:     lda WN
        bne .try
        clc
        rts
.try:   stx WRECIPE
        lda SPREC,x
        jsr hastool
        bcc .skip
        ldx WRECIPE
        lda SPREC+1,x
        sta WIN
        inx
        inx
.in:    lda WIN
        beq .ok
        lda SPREC,x
        sta WNAME
        lda SPREC+1,x
        sta WNAME+1
        lda SPREC+2,x
        sta WNEED
        stx WX
        jsr avail
        ldx WX
        cmp WNEED
        bcc .skip
        inx
        inx
        inx
        dec WIN
        bra .in
.ok:    sec
        rts
.skip:  ldx WRECIPE
        jsr recipesize
        dec WN
        bra .r
; at the station: the ingredients taken, its working look, the time it takes
startwork:
        jsr wtarget
        jsr specrec
        lbcc .no
        ldx WS
        lda WREC,x
        sta WRECIPE
        tax                     ; still there?
        lda SPREC+1,x
        sta WIN
        inx
        inx
.chk:   lda WIN
        beq .take
        lda SPREC,x
        sta WNAME
        lda SPREC+1,x
        sta WNAME+1
        lda SPREC+2,x
        sta WNEED
        stx WX
        jsr avail
        ldx WX
        cmp WNEED
        lbcc .no
        inx
        inx
        inx
        dec WIN
        bra .chk
.take:  ldx WRECIPE
        lda SPREC+1,x
        sta WIN
        inx
        inx
.t:     lda WIN
        beq .go
        lda SPREC,x
        sta WNAME
        lda SPREC+1,x
        sta WNAME+1
        lda SPREC+2,x
        sta WCOUNT
        stx WX
        jsr takeavail
        ldx WX
        inx
        inx
        inx
        dec WIN
        bra .t
.go:    stx WOUT                ; (its output)
        jsr wtarget
        ldx WS
        ldz #4                  ; its look kept
        lda [SQ32],z
        sta WSPRL,x
        inz
        lda [SQ32],z
        sta WSPRH,x
        lda SPREC+2             ; the working look
        cmp #$ff
        beq .s
        ldz #5
        sta [SQ32],z
        dez
        lda SPREC+1
        sta [SQ32],z
.s:     ldx WOUT                ; its sound
        lda SPREC+13,x
        pha
        lda SPREC+14,x
        tax
        pla
        jsr sound
        ldx WOUT                ; its time: a turn each half second (ticks / 32)
        lda SPREC+11,x
        sta T3
        lda SPREC+12,x
        ldy #5
.tm:    lsr a
        ror T3
        dey
        bne .tm
        lda T3
        bne .t1
        lda #1
.t1:    ldx WS
        sta WTIMER,x
        lda #2
        sta WPHASE,x
        jmp drawview
.no:    ldx WS
        lda #0
        sta WPHASE,x
        rts
; done: its look again; what it made into a chest in the area, else on it; By Made Something
finishwork:
        jsr wtarget
        ldx WS
        ldz #4
        lda WSPRL,x
        sta [SQ32],z
        inz
        lda WSPRH,x
        sta [SQ32],z
        jsr specrec
        bcc .o
        ldz #0
        lda [SQ32],z
        sta CRX
        ldz #2
        lda [SQ32],z
        sta CRY
        ldz #7
        lda [SQ32],z
        and #$f0
        sta SPBITS
        ldx WS                  ; past its ingredients: the output
        lda WREC,x
        tax
        lda SPREC+1,x
        sta T3
        asl a
        clc
        adc T3
        stx T3
        clc
        adc T3
        clc
        adc #2
        sta WOUT
        tax
        lda SPREC+10,x
        sta WN
        jsr areachest
.mk:    lda WN
        beq .made
        ldx WOUT
        jsr spawnrec
        jsr intochest
        dec WN
        bra .mk
.made:  jsr wtarget             ; By Made Something
        ldz #8
        lda [SQ32],z
        sta EVITEM
        inz
        lda [SQ32],z
        sta EVITEM+1
        lda #T_MADE
        jsr queueevent
        jsr drawview
.o:     rts
; WCHEST = a chest in the worker's area (not locked), or $FFFF
areachest:
        lda #$ff
        sta WCHEST
        sta WCHEST+1
        lda #0
        sta WJ
        sta WJ+1
.l:     lda WJ+1
        cmp OBJN+1
        bne .c
        lda WJ
        cmp OBJN
.c:     bcs .o
        lda WJ
        sta T5
        lda WJ+1
        sta T6
        jsr objat
        ldz #6
        lda [SQ32],z
        and #128+8
        cmp #128
        bne .n
        jsr inarea
        bcc .n
        lda WJ
        sta WCHEST
        lda WJ+1
        sta WCHEST+1
.o:     rts
.n:     inc WJ
        bne .l
        inc WJ+1
        bra .l
; the thing spawnrec just made (Q32) into WCHEST, if there is one
intochest:
        lda CNT                 ; (spawnrec found no spare: nothing made)
        ora CNT+1
        beq .o
        lda WCHEST
        and WCHEST+1
        cmp #$ff
        beq .o
        ldz #7
        lda [Q32],z
        ora #1
        sta [Q32],z
        ldz #14
        lda WCHEST
        sta [Q32],z
        inz
        lda WCHEST+1
        sta [Q32],z
.o:     rts

; ---- the fields ----
; carry set: WFOUND a ripe plant in the area (WRECIPE 0) - or soil to sow with a seed at hand (WRECIPE its plant + 1)
findplant:
        lda #0
        sta WJ
        sta WJ+1
.l:     lda WJ+1
        cmp OBJN+1
        bne .c
        lda WJ
        cmp OBJN
.c:     bcc .one
        clc
        rts
.one:   lda WJ
        sta T5
        lda WJ+1
        sta T6
        jsr objat
        jsr inarea
        bcc .n
        jsr claimed
        bcs .n
        jsr specrec
        bcc .soil
        cmp #SP_PLANT
        bne .n
        ldz #12                 ; ripe?
        lda [SQ32],z
        clc
        adc #1
        cmp SPREC+1
        bne .n
        lda SPREC+24            ; its tool
        jsr hastool
        bcc .n
        lda #0
        sta WRECIPE
        bra .yes
.soil:  jsr soilplant           ; soil a plant grows from, its seed at hand
        bcc .n
        clc
        adc #1
        sta WRECIPE
.yes:   lda WJ
        sta WFOUND
        lda WJ+1
        sta WFOUND+1
        sec
        rts
.n:     inc WJ
        bne .l
        inc WJ+1
        bra .l
; SQ32 is soil: carry set, A = the plant (special) sown in it, if a seed for it is at hand
soilplant:
        ldz #8
        lda [SQ32],z
        sta WSOIL
        inz
        lda [SQ32],z
        sta WSOIL+1
        ldx #3
.k:     lda SQ32,x
        sta WKEEP2,x
        dex
        bpl .k
        lda #0
        sta WK
.l:     jsr specn               ; the WK-th special's record
        bcc .no
        lda SPREC
        cmp #SP_PLANT
        bne .n
        lda SPREC+30            ; its soil's name
        cmp WSOIL
        bne .n
        lda SPREC+31
        cmp WSOIL+1
        bne .n
        lda SPREC+41            ; its seed: at hand?
        cmp #$ff
        beq .n
        sta WNAME+1
        lda SPREC+40
        sta WNAME
        jsr avail
        beq .n
        jsr .back
        lda WK
        sec
        rts
.n:     inc WK
        bne .l
.no:    jsr .back
        clc
        rts
.back:  ldx #3
.r:     lda WKEEP2,x
        sta SQ32,x
        dex
        bpl .r
        rts
; SPREC = special WK's record (through a borrowed object's Other $Dxxx); carry clear: past them
specn:  ldx #3
.s:     lda SQ32,x
        sta WKEEP,x
        dex
        bpl .s
        lda #<SPFAKE
        sta SQ32
        lda #>SPFAKE
        sta SQ32+1
        lda #0
        sta SQ32+2
        sta SQ32+3
        lda WK
        sta SPFAKE+10
        lda #$d0
        sta SPFAKE+11
        jsr specrec
        php
        ldx #3
.r:     lda WKEEP,x
        sta SQ32,x
        dex
        bpl .r
        plp
        rts
; next to the plant (or soil): harvest it, or sow it
fieldwork:
        jsr wtarget
        ldx WS
        lda WREC,x
        beq .harvest
        sec                     ; sow: a seed used, the soil becomes the plant (its first stage)
        sbc #1
        sta WK
        jsr specn
        lda SPREC+40
        sta WNAME
        lda SPREC+41
        sta WNAME+1
        lda #1
        sta WCOUNT
        jsr takeavail
        jsr wtarget
        ldz #8
        lda SPREC+42
        sta [SQ32],z
        inz
        lda SPREC+43
        sta [SQ32],z
        inz
        lda WK
        sta [SQ32],z
        inz
        lda #$d0
        sta [SQ32],z
        inz
        lda #0
        sta [SQ32],z
        inz
        sta [SQ32],z
        ldz #4
        lda SPREC+2
        sta [SQ32],z
        inz
        lda SPREC+3
        sta [SQ32],z
        jmp drawview
.harvest:
        jsr specrec
        lbcc .o
        lda SPREC+13
        cmp #$ff
        lbeq .o
        lda SPREC+28
        ldx SPREC+29
        jsr sound
        ldz #0
        lda [SQ32],z
        sta CRX
        ldz #2
        lda [SQ32],z
        sta CRY
        ldz #7
        lda [SQ32],z
        and #$f0
        sta SPBITS
        ldx #3
.k:     lda SQ32,x
        sta CROBJ,x
        dex
        bpl .k
        jsr areachest           ; the produce: into a chest there, else where it grew
        lda SPREC+22
        sta WN
.mk:    lda WN
        beq .made
        ldx #12
        jsr spawnrec
        jsr intochest
        dec WN
        bra .mk
.made:  ldx #3
.r:     lda CROBJ,x
        sta SQ32,x
        dex
        bpl .r
        lda SPREC+27            ; taken whole: its soil left
        beq .back
        ldz #6
        lda [SQ32],z
        ora #32
        sta [SQ32],z
        lda SPREC+31
        cmp #$ff
        beq .d
        ldx #30
        jsr spawnrec
        bra .d
.back:  ldz #12
        lda SPREC+26
        sta [SQ32],z
        inz
        lda #0
        sta [SQ32],z
        jsr plantlook
.d:     jmp drawview
.o:     rts

WACT:   .byte 0
WSX:    .byte 0
WSY:    .byte 0
WS:     .byte 0
WJ:     .word 0
WFOUND: .word 0
WRECIPE: .byte 0
WNAME:  .word 0
WCODE:  .word 0
WCOUNT: .byte 0
WNEED:  .byte 0
WIN:    .byte 0
WN:     .byte 0
WX:     .byte 0
WK:     .byte 0
WKIND:  .byte 0
WOUT:   .byte 0
WSOIL:  .word 0
WCHEST: .word $ffff
WKEEP:  .fill 4
WKEEP2: .fill 4
HONLY:  .byte 0
SPHEAD: .word 0
SPFAKE: .fill 16
WLO:    .fill WSLOTS
WMI:    .fill WSLOTS
WHI:    .fill WSLOTS
WPHASE: .fill WSLOTS
WTGTL:  .fill WSLOTS
WTGTH:  .fill WSLOTS
WREC:   .fill WSLOTS
WTIMER: .fill WSLOTS
WSPRL:  .fill WSLOTS
WSPRH:  .fill WSLOTS

CRX:    .byte 0
CRY:    .byte 0
SPBITS: .byte 0
CRQTY:  .byte 0
CRN:    .byte 0
CRAT:   .byte 0
CRIN:   .byte 0
CROUT:  .byte 0
CRSND:  .word 0
CRJ:    .byte 0
SPK:    .byte 0
GRN:    .word 0
GRSEEN: .byte 0
CNT2:   .word 0
CCOUNT: .byte 0
RGNAME: .word 0
RGLEFT: .byte 0
JOBOBJ: .fill JOBS*2
JOBEND: .fill JOBS*2
JOBQTY: .fill JOBS*2
JOBLOOK: .fill JOBS*2
JOBITEM: .fill JOBS*10
SPREC:  .fill 256
