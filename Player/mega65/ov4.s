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
        jmp exgame              ; +36 op 35: the game's (u8 which, u16 map, u16 place; 15: u8 a stat, 16: u16 a name)
        jmp exgamecond          ; +39 op 36: a game condition (hist.s)
        jmp exvbusy             ; +42 op 28: a vehicle travelling by itself (u16)
        jmp fartotemp           ; +45 the C string at FP32 as a text for the moment: EXA (PTAG 1)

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

; ---- op 35: the game's, of whom (texts.s ExGame) ----
FOOD   = 50                     ; a record's food (ailments.s)
exgame: jsr exbyte
        sta FNNO
        jsr exbyte
        sta JMAP
        jsr exbyte
        sta JMAP+1
        jsr exbyte
        sta JIDX
        jsr exbyte
        sta JIDX+1
        lda #0
        sta GEXTRA
        sta GEXTRA+1
        lda FNNO
        cmp #15
        bne .n15
        jsr exbyte
        sta GEXTRA
.n15:   lda FNNO
        cmp #16
        bne .n16
        jsr exbyte
        sta GEXTRA
        jsr exbyte
        sta GEXTRA+1
.n16:   jsr whorec              ; WP = whom
        bcc .got
        lda #0
        jsr setnum
        jmp push
.got:   lda #0
        sta PTAG
        lda FNNO
        cmp #23                 ; (22: gwind - b1133)
        bcs .z
        asl a
        tax
        lda GAMEJUMP,x
        sta .j+1
        lda GAMEJUMP+1,x
        sta .j+2
.j:     jsr $ffff
        jmp push
.z:     lda #0
        jsr setnum
        jmp push
GAMEJUMP: .word fnzero, ghp, gmaxhp, ggx, ggy, ggold, gfood, ghour, gminute, gday, gparty, gdead, ginparty, ggname, gfacing
        .word gstat, gitems, gfloor, gcombat, gmapname, gselfx, gselfy, gwind
; EXA = WP's word at A (a record's)
wpword: taz
        lda [WP],z
        sta EXA
        inz
        lda [WP],z
        sta EXA+1
        lda #0
        sta PTAG
        rts
ghp:    lda #C_HP
        bra wpword
gmaxhp: lda #C_MAXHP
        bra wpword
ggx:    jsr wpisav
        bcc .c
        lda PX
        jmp setnum
.c:     lda #0
        bra wpword
ggy:    jsr wpisav
        bcc .c
        lda PY
        jmp setnum
.c:     lda #2
        bra wpword
