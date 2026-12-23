; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 5 - INPUT (the player types a text or a number into a variable), LIST
; (the 14 array commands), GRID (the grid commands - next) (the IIgs's texts.s). b927. Formulas inside: the core's evalexpr
; (TALKW + Z), which may call overlay 4 - this one is written back and brought in again with its variables (m65ov.s).
        .include "txeq.s"
LISTMAX = 64
        jmp t_input             ; +0  op 41
        jmp inputkey            ; +3  a key while typing (MODE 17)
        jmp t_list              ; +6  op 42

; INPUT u8 kind (0 a text, 1 a number), u16 variable, u8 most letters, the words above (C string): the prompt; MODE 17
t_input:
        ldz #1
        lda [TALKW],z
        sta INKIND
        ldz #2
        jsr tword
        sta INVAR
        stx INVAR+1
        ldz #4
        lda [TALKW],z
        sta INMAX
        ldz #5
        lda [TALKW],z           ; the words above (if any)
        beq .nw
        clc
        lda TALKW
        adc #5
        sta TP32
        lda TALKW+1
        adc #0
        sta TP32+1
        lda TALKW+2
        adc #0
        sta TP32+2
        lda TALKW+3
        sta TP32+3
        jsr saytext
        jsr newline
.nw:    lda #5                  ; past the words
        jsr tpcadd
.sk:    jsr talkat
        ldz #0
        lda [TALKW],z
        pha
        lda #1
        jsr tpcadd
        pla
        bne .sk
        lda TPC
        sta INPC
        lda TPC+1
        sta INPC+1
        lda #0
        sta INLEN2
        sta INTEXT
        lda TXTCOL
        jsr setcolor
        lda #'>'
        jsr drawch
        lda #17
        sta MODE
        rts

; a key (A, PETSCII) while typing
inputkey:
        cmp #13
        bne .k1
        jmp .done
.k1:    cmp #27                 ; (Escape - the MEGA65's RUN/STOP 3 too): nothing
        beq .none
        cmp #3
        beq .none
        cmp #20                 ; delete (20, or 8)
        beq .del
        cmp #8
        beq .del
        jsr petascii            ; (letters as ASCII)
        cmp #' '
        bcc .o
        cmp #$7f
        bcs .o
        ldx INKIND              ; a number: figures (a minus first)
        beq .ok
        cmp #'-'
        bne .fig
        ldx INLEN2
        bne .o
        bra .ok
.fig:   cmp #'0'
        bcc .o
        cmp #'9'+1
        bcs .o
.ok:    ldx INLEN2
        cpx INMAX
        bcs .o
        cpx #47
        bcs .o
        sta INTEXT,x
        pha
        lda #0
        sta INTEXT+1,x
        inc INLEN2
        pla
        jmp drawch
.del:   lda INLEN2
        beq .o
        dec INLEN2
        ldx INLEN2
        lda INTEXT,x
        jsr chwidth             ; the letter off the screen: back over it
        sta T3
        sec
        lda PENX
        sbc T3
        sta PENX
        bcs .d1
        dec PENX+1
.d1:    lda #0
        sta INTEXT,x
.o:     rts
.none:  lda #0
        sta INLEN2
        sta INTEXT
.done:  jsr newline
        jsr newtemp             ; into a slot for the moment
        sta SVAL0
        jsr slotptr
        ldx #0
        ldz #0
.c:     lda INTEXT,x
        sta [TA32],z
        beq .cd
        inx
        inz
        bra .c
.cd:    lda INVAR
        sta T3
        lda INVAR+1
        sta T4
        lda INKIND
        beq .txt
        lda SVAL0               ; a number (nothing typed: 0)
        jsr parsetxt
        lda #0
        sta PTAG
        jsr storevar
        bra .back
.txt:   lda SVAL0
        sta EXA
        lda #0
        sta EXA+1
        lda #1
        sta PTAG
        jsr storevar
.back:  lda #3
        sta MODE
        lda INPC
        sta TPC
        lda INPC+1
        sta TPC+1
        jmp runtalk

; A (PETSCII) as ASCII: the MEGA65's letters - 65-90 lower case, 193-218 capitals
petascii:
        cmp #65
        bcc .o
        cmp #91
        bcs .u
        ora #$20                ; a-z
        rts
.u:     cmp #193
        bcc .o
        cmp #219
        bcs .o
        and #$7f                ; A-Z
.o:     rts

; ---- LIST u8 what, u8 array, ... (texts.s OpList) ----
t_list: ldz #1
        lda [TALKW],z
        sta LWHAT
        ldz #2
        lda [TALKW],z
        sta IXL
        lda #3
        sta ZP
        lda LWHAT
        cmp #14
        bcs .d
        asl a
        tax
        lda LISTJUMP,x
        sta .j+1
        lda LISTJUMP+1,x
        sta .j+2
.j:     jsr $ffff
.d:     lda ZP                  ; past its values
        jsr tpcadd
        jmp runtalk
LISTJUMP: .word lcreate, lset, lget, ladd, linsert, lremoveat, lremoveeq, llength, lfind, lreorder, lfill, lclear, lcopy, lstat

; the formula at ZP: EXV / PTAG, ZP past it (the array kept - a formula may use arrays too)
eval:   lda IXL
        pha
        ldz ZP
        jsr evalexpr
        stz ZP
        pla
        sta IXL
        lda EXV
        sta EXA
        lda EXV+1
        sta EXA+1
        rts
; EXA = the formula's value as a number, at least 0
evalpos:
        jsr eval
        ldx PTAG
        jsr valnum
        lda EXA+1
        bpl .o
        lda #0
        sta EXA
        sta EXA+1
.o:     rts
; the variable (u16) at ZP = EXA (PTAG); ZP past it
storevarz:
        ldz ZP
        jsr tword
        sta T3
        stx T4
        inc ZP
        inc ZP
        jmp storevar
storenumz:
        lda #0
        sta PTAG
        bra storevarz

lcreate:
        jsr evalpos             ; how many
        lda EXA+1
        bne .m
        lda EXA
        cmp #LISTMAX+1
        bcc .c
.m:     lda #LISTMAX
.c:     sta LN2
        jsr eval                ; each starts as
        jsr keepfv
        jsr listfreeall
        ldx IXL
        lda LN2
        sta LISTN,x
        jmp filllist
keepfv: lda EXA
        sta FV
        lda EXA+1
        sta FV+1
        lda PTAG
        sta FT
        rts
lset:   jsr eval                ; the index
        lda EXA
        sta IXI
        lda EXA+1
        sta IXI+1
        lda IXI                 ; (kept: the value's formula may index too)
        pha
        lda IXI+1
        pha
        jsr eval
        pla
        sta IXI+1
        pla
        sta IXI
        jsr listcell
        bcc .o
        jmp storecell
.o:     rts
lget:   jsr eval
        lda EXA
        sta IXI
        lda EXA+1
        sta IXI+1
        jsr listcell
        bcs .g
        lda #0
        sta EXA
        sta EXA+1
        sta PTAG
        jmp storevarz
.g:     jsr cellval
        jmp storevarz
; EXA, PTAG = the cell's
cellval:
        ldz #0
        lda [CV32],z
        sta EXA
        inz
        lda [CV32],z
        sta EXA+1
        ldz #0
        lda [CT32],z
        sta PTAG
        rts
ladd:   jsr eval
        ldx IXL
        lda LISTN,x
        cmp #LISTMAX
        bcs .o
        sta IXI
        lda #0
        sta IXI+1
        inc LISTN,x
        jsr listcell
        jmp storecellnew
.o:     rts
linsert:
        jsr evalpos
        lda EXA+1
        beq .lo
        lda #$ff
        sta EXA
.lo:    lda EXA
        sta LINS
        jsr eval
        ldx IXL
        lda LISTN,x
        cmp #LISTMAX
        bcs .o
        cmp LINS
        bcs .ok
        sta LINS                ; past the end: at the end
.ok:    sta IXI                 ; each from the end, one on
        lda #0
        sta IXI+1
        inc LISTN,x
        lda EXA
        sta SV0
        lda EXA+1
        sta SV0+1
        lda PTAG
        sta SVT0
.mv:    lda IXI
        cmp LINS
        beq .put
        dec IXI
        jsr listcellraw
        jsr cellval
        inc IXI
        jsr listcellraw
        jsr cellput
        dec IXI
        bra .mv
.put:   jsr listcell
        lda SV0
        sta EXA
        lda SV0+1
        sta EXA+1
        lda SVT0
        sta PTAG
        jmp storecellnew
.o:     rts
lremoveat:
        jsr eval
        lda EXA
        sta IXI
        lda EXA+1
        sta IXI+1
        jmp removeati
lremoveeq:
        jsr eval
        jsr keepfv
        jsr listfind
        lda EXA+1
        bmi .o
        lda EXA
        sta IXI
        lda #0
        sta IXI+1
        jmp removeati
.o:     rts
; element IXI out, the rest one back
removeati:
        jsr listcell
        bcc .o
        jsr freecelltext
        ldx IXL
        dec LISTN,x
        lda LISTN,x
        sta LN2
.l:     lda IXI
        cmp LN2
        bcs .last
        inc IXI
        jsr listcellraw
        jsr cellval
        dec IXI
        jsr listcellraw
        jsr cellput
        inc IXI
        bra .l
.last:  lda LN2                 ; the old last place: empty (its text is the one before it now)
        sta IXI
        jsr listcellraw
        lda #0
        sta EXA
        sta EXA+1
        sta PTAG
        jmp cellput
.o:     rts
llength:
        ldx IXL
        lda LISTN,x
        sta EXA
        lda #0
        sta EXA+1
        jmp storenumz
lfind:  jsr eval
        jsr keepfv
        jsr listfind
        jmp storenumz
lreorder:
        ldz ZP
        lda [TALKW],z
        sta LORDER
        inc ZP
        ldx IXL
        lda LISTN,x
        sta LN2
        lda LORDER
        cmp #2
        beq .shuffle
        cmp #3
        beq .rev
        jmp sortlist            ; small to big, or big to small
.shuffle:
        lda LN2                 ; each from the end: with one before it
.sl:    cmp #2
        bcc .d
        sec
        sbc #1
        sta IXI
        sta EXC                 ; a place 0 .. IXI
        lda #0
        sta EXC+1
        sta EXA
        sta EXA+1
        jsr rand1
        lda EXA
        sta IXJ
        jsr swapij
        lda IXI
        bra .sl
.rev:   lda #0
        sta IXI
        lda LN2
        beq .d
        sec
        sbc #1
        sta IXJ
.rl:    lda IXI
        cmp IXJ
        bcs .d
        jsr swapij
        inc IXI
        dec IXJ
        bra .rl
.d:     rts
; elements IXI and IXJ change places
swapij: jsr listcellraw
        jsr cellval
        lda EXA
        sta SV0
        lda EXA+1
        sta SV0+1
        lda PTAG
        sta SVT0
        lda IXI
        pha
        lda IXJ
        sta IXI
        jsr listcellraw
        jsr cellval
        pla
        sta IXI
        jsr listcellraw
        jsr cellput
        lda IXI
        pha
        lda IXJ
        sta IXI
        jsr listcellraw
        lda SV0
        sta EXA
        lda SV0+1
        sta EXA+1
        lda SVT0
        sta PTAG
        jsr cellput
        pla
        sta IXI
        rts
; CV32 / CT32 = element IXI's place, whatever the length
listcellraw:
        lda IXL
        sta CI+1
        lda #0
        lsr CI+1
        ror a
        lsr CI+1
        ror a
        ora IXI
        sta CI
        jmp cellptr
; the cell = EXA, PTAG (as it is)
cellput:
        ldz #0
        lda EXA
        sta [CV32],z
        inz
        lda EXA+1
        sta [CV32],z
        ldz #0
        lda PTAG
        sta [CT32],z
        rts
; sorted: small to big (LORDER 0) or big to small (1) - as Windows compares
sortlist:
        lda LN2
        cmp #2
        lbcc .o
.pass:  lda #0
        sta LSW
        sta IXI
.l:     lda IXI
        clc
        adc #1
        cmp LN2
        bcs .end
        sta IXJ
        jsr listcellraw
        jsr cellval
        lda EXA
        sta SV0
        lda EXA+1
        sta SV0+1
        lda PTAG
        sta ATAG
        lda IXI
        pha
        lda IXJ
        sta IXI
        jsr listcellraw
        jsr cellval
        pla
        sta IXI
        lda EXA
        sta EXB
        lda EXA+1
        sta EXB+1
        lda PTAG
        sta BTAG
        lda SV0
        sta EXA
        lda SV0+1
        sta EXA+1
        jsr cmpab
        lda CMPR2
        ldx LORDER
        bne .big
        cmp #1                  ; small to big: out of order if the first is bigger
        bne .n
        bra .sw
.big:   cmp #$ff
        bne .n
.sw:    jsr swapij
        inc LSW
.n:     inc IXI
        bra .l
.end:   lda LSW
        lbne .pass
.o:     rts
lfill:  jsr eval
        jsr keepfv
; every element of array IXL = FV (FT)
filllist:
        lda #0
        sta IXI
        sta IXI+1
.l:     jsr listcell
        bcc .o
        lda FV
        sta EXA
        lda FV+1
        sta EXA+1
        lda FT
        sta PTAG
        jsr storecell
        inc IXI
        bra .l
.o:     rts
lclear: jsr listfreeall
        ldx IXL
        lda #0
        sta LISTN,x
        rts
; the texts of array IXL's elements given back; all made 0
listfreeall:
        ldx IXL
        lda #LISTMAX
        sta LISTN,x
        lda #0
        sta IXI
        sta IXI+1
.l:     jsr listcell
        bcc .o
        jsr freecelltext
        lda #0
        sta EXA
        sta EXA+1
        sta PTAG
        jsr cellput
        inc IXI
        bra .l
.o:     ldx IXL
        lda #0
        sta LISTN,x
        rts
lcopy:  ldz ZP                  ; from
        lda [TALKW],z
        sta LFROM
        inc ZP
        jsr listfreeall
        ldx LFROM
        lda LISTN,x
        sta LN2
        ldx IXL
        sta LISTN,x
        lda #0
        sta IXI
        sta IXI+1
.l:     lda IXI
        cmp LN2
        bcs .o
        lda IXL                 ; the element from the other
        pha
        lda LFROM
        sta IXL
        jsr listcellraw
        jsr cellval
        pla
        sta IXL
        jsr listcellraw
        jsr storecellnew
        inc IXI
        bra .l
.o:     rts
lstat:  ldz ZP                  ; 0 sum, 1 smallest, 2 biggest, 3 average - through overlay 4's functions
        lda [TALKW],z
        inc ZP
        ldx #16                 ; (fn 16 sum, 20 min, 21 max, 17 average)
        cmp #1
        bne .s2
        ldx #20
.s2:    cmp #2
        bne .s3
        ldx #21
.s3:    cmp #3
        bne .s4
        ldx #17
.s4:    stx LFN
        lda IXL                 ; one value: the array
        sta EXA
        lda #0
        sta EXA+1
        lda #2
        sta PTAG
        jsr push
        lda LFN
        sta FNARG
        lda #1
        sta FNARG+1
        jsr fncall              ; (overlay 4 works it out: EXA)
        jsr pop
        lda #0
        sta PTAG
        jmp storevarz
; overlay 4's function FNARG (FNARG+1 values on the formula stack): the result pushed
fncall: lda FNARG               ; (a formula of its own, read by overlay 4 through EXW: which, how many - in the core: this
                                ; overlay isn't in memory while overlay 4 runs)
        sta FNCODE
        lda FNARG+1
        sta FNCODE+1
        lda #<FNCODE
        sta EXW
        lda #>FNCODE
        sta EXW+1
        lda #0
        sta EXW+2
        sta EXW+3
        lda #0
        ldx #33
        jmp txcall

; the cell (CV32 / CT32) = EXA of kind PTAG: a text into the cell's own slot (texts.s StoreCell)
storecell:
        lda EXA
        sta SCV
        lda EXA+1
        sta SCV+1
        lda PTAG
        sta SCT
        cmp #1
        beq .text
        jsr freecelltext        ; a number: its old text freed
        lda SCV
        sta EXA
        lda SCV+1
        sta EXA+1
        lda SCT
        sta PTAG
        jmp cellput
.text:  ldz #0                  ; its own slot (kept), or a new one
        lda [CT32],z
        cmp #1
        bne .new
        lda [CV32],z
        cmp #FIRSTKEEP
        bcs .have
.new:   lda SCV
        beq .empty
        jsr alloc
.have:  sta CDST
        lda SCV
        sta CSRC
        jsr copytxt
        lda CDST
        bra .set
.empty: jsr freecelltext
        lda #0
.set:   sta EXA
        lda #0
        sta EXA+1
        lda #1
        sta PTAG
        jmp cellput
; the cell's own text (a kept slot) given back
freecelltext:
        ldz #0
        lda [CT32],z
        cmp #1
        bne .o
        lda [CV32],z
        jmp free
.o:     rts
; the cell (empty: no text of its own yet) = EXA (PTAG)
storecellnew:
        lda EXA
        pha
        lda EXA+1
        pha
        lda PTAG
        pha
        lda #0
        sta EXA
        sta EXA+1
        sta PTAG
        jsr cellput
        pla
        sta PTAG
        pla
        sta EXA+1
        pla
        sta EXA
        jmp storecell

        .include "txhelp.s"

INKIND: .byte 0
INVAR:  .word 0
INMAX:  .byte 0
INLEN2: .byte 0
INPC:   .word 0
INTEXT: .fill 48
SVAL0:  .byte 0
LWHAT:  .byte 0
ZP:     .byte 0
LN2:    .byte 0
LINS:   .byte 0
LORDER: .byte 0
LSW:    .byte 0
LFROM:  .byte 0
LFN:    .byte 0
IXJ:    .byte 0
SV0:    .word 0
SVT0:   .byte 0
SCV:    .word 0
SCT:    .byte 0
FNARG:  .word 0
