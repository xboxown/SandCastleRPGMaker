; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 52: monsters that join (the IIgs's join.s - U6GameWindow.Joining.cs, Ultima 6's
; slimes): one set to split that survives a hit, 1 chance in 2, makes another of its kind beside it (one of its map's spares -
; absent copies the editor adds, flags 4 + $8000); its joined look: a frame by which sides have one of its kind next to it (2 north,
; 4 east, 8 south, 16 west) and 1 a wobble (set into its first sprite each world turn, its facing 0); joining rules each world turn
; (a kind and its partner within reach, after its wait, under its most and by its chance: 150 frames later another of the result
; appears beside the first - or, fusing, both go and the result appears). GAME.DAT (M_JOINERS): u16 kinds, each name, flags (1
; splits), joined look's first sprite ($FFFF none); u16 rules, 16 bytes each - kind, partner, result, flags (1 fuse), chance,
; wait, reach, most. b1034.
        jmp maybesplit          ; +0 a blow DEFP survived
        jmp jnturn              ; +3 a world turn: joined looks, the rules
JQ32  = $b0                     ; (a character)
JR32  = $b4                     ; (the part)
JA32  = $b8                     ; (one of the rule's kind)
JB32  = $bc                     ; (its partner)

; carry set: the name A / X is a joining kind (JR32 its record)
joinkind:
        sta T3
        stx T4
        lda #M_JOINERS
        jsr part
        ldz #0
        lda [P32],z
        sta JN
        clc
        lda P32
        adc #2
        sta JR32
        lda P32+1
        adc #0
        sta JR32+1
        lda P32+2
        adc #0
        sta JR32+2
        lda P32+3
        sta JR32+3
.l:     lda JN
        beq .no
        ldz #0
        lda [JR32],z
        cmp T3
        bne .n
        inz
        lda [JR32],z
        cmp T4
        beq .y
.n:     lda #6
        jsr jradd
        dec JN
        bra .l
.y:     sec
        rts
.no:    clc
        rts
jradd:  clc
        adc JR32
        sta JR32
        bcc .o
        inc JR32+1
        bne .o
        inc JR32+2
.o:     rts

maybesplit:
        ldx #3
.c:     lda DEFP,x
        sta JQ32,x
        dex
        bpl .c
        lda JQ32                ; never the Avatar or a member (bank 0 / bank 5)
        cmp #<AVREC
        bne .na
        lda JQ32+1
        cmp #>AVREC
        bne .na
        lda JQ32+2
        beq .o
.na:    lda JQ32+2
        cmp #5
        beq .o
        ldz #C_NAME
        lda [JQ32],z
        sta NM
        inz
        lda [JQ32],z
        sta NM+1
        tax
        lda NM
        jsr joinkind
        bcc .o
        ldz #2                  ; splits
        lda [JR32],z
        and #1
        beq .o
        lda #0                  ; 1 chance in 2
        sta EXA
        sta EXA+1
        sta EXC+1
        lda #1
        sta EXC
        jsr rand1
        lda EXA
        bne .o
        ldx #3
.k:     lda JQ32,x
        sta JA32,x
        dex
        bpl .k
        jmp appear
.o:     rts
; a spare of kind NM (absent: flags 4 + $8000) appears on a free cell round JA32
appear: ldx #3
.p:     lda CHRS,x
        sta JQ32,x
        dex
        bpl .p
        lda CHRN
        sta CN
        lda CHRN+1
        sta CN+1
.l:     lda CN
        ora CN+1
        beq .o
        ldz #6
        lda [JQ32],z
        and #4
        beq .n
        inz
        lda [JQ32],z
        and #$80
        beq .n
        ldz #C_NAME
        lda [JQ32],z
        cmp NM
        bne .n
        inz
        lda [JQ32],z
        cmp NM+1
        beq .spare
.n:     jsr qnext
        bra .l
.o:     rts
.spare: lda #0                  ; a free cell round the first
        sta JK
.r:     lda JK
        cmp #8
        bcs .o
        tax
        ldz #0
        lda [JA32],z
        clc
        adc RX,x
        sta NX
        ldz #2
        lda [JA32],z
        clc
        adc RY,x
        sta NY
        inc JK
        lda NX
        cmp PX
        bne .t
        lda NY
        cmp PY
        beq .r
.t:     jsr freecell
        bcc .r
        ldz #0                  ; there now: about, not absent
        lda NX
        sta [JQ32],z
        ldz #2
        lda NY
        sta [JQ32],z
        ldz #6
        lda [JQ32],z
        and #$ff-4
        sta [JQ32],z
        inz
        lda [JQ32],z
        and #$7f
        sta [JQ32],z
        jmp drawview
qnext:  clc
        lda JQ32
        adc #64
        sta JQ32
        bcc .c
        inc JQ32+1
        bne .c
        inc JQ32+2
.c:     lda CN
        bne .d
        dec CN+1
.d:     dec CN
        rts
; carry set: NX, NY walkable with nothing solid and no one there
freecell:
        lda NX
        sta MX
        lda NY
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
        beq .no
        jsr solidat
        bcs .no
        sec
        rts
.no:    clc
        rts

; ---- a world turn: every joiner's joined look; the rules ----
jnturn: lda #M_JOINERS
        jsr part
        ldz #0
        lda [P32],z
        bne .go
        rts
.go:    ldx #3
.p:     lda CHRS,x
        sta JQ32,x
        dex
        bpl .p
        lda CHRN
        sta CN
        lda CHRN+1
        sta CN+1
.l:     lda CN
        ora CN+1
        beq .rules
        ldz #6
        lda [JQ32],z
        and #4
        bne .n
        jsr joinedlook
.n:     jsr qnext
        bra .l
.rules: jmp rules
; JQ32's joined look (its kind's first sprite + the sides with one of its kind next to it + the wobble) into its first sprite
joinedlook:
        ldz #C_NAME
        lda [JQ32],z
        sta NM
        inz
        lda [JQ32],z
        sta NM+1
        tax
        lda NM
        jsr joinkind
        bcs .k
        rts
