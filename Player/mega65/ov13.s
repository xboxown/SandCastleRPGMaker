; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 13 - the world changed by events (the IIgs's ext.s): EXT 63 TILE
; (Change Tile), 7 BEHAV (Change Behavior), 43 PORTRAIT (Change Portrait). b955.
S_ACT  = 50
S_TX   = 52
S_TY   = 54
S_KEY  = 56
C_BEHAV = 44
        jmp xttile              ; +0 EXT 63
        jmp xtbehav             ; +3 EXT 7
        jmp xtportrait          ; +6 EXT 43
        jmp xtrunhere           ; +9 EXT 61
        jmp xtverb              ; +12 EXT 58
        jmp xttakec             ; +15 EXT 5
        jmp xtcharges           ; +18 EXT 25
        jmp xtaskdir            ; +21 EXT 57 ASKDIR
        jmp askdirkey           ; +24 a key while it waits (MODE 22)

; EXT 57 ASKDIR xvar yvar dirvar thingvar need (11 bytes; cmds2.s XtAskDir): the event waits for a cursor key (Escape: on,
; nothing set) - the square that way from the party into xvar, yvar; the direction's word into dirvar (a text); the thing
; there's handle (its number, -1 none) into thingvar ($FFFF none). ("Last command succeeded" with its port.)
xtaskdir:
        ldx #0
        ldz #2
.r:     lda [TALKW],z
        sta ADVARS,x
        inz
        inx
        cpx #8
        bne .r
        clc
        lda TPC
        adc #11
        sta ADPC
        lda TPC+1
        adc #0
        sta ADPC+1
        lda #22
        sta MODE
        rts
askdirkey:
        sta T1KEY
        cmp #27
        beq .esc
        cmp #3
        bne .k
.esc:   jmp adback
.k:     ldx #$ff                ; left / right / down / up
        ldy #0
        lda #ADWEST-ADWORDS
        sta ADW
        lda T1KEY
        cmp #157
        beq .ok
        ldx #1
        lda #ADEAST-ADWORDS
        sta ADW
        lda T1KEY
        cmp #29
        beq .ok
        ldx #0
        ldy #1
        lda #ADSOUTH-ADWORDS
        sta ADW
        lda T1KEY
        cmp #17
        beq .ok
        ldy #$ff
        lda #ADNORTH-ADWORDS
        sta ADW
        lda T1KEY
        cmp #145
        beq .ok
        rts                     ; not a direction: it waits on
.ok:    stx ADDX
        sty ADDY
        ldx #0                  ; the word: shown, and into FMTBUF (the core's - overlay 4 reads it)
        ldy ADW
.w:     lda ADWORDS,y
        sta FMTBUF,x
        beq .wd
        phx
        phy
        jsr drawch
        ply
        plx
        inx
        iny
        bra .w
.wd:    clc
        lda PX
        adc ADDX
        sta ADTX
        clc
        lda PY
        adc ADDY
        sta ADTY
        lda ADVARS              ; xvar, yvar
        and ADVARS+1
        cmp #$ff
        beq .ny
        lda ADVARS
        sta T3
        lda ADVARS+1
        sta T4
        lda ADTX
        sta EXA
        lda #0
        sta EXA+1
        jsr setvarnum
.ny:    lda ADVARS+2
        and ADVARS+3
        cmp #$ff
        beq .nd
        lda ADVARS+2
        sta T3
        lda ADVARS+3
        sta T4
        lda ADTY
        sta EXA
        lda #0
        sta EXA+1
        jsr setvarnum
.nd:    lda ADVARS+4            ; dirvar: the word, a text
        and ADVARS+5
        cmp #$ff
        beq .nt
        lda #<FMTBUF
        sta FP32
        lda #>FMTBUF
        sta FP32+1
        lda #0
        sta FP32+2
        sta FP32+3
        lda #0
        ldx #45
        jsr txcall
        lda ADVARS+4
        sta T3
        lda ADVARS+5
        sta T4
        lda #9
        ldx #9
        jsr txcall
.nt:    lda ADVARS+6            ; thingvar: the topmost thing there, -1 none
        and ADVARS+7
        cmp #$ff
        beq adback
        lda #$ff
        sta EXA
        sta EXA+1
        jsr objfirst
.l:     lda CNT
        ora CNT+1
        beq .st
        ldz #6
        lda [Q32],z
        and #96
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp ADTX
        bne .n
        ldz #2
        lda [Q32],z
        cmp ADTY
        bne .n
        sec
        lda Q32
        sbc OBJS
        sta EXA
        lda Q32+1
        sbc OBJS+1
        sta EXA+1
        ldx #4
.dv:    lsr EXA+1
        ror EXA
        dex
        bne .dv
.n:     jsr objnext
        bra .l
.st:    lda ADVARS+6
        sta T3
        lda ADVARS+7
        sta T4
        jsr setvarnum
adback: jsr newline
        lda #3
        sta MODE
        lda ADPC
        sta TPC
        lda ADPC+1
        sta TPC+1
        jmp runtalk
ADVARS: .fill 8
ADPC:   .word 0
ADDX:   .byte 0
ADDY:   .byte 0
ADTX:   .byte 0
ADTY:   .byte 0
ADW:    .byte 0
T1KEY:  .byte 0
ADWORDS:
ADNORTH: .text "North"
        .byte 0
ADSOUTH: .text "South"
        .byte 0
ADEAST: .text "East"
        .byte 0
ADWEST: .text "West"
        .byte 0

; EXT 25 CHARGES who name op var amountvar (13 bytes; ext.s XtCharges): Item Charges - the first thing of that name the one
; carries (bags too): op 0 read, 1 set, 2 add (the amount from amountvar); its charges then into var ($FFFF none). Charges:
; the core's table (items.s ChgObj / ChgLeft) - a thing not counted yet has its special's own number (0 if none).
xtcharges:
        jsr readwho2
        ldz #6
        jsr tword
        sta TCNAME
        stx TCNAME+1
        ldz #8
        lda [TALKW],z
        sta CHOP
        ldz #11                 ; the amount: amountvar's value
        jsr tword
        sta T3
        stx T4
        and T4
        cmp #$ff
        beq .na
        jsr getvar
        lda EXA
        sta CHAMT
        lda EXA+1
        sta CHAMT+1
.na:    jsr tcowner             ; TCOWN: who's owner code
        jsr objfirst
.l:     lda CNT
        ora CNT+1
        bne .one
        jmp .done
.one:   ldz #6
        lda [Q32],z
        and #32
        bne .n
        ldz #8
        lda [Q32],z
        cmp TCNAME
        bne .n
        inz
        lda [Q32],z
        cmp TCNAME+1
        bne .n
        jsr topholder           ; carried (at the top of its bags) by who?
        bcs .got
.n:     jsr objnext
        bra .l
.got:   sec                     ; its number
        lda Q32
        sbc OBJS
        sta UC
        lda Q32+1
        sbc OBJS+1
        sta UC+1
        ldx #4
.dv:    lsr UC+1
        ror UC
        dex
        bne .dv
        lda #0                  ; its own number: a special's (Other $Dxxx: the specials part's record, byte 3)
        sta CHDEF
        sta CHDEF+1
        ldz #11
        lda [Q32],z
        and #$f0
        cmp #$d0
        bne .nd
        ldz #10
        lda [Q32],z
        sta T3
        inz
        lda [Q32],z
        and #$0f
        sta T4
        jsr specrec             ; P32 = its record (carry set)
        bcc .nd
        ldz #3
        lda [P32],z
        sta CHDEF
.nd:    jsr chargeget
        sta CHNOW
        stx CHNOW+1
        lda CHOP
        beq .rd
        cmp #1
        beq .cset
        clc                     ; add (never below 0)
        lda CHNOW
        adc CHAMT
        sta CHNOW
        lda CHNOW+1
        adc CHAMT+1
        sta CHNOW+1
        bpl .cst
        bra .zero
.cset:  lda CHAMT
        sta CHNOW
        lda CHAMT+1
        sta CHNOW+1
        bpl .cst
.zero:  lda #0
        sta CHNOW
        sta CHNOW+1
.cst:   jsr chargeset
.rd:    ldz #9                  ; into var
        jsr tword
        sta T3
        stx T4
        and T4
        cmp #$ff
        beq .done
        lda CHNOW
        sta EXA
        lda CHNOW+1
        sta EXA+1
        jsr setvarnum
.done:  lda #13
        jsr tpcadd
        jmp runtalk
; TCOWN = JMAP / JIDX's owner code
tcowner:
        lda JMAP
        and JMAP+1
        cmp #$ff
        bne .ch
        lda #$ff
        sta TCOWN
        sta TCOWN+1
        rts
.ch:    lda JMAP
        lsr a
        lsr a
        ora #$80
        sta TCOWN+1
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta TCOWN
        rts
; carry set: Q32 (or the bag it is in, up to 10 deep) is carried by TCOWN
topholder:
        ldx #3
.c:     lda Q32,x
        sta FP32,x
        dex
        bpl .c
        ldy #10
.up:    ldz #7
        lda [FP32],z
        and #1
        beq .top
        ldz #14                 ; its bag: OBJS + in x 16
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
.top:   ldz #6
        lda [FP32],z
        and #96
        cmp #64
        bne .no
        ldz #14
        lda [FP32],z
        cmp TCOWN
        bne .no
        inz
        lda [FP32],z
        cmp TCOWN+1
        bne .no
        sec
        rts
.no:    clc
        rts
; P32 = special T3, T4's record (the specials part: count, offsets, size, the records) - carry set; else carry clear
specrec:
        lda #M_SPECIALS
        jsr part
        ldz #1
        lda [P32],z
        cmp T4
        lbcc .no
        bne .ok
        ldz #0
        lda [P32],z
        cmp T3
        bcc .no
        beq .no
.ok:    ldz #0                  ; its records: past count, offsets (2 each), size
        lda [P32],z
        sta T5
        ldz #1
        lda [P32],z
        sta T6
        asl T5
        rol T6
        asl T3                  ; its offset: at 2 + n x 2
        rol T4
        clc
        lda P32
        adc T3
        sta FP32
        lda P32+1
        adc T4
        sta FP32+1
        lda P32+2
        adc #0
        sta FP32+2
        lda P32+3
        sta FP32+3
        ldz #2
        lda [FP32],z
        sta T3
        inz
        lda [FP32],z
        sta T4
        clc                     ; the blob: P32 + 2 + count x 2 + 2, then + its offset
        lda T5
        adc #4
        sta T5
        bcc .b
        inc T6
.b:     clc
        lda T5
        adc T3
        sta T5
        lda T6
        adc T4
        sta T6
        clc
        lda P32
        adc T5
        sta P32
        lda P32+1
        adc T6
        sta P32+1
        bcc .x
        inc P32+2
.x:     sec
        rts
.no:    clc
        rts
; A, X = the charges left of object UC (CHDEF: a new one's)
chargeget:
        ldx #0
.l:     cpx CHGN
        bcs .new
        lda CHGOBJ,x
        cmp UC
        bne .n
        lda CHGOBJ+1,x
        cmp UC+1
        bne .n
        lda CHGLEFT,x
        pha
        lda CHGLEFT+1,x
        tax
        pla
        rts
.n:     inx
        inx
        bra .l
.new:   lda CHDEF
        ldx CHDEF+1
        rts
; object UC's charges left = CHNOW
chargeset:
        ldx #0
.l:     cpx CHGN
        bcs .new
        lda CHGOBJ,x
        cmp UC
        bne .n
        lda CHGOBJ+1,x
        cmp UC+1
        beq .set
.n:     inx
        inx
        bra .l
.new:   cpx #CHG_N*2
        bcs .o
        lda UC
        sta CHGOBJ,x
        lda UC+1
        sta CHGOBJ+1,x
        inc CHGN
        inc CHGN
.set:   lda CHNOW
        sta CHGLEFT,x
        lda CHNOW+1
        sta CHGLEFT+1,x
.o:     rts
CHOP:   .byte 0
CHAMT:  .word 0
CHDEF:  .word 0
CHNOW:  .word 0
UC:     .word 0

; EXT 5 TAKEC who x y name count (12 bytes; ext.s XtTakeC): Take From Container - the container at x, y on this map (locked:
; given up): that many of the things of that name in it ($FFFF: everything) are carried by who. (Walking up to it first,
; weights: with their ports.)
xttakec:
        jsr readwho2
        ldz #6
        lda [TALKW],z
        sta TCX
        ldz #8
        lda [TALKW],z
        sta TCY
        ldz #10
        jsr tword
        sta TCNAME
        stx TCNAME+1
        ldz #12
        jsr tword
        sta TCLEFT
        stx TCLEFT+1
        lda JMAP                ; the owner code: the Avatar $FFFF, else $8000 | map x 64 | place
        and JMAP+1
        cmp #$ff
        bne .ch
        lda #$ff
        sta TCOWN
        sta TCOWN+1
        bra .box
.ch:    lda JMAP
        lsr a
        lsr a
        ora #$80
        sta TCOWN+1
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta TCOWN
.box:   jsr objfirst            ; the container there: on this map, not gone, not carried / inside
.b:     lda CNT
        ora CNT+1
        bne .b1
        jmp .done
.b1:    ldz #6
        lda [Q32],z
        and #96+128
        cmp #128
        bne .bn
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .bn
        ldz #0
        lda [Q32],z
        cmp TCX
        bne .bn
        ldz #2
        lda [Q32],z
        cmp TCY
        beq .bx
.bn:    jsr objnext
        bra .b
.bx:    ldz #6                  ; locked: given up
        lda [Q32],z
        and #8
        beq .open
        jmp .done
.open:  sec                     ; its number
        lda Q32
        sbc OBJS
        sta TCBOX
        lda Q32+1
        sbc OBJS+1
        sta TCBOX+1
        ldx #4
.dv:    lsr TCBOX+1
        ror TCBOX
        dex
        bne .dv
        jsr objfirst
.l:     lda CNT
        ora CNT+1
        lbeq .done
        lda TCLEFT
        ora TCLEFT+1
        beq .done
        ldz #6                  ; inside (not gone), in it
        lda [Q32],z
        and #32
        bne .n
        inz
        lda [Q32],z
        and #1
        beq .n
        ldz #14
        lda [Q32],z
        cmp TCBOX
        bne .n
        inz
        lda [Q32],z
        cmp TCBOX+1
        bne .n
        lda TCNAME
        and TCNAME+1
        cmp #$ff
        beq .take
        ldz #8
        lda [Q32],z
        cmp TCNAME
        bne .n
        inz
        lda [Q32],z
        cmp TCNAME+1
        bne .n
.take:  ldz #6                  ; carried (not worn, not in a bag), theirs
        lda [Q32],z
        ora #64
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        ldz #14
        lda TCOWN
        sta [Q32],z
        inz
        lda TCOWN+1
        sta [Q32],z
        lda TCLEFT              ; ($FFFF: everything)
        and TCLEFT+1
        cmp #$ff
        beq .n
        lda TCLEFT
        bne .dl
        dec TCLEFT+1
.dl:    dec TCLEFT
.n:     jsr objnext
        lbra .l
.done:  lda #<(OV+6)            ; the grid again (overlay 8)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jsr ovcall
        lda #12
        jsr tpcadd
        jmp runtalk
objfirst:
        ldx #3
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
TCX:    .byte 0
TCY:    .byte 0
TCNAME: .word 0
TCLEFT: .word 0
TCOWN:  .word 0
TCBOX:  .word 0

; EXT 61 RUNHERE xvar yvar (6 bytes): Run Event Here - the map event on that square (the variables' values; $FFFF: the
; party's square) runs its By Run Event Here pages (trigger 9), after this event
xtrunhere:
        ldz #2
        lda [TALKW],z
        sta T3
        inz
        lda [TALKW],z
        sta T4
        and T3
        cmp #$ff
        bne .v
        lda PX
        sta RHX
        lda PY
        sta RHY
        bra .q
.v:     jsr getvar
        lda EXA
        sta RHX
        ldz #4
        lda [TALKW],z
        sta T3
        inz
        lda [TALKW],z
        sta T4
        jsr getvar
        lda EXA
        sta RHY
.q:     lda #0
        sta QEALL
        lda RHX
        sta QEX
        lda RHY
        sta QEY
        lda #9
        ldx RHX
        ldy RHY
        jsr queueevent
        lda #6
        jsr tpcadd
        jmp runtalk
RHX:    .byte 0
RHY:    .byte 0

; EXT 58 VERB key (3 bytes): Do Verb - the verb starts as its key would, once the event is over
xtverb: ldz #2
        lda [TALKW],z
        sta PENDKEY
        lda #3
        jsr tpcadd
        jmp runtalk

; EXT 63 TILE x y n (map tile)*n (7 + 4n bytes): Change Tile - the square's new picture (the editor made it: for each map that
; has the square, its tile number); on the map the Avatar is on, the square takes it (its marks - the top 3 bits - kept)
xttile: ldz #2
        lda [TALKW],z
        sta MX
        inz
        lda [TALKW],z
        sta MX+1
        inz
        lda [TALKW],z
        sta MY
        inz
        lda [TALKW],z
        sta MY+1
        inz
        lda [TALKW],z
        sta TLN
        asl a
        asl a
        clc
        adc #7
        sta TLLEN
        ldz #7
.f:     lda TLN
        beq .o
        lda [TALKW],z
        cmp CURMAP
        bne .n
        inz
        lda [TALKW],z
        dez
        cmp #0
        bne .n
        inz
        inz
        lda [TALKW],z
        sta TLT
        inz
        lda [TALKW],z
        sta TLT+1
        lda MX+1                ; on the map
        bne .o
        lda MY+1
        bne .o
        lda MAPW+1              ; (16-bit sizes: 256 wide has a 0 low byte)
        bne .wok
        lda MX
        cmp MAPW
        bcs .o
.wok:   lda MAPH+1
        bne .hok
        lda MY
        cmp MAPH
        bcs .o
.hok:
        jsr cellat              ; (P32: the square's word)
        and #$e0
        ora TLT+1
        ldz #1
        sta [P32],z
        dez
        lda TLT
        sta [P32],z
        jsr drawview
        bra .o
.n:     inz
        inz
        inz
        inz
        dec TLN
        bra .f
.o:     lda TLLEN
        jsr tpcadd
        jmp runtalk
TLN:    .byte 0
TLLEN:  .byte 0
TLT:    .word 0

; EXT 7 BEHAV who activity (7 bytes): Change Behavior - a map's character (not the Avatar) now does that activity (0 stand,
; 1 wander, 2 sleep, 3 / 4 pace, 5 loiter) where it stands, its schedule left off (flag $0800 - the schedules pass it by),
; its own behaviour kept in its schedule key; $FF: back to its schedule now
xtbehav:
        jsr readwho2
        ldz #6
        lda [TALKW],z
        sta BHACT
        jsr whorec
        lbcs .done
        jsr wpisav
        lbcs .done
        lda BHACT
        cmp #$ff
        beq .resume
        ldz #7
        lda [WP],z
        and #8
        bne .held
        ldz #C_BEHAV            ; its own behaviour kept
        lda [WP],z
        ldz #S_KEY
        sta [WP],z
        ldz #7
        lda [WP],z
        ora #8
        sta [WP],z
.held:  lda #2                  ; scheduled: this activity, here
        ldz #C_BEHAV
        sta [WP],z
        lda BHACT
        ldz #S_ACT
        sta [WP],z
        ldz #0
        lda [WP],z
        ldz #S_TX
        sta [WP],z
        ldz #2
        lda [WP],z
        ldz #S_TY
        sta [WP],z
        ldz #6                  ; awake
        lda [WP],z
        and #$ef
        sta [WP],z
        bra .done
.resume:
        ldz #7
        lda [WP],z
        and #8
        beq .done
        lda [WP],z
        and #$f7
        sta [WP],z
        ldz #S_KEY
        lda [WP],z
        ldz #C_BEHAV
        sta [WP],z
        lda #$ff
        ldz #S_KEY
        sta [WP],z
        lda #<OV                ; its schedule's activity for now (overlay 12)
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #12
        jsr ovcall
.done:  jsr drawview
        lda #7
        jsr tpcadd
        jmp runtalk
BHACT:  .byte 0

; EXT 43 PORTRAIT who pic (8 bytes): Change Portrait - their portrait (+12) is picture pic from now on (the Avatar's: 0 its
; own, else the picture + 1)
xtportrait:
        jsr readwho2
        jsr whorec
        bcs .done
        ldz #6
        lda [TALKW],z
        pha
        inz
        lda [TALKW],z
        ldz #13
        sta [WP],z
        dez
        pla
        sta [WP],z
.done:  lda #8
        jsr tpcadd
        jmp runtalk
