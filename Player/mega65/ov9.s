; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 9 - people (the IIgs's ext.s): EXT 15 LOOK (Change Look), 16 NAME
; (Change Name), 17 RES (Resurrect / Heal Fully). b937. b1046: heal fully - no ailments, up again if knocked out; resurrect - its
; body gone, what it held its own again.
        jmp xtlook
        jmp xtname
        jmp xtres

; the owner code of whom (JMAP, JIDX): $FFFF the Avatar, else $8000 | map x 64 | place
jowner: lda JMAP
        and JMAP+1
        cmp #$ff
        bne .c
        lda #$ff
        sta OWN
        sta OWN+1
        rts
.c:     lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta OWN
        lda JMAP
        lsr a
        lsr a
        ora #$80
        sta OWN+1
        rts

; EXT 15 LOOK who own sprite poselooks (10 bytes): the character looks like another (its sprite's four facings - and its
; sleeping / sitting looks if poselooks 1); own 1: its own look again (kept in LKTAB the first time it changes)
xtlook: jsr readwho2
        ldz #6
        lda [TALKW],z
        sta LKOWN
        ldz #7
        jsr tword
        sta LKSPR
        stx LKSPR+1
        ldz #9
        lda [TALKW],z
        sta LKPOSE
        jsr jowner
        jsr whorec
        bcc .got
        jmp .done
.got:   jsr lkfind              ; X = its entry (carry set), else a free one / $FF
        lda LKOWN
        beq .new
        lbcc .done               ; never changed
        ldz #4                  ; its own look back
        lda LKTAB+2,x
        sta [WP],z
        inz
        lda LKTAB+3,x
        sta [WP],z
        lda LKTAB+4,x
        sta LKPOSE
        lda #0
        sta LKTAB,x
        sta LKTAB+1,x
        bra .flag
.new:   bcs .set                ; changed already: its own is kept
        cpx #$ff
        beq .done               ; (sixteen changed already)
        lda OWN
        sta LKTAB,x
        lda OWN+1
        sta LKTAB+1,x
        ldz #4
        lda [WP],z
        sta LKTAB+2,x
        inz
        lda [WP],z
        sta LKTAB+3,x
        ldz #C_FLAGS+1          ; (its pose looks flag: $4000)
        lda [WP],z
        and #$40
        sta LKTAB+4,x
.set:   ldz #4
        lda LKSPR
        sta [WP],z
        inz
        lda LKSPR+1
        sta [WP],z
        lda LKPOSE
        beq .flag
        lda #$40
        sta LKPOSE
.flag:  jsr wpisav              ; the Avatar: drawn as a sprite while changed
        bcs .av
        ldz #C_FLAGS+1
        lda [WP],z
        and #$bf
        ora LKPOSE
        sta [WP],z
        bra .done
.av:    lda #$ff                ; LKAV: is the Avatar's look in LKTAB?
        sta OWN
        sta OWN+1
        lda #0
        sta LKAV
        jsr lkfind
        bcc .done
        inc LKAV
.done:  jsr drawview
        lda #10
        jsr tpcadd
        jmp runtalk

; X = OWN's entry in LKTAB (carry set); else carry clear and X a free entry ($FF none)
lkfind: ldx #0
.l:     lda LKTAB,x
        cmp OWN
        bne .n
        lda LKTAB+1,x
        cmp OWN+1
        beq .y
.n:     txa
        clc
        adc #6
        tax
        cpx #96
        bcc .l
        ldx #0
.f:     lda LKTAB,x             ; (0: free)
        ora LKTAB+1,x
        beq .fr
        txa
        clc
        adc #6
        tax
        cpx #96
        bcc .f
        ldx #$ff
.fr:    clc
        rts
.y:     sec
        rts

; EXT 16 NAME who name (8 bytes): its name (the Avatar's: {1} in words too)
xtname: jsr readwho2
        jsr whorec
        bcs .done
        ldz #6
        jsr tword
        sta T3
        stx T4
        ldz #C_NAME
        lda T3
        sta [WP],z
        inz
        lda T4
        sta [WP],z
        jsr wpisav
        bcc .done
        lda T3
        sta AVNAMEN
        lda T4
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

; EXT 17 RES who resurrect where x y hp (14 bytes): heal fully (0) - all its hit points; resurrect (1) - a dead map character
; lives again where it fell (where 0) or at x, y, with all its hit points ($FFFF) or hp (at most all)
xtres:  jsr readwho2
        jsr whorec
        bcc .got
        jmp .done
.got:   ldz #6
        lda [TALKW],z
        bne .res
        ldz #C_FLAGS            ; heal fully: not the dead
        lda [WP],z
        and #4
        lbne .done
        ldz #C_MAXHP
        lda [WP],z
        tax
        inz
        lda [WP],z
        ldz #C_HP+1
        sta [WP],z
        dez
        txa
        sta [WP],z
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #20
        jsr ovcall          ; no ailments (overlay 20 - b1046)
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #7
        jsr ovcall          ; up again if knocked out (overlay 7)
        lbra .done
.res:   jsr wpisav              ; the Avatar: raised (his By Death event - U6GameWindow ResurrectPlayer, b1125)
        bcc .rnp
        jsr avraise
        lbra .done
.rnp:
        ldz #C_FLAGS
        lda [WP],z
        and #4
        lbeq .done
        ldz #0                  ; where it fell: its body there (found before it moves)
        lda [WP],z
        sta RX
        ldz #2
        lda [WP],z
        sta RY
        ldz #7                  ; where: the spot, or where its body lies (where it fell)
        lda [TALKW],z
        beq .hp
        ldz #8
        jsr tword
        ldz #0
        sta [WP],z
        inz
        txa
        sta [WP],z
        ldz #10
        jsr tword
        ldz #2
        sta [WP],z
        inz
        txa
        sta [WP],z
.hp:    jsr bodyback            ; its body gone, what it held its own again (b1046 - bodies.s)
        ldz #C_FLAGS            ; alive, awake
        lda [WP],z
        and #$ff-4-32-16
        sta [WP],z
        ldz #12                 ; its hit points: hp, at most all, at least 1
        jsr tword
        sta T3
        stx T4
        ldz #C_MAXHP+1
        lda [WP],z
        cmp T4
        bcc .all
        bne .h
        dez
        lda [WP],z
        cmp T3
        bcs .h
.all:   ldz #C_MAXHP
        lda [WP],z
        sta T3
        inz
        lda [WP],z
        sta T4
.h:     lda T3
        ora T4
        bne .hs
        inc T3
.hs:    ldz #C_HP
        lda T3
        sta [WP],z
        inz
        lda T4
        sta [WP],z
.done:  jsr drawview
        lda #14
        jsr tpcadd
        jmp runtalk

; the body (the bodies part's body name) at RX, RY on this map: gone (a spare again), what it held carried by WP (its owner code)
bodyback:
        lda #M_BODIES
        jsr part
        ldz #2
        lda [P32],z
        sta BNM
        inz
        lda [P32],z
        sta BNM+1
        jsr jowner              ; its owner code (OWN - JMAP, JIDX from readwho2)
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda #0
        sta BI
        sta BI+1
.l:     lda BI+1
        cmp OBJN+1
        bne .c
        lda BI
        cmp OBJN
.c:     bcc .one
        rts
.one:   ldz #8
        lda [Q32],z
        cmp BNM
        bne .n
        inz
        lda [Q32],z
        cmp BNM+1
        bne .n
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
        cmp RX
        bne .n
        ldz #2
        lda [Q32],z
        cmp RY
        beq .got
.n:     jsr bnext
        bra .l
.got:   ldz #6                  ; the body gone
        lda [Q32],z
        ora #32
        sta [Q32],z
        ldz #8
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
        lda BI                  ; what was in it: carried by WP
        sta BX
        lda BI+1
        sta BX+1
        ldx #3
.p2:    lda OBJS,x
        sta Q32,x
        dex
        bpl .p2
        lda #0
        sta BI
        sta BI+1
.l2:    lda BI+1
        cmp OBJN+1
        bne .c2
        lda BI
        cmp OBJN
.c2:    bcs .o
        ldz #6
        lda [Q32],z
        and #32
        bne .n2
        inz
        lda [Q32],z
        and #1
        beq .n2
        ldz #14
        lda [Q32],z
        cmp BX
        bne .n2
        inz
        lda [Q32],z
        cmp BX+1
        bne .n2
        ldz #6
        lda [Q32],z
        ora #64
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        ldz #14
        lda OWN
        sta [Q32],z
        inz
        lda OWN+1
        sta [Q32],z
.n2:    jsr bnext
        bra .l2
.o:     rts
bnext:  clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     inc BI
        bne .d
        inc BI+1
.d:     rts
BNM:    .word 0
BI:     .word 0
BX:     .word 0
RX:     .byte 0
RY:     .byte 0
OWN:    .word 0
LKOWN:  .byte 0
LKSPR:  .word 0
LKPOSE: .byte 0
; The Avatar raised (Windows' ResurrectPlayer, b1125): only when dead - alive, up, full health, no ailments, the death music over
avraise:
        lda AVDEAD
        bne .go
        rts
.go:    lda #0
        sta AVDEAD
        sta AVDOWN
        lda AVREC+C_MAXHP
        sta AVREC+C_HP
        lda AVREC+C_MAXHP+1
        sta AVREC+C_HP+1
        lda #<(OV+15)           ; no ailments (overlay 20 ailclear: WP the Avatar)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #20
        jsr ovcall
        lda #<(OV+33)           ; the death music over, the map's own sound again (overlay 24)
        sta OVTGT
        lda #>(OV+33)
        sta OVTGT+1
        lda #24
        jsr ovcall
        lda MODE                ; no key wait for the title any more
        cmp #7
        bne .m
        lda #0
        sta MODE
.m:     jsr drawview
        lda #<(OV+6)            ; the Carried Items grid again (overlay 8)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #8
        jmp ovcall
