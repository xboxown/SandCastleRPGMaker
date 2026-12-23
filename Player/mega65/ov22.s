; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 22 - the party (the IIgs's party.s - U6GameWindow.Joining.cs): op 8
; PARTY map place join (6 bytes; map $FFFF: the one talked to) - Join copies a character's 64 bytes into the party (PARTYT,
; bank 5; its map's record marked gone, 4 + 8; +58 its map, +60 its place), Leave copies them back (here where it stands, or
; at its home on another map). The party's most counts the Avatar ("The party is full: {1} doesn't join."). Members walk in
; a line behind the Avatar (the core's followparty), are drawn with the characters, come along to other maps (placed round
; the Avatar). b976. (Their blows in fights, foes going for the nearest, 0-9 their views, solo mode: with their ports.)
P_MAP = 58
P_IDX = 60
C_HOMEX = 46
C_HOMEY = 48
W_PARTYFULL = 45
        jmp t_party             ; +0 op 8
        jmp placeparty          ; +3 every member on a free cell round the Avatar (a new map)

t_party:
        ldz #1
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #3
        jsr tword
        sta JIDX
        stx JIDX+1
        ldz #5
        lda [TALKW],z
        sta JJOIN
        lda JMAP
        and JMAP+1
        cmp #$ff
        bne .some
        lda TALKER+2            ; the one talked to: a member already?
        cmp #(PARTYT >> 16) & 255
        bne .onmap
        sec
        lda TALKER
        sbc #<PARTYT
        sta T3
        lda TALKER+1
        sbc #>PARTYT
        sta T4
        ldx #6
.d6:    lsr T4
        ror T3
        dex
        bne .d6
        lda T3
        jsr memberat
        ldz #P_MAP
        jsr mpword
        sta JMAP
        stx JMAP+1
        ldz #P_IDX
        jsr mpword
        sta JIDX
        stx JIDX+1
        bra .some
.onmap: lda CURMAP              ; on this map: its place in the list
        sta JMAP
        lda #0
        sta JMAP+1
        sec
        lda TALKER
        sbc CHRS
        sta JIDX
        lda TALKER+1
        sbc CHRS+1
        sta JIDX+1
        ldx #6
.d7:    lsr JIDX+1
        ror JIDX
        dex
        bne .d7
.some:  jsr findmember          ; carry set: a member (PK)
        lda JJOIN
        beq .leave
        bcs .done               ; in the party already
        jsr join
        bra .done
.leave: bcc .done
        jsr leave
.done:  jsr drawview
        lda #6
        jsr tpcadd
        jmp runtalk

; MP = member A's record
memberat:
        sta T5
        lda #0
        sta T6
        ldx #6
.m:     asl T5
        rol T6
        dex
        bne .m
        clc
        lda #<PARTYT
        adc T5
        sta MP
        lda #>PARTYT
        adc T6
        sta MP+1
        lda #(PARTYT >> 16) & 255
        sta MP+2
        lda #0
        sta MP+3
        rts
mpword: lda [MP],z
        pha
        inz
        lda [MP],z
        tax
        pla
        rts
; carry set: JMAP, JIDX is a member (PK its place)
findmember:
        lda #0
        sta PK
.l:     lda PK
        cmp PARTYN
        bcs .no
        jsr memberat
        ldz #P_MAP
        jsr mpword
        cmp JMAP
        bne .n
        cpx JMAP+1
        bne .n
        ldz #P_IDX
        jsr mpword
        cmp JIDX
        bne .n
        cpx JIDX+1
        bne .n
        sec
        rts
.n:     inc PK
        bra .l
.no:    clc
        rts

