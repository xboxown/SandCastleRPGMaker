; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 17 - magic (the IIgs's magic.s - U6GameWindow.U6Cast.cs, after
; Nuvie): C Cast - a spellbook readied in a hand ("No spellbook is readied."); the syllables' first letters typed (A An,
; B Bet ... I In, L Lor), shown as words; Return casts. In Ultima 6's order: in the book ("That spell is not in thy
; spellbook!"), the level, the magic points, the reagents. Its words are said; a spell with a target asks "On whom?".
; Effects: Heal, Restore Mana, Damage (without a target: the hostile ones within its radius), Sleep / Paralyze, Awaken /
; Cure, Light. A spell (64 bytes): name, words, letters (8), circle, mana, target, 4 reagents (name, how many), 2 effects
; (kind, min, max, thing, secs), radius. EXT 34 LEARN. b964. (Ailments, summons, fields, the other spell system, wands
; and scrolls: with their ports.)
W_CAST     = 53
W_NOBOOK   = 54
W_NOSPELLS = 55
W_NOTINBOOK = 56
W_LEVELLOW = 57
W_NOMANA   = 58
W_NOREAGENTS = 59
W_ONWHOM   = 60
W_HEALED   = 61
E_HEAL   = 0
E_MANA   = 1
E_SLEEP  = 4
E_AWAKEN = 5
E_PARALYZE = 6
E_CUREPAR = 7
E_LIGHT  = 12
E_DAMAGE = 13
C_MANA   = 30
C_MAXMANA = 32
VERB_CAST = 9
        jmp startcast           ; +0 C
        jmp castkey             ; +3 a key while the syllables are typed (MODE 9)
        jmp castat              ; +6 the target picked (overlay 6: KIND in A, CHRREC / the cursor's cell)
        jmp xtlearn             ; +9 EXT 34 LEARN
        jmp xtcast              ; +12 EXT 35 CAST
        jmp spellon             ; +15 spell SPNUM's effects on WP (food's - overlay 23)
        jmp itemcast            ; +18 a wand's / scroll's / potion's spell SPNUM: A 1 "On whom?" (then castat), 0 on the Avatar

itemcast:
        pha
        jsr spellat
        ldz #0
        ldx #0
.cp:    lda [SP],z
        sta SPBUF,x
        inz
        inx
        cpx #64
        bne .cp
        pla
        beq .me
        lda #W_ONWHOM
        ldx #0
        jsr printsaid
        lda #' '
        jsr drawch
        lda #VERB_CAST          ; the map's cursor (overlay 6)
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #6
        jmp ovcall
.me:    jsr avwp
        jmp applyspell

spellon:
        jsr spellat
        ldz #0
        ldx #0
.cp:    lda [SP],z
        sta SPBUF,x
        inz
        inx
        cpx #64
        bne .cp
        jmp applyspell

; C: "Cast-", the readied spellbook, the syllables asked for
startcast:
        lda #W_CAST
        ldx #0
        jsr printsaid
        lda #'-'
        jsr drawch
        jsr objs0               ; a spellbook worn (in a hand): Other $Cxxx
.l:     lda CNT
        ora CNT+1
        beq .none
        ldz #6
        lda [Q32],z
        and #96
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp #$10
        bcc .n
        and #1
        bne .n
        ldz #14
        lda [Q32],z
        inz
        and [Q32],z
        cmp #$ff
        bne .n
        ldz #11
        lda [Q32],z
        cmp #$ff
        beq .n
        and #$c0
        cmp #$c0
        beq .book
.n:     jsr objs1
        bra .l
.none:  jsr newline
        lda #W_NOBOOK
        ldx #0
        jsr printsaid
        jmp promptline
.book:  ldz #10
        lda [Q32],z
        sta CASTBOOK
        jsr booklist
        ldz #0
        lda [P32],z
        inz
        ora [P32],z
        and #$7f
        ora [P32],z
        bne .some
        jsr newline
        lda #W_NOSPELLS
        ldx #0
        jsr printsaid
        jmp promptline
