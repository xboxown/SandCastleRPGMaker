; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 4 - texts (the IIgs's texts.s): a value of kind 1 is a text, its slot
; in TEXTS (bank 5: 96 slots of 48 letters - slot 0 always "", 1-16 for the moment, 17-95 kept: a variable's own). As Windows:
; + adds two numbers (a text that reads as one too), else joins; comparisons are numbers', else texts' without case; a text is
; true if not empty. b925. Called through ovcall (m65ov.s) - from the formulas (the core) and from other overlays.
        .include "txeq.s"
        jmp tagbin              ; +0  EXA (ATAG) op EXB (BTAG), op in A (3-16): the result pushed
        jmp tagun               ; +3  the top (QTAG) by op A (8 17 22 19): the result pushed
        jmp extext              ; +6  op 29: a text in the formula - pushed
        jmp storevar            ; +9  variable T3, T4 = EXA of kind PTAG (a text: into its own slot)
        jmp truthp              ; +12 EXA (kind PTAG): A not 0 if true
        jmp valtextp            ; +15 EXA (kind PTAG) as a text: A = its slot
        jmp slotptr             ; +18 TA32 = slot A's letters
        jmp exlist              ; +21 op 30: an array (u8) pushed
        jmp exgrid              ; +24 op 31: a grid (u8) pushed
        jmp exindex1            ; +27 op 32: array[i]
        jmp exindex2            ; +30 op 33: grid[x, y]
        jmp exfn                ; +33 op 34: a function (u8 which, u8 how many values)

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



TOP:    .byte 0

; ---- arrays and grids (texts.s) ----
exlist: jsr exbyte
        sta EXA
        lda #0
        sta EXA+1
        lda #2
        sta PTAG
        jmp push
exgrid: jsr exbyte
        sta EXA
        lda #0
        sta EXA+1
        lda #3
        sta PTAG
        jmp push
; array[i]: the element (its kind), else 0
exindex1:
        jsr pop
        ldx QTAG
        jsr valnum
        lda EXA
        sta IXI
        lda EXA+1
        sta IXI+1
        jsr pop
        lda EXA
        sta IXL
        jsr listcell
        lbcc pushzero
; grid[x, y]
exindex2:
        jsr pop
        ldx QTAG
        jsr valnum
        lda EXA
        sta IXY
        jsr pop
        ldx QTAG
        jsr valnum
        lda EXA
        sta IXX
        jsr pop
        lda EXA
        sta IXL
        jsr gridcell
        lbcc pushzero
        lbra pushcell

; ---- functions: op 34 which, how many (texts.s ExFn) ----
exfn:   jsr exbyte
        sta FNNO
        jsr exbyte
        cmp #9                  ; (at most 8 values: ARGV's room)
        bcc .nok
        lda #8
.nok:   sta FNN
        asl a                   ; the values, last first
        tax
.a:     cpx #0
        beq .go
        dex
        dex
        phx
        jsr pop
        plx
        lda EXA
        sta ARGV,x
        lda EXA+1
        sta ARGV+1,x
        lda QTAG
        sta ARGT,x
        bra .a
.go:    ldx DBGN                ; (test: a log of the functions run and how they ended)
        cpx #30
        bcs .nl
        lda FNNO
        sta DBGL,x
        inc DBGN
.nl:
        lda #0
        sta PTAG
        lda FNNO
        cmp #22
        bcs .z
        asl a
        tax
        lda FNJUMP,x
        sta .j+1
        lda FNJUMP+1,x
        sta .j+2
.j:     jsr $ffff
        ldx DBGN
        cpx #30
        bcs .nl2
        lda #$ee                ; (ended)
        sta DBGL,x
        inc DBGN
.nl2:   jmp push                ; (EXA, PTAG: the function's)
.z:     lda #0
        sta EXA
        sta EXA+1
        jmp push
FNJUMP: .word fnzero, fnlength, fnrows, fncols, fncontains, fnindexof, fnupper, fnlower, fntrim, fnpart, fnleft, fnright
        .word fnreplace, fnjoin, fntext, fnnumber, fnsum, fnaverage, fnsqrt, fnpow, fnminl, fnmaxl
fnzero: lda #0
        sta EXA
        sta EXA+1
        rts
; EXA, PTAG = argument X (0, 2, 4)
arg:    lda ARGV,x
        sta EXA
        lda ARGV+1,x
        sta EXA+1
        lda ARGT,x
        sta PTAG
        rts
argnum: jsr arg
        ldx PTAG
        jsr valnum
        lda #0
        sta PTAG
        rts
argtext:
        jsr arg
        ldx PTAG
        jmp valtext

fnlength:
        ldx #0
        jsr arg
        ldx PTAG
        cpx #2
        bne .g
        ldx EXA
        lda LISTN,x
        jmp setnum
.g:     cpx #3
        bne .t
        ldx EXA                 ; cols x rows
        lda #0
        sta EXA
        sta EXA+1
        ldy GROWS,x
.m:     cpy #0
        beq .md
        clc
        lda EXA
        adc GCOLS,x
        sta EXA
        bcc .mn
        inc EXA+1
.mn:    dey
        bra .m
.md:    lda #0
        sta PTAG
        rts
.t:     ldx #0
        jsr argtext
        jsr txtlen
        jmp setnum
fnrows: ldy #GROWS-GCOLS
        bra fngr
fncols: ldy #0
fngr:   sty T5
        ldx #0
        jsr arg
        lda PTAG
        cmp #3
        bne .z
        lda EXA
        clc
        adc T5
        tax
        lda GCOLS,x
        jmp setnum
.z:     lda #0
        jmp setnum
fncontains:
        jsr findarg
        lda EXA+1
        bmi .n
        lda #1
        jmp setnum
.n:     lda #0
        jmp setnum
fnindexof:
        jsr findarg
        lda #0
        sta PTAG
        rts
; EXA = where argument 1 is in argument 0 (an array: its index; a text: the letter's place; -1 none)
findarg:
        ldx #0
        jsr arg
        lda PTAG
        cmp #2
        bne .t
        lda EXA                 ; an array: the first element equal
        sta IXL
        ldx #2
        jsr arg
        lda EXA
        sta FV
        lda EXA+1
        sta FV+1
        lda PTAG
        sta FT
        jmp listfind
.t:     ldx #0                  ; a text: where the other starts (without case)
        jsr argtext
        sta FA
        ldx #2
        jsr argtext
        sta FB
        lda #0
        sta FFROM
; EXA = the place of slot FB in slot FA from letter FFROM (-1: not there; without case)
txtfindfrom:
        lda FB
        jsr txtlen
        sta FBL
        lda FA
        jsr txtlen
        sta FAL
        lda FFROM
        sta FI
.l:     lda FI
        clc
        adc FBL
        cmp FAL
        beq .try
        bcs .none
.try:   lda FB
        jsr slotptrb
        lda FA
        jsr slotptr
        clc                     ; TA32 + FI
        lda TA32
        adc FI
        sta TA32
        bcc .c0
        inc TA32+1
.c0:    ldz #0
.c:     cpz FBL
        bcs .yes
        lda [TA32],z
        jsr upper
        sta CMX
        lda [TB32],z
        jsr upper
        cmp CMX
        bne .n
        inz
        bra .c
.n:     inc FI
        bra .l
.yes:   lda FI
        jmp setnum
.none:  lda #$ff
        sta EXA
        sta EXA+1
        lda #0
        sta PTAG
        rts


; upper / lower: a copy, changed
fnupper:
        jsr copyarg0
        ldz #0
.l:     lda [TA32],z
        beq fntextout
        jsr upper
        sta [TA32],z
        inz
        bra .l
fnlower:
        jsr copyarg0
        ldz #0
.l:     lda [TA32],z
        beq fntextout
        cmp #'A'
        bcc .n
        cmp #'Z'+1
        bcs .n
        ora #$20
        sta [TA32],z
.n:     inz
        bra .l
fntextout:
        lda CDST
settext:
        sta EXA
        lda #0
        sta EXA+1
        lda #1
        sta PTAG
        rts
; CDST = a slot for the moment holding argument 0 as a text; TA32 its letters
copyarg0:
        ldx #0
        jsr argtext
        sta CSRC
        jsr newtemp
        sta CDST
        jsr copytxt
        lda CDST
        jmp slotptr
fntrim: ldx #0                  ; the spaces off both ends
        jsr argtext
        sta FA
        jsr txtlen
        sta FAL
        lda FA
        jsr slotptr
        ldz #0                  ; first not a space
.f:     cpz FAL
        bcs .sub
        lda [TA32],z
        cmp #' '
        bne .e
        inz
        bra .f
.e:     stz FI
        ldz FAL                 ; last not a space
.b:     cpz FI
        beq .end
        dez
        lda [TA32],z
        cmp #' '
        bne .end1
        dec FAL
        bra .b
.end1:
.end:   lda FI
        sta FFROM
        lda FAL
        sec
        sbc FI
        bcs .k
        lda #0
.k:     sta FN2
        jmp subtext
.sub:   lda FAL
        sta FFROM
        lda #0
        sta FN2
; A = a slot for the moment: FN2 letters of slot FA from letter FFROM
subtext:
        jsr newtemp
        sta CDST
        jsr slotptrb
        lda FA
        jsr slotptr
        clc
        lda TA32
        adc FFROM
        sta TA32
        bcc .c
        inc TA32+1
.c:     ldz #0
.l:     lda FN2
        beq .d
        lda [TA32],z
        beq .d
        sta [TB32],z
        inz
        dec FN2
        bra .l
.d:     lda #0
        sta [TB32],z
        jmp fntextout
; part(s, start, count)
fnpart: jsr textandlen
        ldx #2
        jsr argnum
        jsr clamplen
        sta FFROM
        lda FAL
        sec
        sbc FFROM
        sta FN2
        lda FNN
        cmp #3
        bcc .all
        ldx #4
        jsr argnum
        lda EXA+1
        bpl .c
        lda #0
        sta EXA
.c:     lda EXA+1
        bne .all
        lda EXA
        cmp FN2
        bcs .all
        sta FN2
.all:   jmp subtext
; left(s, n)
fnleft: jsr textandlen
        ldx #2
        jsr argnum
        jsr clamplen
        sta FN2
        lda #0
        sta FFROM
        jmp subtext
; right(s, n)
fnright:
        jsr textandlen
        ldx #2
        jsr argnum
        jsr clamplen
        sta FN2
        lda FAL
        sec
        sbc FN2
        sta FFROM
        jmp subtext
textandlen:
        ldx #0
        jsr argtext
        sta FA
        jsr txtlen
        sta FAL
        rts
; A = EXA between 0 and FAL
clamplen:
        lda EXA+1
        bmi .z
        bne .f
        lda EXA
        cmp FAL
        bcc .o
.f:     lda FAL
.o:     rts
.z:     lda #0
        rts
; replace(s, a, b): every a (without case) made b
fnreplace:
        ldx #0
        jsr argtext
        sta FA
        ldx #2
        jsr argtext
        sta FB
        ldx #4
        jsr argtext
        sta TXFR
        lda FB
        jsr txtlen
        bne .go
        lda FA                  ; nothing to look for: as it is
        jmp settext
.go:    jsr newtemp
        sta RDST
        lda #0
        sta FFROM
.l:     jsr txtfindfrom         ; the next one
        lda EXA+1
        bmi .rest
        lda EXA
        sta RHIT
        sec                     ; the part before it, then b
        sbc FFROM
        sta FN2
        jsr appendpart
        lda TXFR
        sta CSRC
        lda RDST
        sta CDST
        jsr appendtxt
        lda RHIT
        clc
        adc FBL
        sta FFROM
        bra .l
.rest:  lda #SLOT
        sta FN2
        jsr appendpart
        lda RDST
        jmp settext
; RDST += FN2 letters of FA from FFROM
appendpart:
        lda FFROM
        pha
        lda FB
        pha
        lda FBL
        pha
        jsr subtext
        lda CDST
        sta CSRC
        lda RDST
        sta CDST
        jsr appendtxt
        pla
        sta FBL
        pla
        sta FB
        pla
        sta FFROM
        rts
; join(array, between): the elements as texts, ", " between (or the second value)
fnjoin: ldx #0
        jsr arg
        lda PTAG
        cmp #2
        beq .l
        ldx #0
        jsr argtext
        jmp settext
.l:     lda EXA
        sta IXL
        lda FNN
        cmp #2
        bcc .def
        ldx #2
        jsr argtext
        bra .sep
.def:   jsr newtemp             ; ", "
        sta NTID
        jsr slotptr
        ldz #0
        lda #','
        sta [TA32],z
        inz
        lda #' '
        sta [TA32],z
        inz
        lda #0
        sta [TA32],z
        lda NTID
.sep:   sta JSEP
        lda #1
        sta DBGB
        jsr newtemp
        sta JDST
        lda #0
        sta IXI
        sta IXI+1
.e:     jsr listcell
        bcc .d
        lda IXI
        beq .first
        lda JSEP
        sta CSRC
        lda JDST
        sta CDST
        jsr appendtxt
        jsr listcell
.first: ldz #0
        lda [CV32],z
        sta EXA
        inz
        lda [CV32],z
        sta EXA+1
        ldz #0
        lda [CT32],z
        tax
        jsr valtext
        sta CSRC
        lda JDST
        sta CDST
        jsr appendtxt
        inc IXI
        bra .e
.d:     lda #9
        sta DBGB
        lda JDST
        jmp settext
fntext: ldx #0
        jsr argtext
        jmp settext
fnnumber:
        ldx #0
        jmp argnum
; sum / average: of an array, else of the values
fnsum:  jsr sumargs
        lda SUMV
        sta EXA
        lda SUMV+1
        sta EXA+1
        lda #0
        sta PTAG
        rts
fnaverage:
        jsr sumargs
        lda SUMN
        bne .d
        jmp setnum
.d:     sta EXB
        lda #0
        sta EXB+1
        lda SUMV
        sta EXA
        lda SUMV+1
        sta EXA+1
        jsr sdiv
        lda EXQ
        sta EXA
        lda EXQ+1
        sta EXA+1
        lda #0
        sta PTAG
        rts
sumargs:
        lda #0
        sta SUMV
        sta SUMV+1
        sta SUMN
        ldx #0
        jsr arg
        lda PTAG
        cmp #2
        bne .vals
        lda EXA
        sta IXL
        lda #0
        sta IXI
        sta IXI+1
.e:     jsr listcell
        bcc .o
        ldz #0
        lda [CV32],z
        sta EXA
        inz
        lda [CV32],z
        sta EXA+1
        ldz #0
        lda [CT32],z
        tax
        jsr valnum
        jsr addsum
        inc IXI
        bra .e
.vals:  ldx #0
.v:     txa
        lsr a
        cmp FNN
        bcs .o
        phx
        jsr argnum
        jsr addsum
        plx
        inx
        inx
        bra .v
.o:     rts
addsum: clc
        lda SUMV
        adc EXA
        sta SUMV
        lda SUMV+1
        adc EXA+1
        sta SUMV+1
        inc SUMN
        rts
; min / max of an array
fnminl: lda #0
        bra minmax
fnmaxl: lda #1
minmax: sta MMX
        ldx #0
        jsr arg
        lda EXA
        sta IXL
        lda #0
        sta IXI
        sta IXI+1
        sta MMV
        sta MMV+1
        sta MMANY
.e:     jsr listcell
        bcc .o
        ldz #0
        lda [CV32],z
        sta EXA
        inz
        lda [CV32],z
        sta EXA+1
        ldz #0
        lda [CT32],z
        tax
        jsr valnum
        lda MMANY
        beq .take
        sec                     ; EXA against MMV (signed)
        lda EXA
        sbc MMV
        lda EXA+1
        sbc MMV+1
        bvc .nv
        eor #$80
.nv:    ldx MMX
        bne .mx
        cmp #0                  ; min: take if less
        bmi .take
        bra .n
.mx:    cmp #0                  ; max: take if more (not less, not equal)
        bmi .n
        lda EXA
        cmp MMV
        bne .take
        lda EXA+1
        cmp MMV+1
        beq .n
.take:  lda EXA
        sta MMV
        lda EXA+1
        sta MMV+1
        lda #1
        sta MMANY
.n:     inc IXI
        bra .e
.o:     lda MMV
        sta EXA
        lda MMV+1
        sta EXA+1
        lda #0
        sta PTAG
        rts
; sqrt (whole), pow
fnsqrt: ldx #0
        jsr argnum
        lda EXA+1
        bpl .p
        lda #0
        sta EXA
        sta EXA+1
.p:     lda EXA
        sta FA2
        lda EXA+1
        sta FA2+1
        ldx #0
.l:     inx                     ; the largest x with x x x <= n
        cpx #182
        bcs .d
        stx EXA
        stx EXB
        lda #0
        sta EXA+1
        sta EXB+1
        phx
        jsr smul
        plx
        lda EXA+1               ; x x x <= n?
        cmp FA2+1
        bcc .l
        bne .d
        lda EXA
        cmp FA2
        bcc .l
        beq .l
.d:     dex
        txa
        jmp setnum
fnpow:  ldx #2
        jsr argnum
        lda EXA
        sta FN2
        lda EXA+1
        sta FN2H
        ldx #0
        jsr argnum
        lda EXA
        sta FA2
        lda EXA+1
        sta FA2+1
        lda #1
        sta PW
        lda #0
        sta PW+1
.l:     lda FN2H
        bmi .z
        ora FN2
        beq .d
        lda PW
        sta EXA
        lda PW+1
        sta EXA+1
        lda FA2
        sta EXB
        lda FA2+1
        sta EXB+1
        jsr smul
        lda EXA
        sta PW
        lda EXA+1
        sta PW+1
        lda FN2
        bne .dl
        dec FN2H
.dl:    dec FN2
        bra .l
.d:     lda PW
        sta EXA
        lda PW+1
        sta EXA+1
        lda #0
        sta PTAG
        rts
.z:     lda #0
        jmp setnum

FNNO:   .byte 0
FNN:    .byte 0
ARGV:   .fill 16
ARGT:   .fill 16
FA:     .byte 0
FB:     .byte 0
FAL:    .byte 0
FBL:    .byte 0
FI:     .byte 0
FFROM:  .byte 0
FN2:    .byte 0
FN2H:   .byte 0
TXFR:   .byte 0
RDST:   .byte 0
RHIT:   .byte 0
JSEP:   .byte 0
JDST:   .byte 0
SUMV:   .word 0
SUMN:   .byte 0
MMX:    .byte 0
MMV:    .word 0
MMANY:  .byte 0
FA2:    .word 0
PW:     .word 0
        .include "txhelp.s"
