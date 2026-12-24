; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 38: levers, switches and buttons (the IIgs's lever.s - U6GameWindow.
; Mechanisms.cs): Use flips one (a button springs back after its time), its sound, and everything linked to it changes over -
; a door opens or shuts (unlocked, as a portcullis winch), a light goes on or out, a linked lever flips too, a window's shutters,
; a powder keg lit (overlay 37), anything else gets its By Use event. Its object's Other is $FFFB; GAME.DAT's levers: u16
; count, each 16 words - object, kind (0 lever, 1 switch, 2 button), its other look, on sound, off sound, reset turns, on,
; links (0-4), 4 links, (word 12: a pressed button's turns left). Kept here (this overlay's room is saved with the game). b1007.
        jmp leveruse            ; +0 Use on DROPREC: carry set - a lever, switch or button (pulled)
        jmp leverturn           ; +3 a turn: pressed buttons spring back
        jmp leverison           ; +6 the condition: a lever on this map (GCNAME, $FFFF any) on / off (GCHOW): carry set
LV_N  = 32
SQ32  = $b0
SR32  = $b4
DP    = $bc

; the levers copied here from GAME.DAT, the first time
lvload: lda LVLOADED
        bne .o
        inc LVLOADED
        lda #M_LEVERS
        jsr part
        ldz #0
        lda [P32],z
        cmp #LV_N
        bcc .n
        lda #LV_N
.n:     sta LVN
        clc                     ; (past the count)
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
        lda LVN                 ; 32 bytes each
        sta T5
        lda #<LVTAB
        sta DP
        lda #>LVTAB
        sta DP+1
.e:     lda T5
        beq .o
        ldz #0
.c:     lda [SR32],z
        pha
        tza
        tay
        pla
        sta (DP),y
        inz
        cpz #32
        bne .c
        clc
        lda SR32
        adc #32
        sta SR32
        bcc .s1
        inc SR32+1
        bne .s1
        inc SR32+2
.s1:    clc
        lda DP
        adc #32
        sta DP
        bcc .s2
        inc DP+1
.s2:    dec T5
        bra .e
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
; carry set: object UOBJ is lever LVX (its offset in LVTAB)
leverof:
        ldx #0
        ldy LVN
.l:     cpy #0
        beq .no
        lda LVTAB,x
        cmp UOBJ
        bne .n
        lda LVTAB+1,x
        cmp UOBJ+1
        beq .y
.n:     txa
        clc
        adc #32
        tax
        dey
        bra .l
.y:     stx LVX
        sec
        rts
.no:    clc
        rts

leveruse:
        ldx #3
