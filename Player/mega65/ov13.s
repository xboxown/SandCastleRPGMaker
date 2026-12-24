; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 13 - the world changed by events (the IIgs's ext.s): EXT 63 TILE
; (Change Tile), 7 BEHAV (Change Behavior), 43 PORTRAIT (Change Portrait). b955.
S_ACT  = 50
S_TX   = 52
S_TY   = 54
S_KEY  = 56
C_BEHAV = 44
        jmp xttile              ; +0 EXT 63
        jmp xtbehav             ; +3 EXT 7
        jmp xtportrait          ; +6 EXT 43
        jmp xtrunhere           ; +9 EXT 61
        jmp xtverb              ; +12 EXT 58
        jmp xttakec             ; +15 EXT 5
        jmp xtcharges           ; +18 EXT 25
        jmp xtaskdir            ; +21 EXT 57 ASKDIR
        jmp askdirkey           ; +24 a key while it waits (MODE 22)
        jmp xtmovef             ; +27 EXT 64 MOVEF
        jmp xtcombine           ; +30 EXT 33 COMBINE
        jmp t_sched             ; +33 op 19 SCHED
        jmp xtcave              ; +36 EXT 53 CAVE
        jmp xtwind              ; +39 EXT 59 WIND
        jmp xtkeys              ; +42 EXT 41 KEYS
        jmp xtstyle             ; +45 EXT 44 STYLE

; EXT 44 STYLE on answers mark portrait words (5 bytes) keycolour bx by bw bh boxcolour boxpicture textcolour (8 words): 23
; bytes (talkstyle.s XtStyleCmd); the colours a slot (bit 15) as the IIgs palette's (COLTAB)
xtstyle:
        ldz #2
        ldx #0
.b:     lda [TALKW],z
        sta TSON,x
        inz
        inx
        cpx #21
        bne .b
        ldx #0                  ; the colours: TSKEY, TSBCOL, TSTCOL (and the box's place words untouched)
.c:     lda STCOLS,x
        tay
        lda TSON+1,y
        cmp #$ff
        beq .cn
        and #$80
        beq .cn
        lda TSON,y              ; a slot
        and #63
        phx
        tax
        lda COLTAB,x
        plx
        sta TSON,y
        lda #0
        sta TSON+1,y
.cn:    inx
        cpx #3
        bne .c
        lda #23
        jsr tpcadd
        jmp runtalk
STCOLS: .byte 5, 15, 19         ; (TSKEY, TSBCOL, TSTCOL: their places from TSON)

; EXT 41 KEYS mode action arg swap (7 bytes; actkeys.s XtKeysCmd): mode 0 Set Key (arg: the key), 1 Ask For Key (the next key
; pressed; the Cancel key: no change), 2 Get Key Name (arg: the variable), 3 Reset Keys (action 255: every key)
xtkeys: ldz #2
        lda [TALKW],z
        sta AKMODE
        inz
        lda [TALKW],z
        sta AKACT
        inz
        jsr tword
        sta AKARG
        stx AKARG+1
        ldz #6
        lda [TALKW],z
        sta AKSWAP
        lda AKMODE
        bne .nset
        lda AKARG               ; Set Key: the IIgs's key code (as compiled) as the MEGA65's
        ldx #0
.cv:    cmp KCIIGS,x
        beq .cvh
        inx
        cpx #5
        bne .cv
        cmp #'A'
        bcc .set
        cmp #'Z'+1
        bcs .set
        ora #$20
        sta AKARG
        bra .set
.cvh:   lda KCM65,x
        sta AKARG
        bra .set
.nset:  cmp #1
        beq .ask
        cmp #2
        bne .rst
        jmp .name
.rst:   lda AKACT               ; Reset Keys
        cmp #255
        bne .one
        ldx #0
        lda #0
.z:     sta ACTOVER,x
        inx
        cpx #ACTN
        bne .z
        jsr keyseff
        jmp .done
.one:   tax
        lda ACTMAKER,x
        sta AKARG
        lda #1
        sta AKSWAP
.set:   jsr setact
        jmp .done
.ask:   jsr newline
        lda #W_PRESSKEY
        ldx #0
        jsr printsaid
.w:     lda $d610               ; the next key pressed (the MEGA65's key queue)
        beq .w
        sta T5
        sta $d610
        jsr newline
        lda T5
        cmp #'A'
        bcc .k
        cmp #'Z'+1
        bcs .k
        ora #$20
.k:     sta AKARG
        lda AKACT
        cmp #ACTN-1             ; (Cancel's own key: set as it is)
        beq .set
        lda AKARG
        cmp ACTKEY+ACTN-1
        beq .done               ; Cancel: no change
        bra .set
.name:  ldx AKACT               ; its name into the variable (a text)
        lda ACTKEY,x
        jsr keyname
        ldx #0                  ; (into the core's FMTBUF: overlay 4 takes this window)
.cp:    lda AKNAME,x
        sta FMTBUF,x
        beq .cpd
        inx
        bra .cp
.cpd:   lda #<FMTBUF
        sta FP32
        lda #>FMTBUF
        sta FP32+1
        lda #0
        sta FP32+2
        sta FP32+3
        ldx #45                 ; overlay 4: a text for the moment (EXA, PTAG 1)
        jsr txcall
        lda AKARG
        sta T3
        lda AKARG+1
        sta T4
        ldx #9                  ; stored in the variable
        jsr txcall
.done:  lda #7
        jsr tpcadd
        jmp runtalk

; action AKACT gets key AKARG: another action holding it takes the old key (AKSWAP 1) or nothing changes (0)
setact: ldx AKACT
        cpx #ACTN
        bcs .o
        lda ACTKEY,x
        sta AKOLD
        cmp AKARG
        beq .o
        ldx #0
.l:     cpx AKACT
        beq .n
        lda ACTKEY,x
        cmp AKARG
        bne .n
        lda AKSWAP
        beq .o
        lda AKOLD
        sta ACTOVER,x
.n:     inx
        cpx #ACTN
        bne .l
        ldx AKACT
        lda AKARG
        sta ACTOVER,x
        jsr keyseff
.o:     rts

; A = a key: its name in AKNAME, as Windows' ("T", "Up Arrow", "Escape" ...)
keyname:
        sta T5
        ldx #0
.l:     lda KNTAB,x
        beq .plain
        cmp T5
        beq .f
        inx
        inx
        inx
        bra .l
.f:     lda KNTAB+1,x
        sta TP32
        lda KNTAB+2,x
        sta TP32+1
        ldy #0
.c:     lda (TP32),y
        sta AKNAME,y
        beq .cd
        iny
        bra .c
.cd:    rts
.plain: ldy #0
        lda T5
        cmp #' '
        bcs .p
        ldx #0                  ; a Ctrl key
.cl:    lda KNCTRL,x
        beq .cl2
        sta AKNAME,y
        iny
        inx
        bra .cl
.cl2:   lda T5
        ora #$40
.p:     cmp #'a'
        bcc .u
        cmp #'z'+1
        bcs .u
        and #$df
.u:     sta AKNAME,y
        lda #0
        sta AKNAME+1,y
        rts
KCIIGS: .byte $0b,$0a,$08,$15,$7f   ; (up, down, left, right, delete)
KCM65:  .byte 145,17,157,29,20
AKMODE: .byte 0
AKACT:  .byte 0
AKARG:  .word 0
AKSWAP: .byte 0
AKOLD:  .byte 0
AKNAME: .fill 24
KNCTRL: .text "Ctrl+"
        .byte 0
KNTAB:  .byte 145
        .word KNUP
        .byte 17
        .word KNDOWN
        .byte 157
        .word KNLEFT
        .byte 29
        .word KNRIGHT
        .byte 27
        .word KNESC
        .byte 13
        .word KNENTER
        .byte 32
        .word KNSPACE
        .byte 9
        .word KNTAB2
        .byte 20
        .word KNBACK
        .byte 0
KNUP:   .text "Up Arrow"
        .byte 0
KNDOWN: .text "Down Arrow"
        .byte 0
KNLEFT: .text "Left Arrow"
        .byte 0
KNRIGHT: .text "Right Arrow"
        .byte 0
KNESC:  .text "Escape"
        .byte 0
KNENTER: .text "Enter"
        .byte 0
KNSPACE: .text "Space"
        .byte 0
KNTAB2: .text "Tab"
        .byte 0
KNBACK: .text "Backspace"
        .byte 0

; EXT 53 CAVE who skip (8 bytes; ext.s XtCave): Enter Cave - the SAY after it (skip: its length) left out when who (not the
; Avatar) isn't in the party or is dead, then the MAP after that. Solo mode: "Not in solo mode."; aboard a ship or a balloon:
; no further; on a horse: off it first (b1045).
xtcave: lda SOLOCTL             ; "Not in solo mode." and no further (overlay 30)
        beq .cv
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
        jmp endtalk
.cv:    lda RIDEON              ; riding (b1045 - ride.s): a ship or a balloon - no further; a horse - off it first (it stays
        beq .cw                 ; outside)
        lda RIDEKIND
        bne .no
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #39
        jsr ovcall
        lda RIDEON
        beq .cw
.no:    jmp endtalk
.cw:    jsr readwho2
        ldz #6
        jsr tword
        sta CVSKIP
        lda JMAP
        and JMAP+1
        cmp #$ff
        beq .say                ; the words alone, or the Avatar's
        ldx #3                  ; a member, alive?
.p:     lda PARTYP,x
        sta FP32,x
        dex
        bpl .p
        ldx PARTYN
        beq .skip
.l:     ldz #58
        lda [FP32],z
        cmp JMAP
        bne .n
        ldz #60
        lda [FP32],z
        cmp JIDX
        bne .n
        ldz #6
        lda [FP32],z
        and #4
        beq .say
        bra .skip
.n:     clc
        lda FP32
        adc #64
        sta FP32
        bcc .c
        inc FP32+1
.c:     dex
        bne .l
.skip:  lda #8
        clc
        adc CVSKIP
        jsr tpcadd
        jmp runtalk
.say:   lda #8
        jsr tpcadd
        jmp runtalk
CVSKIP: .byte 0

; EXT 59 WIND dir hours (5 bytes): Set Wind - this wind (0-7 N..NW, 8 calm; $FF its own again) for so many game hours (kept:
; the HUD's wind comes with the weather's port)
xtwind: ldz #2
        lda [TALKW],z
        sta WINDDIR
        ldz #3
        jsr tword
        sta WINDHRS
        stx WINDHRS+1
        lda #5
        jsr tpcadd
        jmp runtalk

; SCHED who activity (6 bytes; cmds.s OpSched): a map's character (not the Avatar) now does that activity where it stands
; (its schedule's key 0: kept till the next period); $FF: its schedule's activity for now (overlay 12)
t_sched:
        jsr readwho
        ldz #5
        lda [TALKW],z
        sta BHACT
        jsr whorec
        bcs .skip
        jsr wpisav
        bcs .skip
        lda BHACT
        cmp #$ff
        bne .act
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #12
        jsr ovcall
        bra .skip
.act:   ldz #S_ACT
        sta [WP],z
        ldz #0                  ; right where it is
        lda [WP],z
        ldz #S_TX
        sta [WP],z
        ldz #2
        lda [WP],z
        ldz #S_TY
        sta [WP],z
        ldz #S_KEY
        lda #0
        sta [WP],z
        ldz #C_BEHAV
        lda #2
        sta [WP],z
.skip:  lda #6
        jsr tpcadd
        jmp runtalk

; carry set: Q32 = the thing at TALKW + 2.. (x y name - ext.s XtThing / AoFind): on this map at x, y with that name, or
; ($FFFD) this object - the one whose own event runs. (A variable's thing, $FFFE: with Find Thing's port.)
xtthing:
        ldz #2
        lda [TALKW],z
        sta THX
        ldz #4
        lda [TALKW],z
        sta THY
        ldz #6
        jsr tword
        sta THN
        stx THN+1
        cpx #$ff
        bne .any
        cmp #$fd
        bne .any
        lda SELFREC+2           ; this object, if it is on this map
        ora SELFREC+3
        beq .no
        ldx #3
.s:     lda SELFREC,x
        sta Q32,x
        dex
        bpl .s
        jsr onmapq
        rts
.any:   jsr objfirst
.l:     lda CNT
        ora CNT+1
        beq .no
        jsr onmapq
        bcc .n
        ldz #0
        lda [Q32],z
        cmp THX
        bne .n
        ldz #2
        lda [Q32],z
        cmp THY
        bne .n
        ldz #8
        lda [Q32],z
        cmp THN
        bne .n
        inz
        lda [Q32],z
        cmp THN+1
        bne .n
        sec
        rts
.n:     jsr objnext
        bra .l
.no:    clc
        rts
; carry set: Q32 is on this map (not gone, carried or inside)
onmapq: ldz #6
        lda [Q32],z
        and #96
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

; EXT 64 MOVEF x y name xvar yvar free (13 bytes; ext.s XtMoveF): the thing moved to the place in the two variables - free 1:
; only if nothing solid, no one and no ground nobody can walk on is there (nor the Avatar)
xtmovef:
        jsr xtthing
        lbcc .done
        ldz #8
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA
        sta MVX
        ldz #10
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA
        sta MVY
        lda MAPW+1              ; on the map
        bne .wx
        lda MVX
        cmp MAPW
        lbcs .done
.wx:    lda MAPH+1
        bne .wy
        lda MVY
        cmp MAPH
        lbcs .done
.wy:    ldz #12
        lda [TALKW],z
        beq .go
        lda MVX                 ; free: not the Avatar's, nothing solid / no one, ground one can walk on
        cmp PX
        bne .oc
        lda MVY
        cmp PY
        lbeq .done
.oc:    ldx #3
.k:     lda Q32,x
        sta MVQ,x
        dex
        bpl .k
        lda MVX
        sta NX
        lda MVY
        sta NY
        jsr solidat
        bcs .done
        lda MVX
        sta MX
        lda MVY
        sta MY
        lda #0
        sta MX+1
        sta MY+1
        jsr cellat
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta P32
        lda TFLAGS+1
        adc T4
        sta P32+1
        lda TFLAGS+2
        adc #0
        sta P32+2
        lda TFLAGS+3
        sta P32+3
        ldz #0
        lda [P32],z
        and #1
        beq .done
        ldx #3
.r:     lda MVQ,x
        sta Q32,x
        dex
        bpl .r
.go:    ldz #0
        lda MVX
        sta [Q32],z
        ldz #2
        lda MVY
        sta [Q32],z
        jsr drawview
        lda #1                  ; (moved: worked)
        sta LASTOK
        jmp .done2
.done:  lda #0                  ; not moved: failed
        sta LASTOK
.done2: lda #13
        jsr tpcadd
        jmp runtalk

; EXT 33 COMBINE who name1 n1 name2 n2 made(name sprite icon flags other) n3 missing (28 bytes; ext.s XtCombine): the one has
; n1 of the first and n2 of the second (anywhere they carry them; the same thing: n1 + n2) - used up, and n3 (at most 8) of
; the made thing theirs; else the missing line ($FFFF none) said and nothing happens
xtcombine:
        jsr readwho2
        jsr tcowner             ; TCOWN: their owner code
        ldx #0
        ldz #6
.r:     lda [TALKW],z
        sta CBW,x
        inz
        inx
        cpx #22
        bne .r
        lda CBW+0               ; enough of each?
        ldx CBW+1
        jsr cbcount
        sta CBH1
        lda CBW+4
        ldx CBW+5
        jsr cbcount
        sta CBH2
        lda CBW+0
        cmp CBW+4
        bne .two
        lda CBW+1
        cmp CBW+5
        bne .two
        clc                     ; the same thing: n1 + n2
        lda CBW+2
        adc CBW+6
        cmp CBH1
        beq .ok
        bcc .ok
        lbra .miss
.two:   lda CBH1
        cmp CBW+2
        lbcc .miss
        lda CBH2
        cmp CBW+6
        lbcc .miss
.ok:    lda CBW+2               ; used up
        sta RGLEFT2
        lda CBW+0
        ldx CBW+1
        jsr cbtake
        lda CBW+6
        sta RGLEFT2
        lda CBW+4
        ldx CBW+5
        jsr cbtake
        lda CBW+18              ; the made thing: n3 of it theirs (spare slots)
        cmp #9
        bcc .g
        lda #8
.g:     sta CBN3
        lbeq .done
        jsr objfirst
.s:     lda CNT
        ora CNT+1
        lbeq .done
        ldz #6                  ; a spare: gone, no name
        lda [Q32],z
        and #32
        lbeq .sn
        ldz #8
        lda [Q32],z
        inz
        and [Q32],z
        cmp #$ff
        bne .sn
        lda #$ff                ; carried: x, y $FFFF
        ldz #0
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        sta [Q32],z
        ldx #0                  ; sprite (+4) <- CBW+10, icon (+12) <- +12, flags (+6) <- +14, name (+8) <- +8, other (+10) <- +16
        ldz #4
        lda CBW+10
        sta [Q32],z
        inz
        lda CBW+11
        sta [Q32],z
        inz
        lda CBW+14
        and #$ff-32
        ora #64
        sta [Q32],z
        inz
        lda CBW+15
        and #$0e
        sta [Q32],z
        inz
        lda CBW+8
        sta [Q32],z
        inz
        lda CBW+9
        sta [Q32],z
        inz
        lda CBW+16
        sta [Q32],z
        inz
        lda CBW+17
        sta [Q32],z
        inz
        lda CBW+12
        sta [Q32],z
        inz
        lda CBW+13
        sta [Q32],z
        inz
        lda TCOWN
        sta [Q32],z
        inz
        lda TCOWN+1
        sta [Q32],z
        dec CBN3
        beq .done
.sn:    jsr objnext
        lbra .s
.miss:  lda CBW+20              ; what is missing: said
        and CBW+21
        cmp #$ff
        beq .end
        lda CBW+20
        ldx CBW+21
        ldy #1
        jsr strof
        ldx #3
.f:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .f
        lda #118                ; ({0})
        ldx #0
        jsr format
        bra .end
.done:  lda #<(OV+6)            ; the grid again (overlay 8)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jsr ovcall
.end:   lda #28
        jsr tpcadd
        jmp runtalk
; A = how many things named A (low) X (high) TCOWN carries (in their bags too)
cbcount:
        sta TCNAME
        stx TCNAME+1
        lda #0
        sta CBC
        jsr objfirst
.l:     lda CNT
        ora CNT+1
        beq .d
        jsr namedq
        bcc .n
        jsr topholder
        bcc .n
        inc CBC
.n:     jsr objnext
        bra .l
.d:     lda CBC
        rts
; RGLEFT2 things named A / X that TCOWN carries: gone
cbtake: sta TCNAME
        stx TCNAME+1
        jsr objfirst
.l:     lda RGLEFT2
        beq .d
        lda CNT
        ora CNT+1
        beq .d
        jsr namedq
        bcc .n
        jsr topholder
        bcc .n
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
        dec RGLEFT2
.n:     jsr objnext
        bra .l
.d:     rts
; carry set: Q32 (not gone) is named TCNAME
namedq: ldz #6
        lda [Q32],z
        and #32
        bne .no
        ldz #8
        lda [Q32],z
        cmp TCNAME
        bne .no
        inz
        lda [Q32],z
        cmp TCNAME+1
        bne .no
        sec
        rts
.no:    clc
        rts
TKQ:    .fill 4
TKC:    .word 0
THX:    .byte 0
THY:    .byte 0
THN:    .word 0
MVX:    .byte 0
MVY:    .byte 0
MVQ:    .fill 4
CBW:    .fill 22
CBH1:   .byte 0
CBH2:   .byte 0
CBN3:   .byte 0
CBC:    .byte 0
RGLEFT2: .byte 0

; EXT 57 ASKDIR xvar yvar dirvar thingvar need (11 bytes; cmds2.s XtAskDir): the event waits for a cursor key (Escape: on,
; nothing set) - the square that way from the party into xvar, yvar; the direction's word into dirvar (a text); the thing
; there's handle (its number, -1 none) into thingvar ($FFFF none). ("Last command succeeded" with its port.)
xtaskdir:
        lda #1                  ; (worked unless Escape, or a thing needed and none there)
        sta LASTOK
        ldx #0
        ldz #2
.r:     lda [TALKW],z
        sta ADVARS,x
        inz
        inx
        cpx #8
        bne .r
        clc
        ldz #10                 ; (need: a thing there)
        lda [TALKW],z
        sta ADNEED
        clc
        lda TPC
        adc #11
        sta ADPC
        lda TPC+1
        adc #0
        sta ADPC+1
        lda #22
        sta MODE
        rts
askdirkey:
        sta T1KEY
        cmp #27
        beq .esc
        cmp #3
        bne .k
.esc:   lda #0
        sta LASTOK
        jmp adback
.k:     ldx #$ff                ; left / right / down / up
        ldy #0
        lda #ADWEST-ADWORDS
        sta ADW
        lda T1KEY
        cmp #157
        beq .ok
        ldx #1
        lda #ADEAST-ADWORDS
        sta ADW
        lda T1KEY
        cmp #29
        beq .ok
        ldx #0
        ldy #1
        lda #ADSOUTH-ADWORDS
        sta ADW
        lda T1KEY
        cmp #17
        beq .ok
        ldy #$ff
        lda #ADNORTH-ADWORDS
        sta ADW
        lda T1KEY
        cmp #145
        beq .ok
        rts                     ; not a direction: it waits on
.ok:    stx ADDX
        sty ADDY
        ldx #0                  ; the word: shown, and into FMTBUF (the core's - overlay 4 reads it)
        ldy ADW
.w:     lda ADWORDS,y
        sta FMTBUF,x
        beq .wd
        phx
        phy
        jsr drawch
        ply
        plx
        inx
        iny
        bra .w
.wd:    clc
        lda PX
        adc ADDX
        sta ADTX
        clc
        lda PY
        adc ADDY
        sta ADTY
        lda ADVARS              ; xvar, yvar
        and ADVARS+1
        cmp #$ff
        beq .ny
        lda ADVARS
        sta T3
        lda ADVARS+1
        sta T4
        lda ADTX
        sta EXA
        lda #0
        sta EXA+1
        jsr setvarnum
.ny:    lda ADVARS+2
        and ADVARS+3
        cmp #$ff
        beq .nd
        lda ADVARS+2
        sta T3
        lda ADVARS+3
        sta T4
        lda ADTY
        sta EXA
        lda #0
        sta EXA+1
        jsr setvarnum
.nd:    lda ADVARS+4            ; dirvar: the word, a text
        and ADVARS+5
        cmp #$ff
        beq .nt
        lda #<FMTBUF
        sta FP32
        lda #>FMTBUF
        sta FP32+1
        lda #0
        sta FP32+2
        sta FP32+3
        lda #0
        ldx #45
        jsr txcall
        lda ADVARS+4
        sta T3
        lda ADVARS+5
        sta T4
        lda #9
        ldx #9
        jsr txcall
.nt:    lda ADVARS+6            ; thingvar: the topmost thing there, -1 none
        and ADVARS+7
        cmp #$ff
        beq adback
        lda #$ff
        sta EXA
        sta EXA+1
        jsr objfirst
.l:     lda CNT
        ora CNT+1
        beq .st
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
        cmp ADTX
        bne .n
        ldz #2
        lda [Q32],z
        cmp ADTY
        bne .n
        sec
        lda Q32
        sbc OBJS
        sta EXA
        lda Q32+1
        sbc OBJS+1
        sta EXA+1
        ldx #4
.dv:    lsr EXA+1
        ror EXA
        dex
        bne .dv
.n:     jsr objnext
        bra .l
.st:    lda ADVARS+6
        sta T3
        lda ADVARS+7
        sta T4
        jsr setvarnum
        lda ADNEED              ; a thing needed and none there: failed
        beq adback
        lda EXA+1
        bpl adback
        lda #0
        sta LASTOK
adback: jsr newline
        lda #3
        sta MODE
        lda ADPC
        sta TPC
        lda ADPC+1
        sta TPC+1
        jmp runtalk
ADVARS: .fill 8
ADNEED: .byte 0
ADPC:   .word 0
ADDX:   .byte 0
ADDY:   .byte 0
ADTX:   .byte 0
ADTY:   .byte 0
ADW:    .byte 0
T1KEY:  .byte 0
ADWORDS:
ADNORTH: .text "North"
        .byte 0
ADSOUTH: .text "South"
        .byte 0
ADEAST: .text "East"
        .byte 0
ADWEST: .text "West"
        .byte 0

; EXT 25 CHARGES who name op var amountvar (13 bytes; ext.s XtCharges): Item Charges - the first thing of that name the one
; carries (bags too): op 0 read, 1 set, 2 add (the amount from amountvar); its charges then into var ($FFFF none). Charges:
; the core's table (items.s ChgObj / ChgLeft) - a thing not counted yet has its special's own number (0 if none).
xtcharges:
        jsr readwho2
        ldz #6
        jsr tword
        sta TCNAME
        stx TCNAME+1
        ldz #8
        lda [TALKW],z
        sta CHOP
        ldz #11                 ; the amount: amountvar's value
        jsr tword
        sta T3
        stx T4
        and T4
        cmp #$ff
        beq .na
        jsr getvar
        lda EXA
        sta CHAMT
        lda EXA+1
        sta CHAMT+1
.na:    jsr tcowner             ; TCOWN: who's owner code
        jsr objfirst
.l:     lda CNT
        ora CNT+1
        bne .one
        jmp .done
.one:   ldz #6
        lda [Q32],z
        and #32
        bne .n
        ldz #8
        lda [Q32],z
        cmp TCNAME
        bne .n
        inz
        lda [Q32],z
        cmp TCNAME+1
        bne .n
        jsr topholder           ; carried (at the top of its bags) by who?
        bcs .got
.n:     jsr objnext
        bra .l
.got:   sec                     ; its number
        lda Q32
        sbc OBJS
        sta UC
        lda Q32+1
        sbc OBJS+1
        sta UC+1
        ldx #4
.dv:    lsr UC+1
        ror UC
        dex
        bne .dv
        lda #0                  ; its own number: a special's (Other $Dxxx: the specials part's record, byte 3)
        sta CHDEF
        sta CHDEF+1
        ldz #11
        lda [Q32],z
        and #$f0
        cmp #$d0
        bne .nd
        ldz #10
        lda [Q32],z
        sta T3
        inz
        lda [Q32],z
        and #$0f
        sta T4
        jsr specrec             ; P32 = its record (carry set)
        bcc .nd
        ldz #3
        lda [P32],z
        sta CHDEF
.nd:    jsr chargeget
        sta CHNOW
        stx CHNOW+1
        lda CHOP
        beq .rd
        cmp #1
        beq .cset
        clc                     ; add (never below 0)
        lda CHNOW
        adc CHAMT
        sta CHNOW
        lda CHNOW+1
        adc CHAMT+1
        sta CHNOW+1
        bpl .cst
        bra .zero
.cset:  lda CHAMT
        sta CHNOW
        lda CHAMT+1
        sta CHNOW+1
        bpl .cst
.zero:  lda #0
        sta CHNOW
        sta CHNOW+1
.cst:   jsr chargeset
.rd:    ldz #9                  ; into var
        jsr tword
        sta T3
        stx T4
        and T4
        cmp #$ff
        beq .done
        lda CHNOW
        sta EXA
        lda CHNOW+1
        sta EXA+1
        jsr setvarnum
.done:  lda #13
        jsr tpcadd
        jmp runtalk
; TCOWN = JMAP / JIDX's owner code
tcowner:
        lda JMAP
        and JMAP+1
        cmp #$ff
        bne .ch
        lda #$ff
        sta TCOWN
        sta TCOWN+1
        rts
.ch:    lda JMAP
        lsr a
        lsr a
        ora #$80
        sta TCOWN+1
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta TCOWN
        rts
; carry set: Q32 (or the bag it is in, up to 10 deep) is carried by TCOWN
topholder:
        ldx #3
.c:     lda Q32,x
        sta FP32,x
        dex
        bpl .c
        ldy #10
.up:    ldz #7
        lda [FP32],z
        and #1
        beq .top
        ldz #14                 ; its bag: OBJS + in x 16
        lda [FP32],z
        sta T3
        inz
        lda [FP32],z
        sta T4
        ldx #4
.ml:    asl T3
        rol T4
        dex
        bne .ml
        clc
        lda OBJS
        adc T3
        sta FP32
        lda OBJS+1
        adc T4
        sta FP32+1
        lda OBJS+2
        adc #0
        sta FP32+2
        lda OBJS+3
        sta FP32+3
        dey
        bne .up
.top:   ldz #6
        lda [FP32],z
        and #96
        cmp #64
        bne .no
        ldz #14
        lda [FP32],z
        cmp TCOWN
        bne .no
        inz
        lda [FP32],z
        cmp TCOWN+1
        bne .no
        sec
        rts
.no:    clc
        rts
; P32 = special T3, T4's record (the specials part: count, offsets, size, the records) - carry set; else carry clear
specrec:
        lda #M_SPECIALS
        jsr part
        ldz #1
        lda [P32],z
        cmp T4
        lbcc .no
        bne .ok
        ldz #0
        lda [P32],z
        cmp T3
        bcc .no
        beq .no
.ok:    ldz #0                  ; its records: past count, offsets (2 each), size
        lda [P32],z
        sta T5
        ldz #1
        lda [P32],z
        sta T6
        asl T5
        rol T6
        asl T3                  ; its offset: at 2 + n x 2
        rol T4
        clc
        lda P32
        adc T3
        sta FP32
        lda P32+1
        adc T4
        sta FP32+1
        lda P32+2
        adc #0
        sta FP32+2
        lda P32+3
        sta FP32+3
        ldz #2
        lda [FP32],z
        sta T3
        inz
        lda [FP32],z
        sta T4
        clc                     ; the blob: P32 + 2 + count x 2 + 2, then + its offset
        lda T5
        adc #4
        sta T5
        bcc .b
        inc T6
.b:     clc
        lda T5
        adc T3
        sta T5
        lda T6
        adc T4
        sta T6
        clc
        lda P32
        adc T5
        sta P32
        lda P32+1
        adc T6
        sta P32+1
        bcc .x
        inc P32+2
.x:     sec
        rts
.no:    clc
        rts
; A, X = the charges left of object UC (CHDEF: a new one's)
chargeget:
        ldx #0
.l:     cpx CHGN
        bcs .new
        lda CHGOBJ,x
        cmp UC
        bne .n
        lda CHGOBJ+1,x
        cmp UC+1
        bne .n
        lda CHGLEFT,x
        pha
        lda CHGLEFT+1,x
        tax
        pla
        rts
.n:     inx
        inx
        bra .l
.new:   lda CHDEF
        ldx CHDEF+1
        rts
; object UC's charges left = CHNOW
chargeset:
        ldx #0
.l:     cpx CHGN
        bcs .new
        lda CHGOBJ,x
        cmp UC
        bne .n
        lda CHGOBJ+1,x
        cmp UC+1
        beq .set
.n:     inx
        inx
        bra .l
.new:   cpx #CHG_N*2
        bcs .o
        lda UC
        sta CHGOBJ,x
        lda UC+1
        sta CHGOBJ+1,x
        inc CHGN
        inc CHGN
.set:   lda CHNOW
        sta CHGLEFT,x
        lda CHNOW+1
        sta CHGLEFT+1,x
.o:     rts
CHOP:   .byte 0
CHAMT:  .word 0
CHDEF:  .word 0
CHNOW:  .word 0
UC:     .word 0

; EXT 5 TAKEC who x y name count (12 bytes; ext.s XtTakeC): Take From Container - the container at x, y on this map (locked:
; given up): that many of the things of that name in it ($FFFF: everything) are carried by who. (Walking up to it first,
; weights: with their ports.)
xttakec:
        jsr readwho2
        ldz #6
        lda [TALKW],z
        sta TCX
        ldz #8
        lda [TALKW],z
        sta TCY
        ldz #10
        jsr tword
        sta TCNAME
        stx TCNAME+1
        ldz #12
        jsr tword
        sta TCLEFT
        stx TCLEFT+1
        lda JMAP                ; the owner code: the Avatar $FFFF, else $8000 | map x 64 | place
        and JMAP+1
        cmp #$ff
        bne .ch
        lda #$ff
        sta TCOWN
        sta TCOWN+1
        bra .box
.ch:    lda JMAP
        lsr a
        lsr a
        ora #$80
        sta TCOWN+1
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta TCOWN
.box:   jsr whorec              ; who walks up to it first
        bcs .box2
        lda TCX
        sta NX
        lda TCY
        sta NY
        lda #<(OV+3)            ; up to it first (overlay 19 - acts.s AcBeside)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #19
        jsr ovcall
.box2:  jsr objfirst            ; the container there: on this map, not gone, not carried / inside
.b:     lda CNT
        ora CNT+1
        bne .b1
        jmp .done
.b1:    ldz #6
        lda [Q32],z
        and #96+128
        cmp #128
        bne .bn
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .bn
        ldz #0
        lda [Q32],z
        cmp TCX
        bne .bn
        ldz #2
        lda [Q32],z
        cmp TCY
        beq .bx
.bn:    jsr objnext
        bra .b
.bx:    ldz #6                  ; locked: given up
        lda [Q32],z
        and #8
        beq .open
        lda #0
        sta LASTOK
        jmp .done
.open:  sec                     ; its number
        lda Q32
        sbc OBJS
        sta TCBOX
        lda Q32+1
        sbc OBJS+1
        sta TCBOX+1
        ldx #4
.dv:    lsr TCBOX+1
        ror TCBOX
        dex
        bne .dv
        jsr objfirst
.l:     lda CNT
        ora CNT+1
        lbeq .done
        lda TCLEFT
        ora TCLEFT+1
        lbeq .done
        ldz #6                  ; inside (not gone), in it
        lda [Q32],z
        and #32
        lbne .n
        inz
        lda [Q32],z
        and #1
        lbeq .n
        ldz #14
        lda [Q32],z
        cmp TCBOX
        lbne .n
        inz
        lda [Q32],z
        cmp TCBOX+1
        lbne .n
        lda TCNAME
        and TCNAME+1
        cmp #$ff
        beq .take
        ldz #8
        lda [Q32],z
        cmp TCNAME
        lbne .n
        inz
        lda [Q32],z
        cmp TCNAME+1
        lbne .n
.take:  ldx #3                  ; too heavy for them: it stays inside (overlay 8 - moves.s WeightCheck, b1045)
.tk:    lda Q32,x
        sta DROPREC,x
        sta TKQ,x
        dex
        bpl .tk
        lda CNT
        sta TKC
        lda CNT+1
        sta TKC+1
        lda TCOWN
        sta ACTGX
        lda TCOWN+1
        sta ACTGY
        lda #<(OV+36)
        sta OVTGT
        lda #>(OV+36)
        sta OVTGT+1
        lda #8
        jsr ovcall
        php
        ldx #3
.tr:    lda TKQ,x
        sta Q32,x
        dex
        bpl .tr
        lda TKC
        sta CNT
        lda TKC+1
        sta CNT+1
        plp
        bcs .tok
        jsr newline
        jmp .n
.tok:   ldz #6                  ; carried (not worn, not in a bag), theirs
        lda [Q32],z
        ora #64
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        ldz #14
        lda TCOWN
        sta [Q32],z
        inz
        lda TCOWN+1
        sta [Q32],z
        lda TCLEFT              ; ($FFFF: everything)
        and TCLEFT+1
        cmp #$ff
        beq .n
        lda TCLEFT
        bne .dl
        dec TCLEFT+1
.dl:    dec TCLEFT
.n:     jsr objnext
        lbra .l
.done:  lda #<(OV+6)            ; the grid again (overlay 8)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jsr ovcall
        lda #12
        jsr tpcadd
        jmp runtalk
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
TCX:    .byte 0
TCY:    .byte 0
TCNAME: .word 0
TCLEFT: .word 0
TCOWN:  .word 0
TCBOX:  .word 0

; EXT 61 RUNHERE xvar yvar (6 bytes): Run Event Here - the map event on that square (the variables' values; $FFFF: the
; party's square) runs its By Run Event Here pages (trigger 9), after this event
xtrunhere:
        ldz #2
        lda [TALKW],z
        sta T3
        inz
        lda [TALKW],z
        sta T4
        and T3
        cmp #$ff
        bne .v
        lda PX
        sta RHX
        lda PY
        sta RHY
        bra .q
.v:     jsr getvar
        lda EXA
        sta RHX
        ldz #4
        lda [TALKW],z
        sta T3
        inz
        lda [TALKW],z
        sta T4
        jsr getvar
        lda EXA
        sta RHY
.q:     lda #0
        sta QEALL
        lda RHX
        sta QEX
        lda RHY
        sta QEY
        lda #9
        ldx RHX
        ldy RHY
        jsr queueevent
        lda #6
        jsr tpcadd
        jmp runtalk
RHX:    .byte 0
RHY:    .byte 0

; EXT 58 VERB key (3 bytes): Do Verb - the verb starts as its key would, once the event is over
xtverb: ldz #2
        lda [TALKW],z
        sta PENDKEY
        lda #3
        jsr tpcadd
        jmp runtalk

; EXT 63 TILE x y n (map tile)*n (7 + 4n bytes): Change Tile - the square's new picture (the editor made it: for each map that
; has the square, its tile number); on the map the Avatar is on, the square takes it (its marks - the top 3 bits - kept)
xttile: ldz #2
        lda [TALKW],z
        sta MX
        inz
        lda [TALKW],z
        sta MX+1
        inz
        lda [TALKW],z
        sta MY
        inz
        lda [TALKW],z
        sta MY+1
        inz
        lda [TALKW],z
        sta TLN
        asl a
        asl a
        clc
        adc #7
        sta TLLEN
        ldz #7
.f:     lda TLN
        beq .o
        lda [TALKW],z
        cmp CURMAP
        bne .n
        inz
        lda [TALKW],z
        dez
        cmp #0
        bne .n
        inz
        inz
        lda [TALKW],z
        sta TLT
        inz
        lda [TALKW],z
        sta TLT+1
        lda MX+1                ; on the map
        bne .o
        lda MY+1
        bne .o
        lda MAPW+1              ; (16-bit sizes: 256 wide has a 0 low byte)
        bne .wok
        lda MX
        cmp MAPW
        bcs .o
.wok:   lda MAPH+1
        bne .hok
        lda MY
        cmp MAPH
        bcs .o
.hok:
        jsr cellat              ; (P32: the square's word)
        and #$e0
        ora TLT+1
        ldz #1
        sta [P32],z
        dez
        lda TLT
        sta [P32],z
        jsr drawview
        lda #1                  ; (changed: worked)
        sta LASTOK
        bra .o2
.n:     inz
        inz
        inz
        inz
        dec TLN
        bra .f
.o:     lda #0                  ; no such square: failed
        sta LASTOK
.o2:    lda TLLEN
        jsr tpcadd
        jmp runtalk
TLN:    .byte 0
TLLEN:  .byte 0
TLT:    .word 0

; EXT 7 BEHAV who activity (7 bytes): Change Behavior - a map's character (not the Avatar) now does that activity (0 stand,
; 1 wander, 2 sleep, 3 / 4 pace, 5 loiter) where it stands, its schedule left off (flag $0800 - the schedules pass it by),
; its own behaviour kept in its schedule key; $FF: back to its schedule now
xtbehav:
        jsr readwho2
        ldz #6
        lda [TALKW],z
        sta BHACT
        jsr whorec
        lbcs .done
        jsr wpisav
        lbcs .done
        lda BHACT
        cmp #$ff
        beq .resume
        ldz #7
        lda [WP],z
        and #8
        bne .held
        ldz #C_BEHAV            ; its own behaviour kept
        lda [WP],z
        ldz #S_KEY
        sta [WP],z
        ldz #7
        lda [WP],z
        ora #8
        sta [WP],z
.held:  lda #2                  ; scheduled: this activity, here
        ldz #C_BEHAV
        sta [WP],z
        lda BHACT
        ldz #S_ACT
        sta [WP],z
        ldz #0
        lda [WP],z
        ldz #S_TX
        sta [WP],z
        ldz #2
        lda [WP],z
        ldz #S_TY
        sta [WP],z
        ldz #6                  ; awake
        lda [WP],z
        and #$ef
        sta [WP],z
        bra .done
.resume:
        ldz #7
        lda [WP],z
        and #8
        beq .done
        lda [WP],z
        and #$f7
        sta [WP],z
        ldz #S_KEY
        lda [WP],z
        ldz #C_BEHAV
        sta [WP],z
        lda #$ff
        ldz #S_KEY
        sta [WP],z
        lda #<OV                ; its schedule's activity for now (overlay 12)
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #12
        jsr ovcall
.done:  jsr drawview
        lda #7
        jsr tpcadd
        jmp runtalk
BHACT:  .byte 0

; EXT 43 PORTRAIT who pic (8 bytes): Change Portrait - their portrait (+12) is picture pic from now on (the Avatar's: 0 its
; own, else the picture + 1)
xtportrait:
        jsr readwho2
        jsr whorec
        bcs .done
        ldz #6
        lda [TALKW],z
        pha
        inz
        lda [TALKW],z
        ldz #13
        sta [WP],z
        dez
        pla
        sta [WP],z
.done:  lda #8
        jsr tpcadd
        jmp runtalk