.k:     ldz #5
        lda [JR32],z
        cmp #$ff
        bne .h
        rts
.h:     sta FIRST+1
        dez
        lda [JR32],z
        sta FIRST
        ldz #0
        lda [JQ32],z
        sta JX
        ldz #2
        lda [JQ32],z
        sta JY
        lda JX                  ; a wobble as it goes
        clc
        adc JY
        and #1
        sta MASK
        ldx #3
.p:     lda CHRS,x
        sta JB32,x
        dex
        bpl .p
        lda CHRN
        sta CN2
        lda CHRN+1
        sta CN2+1
.l:     lda CN2
        ora CN2+1
        lbeq .d
        ldz #6
        lda [JB32],z
        and #4
        bne .n
        ldz #C_NAME
        lda [JB32],z
        cmp NM
        bne .n
        inz
        lda [JB32],z
        cmp NM+1
        bne .n
        ldz #0                  ; beside it: which side
        lda [JB32],z
        sec
        sbc JX
        sta T5
        ldz #2
        lda [JB32],z
        sec
        sbc JY
        sta T6
        lda T5
        bne .sx
        lda T6
        cmp #$ff
        bne .s1
        lda #2                  ; north
        bra .set
.s1:    cmp #1
        bne .n
        lda #8                  ; south
        bra .set
.sx:    lda T6
        bne .n
        lda T5
        cmp #1
        bne .w
        lda #4                  ; east
        bra .set
.w:     cmp #$ff
        bne .n
        lda #16                 ; west
.set:   ora MASK
        sta MASK
.n:     clc
        lda JB32
        adc #64
        sta JB32
        bcc .c
        inc JB32+1
        bne .c
        inc JB32+2
.c:     lda CN2
        bne .c2
        dec CN2+1
.c2:    dec CN2
        lbra .l
.d:     clc                     ; its look: first + mask, facing 0
        lda FIRST
        adc MASK
        ldz #4
        sta [JQ32],z
        lda FIRST+1
        adc #0
        inz
        sta [JQ32],z
        ldz #8
        lda #0
        sta [JQ32],z
        rts