.c:     lda DROPREC,x
        sta SQ32,x
        dex
        bpl .c
        ldz #10
        lda [SQ32],z
        cmp #$fb
        bne .no
        inz
        lda [SQ32],z
        cmp #$ff
        bne .no
        jsr lvload
        jsr objidx
        jsr leverof
        bcc .no
        ldx LVX
        lda LVTAB+2,x           ; a button: pressed (if it isn't still), springs back after its time
        cmp #2
        bne .flip
        lda LVTAB+12,x
        bne .done
        lda LVTAB+10,x
        bne .t
        lda #1
.t:     sta LVTAB+24,x
        inc LVPRESS
.flip:  lda #0
        sta LVDEPTH
        jsr fliplever
.done:  jsr drawview
        jsr promptline
        sec
        rts
.no:    clc
        rts

; lever LVX changes over: its look, on / off, its sound, then what it is linked to
fliplever:
        ldx LVX
        lda LVTAB,x
        sta T5
        lda LVTAB+1,x
        sta T6
        jsr objat
        ldx LVX
        ldz #4                  ; its look <-> its other look
        lda [SQ32],z
        pha
        lda LVTAB+4,x
        sta [SQ32],z
        pla
        sta LVTAB+4,x
        inz
        lda [SQ32],z
        pha
        lda LVTAB+5,x
        sta [SQ32],z
        pla
        sta LVTAB+5,x
        lda LVTAB+12,x
        eor #1
        sta LVTAB+12,x
        beq .off
        lda LVTAB+6,x
        ldy LVTAB+7,x
        bra .snd
.off:   lda LVTAB+8,x
        ldy LVTAB+9,x
.snd:   cpy #$ff
        beq .links
        sta SREQ
        sty SREQ+1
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
.links: lda LVDEPTH             ; a loop of levers stops after a few
        cmp #5
        bcs .o
        inc LVDEPTH
        ldx LVX
        lda LVTAB+14,x
        sta LVLINKS
        lda #0
        sta LVK
.k:     lda LVK
        cmp LVLINKS
        bcs .kd
        cmp #4
        bcs .kd
        asl a
        clc
        adc LVX
        tax
        lda LVTAB+16,x
        sta T5
        lda LVTAB+17,x
        sta T6
        jsr worklink
        inc LVK
        bra .k
.kd:    dec LVDEPTH
.o:     rts

; linked thing T5 / T6 changes over
worklink:
        lda LVX                 ; (kept across a nested lever)
        pha
        lda LVK
        pha
        lda LVLINKS
        pha
        lda T5
        sta UOBJ
        lda T6
        sta UOBJ+1
        jsr objat
        ldz #6
        lda [SQ32],z
        and #4                  ; a door: open <-> shut, unlocked
        beq .nd
        lda [SQ32],z
        and #$ff-8
        eor #16+1
        sta [SQ32],z
        ldz #4                  ; its looks swap
        lda [SQ32],z
        sta T3
        inz
        lda [SQ32],z
        sta T4
        ldz #10
        lda [SQ32],z
        ldz #4
        sta [SQ32],z
        ldz #11
        lda [SQ32],z
        ldz #5
        sta [SQ32],z
        ldz #10
        lda T3
        sta [SQ32],z
        inz
        lda T4
        sta [SQ32],z
        lda DOORN               ; its sound, its motion, its double door (overlay 49 - door.s DoorMoved)
        beq .dmz
        ldx #3
.dmq:   lda SQ32,x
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
        jmp .out
.nd:    ldz #11                 ; a lever: flips too
        lda [SQ32],z
        cmp #$ff
        bne .lt
        dez
        lda [SQ32],z
        cmp #$fb
        bne .ev
        jsr leverof
        bcc .out
        jsr fliplever
        bra .out
.lt:    and #$f0                ; a light ($F0xx / $F1xx): on <-> out
        cmp #$f0
        bne .sp
        lda [SQ32],z
        and #$0e
        bne .sp
        lda [SQ32],z
        eor #1
        sta [SQ32],z
        bra .out
.sp:    ldx #3                  ; a window, a powder keg (overlay 37 +15)
.q:     lda SQ32,x
        sta DROPREC,x
        dex
        bpl .q
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #37
        jsr ovcall
        bcs .out
.ev:    ldx #3                  ; anything else: its By Use event
.e:     lda SQ32,x
        sta OEOBJ,x
        dex
        bpl .e
        ldz #8
        lda [SQ32],z
        sta OENAME
        inz
        lda [SQ32],z
        sta OENAME+1
        lda #T_USED
        jsr objevqueue
.out:   pla
        sta LVLINKS
        pla
        sta LVK
        pla
        sta LVX
        rts

; each turn: pressed buttons spring back when their time is up (their look and sound, no links)
leverturn:
        lda #0
        sta LVPRESS
        ldx #0
        ldy LVN
.l:     cpy #0
        beq .o
        lda LVTAB+24,x
        beq .n
        dec LVTAB+24,x
        bne .p
        lda LVTAB+12,x
        beq .n
        phy
        stx LVX
        lda #9
        sta LVDEPTH
        jsr fliplever
        ldx LVX
        ply
        bra .n
.p:     inc LVPRESS
.n:     txa
        clc
        adc #32
        tax
        dey
        bra .l
.o:     jsr drawview
        rts

; carry set: a lever on this map named GCNAME ($FFFF any) is on / off as GCHOW
leverison:
        jsr lvload
        ldx #0
        lda LVN
        sta LVC
.l:     lda LVC
        beq .no
        lda LVTAB,x
        sta T5
        lda LVTAB+1,x
        sta T6
        phx
        jsr objat
        plx
        ldz #7                  ; on this map
        lda [SQ32],z
        and #$f0
        cmp CURBITS
        bne .n
        lda GCNAME+1
        cmp #$ff
        bne .nm
        lda GCNAME
        cmp #$ff
        beq .any
.nm:    ldz #8
        lda [SQ32],z
        cmp GCNAME
        bne .n
        inz
        lda [SQ32],z
        cmp GCNAME+1
        bne .n
.any:   lda LVTAB+12,x
        cmp GCHOW
        beq .y
.n:     txa
        clc
        adc #32
        tax
        dec LVC
        bra .l
.y:     sec
        rts
.no:    clc
        rts

LVLOADED: .byte 0
LVN:    .byte 0
LVX:    .byte 0
LVK:    .byte 0
LVC:    .byte 0
LVLINKS: .byte 0
LVDEPTH: .byte 0
UOBJ:   .word 0
LVTAB:  .fill LV_N*32
