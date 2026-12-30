; Sandcastle RPG Maker - MEGA65 Ultima 6 player: the texts' helpers (texts.s) - slots, cells, numbers <-> texts, comparing.
; Included by overlays 4 and 5 (each its own copy: the data they work on - slots, cells, FREEMAP, LISTN... - is shared).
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
.l:     cpx #88                 ; (88-95: Change Name's names - b1132, overlay 5 xtnamev)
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

pushcell:
        ldz #0
        lda [CV32],z
        sta EXA
        inz
        lda [CV32],z
        sta EXA+1
        ldz #0
        lda [CT32],z
        sta PTAG
        jmp push
pushzero:
        lda #0
        sta EXA
        sta EXA+1
        sta PTAG
        jmp push
; CV32 / CT32 = array IXL's element IXI; carry clear if outside it
listcell:
        lda IXI+1
        bne .no
        lda IXL
        cmp #16
        bcs .no
        tax
        lda IXI
        cmp LISTN,x
        bcs .no
        lda IXL                 ; the cell: IXL x 64 + IXI
        sta CI+1
        lda #0
        lsr CI+1
        ror a
        lsr CI+1
        ror a
        ora IXI
        sta CI
        jmp cellptr
.no:    clc
        rts
; CV32 / CT32 = grid IXL's cell IXX, IXY; carry clear if outside it
gridcell:
        lda IXL
        cmp #8
        bcs .no
        tax
        lda IXX
        cmp GCOLS,x
        bcs .no
        lda IXY
        cmp GROWS,x
        bcs .no
        lda #0                  ; GBASE + IXY x GCOLS + IXX
        sta CI
        sta CI+1
        ldy IXY
.m:     cpy #0
        beq .md
        clc
        lda CI
        adc GCOLS,x
        sta CI
        bcc .mn
        inc CI+1
.mn:    dey
        bra .m
.md:    clc
        lda CI
        adc IXX
        sta CI
        bcc .b
        inc CI+1
.b:     txa
        asl a
        tax
        clc
        lda CI
        adc GBASE,x
        sta CI
        lda CI+1
        adc GBASE+1,x
        sta CI+1
        jmp cellptr
.no:    clc
        rts
; CV32 = CELLV + CI x 2, CT32 = CELLT + CI; carry set
cellptr:
        lda CI
        asl a
        sta CV32
        lda CI+1
        rol a
        clc
        adc #>CELLV
        sta CV32+1
        lda #(CELLV >> 16)
        sta CV32+2
        lda #0
        sta CV32+3
        sta CT32+3
        lda CI
        sta CT32
        lda CI+1
        clc
        adc #>CELLT
        sta CT32+1
        lda #(CELLT >> 16)
        sta CT32+2
        sec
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
IXL:    .byte 0
IXI:    .word 0
IXX:    .byte 0
IXY:    .byte 0
CI:     .word 0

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
SVAL:   .byte 0
SVALH:  .byte 0
SVTAG:  .byte 0
SVX:    .word 0

; EXA = the index of the first element of array IXL equal to FV (FT) (-1 none)
listfind:
        lda #0
        sta IXI
        sta IXI+1
.l:     jsr listcell
        bcc .none
        ldz #0
        lda [CV32],z
        sta EXA
        inz
        lda [CV32],z
        sta EXA+1
        ldz #0
        lda [CT32],z
        sta ATAG
        lda FV
        sta EXB
        lda FV+1
        sta EXB+1
        lda FT
        sta BTAG
        jsr cmpab
        lda CMPR2
        beq .got
        inc IXI
        bra .l
.got:   lda IXI
        jmp setnum
.none:  lda #$ff
        sta EXA
        sta EXA+1
        lda #0
        sta PTAG
        rts
setnum: sta EXA                 ; EXA = A (a number)
        lda #0
        sta EXA+1
        sta PTAG
        rts
FV:     .word 0
FT:     .byte 0
