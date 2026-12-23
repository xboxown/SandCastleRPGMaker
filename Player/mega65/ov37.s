; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 37: special things, part 2 - kegs, windows and glass (the IIgs's keg.s,
; window.s - U6GameWindow.Mechanisms.cs): a powder keg (13): Use lights its fuse (if lit that way: its lit look, its fuse sound,
; "You light the fuse of {0}!"); the fuse burns down (its ticks), then it goes off - gone, its blast sound, everyone within its
; reach hurt (the Avatar, the party, the map's characters), breakable things struck (overlay 14), other kegs in reach set off a
; moment later; "{0} explodes!". Struck - it goes off at once, if set so. A window (14): Use opens / shuts its shutters (its looks,
; its sounds); broken, it stays with its broken look (shutters gone). Glass (15) shattered: its shards where it stood. b1006.
        jmp specuse2            ; +0 Use on DROPREC: carry set - a keg or a window
        jmp broken              ; +3 DROPREC broke (overlay 14): carry set - it stays, changed (a window, glass's shards)
        jmp struck              ; +6 DROPREC struck (overlay 14): carry set - a keg that went off
        jmp kegrun              ; +9 the idle loop: fuses burnt down go off
        jmp linked              ; +12 a lever's linked thing DROPREC (overlay 38): a window's shutters, a keg lit - carry set
        jmp douse               ; +15 a liquid on DROPREC (overlay 40): carry set - its burning fuse put out (its unlit look)

douse:  jsr dropq
        jsr kegfind
        bcc .no
        txa
        clc
        adc #6
        tay
        ldz #4
        lda KGTAB,y
        sta [SQ32],z
        inz
        lda KGTAB+1,y
        sta [SQ32],z
        jsr kegdrop
        sec
        rts
.no:    clc
        rts

linked: jsr dropq
        jsr specrec
        bcc .no
        cmp #SP_WINDOW
        bne .kg
        lda SPREC+1
        and #1
        beq .y
        jsr winbroken
        bcs .y
        jsr wintoggle
.y:     sec
        rts
.kg:    cmp #SP_KEG
        bne .no
        jsr kegfind
        bcs .y
        lda SPREC+1
        ldx SPREC+2
        jsr keglight
        sec
        rts
.no:    clc
        rts
SP_KEG    = 13
SP_WINDOW = 14
SP_GLASS  = 15
W_KEGBOOM  = 128
W_KEGLIT   = 129
W_NOEFFECT = 117
SQ32  = $b0                     ; (the thing: far)
SR32  = $b4                     ; (the specials: far)
KG_N  = 8

; A = the special kind of SQ32 (its record in SPREC); carry clear: not a special (as overlay 36's)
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
        cpx #16
        bne .cp
        lda SPREC
        sec
        rts
.no:    clc
        rts
dropq:  ldx #3
.c:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .c
        rts
; FMTNAME = SQ32's name ({0})
thname: ldz #8
        lda [SQ32],z
        pha
        inz
        lda [SQ32],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .c
        rts
; sound A / X ($FFFF none) once (overlay 24)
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

; ---- Use ----
specuse2:
        jsr dropq
        jsr specrec
        bcc .no
        cmp #SP_KEG
        beq keguse
        cmp #SP_WINDOW
        bne .no
        jmp winuse
.no:    clc
        rts

keguse: jsr newline
        lda SPREC+12            ; lit by Use?
        and #1
        bne .l
        jsr thname
        lda #W_NOEFFECT
        bra .say
.l:     jsr kegfind
        bcc .new
        sec                     ; already burning
        rts
.new:   lda SPREC+1             ; its ticks
        ldx SPREC+2
        jsr keglight
        jsr thname
        lda #W_KEGLIT
.say:   ldx #0
        jsr format
        jsr drawview
        jsr promptline
        sec
        rts
; SQ32's fuse lit, A / X ticks (60ths) to go: into KGTAB (its frame then - ticks x 5 / 6 - its unlit look), its lit look, sound
keglight:
        sta T5
        stx T6
        lda KGN
        cmp #KG_N
        bcc .r
        rts
.r:     lda T5                  ; frames = ticks - ticks / 6 (about)
        sta T3
        lda T6
        sta T4
        ldx #0
.d:     lda T4
        bne .s
        lda T3
        cmp #6
        bcc .dd
.s:     sec
        lda T3
        sbc #6
        sta T3
        lda T4
        sbc #0
        sta T4
        inx
        bne .d
.dd:    stx T7
        sec
        lda T5
        sbc T7
        sta T5
        lda T6
        sbc #0
        sta T6
        lda KGN                 ; 10 bytes an entry: the keg (4), its frame (2), its unlit look (2), (2)
        asl a
        sta T7
        asl a
        asl a
        clc
        adc T7
        tax
        ldy #0
.c:     lda SQ32,y
        sta KGTAB,x
        inx
        iny
        cpy #4
        bne .c
        clc
        lda FRAMES
        adc T5
        sta KGTAB,x
        lda FRAMES+1
        adc T6
        sta KGTAB+1,x
        ldz #4                  ; its unlit look kept
        lda [SQ32],z
        sta KGTAB+2,x
        inz
        lda [SQ32],z
        sta KGTAB+3,x
        inc KGN
        lda SPREC+7             ; lit look
        cmp #$ff
        beq .s2
        ldz #4
        lda SPREC+6
        sta [SQ32],z
        inz
        lda SPREC+7
        sta [SQ32],z
.s2:    lda SPREC+8             ; its fuse sound
        ldx SPREC+9
        jmp sound
; carry set: SQ32's fuse burns (X its entry)
kegfind:
        ldx #0
        ldy KGN
.l:     cpy #0
        beq .no
        lda KGTAB,x
        cmp SQ32
        bne .n
        lda KGTAB+1,x
        cmp SQ32+1
        bne .n
        lda KGTAB+2,x
        cmp SQ32+2
        beq .y
.n:     txa
        clc
        adc #10
        tax
        dey
        bra .l
.y:     sec
        rts
.no:    clc
        rts
; entry X out of KGTAB (the last moved into it)
kegdrop:
        dec KGN
        lda KGN
        asl a
        sta T7
        asl a
        asl a
        clc
        adc T7
        tay
        lda #10
        sta T7
.c:     lda KGTAB,y
        sta KGTAB,x
        inx
        iny
        dec T7
        bne .c
        rts
; the idle loop: a fuse burnt down - it goes off
kegrun: lda KGN
        bne .t
        rts
.t:     lda KGN                 ; (entries: X < KGN x 10)
        asl a
        sta KGN10
        asl a
        asl a
        clc
        adc KGN10
        sta KGN10
        ldx #0
.l:     cpx KGN10
        bcs .o
        sec                     ; FRAMES past its frame?
        lda FRAMES
        sbc KGTAB+4,x
        lda FRAMES+1
        sbc KGTAB+5,x
        bmi .n
        ldy #0
.q:     lda KGTAB,x
        sta SQ32,y
        inx
        iny
        cpy #4
        bne .q
        dex
        dex
        dex
        dex
        jsr kegdrop
        jsr specrec
        jsr kegboom
        jmp kegrun
.n:     txa
        clc
        adc #10
        tax
        bra .l
.o:     rts
; SQ32 (a keg, SPREC its record) goes off
kegboom:
        ldz #6
        lda [SQ32],z
        and #32+64              ; gone, carried: not here
        beq .go
        rts
.go:    jsr kegfind             ; (off the burning list)
        bcc .nb
        jsr kegdrop
.nb:    ldz #6                  ; gone
        lda [SQ32],z
        ora #32
        sta [SQ32],z
        lda SPREC+10            ; its blast
        ldx SPREC+11
        jsr sound
        jsr newline
        jsr thname
        lda #W_KEGBOOM
        ldx #0
        jsr format
        lda SPREC+3             ; reach, damage least .. most
        sta KR
        lda SPREC+4
        sta KMIN
        lda SPREC+5
        sta KMAX
        ldz #0
        lda [SQ32],z
        sta KX
        ldz #2
        lda [SQ32],z
        sta KY
        jsr blast               ; everyone in reach hurt
        jsr objs0               ; the things in reach: kegs set off, breakable things struck
.l:     lda CNT
        ora CNT+1
        bne .th
        jmp .done
.th:    ldz #6
        lda [Q32],z
        and #32+64
        lbne .nx
        ldz #0
        lda [Q32],z
        sec
        sbc KX
        jsr absa
        cmp KR
        beq .ix
        bcs .nx
.ix:    ldz #2
        lda [Q32],z
        sec
        sbc KY
        jsr absa
        cmp KR
        beq .iy
        bcs .nx
.iy:    ldx #3
.c:     lda Q32,x
        sta SQ32,x
        sta DROPREC,x
        dex
        bpl .c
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
        jsr specrec
        bcc .br
        cmp #SP_KEG
        bne .br
        jsr kegfind             ; a keg: set off a moment later
        bcs .rs
        lda #15
        ldx #0
        jsr keglight
        bra .rs
.br:    jsr dmg                 ; anything else: struck (overlay 14 - if it breaks)
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #14
        jsr ovcall
.rs:    pla
        sta Q32+2
        pla
        sta Q32+1
        pla
        sta Q32
        pla
        sta CNT+1
        pla
        sta CNT
.nx:    jsr objnext
        jmp .l
.done:  jsr drawview
        jmp promptline
; A = a random damage KMIN..KMAX
dmg:    lda KMIN
        sta EXA
        lda KMAX
        sta EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        rts
; everyone within KR of KX, KY hurt (the Avatar, the party, the map's characters - floor.s BlastAt; overlay 7's hurt)
blast:  lda PX                  ; the Avatar
        sec
        sbc KX
        jsr absa
        cmp KR
        beq .a1
        bcs .mem
.a1:    lda PY
        sec
        sbc KY
        jsr absa
        cmp KR
        beq .a2
        bcs .mem
.a2:    lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        jsr hurtwp
.mem:   lda PARTYN              ; the members
        sta KN
        ldx #3
.p:     lda PARTYP,x
        sta WP,x
        dex
        bpl .p
.ml:    lda KN
        beq .chars
        jsr inreach
        bcc .mn
        jsr hurtwp
.mn:    clc
        lda WP
        adc #64
        sta WP
        bcc .m2
        inc WP+1
.m2:    dec KN
        bra .ml
.chars: ldx #3                  ; the map's characters (not dead)
.p2:    lda CHRS,x
        sta KC,x
        dex
        bpl .p2
        lda CHRN
        sta KN2
        lda CHRN+1
        sta KN2+1
.cl:    lda KN2
        ora KN2+1
        beq .o
        ldx #3
.c2:    lda KC,x
        sta WP,x
        dex
        bpl .c2
        ldz #6
        lda [WP],z
        and #4
        bne .cn
        jsr inreach
        bcc .cn
        jsr hurtwp
.cn:    clc
        lda KC
        adc #64
        sta KC
        bcc .c3
        inc KC+1
        bne .c3
        inc KC+2
.c3:    lda KN2
        bne .c4
        dec KN2+1
.c4:    dec KN2
        bra .cl
.o:     rts
; carry set: WP within KR of KX, KY
inreach:
        ldz #0
        lda [WP],z
        sec
        sbc KX
        jsr absa
        cmp KR
        beq .y1
        bcs .no
.y1:    ldz #2
        lda [WP],z
        sec
        sbc KY
        jsr absa
        cmp KR
        beq .y
        bcs .no
.y:     sec
        rts
.no:    clc
        rts
; WP hurt by a random damage (overlay 7: told; it can kill) - WP kept
hurtwp: ldx #3
.k:     lda WP,x
        sta KW,x
        dex
        bpl .k
        jsr dmg
        sta OVA
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #7
        jsr ovcall
        ldx #3
.r:     lda KW,x
        sta WP,x
        dex
        bpl .r
        rts
absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts

; ---- struck (overlay 14): a keg that goes off when struck ----
struck: jsr dropq
        jsr specrec
        bcc .no
        cmp #SP_KEG
        bne .no
        lda SPREC+12
        and #2
        beq .no
        jsr kegboom
        sec
        rts
.no:    clc
        rts

; ---- windows (window.s) ----
winuse: jsr winbroken
        bcs .o
        lda SPREC+1             ; shutters?
        and #1
        beq .o
        jsr wintoggle
.o:     jsr promptline
        sec
        rts
wintoggle:
        ldz #6                  ; open <-> shut
        lda [SQ32],z
        eor #16
        sta [SQ32],z
        and #16
        beq .shut
        lda SPREC+4             ; open: its open look, sound
        sta T3
        lda SPREC+5
        sta T4
        lda SPREC+8
        ldx SPREC+9
        bra .set
.shut:  lda SPREC+2
        sta T3
        lda SPREC+3
        sta T4
        lda SPREC+10
        ldx SPREC+11
.set:   pha
        phx
        lda T4
        cmp #$ff
        beq .snd
        ldz #4
        lda T3
        sta [SQ32],z
        inz
        lda T4
        sta [SQ32],z
.snd:   plx
        pla
        jsr sound
        jmp drawview
; carry set: the window SQ32 is broken (its look the broken one)
winbroken:
        lda SPREC+7
        cmp #$ff
        beq .no
        ldz #4
        lda [SQ32],z
        cmp SPREC+6
        bne .no
        inz
        lda [SQ32],z
        cmp SPREC+7
        bne .no
        sec
        rts
.no:    clc
        rts
; broken (overlay 14): carry set if it stays, changed - a window with a broken look; glass with shards becomes them
broken: jsr dropq
        jsr specrec
        lbcc .gone
        cmp #SP_WINDOW
        bne .gl
        lda SPREC+7
        cmp #$ff
        lbeq .gone
        ldz #4                  ; broken: that look, shutters gone with the glass
        lda SPREC+6
        sta [SQ32],z
        inz
        lda SPREC+7
        sta [SQ32],z
        ldz #6
        lda [SQ32],z
        and #$ff-16
        sta [SQ32],z
        sec
        rts
.gl:    cmp #SP_GLASS
        bne .gone
        lda SPREC+2             ; its shards ($FFFF none)
        cmp #$ff
        beq .gone
        ldz #8                  ; its shards where it stood (its place reused)
        lda SPREC+1
        sta [SQ32],z
        inz
        lda SPREC+2
        sta [SQ32],z
        ldz #4
        lda SPREC+3
        sta [SQ32],z
        inz
        lda SPREC+4
        sta [SQ32],z
        ldz #12
        lda SPREC+5
        sta [SQ32],z
        inz
        lda SPREC+6
        sta [SQ32],z
        ldz #6
        lda SPREC+7
        and #$ff-32-64
        sta [SQ32],z
        inz
        lda [SQ32],z
        and #$f0                ; (its map)
        sta T5
        lda SPREC+8
        and #$0e
        ora T5
        sta [SQ32],z
        ldz #10
        lda SPREC+9
        sta [SQ32],z
        inz
        lda SPREC+10
        sta [SQ32],z
        sec
        rts
.gone:  clc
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
KGN10:  .byte 0
KGTAB:  .fill KG_N*10
KR:     .byte 0
KMIN:   .byte 0
KMAX:   .byte 0
KX:     .byte 0
KY:     .byte 0
KN:     .byte 0
KN2:    .word 0
KC:     .fill 4
KW:     .fill 4
SPREC:  .fill 16