; JMAP, JIDX joins (the party's most permitting)
join:   jsr whorec              ; WP = its map record
        bcc .ok
        rts
.ok:    ldz #6                  ; dead or gone
        lda [WP],z
        and #4
        beq .alive
        rts
.alive: lda PARTYN              ; the most counts the Avatar (8 members at most)
        clc
        adc #1
        cmp PARTYMAX
        bcs .full
        cmp #9
        bcs .full
        lda PARTYN
        jsr memberat
        ldz #0                  ; its 64 bytes
.c:     lda [WP],z
        sta [MP],z
        inz
        cpz #64
        bne .c
        ldz #6                  ; not hostile, not asleep in the party
        lda [MP],z
        and #$ed
        sta [MP],z
        ldz #P_MAP
        lda JMAP
        sta [MP],z
        inz
        lda JMAP+1
        sta [MP],z
        ldz #P_IDX
        lda JIDX
        sta [MP],z
        inz
        lda JIDX+1
        sta [MP],z
        ldz #6                  ; its map's record: gone (in the party)
        lda [WP],z
        ora #4+8
        sta [WP],z
        inc PARTYN
        rts
.full:  ldz #C_NAME             ; "The party is full: {1} doesn't join."
        lda [WP],z
        pha
        inz
        lda [WP],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.wn:    lda TP32,x
        sta WHONAME,x
        dex
        bpl .wn
        jsr newline
        lda #W_PARTYFULL
        ldx #0
        jmp format

; member PK leaves: back into its map's record - here where it stands, or (another map) at its home
leave:  lda PK
        jsr memberat
        jsr whorec
        bcs .drop
        ldz #0                  ; its 64 bytes back
.c:     lda [MP],z
        sta [WP],z
        inz
        cpz #64
        bne .c
        ldz #6                  ; on its map again
        lda [WP],z
        and #$f3
        sta [WP],z
        lda JMAP
        cmp CURMAP
        beq .drop
        ldz #C_HOMEX            ; another map: at its home
        lda [WP],z
        ldz #0
        sta [WP],z
        ldz #C_HOMEY
        lda [WP],z
        ldz #2
        sta [WP],z
.drop:  lda PK                  ; out of the party: the ones after it move up
        jsr memberat
.m:     lda PK
        clc
        adc #1
        cmp PARTYN
        bcs .d
        ldx #0                  ; the next member's 64 bytes onto this one
.cu:    stx T5
        txa
        clc
        adc #64
        taz
        lda [MP],z
        ldz T5
        sta [MP],z
        ldx T5
        inx
        cpx #64
        bne .cu
        clc
        lda MP
        adc #64
        sta MP
        bcc .cn
        inc MP+1
.cn:    inc PK
        bra .m
.d:     dec PARTYN
        rts

; after going to a map: every member on a free cell round the Avatar (the rings), else on the Avatar's
placeparty:
        lda #0
        sta PK
.l:     lda PK
        cmp PARTYN
        bcc .one
        rts
.one:   ldx #0
.r:     clc
        lda PX
        adc RINGX,x
        sta NX
        clc
        lda PY
        adc RINGY,x
        sta NY
        phx
        jsr freecell
        plx
        bcs .put
        inx
        cpx #24
        bcc .r
        lda PX
        sta NX
        lda PY
        sta NY
.put:   lda PK
        jsr memberat
        ldz #0
        lda NX
        sta [MP],z
        inz
        lda #0
        sta [MP],z
        inz
        lda NY
        sta [MP],z
        inz
        lda #0
        sta [MP],z
        inc PK
        bra .l
; carry set: NX, NY is ground one can walk on, nothing solid / no one, no member already there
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
        ldx #0                  ; a member placed already
.m:     cpx PK
        beq .y
        txa
        pha
        jsr memberat
        pla
        tax
        ldz #0
        lda [MP],z
        cmp NX
        bne .n
        ldz #2
        lda [MP],z
        cmp NY
        beq .no
.n:     inx
        bra .m
.y:     lda PK
        jsr memberat
        sec
        rts
.no:    clc
        rts
RINGX:  .byte 0, $ff, 1, 0, $ff, 1, $ff, 1, 0, $fe, 2, 0, $fe, 2, $fe, 2, $fe, 2, $ff, 1, $ff, 1, $fe, 2
RINGY:  .byte 1, 0, 0, $ff, 1, 1, $ff, $ff, 2, 0, 0, $fe, 1, 1, $ff, $ff, 2, 2, 2, 2, $fe, $fe, $fe, $fe
MP      = $b8                   ; (a member's record)
PK:     .byte 0
JJOIN:  .byte 0
