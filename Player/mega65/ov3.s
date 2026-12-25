; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 3 - objects (the IIgs's ext.s): EXT 18 CREATE, 19 DELOBJ, 20 DELSELF,
; 21 MOVEOBJ, 22 OBJLOOK. b923. An object: 16 bytes - x, y, sprite, flags (32 gone, 64 carried, 256 inside; the top 4 bits its
; map), name, other, icon, in. SELFREC (the object whose own event runs) and OLTAB (looks changed): the core's.
        jmp xtcreate
        jmp xtdelobj
        jmp xtdelself
        jmp xtmoveobj
        jmp xtobjlook

; EXT 18 CREATE name sprite icon flags other x y (u16 each) count (u8) - 17 bytes: that many of the thing on this map at x, y
; (spare slots: gone with no name); x $FFFF: at this object's square (SELFREC)
xtcreate:
        ldz #2
        ldx #0
.r:     lda [TALKW],z
        sta CONAME,x
        inz
        inx
        cpx #14
        bne .r
        lda [TALKW],z
        sta CON
        lbeq .done
        lda COX
        and COX+1
        cmp #$ff
        bne .one
        lda SELFREC+2           ; at this object's square
        ora SELFREC+3
        lbeq .done
        jsr selfq
        ldz #0
        lda [Q32],z
        sta COX
        inz
        lda [Q32],z
        sta COX+1
        inz
        lda [Q32],z
        sta COY
        inz
        lda [Q32],z
        sta COY+1
.one:   jsr objfirst
.l:     lda CNT
        ora CNT+1
        lbeq .done
        ldz #6                  ; a spare: gone, no name
        lda [Q32],z
        and #32
        lbeq .n
        ldz #8
        lda [Q32],z
        and #$ff
        inz
        and [Q32],z
        cmp #$ff
        bne .n
        ldz #0                  ; this slot: the thing, on this map
        lda COX
        sta [Q32],z
        inz
        lda COX+1
        sta [Q32],z
        inz
        lda COY
        sta [Q32],z
        inz
        lda COY+1
        sta [Q32],z
        inz
        lda COSPR
        sta [Q32],z
        inz
        lda COSPR+1
        sta [Q32],z
        inz
        lda COFLAGS             ; & $0FFF - 32 - 64 - 256, | the map's bits
        and #$ff-32-64
        sta [Q32],z
        inz
        lda COFLAGS+1
        and #$0e
        ora CURBITS
        sta [Q32],z
        inz
        lda CONAME
        sta [Q32],z
        inz
        lda CONAME+1
        sta [Q32],z
        inz
        lda COOTHER
        sta [Q32],z
        inz
        lda COOTHER+1
        sta [Q32],z
        inz
        lda COICON
        sta [Q32],z
        inz
        lda COICON+1
        sta [Q32],z
        inz
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
        dec CON
        lbne .one
        bra .done
.n:     jsr objnext
        lbra .l
.done:  jsr drawview
        lda #17
        jsr tpcadd
        jmp runtalk

; EXT 19 DELOBJ x y name (8 bytes): the thing of that name at x, y gone for good
xtdelobj:
        jsr xtthing
        bcc .done
        jsr xtgone
.done:  lda #8
        jsr tpcadd
        jmp runtalk

; EXT 20 DELSELF (2 bytes): the object whose own event this is gone, unless carried or inside
xtdelself:
        lda SELFREC+2
        ora SELFREC+3
        beq .done
        jsr selfq
        ldz #6
        lda [Q32],z
        and #64
        bne .done
        inz
        lda [Q32],z
        and #1                  ; (256: inside)
        bne .done
        jsr xtgone
.done:  lda #2
        jsr tpcadd
        jmp runtalk

; EXT 21 MOVEOBJ x y name tox toy (12 bytes): the thing moved to another cell
xtmoveobj:
        jsr xtthing
        bcc .done
        ldz #8
        jsr tword
        sta T3
        stx T4
        ldz #10
        jsr tword
        sta T5
        stx T6
        ldz #0
        lda T3
        sta [Q32],z
        inz
        lda T4
        sta [Q32],z
        inz
        lda T5
        sta [Q32],z
        inz
        lda T6
        sta [Q32],z
        jsr drawview
.done:  lda #12
        jsr tpcadd
        jmp runtalk

; EXT 22 OBJLOOK x y name own sprite (11 bytes): the thing shown with that sprite; own 1: its own again (OLTAB: its number + 1,
; its own sprite)
xtobjlook:
        jsr xtthing
        bcs .got
        jmp .done
.got:   ldz #8
        lda [TALKW],z
        sta LKOWN
        ldz #9
        jsr tword
        sta LKSPR
        stx LKSPR+1
        jsr indexof             ; LKCODE = its number + 1
        clc
        lda T3
        adc #1
        sta LKCODE
        lda T4
        adc #0
        sta LKCODE+1
        ldx #0                  ; its entry
.f:     lda OLTAB,x
        cmp LKCODE
        bne .fn
        lda OLTAB+1,x
        cmp LKCODE+1
        beq .has
.fn:    inx
        inx
        inx
        inx
        cpx #64
        bcc .f
        lda LKOWN               ; none: back to its own - nothing to do
        bne .done
        ldx #0
.fr:    lda OLTAB,x
        ora OLTAB+1,x
        beq .new
        inx
        inx
        inx
        inx
        cpx #64
        bcc .fr
        bra .done
.new:   lda LKCODE
        sta OLTAB,x
        lda LKCODE+1
        sta OLTAB+1,x
        ldz #4
        lda [Q32],z
        sta OLTAB+2,x
        inz
        lda [Q32],z
        sta OLTAB+3,x
        bra .set
.has:   lda LKOWN
        beq .set
        ldz #4
        lda OLTAB+2,x
        sta [Q32],z
        inz
        lda OLTAB+3,x
        sta [Q32],z
        lda #0
        sta OLTAB,x
        sta OLTAB+1,x
        bra .drawn
.set:   ldz #4
        lda LKSPR
        sta [Q32],z
        inz
        lda LKSPR+1
        sta [Q32],z
.drawn: jsr drawview
.done:  lda #11
        jsr tpcadd
        jmp runtalk

; ---- helpers ----
; Q32 = the first object, CNT = how many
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
; Q32 on to the next object, CNT down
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
; Q32 = SELFREC
selfq:  ldx #3
.p:     lda SELFREC,x
        sta Q32,x
        dex
        bpl .p
        rts
; T3, T4 = Q32's object number ((Q32 - OBJS) / 16)
indexof:
        sec
        lda Q32
        sbc OBJS
        sta T3
        lda Q32+1
        sbc OBJS+1
        sta T4
        lda Q32+2
        sbc OBJS+2
        sta T5
        ldx #4
.s:     lsr T5
        ror T4
        ror T3
        dex
        bne .s
        rts

; x y name at TALKW + 2 (AOX, AOY, AONAME): Q32 = that thing on this map (not gone, carried or inside) - carry set.
; Name $FFFD: this object (SELFREC); $FFFE a thing from a variable (Find Thing's - x the variable: its value the object's number;
; its own spot and name - ext.s ThingOfVar, b1017). $FFFC a kit's piece: overlay 46 +15.
xtthing:
        ldz #2
        jsr tword
        sta AOX
        stx AOX+1
        ldz #4
        jsr tword
        sta AOY
        stx AOY+1
        ldz #6
        jsr tword
        sta AONAME
        stx AONAME+1
        cpx #$ff
        lbne .any
        cmp #$fe
        lbne .nv
        lda AOX                 ; from a variable: its value the object's number
        sta T3
        lda AOX+1
        sta T4
        jsr getvar
        lda EXA+1
        lbmi .no
        cmp OBJN+1
        bcc .vk
        lbne .no
        lda EXA
        cmp OBJN
        lbcs .no
.vk:    lda EXA
        sta T3
        lda EXA+1
        sta T4
        ldx #4
.vm:    asl T3
        rol T4
        dex
        bne .vm
        clc
        lda OBJS
        adc T3
        sta Q32
        lda OBJS+1
        adc T4
        sta Q32+1
        lda OBJS+2
        adc #0
        sta Q32+2
        lda OBJS+3
        sta Q32+3
        jsr onmap
        lbcc .no
        ldz #0                  ; its own spot and name
        lda [Q32],z
        sta AOX
        inz
        lda [Q32],z
        sta AOX+1
        inz
        lda [Q32],z
        sta AOY
        inz
        lda [Q32],z
        sta AOY+1
        ldz #8
        lda [Q32],z
        sta AONAME
        inz
        lda [Q32],z
        sta AONAME+1
        sec
        rts
.nv:    cmp #$fb                ; $FFFB: the item used on it - the very copy, carried or on this map (USEREC - ext.s ThingOfUsed;
        bne .nv2                ; b1065)
        ldx #3
