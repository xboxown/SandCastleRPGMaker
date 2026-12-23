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
