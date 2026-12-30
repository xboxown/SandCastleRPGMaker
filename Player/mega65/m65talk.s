; Sandcastle RPG Maker - MEGA65 Ultima 6 player: the talk / event code's interpreter (the IIgs's talk.s RunTalk, events.s EventOp):
; Engine/AppleIIgsTalk.cs's code at TALKP, TPC the place. (b915: the core - END, SAY, ASK and the typed reply, JUMP, SETV, IFV,
; the pages' TRIG / ITEM / HIT; the rest ported in the next builds - an op not ported yet ends the code.)
TALKW  = $d0                    ; TALKP + TPC ([TALKW],z)
M_VARS = 10

; the game's variables (GAME.DAT: how many, then their starting values) into VARS
varsinit:
        lda #M_VARS
        jsr part
        jsr countat
        sta T6
        stx T7
        jsr skip2
        jsr datainit            ; (bank 5: m65data.s)
        lda #0
        sta T3
        sta T4
.l:     lda T6
        ora T7
        beq .x
        jsr varptr
        ldz #0
        lda [P32],z
        sta [VP32],z
        ldz #1
        lda [P32],z
        sta [VP32],z
        jsr skip2
        inc T3
        bne .n
        inc T4
.n:     lda T6
        bne .d
        dec T7
.d:     dec T6
        jmp .l
.x:     lda #M_TEXTVARS         ; the variables that start as texts: "" (slot 0, kind 1 - texts.s ParseScript)
        jsr part
        jsr countat
        sta T6
        stx T7
        jsr skip2
.tl:    lda T6
        ora T7
        beq .tx
        ldz #0
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        lda #0
        sta EXA
        sta EXA+1
        lda #1
        sta PTAG
        jsr setvar
        jsr skip2
        lda T6
        bne .td
        dec T7
.td:    dec T6
        jmp .tl
.tx:    rts

; TALKW = TALKP + TPC
talkat: clc
        lda TALKP
        adc TPC
        sta TALKW
        lda TALKP+1
        adc TPC+1
        sta TALKW+1
        lda TALKP+2
        adc #0
        sta TALKW+2
        lda TALKP+3
        adc #0
        sta TALKW+3
        rts
; TPC + A
tpcadd: clc
        adc TPC
        sta TPC
        bcc .x
        inc TPC+1
.x:     rts
; A, X = the word at TALKW + Z
tword:  lda [TALKW],z
        pha
        inz
        lda [TALKW],z
        tax
        pla
        rts

runtalk:
        jsr talkat
        ldz #0
        lda [TALKW],z
        sta DBGOP               ; (test: the last op and place)
        ldx DBGN
        cpx #30
        bcs .nlog
        ora #$80                ; (ops logged with bit 7)
        sta DBGL,x
        inc DBGN
        and #$7f
.nlog:
        pha
        lda TPC
        sta DBGPC
        pla
        cmp #1
        bne .o2
        jmp t_say
.o2:    cmp #2
        bne .o3
        jmp t_ask
.o3:    cmp #3
        bne .o4
        ldz #1                  ; JUMP place
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.o4:    cmp #4
        bne .o5
        jmp t_setv
.o5:    cmp #5
        bne .o9
        jmp t_ifv
.o9:    cmp #9
        bne .o10
        ldz #1                  ; TRIG trigger, the next page
        lda [TALKW],z
        cmp CURTRIG
        beq .tok
        ldz #2
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.tok:   lda #4
        jsr tpcadd
        jmp runtalk
.o10:   cmp #10
        bne .o11
        jmp t_item
.o11:   cmp #29
        bne .o30
        jmp t_calc
.o30:   cmp #30
        bne .o16
        jmp t_ifx
.o16:   cmp #16
        bne .o27
        jmp t_wait
.o27:   cmp #27
        bne .o6
        jmp t_more
.o6:    cmp #6
        bne .o7
        lda #24                 ; PLAY u16 sound, u8 volume (overlay 24)
        jsr ovload
        jmp OV
.o7:    cmp #7
        bne .o48
        jmp t_map