.some:  lda #0
        sta CASTLEN
        sta CASTBUF
        lda #9
        sta MODE
        rts

; P32 = book CASTBOOK's list (its count - bit 15: it knows only what is learned - then its spells' numbers): the books
; part (a count, then each book: n, n words)
booklist:
        lda #M_BOOKS
        jsr part
        clc
        lda P32
        adc #2
        sta P32
        bcc .b
        inc P32+1
        bne .b
        inc P32+2
.b:     ldx CASTBOOK
.w:     cpx #0
        beq .d
        ldz #0                  ; past it: 2 + n x 2
        lda [P32],z
        sta T5
        inz
        lda [P32],z
        and #$7f
        sta T6
        asl T5
        rol T6
        clc
        lda T5
        adc #2
        sta T5
        bcc .a
        inc T6
.a:     clc
        lda P32
        adc T5
        sta P32
        lda P32+1
        adc T6
        sta P32+1
        bcc .nx
        inc P32+2
.nx:    dex
        bra .w
.d:     rts

; a key while the syllables are typed
castkey:
        cmp #27
        beq .esc
        cmp #3
        bne .k1
.esc:   lda #0
        sta MODE
        jsr newline
        jmp promptline
.k1:    cmp #13
        bne .k2
        jmp castit
.k2:    and #$7f                ; a letter (either case)
        ora #$20
        cmp #'a'
        bcc .out
        cmp #'z'+1
        bcs .out
        and #$df
        ldx CASTLEN
        cpx #7
        bcs .out
        sta CASTBUF,x
        pha
        lda #0
        sta CASTBUF+1,x
        inc CASTLEN
        pla                     ; its syllable, shown
        sec
        sbc #'A'
        asl a
        tax
        lda SYLTAB,x
        sta TP32
        lda SYLTAB+1,x
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        lda TXTCOL
        jsr setcolor
        jsr printword
        lda #' '
        jsr drawch
.out:   rts

; Return: the spell typed, checked, cast
castit: jsr newline
        lda #0
        sta MODE
        jsr booklist            ; in the book?
        ldz #0
        lda [P32],z
        sta BKN
        inz
        lda [P32],z
        sta BKFLAG              ; (bit 7: only what is learned)
        and #$7f
        sta BKN+1
        ldx #3
.k:     lda P32,x
        sta BKP,x
        dex
        bpl .k
        lda #2
        sta BKZ
.f:     lda BKN
        ora BKN+1
        bne .chk
        lda #W_NOTINBOOK
        jmp refuse
.chk:   ldx #3
.r:     lda BKP,x
        sta P32,x
        dex
        bpl .r
        ldz BKZ
        lda [P32],z
        sta SPNUM
        inz
        lda [P32],z
        sta SPNUM+1
        jsr spellat             ; SP = its record
        jsr sameletters
        bcs .found
        inc BKZ
        inc BKZ
        lda BKN
        bne .dn
        dec BKN+1
.dn:    dec BKN
        bra .f
.found: lda BKFLAG              ; a book that knows only what is learned
        bpl .known
        jsr learned
        bcs .known
        lda #W_NOTINBOOK
        jmp refuse
.known: ldz #0                  ; the spell into SPBUF
        ldx #0
.cp:    lda [SP],z
        sta SPBUF,x
        inz
        inx
        cpx #64
        bne .cp
        lda AVREC+34            ; its circle: the caster's level at least
        cmp SPBUF+12
        bcs .lv
        lda #W_LEVELLOW
        jmp refuse
.lv:    lda AVREC+C_MANA+1      ; the magic points
        cmp SPBUF+15
        bne .mc
        lda AVREC+C_MANA
        cmp SPBUF+14
.mc:    bcs .mp
        lda #W_NOMANA
        jmp refuse
