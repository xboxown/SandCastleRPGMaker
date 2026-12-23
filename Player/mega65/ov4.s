; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 4 - texts (the IIgs's texts.s): a value of kind 1 is a text, its slot
; in TEXTS (bank 5: 96 slots of 48 letters - slot 0 always "", 1-16 for the moment, 17-95 kept: a variable's own). As Windows:
; + adds two numbers (a text that reads as one too), else joins; comparisons are numbers', else texts' without case; a text is
; true if not empty. b925. Called through ovcall (m65ov.s) - from the formulas (the core) and from other overlays.
SLOT   = 48
TEMPS  = 16
FIRSTKEEP = 17
SLOTS  = 96
TA32   = $e4                    ; slot A's letters ([TA32],z - L32's place: no drawing here)
TB32   = $ec                    ; slot B's (S32's place)
        jmp tagbin              ; +0  EXA (ATAG) op EXB (BTAG), op in A (3-16): the result pushed
        jmp tagun               ; +3  the top (QTAG) by op A (8 17 22 19): the result pushed
        jmp extext              ; +6  op 29: a text in the formula - pushed
        jmp storevar            ; +9  variable T3, T4 = EXA of kind PTAG (a text: into its own slot)
        jmp truthp              ; +12 EXA (kind PTAG): A not 0 if true
        jmp valtextp            ; +15 EXA (kind PTAG) as a text: A = its slot
        jmp slotptr             ; +18 TA32 = slot A's letters

; ---- slots ----
; TA32 = slot A's letters (TEXTS + A x 48)
slotptr:
        sta T3
        lda #0
        sta T4
        asl T3                  ; x 16
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        lda T3                  ; + x 32
        sta T5
        lda T4
        sta T6
        asl T5
        rol T6
        clc
        lda T3
        adc T5
        sta TA32
        lda T4
        adc T6
        clc
        adc #>TEXTS
        sta TA32+1
        lda #(TEXTS >> 16)
        sta TA32+2
        lda #0
        sta TA32+3
        rts
; TB32 = slot A's letters
slotptrb:
        jsr slotptr
        ldx #3
.c:     lda TA32,x
        sta TB32,x
        dex
        bpl .c
        rts

; A = a new slot for the moment (emptied)
newtemp:
        lda TEMPNEXT
        inc TEMPNEXT
        and #TEMPS-1
        clc
        adc #1
        pha
        jsr slotptr
        ldz #0
        lda #0
        sta [TA32],z
        pla
        rts

; A = a slot kept (0: none left)
alloc:  ldx #FIRSTKEEP
.l:     cpx #SLOTS
        bcs .none
        lda FREEMAP,x
        beq .got
        inx
        bra .l
.got:   lda #1
        sta FREEMAP,x
        txa
        pha
        jsr slotptr
        ldz #0
        lda #0
        sta [TA32],z
        pla
        rts
.none:  lda #0
        rts
; slot A no longer kept
free:   cmp #FIRSTKEEP
        bcc .o
        cmp #SLOTS
        bcs .o
        tax
        lda #0
        sta FREEMAP,x
.o:     rts

; A = how many letters slot A has
txtlen: jsr slotptr
        ldz #0
.l:     lda [TA32],z
        beq .d
        inz
        bra .l
.d:     tza
        rts

; slot CSRC copied into slot CDST
copytxt:
        lda CSRC
        cmp CDST
        beq .o
        jsr slotptr
        lda CDST
        jsr slotptrb
        lda CSRC
        jsr slotptr
        ldz #0
.l:     lda [TA32],z
        sta [TB32],z
        beq .o
        inz
        cpz #SLOT-1
        bne .l
        lda #0
        sta [TB32],z
.o:     rts

; slot CDST += slot CSRC (at most 47 letters)
appendtxt:
        lda CDST
        jsr txtlen
        sta CN
        lda CDST
        jsr slotptrb
        lda CSRC
        jsr slotptr
        ldz #0