.o48:   cmp #20
        bne .o21
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+0
.o21:   cmp #21
        bne .o12
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+3
.o12:   cmp #12
        bne .o13
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+6
.o13:   cmp #13
        bne .o48b
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+9
.o48b:  cmp #14
        bne .o15
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+12
.o15:   cmp #15
        bne .o18
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+15
.o18:   cmp #18
        bne .o17
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+18
.o17:   cmp #17
        bne .o48c
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+21
.o48c:  cmp #22
        bne .o23
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+24
.o23:   cmp #23
        bne .o24
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+27
.o24:   cmp #24
        bne .o25
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+30
.o25:   cmp #25
        bne .o26
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+33
.o26:   cmp #26
        bne .o32
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+36
.o32:   cmp #32
        bne .o48d
        lda #0                  ; (overlay 0)
        jsr ovload
        jmp OV+39
.o48d:  cmp #38
        bne .o39
        lda #1                  ; (overlay 1)
        jsr ovload
        jmp OV+0
.o39:   cmp #39
        bne .o48e
        lda #1
        jsr ovload
        jmp OV+3
.o48e:  cmp #40
        bne .o48f
        jmp t_pick
.o48f:  cmp #41                 ; INPUT, LIST (overlay 5)
        bne .o42
        lda #5
        jsr ovload
        jmp OV+0
.o42:   cmp #42
        bne .o43
        lda #5
        jsr ovload
        jmp OV+6
.o43:   cmp #43
        bne .o48g
        lda #5
        jsr ovload
        jmp OV+9
.o48g:  cmp #48
        bne .o11b
        jmp t_ext               ; EXT (m65ext.s)
.o11b:  cmp #33                 ; MUSIC, VOLUME, RESUME (overlay 24: +9, +12, +15)
        bcc .o11m
        cmp #36
        bcs .o11m
        pha
        lda #24
        jsr ovload
        pla
        cmp #34
        beq .o11v
        bcs .o11r
        jmp OV+9
.o11v:  jmp OV+12
.o11r:  jmp OV+15
.o11m:  cmp #36                 ; WEATHER (overlay 25 +9)
        bne .o11w
        lda #25
        jsr ovload
        jmp OV+9
.o11w:  cmp #37                 ; VEHICLE (overlay 26 +9)
        bne .o11v2
        lda #26
        jsr ovload
        jmp OV+9
.o11v2: cmp #44                 ; CTL
        bne .o11j
        jmp t_ctl
.o11j:  cmp #31                 ; HAGGLE (overlay 0)
        bne .o11h
        lda #0
        jsr ovload
        jmp OV+51
.o11h:  cmp #47                 ; XCHG (overlay 0)
        bne .o11i
        lda #0
        jsr ovload
        jmp OV+57
.o11i:  cmp #8                  ; PARTY (overlay 22)
        bne .o11g
        lda #22
        jsr ovload
        jmp OV+0
.o11g:  cmp #46                 ; FAC (overlay 21)
        bne .o11f
        lda #21
        jsr ovload
        jmp OV+0
.o11f:  cmp #28                 ; AIL (overlay 20)
        bne .o11e
        lda #20
        jsr ovload
        jmp OV+3
.o11e:  cmp #45                 ; ACT (overlay 19)
        bne .o11d
        lda #19
        jsr ovload
        jmp OV+0
.o11d:  cmp #19                 ; SCHED (overlay 13)
        bne .o11c
        lda #13
        jsr ovload
        jmp OV+33
.o11c:  cmp #11
        bne .end
        lda #1                  ; HIT: this page runs - its words on a new line
        sta EVHIT
        jsr newline
        lda #1
        jsr tpcadd
        jmp runtalk
.end:   cmp #0                  ; END; an op not ported yet: stepped over (opskip)
        bne .skp
        jmp endtalk
.skp:   jmp opskip

; the code is over: an event's - the queue goes on; a talk's - the prompt (talk.s EndTalk)
endtalk:
        lda EVRUN
        beq .talk
        jmp endevent