.mp:    ldx #0                  ; the reagents
.rg:    lda SPBUF+18,x
        and SPBUF+19,x
        cmp #$ff
        beq .rn
        phx
        lda SPBUF+18,x
        sta RGNAME
        lda SPBUF+19,x
        sta RGNAME+1
        jsr countitem
        plx
        cmp SPBUF+20,x
        bcs .rn
        lda #W_NOREAGENTS
        jmp refuse
.rn:    inx
        inx
        inx
        inx
        cpx #16
        bcc .rg
        sec                     ; paid: magic points, reagents
        lda AVREC+C_MANA
        sbc SPBUF+14
        sta AVREC+C_MANA
        lda AVREC+C_MANA+1
        sbc SPBUF+15
        sta AVREC+C_MANA+1
        ldx #0
.tk:    lda SPBUF+18,x
        and SPBUF+19,x
        cmp #$ff
        beq .tn
        phx
        lda SPBUF+18,x
        sta RGNAME
        lda SPBUF+19,x
        sta RGNAME+1
        lda SPBUF+20,x
        sta RGLEFT
        jsr takeitems
        plx
.tn:    inx
        inx
        inx
        inx
        cpx #16
        bcc .tk
        jsr gridagain
        lda SPBUF+2             ; its words said
        ldx SPBUF+3
        ldy #1
        jsr strof
        lda TXTCOL
        jsr setcolor
        jsr printword
        jsr newline
        jsr aftercast           ; the system's After Cast event (spellsys.s SsAfterCast - b1046)
        lda SPBUF+16            ; a target: "On whom?"
        beq .self
        lda #W_ONWHOM
        ldx #0
        jsr printsaid
        lda #' '
        jsr drawch
        lda #VERB_CAST          ; the map's cursor (overlay 6)
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #6
        jmp ovcall
.self:  jsr hasdamage           ; no target: damage hits the hostile ones round the Avatar, anything else the caster
        bcc .me
        jsr areadamage
        jsr promptline
        jmp runqueue            ; (the After Cast event, if queued)
.me:    jsr avwp
        jsr applyspell
        jsr promptline
        jmp runqueue            ; (the After Cast event, if queued)
; a spell was cast (SPBUF): the spell system's After Cast event (M_SPELLSYS word 2 - a common event, run after this), its
; name first into the system's text variable (word 6; $FFFF none)
aftercast:
        lda #M_SPELLSYS
        jsr part
        ldz #4
        lda [P32],z
        sta ACCODE
        inz
        lda [P32],z
        sta ACCODE+1
        and ACCODE
        cmp #$ff
        beq .o
        ldz #12
        lda [P32],z
        sta ACVAR
        inz
        lda [P32],z
        sta ACVAR+1
        and ACVAR
        cmp #$ff
        beq .q
        lda SPBUF               ; its name: a text for the moment (overlay 4), into the variable
        ldx SPBUF+1
        ldy #1
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta FP32,x
        dex
        bpl .c
        ldx #45
        jsr txcall
        lda ACVAR
        sta T3
        lda ACVAR+1
        sta T4
        ldx #9
        jsr txcall
.q:     ldx ACCODE
        ldy ACCODE+1
        lda #18
        jsr queueown
.o:     rts
ACCODE: .word 0
ACVAR:  .word 0
refuse: ldx #0
        jsr printsaid
        jmp promptline

; EXT 35 CAST spell who (8 bytes; spellsys.s XtCastCmd): Cast Spell by the Avatar - the spellbook system's checks and costs
; (level, magic points, reagents - refused quietly), or another system's own (its magic points if it asks); its words said;
; on who ($FFFF: on itself, or the hostile ones round it for damage); then the system's After Cast event (b1046).
xtcast: ldz #2
        jsr tword
        sta SPNUM
        stx SPNUM+1
        ldz #4                  ; the caster (b1129: anyone - Windows' CastSpellCommand; 12 bytes), then on whom
        jsr readwhoz
        lda JMAP
        sta CCMAP
        lda JMAP+1
        sta CCMAP+1
        lda JIDX
        sta CCIDX
        lda JIDX+1
        sta CCIDX+1
        ldz #8
        jsr readwhoz
        jsr ccfind              ; carry set: not to be had, or can't cast now
        lbcs .done
        jsr spellat
        ldz #0
        ldx #0