.l:     lda CN
        cmp #SLOT-1
        bcs .d
        lda [TA32],z
        beq .d
        phz
        ldz CN
        sta [TB32],z
        plz
        inz
        inc CN
        bra .l
.d:     ldz CN
        lda #0
        sta [TB32],z
        rts

; A = a slot for the moment with the number EXA written
numtotext:
        jsr decimals            ; NUMBUF (m65fmt.s)
        jsr newtemp
        sta NTID
        jsr slotptr
        ldx #0
        ldz #0
.c:     lda NUMBUF,x
        sta [TA32],z
        beq .d
        inx
        inz
        bra .c
.d:     lda NTID
        rts

; carry set if slot A reads as a whole number: EXA = it
parsetxt:
        jsr slotptr
        lda #0
        sta PNEG
        sta PDIG
        sta EXA
        sta EXA+1
        ldz #0
.sp:    lda [TA32],z            ; (spaces first)
        cmp #' '
        bne .s
        inz
        bra .sp
.s:     cmp #'-'
        bne .d
        inc PNEG
        inz
.d:     lda [TA32],z
        beq .end
        cmp #' '
        beq .trail
        sec
        sbc #'0'
        cmp #10
        bcs .no
        sta T5
        lda EXA                 ; x 10 + the figure
        asl a
        sta T3
        lda EXA+1
        rol a
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        clc
        lda EXA
        asl a
        adc T3
        sta T3
        lda EXA+1
        rol a
        adc T4
        sta T4
        clc
        lda T3
        adc T5
        sta EXA
        lda T4
        adc #0
        sta EXA+1
        inc PDIG
        inz
        bra .d
.trail: inz                     ; spaces after: fine
        lda [TA32],z
        beq .end
        cmp #' '
        beq .trail
        bra .no
.end:   lda PDIG
        beq .no
        lda PNEG
        beq .y
        sec
        lda #0
        sbc EXA
        sta EXA
        lda #0
        sbc EXA+1
        sta EXA+1
.y:     sec
        rts
.no:    lda #0
        sta EXA
        sta EXA+1
        clc
        rts

; carry set if EXA (kind X) is a number (a text that reads as one too) - EXA then the number
isnum:  cpx #0
        beq .y
        cpx #1
        bne .n
        lda EXA
        jmp parsetxt
.y:     sec
        rts
.n:     clc
        rts
; EXA = EXA (kind X) as a number (a text that isn't one: 0; an array: its length - with the arrays' port: 0)
valnum: cpx #0
        beq .o
        cpx #1
        bne .z
        lda EXA
        jsr parsetxt
.o:     rts
.z:     lda #0
        sta EXA
        sta EXA+1
        rts
; A = EXA (kind X) as a text (its slot)
valtextp:
        ldx PTAG
valtext:
        cpx #1
        beq .t
        cpx #0
        bne .z
        jmp numtotext
.t:     lda EXA
        rts
.z:     lda #0
        rts

