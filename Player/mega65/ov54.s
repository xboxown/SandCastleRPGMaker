; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 54: stacks, the rest (the IIgs's qty.s QtyCanJoin / QtyJoinApply, inventory.s
; DropSplit and the count asked): Get - a stack of the same thing the Avatar carries with room for this one (GAME.DAT's things that
; stack and the most in one: Object Editor > Bundle) takes its count, this one gone (a spare again); Drop of a stack asks "How many?"
; (digits, Delete; Return alone: all, 0: none) - then "Where?"; put down, a spare takes that many and the rest stays carried. b1036.
        jmp getjoin             ; +0 Get: FP32 just carried - joins a carried stack?
        jmp dropsplit           ; +3 Drop's place picked: DROPREC a part of a stack -> a spare takes it
        jmp countkey            ; +6 MODE 23: a key of "How many?"
        jmp dropask             ; +9 Drop: DROPREC picked - its name, "How many?" or "Where?"
        jmp moveask             ; +12 Move: DROPREC its thing - a stack: "How many?" (carry set), else carry clear
        jmp qtyinit             ; +15 the game starts: the stacks' counts (moved from the core - b1041)
VERB_DROP = 5
SQ32 = $b0                      ; (another object)
MS32 = $b4                      ; (the stacking table)

; A / X = the most in one stack of the name A / X (0: it doesn't stack)
stkmost:
        sta SN
        stx SN+1
        lda #M_QTY
        jsr part
        ldz #2                  ; past the digits' sprite, the counts (4 each), the sitter, the chairs (4 each)
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        jsr skip4
        lda #4
        jsr padd
        ldz #2
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        jsr skip4
        lda #4
        jsr padd
        ldz #0                  ; the things that stack
        lda [P32],z
        sta T3
        lda #2
        jsr padd
.l:     lda T3
        beq .no
        ldz #0
        lda [P32],z
        cmp SN
        bne .n
        inz
        lda [P32],z
        cmp SN+1
        bne .n
        inz
        lda [P32],z
        tay
        inz
        lda [P32],z
        tax
        tya
        rts
.n:     lda #4
        jsr padd
        dec T3
        bra .l
.no:    lda #0
        tax
        rts
; P32 += T3/T4 x 4
skip4:  asl T3
        rol T4
        asl T3
        rol T4
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .o
        inc P32+2
.o:     rts
padd:   clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts

; Q32's count into CNT (16-bit)
cntof:  jsr qtyof
        sta CNT
        stx CNT+1
        rts
; Q32's count = CNT
setcnt: jsr qtyidx
        jsr qtyptr
        bcs .o
        ldz #0
        lda CNT
        sta [QP],z
        inz
        lda CNT+1
        sta [QP],z
.o:     rts

; ---- Get: FP32 (now the Avatar's) joins another stack of it he carries, if the two fit in one ----
getjoin:
        ldz #8
        lda [FP32],z
        sta NM
        inz
        lda [FP32],z
        sta NM+1
        tax
        lda NM
        jsr stkmost
        sta MOST
        stx MOST+1
        ora MOST+1
        bne .s
        rts
.s:     ldx #3
.p:     lda FP32,x
        sta Q32,x
        dex
        bpl .p
        jsr cntof
        lda CNT
        sta MINE
        lda CNT+1
        sta MINE+1
        ldx #3
.p2:    lda OBJS,x
        sta SQ32,x
        dex
        bpl .p2
        lda OBJN
        sta LEFT
        lda OBJN+1
        sta LEFT+1
.l:     lda LEFT
        ora LEFT+1
        bne .t
        rts
.t:     lda SQ32                ; not itself
        cmp FP32
        bne .t1
        lda SQ32+1
        cmp FP32+1
        bne .t1
        lda SQ32+2
        cmp FP32+2
        lbeq .n
.t1:    ldz #8
        lda [SQ32],z
        cmp NM
        bne .n
        inz
        lda [SQ32],z
        cmp NM+1
        bne .n
        ldz #6                  ; carried, not gone, not in a bag, the Avatar's
        lda [SQ32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [SQ32],z
        and #$f1
        bne .n
        ldz #14
        lda [SQ32],z
        cmp #$ff
        bne .n
        inz
        lda [SQ32],z
        cmp #$ff
        bne .n
        ldx #3
.q:     lda SQ32,x
        sta Q32,x
        dex
        bpl .q
        jsr cntof               ; room: its count + mine within the most
        clc
        lda CNT
        adc MINE
        sta CNT
        lda CNT+1
        adc MINE+1
        sta CNT+1
        lda MOST+1
        cmp CNT+1
        bcc .n
        bne .fit
        lda MOST
        cmp CNT
        bcc .n
.fit:   jsr setcnt              ; joined: the count there, this one a spare (gone, no name)
        ldz #6
        lda [FP32],z
        ora #32
        sta [FP32],z
        ldz #8
        lda #$ff
        sta [FP32],z
        inz
        sta [FP32],z
        rts
.n:     clc
        lda SQ32
        adc #16
        sta SQ32
        bcc .c
        inc SQ32+1
        bne .c
        inc SQ32+2
.c:     lda LEFT
        bne .c2
        dec LEFT+1
.c2:    dec LEFT
        jmp .l

; ---- Drop: DROPREC picked from the grid - its name; a stack: "How many?" (MODE 23), else "Where?" ----
dropask:
        ldx #3
.c:     lda DROPREC,x
        sta FP32,x
        sta Q32,x
        dex
        bpl .c
        lda #$ff
        sta DROPCNT
        sta DROPCNT+1
        jsr cntof               ; (before the printing changes Q32)
        lda CNT
        sta MINE
        lda CNT+1
        sta MINE+1
        ldz #8                  ; its name
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        ldy #1
        jsr strof
        lda TXTCOL
        jsr setcolor
        jsr printword
        lda #' '
        jsr drawch
        lda MINE+1              ; a stack: how many first
        bne .ask
        lda MINE
        cmp #2
        bcs .ask
        jmp where
.ask:
askcount:
        jsr newline
        ldx #0
.w:     lda HOWMANY,x
        beq .w2
        phx
        jsr drawch
        plx
        inx
        bra .w
.w2:    lda #0
        sta DIGN
        sta TYPED
        sta TYPED+1
        lda #23
        sta MODE
        rts
; Move's thing DROPREC: a stack - "How many?" on a new line (MODE 23, MVASK), carry set; else carry clear
moveask:
        ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        jsr cntof
        lda CNT+1
        bne .ask
        lda CNT
        cmp #2
        bcs .ask
        clc
        rts
.ask:   lda #1
        sta MVASK
        lda #$ff
        sta DROPCNT
        sta DROPCNT+1
        jsr askcount
        sec
        rts
; "Where?" and the map's cursor (overlay 6: Drop's pick)
where:  lda #16
        ldx #0
        jsr printsaid
        lda #VERB_DROP
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #6
        jmp ovcall
; a key of "How many?": digits (3 at most), Delete; Return - the count (none typed: all; 0: nothing); Escape: nothing
countkey:
        cmp #13
        lbeq .ret
        cmp #27
        beq .none
        cmp #3
        beq .none
        cmp #20                 ; Delete
        beq .del
        cmp #'0'
        bcc .o
        cmp #'9'+1
        bcs .o
        ldx DIGN
        cpx #3
        bcs .o
        pha
        jsr drawch
        pla
        sec
        sbc #'0'
        sta T5
        lda TYPED               ; x 10 + it
        sta T6
        lda TYPED+1
        sta T7
        asl TYPED
        rol TYPED+1
        asl TYPED
        rol TYPED+1
        clc
        lda TYPED
        adc T6
        sta TYPED
        lda TYPED+1
        adc T7
        sta TYPED+1
        asl TYPED
        rol TYPED+1
        clc
        lda TYPED
        adc T5
        sta TYPED
        bcc .d
        inc TYPED+1
.d:     inc DIGN
.o:     rts
.del:   lda DIGN
        beq .o
        dec DIGN
        lda #0                  ; (typed again from nothing: simpler than dividing)
        sta TYPED
        sta TYPED+1
        sta DIGN
        lda #8
        jmp drawch
.none:  lda #0
        sta MODE
        sta MVASK
        jsr newline
        jmp promptline
.ret:   lda #0
        sta MODE
        lda DIGN
        beq .all
        lda TYPED
        ora TYPED+1
        beq .none
        ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        jsr cntof               ; as many as it has, or more: all
        lda TYPED+1
        cmp CNT+1
        bcc .part
        bne .all
        lda TYPED
        cmp CNT
        bcs .all
.part:  lda TYPED
        sta DROPCNT
        lda TYPED+1
        sta DROPCNT+1
.all:   jsr newline
        lda MVASK
        bne .mv
        jmp where
.mv:    lda #0                  ; Move: the part on its own (a spare, where the stack is), then "Where?" (overlay 6)
        sta MVASK
        jsr dropsplit
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #6
        jmp ovcall

; ---- Drop's place picked: a part of a stack (DROPCNT) - a spare object (gone, no name) takes that many, the rest stays ----
dropsplit:
        lda DROPCNT
        and DROPCNT+1
        cmp #$ff
        bne .s
        rts
.s:     ldx #3
.p:     lda OBJS,x
        sta SQ32,x
        dex
        bpl .p
        lda OBJN
        sta LEFT
        lda OBJN+1
        sta LEFT+1
.l:     lda LEFT
        ora LEFT+1
        beq .x
        ldz #6
        lda [SQ32],z
        and #32
        beq .n
        ldz #8
        lda [SQ32],z
        and #$ff
        cmp #$ff
        bne .n
        inz
        lda [SQ32],z
        cmp #$ff
        beq .got
.n:     clc
        lda SQ32
        adc #16
        sta SQ32
        bcc .c
        inc SQ32+1
        bne .c
        inc SQ32+2
.c:     lda LEFT
        bne .c2
        dec LEFT+1
.c2:    dec LEFT
        bra .l
.x:     lda #$ff                ; no spare: all of it goes
        sta DROPCNT
        sta DROPCNT+1
        rts
.got:   ldx #3                  ; the stack's count, less that many
.q:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .q
        jsr cntof
        sec
        lda CNT
        sbc DROPCNT
        sta CNT
        lda CNT+1
        sbc DROPCNT+1
        sta CNT+1
        jsr setcnt
        ldz #15                 ; the stack's record onto the spare
.cp:    lda [Q32],z
        sta [SQ32],z
        dez
        bpl .cp
        ldx #3
.r:     lda SQ32,x
        sta Q32,x
        sta DROPREC,x
        dex
        bpl .r
        lda DROPCNT             ; that many on it
        sta CNT
        lda DROPCNT+1
        sta CNT+1
        jsr setcnt
        lda #$ff
        sta DROPCNT
        sta DROPCNT+1
        rts

; ---- the stacks' counts (qty.s): one count an object (0: 1) in bank 5 - QTY32; GAME.DAT's (M_QTY): the digits' first
; sprite, then u16 count, each (object, how many) ----
qtyinit:
        lda #0                  ; all 1
        sta QP
        lda #>QTY32
        sta QP+1
        lda #(QTY32 >> 16)
        sta QP+2
        lda #0
        sta QP+3
.z:     ldz #0
        lda #0
.zz:    sta [QP],z
        inz
        bne .zz
        inc QP+1
        lda QP+1
        cmp #(>QTY32)+16
        bne .z
        lda #M_QTY
        jsr part
        sec                     ; the crosshairs: 30 bytes before (verbs.s DrawCursor - b1049)
        lda P32
        sbc #30
        sta FP32
        lda P32+1
        sbc #0
        sta FP32+1
        lda P32+2
        sbc #0
        sta FP32+2
        lda P32+3
        sta FP32+3
        ldz #0
        lda [FP32],z
        sta CROSSSPR
        inz
        lda [FP32],z
        sta CROSSSPR+1
        ldz #0
        lda [P32],z
        sta QTYDIGIT
        inz
        lda [P32],z
        sta QTYDIGIT+1
        inz
        lda [P32],z
        sta QN2
        inz
        lda [P32],z
        sta QN2+1
        clc
        lda P32
        adc #4
        sta P32
        bcc .l
        inc P32+1
        bne .l
        inc P32+2
.l:     lda QN2
        ora QN2+1
        beq .o
        ldz #0
        lda [P32],z
        tax
        inz
        lda [P32],z
        jsr qtyptr
        bcs .nx
        ldz #2
        lda [P32],z
        ldz #0
        sta [QP],z
        ldz #3
        lda [P32],z
        ldz #1
        sta [QP],z
.nx:    clc
        lda P32
        adc #4
        sta P32
        bcc .d
        inc P32+1
        bne .d
        inc P32+2
.d:     lda QN2
        bne .d2
        dec QN2+1
.d2:    dec QN2
        bra .l
.o:     rts
HOWMANY: .text "How many? "
        .byte 0
NM:     .word 0
SN:     .word 0
MOST:   .word 0
MINE:   .word 0
LEFT:   .word 0
DIGN:   .byte 0
TYPED:  .word 0
MVASK:  .byte 0
