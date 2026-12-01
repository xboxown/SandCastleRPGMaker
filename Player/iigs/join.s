; Sandcastle RPG Maker - Apple IIgs player: monsters that join, as the Windows Ultima 6 engine (U6GameWindow.Joining.cs -
; Ultima 6's and Martian Dreams' slimes, Exult's Slime_actor): a monster set to split (Character Editor > Health > Joining)
; that survives a hit, 1 chance in 2, makes another of its kind beside it - one of its map's spares (absent copies the
; editor adds, flags 4 + $8000); and its joined look: a frame by which sides have one of its kind next to it (2 north, 4
; east, 8 south, 16 west) and 1 a wobble. GAME.DAT (after the doors): u16 kinds, each name, flags (1 splits), its joined
; look's first sprite of 32 ($FFFF none).

ParseJoin:
        lda [Ptr]
        sta JnN
        lda #2
        jsr AddPtr
        lda JnN                 ; 6 bytes each
        asl a
        sta T4
        asl a
        clc
        adc T4
        sta T4
        ldy #0
.l:     cpy T4
        bcs .d
        lda [Ptr],y
        sta JnTab,y
        iny
        iny
        bra .l
.d:     lda T4
        jsr AddPtr
        lda [Ptr]               ; the rules: 16 bytes each (JnRules)
        cmp #17
        bcc .rn
        lda #16
.rn:    sta JrN
        lda #2
        jsr AddPtr
        lda JrN
        asl a
        asl a
        asl a
        asl a
        sta T4
        ldy #0
.r:     cpy T4
        bcs .rd
        lda [Ptr],y
        sta JrTab,y
        iny
        iny
        bra .r
.rd:    lda T4
        jsr AddPtr
        ldx #0                  ; none waiting
.z:     stz JrNext,x
        stz JrUnd,x             ; none joining
        inx
        inx
        cpx #32
        bcc .z
        jmp ParseWorn           ; (worn.s)

; A = a name: carry set, X = its place in JnTab.
JoinKind:
        sta JnNm
        ldx #0
        ldy JnN
.l:     cpy #0
        beq .no
        lda JnTab,x
        cmp JnNm
        beq .yes
        inx
        inx
        inx
        inx
        inx
        inx
        dey
        bra .l
.yes:   sec
        rts
.no:    clc
        rts

; DrawCharacters: the character at ItemPtr - carry set and A = its joined look's sprite (by its neighbours of its kind).
JoinedLook:
        lda JnN
        bne .go
        clc
        rts
.go:    ldy #C_NAME
        lda [ItemPtr],y
        jsr JoinKind
        bcs .fb1
        brl .no
.fb1:
        lda JnTab+4,x
        cmp #$FFFF
        bne .fb2
        brl .no
.fb2:
        sta JnFirst
        ldy #C_NAME
        lda [ItemPtr],y
        sta JnNm
        lda [ItemPtr]
        sta JnX
        ldy #2
        lda [ItemPtr],y
        sta JnY
        lda JnX                 ; a wobble as it goes
        clc
        adc JnY
        and #1
        sta JnMask
        lda ItemPtr
        sta JnP
        lda ItemPtr+2
        sta JnP+2
        lda ChrPtr
        sta JnQ
        lda ChrPtr+2
        sta JnQ+2
        lda ChrCount
        sta JnLeft
.l:     lda JnLeft
        bne .fb3
        brl .d
.fb3:
        lda JnQ
        sta ItemPtr
        lda JnQ+2
        sta ItemPtr+2
        ldy #C_FLAGS
        lda [ItemPtr],y
        and #4
        bne .n
        ldy #C_NAME
        lda [ItemPtr],y
        cmp JnNm
        bne .n
        lda [ItemPtr]           ; beside it: which side
        sec
        sbc JnX
        sta JnDX
        ldy #2
        lda [ItemPtr],y
        sec
        sbc JnY
        sta JnDY
        lda JnDX
        bne .sx
        lda JnDY
        cmp #$FFFF
        bne .s1
        lda #2                  ; north
        bra .set
.s1:    cmp #1
        bne .n
        lda #8                  ; south
        bra .set
.sx:    lda JnDY
        bne .n
        lda JnDX
        cmp #1
        bne .w
        lda #4                  ; east
        bra .set