; the joining rules (16 at most): its wait over, one of its kind and its partner near - by its chance (under its most) they start
; joining; 150 frames later (both still there and near) the result appears beside the first (fusing: both go first)
rules:  lda #M_JOINERS
        jsr part
        ldz #0                  ; past the kinds (6 bytes each)
        lda [P32],z
        asl a
        sta T3
        asl a
        clc
        adc T3
        clc
        adc #2
        sta T3
        clc
        lda P32
        adc T3
        sta JR32
        lda P32+1
        adc #0
        sta JR32+1
        lda P32+2
        adc #0
        sta JR32+2
        lda P32+3
        sta JR32+3
        ldz #0
        lda [JR32],z
        cmp #17
        bcc .n
        lda #16
.n:     sta RN
        lda #2
        jsr jradd
        lda #0
        sta RI
.rule:  lda RI
        cmp RN
        bcc .r1
        rts
.r1:    asl a                   ; its record: JR32 + i x 16
        asl a
        asl a
        asl a
        sta RO
        lda RI
        asl a
        tax
        lda UND,x               ; two joining now
        ora UND+1,x
        beq .wait
        jmp .und
.wait:  sec                     ; its wait
        lda FRAMES
        sbc NEXT,x
        lda FRAMES+1
        sbc NEXT+1,x
        bpl .r2
        jmp .next
.r2:    jsr pair                ; JA32, JB32
        bcs .r3
        jmp .next
.r3:    lda RI
        asl a
        tax
        ldz #10                 ; its wait again
        jsr rword
        clc
        adc FRAMES
        sta NEXT,x
        lda T6
        adc FRAMES+1
        sta NEXT+1,x
        jsr undermost
        bcs .r4
        jmp .next
.r4:    lda #0                  ; its chance (0-99 under it)
        sta EXA
        sta EXA+1
        sta EXC+1
        lda #99
        sta EXC
        jsr rand1
        ldz #8
        jsr rword
        lda EXA
        cmp T5
        bcc .r5
        jmp .next
.r5:    lda RI                  ; they start joining: the new one in 150 frames
        asl a
        asl a
        asl a
        tax
        ldy #0
.cp:    lda JA32,y
        sta UA,x
        lda JB32,y
        sta UB,x
        inx
        iny
        cpy #4
        bne .cp
        lda RI
        asl a
        tax
        clc
        lda FRAMES
        adc #150
        sta UND,x
        lda FRAMES+1
        adc #0
        sta UND+1,x
        ora UND,x
        bne .r6
        inc UND,x
.r6:    jmp .next
.und:   lda RI                  ; two joining: one killed or gone away - no new one; the time up - the new one
        asl a
        asl a
        asl a
        tax
        ldy #0
.cq:    lda UA,x
        sta JA32,y
        lda UB,x
        sta JB32,y
        inx
        iny
        cpy #4
        bne .cq
        jsr near
        bcs .u1
        lda RI
        asl a
        tax
        lda #0
        sta UND,x
        sta UND+1,x
        jmp .next
.u1:    lda RI
        asl a
        tax
        sec
        lda FRAMES
        sbc UND,x
        lda FRAMES+1
        sbc UND+1,x
        bmi .next
        lda #0
        sta UND,x
        sta UND+1,x
        jsr undermost
        bcc .next
        ldz #6                  ; fusing: both go
        jsr rword
        lda T5
        and #1
        beq .mult
        ldx #3
.g:     lda JA32,x
        sta JQ32,x
        dex
        bpl .g
        jsr gone
        ldx #3
.g2:    lda JB32,x
        sta JQ32,x
        dex
        bpl .g2
        jsr gone
.mult:  ldz #4                  ; the result beside the first
        jsr rword
        lda T5
        sta NM
        lda T6
        sta NM+1
        jsr appear
.next:  inc RI
        jmp .rule
; T5 / T6 (and A) = the rule's word at Z
rword:  phz
        tza
        clc
        adc RO
        taz
        lda [JR32],z
        sta T5
        inz
        lda [JR32],z
        sta T6
        plz
        lda T5
        rts
; carry set: under the rule's most of its result on the map (0: no limit)
undermost:
        ldz #14
        jsr rword
        ora T6
        bne .c
        sec
        rts
.c:     lda T5
        sta MOST
        ldz #4
        jsr rword
        lda #0
        sta CNTK
        ldx #3