.talk:  lda #0
        sta MODE
        lda AVDEAD              ; (dead stays dead - b1073)
        beq .tk2
        lda QN                  ; (b1125: his death events first)
        bne .tk2
        lda #7
        sta MODE
.tk2:
        lda TSTALK              ; a talk's end: its box, its portrait gone (overlay 27)
        ora BOXON
        ora PORTDRAWN
        beq .tp
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #27
        jsr ovcall
.tp:    jmp promptline

; CTL n (2 bytes; cmds.s OpCtl): 1 Cinema Mode, 0 End Cinema Mode (no controls till then - or till the event's code ends),
; 2 Forbid Controls, 3 Allow Controls, 4 / 5 combat mode forbidden / allowed, 6 / 7 keys forbidden (only the arrows walk) /
; allowed
t_ctl:  ldz #1
        lda [TALKW],z
        cmp #2
        bcs .forbid
        sta CINON
        bra .o
.forbid:
        cmp #4
        bcs .more
        eor #3
        sta CTLOFF
        bra .o
.more:  cmp #6
        bcs .keys
        eor #5
        sta CBOFF
        beq .o
        lda #0                  ; forbidden: combat mode off now
        sta COMBATON
        bra .o
.keys:  eor #7
        sta KYOFF
.o:     lda #2
        jsr tpcadd
        jmp runtalk
CINON:  .byte 0
CTLOFF: .byte 0
CBOFF:  .byte 0
KYOFF:  .byte 0

; SAY u16 len, text, 0: the words in the text area
t_say:  jsr boxcheck            ; (Conversation Style's box)
        jsr talkat
        ldz #1
        jsr tword
        sta SAYLEN              ; (its own: the drawing uses the T's)
        stx SAYLEN+1
        clc                     ; the text: + 3
        lda TALKW
        adc #3
        sta TP32
        lda TALKW+1
        adc #0
        sta TP32+1
        lda TALKW+2
        adc #0
        sta TP32+2
        lda TALKW+3
        sta TP32+3
        lda #1
        sta SAYON
        lda #0
        sta SAYPG
        jsr saytext
        lda #0
        sta SAYON
        jsr newline             ; (talk.s SayFinish: each Show Text ends with a new line)
        clc                     ; on: 1 + 2 + len + 1
        lda TPC
        adc SAYLEN
        sta TPC
        lda TPC+1
        adc SAYLEN+1
        sta TPC+1
        lda #4
        jsr tpcadd
        jmp runtalk

; ASK u8 n, n x (u8 len, keyword, u16 place): "you say:" and the player types (MODE 2)
t_ask:  jsr boxcheck
        jsr talkat
        lda TPC
        sta ASKPC
        lda TPC+1
        sta ASKPC+1
        jsr listreplies         ; (Conversation Style: the replies as a list)
        lda #0
        jsr printsaid           ; you say:
        lda #0
        sta INLEN
        lda #2
        sta MODE
        rts

; Conversation Style's list: each reply's word, "1. name"..., a line each (at most 9)
listreplies:
        lda TSON
        beq .o
        lda TSANS
        beq .o
        ldz #1
        lda [TALKW],z
        cmp #10
        bcc .c
        lda #9
.c:     sta LRN
        lda #0
        sta LRI
        lda #2
        sta LRP
.l:     lda LRI
        cmp LRN
        bcs .o
        lda TXTCOL
        jsr setcolor
        lda LRI
        clc
        adc #'1'
        jsr drawch
        lda #'.'
        jsr drawch
        lda #' '
        jsr drawch
        ldz LRP
        lda [TALKW],z
        sta LRL
        inz
.w:     lda LRL
        beq .wd
        lda [TALKW],z
        phz
        jsr drawch
        plz
        inz
        dec LRL
        bra .w
.wd:    inz                     ; past its place
        inz
        stz LRP
        jsr newline
        inc LRI
        bra .l
.o:     rts
; the style's list first: a digit picks that reply (Both: only with nothing typed); list only: Enter the first, other letters
; nothing. Carry set: the key was taken (A 1: a reply picked - Submit)
listkey:
        ldx TSON
        beq .no
        ldx TSANS
        beq .no
        cmp #'1'
        bcc .nd
        cmp #'9'+1
        bcs .nd
        ldx INLEN
        bne .no
        sec
        sbc #'1'
        jsr picknth
        sec
        rts
.nd:    ldx TSANS
        cpx #1
        bne .no
        cmp #27
        beq .no
        cmp #13
        bne .took
        ldx INLEN
        bne .no
        lda #0
        jsr picknth
        sec
        rts
.took:  lda #0
        sec
        rts
.no:    clc
        rts
; A = a reply's number (0...): its word as if typed and written; A 1 (0: no such reply)
picknth:
        sta LRI
        lda ASKPC
        sta TPC
        lda ASKPC+1
        sta TPC+1
        jsr talkat
        ldz #1
        lda [TALKW],z
        cmp LRI
        beq .o
        bcc .o
        ldz #2
.f:     lda LRI
        beq .got
        lda [TALKW],z           ; past one: its length byte, its word, its place
        clc
        adc #3
        sta LRL
        tza
        clc
        adc LRL
        taz
        dec LRI
        bra .f
.got:   lda [TALKW],z
        cmp #30
        bcc .l
        lda #30
.l:     sta INLEN
        inz
        ldx #0
.cp:    cpx INLEN
        bcs .e
        lda [TALKW],z
        sta INBUF,x
        phz
        phx
        jsr drawch
        plx
        plz
        inz
        inx
        bra .cp
.e:     lda #1
        rts
.o:     lda #0
        rts
LRN:    .byte 0
LRI:    .byte 0
LRP:    .byte 0
LRL:    .byte 0

; SETV u16 variable, u8 op (0 set 1 add 2 subtract), i16 value
t_setv: jsr varaddr
        ldz #3
        lda [TALKW],z
        sta T5
        ldz #4
        jsr tword
        sta T3
        stx T4
        lda T5
        beq .set
        ldz #0
        cmp #1
        bne .sub
        clc
        lda [VP32],z
        adc T3
        sta T3
        inz
        lda [VP32],z
        adc T4
        sta T4
        jmp .set
.sub:   sec
        lda [VP32],z
        sbc T3
        sta T3
        inz
        lda [VP32],z
        sbc T4
        sta T4
.set:
        ldz #0
        lda T3
        sta [VP32],z
        inz
        lda T4
        sta [VP32],z
        lda #6
        jsr tpcadd
        jmp runtalk
; VP32 = the variable at TALKW + 1 (m65data.s)
varaddr:
        ldz #1
        jsr tword
        sta T3
        stx T4
        jmp varptr

; IFV u16 variable, u8 test (0 == 1 != 2 > 3 < 4 >= 5 <=), i16 value, u16 place if not (signed, as talk.s Compare)
t_ifv:  jsr varaddr
        ldz #3
        lda [TALKW],z
        sta T5                  ; the test
        ldz #4
        jsr tword
        sta T3
        stx T4                  ; the value
        ldz #0
        lda [VP32],z            ; the variable - the value (signed): CMPR 1 equal, 2 less, 0 more
        cmp T3
        bne .ne
        inz
        lda [VP32],z
        cmp T4
        bne .ne1
        lda #1
        bne .r
.ne1:   dez
.ne:    sec
        lda [VP32],z
        sbc T3
        inz
        lda [VP32],z
        sbc T4
        bvc .nv
        eor #$80
.nv:    bmi .less
        lda #0
        beq .r
.less:  lda #2
.r:     sta CMPR
        ldx T5
        beq .eq
        cpx #1
        beq .neq
        cpx #2
        beq .gt
        cpx #3
        beq .lt
        cpx #4
        beq .ge
        cmp #0                  ; <=
        bne .yes
        beq .no
.eq:    cmp #1
        beq .yes
        bne .no
.neq:   cmp #1
        bne .yes
        beq .no
.gt:    cmp #0
        beq .yes
        bne .no
.lt:    cmp #2
        beq .yes
        bne .no
.ge:    cmp #2
        bne .yes
.no:    ldz #6
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.yes:   lda #8
        jsr tpcadd
        jmp runtalk

; ITEM u16 name, u8 kind (0 carried, 1 not carried, 2 the thing dropped / picked up is it), u16 the next page
t_item: ldz #1
        jsr tword
        sta EVNAME
        stx EVNAME+1
        ldz #3
        lda [TALKW],z
        sta EVKIND
        cmp #2
        bne .car
        lda EVITEM
        cmp EVNAME
        bne .fail
        lda EVITEM+1
        cmp EVNAME+1
        bne .fail
        beq .pass
.car:   jsr hasitem             ; carry: carried
        lda #0
        rol a
        eor EVKIND
        bne .pass
.fail:  ldz #4
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.pass:  lda #6
        jsr tpcadd
        jmp runtalk

; carry set: the Avatar carries a thing named EVNAME (flags: carried 64, not gone 32 - in the pack or a bag carried)
hasitem:
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #8
        lda [Q32],z
        cmp EVNAME
        bne .n
        inz
        lda [Q32],z
        cmp EVNAME+1
        bne .n
        ldz #6
        lda [Q32],z
        and #$60
        cmp #$40
        bne .n
        sec
        rts
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda CNT
        bne .d1
        dec CNT+1
.d1:    dec CNT
        jmp .l
.no:    clc
        rts

; CALC u16 variable, a formula: the variable = its value
t_calc: ldz #1
        jsr tword
        sta CALCV
        stx CALCV+1
        ldz #3
        jsr evalexpr
        bcs .ok
        jmp endtalk
.ok:    stz T0
        lda CALCV
        sta T3
        lda CALCV+1
        sta T4
        lda EXV
        sta EXA
        lda EXV+1
        sta EXA+1
        lda PTAG                ; a text now, or a text before: overlay 4 (its own slot)
        sta NEWTAG
        cmp #1
        beq .tx
        lda EXA
        pha
        lda EXA+1
        pha
        jsr getvar
        pla
        sta EXA+1
        pla
        sta EXA
        lda PTAG
        ldx NEWTAG
        stx PTAG
        cmp #1
        beq .tx
        jsr setvar
        bra .stored
.tx:    ldx #9
        jsr txcall
.stored:
        lda T0
        jsr tpcadd
        jmp runtalk

; IFX a formula, u16 the place if it is 0 (false): on if true
t_ifx:  ldz #1
        jsr evalexpr
        bcs .ok
        jmp endtalk
.ok:    lda PTAG                ; a text: true if not empty (overlay 4)
        cmp #1
        bne .num
        stz T0
        lda EXV
        sta EXA
        lda EXV+1
        sta EXA+1
        ldx #1
        stx PTAG
        lda #0
        ldx #12
        jsr txcall
        ldz T0
        cmp #0
        bne .t
        beq .f
.num:   lda EXV
        ora EXV+1
        bne .t
.f:
        jsr tword
        sta TPC
        stx TPC+1
        jmp runtalk
.t:     inz
        inz
        stz T0
        lda T0
        jsr tpcadd
        jmp runtalk

; WAIT u16 ticks (60 a second)
t_wait: ldz #1
        jsr tword
        sta T5
        stx T6
.l:     lda T5
        ora T6
        beq .x
        ldx #0                  ; ~1/60 s
        ldy #0
.w:     dex
        bne .w
        dey
        cpy #180
        bne .w
        lda T5
        bne .d
        dec T6
.d:     dec T5
        jmp .l
.x:     lda #3
        jsr tpcadd
        jmp runtalk

; MORE: a key goes on, Escape ends (a book's next page)
t_more: jsr waitkey
        cmp #27
        bne .on
        jmp endtalk
.on:    lda #1
        jsr tpcadd
        jmp runtalk

; MAP u16 map ($FFFF this one), u16 x, u16 y ($FFFF the map's start): Change Map - this map now (the others: the maps' port)
t_map:  ldz #1                  ; MAP u16 map, u16 x, u16 y (talk.s TalkMap; m65maps.s)
        jsr tword
        sta GOMAP
        stx GOMAP+1
        ldz #3
        jsr tword
        sta GOX
        stx GOX+1
        ldz #5
        jsr tword
        sta GOY
        stx GOY+1
        lda #7
        jsr tpcadd
        lda GOMAP+1
        cmp #$ff
        beq .same
        lda GOMAP
        cmp CURMAP
        beq .same
        jsr changemap           ; another map: what comes after doesn't run (as Windows)
        jsr drawview
        jsr newmapevents
        jmp endtalk
.same:  jsr changemap
        jsr drawview
        jmp runtalk

; PICK u16 variable, u8 n, n letters: the prompt; the player presses 1-n or an answer's first letter (MODE 16, levels.s
; OpPick / PickKey) - the variable = its number
t_pick: ldz #1
        jsr tword
        sta PKVAR
        stx PKVAR+1
        ldz #3
        lda [TALKW],z
        sta PKN
        clc                     ; the code after: 4 + n
        adc #4
        sta PKPC
        lda TPC
        sta PKAT                ; (the letters: TPC + 4)
        lda TPC+1
        sta PKAT+1
        lda TXTCOL
        jsr setcolor
        lda #'>'
        jsr drawch
        lda #16
        sta MODE
        rts

pickkey:
        sta PKCH
        cmp #'1'
        bcc .let
        sec
        sbc #'0'
        cmp PKN
        beq .num
        bcs .let
.num:   sta PKNUM
        bra .got
.let:   lda PKCH                ; a letter: its first letter (either case - PETSCII's shifted letters too)
        and #$7f
        cmp #'a'
        bcc .u
        cmp #'z'+1
        bcs .u
        and #$df
.u:     sta T4
        lda PKAT
        sta TPC
        lda PKAT+1
        sta TPC+1
        jsr talkat
        ldx #0
        ldz #4
.l:     cpx PKN
        bcs .o
        lda [TALKW],z
        cmp T4
        beq .hit
        inz
        inx
        bra .l
.hit:   inx
        stx PKNUM
.got:   lda PKCH                ; the key shown
        jsr drawch
        jsr newline
        lda PKVAR               ; the variable = its number
        sta T3
        lda PKVAR+1
        sta T4
        lda PKNUM
        sta EXA
        lda #0
        sta EXA+1
        jsr setvarnum
        lda #3
        sta MODE
        lda PKAT
        sta TPC
        lda PKAT+1
        sta TPC+1
        lda PKPC
        jsr tpcadd
        jmp runtalk
.o:     rts

PKVAR:  .word 0
PKN:    .byte 0
PKPC:   .byte 0
PKAT:   .word 0
PKCH:   .byte 0
PKNUM:  .byte 0

; ---- the player's typed reply (MODE 2, talk.s TalkKey / Submit) ----
talkkey:
        jsr listkey             ; Conversation Style's list first
        bcc .k0
        cmp #0
        beq .kx
        jmp submit
.kx:    rts
.k0:    cmp #27                 ; Escape: the talk over
        bne .k1
        jsr newline
        jmp endtalk
.k1:    cmp #13
        bne .k2
        jmp submit
.k2:    cmp #20                 ; (the MEGA65's delete: 20, or 8)
        beq .del
        cmp #8
        beq .del
        cmp #32
        bcc .x
        cmp #128
        bcs .x
        ldx INLEN
        cpx #30
        bcs .x
        cmp #'A'                ; lower case, as the keywords (PETSCII letters: A-Z 65-90 / 193-218)
        bcc .st
        cmp #'Z'+1
        bcs .st
        ora #$20
.st:    sta INBUF,x
        inc INLEN
        pha
        lda TXTCOL
        jsr setcolor
        pla
        jmp drawch
.del:   lda INLEN               ; (the letter taken back: the pen stays - the IIgs redraws; this waits for its port)
        beq .x
        dec INLEN
.x:     rts

submit: jsr newline
        lda INLEN
        bne .typed
        ldx #2                  ; nothing typed: "bye"
.b:     lda byeword,x
        sta INBUF,x
        dex
        bpl .b
        lda #3
        sta INLEN
.typed: lda ASKPC
        sta TPC
        lda ASKPC+1
        sta TPC+1
        jsr talkat
        ldz #1
        lda [TALKW],z
        sta CNTR                ; how many replies
        lda #2
        sta RPOS                ; the first reply (from the op)
.r:     lda CNTR
        bne .one
        jmp .none
.one:   ldz RPOS
        lda [TALKW],z
        sta RLEN                ; its word's length
        cmp #4                  ; letters to match: at most 4
        bcc .m
        lda #4
.m:     sta RM
        cmp #0
        beq .skip
        cmp INLEN
        beq .cmp
        bcs .skip               ; typed shorter than that
.cmp:   ldx #0
        lda RPOS
        clc
        adc #1
        taz
.c:     lda [TALKW],z
        cmp INBUF,x
        bne .skip
        inz
        inx
        cpx RM
        bne .c
        lda RPOS                ; picked: its place (after the word)
        clc
        adc #1
        adc RLEN
        taz
        jsr tword
        sta TPC
        stx TPC+1
        lda #3
        sta MODE
        jmp runtalk
.skip:  lda RPOS                ; the next reply: length byte + word + place
        clc
        adc RLEN
        adc #3
        sta RPOS
        dec CNTR
        jmp .r
.none:  lda INLEN               ; no reply: "bye" ends the talk, anything else "cannot help"
        cmp #3
        bne .help
        ldx #2
.nb:    lda INBUF,x
        cmp byeword,x
        bne .help
        dex
        bpl .nb
        jmp endtalk
.help:  lda #2
        jsr printsaid
        jsr newline
        lda #0
        jsr printsaid
        lda #0
        sta INLEN
        rts

byeword: .text "bye"
TALKP:  .fill 4
TPC:    .word 0
ASKPC:  .word 0
INLEN:  .byte 0
INBUF:  .fill 32
CNTR:   .byte 0
RPOS:   .byte 0
RLEN:   .byte 0
RM:     .byte 0
CMPR:   .byte 0
SAYON:  .byte 0
SAYPG:  .byte 0
EVITEM: .word $ffff
EVNAME: .word 0
EVKIND: .byte 0
CALCV:  .word 0
NEWTAG: .byte 0
SAYLEN: .word 0
DBGOP:  .byte 0
DBGPC:  .byte 0

; an op not ported yet: stepped over by its length (Engine/AppleIIgsTalk.cs's layouts), the code goes on
opskip: ldz #0
        lda [TALKW],z
        cmp #49
        bcs .end
        tax
        lda OPLEN,x
        bne .go
        cpx #31                 ; HAGGLE: 14 + 5 C strings
        bne .v34
        ldz #14
        ldx #5
.s:     lda [TALKW],z
        inz
        cmp #0
        bne .s
        dex
        bne .s
        tza
        bra .go
.v34:   cpx #34                 ; VOLUME: two formulas
        bne .v36
        ldz #1
        jsr skipexpr
        jsr skipexpr
        tza
        bra .go
.v36:   cpx #36                 ; WEATHER: 6 if its strength is 0 (a variable's), else 4
        bne .v37
        ldz #2
        lda [TALKW],z
        bne .w4
        lda #6
        bra .go
.w4:    lda #4
        bra .go
.v37:   cpx #37                 ; VEHICLE: 4 (sub 2: + a formula)
        bne .end
        ldz #1
        lda [TALKW],z
        cmp #2
        bne .w4
        ldz #4
        jsr skipexpr
        tza
.go:    jsr tpcadd
        jmp runtalk
.end:   jmp endtalk
; 0-48: 0 = worked out above (or ported)
OPLEN:  .byte 1, 0, 0, 0, 0, 0, 4, 7, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 7, 0, 1, 0, 0
        .byte 0, 0, 0, 0, 0, 0, 2, 12, 12, 7, 0