.w:     cmp #$FFFF
        bne .n
        lda #16                 ; west
.set:   ora JnMask
        sta JnMask
.n:     clc
        lda JnQ
        adc #64
        sta JnQ
        lda JnQ+2
        adc #0
        sta JnQ+2
        dec JnLeft
        brl .l
.d:     lda JnP
        sta ItemPtr
        lda JnP+2
        sta ItemPtr+2
        lda JnFirst
        clc
        adc JnMask
        sec
        rts
.no:    clc
        rts

; A blow DefP survived: a monster that splits, 1 chance in 2, has another of its kind appear beside it (a spare of its
; map's: absent, flags 4 + $8000). Never the Avatar or a member.
MaybeSplit:
        lda JnN
        bne .fb5
        brl .o
.fb5:
        lda DefP
        jsr RecIsAvatar         ; (solo.s)
        bcs .o
        lda DefP+2
        cmp MyBank
        beq .o                  ; (a member: the party's records are in this bank)
        ldy #C_NAME
        lda [DefP],y
        jsr JoinKind
        bcc .o
        lda JnTab+2,x
        and #1
        beq .o
        lda #2
        jsr Random
        cmp #0
        bne .o
        ldy #C_NAME
        lda [DefP],y
        sta JnNm
        jmp JnAppear
.o:     rts
; A spare of kind JnNm (absent: flags 4 + $8000) appears on a free cell round DefP's (none free, no spare: nothing).
JnAppear:
        lda ChrPtr              ; a spare of its kind
        sta JnQ
        lda ChrPtr+2
        sta JnQ+2
        lda ChrCount
        sta JnLeft
.l:     lda JnLeft
        beq .o
        lda JnQ
        sta WP
        lda JnQ+2
        sta WP+2
        ldy #C_FLAGS
        lda [WP],y
        and #$8000+4
        cmp #$8000+4
        bne .n
        ldy #C_NAME
        lda [WP],y
        cmp JnNm
        beq .spare
.n:     clc
        lda JnQ
        adc #64
        sta JnQ
        lda JnQ+2
        adc #0
        sta JnQ+2
        dec JnLeft
        bra .l
.o:     rts
.spare: stz JnK                 ; a free cell round the one hit
.r:     lda JnK
        cmp #8
        bcs .o
        asl a
        tax
        lda [DefP]
        clc
        adc JnRX,x
        sta JnX
        ldy #2
        lda [DefP],y
        clc
        adc JnRY,x
        sta JnY
        inc JnK
        lda JnX
        cmp PX
        bne .t
        lda JnY
        cmp PY
        beq .r
.t:     ldx JnX
        ldy JnY
        jsr MapTile
        cmp #$FFFF
        beq .r
        tay
        lda [FlagsPtr],y
        and #1
        beq .r
        ldx JnX
        ldy JnY
        jsr OccAt
        and #7
        bne .r
        sep #$20                ; there now: a character's cell
        .a8
        lda [Ptr]
        ora #2
        sta [Ptr]
        rep #$20
        .a16
        lda JnX
        sta [WP]
        ldy #2
        lda JnY
        sta [WP],y
        ldy #C_FLAGS
        lda [WP],y
        and #$7FFB
        sta [WP],y
        lda #1
        sta Moved
        rts

; Joining rules, each world turn (U6GameWindow.Joining.cs TryJoin): a rule whose wait is over finds one of its kind with its partner
; within reach (both there, not the same one); its wait starts again; under its most on the map and by its chance, another of
; the result appears beside it - or, fusing, both go (spares now) and the result appears where they were.
JnRules:
        lda JrN
        bne .go
        rts
.go:    pha
        pha
        tool $2503              ; GetTick
        pla
        sta JrNow
        pla
        lda DefP
        sta JrSave
        lda DefP+2
        sta JrSave+2
        stz JrI
.rule:  lda JrI
        cmp JrN
        bcc .r1
        lda JrSave
        sta DefP
        lda JrSave+2
        sta DefP+2
        rts
.r1:    asl a
        tax
        lda JrUnd,x             ; two joining now
        beq .r1w
        brl .und
.r1w:   lda JrNow               ; its wait
        sec
        sbc JrNext,x
        bpl .r2
        brl .next
.r2:    lda JrI
        asl a
        asl a
        asl a
        asl a
        sta JrO
        jsr JrPair              ; one of its kind and its partner near: JrA, JrB
        bcs .r3
        brl .next
.r3:    lda JrI
        asl a
        tax
        ldy JrO
        lda JrTab+10,y          ; its wait again
        clc
        adc JrNow
        sta JrNext,x
        lda JrTab+14,y          ; the most on the map
        beq .r4
        lda JrTab+4,y
        jsr JrCount
        ldy JrO
        cmp JrTab+14,y
        bcc .r4
        brl .next
.r4:    lda #100                ; its chance
        jsr Random
        ldy JrO
        cmp JrTab+8,y
        bcc .r4b
        brl .next
.r4b:   lda JrI                 ; they start joining: the new one comes in 3 seconds (Windows JoinTakesMs)
        asl a
        asl a
        tax
        lda JrA
        sta JrUA,x
        lda JrA+2
        sta JrUA+2,x
        lda JrB
        sta JrUB,x
        lda JrB+2
        sta JrUB+2,x
        lda JrI
        asl a
        tax
        lda JrNow
        clc
        adc #180
        bne .r4c
        inc a
.r4c:   sta JrUnd,x
        brl .next
; Two joining (issues.odt 2026-11-30): one killed or gone away - no new one; the time up - the new one.
.und:   lda JrI
        asl a
        asl a
        tax
        lda JrUA,x
        sta JrA
        lda JrUA+2,x
        sta JrA+2
        lda JrUB,x
        sta JrB
        lda JrUB+2,x
        sta JrB+2
        lda JrI
        asl a
        asl a
        asl a
        asl a
        sta JrO
        jsr JrNear
        bcs .u1
.uoff:  lda JrI
        asl a
        tax
        stz JrUnd,x
        brl .next
.u1:    lda JrI
        asl a
        tax
        lda JrNow
        sec
        sbc JrUnd,x
        bpl .u2
        brl .next
.u2:    stz JrUnd,x
        ldy JrO
        lda JrTab+14,y          ; the most on the map, again
        beq .u3
        lda JrTab+4,y
        jsr JrCount
        ldy JrO
        cmp JrTab+14,y
        bcc .u3
        brl .next
.u3:    ldy JrO
.r5:    lda JrTab+6,y
        and #1
        beq .mult
        lda JrA                 ; fusing: both go
        sta DefP
        lda JrA+2
        sta DefP+2
        jsr JrGone
        lda JrB
        sta DefP
        lda JrB+2
        sta DefP+2
        jsr JrGone
.mult:  lda JrA                 ; the result beside the first
        sta DefP
        lda JrA+2
        sta DefP+2
        ldy JrO
        lda JrTab+4,y
        sta JnNm
        jsr JnAppear
.next:  inc JrI
        brl .rule

; Carry set: JrA one of rule JrO's kind, JrB one of its partners within its reach (both there and awake to the world).
JrPair:
        lda ChrPtr
        sta JrA
        lda ChrPtr+2
        sta JrA+2
        lda ChrCount
        sta JrLa
.a:     lda JrLa
        bne .a1
        clc
        rts
.a1:    lda JrA
        sta WP
        lda JrA+2
        sta WP+2
        ldy #C_FLAGS
        lda [WP],y
        and #4
        bne .ann
        ldy #C_NAME
        lda [WP],y
        ldy JrO
        cmp JrTab,y
        beq .a2
.ann:   brl .an
.a2:    lda ChrPtr              ; its partner
        sta JrB
        lda ChrPtr+2
        sta JrB+2
        lda ChrCount
        sta JrLb
.b:     lda JrLb
        beq .ann
        lda JrB
        cmp JrA
        beq .bn
        sta WP
        lda JrB+2
        sta WP+2
        ldy #C_FLAGS
        lda [WP],y
        and #4
        bne .bn
        ldy #C_NAME
        lda [WP],y
        ldy JrO
        cmp JrTab+2,y
        bne .bn
        lda [WP]                ; within reach (the farther of across and down)
        sta JrT
        ldy #2
        lda [WP],y
        sta JrT2
        lda JrA
        sta WP
        lda JrA+2
        sta WP+2
        lda [WP]
        sec
        sbc JrT
        jsr Abs
        ldy JrO
        cmp JrTab+12,y
        beq .bx
        bcs .bn
.bx:    ldy #2
        lda [WP],y
        sec
        sbc JrT2
        jsr Abs
        ldy JrO
        cmp JrTab+12,y
        beq .yes
        bcs .bn
.yes:   sec
        rts
.bn:    clc
        lda JrB
        adc #64
        sta JrB
        lda JrB+2
        adc #0
        sta JrB+2
        dec JrLb
        brl .b
.an:    clc
        lda JrA
        adc #64
        sta JrA
        lda JrA+2
        adc #0
        sta JrA+2
        dec JrLa
        brl .a

; Carry set: JrA (rule JrO's kind) and JrB (its partner) both still there, alive and within its reach.
JrNear:
        lda JrA
        sta WP
        lda JrA+2
        sta WP+2
        ldy #C_FLAGS
        lda [WP],y
        and #4
        bne .no
        ldy #C_NAME
        lda [WP],y
        ldy JrO
        cmp JrTab,y
        bne .no
        lda [WP]
        sta JrT
        ldy #2
        lda [WP],y
        sta JrT2
        lda JrB
        sta WP
        lda JrB+2
        sta WP+2
        ldy #C_FLAGS
        lda [WP],y
        and #4
        bne .no
        ldy #C_NAME
        lda [WP],y
        ldy JrO
        cmp JrTab+2,y
        bne .no
        lda [WP]
        sec
        sbc JrT
        jsr Abs
        ldy JrO
        cmp JrTab+12,y
        beq .x
        bcs .no
.x:     ldy #2
        lda [WP],y
        sec
        sbc JrT2
        jsr Abs
        ldy JrO
        cmp JrTab+12,y
        beq .yes
        bcs .no
.yes:   sec
        rts
.no:    clc
        rts

; A = how many of the kind named A are there.
JrCount:
        sta JrT
        stz JrT2
        lda ChrPtr
        sta WP
        lda ChrPtr+2
        sta WP+2
        lda ChrCount
        sta JrLa
.l:     lda JrLa
        beq .d
        ldy #C_FLAGS
        lda [WP],y
        and #4
        bne .n
        ldy #C_NAME
        lda [WP],y
        cmp JrT
        bne .n
        inc JrT2
.n:     clc
        lda WP
        adc #64
        sta WP
        lda WP+2
        adc #0
        sta WP+2
        dec JrLa
        bra .l
.d:     lda JrT2
        rts

; DefP's character goes by fusing (no body): a spare of its kind now, its cell free.
JrGone:
        lda [DefP]
        tax
        ldy #2
        lda [DefP],y
        tay
        jsr OccAt
        sep #$20
        .a8
        lda [Ptr]
        and #$FD
        sta [Ptr]
        rep #$20
        .a16
        ldy #C_FLAGS
        lda [DefP],y
        ora #$8000+4
        sta [DefP],y
        lda #1
        sta Moved
        rts

JrN:      .dw 0
JrTab:    .ds 16*16
JrNext:   .ds 32
JrNow:    .dw 0
JrUnd:    .ds 32                ; per rule: when its two joining now are done (0: none)
JrUA:     .ds 64
JrUB:     .ds 64
JrI:      .dw 0
JrO:      .dw 0
JrA:      .dd 0
JrB:      .dd 0
JrLa:     .dw 0
JrLb:     .dw 0
JrT:      .dw 0
JrT2:     .dw 0
JrSave:   .dd 0

JnN:      .dw 0
JnTab:    .ds 6*16
JnNm:     .dw 0
JnFirst:  .dw 0
JnX:      .dw 0
JnY:      .dw 0
JnDX:     .dw 0
JnDY:     .dw 0
JnMask:   .dw 0
JnP:      .dd 0
JnQ:      .dd 0
JnLeft:   .dw 0
JnK:      .dw 0
JnRX:     .dw 1, $FFFF, 0, 0, 1, 1, $FFFF, $FFFF
JnRY:     .dw 0, 0, 1, $FFFF, 1, $FFFF, 1, $FFFF