.p:     lda CHRS,x
        sta JQ32,x
        dex
        bpl .p
        lda CHRN
        sta CN
        lda CHRN+1
        sta CN+1
.l:     lda CN
        ora CN+1
        beq .d
        ldz #6
        lda [JQ32],z
        and #4
        bne .n
        ldz #C_NAME
        lda [JQ32],z
        cmp T5
        bne .n
        inz
        lda [JQ32],z
        cmp T6
        bne .n
        inc CNTK
.n:     jsr qnext
        bra .l
.d:     lda CNTK
        cmp MOST
        rts                     ; (carry clear: under it)
; JQ32 gone: a spare again (absent, flags 4 + $8000)
gone:   ldz #6
        lda [JQ32],z
        ora #4
        sta [JQ32],z
        inz
        lda [JQ32],z
        ora #$80
        sta [JQ32],z
        rts
; carry set: JA32 one of the rule's kind, JB32 one of its partners within its reach (both there)
pair:   ldx #3
.p:     lda CHRS,x
        sta JA32,x
        dex
        bpl .p
        lda CHRN
        sta CN
        lda CHRN+1
        sta CN+1
.a:     lda CN
        ora CN+1
        bne .a1
        clc
        rts
.a1:    ldz #0                  ; of its kind?
        jsr rword
        ldz #6
        lda [JA32],z
        and #4
        bne .an
        ldz #C_NAME
        lda [JA32],z
        cmp T5
        bne .an
        inz
        lda [JA32],z
        cmp T6
        bne .an
        ldx #3                  ; its partner
.q:     lda CHRS,x
        sta JB32,x
        dex
        bpl .q
        lda CHRN
        sta CN2
        lda CHRN+1
        sta CN2+1
.b:     lda CN2
        ora CN2+1
        beq .an
        lda JB32
        cmp JA32
        bne .b1
        lda JB32+1
        cmp JA32+1
        beq .bn
.b1:    jsr near
        bcc .bn
        sec
        rts
.bn:    clc
        lda JB32
        adc #64
        sta JB32
        bcc .bc
        inc JB32+1
        bne .bc
        inc JB32+2
.bc:    lda CN2
        bne .bc2
        dec CN2+1
.bc2:   dec CN2
        bra .b
.an:    clc
        lda JA32
        adc #64
        sta JA32
        bcc .ac
        inc JA32+1
        bne .ac
        inc JA32+2
.ac:    lda CN
        bne .ac2
        dec CN+1
.ac2:   dec CN
        lbra .a
; carry set: JA32 (the rule's kind) and JB32 (its partner) both there, alive and within its reach
near:   ldz #6
        lda [JA32],z
        and #4
        bne .no
        lda [JB32],z
        and #4
        bne .no
        ldz #0
        jsr rword
        ldz #C_NAME
        lda [JA32],z
        cmp T5
        bne .no
        inz
        lda [JA32],z
        cmp T6
        bne .no
        ldz #2
        jsr rword
        ldz #C_NAME
        lda [JB32],z
        cmp T5
        bne .no
        inz
        lda [JB32],z
        cmp T6
        bne .no
        ldz #12                 ; within reach
        jsr rword
        ldz #0
        lda [JA32],z
        sec
        sbc [JB32],z
        jsr absa
        cmp T5
        beq .x
        bcs .no
.x:     ldz #2
        lda [JA32],z
        sec
        sbc [JB32],z
        jsr absa
        cmp T5
        beq .y
        bcs .no
.y:     sec
        rts
.no:    clc
        rts
absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts

RX:     .byte 1, $ff, 0, 0, 1, 1, $ff, $ff
RY:     .byte 0, 0, 1, $ff, 1, $ff, 1, $ff
JN:     .byte 0
NM:     .word 0
JK:     .byte 0
CN:     .word 0
CN2:    .word 0
JX:     .byte 0
JY:     .byte 0
MASK:   .byte 0
FIRST:  .word 0
RN:     .byte 0
RI:     .byte 0
RO:     .byte 0
MOST:   .byte 0
CNTK:   .byte 0
NEXT:   .fill 32
UND:    .fill 32
UA:     .fill 64
UB:     .fill 64