.cp:    lda [SP],z
        sta SPBUF,x
        inz
        inx
        cpx #64
        bne .cp
        lda #M_SPELLSYS         ; the style: 0 the spellbook's; else its own (word 5: it uses magic points)
        jsr part
        ldz #0
        lda [P32],z
        beq .book
        ldz #10
        lda [P32],z
        beq .go
        jsr manaok
        lbcc .done
        bra .pay
.book:  jsr ccwp                ; the caster's level, magic points, reagents (b1129)
        ldz #34
        lda [WP],z
        cmp SPBUF+12
        lbcc .done
        jsr manaok
        lbcc .done
        ldx #0
.rg:    lda SPBUF+18,x
        and SPBUF+19,x
        cmp #$ff
        beq .rn
        phx
        lda SPBUF+18,x
        sta RGNAME
        lda SPBUF+19,x
        sta RGNAME+1
        jsr countitem
        plx
        cmp SPBUF+20,x
        bcc .done
.rn:    inx
        inx
        inx
        inx
        cpx #16
        bcc .rg
        jsr payreagents
.pay:   jsr ccwp
        sec
        ldz #C_MANA
        lda [WP],z
        sbc SPBUF+14
        sta [WP],z
        inz
        lda [WP],z
        sbc SPBUF+15
        sta [WP],z
.go:    jsr newline
        lda SPBUF+2             ; its words
        ldx SPBUF+3
        ldy #1
        jsr strof
        lda TXTCOL
        jsr setcolor
        jsr printword
        jsr newline
        jsr aftercast
        lda JMAP                ; on whom (none: the caster - or, damage, the hostile ones round the caster)
        and JMAP+1
        and JIDX
        and JIDX+1
        cmp #$ff
        bne .who
        jsr hasdamage
        bcc .me
        jsr areadamage
        bra .fin
.me:    jsr ccwp
        jsr applyspell
        bra .fin
.who:   jsr whorec
        bcs .done
        jsr applyspell
.fin:   jsr gridagain
.done:  lda #12
        jsr tpcadd
        jmp runtalk
; carry set: the caster has the spell's magic points
manaok: jsr ccwp
        ldz #C_MANA+1
        lda [WP],z
        cmp SPBUF+15
        bne .c
        dez
        lda [WP],z
        cmp SPBUF+14
.c:     rts
; the spell's reagents taken from the Avatar
payreagents:
        ldx #0
.tk:    lda SPBUF+18,x
        and SPBUF+19,x
        cmp #$ff
        beq .tn
        phx
        lda SPBUF+18,x
        sta RGNAME
        lda SPBUF+19,x
        sta RGNAME+1
        lda SPBUF+20,x
        sta RGLEFT
        jsr takeitems
        plx
.tn:    inx
        inx
        inx
        inx
        cpx #16
        bcc .tk
        rts

; SP = spell SPNUM's record: the spells part (a count, then 64 bytes each)
spellat:
        lda #M_SPELLS
        jsr part
        lda SPNUM
        sta T5
        lda SPNUM+1
        sta T6
        ldx #6
.m:     asl T5
        rol T6
        dex
        bne .m
        clc
        lda P32
        adc #2
        sta SP
        lda P32+1
        adc #0
        sta SP+1
        lda P32+2
        adc #0
        sta SP+2
        lda P32+3
        sta SP+3
        clc
        lda SP
        adc T5
        sta SP
        lda SP+1
        adc T6
        sta SP+1
        bcc .o
        inc SP+2
.o:     rts
; carry set: the letters typed are the spell's (SP +4, up to 8, 0 ends)
sameletters:
        ldz #4
        ldx #0
.c:     lda [SP],z
        cmp CASTBUF,x
        bne .no
        cmp #0
        beq .yes
        inz
        inx
        cpx #8
        bcc .c
