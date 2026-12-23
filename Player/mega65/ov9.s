; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 9 - people (the IIgs's ext.s): EXT 15 LOOK (Change Look), 16 NAME
; (Change Name), 17 RES (Resurrect / Heal Fully). b937. (Bodies, ailments, knocked out: with their ports - a resurrected one
; rises where it fell or at the spot.)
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
.done:  lda #8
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
        lbra .done
.res:   jsr wpisav              ; (not the Avatar: its death ends the game)
        lbcs .done
        ldz #C_FLAGS
        lda [WP],z
        and #4
        beq .done
        ldz #7                  ; where: the spot, or where it fell (its own place)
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
.hp:    ldz #C_FLAGS            ; alive, awake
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

OWN:    .word 0
LKOWN:  .byte 0
LKSPR:  .word 0
LKPOSE: .byte 0
