; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 10 - things carried and inside (the IIgs's ext.s): EXT 23 COUNT
; (Count Items), 24 INSIDE (Items Inside). b938. An object: 16 bytes - x, y, sprite, flags (32 gone, 64 carried, 128 a
; container, 256 inside: the top 4 bits its map), name, other, icon, in (carried: its owner's code; inside: the bag's number).
        jmp xtcount
        jmp xtinside

; Q32 = object A (low), X (high): OBJS + it x 16
objat:  sta T3
        stx T4
        ldy #4
.s:     asl T3
        rol T4
        dey
        bne .s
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
        rts

; object CTI: CTOWN = who carries it at the top (through the bags holding it: their owner code; $FFFE on the map); CTIN not 0
; if CTBOX (an object's number) holds it at some level. Q32 left on object CTI.
ctholder:
        lda #0
        sta CTIN
        lda CTI
        sta CTJ
        lda CTI+1
        sta CTJ+1
        lda #10                 ; (bags in bags: at most 10 deep)
        sta CTD
.up:    lda CTJ
        ldx CTJ+1
        jsr objat
        ldz #7                  ; inside (256)?
        lda [Q32],z
        and #1
        beq .top
        ldz #14                 ; the bag
        lda [Q32],z
        sta CTJ
        inz
        lda [Q32],z
        sta CTJ+1
        lda CTJ
        cmp CTBOX
        bne .nb
        lda CTJ+1
        cmp CTBOX+1
        bne .nb
        inc CTIN
.nb:    dec CTD
        bne .up
.top:   ldz #6                  ; carried (not gone): its owner; else on the map
        lda [Q32],z
        and #32+64
        cmp #64
        beq .car
        lda #$fe
        sta CTOWN
        lda #$ff
        sta CTOWN+1
        bra .s
.car:   ldz #14
        lda [Q32],z
        sta CTOWN
        inz
        lda [Q32],z
        sta CTOWN+1
.s:     lda CTI
        ldx CTI+1
        jmp objat

; the owner code of whom (JMAP, JIDX): $FFFF the Avatar, else $8000 | map x 64 | place
jowner: lda JMAP
        and JMAP+1
        cmp #$ff
        bne .c
        lda #$ff
        sta CTCODE
        sta CTCODE+1
        rts
.c:     lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta CTCODE
        lda JMAP
        lsr a
        lsr a
        ora #$80
        sta CTCODE+1
        rts

; carry set: the container on this map at AOX, AOY - CTBOX its number
tcbox:  lda #0
        sta CTI
        sta CTI+1
.l:     lda CTI+1
        cmp OBJN+1
        bcc .in
        bne .no
        lda CTI
        cmp OBJN
        bcs .no
.in:    lda CTI
        ldx CTI+1
        jsr objat
        ldz #6                  ; a container, not gone, carried or inside, on this map
        lda [Q32],z
        and #128+32+64
        cmp #128
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp AOX
        bne .n
        ldz #2
        lda [Q32],z
        cmp AOY
        bne .n
        lda CTI
        sta CTBOX
        lda CTI+1
        sta CTBOX+1
        sec
        rts
.n:     inc CTI
        bne .l
        inc CTI+1
        bra .l
.no:    clc
        rts

; EXT 23 COUNT var name mode who x y (15 bytes): how many things of that name the one carries (mode 0, bags too), the party
; (1 - the Avatar till the party's port) or a container on the map at x, y (2): into the variable
xtcount:
        ldz #2
        jsr tword
        sta CTVAR
        stx CTVAR+1
        ldz #4
        jsr tword
        sta CTNAME
        stx CTNAME+1
        ldz #6
        lda [TALKW],z
        sta CTMODE
        ldz #7
        jsr readwhoz
        ldz #11
        lda [TALKW],z
        sta AOX
        ldz #13
        lda [TALKW],z
        sta AOY
        jsr jowner
        lda #$ff
        sta CTBOX
        sta CTBOX+1
        lda #0
        sta CTN
        sta CTN+1
        lda CTMODE
        cmp #2
        bne .go
        jsr tcbox               ; the container
        bcs .go
        jmp .put
.go:    lda #0
        sta CTI
        sta CTI+1
.l:     lda CTI+1
        cmp OBJN+1
        bcc .in
        lbne .put
        lda CTI
        cmp OBJN
        bcs .put
.in:    lda CTI
        ldx CTI+1
        jsr objat
        ldz #6
        lda [Q32],z
        and #32
        bne .n
        ldz #8
        lda [Q32],z
        cmp CTNAME
        bne .n
        inz
        lda [Q32],z
        cmp CTNAME+1
        bne .n
        jsr ctholder
        lda CTMODE
        cmp #2
        bne .nc
        lda CTIN                ; in the container
        beq .n
        bra .yes
.nc:    lda CTOWN               ; on the map: no
        cmp #$fe
        bne .ow
        lda CTOWN+1
        cmp #$ff
        beq .n
.ow:    lda CTMODE
        bne .party
        lda CTOWN               ; the one's
        cmp CTCODE
        bne .n
        lda CTOWN+1
        cmp CTCODE+1
        bne .n
        bra .yes
.party: lda CTOWN               ; the party's: the Avatar's (the members' with the party's port)
        and CTOWN+1
        cmp #$ff
        bne .n
.yes:   inc CTN
        bne .n
        inc CTN+1
.n:     inc CTI
        lbne .l
        inc CTI+1
        jmp .l
.put:   lda CTVAR
        sta T3
        lda CTVAR+1
        sta T4
        lda CTN
        sta EXA
        lda CTN+1
        sta EXA+1
        jsr setvarnum
        lda #15
        jsr tpcadd
        jmp runtalk

; EXT 24 INSIDE who bag name var remove (13 bytes): how many things of that name ($FFFF: anything) are in a bag of that name
; the one carries: into the variable; remove 1: they are taken away
xtinside:
        jsr readwho2
        ldz #6
        jsr tword
        sta INBAG
        stx INBAG+1
        ldz #8
        jsr tword
        sta CTNAME
        stx CTNAME+1
        ldz #10
        jsr tword
        sta CTVAR
        stx CTVAR+1
        ldz #12
        lda [TALKW],z
        sta INREM
        jsr jowner
        lda #0
        sta CTN
        sta CTN+1
        sta INI
        sta INI+1
.b:     lda INI+1               ; each bag of that name they carry
        cmp OBJN+1
        bcc .bin
        lbne .put
        lda INI
        cmp OBJN
        lbcs .put
.bin:   lda INI
        ldx INI+1
        jsr objat
        ldz #6
        lda [Q32],z
        and #32
        lbne .nb
        ldz #8
        lda [Q32],z
        cmp INBAG
        lbne .nb
        inz
        lda [Q32],z
        cmp INBAG+1
        lbne .nb
        lda INI
        sta CTI
        lda INI+1
        sta CTI+1
        jsr ctholder
        lda CTOWN
        cmp CTCODE
        lbne .nb
        lda CTOWN+1
        cmp CTCODE+1
        lbne .nb
        lda INI                 ; what is in it (at any level)
        sta CTBOX
        lda INI+1
        sta CTBOX+1
        lda #0
        sta CTI
        sta CTI+1
.l:     lda CTI+1
        cmp OBJN+1
        bcc .in
        bne .nb
        lda CTI
        cmp OBJN
        bcs .nb
.in:    lda CTI
        ldx CTI+1
        jsr objat
        ldz #6
        lda [Q32],z
        and #32
        bne .n
        inz
        lda [Q32],z
        and #1                  ; inside
        beq .n
        lda CTNAME
        and CTNAME+1
        cmp #$ff
        beq .any
        ldz #8
        lda [Q32],z
        cmp CTNAME
        bne .n
        inz
        lda [Q32],z
        cmp CTNAME+1
        bne .n
.any:   jsr ctholder
        lda CTIN
        beq .n
        inc CTN
        bne .r
        inc CTN+1
.r:     lda INREM
        beq .n
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
.n:     inc CTI
        bne .l
        inc CTI+1
        bra .l
.nb:    inc INI
        bne .b2
        inc INI+1
.b2:    jmp .b
.put:   lda CTVAR
        sta T3
        lda CTVAR+1
        sta T4
        lda CTN
        sta EXA
        lda CTN+1
        sta EXA+1
        jsr setvarnum
        lda #13
        jsr tpcadd
        jmp runtalk

CTVAR:  .word 0
CTNAME: .word 0
CTMODE: .byte 0
CTCODE: .word 0
CTBOX:  .word 0
CTN:    .word 0
CTI:    .word 0
CTJ:    .word 0
CTD:    .byte 0
CTIN:   .byte 0
CTOWN:  .word 0
AOX:    .byte 0
AOY:    .byte 0
INBAG:  .word 0
INREM:  .byte 0
INI:    .word 0