.yes:   sec
        rts
.no:    clc
        rts
; carry set: spell SPNUM is learned
learned:
        ldx #0
.l:     cpx LEARNN
        bcs .no
        lda LEARNT,x
        cmp SPNUM
        bne .n
        lda LEARNT+1,x
        cmp SPNUM+1
        bne .n
        sec
        rts
.n:     inx
        inx
        bra .l
.no:    clc
        rts
; EXT 34 LEARN spell (4 bytes): the party knows it now
xtlearn:
        ldz #2
        jsr tword
        sta SPNUM
        stx SPNUM+1
        jsr learned
        bcs .d
        ldx LEARNN
        cpx #64
        bcs .d
        lda SPNUM
        sta LEARNT,x
        lda SPNUM+1
        sta LEARNT+1,x
        inx
        inx
        stx LEARNN
.d:     lda #4
        jsr tpcadd
        jmp runtalk

; the target picked ("On whom?" - overlay 6: A = KIND; CHRREC the character): the Avatar or a character there
castat: cmp #1
        bne .c2
        jsr avwp
        bra .go
.c2:    cmp #2
        beq .chr
        jsr cellspell           ; a spell on a square (teleport, a field, a door...): on it (spells2.s)
        bcc .np
        jsr avwp
        lda NX
        sta CASTX
        lda NY
        sta CASTY
        bra .go2
.np:    lda #0                  ; (a wand's / potion's target refused: nothing spent)
        sta ITEMCAST
        sta ITEMCAST+1
        lda #9                  ; Not possible. (a spell on a square: with its port)
        ldx #0
        jsr format
        jsr promptline
        jmp runqueue            ; (the After Cast event, if queued)
.chr:   ldx #3                  ; (overlay 6's CHRREC, handed over in DEFP)
.c:     lda DEFP,x
        sta WP,x
        dex
        bpl .c
.go:    lda NX                  ; its spot: the cursor's cell
        sta CASTX
        lda NY
        sta CASTY
.go2:   jsr applyspell
        lda ITEMCAST            ; a wand's / scroll's / potion's: it spent (overlay 36)
        ora ITEMCAST+1
        beq .p
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #36
        jsr ovcall
.p:     jsr promptline
        jmp runqueue            ; (the After Cast event, if queued)

; carry set: the spell (SPBUF) does damage
hasdamage:
        lda SPBUF+34
        cmp #E_DAMAGE
        beq .y
        lda SPBUF+44
        cmp #E_DAMAGE
        beq .y
        clc
        rts
.y:     sec
        rts
; damage spells without a target: every hostile character within the radius (3 if none) of the Avatar
areadamage:
        lda SPBUF+54
        bne .r
        lda #3
.r:     sta ARAD
        ldx #3
.p:     lda CHRS,x
        sta CP32,x
        dex
        bpl .p
        lda CHRN
        sta ACNT
        lda CHRN+1
        sta ACNT+1
.l:     lda ACNT
        ora ACNT+1
        beq .d
        ldz #6
        lda [CP32],z
        and #2+4
        cmp #2
        bne .n
        ldz #0                  ; within the radius
        lda [CP32],z
        sec
        sbc CCX                 ; (round the caster - b1129)
        jsr absa
        cmp ARAD
        beq .x
        bcs .n
.x:     ldz #2
        lda [CP32],z
        sec
        sbc CCY
        jsr absa
        cmp ARAD
        beq .hit
        bcs .n
.hit:   ldx #3
.w:     lda CP32,x
        sta WP,x
        dex
        bpl .w
        jsr applyspell
.n:     clc
        lda CP32
        adc #64
        sta CP32
        bcc .c
        inc CP32+1
        bne .c
        inc CP32+2
.c:     lda ACNT
        bne .dd
        dec ACNT+1
.dd:    dec ACNT
        bra .l
.d:     rts
absa:   bpl .p
        eor #$ff
        clc
        adc #1
