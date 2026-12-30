; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 5 - INPUT (the player types a text or a number into a variable), LIST
; (the 14 array commands), GRID (the grid commands - next) (the IIgs's texts.s). b927. Formulas inside: the core's evalexpr
; (TALKW + Z), which may call overlay 4 - this one is written back and brought in again with its variables (m65ov.s).
        .include "txeq.s"
LISTMAX = 64
        jmp t_input             ; +0  op 41
        jmp inputkey            ; +3  a key while typing (MODE 17)
        jmp t_list              ; +6  op 42
        jmp t_grid              ; +9  op 43
        jmp xtnamev             ; +12 EXT 68 NAMEV: Change Name to a text (b1132)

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


; ---- GRID u8 what, u8 grid, ... (texts.s OpGrid) ----
CELLS2 = 2048                   ; the pool's end (grids from 1024)
t_grid: ldz #1
        lda [TALKW],z
        sta LWHAT
        ldz #2
        lda [TALKW],z
        sta IXL
        lda #3
        sta ZP
        lda LWHAT
        cmp #11
        bcs .d
        asl a
        tax
        lda GRIDJUMP,x
        sta .j+1
        lda GRIDJUMP+1,x
        sta .j+2
.j:     jsr $ffff
.d:     lda ZP
        jsr tpcadd
        jmp runtalk
GRIDJUMP: .word gcreate, gset, gget, gfill, gsize, gresize, gfind, glinetoarr, garrtoline, gfrommap, gtomap

; a number at most 255 from the formula (columns, rows)
eval255:
        jsr evalpos
        lda EXA+1
        beq .o
        lda #255
        sta EXA
.o:     lda EXA
        rts
gcreate:
        jsr eval255
        sta GNC
        jsr eval255
        sta GNR
        jsr eval
        jsr keepfv
        jsr gridfreeall
        jsr gridmake            ; a new block of GNC x GNR
        bcc .o
        jmp gridfillall
.o:     rts
gset:   jsr eval
        lda EXA
        sta GX1
        jsr eval
        lda EXA
        sta GY1
        lda GX1
        pha
        lda GY1
        pha
        jsr eval                ; the value (its formula may use grids: IXX / IXY kept)
        pla
        sta IXY
        pla
        sta IXX
        jsr gridcell
        bcc .o
        jmp storecell
.o:     rts
gget:   jsr eval
        lda EXA
        sta GX1
        jsr eval
        lda EXA
        sta IXY
        lda GX1
        sta IXX
        jsr gridcell
        bcs .g
        lda #0
        sta EXA
        sta EXA+1
        sta PTAG
        jmp storevarz
.g:     jsr cellval
        jmp storevarz
gfill:  jsr eval                ; the value; the whole grid or an area
        jsr keepfv
        ldz ZP
        lda [TALKW],z
        inc ZP
        sta GAREA
        lda #0
        sta GAX
        sta GAY
        lda #255
        sta GAW
        sta GAH
        lda GAREA
        beq .all
        jsr eval
        lda EXA
        sta GAX
        jsr eval
        lda EXA
        sta GAY
        jsr eval255
        sta GAW
        jsr eval255
        sta GAH
.all:   lda GAY
        sta IXY
.r:     lda IXY
        sec
        sbc GAY
        cmp GAH
        bcs .o
        lda GAX
        sta IXX
.c:     lda IXX
        sec
        sbc GAX
        cmp GAW
        bcs .nr
        jsr gridcell
        bcc .nr
        lda FV
        sta EXA
        lda FV+1
        sta EXA+1
        lda FT
        sta PTAG
        jsr storecell
        inc IXX
        bne .c
.nr:    inc IXY
        bne .r
.o:     rts
gsize:  ldx IXL
        lda GCOLS,x
        sta GNC
        lda GROWS,x
        sta GNR
        lda GNC
        jsr gsetopt
        lda GNR
        jmp gsetopt
; the variable at ZP ($FFFF: none) = the number A; ZP past it
gsetopt:
        sta EXA
        lda #0
        sta EXA+1
        sta PTAG
        ldz ZP
        jsr tword
        inc ZP
        inc ZP
        cmp #$ff
        bne .s
        cpx #$ff
        beq .o
.s:     sta T3
        stx T4
        jmp storevar
.o:     rts
gresize:                        ; the cells kept where both have them, new ones the fill
        jsr eval255
        sta GNC
        jsr eval255
        sta GNR
        jsr eval
        jsr keepfv
        ldx IXL
        lda GCOLS,x
        sta GOC
        lda GROWS,x
        sta GOR
        txa
        asl a
        tax
        lda GBASE,x
        sta GOB
        lda GBASE+1,x
        sta GOB+1
        lda GNC                 ; no room after the pool's end: packed first (with this one)
        ldy GNR
        jsr mul8
        clc
        lda GPN
        adc GTOP
        sta T3
        lda GPN+1
        adc GTOP+1
        cmp #>(CELLS2+1)
        bcc .room
        bne .pk
        lda T3
        cmp #<(CELLS2+1)
        bcc .room
.pk:    jsr gridpack
        lda IXL
        asl a
        tax
        lda GBASE,x
        sta GOB
        lda GBASE+1,x
        sta GOB+1
.room:  ldx IXL
        lda #0                  ; (out of the pool while a new block is found)
        sta GCOLS,x
        sta GROWS,x
        jsr gridmake
        bcs .moved
        ldx IXL                 ; no room: as it was
        lda GOC
        sta GCOLS,x
        lda GOR
        sta GROWS,x
        txa
        asl a
        tax
        lda GOB
        sta GBASE,x
        lda GOB+1
        sta GBASE+1,x
        rts
.moved: lda #0
        sta IXY
.r:     lda IXY
        cmp GOR
        bcs .nf
        lda #0
        sta IXX
.c:     lda IXX
        cmp GOC
        bcs .nr
        jsr oldcell             ; the old cell's value
        jsr cellval
        lda IXX
        cmp GNC
        bcs .drop
        lda IXY
        cmp GNR
        bcs .drop
        jsr gridcell            ; into the new cell
        jsr cellput
        jsr oldcell             ; (moved: the old place marked $FF - not freed)
        ldz #0
        lda #$ff
        sta [CT32],z
        bra .n
.drop:  jsr freecelltext
.n:     inc IXX
        bra .c
.nr:    inc IXY
        bra .r
.nf:    lda #0                  ; the new cells: the fill
        sta IXY
.r2:    lda IXY
        cmp GNR
        bcs .o
        lda #0
        sta IXX
.c2:    lda IXX
        cmp GNC
        bcs .nr2
        lda IXX                 ; kept where both had a cell
        cmp GOC
        bcs .f
        lda IXY
        cmp GOR
        bcc .k
.f:     jsr gridcell
        lda FV
        sta EXA
        lda FV+1
        sta EXA+1
        lda FT
        sta PTAG
        jsr storecellnew
.k:     inc IXX
        bra .c2
.nr2:   inc IXY
        bra .r2
.o:     rts
; CV32 / CT32 = the old block's cell IXX, IXY: GOB + IXY x GOC + IXX
oldcell:
        lda GOC
        ldy IXY
        jsr mul8
        clc
        lda GPN
        adc IXX
        sta CI
        lda GPN+1
        adc #0
        sta CI+1
        clc
        lda CI
        adc GOB
        sta CI
        lda CI+1
        adc GOB+1
        sta CI+1
        jmp cellptr
; GPN = A x Y (8 x 8 bits)
mul8:   sta T5
        lda #0
        sta GPN
        sta GPN+1
.l:     cpy #0
        beq .o
        clc
        lda GPN
        adc T5
        sta GPN
        bcc .n
        inc GPN+1
.n:     dey
        bra .l
.o:     rts
gfind:  jsr eval
        jsr keepfv
        lda #$ff
        sta GFX
        sta GFX+1
        sta GFY
        sta GFY+1
        lda #0
        sta IXY
.r:     ldx IXL
        lda IXY
        cmp GROWS,x
        bcs .o
        lda #0
        sta IXX
.c:     jsr gridcell
        bcc .nr
        jsr cellval
        lda PTAG
        sta ATAG
        lda FV
        sta EXB
        lda FV+1
        sta EXB+1
        lda FT
        sta BTAG
        jsr cmpab
        lda CMPR2
        bne .n
        lda IXX
        sta GFX
        lda #0
        sta GFX+1
        lda IXY
        sta GFY
        lda #0
        sta GFY+1
        bra .o
.n:     inc IXX
        bra .c
.nr:    inc IXY
        bra .r
.o:     lda GFX
        sta EXA
        lda GFX+1
        sta EXA+1
        jsr gsetopt2
        lda GFY
        sta EXA
        lda GFY+1
        sta EXA+1
; the variable at ZP ($FFFF: none) = the number EXA; ZP past it
gsetopt2:
        lda #0
        sta PTAG
        ldz ZP
        jsr tword
        inc ZP
        inc ZP
        cmp #$ff
        bne .s
        cpx #$ff
        beq .o
.s:     sta T3
        stx T4
        jmp storevar
.o:     rts
glinetoarr:                     ; a row (or column) into an array
        ldz ZP
        lda [TALKW],z
        inc ZP
        sta GLINE
        jsr eval
        lda EXA
        sta GLIDX
        ldz ZP
        lda [TALKW],z
        inc ZP
        sta LFROM               ; (the array)
        lda IXL
        sta GG
        lda LFROM
        sta IXL
        jsr listfreeall
        lda GG
        sta IXL
        lda #0
        sta GK
.l:     jsr linecell            ; the grid's cell GK of the line
        bcc .d
        jsr cellval
        lda LFROM
        sta IXL
        tax
        lda GK
        cmp #LISTMAX
        bcs .full
        sta IXI
        lda #0
        sta IXI+1
        inc LISTN,x
        lda EXA
        pha
        lda EXA+1
        pha
        lda PTAG
        pha
        jsr listcell
        pla
        sta PTAG
        pla
        sta EXA+1
        pla
        sta EXA
        jsr storecellnew
        lda GG
        sta IXL
        inc GK
        bra .l
.full:  lda GG
        sta IXL
.d:     rts
garrtoline:                     ; an array into a row (or column)
        ldz ZP
        lda [TALKW],z
        inc ZP
        sta GLINE
        jsr eval
        lda EXA
        sta GLIDX
        ldz ZP
        lda [TALKW],z
        inc ZP
        sta LFROM
        lda IXL
        sta GG
        lda #0
        sta GK
.l:     lda LFROM
        sta IXL
        lda GK
        sta IXI
        lda #0
        sta IXI+1
        jsr listcell
        bcc .d
        jsr cellval
        lda GG
        sta IXL
        lda EXA
        pha
        lda EXA+1
        pha
        lda PTAG
        pha
        jsr linecell
        bcc .end
        pla
        sta PTAG
        pla
        sta EXA+1
        pla
        sta EXA
        jsr storecell
        inc GK
        bra .l
.end:   pla
        pla
        pla
.d:     lda GG
        sta IXL
        rts
; the cell GK along line GLIDX (GLINE 0: a row - x = GK; 1: a column - y = GK)
linecell:
        lda GLINE
        bne .col
        lda GK
        sta IXX
        lda GLIDX
        sta IXY
        jmp gridcell
.col:   lda GLIDX
        sta IXX
        lda GK
        sta IXY
        jmp gridcell
gfrommap:                       ; the map's tiles of an area into the grid (made that size)
        jsr eval
        lda EXA
        sta GAX
        lda EXA+1
        sta GAX+1
        jsr eval
        lda EXA
        sta GAY
        lda EXA+1
        sta GAY+1
        jsr eval255
        sta GNC
        jsr eval255
        sta GNR
        jsr gridfreeall
        jsr gridmake
        bcc .o
        lda #0
        sta IXY
.r:     lda IXY
        cmp GNR
        bcs .o
        lda #0
        sta IXX
.c:     lda IXX
        cmp GNC
        bcs .nr
        jsr maptile             ; EXA = the cell (off the map: $FFFF)
        jsr gridcell
        lda #0
        sta PTAG
        jsr cellput
        inc IXX
        bra .c
.nr:    inc IXY
        bra .r
.o:     rts
gtomap: jsr eval                ; the grid's numbers as the map's tiles there
        lda EXA
        sta GAX
        lda EXA+1
        sta GAX+1
        jsr eval
        lda EXA
        sta GAY
        lda EXA+1
        sta GAY+1
        lda #0
        sta IXY
.r:     ldx IXL
        lda IXY
        cmp GROWS,x
        bcs .o
        lda #0
        sta IXX
.c:     jsr gridcell
        bcc .nr
        jsr cellval
        lda EXA
        sta GV
        lda EXA+1
        and #$3f
        sta GV+1
        jsr maptile             ; (P32: the cell)
        bcc .n
        ldz #0                  ; its low 14 bits the grid's; its marks kept
        lda GV
        sta [P32],z
        inz
        lda [P32],z
        and #$c0
        ora GV+1
        sta [P32],z
.n:     inc IXX
        bra .c
.nr:    inc IXY
        bra .r
.o:     jmp drawview
; EXA = the map's cell at GAX + IXX, GAY + IXY (P32 on it, carry set); off the map: $FFFF, carry clear
maptile:
        clc
        lda GAX
        adc IXX
        sta MX
        lda GAX+1
        adc #0
        sta MX+1
        clc
        lda GAY
        adc IXY
        sta MY
        lda GAY+1
        adc #0
        sta MY+1
        lda MX+1                ; on the map? (negative numbers are big: off too)
        cmp MAPW+1
        bcc .xo
        bne .off
        lda MX
        cmp MAPW
        bcs .off
.xo:    lda MY+1
        cmp MAPH+1
        bcc .in
        bne .off
        lda MY
        cmp MAPH
        bcs .off
.in:    jsr cellat
        stx EXA
        sta EXA+1
        sec
        rts
.off:   lda #$ff
        sta EXA
        sta EXA+1
        clc
        rts

; grid IXL's cells' texts given back; it has none
gridfreeall:
        ldx IXL
        lda GCOLS,x
        ldy GROWS,x
        jsr mul8
        lda IXL
        asl a
        tax
        lda GBASE,x
        sta CI
        lda GBASE+1,x
        sta CI+1
.l:     lda GPN
        ora GPN+1
        beq .o
        jsr cellptr
        jsr freecelltext
        inc CI
        bne .n
        inc CI+1
.n:     lda GPN
        bne .d
        dec GPN+1
.d:     dec GPN
        bra .l
.o:     ldx IXL
        lda #0
        sta GCOLS,x
        sta GROWS,x
        rts
; grid IXL: a block of GNC x GNR cells from the pool (packed first if need be); carry clear: no room (it has none)
gridmake:
        lda GNC
        ldy GNR
        jsr mul8
        lda GPN
        sta GNEED
        lda GPN+1
        sta GNEED+1
        jsr .fits
        bcc .ok
        jsr gridpack            ; the others packed together at the start
        jsr .fits
        bcs .no
.ok:    lda IXL
        asl a
        tax
        lda GTOP
        sta GBASE,x
        sta CI
        lda GTOP+1
        sta GBASE+1,x
        sta CI+1
        clc
        lda GTOP
        adc GNEED
        sta GTOP
        lda GTOP+1
        adc GNEED+1
        sta GTOP+1
        ldx IXL
        lda GNC
        sta GCOLS,x
        lda GNR
        sta GROWS,x
        lda GNEED               ; its cells: 0
        sta GPN
        lda GNEED+1
        sta GPN+1
.z:     lda GPN
        ora GPN+1
        beq .d
        jsr cellptr
        lda #0
        sta EXA
        sta EXA+1
        sta PTAG
        jsr cellput
        inc CI
        bne .zn
        inc CI+1
.zn:    lda GPN
        bne .zd
        dec GPN+1
.zd:    dec GPN
        bra .z
.d:     sec
        rts
.no:    clc
        rts
; carry set if GTOP + GNEED > CELLS2
.fits:  clc
        lda GTOP
        adc GNEED
        sta T3
        lda GTOP+1
        adc GNEED+1
        cmp #>CELLS2
        bcc .y
        bne .n
        lda T3
        cmp #<CELLS2
        beq .y
        bcs .n
.y:     clc
        rts
.n:     sec
        rts
; the grids' blocks moved down together (lowest first), GTOP after the last
gridpack:
        lda #<1024
        sta GPNEXT
        lda #>1024
        sta GPNEXT+1
        lda #0
        sta GPDONE
.again: lda #$ff                ; the lowest not yet moved
        sta GPBEST
        sta GPBEST+1
        ldx #0
.f:     cpx #8
        bcs .got
        lda GPDONE
        and BITS8,x
        bne .nf
        lda GCOLS,x
        beq .nf
        lda GROWS,x
        beq .nf
        txa
        asl a
        tay
        lda GBASE+1,y
        cmp GPBEST+1
        bcc .lo
        bne .nf
        lda GBASE,y
        cmp GPBEST
        bcs .nf
.lo:    lda GBASE,y
        sta GPBEST
        lda GBASE+1,y
        sta GPBEST+1
        stx GPWHO
.nf:    inx
        bra .f
.got:   lda GPBEST
        and GPBEST+1
        cmp #$ff
        lbeq .end
        ldx GPWHO
        lda BITS8,x
        ora GPDONE
        sta GPDONE
        lda GCOLS,x
        ldy GROWS,x
        jsr mul8                ; GPN cells from its base to GPNEXT
        txa
        asl a
        tay
        lda GBASE,y
        sta GSRC
        lda GBASE+1,y
        sta GSRC+1
        lda GPNEXT
        sta GDST
        lda GPNEXT+1
        sta GDST+1
        lda GPN
        sta GPC
        lda GPN+1
        sta GPC+1
.c:     lda GPC
        ora GPC+1
        beq .mv
        lda GSRC
        sta CI
        lda GSRC+1
        sta CI+1
        jsr cellptr
        jsr cellval
        lda GDST
        sta CI
        lda GDST+1
        sta CI+1
        jsr cellptr
        jsr cellput
        inc GSRC
        bne .s1
        inc GSRC+1
.s1:    inc GDST
        bne .s2
        inc GDST+1
.s2:    lda GPC
        bne .s3
        dec GPC+1
.s3:    dec GPC
        bra .c
.mv:    lda GPWHO
        asl a
        tay
        lda GPNEXT
        sta GBASE,y
        lda GPNEXT+1
        sta GBASE+1,y
        clc
        lda GPNEXT
        adc GPN
        sta GPNEXT
        lda GPNEXT+1
        adc GPN+1
        sta GPNEXT+1
        jmp .again
.end:   lda GPNEXT
        sta GTOP
        lda GPNEXT+1
        sta GTOP+1
        rts
; every cell of grid IXL = FV (FT)
gridfillall:
        lda #0
        sta IXY
.r:     lda IXY
        cmp GNR
        bcs .o
        lda #0
        sta IXX
.c:     lda IXX
        cmp GNC
        bcs .nr
        jsr gridcell
        lda FV
        sta EXA
        lda FV+1
        sta EXA+1
        lda FT
        sta PTAG
        jsr storecell
        inc IXX
        bra .c
.nr:    inc IXY
        bra .r
.o:     rts
BITS8:  .byte 1, 2, 4, 8, 16, 32, 64, 128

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
GNC:    .byte 0
GNR:    .byte 0
GX1:    .byte 0
GY1:    .byte 0
GAREA:  .byte 0
GAX:    .word 0
GAY:    .word 0
GAW:    .byte 0
GAH:    .byte 0
GOC:    .byte 0
GOR:    .byte 0
GOB:    .word 0
GPN:    .word 0
GFX:    .word 0
GFY:    .word 0
GLINE:  .byte 0
GLIDX:  .byte 0
GG:     .byte 0
GK:     .byte 0
GV:     .word 0
GNEED:  .word 0
GPNEXT: .word 0
GPDONE: .byte 0
GPBEST: .word 0
GPWHO:  .byte 0
GSRC:   .word 0
GDST:   .word 0
GPC:    .word 0

; ---- EXT 68 NAMEV who variable (8 bytes) - Change Name to a text worked out (b1132, the IIgs's gcmore.s XtNameV): into one of
; 8 slots of its own (88-95, saved with the game), name numbers 504-511 (m65text.s: made if the game has no more than 504).
xtnamev:
        ldz #2
        jsr readwhoz
        ldz #6
        jsr tword
        sta T3
        stx T4
        jsr getvar              ; EXA, PTAG
        lda NAMEP+504*3         ; made?
        cmp #(TEXTS >> 16)
        lbne .done
        jsr whorec
        lbcs .done
        ldz #C_NAME+1           ; already one of 504-511: that one
        lda [WP],z
        cmp #1
        bne .new
        dez
        lda [WP],z
        cmp #$f8
        bcc .new
        and #7
        bra .k
.new:   lda NVNEXT
        inc NVNEXT
        and #7
.k:     sta NVK
        jsr valtextp            ; its text (a number: in figures)
        jsr slotptr
        ldz #0
        ldx #0
.c:     lda [TA32],z
        sta NVBUF,x
        beq .e
        inz
        inx
        cpx #46
        bcc .c
        lda #0
        sta NVBUF,x
.e:     stx NVLEN
        lda NVK
        clc
        adc #88
        jsr slotptr
        ldz #0
        lda NVLEN
        sta [TA32],z
        ldx #0
.w:     inz
        lda NVBUF,x
        sta [TA32],z
        beq .wd
        inx
        bra .w
.wd:    ldz #C_NAME
        lda NVK
        clc
        adc #$f8
        sta [WP],z
        sta T3
        inz
        lda #1
        sta [WP],z
        jsr wpisav
        bcc .done
        lda T3
        sta AVNAMEN
        lda #1
        sta AVNAMEN+1
.done:
        lda #<(OV+0)            ; the panel drawn again: the name shown now (b1132 - as Windows)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #29
        jsr ovcall
        lda #8
        jsr tpcadd
        jmp runtalk
NVNEXT: .byte 0
NVK:    .byte 0
NVLEN:  .byte 0
NVBUF:  .fill 48