; A = a slot for the moment: EXA (ATAG) and EXB (BTAG) joined
joinab: lda EXB                 ; (B's text first: numtotext uses EXA)
        sta SVA
        lda EXB+1
        sta SVA+1
        lda EXA
        pha
        lda EXA+1
        pha
        lda SVA
        sta EXA
        lda SVA+1
        sta EXA+1
        ldx BTAG
        jsr valtext
        sta JB
        pla
        sta EXA+1
        pla
        sta EXA
        ldx ATAG
        jsr valtext
        sta CSRC
        jsr newtemp
        sta CDST
        jsr copytxt
        lda JB
        sta CSRC
        jsr appendtxt
        lda CDST
        rts

; EXA (ATAG) against EXB (BTAG): numbers as numbers, else texts without case. CMPR: $ff less, 0 equal, 1 more
cmpab:  lda EXA
        sta SVA
        lda EXA+1
        sta SVA+1
        lda EXB
        sta SVB
        lda EXB+1
        sta SVB+1
        ldx ATAG                ; both numbers?
        jsr isnum
        bcc .txt
        lda EXA
        sta CMX
        lda EXA+1
        sta CMX+1
        lda SVB
        sta EXA
        lda SVB+1
        sta EXA+1
        ldx BTAG
        jsr isnum
        bcc .txt
        sec                     ; CMX - EXA, signed
        lda CMX
        sbc EXA
        sta T3
        lda CMX+1
        sbc EXA+1
        bvc .nv
        eor #$80
.nv:    bmi .lt
        ora T3
        beq .eq
        bra .gt
.txt:   lda SVA
        sta EXA
        lda SVA+1
        sta EXA+1
        ldx ATAG
        jsr valtext
        sta CA
        lda SVB
        sta EXA
        lda SVB+1
        sta EXA+1
        ldx BTAG
        jsr valtext
        jsr slotptrb
        lda CA
        jsr slotptr
        ldz #0
.l:     lda [TA32],z
        jsr upper
        sta CMX
        lda [TB32],z
        jsr upper
        cmp CMX
        bne .ne
        cmp #0
        beq .eq
        inz
        bra .l
.ne:    bcc .gt                 ; (A's letter is the bigger)
.lt:    lda #$ff
        sta CMPR2
        rts
.eq:    lda #0
        sta CMPR2
        rts
.gt:    lda #1
        sta CMPR2
        rts
upper:  cmp #'a'
        bcc .o
        cmp #'z'+1
        bcs .o
        and #$df
.o:     rts

; A not 0 if EXA (kind X) is true (a text: not empty)
truthp: ldx PTAG
truth:  cpx #1
        bne .n
        lda EXA
        jmp txtlen
.n:     lda EXA
        ora EXA+1
        rts

; ---- the formulas' ops with texts (from the core: evalexpr) ----
; EXA (ATAG) op A EXB (BTAG) - at least one not a number: the result pushed
tagbin: sta TOP
        cmp #3
        bne .nadd
        lda EXA                 ; +: both numbers (texts that read as numbers): added; else joined
        sta SVA
        lda EXA+1
        sta SVA+1
        ldx ATAG
        jsr isnum
        bcc .join
        lda EXA
        sta CMX
        lda EXA+1
        sta CMX+1
        lda EXB
        sta EXA
        lda EXB+1
        sta EXA+1
        ldx BTAG
        jsr isnum
        bcc .join2
        clc
        lda CMX
        adc EXA
        sta EXA
        lda CMX+1
        adc EXA+1
        sta EXA+1
        lda #0
        sta PTAG
        jmp push
.join2:
.join:  lda SVA
        sta EXA
        lda SVA+1
        sta EXA+1
        jsr joinab
        sta EXA
        lda #0
        sta EXA+1
        lda #1
        sta PTAG
        jmp push
.nadd:  cmp #9                  ; comparisons
        lbcc .arith
        cmp #15
        bcc .cmp
        cmp #17
        bcc .logic
        jmp .arith              ; (random, min, max: numbers)
.cmp:
        jsr cmpab
        lda TOP
        ldx CMPR2
        cmp #9
        beq .eq
        cmp #10
        beq .ne
        cmp #11
        beq .lt
        cmp #12
        beq .gt
        cmp #13
        beq .le
        cpx #$ff                ; >=
        bne .t
        bra .f
.eq:    cpx #0
        beq .t
        bra .f
.ne:    cpx #0
        bne .t
        bra .f
.lt:    cpx #$ff
        beq .t
        bra .f
.gt:    cpx #1
        beq .t
        bra .f
.le:    cpx #1
        bne .t
.f:     lda #0
        bra .tf
.t:     lda #1
.tf:    sta EXA
        lda #0
        sta EXA+1
        sta PTAG
        jmp push
.logic: lda EXB                 ; and / or: each's truth
        sta SVB
        lda EXB+1
        sta SVB+1
        ldx ATAG
        jsr truth
        sta T7
        lda SVB
        sta EXA
        lda SVB+1
        sta EXA+1
        ldx BTAG
        jsr truth
        ldx TOP
        cpx #15
        bne .or
        cmp #0                  ; and
        beq .f
        lda T7
        beq .f
        bra .t
.or:    ora T7
        bne .t
        bra .f
.arith: lda EXB                 ; - * / % min max random...: numbers (texts read as numbers)
        sta SVB
        lda EXB+1
        sta SVB+1
        ldx ATAG
        jsr valnum
        lda EXA
        sta SVA
        lda EXA+1
        sta SVA+1
        lda SVB
        sta EXA
        lda SVB+1
        sta EXA+1
        ldx BTAG
        jsr valnum
        lda EXA
        sta EXB
        lda EXA+1
        sta EXB+1
        lda SVA
        sta EXA
        lda SVA+1
        sta EXA+1
        lda #0
        sta ATAG
        sta BTAG
        lda TOP
        jmp binop               ; (the core's, now with numbers)

; the top (QTAG) by op A: 17 not - its truth; else as a number
tagun:  sta TOP
        cmp #17
        bne .num
        ldx QTAG
        jsr truth
        cmp #0
        beq .t
        lda #0
        bra .s
.t:     lda #1
.s:     sta EXA
        lda #0
        sta EXA+1
        sta PTAG
        jmp push
.num:   ldx QTAG
        jsr valnum
        lda #0
        sta QTAG
        lda TOP
        jmp unop

; op 29: u8 length, the letters - a text for the moment, pushed
extext: jsr exbyte
        sta CN
        jsr newtemp
        sta NTID
        jsr slotptr
        ldz #0
.l:     lda CN
        beq .d
        phz
        jsr exbyte
        plz
        cpz #SLOT-1
        bcs .sk
        sta [TA32],z
.sk:    inz
        dec CN
        bra .l
.d:     cpz #SLOT-1
        bcc .e
        ldz #SLOT-1
.e:     lda #0
        sta [TA32],z
        lda NTID
        sta EXA
        lda #0
        sta EXA+1
        lda #1
        sta PTAG
        jmp push

; variable T3, T4 = EXA, its kind PTAG: a text is copied into the variable's own slot (a slot it had is freed if not a text now)
storevar:
        lda EXA
        sta SVAL
        lda EXA+1
        sta SVALH
        lda PTAG
        sta SVTAG
        lda T3
        sta SVX
        lda T4
        sta SVX+1
        jsr getvar              ; its kind now (PTAG), its value (EXA)
        lda SVTAG
        cmp #1
        beq .text
        lda PTAG                ; a number now: its old text slot freed
        cmp #1
        bne .num
        lda EXA
        jsr free
.num:   jsr .back
        lda SVAL
        sta EXA                 ; (EXA's high byte: the caller's - restored)
        lda SVALH
        sta EXA+1
        lda SVTAG
        sta PTAG
        jmp setvar
.text:  lda PTAG                ; its own slot (kept), or a new one
        cmp #1
        bne .new
        lda EXA
        cmp #FIRSTKEEP
        bcs .have
.new:   lda SVAL
        beq .empty
        jsr alloc
.have:  sta CDST
        lda SVAL
        sta CSRC
        jsr copytxt
        lda CDST
        bra .set
.empty: lda #0
.set:   sta EXA
        lda #0
        sta EXA+1
        jsr .back
        lda #1
        sta PTAG
        jmp setvar
.back:  lda SVX
        sta T3
        lda SVX+1
        sta T4
        rts

NTID:   .byte 0
CN:     .byte 0
CA:     .byte 0
CSRC:   .byte 0
CDST:   .byte 0
JB:     .byte 0
PNEG:   .byte 0
PDIG:   .byte 0
SVA:    .word 0
SVB:    .word 0
CMX:    .word 0
CMPR2:  .byte 0
TOP:    .byte 0
SVAL:   .byte 0
SVALH:  .byte 0
SVTAG:  .byte 0
SVX:    .word 0
