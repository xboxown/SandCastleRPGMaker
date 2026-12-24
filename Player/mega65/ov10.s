; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 10 - things carried and inside (the IIgs's ext.s): EXT 23 COUNT
; (Count Items), 24 INSIDE (Items Inside). b938. An object: 16 bytes - x, y, sprite, flags (32 gone, 64 carried, 128 a
; container, 256 inside: the top 4 bits its map), name, other, icon, in (carried: its owner's code; inside: the bag's number).
        jmp xtcount
        jmp xtinside
        jmp xtsetbox            ; +6 EXT 27
        jmp xtareafind          ; +9 EXT 28
        jmp xtareadel           ; +12 EXT 29
        jmp xtfindthing         ; +15 EXT 31
        jmp xtthinginfo         ; +18 EXT 32
        jmp xtareahurt          ; +21 EXT 30

; EXT 30 AREAHURT amountvar type affects mode who x y cellsvar (17 bytes; ext.s XtAreaHurt): everyone round the area but Who
; takes the amount (overlay 7's hurt: told; it can kill); affects 1 - Who's enemies (the hostile ones if Who is the Avatar,
; else the Avatar and the friendly ones), 2 - only those with a rule for the type (the damage types' rules: with their
; port - none yet, so no one).
xtareahurt:
        ldz #2
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA
        sta AHAMT
        ldz #5
        lda [TALKW],z
        sta AHAFF
        ldz #6
        jsr arcentre
        bcs .go
        jmp .done
.go:    lda #$ff                ; Who (never hurt): a spot / this object - no one
        sta AHBY
        sta AHBY+1
        sta AHBY+2
        lda #0
        sta AHBYAV
        lda ARMODE
        bne .bk
        ldx #2
.k:     lda WP,x
        sta AHBY,x
        dex
        bpl .k
        jsr wpisav
        bcc .bk
        inc AHBYAV
.bk:    lda PX                  ; the Avatar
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
        jsr ahone
        ldx #3                  ; the map's characters
.p:     lda CHRS,x
        sta AHCP,x
        dex
        bpl .p
        lda CHRN
        sta AHN
        lda CHRN+1
        sta AHN+1
.l:     lda AHN
        ora AHN+1
        beq .d
        ldx #3
.w:     lda AHCP,x
        sta WP,x
        dex
        bpl .w
        jsr ahone
        clc
        lda AHCP
        adc #64
        sta AHCP
        bcc .c
        inc AHCP+1
        bne .c
        inc AHCP+2
.c:     lda AHN
        bne .dn
        dec AHN+1
.dn:    dec AHN
        bra .l
.d:     jsr drawview
.done:  lda #17
        jsr tpcadd
        jmp runtalk
; WP struck if in the area, alive, not Who, and as Affects says
ahone:  lda WP                  ; not Who
        cmp AHBY
        bne .nb
        lda WP+1
        cmp AHBY+1
        bne .nb
        lda WP+2
        cmp AHBY+2
        bne .nb
        rts
.nb:    ldz #6
        lda [WP],z
        and #4
        beq .alive
        rts
.alive: ldz #0                  ; in the area
        lda [WP],z
        sec
        sbc ARX
        jsr absb
        cmp ARR
        beq .x
        bcs .o
.x:     ldz #2
        lda [WP],z
        sec
        sbc ARY
        jsr absb
        cmp ARR
        beq .y
        bcs .o
.y:     lda AHAFF
        beq .hit
        cmp #2
        beq .o                  ; (no rules yet)
        jsr wpisav              ; Who's enemies
        bcs .party
        ldz #6
        lda [WP],z
        and #2
        beq .friend
        lda AHBYAV              ; a hostile one: an enemy of the Avatar's side
        bne .hit
        rts
.friend: lda AHBYAV
        beq .hit
        rts
.party: lda AHBYAV
        beq .hit
.o:     rts
.hit:   lda AHAMT
        beq .o
        sta OVA
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #7
        jmp ovcall
absb:   bpl .p
        eor #$ff
        clc
        adc #1
.p:     rts
AHAMT:  .byte 0
AHAFF:  .byte 0
AHBY:   .fill 3
AHBYAV: .byte 0
AHCP:   .fill 4
AHN:    .word 0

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
; (1 - the Avatar and the members) or a container on the map at x, y (2): into the variable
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
.party: lda CTOWN               ; the party's: the Avatar's or a member's (b1045)
        and CTOWN+1
        cmp #$ff
        beq .yes
        jsr ismember
        bcc .n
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

; ---- EXT 27 SETBOX x y boxname empty name sprite icon flags other count (20 bytes): the container of that name at x, y:
; emptied first if asked (everything in it, at any depth, gone); then that many of the thing ($FFFF name: none) put in it
xtsetbox:
        ldz #2
        lda [TALKW],z
        sta AOX
        ldz #4
        lda [TALKW],z
        sta AOY
        ldz #6
        jsr tword
        sta CTNAME
        stx CTNAME+1
        jsr thingat             ; the container (CTBOX)
        bcs .got
        jmp .done
.got:   ldz #9                  ; name, sprite, icon, flags, other
        ldx #0
.r:     lda [TALKW],z
        sta CONAME,x
        inz
        inx
        cpx #10
        bne .r
        lda [TALKW],z
        sta CON
        ldz #8
        lda [TALKW],z
        beq .put
        lda #0                  ; empty it: all in it gone
        sta CTI
        sta CTI+1
.e:     jsr .more
        bcc .put
        lda CTI
        ldx CTI+1
        jsr objat
        ldz #6
        lda [Q32],z
        and #32
        bne .en
        inz
        lda [Q32],z
        and #1
        beq .en
        jsr ctholder
        lda CTIN
        beq .en
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
.en:    inc CTI
        bne .e
        inc CTI+1
        bra .e
.put:   lda CONAME
        and CONAME+1
        cmp #$ff
        lbeq .done
.one:   lda CON
        lbeq .done
        lda #0                  ; a spare slot
        sta CTI
        sta CTI+1
.s:     jsr .more
        lbcc .done
        lda CTI
        ldx CTI+1
        jsr objat
        ldz #6
        lda [Q32],z
        and #32
        lbeq .sn
        ldz #8
        lda [Q32],z
        and #$ff
        inz
        and [Q32],z
        cmp #$ff
        bne .sn
        ldz #0                  ; in the container
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        sta [Q32],z
        inz
        sta [Q32],z
        ldz #4
        lda COSPR
        sta [Q32],z
        inz
        lda COSPR+1
        sta [Q32],z
        inz
        lda COFLAGS
        and #$ff-32-64
        sta [Q32],z
        inz
        lda COFLAGS+1
        and #$0e
        ora #1                  ; (256: inside)
        sta [Q32],z
        inz
        lda CONAME
        sta [Q32],z
        inz
        lda CONAME+1
        sta [Q32],z
        inz
        lda COOTHER
        sta [Q32],z
        inz
        lda COOTHER+1
        sta [Q32],z
        inz
        lda COICON
        sta [Q32],z
        inz
        lda COICON+1
        sta [Q32],z
        inz
        lda CTBOX
        sta [Q32],z
        inz
        lda CTBOX+1
        sta [Q32],z
        dec CON
        lbra .one
.sn:    inc CTI
        lbne .s
        inc CTI+1
        lbra .s
.done:  lda #20
        jsr tpcadd
        jmp runtalk
; carry set while CTI < OBJN
.more:  lda CTI+1
        cmp OBJN+1
        bcc .y
        bne .n
        lda CTI
        cmp OBJN
        bcs .n
.y:     sec
        rts
.n:     clc
        rts

; carry set: the thing named CTNAME on this map (not gone, carried, inside) at AOX, AOY - CTBOX its number
thingat:
        lda #0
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
        jsr onmap
        bcc .n
        ldz #8
        lda [Q32],z
        cmp CTNAME
        bne .n
        inz
        lda [Q32],z
        cmp CTNAME+1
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
; carry set: Q32's object is on this map (not gone, carried or inside)
onmap:  ldz #6
        lda [Q32],z
        and #32+64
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

; ---- the area: mode (0 who, 1 a spot, 2 this object), who (4), x, y, cells var at Z: ARX, ARY the centre, ARR the cells
; (carry set: there is one)
arcentre:
        lda [TALKW],z
        sta ARMODE
        inz
        phz
        jsr readwhoz
        plz
        inz
        inz
        inz
        inz
        lda [TALKW],z
        sta ARX
        inz
        inz
        lda [TALKW],z
        sta ARY
        inz
        inz
        jsr tword               ; the cells: a variable's
        sta T3
        stx T4
        jsr getvar
        lda EXA+1
        bmi .z
        bne .big
        lda EXA
        bra .r
.big:   lda #255
        bra .r
.z:     lda #0
.r:     sta ARR
        lda ARMODE
        cmp #1
        beq .yes
        cmp #2
        bne .who
        lda SELFREC+2           ; this object: where it lies
        ora SELFREC+3
        beq .no
        ldx #3
.sc:    lda SELFREC,x
        sta FP32,x
        dex
        bpl .sc
        ldz #0
        lda [FP32],z
        sta ARX
        ldz #2
        lda [FP32],z
        sta ARY
        bra .yes
.who:   jsr whorec
        bcs .no
        jsr wpisav
        bcc .w
        lda PX
        sta ARX
        lda PY
        sta ARY
        bra .yes
.w:     ldz #0
        lda [WP],z
        sta ARX
        ldz #2
        lda [WP],z
        sta ARY
.yes:   sec
        rts
.no:    clc
        rts
; each thing on this map in the area, of the name ARNAME ($FFFF any), lit only if ARLIT: ARDO (0 count, 1 gone - at most
; ARMOST, 0 all) - ARN how many
arthings:
        lda #0
        sta ARN
        sta CTI
        sta CTI+1
.l:     lda CTI+1
        cmp OBJN+1
        bcc .one
        bne .x
        lda CTI
        cmp OBJN
        bcc .one
.x:     rts
.one:   lda CTI
        ldx CTI+1
        jsr objat
        jsr onmap
        lbcc .n
        lda ARNAME
        and ARNAME+1
        cmp #$ff
        beq .nm
        ldz #8
        lda [Q32],z
        cmp ARNAME
        bne .n
        inz
        lda [Q32],z
        cmp ARNAME+1
        bne .n
.nm:    lda ARLIT
        beq .lt
        ldz #11                 ; a light ($F000-$FFFB, bits $0E00 clear), lit ($0100)
        lda [Q32],z
        cmp #$f0
        bcc .n
        tax
        dez
        lda [Q32],z
        cpx #$ff
        bne .l1
        cmp #$fc
        bcs .n
.l1:    txa
        and #$0f
        cmp #1                  ; ($0E00 clear, $0100 set: the high byte's low nibble 1)
        bne .n
.lt:    ldz #0
        lda [Q32],z
        sec
        sbc ARX
        jsr absa
        cmp ARR
        beq .x1
        bcs .n
.x1:    ldz #2
        lda [Q32],z
        sec
        sbc ARY
        jsr absa
        cmp ARR
        beq .y1
        bcs .n
.y1:    inc ARN
        lda ARDO
        beq .n
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
        lda ARMOST
        beq .n
        cmp ARN
        bne .n
        rts
.n:     inc CTI
        bne .l2
        inc CTI+1
.l2:    jmp .l
absa:   bpl .p
        eor #$ff
        clc
        adc #1
.p:     rts

; EXT 28 AREAFIND var name lit mode who x y cellsvar (18 bytes): how many things around into the variable
xtareafind:
        ldz #2
        jsr tword
        sta CTVAR
        stx CTVAR+1
        ldz #4
        jsr tword
        sta ARNAME
        stx ARNAME+1
        ldz #6
        lda [TALKW],z
        sta ARLIT
        ldz #7
        jsr arcentre
        lda #0
        sta ARN
        bcc .put
        lda #0
        sta ARDO
        jsr arthings
.put:   lda CTVAR
        sta T3
        lda CTVAR+1
        sta T4
        lda ARN
        sta EXA
        lda #0
        sta EXA+1
        jsr setvarnum
        lda #18
        jsr tpcadd
        jmp runtalk

; EXT 29 AREADEL name lit mostvar mode who x y cellsvar (18 bytes): those things gone for good
xtareadel:
        ldz #2
        jsr tword
        sta ARNAME
        stx ARNAME+1
        ldz #4
        lda [TALKW],z
        sta ARLIT
        ldz #5
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA+1
        bmi .z
        bne .b
        lda EXA
        bra .m
.b:     lda #255
        bra .m
.z:     lda #0
.m:     sta ARMOST
        ldz #7
        jsr arcentre
        bcc .done
        lda #1
        sta ARDO
        jsr arthings
        jsr drawview
.done:  lda #18
        jsr tpcadd
        jmp runtalk

; carry set: the owner code CTOWN is a party member's ($8000 + map x 64 + place: their P_MAP 58, P_IDX 60)
ismember:
        ldx PARTYN
        beq .no
        ldx #3
.p:     lda PARTYP,x
        sta MB32,x
        dex
        bpl .p
        lda PARTYN
        sta MBN
.l:     ldz #58
        lda [MB32],z
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ldz #60
        ora [MB32],z
        cmp CTOWN
        bne .n
        ldz #58
        lda [MB32],z
        lsr a
        lsr a
        ora #$80
        cmp CTOWN+1
        bne .n
        sec
        rts
.n:     clc
        lda MB32
        adc #64
        sta MB32
        bcc .c
        inc MB32+1
.c:     dec MBN
        bne .l
.no:    clc
        rts
; FTFOUND = the body (a thing named the bodies part's body name) at AOX, AOY on this map, not gone
findbody:
        lda #M_BODIES
        jsr part
        ldz #2
        lda [P32],z
        sta BDNM
        inz
        lda [P32],z
        sta BDNM+1
        lda #0
        sta CTI
        sta CTI+1
.l:     lda CTI+1
        cmp OBJN+1
        bne .c
        lda CTI
        cmp OBJN
.c:     bcs .o
        lda CTI                 ; its record: OBJS + i x 16
        sta T3
        lda CTI+1
        sta T4
        ldx #4
.m:     asl T3
        rol T4
        dex
        bne .m
        clc
        lda OBJS
        adc T3
        sta MB32
        lda OBJS+1
        adc T4
        sta MB32+1
        lda OBJS+2
        adc #0
        sta MB32+2
        lda OBJS+3
        sta MB32+3
        ldz #8
        lda [MB32],z
        cmp BDNM
        bne .n
        inz
        lda [MB32],z
        cmp BDNM+1
        bne .n
        ldz #6                  ; on this map, not gone, not carried / inside
        lda [MB32],z
        and #96
        bne .n
        inz
        lda [MB32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [MB32],z
        cmp AOX
        bne .n
        ldz #2
        lda [MB32],z
        cmp AOY
        bne .n
        lda CTI
        sta FTFOUND
        lda CTI+1
        sta FTFOUND+1
.o:     rts
.n:     inc CTI
        lbne .l
        inc CTI+1
        lbra .l
MB32 = $bc
MBN:    .byte 0
BDNM:   .word 0

; EXT 31 FINDTHING mode who x y name var (15 bytes): its handle (the object's number; -1 none) into the variable. Mode 0: the
; body of a dead character (the bodies part's body name where it fell); 1: the nearest of the thing to someone; 2: the nearest to the
; spot; 3: the thing at the spot (the one on top: the last there)
xtfindthing:
        ldz #2
        lda [TALKW],z
        sta FTMODE
        ldz #3
        jsr readwhoz
        ldz #7
        lda [TALKW],z
        sta AOX
        ldz #9
        lda [TALKW],z
        sta AOY
        ldz #11
        jsr tword
        sta CTNAME
        stx CTNAME+1
        ldz #13
        jsr tword
        sta CTVAR
        stx CTVAR+1
        lda #$ff
        sta FTFOUND
        sta FTFOUND+1
        lda FTMODE
        cmp #2
        bcs .spot
        jsr whorec              ; someone: where they are
        lbcs .put
        jsr wpisav
        bcc .w
        lda PX
        sta AOX
        lda PY
        sta AOY
        bra .wd
.w:     ldz #0
        lda [WP],z
        sta AOX
        ldz #2
        lda [WP],z
        sta AOY
.wd:    lda FTMODE
        bne .near
        ldz #6                  ; the body: only of the dead (b1045 - bodies.s BodyNm where it fell)
        lda [WP],z
        and #4
        lbeq .put
        jsr findbody
        lbra .put
.spot:  cmp #3
        lbeq .top
.near:  lda #$ff                ; the nearest of that name on this map
        sta FTBEST
        lda #0
        sta CTI
        sta CTI+1
.nl:    lda CTI+1
        cmp OBJN+1
        bcc .ni
        lbne .put
        lda CTI
        cmp OBJN
        lbcs .put
.ni:    lda CTI
        ldx CTI+1
        jsr objat
        jsr onmap
        bcc .nn
        ldz #8
        lda [Q32],z
        cmp CTNAME
        bne .nn
        inz
        lda [Q32],z
        cmp CTNAME+1
        bne .nn
        ldz #0
        lda [Q32],z
        sec
        sbc AOX
        jsr absa
        sta T5
        ldz #2
        lda [Q32],z
        sec
        sbc AOY
        jsr absa
        cmp T5
        bcs .mx
        lda T5
.mx:    cmp FTBEST
        bcs .nn
        sta FTBEST
        lda CTI
        sta FTFOUND
        lda CTI+1
        sta FTFOUND+1
.nn:    inc CTI
        bne .nl
        inc CTI+1
        bra .nl
.top:   lda #0                  ; the last thing at the spot
        sta CTI
        sta CTI+1
.tl:    lda CTI+1
        cmp OBJN+1
        bcc .ti
        bne .put
        lda CTI
        cmp OBJN
        bcs .put
.ti:    lda CTI
        ldx CTI+1
        jsr objat
        jsr onmap
        bcc .tn
        ldz #0
        lda [Q32],z
        cmp AOX
        bne .tn
        ldz #2
        lda [Q32],z
        cmp AOY
        bne .tn
        lda CTI
        sta FTFOUND
        lda CTI+1
        sta FTFOUND+1
.tn:    inc CTI
        bne .tl
        inc CTI+1
        bra .tl
.put:   lda CTVAR
        sta T3
        lda CTVAR+1
        sta T4
        lda FTFOUND
        sta EXA
        lda FTFOUND+1
        sta EXA+1
        jsr setvarnum
        lda #15
        jsr tpcadd
        jmp runtalk

; EXT 32 THINGINFO handlevar xvar yvar floorvar namevar (12 bytes): where the thing is and its name ($FFFF: not wanted); -1
; and an empty name when it isn't on the map any more
xtthinginfo:
        ldz #2                  ; the handle (its variable)
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA+1
        bmi .off
        lda EXA
        ldx EXA+1
        cpx OBJN+1
        bcc .ok
        bne .off
        cmp OBJN
        bcs .off
.ok:    jsr objat
        jsr onmap
        bcc .off
        ldz #0
        lda [Q32],z
        sta TIX
        lda #0
        sta TIX+1
        sta TIY+1
        sta TIF+1
        ldz #2
        lda [Q32],z
        sta TIY
        lda #1
        sta TIF
        sta TIFOUND
        ldz #8
        lda [Q32],z
        sta TINAME
        inz
        lda [Q32],z
        sta TINAME+1
        bra .w
.off:   lda #$ff
        sta TIX
        sta TIX+1
        sta TIY
        sta TIY+1
        sta TIF
        sta TIF+1
        lda #0
        sta TIFOUND
.w:     ldz #4
        lda #<TIX
        jsr .st
        ldz #6
        lda #<TIY
        jsr .st
        ldz #8
        lda #<TIF
        jsr .st
        ldz #10                 ; its name (a text)
        jsr tword
        cmp #$ff
        bne .nm
        cpx #$ff
        beq .done
.nm:    sta CTVAR
        stx CTVAR+1
        lda TIFOUND
        beq .empty
        lda TINAME
        ldx TINAME+1
        ldy #1
        jsr strof
        ldx #3
.fp:    lda TP32,x
        sta FP32,x
        dex
        bpl .fp
        lda #0
        ldx #45
        jsr txcall              ; (overlay 4: EXA, PTAG 1)
        bra .sv
.empty: lda #0
        sta EXA
        sta EXA+1
        lda #1
        sta PTAG
.sv:    lda CTVAR
        sta T3
        lda CTVAR+1
        sta T4
        lda #9                  ; (a text: its own slot - overlay 4)
        ldx #9
        jsr txcall
.done:  lda #12
        jsr tpcadd
        jmp runtalk
; the variable at Z ($FFFF: none) = the number at TIX + (A - <TIX)
.st:    sec
        sbc #<TIX
        sta T5
        jsr tword
        cmp #$ff
        bne .s1
        cpx #$ff
        beq .so
.s1:    sta T3
        stx T4
        ldx T5
        lda TIX,x
        sta EXA
        lda TIX+1,x
        sta EXA+1
        jmp setvarnum
.so:    rts

CONAME: .word 0                 ; (in this order: name, sprite, icon, flags, other)
COSPR:  .word 0
COICON: .word 0
COFLAGS: .word 0
COOTHER: .word 0
CON:    .byte 0
ARMODE: .byte 0
ARX:    .byte 0
ARY:    .byte 0
ARR:    .byte 0
ARN:    .byte 0
ARDO:   .byte 0
ARMOST: .byte 0
ARLIT:  .byte 0
ARNAME: .word 0
FTMODE: .byte 0
FTBEST: .byte 0
FTFOUND: .word 0
TIX:    .word 0
TIY:    .word 0
TIF:    .word 0
TIFOUND: .byte 0
TINAME: .word 0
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