.uc:    lda USEREC,x
        sta Q32,x
        dex
        bpl .uc
        lda Q32+2
        ora Q32+3
        lbeq .no
        ldz #6
        lda [Q32],z
        and #32
        lbne .no
        lda [Q32],z
        and #64
        bne .uk
        jsr onmap
        lbcc .no
.uk:    ldz #0
        lda [Q32],z
        sta AOX
        inz
        lda [Q32],z
        sta AOX+1
        inz
        lda [Q32],z
        sta AOY
        inz
        lda [Q32],z
        sta AOY+1
        ldz #8
        lda [Q32],z
        sta AONAME
        inz
        lda [Q32],z
        sta AONAME+1
        sec
        rts
.nv2:   cmp #$fc                ; a kit's piece: the body whose event runs (overlay 46 +15)
        bne .nk
        lda KITN
        lbeq .no
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #46
        jsr ovcall
        bcc .no
        jsr onmap
        bcc .no
        sec
        rts
.nk:    cmp #$fd
        bne .any
        lda SELFREC+2           ; this object
        ora SELFREC+3
        beq .no
        jsr selfq
        jsr onmap
        bcc .no
        sec
        rts
.any:   jsr objfirst
.l:     lda CNT
        ora CNT+1
        beq .no
        jsr onmap
        bcc .n
        ldz #8
        lda [Q32],z
        cmp AONAME
        bne .n
        inz
        lda [Q32],z
        cmp AONAME+1
        bne .n
        ldz #0
        lda [Q32],z
        cmp AOX
        bne .n
        inz
        lda [Q32],z
        cmp AOX+1
        bne .n
        inz
        lda [Q32],z
        cmp AOY
        bne .n
        inz
        lda [Q32],z
        cmp AOY+1
        bne .n
        sec
        rts
.n:     jsr objnext
        bra .l
.no:    clc
        rts
; carry set: Q32's object is on this map (not gone, carried or inside)
onmap:  ldz #6
        lda [Q32],z
        and #32+64
        bne .no
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .no
        sec
        rts
.no:    clc
        rts
; the thing at Q32 gone; the view again
xtgone: ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
        jmp drawview

CONAME: .word 0                 ; (in this order: name, sprite, icon, flags, other, x, y)
COSPR:  .word 0
COICON: .word 0
COFLAGS: .word 0
COOTHER: .word 0
COX:    .word 0
COY:    .word 0
CON:    .byte 0
AOX:    .word 0
AOY:    .word 0
AONAME: .word 0
LKOWN:  .byte 0
LKSPR:  .word 0
LKCODE: .word 0
