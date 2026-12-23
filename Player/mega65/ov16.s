; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 16 - lights (the IIgs's look.s ToggleLight / IsLight, floor.s
; BurnMinute / BurnLeft / LightNamed, ext.s XtLight). A light's Other: $F000, lit $0100, spent $0200, how far 1-7 (bits 0-3).
; The lights part: a count, then 8 bytes each (name, burn minutes - 0 never, ...). BNTAB: up to 64 lit lights' minutes left.
; b963. (The first overlay in the attic's second room - OVLS2.)
W_BURNTOUT = 90
W_NOFREEHAND = 134
H_BURNTOUT = 8
H_PUTOUT = 9
H_LIT = 10
T_STAY = 2
        jmp burnminute          ; +0 a game minute: lit lights burn down
        jmp xtlight             ; +3 EXT 38 LIGHT
        jmp togglelight         ; +6 Use on the light DROPREC (the map's beside, or carried): lit / put out

; ---- a game minute: every lit light with burn minutes burns a minute; at 0 it is spent - out for good ----
burnminute:
        lda #M_LIGHTS
        jsr part
        ldz #0
        lda [P32],z
        bne .go
        rts
.go:    jsr objs0
.l:     lda CNT
        ora CNT+1
        bne .one
        rts
.one:   ldz #6
        lda [Q32],z
        and #32
        bne .n
        jsr islit
        bcc .n
        jsr idxq                ; its number
        jsr lightnamed          ; burn minutes (0: never)
        bcc .n
        lda FZMIN
        ora FZMIN+1
        beq .n
        jsr burnleft
        bcc .n
        lda BNTAB+2,x           ; a minute less
        bne .d1
        dec BNTAB+3,x
.d1:    dec BNTAB+2,x
        lda BNTAB+2,x
        ora BNTAB+3,x
        bne .n
        ldz #11                 ; spent: out, and never a light again
        lda [Q32],z
        and #$fe
        ora #$02
        sta [Q32],z
        lda #H_BURNTOUT
        jsr histq
        ldz #6                  ; the Avatar's: "{0} has burnt out." and the grid again
        lda [Q32],z
        and #64
        beq .ev
        ldz #14
        lda [Q32],z
        inz
        and [Q32],z
        cmp #$ff
        bne .ev
        jsr nameq
        jsr newline
        lda #W_BURNTOUT
        ldx #0
        jsr format
        jsr gridagain
.ev:    jsr ownq                ; its own By Burnt Out (stay: the IIgs's)
        lda #T_STAY
        jsr objevqueue
        jsr drawview
.n:     jsr objs1
        lbra .l

; ---- Use on a light (look.s ToggleLight): lit - put out where it is; carried and out - held in a free hand first ("no
; free hand") ----
togglelight:
        ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        ldz #11
        lda [Q32],z
        and #1
        bne .flip               ; lit: put out where it is
        ldz #6
        lda [Q32],z
        and #64
        beq .flip               ; on the map: lit there
        ldz #7                  ; in a hand already
        lda [Q32],z
        and #$f0
        cmp #$a0
        beq .flip
        cmp #$b0
        beq .flip
        lda #$0a                ; a free hand: the right, else the left
        jsr handfree
        ldx #$a0
        bcs .hand
        lda #$0b
        jsr handfree
        ldx #$b0
        bcs .hand
        jsr newline
        lda #W_NOFREEHAND
        ldx #0
        jsr format
        jmp promptline
.hand:  stx T5
        ldx #3
.c2:    lda DROPREC,x
        sta Q32,x
        dex
        bpl .c2
        ldz #7                  ; worn in that hand: carried, out of any bag
        lda [Q32],z
        and #$0e
        ora T5
        sta [Q32],z
        ldz #6
        lda [Q32],z
        ora #64
        sta [Q32],z
        ldz #14
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
.flip:  ldz #11
        lda [Q32],z
        eor #1
        sta [Q32],z
        and #1
        beq .out
        lda #H_LIT
        bra .rec
.out:   lda #H_PUTOUT
.rec:   jsr histq
        jsr newline
        jsr gridagain
        jsr drawview
        jmp promptline
; carry set: the Avatar's hand slot A is free
handfree:
        asl a
        asl a
        asl a
        asl a
        sta T6
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .free
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #$f0
        cmp T6
        bne .n
        ldz #14
        lda [Q32],z
        inz
        and [Q32],z
        cmp #$ff
        bne .n
        clc
        rts
.n:     jsr objs1
        bra .l
.free:  sec
        rts

; ---- EXT 38 LIGHT which x y name do var minutesvar (14 bytes; ext.s XtLight): this object (which 0: SELFREC) or the thing at
; x, y named name - do 0 light it, 1 put it out, 2 switch, 3 burn it out, 4 make it fresh, 5 set its minutes left
; (minutesvar), 6 read its minutes left, 7 read lit (1 / 0), 8 read burnt out (1 / 0) - into var. (A variable's thing: name $FFFE - b1003.)
xtlight:
        ldz #2
        lda [TALKW],z
        bne .thing
        lda SELFREC+2
        ora SELFREC+3
        bne .self
        jmp .done
.self:  ldx #3
.s:     lda SELFREC,x
        sta Q32,x
        dex
        bpl .s
        lbra .got
.thing: ldz #3
        lda [TALKW],z
        sta LSX
        ldz #5
        lda [TALKW],z
        sta LSY
        ldz #7
        jsr tword
        sta LSNAME
        stx LSNAME+1
        cmp #$fe                ; $FFFE: the thing whose number the variable (x's word) holds - on this map, not carried
        bne .find
        cpx #$ff
        bne .find
        ldz #3
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA+1
        bmi .nv
        cmp OBJN+1
        bcc .vi
        bne .nv
        lda EXA
        cmp OBJN
        bcs .nv
.vi:    lda EXA                 ; OBJS + n x 16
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
        ldz #6
        lda [Q32],z
        and #32+64
        bne .nv
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        beq .got
.nv:    jmp .done
.find:  jsr findthing
        bcs .got
        jmp .done
.got:   ldz #11                 ; a light? ($Fxxx Other)
        lda [Q32],z
        and #$f0
        cmp #$f0
        beq .lt
        jmp .done
.lt:    ldz #10
        lda [Q32],z
        sta LSOTH
        inz
        lda [Q32],z
        sta LSOTH+1
        jsr idxq
        jsr lightnamed          ; FZMIN: its full time (0: never burns out)
        lda #0
        sta LSMIN
        sta LSMIN+1
        ldz #12                 ; minutesvar's value
        jsr tword
        sta T3
        stx T4
        and T4
        cmp #$ff
        beq .nm
        jsr getvar
        lda EXA
        sta LSMIN
        lda EXA+1
        sta LSMIN+1
.nm:    ldz #9
        lda [TALKW],z
        cmp #2                  ; switch: lit -> out, else lit
        bne .d0
        lda LSOTH+1
        and #1
        beq .on
        bra .off
.d0:    cmp #0
        bne .d1
.on:    lda LSOTH+1             ; light it (not a spent one)
        and #2
        lbne .put
        lda LSOTH+1
        ora #1
        sta LSOTH+1
        lbra .put
.d1:    cmp #1
        bne .d3
.off:   lda LSOTH+1
        and #$fe
        sta LSOTH+1
        lbra .put
.d3:    cmp #3
        bne .d4
        lda LSOTH+1             ; burnt out
        and #$fe
        ora #2
        sta LSOTH+1
        lbra .put
.d4:    cmp #4
        bne .d5
        lda LSOTH+1             ; fresh: can be lit, its full time
        and #$fd
        sta LSOTH+1
        jsr burnleft
        lbcc .put
        lda FZMIN
        sta BNTAB+2,x
        lda FZMIN+1
        sta BNTAB+3,x
        lbra .put
.d5:    cmp #5
        bne .rd
        jsr burnleft            ; its minutes left
        bcc .put
        lda LSMIN+1
        bpl .m
        lda #0
        sta LSMIN
        sta LSMIN+1
.m:     lda LSMIN
        sta BNTAB+2,x
        lda LSMIN+1
        sta BNTAB+3,x
        bra .put
.rd:    cmp #6                  ; reads
        bne .r7
        jsr burnleft
        lda FZMIN
        sta EXA
        lda FZMIN+1
        sta EXA+1
        bcc .rv
        lda BNTAB+2,x
        sta EXA
        lda BNTAB+3,x
        sta EXA+1
        bra .rv
.r7:    lda #0
        sta EXA
        sta EXA+1
        ldz #9
        lda [TALKW],z
        cmp #7
        bne .r8
        lda LSOTH+1
        and #1
        sta EXA
        bra .rv
.r8:    lda LSOTH+1
        lsr a
        and #1
        sta EXA
.rv:    ldz #10                 ; into var
        jsr tword
        sta T3
        stx T4
        and T4
        cmp #$ff
        beq .done
        jsr setvarnum
        bra .done
.put:   ldz #10
        lda LSOTH
        sta [Q32],z
        inz
        lda LSOTH+1
        sta [Q32],z
        jsr gridagain
        jsr drawview
.done:  lda #14
        jsr tpcadd
        jmp runtalk
; carry set: Q32 = the thing named LSNAME at LSX, LSY on this map (not gone, carried or inside)
findthing:
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #96
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp LSX
        bne .n
        ldz #2
        lda [Q32],z
        cmp LSY
        bne .n
        ldz #8
        lda [Q32],z
        cmp LSNAME
        bne .n
        inz
        lda [Q32],z
        cmp LSNAME+1
        beq .y
.n:     jsr objs1
        bra .l
.no:    clc
        rts
.y:     sec
        rts

; ---- helpers ----
; carry set: Q32 is a lit light (Other $Fxxx below $FFFC, bits 9-11 clear, lit)
islit:  ldz #11
        lda [Q32],z
        cmp #$ff
        bne .a
        ldz #10
        lda [Q32],z
        cmp #$fc
        bcs .no
        ldz #11
        lda [Q32],z
.a:     and #$f0
        cmp #$f0
        bne .no
        lda [Q32],z
        and #$0e
        bne .no
        lda [Q32],z
        and #1
        beq .no
        sec
        rts
.no:    clc
        rts
; FZIDX = Q32's number
idxq:   sec
        lda Q32
        sbc OBJS
        sta FZIDX
        lda Q32+1
        sbc OBJS+1
        sta FZIDX+1
        ldx #4
.dv:    lsr FZIDX+1
        ror FZIDX
        dex
        bne .dv
        rts
; carry set: Q32's name is a light with burn minutes in the lights part - FZMIN its burn minutes (0 otherwise)
lightnamed:
        lda #0
        sta FZMIN
        sta FZMIN+1
        lda #M_LIGHTS
        jsr part
        ldz #0
        lda [P32],z
        sta FZN
        clc
        lda P32
        adc #2
        sta P32
        bcc .l
        inc P32+1
        bne .l
        inc P32+2
.l:     lda FZN
        beq .no
        ldz #0
        lda [P32],z
        sta T5
        inz
        lda [P32],z
        sta T6
        ldz #8
        lda [Q32],z
        cmp T5
        bne .n
        inz
        lda [Q32],z
        cmp T6
        bne .n
        ldz #2
        lda [P32],z
        sta FZMIN
        inz
        lda [P32],z
        sta FZMIN+1
        sec
        rts
.n:     clc
        lda P32
        adc #8
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     dec FZN
        bra .l
.no:    clc
        rts
; X = the place in BNTAB of object FZIDX (object, minutes left); a new one gets FZMIN. Carry clear: no room.
burnleft:
        ldx #0
        ldy BNN
.l:     cpy #0
        beq .new
        lda BNTAB,x
        cmp FZIDX
        bne .n
        lda BNTAB+1,x
        cmp FZIDX+1
        beq .yes
.n:     inx
        inx
        inx
        inx
        dey
        bra .l
.new:   lda BNN
        cmp #64
        bcs .no
        lda FZIDX
        sta BNTAB,x
        lda FZIDX+1
        sta BNTAB+1,x
        lda FZMIN
        sta BNTAB+2,x
        lda FZMIN+1
        sta BNTAB+3,x
        inc BNN
.yes:   sec
        rts
.no:    clc
        rts
; history A for Q32 (its name)
histq:  sta HSK
        ldz #8
        lda [Q32],z
        sta HSA
        inz
        lda [Q32],z
        sta HSA+1
        lda #0
        sta HSB
        sta HSB+1
        jmp histrec
; FMTNAME = Q32's name
nameq:  ldz #8
        lda [Q32],z
        pha
        inz
        lda [Q32],z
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
; OEOBJ / OENAME = Q32 (for objevqueue)
ownq:   ldx #3
.c:     lda Q32,x
        sta OEOBJ,x
        dex
        bpl .c
        ldz #8
        lda [Q32],z
        sta OENAME
        inz
        lda [Q32],z
        sta OENAME+1
        rts
; the Carried Items grid again (overlay 8)
gridagain:
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jmp ovcall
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
objs1:  clc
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
LSX:    .byte 0
LSY:    .byte 0
LSNAME: .word 0
LSOTH:  .word 0
LSMIN:  .word 0
FZIDX:  .word 0
FZMIN:  .word 0
FZN:    .byte 0
BNN:    .byte 0
BNTAB:  .fill 64*4