ggold:  jsr wpisav              ; (every currency: the Avatar's gold - the purses with the shops)
        bcc .z
        lda AVREC+GOLD
        sta EXA
        lda AVREC+GOLD+1
        sta EXA+1
        lda #0
        sta PTAG
        rts
.z:     lda #0
        jmp setnum
gfood:  lda #FOOD
        jsr wpword
        lda EXA
        and EXA+1
        cmp #$ff
        bne .o
        lda #0
        jmp setnum
.o:     rts
ghour:  lda HOUR
        jmp setnum
gminute:
        lda MINUTE
        jmp setnum
gday:   lda DAY
        sta EXA
        lda DAY+1
        sta EXA+1
        lda #0
        sta PTAG
        rts
gparty: lda #1                  ; (the party: the Avatar alone till its port)
        jmp setnum
gdead:  jsr wpisav
        bcc .c
        lda AVDEAD
        bra .b
.c:     ldz #C_FLAGS
        lda [WP],z
        and #4
.b:     beq .o
        lda #1
.o:     jmp setnum
ginparty:
        jsr wpisav              ; (the Avatar: in it)
        lda #0
        rol a
        jmp setnum
ggname: jsr wpname              ; a text: their name
        ldx #3
.c:     lda WHONAME,x
        sta FP32,x
        dex
        bpl .c
; A = a slot for the moment holding the C string at FP32 (a text)
fartotemp:
        jsr newtemp
        sta NTID
        jsr slotptr
        ldz #0
.l:     lda [FP32],z
        sta [TA32],z
        beq .d
        inz
        cpz #SLOT-1
        bcc .l
        lda #0
        sta [TA32],z
.d:     lda NTID
        jmp settext
gfacing:
        jsr wpisav
        bcc .c
        lda FACING
        jmp setnum
.c:     lda #8
        jmp wpword
gstat:  lda GEXTRA
        asl a
        clc
        adc #16
        jmp wpword
gitems: lda GEXTRA              ; how many the Avatar carries
        sta EVNAME
        lda GEXTRA+1
        sta EVNAME+1
        jsr countitem
        jmp setnum
gfloor: lda #1
        jmp setnum
gcombat:
        lda COMBATON            ; combat mode on (b1046)
        jmp setnum
gmapname:                       ; this map's name (GAME.DAT: after the text variables, 16 at most - b1046)
        lda #M_TEXTVARS
        jsr part
        ldz #0                  ; past the text variables (u16 count, a word each)
        lda [P32],z
        asl a
        clc
        adc #2
        sta T3
        lda #0
        rol a
        sta T4
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .a
        inc P32+2
.a:     ldz #0                  ; the names: count, then one each
        lda [P32],z
        beq .z
        cmp CURMAP
        beq .z
        bcc .z
        lda CURMAP
        asl a
        clc
        adc #2
        taz
        lda [P32],z
        pha
        inz
        lda [P32],z
        tax
        pla
        ldy #1
        jsr strof               ; its letters (TP32): a text for the moment
        ldx #3
.c:     lda TP32,x
        sta FP32,x
        dex
        bpl .c
        jmp fartotemp
.z:     lda #0                  ; none: ""
        jmp settext
gselfx: lda #0
        bra gself
gselfy: lda #2
gself:  sta T5
        lda SELFREC+2
        ora SELFREC+3
        bne .s
        lda #0
        jmp setnum
.s:     ldx #3
.c:     lda SELFREC,x
        sta FP32,x
        dex
        bpl .c
        ldz T5
        lda [FP32],z
        sta EXA
        inz
        lda [FP32],z
        sta EXA+1
        lda #0
        sta PTAG
        rts
; A = how many things named EVNAME the Avatar carries (carried, not gone, not inside)
countitem:
        lda #0
        sta GCNT
        ldx #3
.p:     lda OBJS,x
        sta FP32,x
        dex
        bpl .p
        lda OBJN
        sta GN
        lda OBJN+1
        sta GN+1
.l:     lda GN
        ora GN+1
        beq .d
        ldz #8
        lda [FP32],z
        cmp EVNAME
        bne .n
        inz
        lda [FP32],z
        cmp EVNAME+1
        bne .n
        ldz #6
        lda [FP32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [FP32],z
        and #1
        bne .n
        inc GCNT
.n:     clc
        lda FP32
        adc #16
        sta FP32
        bcc .c
        inc FP32+1
        bne .c
        inc FP32+2
.c:     lda GN
        bne .dd
        dec GN+1
.dd:    dec GN
        bra .l
.d:     lda GCNT
        rts

; ---- op 36: a game condition (hist.s ExGameCond) - the test's truth pushed ----
exgamecond:
        jsr exbyte
        sec
        sbc #1
        cmp #10
        bcc .k
        cmp #17                 ; 11-17: overlay 60 (the rest of the conditions - gcmore.s, b1115)
        bcs .f
        sec
        sbc #10
        sta OVA
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #60
        jmp ovcall
.f:     jmp gcfalse
.k:     asl a
        tax
        lda GCJUMP,x
        sta .j+1
        lda GCJUMP+1,x
        sta .j+2
.j:     jmp $ffff
GCJUMP: .word gchappened, gcworn, gcgender, gcsees, gckilled, gclever, gcopen, gclastok, gcusedcar, gcusedmap
; 9 / 10: the item used on it (USEREC) is carried / lies on the map (hist.s GcUsedCarried / GcUsedOnMap - b1065)
gcusedcar:
        jsr gcusedfl
        bcc .f
        and #64
        beq .f
        jmp gctrue
.f:     jmp gcfalse
gcusedmap:
        jsr gcusedfl
        bcc .f
        and #64
        bne .f
        lda T5
        and #1                  ; (inside something: not on the map)
        bne .f
        jmp gctrue
.f:     jmp gcfalse
; A = USEREC's flags (low byte; T5 the high), carry set - none or gone: carry clear
gcusedfl:
        ldx #3
.c:     lda USEREC,x
        sta GU32,x
        dex
        bpl .c
        lda GU32+2
        ora GU32+3
        beq .no
        ldz #7
        lda [GU32],z
        sta T5
        dez
        lda [GU32],z
        and #32
        bne .no
        lda [GU32],z
        sec
        rts
.no:    clc
        rts
GU32 = $bc
gcfalse:
        lda #0
        jsr setnum
        jmp push
gctrue: lda #1
        jsr setnum
        jmp push
gcword: jsr exbyte
        sta EXA
        jsr exbyte
        sta EXA+1
        rts
; u8 kind, u16 a, u16 b, u16 at least, u16 within hours
gchappened:
        jsr exbyte
        sta HSK
        jsr gcword
        lda EXA
        sta HSA2
        lda EXA+1
        sta HSA2+1
        jsr gcword
        lda EXA
        sta HSB2
        lda EXA+1
        sta HSB2+1
        jsr gcword
        lda EXA
        sta HSLEAST
        lda EXA+1
        sta HSLEAST+1
        jsr gcword
        lda EXA
        sta HSWITHIN
        lda EXA+1
        sta HSWITHIN+1
        jsr histask
        bcs gctrue
        bra gcfalse
; who (4), name (2 - $FFFF any), how (1 - 0 wears it, else doesn't): their carried things (not inside), worn - a slot in
; the flags' top bits (hist.s GcWorn)
gcworn: jsr gcwho
        jsr gcword
        lda EXA
        sta GCNM
        lda EXA+1
        sta GCNM+1
        jsr exbyte
        sta GCHW
        jsr gobjs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #1
        bne .n
        ldz #14
        lda [Q32],z
        cmp GOWN
        bne .n
        inz
        lda [Q32],z
        cmp GOWN+1
        bne .n
        lda GCNM+1
        cmp #$ff
        bne .nm
        lda GCNM
        cmp #$ff
        beq .any
.nm:    ldz #8
        lda [Q32],z
        cmp GCNM
        bne .n
        inz
        lda [Q32],z
        cmp GCNM+1
        bne .n
.any:   ldz #7
        lda [Q32],z
        and #$f0
        ldx GCHW
        bne .cw
        cmp #0
        bne .yes
        bra .n
.cw:    cmp #0
        beq .yes
.n:     jsr gobjnext
        bra .l
.no:    jmp gcfalse
.yes:   jmp gctrue
; JMAP, JIDX read; GOWN = their owner code ($FFFF the Avatar)
gcwho:  jsr gcword
        lda EXA
        sta JMAP
        lda EXA+1
        sta JMAP+1
        jsr gcword
        lda EXA
        sta JIDX
        lda EXA+1
        sta JIDX+1
gowner: lda JMAP
        and JMAP+1
        cmp #$ff
        bne .c
        lda #$ff
        sta GOWN
        sta GOWN+1
        rts
.c:     lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta GOWN
        lda JMAP
        lsr a
        lsr a
        ora #$80
        sta GOWN+1
        rts
gobjs0: ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
gobjnext:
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
H_KILLED = 11
GCNM:   .word 0
GCHW:   .byte 0
GOWN:   .word 0
gcgender:
        jsr gcwho               ; who (4), theirs (1), asked (1): their own gender (Set Gender's - GENTAB - first) against the asked
        jsr exbyte
        sta T5
        ldx #0
.g:     lda GENTAB,x
        cmp GOWN
        bne .gn
        lda GENTAB+1,x
        cmp GOWN+1
        bne .gn
        lda GENTAB+2,x
        sta T5
        bra .gc
.gn:    inx
        inx
        inx
        cpx #48
        bcc .g
.gc:    jsr exbyte
        cmp T5
        lbeq gctrue
        lbra gcfalse
; who (4), how (1 - 0 on the screen, else sees the Avatar: on the screen and nothing between that stops sight - overlay 61, b1120)
gcsees: jsr gcwho
        jsr exbyte
        sta GCHW
        jsr whorec              ; WP
        bcs .no
        jsr wpisav
        bcc .chr
        lda GCHW                ; the Avatar seeing himself: no; on the screen: yes
        bne .no
        bra .yes
.chr:   ldz #6                  ; not the dead
        lda [WP],z
        and #4
        bne .no
        ldz #0
        lda [WP],z
        sta MX
        inz
        lda [WP],z
        sta MX+1
        inz
        lda [WP],z
        sta MY
        inz
        lda [WP],z
        sta MY+1
        jsr inview
        bcc .no
        lda GCHW                ; sees the Avatar: in the view, nothing between that stops sight (sight.s CellSeen - b1120)
        beq .yes
        lda MX
        sta LCX0
        lda MY
        sta LCY0
        lda PX
        sta LCX1
        lda PY
        sta LCY1
        lda #0
        sta LCSND
        lda #255
        sta LCMAX
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #61
        jsr ovcall
        bcc .yes
.no:    jmp gcfalse
.yes:   jmp gctrue
; who (4 - $FFFE $FFFE anyone), at least, within (2 + 2): the Avatar - dead now; someone - dead now, else the history
gckilled:
        jsr gcwho
        jsr gcword
        lda EXA
        sta HSLEAST
        lda EXA+1
        sta HSLEAST+1
        jsr gcword
        lda EXA
        sta HSWITHIN
        lda EXA+1
        sta HSWITHIN+1
        lda #H_KILLED
        sta HSK
        lda #0
        sta HSB2
        sta HSB2+1
        lda JMAP+1
        cmp #$ff
        bne .one
        lda JMAP
        cmp #$fe
        bne .one
        lda #$ff                ; anyone killed
        sta HSA2
        sta HSA2+1
        bra .h
.one:   lda JMAP
        and JMAP+1
        cmp #$ff
        bne .chr
        lda AVDEAD              ; the Avatar
        bne .yes
        jmp gcfalse
.chr:   lda GOWN
        sta HSA2
        lda GOWN+1
        sta HSA2+1
        jsr whorec              ; dead now
        bcs .h
        ldz #6
        lda [WP],z
        and #4
        bne .yes
.h:     jsr histask
        bcs .yes
        jmp gcfalse
.yes:   jmp gctrue
gclever:
        jsr gcword              ; a lever on this map (its name; $FFFF any) on / off (overlay 38)
        lda EXA
        sta GCNAME
        lda EXA+1
        sta GCNAME+1
        jsr exbyte
        sta GCHOW
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #38
        jsr ovcall
        bcs .t
        jmp gcfalse
.t:     jmp gctrue
; name (2 - $FFFF any), how (1 - 1 open, 0 shut), bag (1): a door on this map open / shut as asked (a bag's own: the MEGA65
; has no open bag in the grid - shut)
gcopen: jsr gcword
        lda EXA
        sta GCNM
        lda EXA+1
        sta GCNM+1
        jsr exbyte
        sta GCHW
        jsr exbyte
        beq .door
        lda GCHW                ; a bag: never open here
        beq .yes
        bra .no
.door:  jsr gobjs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #4+32+64
        cmp #4
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        lda GCNM+1
        cmp #$ff
        bne .nm
        lda GCNM
        cmp #$ff
        beq .d
.nm:    ldz #8
        lda [Q32],z
        cmp GCNM
        bne .n
        inz
        lda [Q32],z
        cmp GCNM+1
        bne .n
.d:     ldz #6                  ; open (16) as asked
        lda [Q32],z
        and #16
        beq .sh
        lda GCHW
        bne .yes
        bra .n
.sh:    lda GCHW
        beq .yes
.n:     jsr gobjnext
        bra .l
.no:    jmp gcfalse
.yes:   jmp gctrue
gclastok:
        lda LASTOK
        bne .t
        jmp gcfalse
.t:     jmp gctrue
; carry set: kind HSK (a HSA2, b HSB2 - $FFFF any) happened at least HSLEAST times (0: once), the last within HSWITHIN hours
; (0: any time) - the history in bank 5 (m65ext.s, HIST32)
histask:
        lda #0
        sta HSSUM
        sta HSSUM+1
        ldx #3
.z:     sta HSLAST,x
        dex
        bpl .z
        lda #<HIST32
        sta FP32
        lda #>HIST32
        sta FP32+1
        lda #(HIST32 >> 16)
        sta FP32+2
        lda #0
        sta FP32+3
        ldx #0
.l:     cpx HISTN
        lbcs .end
        ldz #0
        lda [FP32],z
        cmp HSK
        bne .n
        lda HSA2
        and HSA2+1
        cmp #$ff
        beq .a
        ldz #2
        lda [FP32],z
        cmp HSA2
        bne .n
        inz
        lda [FP32],z
        cmp HSA2+1
        bne .n
.a:     lda HSB2
        and HSB2+1
        cmp #$ff
        beq .b
        ldz #4
        lda [FP32],z
        cmp HSB2
        bne .n
        inz
        lda [FP32],z
        cmp HSB2+1
        bne .n
.b:     ldz #6                  ; how many times
        clc
        lda [FP32],z
        adc HSSUM
        sta HSSUM
        inz
        lda [FP32],z
        adc HSSUM+1
        sta HSSUM+1
        bcc .s
        lda #$ff
        sta HSSUM
        sta HSSUM+1
.s:     ldz #11                 ; the latest minute
        ldy #3
.cm:    lda [FP32],z
        cmp HSLAST,y
        bcc .n
        bne .late
        dez
        dey
        bpl .cm
        bra .n
.late:  ldz #8
        ldy #0
.cp:    lda [FP32],z
        sta HSLAST,y
        inz
        iny
        cpy #4
        bne .cp
.n:     clc
        lda FP32
        adc #12
        sta FP32
        bcc .nn
        inc FP32+1
.nn:    inx
        lbra .l
.end:   lda HSLEAST             ; at least (0: once)
        ora HSLEAST+1
        bne .lst
        lda #1
        sta HSLEAST
.lst:   lda HSSUM+1
        cmp HSLEAST+1
        bcc .no
        bne .ok
        lda HSSUM
        cmp HSLEAST
        bcc .no
.ok:    lda HSWITHIN            ; within so many hours (0: any time): now - last <= hours x 60
        ora HSWITHIN+1
        beq .yes
        jsr gamenow             ; GNOW = now in minutes
        sec
        lda GNOW
        sbc HSLAST
        sta T3
        lda GNOW+1
        sbc HSLAST+1
        sta T4
        lda GNOW+2
        sbc HSLAST+2
        bne .no                 ; (65536 minutes or more ago)
        lda HSWITHIN            ; hours x 60
        sta EXA
        lda HSWITHIN+1
        sta EXA+1
        lda #60
        sta EXB
        lda #0
        sta EXB+1
        jsr smul
        lda T4
        cmp EXA+1
        bcc .yes
        bne .no
        lda T3
        cmp EXA
        beq .yes
        bcs .no
.yes:   sec
        rts
.no:    clc
        rts

; op 28: a vehicle (template u16) travelling by itself - with the vehicles' port: no
exvbusy:                        ; (b989: the vehicles' own - overlay 26 keeps VAUTO / VAUTOT in the core)
        jsr exbyte
        sta T3
        jsr exbyte
        sta T4
        lda VAUTO
        cmp #$ff
        beq .f
        lda VAUTOT
        cmp T3
        bne .f
        lda VAUTOT+1
        cmp T4
        bne .f
        jmp gctrue
.f:     jmp gcfalse

        .include "txhelp.s"
GEXTRA: .word 0
GCNT:   .byte 0
GN:     .word 0
HSK:    .byte 0
HSA2:   .word 0
HSB2:   .word 0
HSLEAST: .word 0
HSWITHIN: .word 0
HSSUM:  .word 0
HSLAST: .fill 4

; 22: the wind now - N, NE ... NW, or C (Windows' WindNow - b1133; the wind worked out as overlay 57's)
gwind:  jsr gwcalc
        lda GWI
        sta T3
        asl a
        clc
        adc T3
        clc
        adc #<GWNAMES
        sta FP32
        lda #>GWNAMES
        adc #0
        sta FP32+1
        lda #0
        sta FP32+2
        sta FP32+3
        jmp fartotemp
GWNAMES: .byte "N",0,0,"NE",0,"E",0,0,"SE",0,"S",0,0,"SW",0,"W",0,0,"NW",0,"C",0,0
gwcalc:   lda WINDDIR
        cmp #$ff
        beq .own
        sta GWI
        rts
.own:   lda DAY                 ; day x 24 + hour
        sta T3
        lda DAY+1
        sta T4
        ldx #3                  ; x 8
.m8:    asl T3
        rol T4
        dex
        bne .m8
        lda T3
        sta T5
        lda T4
        sta T6
        asl T3                  ; x 16
        rol T4
        clc
        lda T3
        adc T5
        sta EXA
        lda T4
        adc T6
        sta EXA+1
        clc
        lda EXA
        adc HOUR
        sta EXA
        bcc .h
        inc EXA+1
.h:     lda #3
        jsr gwdiv                ; EXA = q
        lda EXA                 ; the top byte of q x $9E3779B1: (q x $79B1) >> 16 + (q x $9E37) low 16 - its high byte
        sta GWMA
        lda EXA+1
        sta GWMA+1
        lda #<$79b1
        ldx #>$79b1
        jsr gwmul               ; GWMR (4 bytes)
        lda GWMR+2
        sta T5
        lda GWMR+3
        sta T6
        lda #<$9e37
        ldx #>$9e37
        jsr gwmul
        clc
        lda GWMR
        adc T5
        lda GWMR+1
        adc T6
        ldx #0                  ; mod 10
.d:     cmp #10
        bcc .r
        sbc #10
        bra .d
.r:     cmp #0
        bne .w
        lda #8
        sta GWI
        rts
.w:     and #7
        sta GWI
        rts
; GWMR (4 bytes) = GWMA (16) x A / X (16)
gwmul:  sta GWMB
        stx GWMB+1
        lda #0
        sta GWMR
        sta GWMR+1
        sta GWMR+2
        sta GWMR+3
        lda GWMA
        sta GWMC
        lda GWMA+1
        sta GWMC+1
        lda #0
        sta GWMC+2
        sta GWMC+3
        ldx #16
.l:     lsr GWMB+1
        ror GWMB
        bcc .s
        clc
        lda GWMR
        adc GWMC
        sta GWMR
        lda GWMR+1
        adc GWMC+1
        sta GWMR+1
        lda GWMR+2
        adc GWMC+2
        sta GWMR+2
        lda GWMR+3
        adc GWMC+3
        sta GWMR+3
.s:     asl GWMC
        rol GWMC+1
        rol GWMC+2
        rol GWMC+3
        dex
        bne .l
        rts
gwdiv:   sta T5
        lda #0
        sta T7
        ldx #16
.l:     asl EXA
        rol EXA+1
        rol T7
        lda T7
        cmp T5
        bcc .n
        sbc T5
        sta T7
        inc EXA
.n:     dex
        bne .l
        rts
; EXA / 336
GWI:    .byte 0
GWMA:   .word 0
GWMB:   .word 0
GWMR:   .fill 4
GWMC:   .fill 4