.p:     rts
; WP = the Avatar
avwp:   lda PX
        sta AVREC
        lda PY
        sta AVREC+2
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        rts

; the spell's two effects (SPBUF) on WP
applyspell:
        ldx #0
.e:     phx
        lda SPBUF+34,x
        sta EKIND
        lda SPBUF+35,x
        sta EKIND+1
        lda SPBUF+36,x
        sta EMIN
        lda SPBUF+38,x
        sta EMAX
        lda SPBUF+40,x          ; its thing, its seconds (overlay 47)
        sta ETHING
        lda SPBUF+41,x
        sta ETHING+1
        lda SPBUF+42,x
        sta ESECS
        lda SPBUF+43,x
        sta ESECS+1
        jsr effect
        plx
        txa
        clc
        adc #10
        tax
        cpx #20
        bcc .e
        rts
; carry set: the spell (SPBUF) works on a square: teleport, a field, a door, lights, telekinesis, resurrect, dispel
cellspell:
        ldx #0
.l:     lda SPBUF+34,x
        ldy #8
.k:     cmp CELLK,y
        beq .y
        dey
        bpl .k
        txa
        clc
        adc #10
        tax
        cpx #20
        bcc .l
        clc
        rts
.y:     sec
        rts
CELLK:  .byte 16, 21, 22, 23, 24, 25, 28, 32, 38
; one effect: EKIND, EMIN..EMAX on WP
effect: lda EKIND
        and EKIND+1
        cmp #$ff
        bne .some
        rts
.some:  lda EMIN                ; how much: EMIN..EMAX
        sta EXA
        lda EMAX
        sta EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        sta EAMT
        lda EKIND
        cmp #E_HEAL
        bne .k1
        ldz #C_HP               ; healed, to its most
        clc
        lda [WP],z
        adc EAMT
        sta T5
        inz
        lda [WP],z
        adc #0
        sta T6
        ldz #C_MAXHP+1
        lda T6
        cmp [WP],z
        bne .hc
        dez
        lda T5
        cmp [WP],z
.hc:    bcc .h
        ldz #C_MAXHP
        lda [WP],z
        sta T5
        inz
        lda [WP],z
        sta T6
.h:     ldz #C_HP
        lda T5
        sta [WP],z
        inz
        lda T6
        sta [WP],z
        jsr wpname
        jsr newline
        lda #W_HEALED           ; {1} has healed.
        ldx #0
        jmp format
.k1:    cmp #E_MANA
        bne .k2
        ldz #C_MANA             ; to its most
        clc
        lda [WP],z
        adc EAMT
        sta T5
        inz
        lda [WP],z
        adc #0
        sta T6
        ldz #C_MAXMANA+1
        lda T6
        cmp [WP],z
        bne .mc
        dez
        lda T5
        cmp [WP],z
.mc:    bcc .m
        ldz #C_MAXMANA
        lda [WP],z
        sta T5
        inz
        lda [WP],z
        sta T6
.m:     ldz #C_MANA
        lda T5
        sta [WP],z
        inz
        lda T6
        sta [WP],z
        rts
.k2:    cmp #E_DAMAGE           ; damage: overlay 7's hurt (told; it can kill)
        bne .k3
        lda EAMT
        sta OVA
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #7
        jmp ovcall
.k3:    sta EFK                 ; an ailment (overlay 20: poison, curse, protection, sleep, paralysis, charm ...)
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #20
        jsr ovcall
        bcc .k5
        rts
.k5:    lda EKIND
        cmp #44                 ; Peer: the map view round the party; Wizard Eye: an eye - 20 squares, 25 moves (overlay 33)
        beq .peer
        cmp #45
        bne .k6
        lda #<(OV+12)
        bra .ey
.peer:  lda #<(OV+9)
.ey:    sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #33
        jmp ovcall
.k6:    cmp #E_LIGHT            ; light: as many turns x 20
        bne .out
        lda EAMT
        asl a
        asl a
        sta T5
        asl a
        asl a
        clc
        adc T5
        sta LIGHTLEFT
        jmp drawview
.out:   lda EKIND               ; the other effects (16-43: overlay 47 - spells2.s MoreEffect), EAMT how many
        cmp #16
        bcc .x
        cmp #44
        bcs .x
        lda EAMT
        sta EAMT47
        lda SPBUF+54            ; (its reach)
        sta EREACH
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda EKIND
        sta OVA
        lda #47
        jsr ovcall
.x:     rts

; A = how many things named RGNAME the Avatar carries (in the pack or worn)
countitem:
        lda #0
        sta CCOUNT
        jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .d
        jsr mine
        bcc .n
        jsr qtyof               ; a stack: all of it (Windows' CountOf)
        clc
        adc CCOUNT
        sta CCOUNT
.n:     jsr objs1
        bra .l
.d:     lda CCOUNT
        rts
; RGLEFT things named RGNAME taken from the Avatar (gone)
takeitems:
        jsr objs0
.l:     lda RGLEFT
        beq .d
        lda CNT
        ora CNT+1
        beq .d
        jsr mine
        bcc .n
.one:   lda RGLEFT              ; one at a time off a stack, the last one gone
        beq .d
        dec RGLEFT
        jsr qtyidx
        ldx QI
        lda QI+1
        jsr qtyptr
        bcs .gone
        ldz #0
        lda [QP],z
        inz
        ora [QP],z
        beq .gone
        dez
        lda [QP],z
        sec
        sbc #1
        sta [QP],z
        inz
        lda [QP],z
        sbc #0
        sta [QP],z
        dez
        ora [QP],z
        beq .gone               ; (0 left: was its last)
        cmp #1
        bne .one
        inz
        lda [QP],z
        bne .one
        dez                     ; 1 left: as a single thing (count 0)
        lda #0
        sta [QP],z
        bra .one
.gone:  ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
.n:     jsr objs1
        bra .l
.d:     rts
; carry set: Q32 is named RGNAME and carried by the caster (CCOWN) - in a bag too, up to 4 deep (b1129)
mine:   ldz #8
        lda [Q32],z
        cmp RGNAME
        lbne .no
        inz
        lda [Q32],z
        cmp RGNAME+1
        lbne .no
        ldx #3
.cp:    lda Q32,x
        sta L32,x
        dex
        bpl .cp
        lda #5
        sta CCD
.u:     ldz #6
        lda [L32],z
        and #32
        bne .no
        inz
        lda [L32],z
        and #1
        beq .top
        dec CCD                 ; inside: its bag (In +14: its number)
        beq .no
        ldz #14
        lda [L32],z
        sta T3
        inz
        lda [L32],z
        sta T4
        ldx #4
.x16:   asl T3
        rol T4
        dex
        bne .x16
        clc
        lda OBJS
        adc T3
        sta L32
        lda OBJS+1
        adc T4
        sta L32+1
        lda OBJS+2
        adc #0
        sta L32+2
        lda OBJS+3
        sta L32+3
        bra .u
.top:   ldz #6
        lda [L32],z
        and #64
        beq .no
        ldz #14
        lda [L32],z
        cmp CCOWN
        bne .no
        inz
        lda [L32],z
        cmp CCOWN+1
        bne .no
        sec
        rts
.no:    clc
        rts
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

SP      = $b4                   ; (a spell's record)
CP32    = $b0                   ; (the characters walked through - areadamage)
CASTBOOK: .byte 0
CASTLEN: .byte 0
CASTBUF: .fill 10
BKN:    .word 0
BKFLAG: .byte 0
BKP:    .fill 4
BKZ:    .byte 0
SPNUM   = FOODSP                ; (the core's: food hands its spell over)
SPBUF:  .fill 64
RGNAME: .word 0
RGLEFT: .byte 0
CCOUNT: .byte 0
ARAD:   .byte 0
ACNT:   .word 0
EKIND:  .word 0
EMIN:   .byte 0
EMAX:   .byte 0
EAMT:   .byte 0
LEARNN: .byte 0
LEARNT: .fill 64
SYLTAB: .word SYA, SYB, SYC, SYD, SYE, SYF, SYG, SYH, SYI, SYJ, SYK, SYL, SYM
        .word SYN, SYO, SYP, SYQ, SYR, SYS, SYT, SYU, SYV, SYW, SYX, SYY, SYZ
SYA: .text "An"
        .byte 0
SYB: .text "Bet"
        .byte 0
SYC: .text "Corp"
        .byte 0
SYD: .text "Des"
        .byte 0
SYE: .text "Ex"
        .byte 0
SYF: .text "Flam"
        .byte 0
SYG: .text "Grav"
        .byte 0
SYH: .text "Hur"
        .byte 0
SYI: .text "In"
        .byte 0
SYJ: .text "Jux"
        .byte 0
SYK: .text "Kal"
        .byte 0
SYL: .text "Lor"
        .byte 0
SYM: .text "Mani"
        .byte 0
SYN: .text "Nox"
        .byte 0
SYO: .text "Ort"
        .byte 0
SYP: .text "Por"
        .byte 0
SYQ: .text "Quas"
        .byte 0
SYR: .text "Rel"
        .byte 0
SYS: .text "Sanct"
        .byte 0
SYT: .text "Tym"
        .byte 0
SYU: .text "Uus"
        .byte 0
SYV: .text "Vas"
        .byte 0
SYW: .text "Wis"
        .byte 0
SYX: .text "Xen"
        .byte 0
SYY: .text "Ylem"
        .byte 0
SYZ: .text "Zu"
        .byte 0
; ---- Cast Spell by anyone (b1129 - Windows' CastSpellCommand / WhyCannotCast) ----
; CCMAP / CCIDX the caster: CCREC its record, CCOWN its owner code, CCX / CCY its square. Carry set: not to be had, dead, or can't
; cast now (knocked out, asleep, paralyzed, cursed). JMAP / JIDX (on whom) kept.
ccfind: ldx #3
.s:     lda JMAP,x
        sta CCSV,x
        dex
        bpl .s
        lda CCMAP
        sta JMAP
        lda CCMAP+1
        sta JMAP+1
        lda CCIDX
        sta JIDX
        lda CCIDX+1
        sta JIDX+1
        jsr whorec
        bcs .no
        ldx #3
.c:     lda WP,x
        sta CCREC,x
        dex
        bpl .c
        ldz #0
        lda [WP],z
        sta CCX
        ldz #2
        lda [WP],z
        sta CCY
        jsr wpisav
        bcc .chr
        lda AVDEAD
        ora AVDOWN
        bne .no
        lda #$ff
        sta CCOWN
        sta CCOWN+1
        lda PX
        sta CCX
        lda PY
        sta CCY
        bra .ail
.chr:   ldz #6                  ; dead or knocked out
        lda [WP],z
        and #4+32
        bne .no
        lda JMAP                ; its owner code: $8000 | map x 64 | place
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta CCOWN
        lda JMAP
        lsr a
        lsr a
        ora #$80
        sta CCOWN+1
.ail:   lda #<(OV+21)           ; asleep, paralyzed, cursed: can't cast (overlay 20 +21)
        sta OVTGT
        lda #>(OV+21)
        sta OVTGT+1
        lda #20
        jsr ovcall
        and #2+4+16
        bne .no
        jsr .back
        clc
        rts
.no:    jsr .back
        sec
        rts
.back:  ldx #3
.b:     lda CCSV,x
        sta JMAP,x
        dex
        bpl .b
        rts
; WP = the caster
ccwp:   ldx #3
.c:     lda CCREC,x
        sta WP,x
        dex
        bpl .c
        rts
CCMAP:  .word 0
CCIDX:  .word 0
CCOWN:  .word 0
CCX:    .byte 0
CCY:    .byte 0
CCD:    .byte 0
CCREC:  .fill 4
CCSV:   .fill 4
