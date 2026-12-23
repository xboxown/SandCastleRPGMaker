; Sandcastle RPG Maker - MEGA65 Ultima 6 player: the maps (the IIgs's maps.s). Map 0 is in GAME.DAT; map n (1-15) is MAP.n -
; "SCMP", width, height, start x, y, the cells, the characters (count, 64 bytes each), the events (count, each x y mask
; length code), the schedules - in the attic at MAPS32 + (n - 1) x $30000, put there by the disk's data (the editor's M2Maps),
; kept as it is after (a map left and come back to is as it was). The objects of every map are in GAME.DAT, their flags' top
; 4 bits saying which map (CURBITS). b933.
MAPS32 = $8480000
MT_W   = 0                      ; MAPTAB: 24 bytes a map
MT_H   = 2
MT_SX  = 4
MT_SY  = 6
MT_MAP = 8
MT_CC  = 12
MT_CP  = 14
MT_EC  = 18
MT_EP  = 20

; map 0's place in MAPTAB from what the game found at its start; how many maps there are
mapsinit:
        lda #0
        sta CURMAP
        jsr mtp
        ldy #MT_W
        lda MAPW
        sta (STRT),y
        iny
        lda MAPW+1
        sta (STRT),y
        ldy #MT_H
        lda MAPH
        sta (STRT),y
        iny
        lda MAPH+1
        sta (STRT),y
        ldy #MT_SX
        lda SXL
        sta (STRT),y
        iny
        lda SXL+1
        sta (STRT),y
        ldy #MT_SY
        lda SYL
        sta (STRT),y
        iny
        lda SYL+1
        sta (STRT),y
        ldx #0
        ldy #MT_MAP
.c:     lda CELLS,x
        sta (STRT),y
        iny
        inx
        cpx #4
        bne .c
        ldy #MT_CC
        lda CHRN
        sta (STRT),y
        iny
        lda CHRN+1
        sta (STRT),y
        ldx #0
        ldy #MT_CP
.p:     lda CHRS,x
        sta (STRT),y
        iny
        inx
        cpx #4
        bne .p
        ldy #MT_EC
        lda EVCOUNT
        sta (STRT),y
        iny
        lda EVCOUNT+1
        sta (STRT),y
        ldx #0
        ldy #MT_EP
.e:     lda EVPTR,x
        sta (STRT),y
        iny
        inx
        cpx #4
        bne .e
        lda #1
        sta MTIN
        jsr infop               ; the other maps: INFO + 8
        ldz #8
        lda [P32],z
        clc
        adc #1
        cmp #17
        bcc .n
        lda #16
.n:     sta MAPCOUNT
        rts

; STRT = MAPTAB + map A x 24
mtp:    sta T3
        lda #0
        sta T4
        asl T3                  ; x 8
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        lda T3                  ; x 24 = x 8 x 3
        sta T5
        lda T4
        sta T6
        asl T3
        rol T4
        clc
        lda T3
        adc T5
        sta T3
        lda T4
        adc T6
        sta T4
        clc
        lda #<MAPTAB
        adc T3
        sta STRT
        lda #>MAPTAB
        adc T4
        sta STRT+1
        rts

; map A's place in MAPTAB worked out from its MAP.n in the attic (once). Carry set: no such map.
maptable:
        sta MTN
        cmp MAPCOUNT
        lbcs .no
        tax
        lda MTIN,x
        beq .go
        clc
        rts
.go:    lda MTN                 ; Q32 = MAPS32 + (n - 1) x $30000
        sec
        sbc #1
        sta T3
        asl a
        clc
        adc T3
        clc
        adc #((MAPS32 >> 16) & $ff)
        sta Q32+2
        lda #(MAPS32 >> 24)
        adc #0
        sta Q32+3
        lda #0
        sta Q32
        sta Q32+1
        ldz #0                  ; "SCMP"
        lda [Q32],z
        cmp #'S'
        lbne .no
        ldz #3
        lda [Q32],z
        cmp #'P'
        lbne .no
        lda MTN
        jsr mtp
        ldz #4                  ; width, height, start x, y
        ldy #MT_W
.h:     lda [Q32],z
        sta (STRT),y
        inz
        iny
        cpy #8
        bne .h
        clc                     ; the cells: + 12
        lda Q32
        adc #12
        sta Q32
        bcc .c0
        inc Q32+1
.c0:    ldx #0
        ldy #MT_MAP
.c:     lda Q32,x
        sta (STRT),y
        iny
        inx
        cpx #4
        bne .c
        ldy #MT_W               ; past them: width x height x 2
        lda (STRT),y
        sta T3
        iny
        lda (STRT),y
        sta T4
        ldy #MT_H
        lda (STRT),y
        sta T5
        iny
        lda (STRT),y
        sta T6
        lda #0
        sta MUL
        sta MUL+1
        sta MUL+2
.m:     lda T5
        ora T6
        beq .md
        clc
        lda MUL
        adc T3
        sta MUL
        lda MUL+1
        adc T4
        sta MUL+1
        bcc .m1
        inc MUL+2
.m1:    lda T5
        bne .m2
        dec T6
.m2:    dec T5
        bra .m
.md:    asl MUL
        rol MUL+1
        rol MUL+2
        clc
        lda Q32
        adc MUL
        sta Q32
        lda Q32+1
        adc MUL+1
        sta Q32+1
        lda Q32+2
        adc MUL+2
        sta Q32+2
        ldz #0                  ; the characters: how many, then 64 bytes each
        ldy #MT_CC
        lda [Q32],z
        sta (STRT),y
        sta T3
        inz
        iny
        lda [Q32],z
        sta (STRT),y
        sta T4
        jsr q2
        ldx #0
        ldy #MT_CP
.p:     lda Q32,x
        sta (STRT),y
        iny
        inx
        cpx #4
        bne .p
        ldx #6                  ; past them: x 64
.s6:    asl T3
        rol T4
        dex
        bne .s6
        clc
        lda Q32
        adc T3
        sta Q32
        lda Q32+1
        adc T4
        sta Q32+1
        bcc .e0
        inc Q32+2
.e0:    ldz #0                  ; the events: how many, then each
        ldy #MT_EC
        lda [Q32],z
        sta (STRT),y
        inz
        iny
        lda [Q32],z
        sta (STRT),y
        jsr q2
        ldx #0
        ldy #MT_EP
.ep:    lda Q32,x
        sta (STRT),y
        iny
        inx
        cpx #4
        bne .ep
        ldx MTN
        lda #1
        sta MTIN,x
        clc
        rts
.no:    sec
        rts
q2:     clc
        lda Q32
        adc #2
        sta Q32
        bcc .x
        inc Q32+1
        bne .x
        inc Q32+2
.x:     rts

; to map GOMAP ($FFFF: this one) at GOX, GOY ($FFFF: the map's start). Carry set: no such map.
changemap:
        lda SOLOON              ; the Avatar moved again first (overlay 30)
        ora SOLOCTL
        beq .cm
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
.cm:    lda GOMAP+1
        cmp #$ff
        bne .other
        lda CURMAP
        sta GOMAP
.other: lda GOMAP
        cmp CURMAP
        beq .place
        jsr maptable
        bcc .ok
        rts
.ok:    lda GOMAP               ; that map's cells, characters, events
        sta CURMAP
        jsr mtp
        ldy #MT_W
        lda (STRT),y
        sta MAPW
        iny
        lda (STRT),y
        sta MAPW+1
        ldy #MT_H
        lda (STRT),y
        sta MAPH
        iny
        lda (STRT),y
        sta MAPH+1
        ldx #0
        ldy #MT_MAP
.c:     lda (STRT),y
        sta CELLS,x
        iny
        inx
        cpx #4
        bne .c
        ldy #MT_CC
        lda (STRT),y
        sta CHRN
        iny
        lda (STRT),y
        sta CHRN+1
        ldx #0
        ldy #MT_CP
.p:     lda (STRT),y
        sta CHRS,x
        iny
        inx
        cpx #4
        bne .p
        ldy #MT_EC
        lda (STRT),y
        sta EVCOUNT
        iny
        lda (STRT),y
        sta EVCOUNT+1
        ldx #0
        ldy #MT_EP
.e:     lda (STRT),y
        sta EVPTR,x
        iny
        inx
        cpx #4
        bne .e
        lda CURMAP              ; its objects: flags' top 4 bits
        asl a
        asl a
        asl a
        asl a
        sta CURBITS
.place: lda GOX+1               ; where: the spot, else the map's start
        cmp #$ff
        bne .spot
        lda CURMAP
        jsr mtp
        ldy #MT_SX
        lda (STRT),y
        sta PX
        ldy #MT_SY
        lda (STRT),y
        sta PY
        clc
        rts
.spot:  lda GOX
        sta PX
        lda GOY
        sta PY
        clc
        rts

; a new map: the queue of the map left forgotten, this one's Always (Arrive) events (events.s NewMapEvents)
newmapevents:
        lda #<(OV+3)            ; the party round the Avatar (overlay 22)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #22
        jsr ovcall
        lda #0                  ; its people to the period's activity (overlay 12)
        jsr people
        lda #0
        sta QN
        sta EVSCAN
        sta EVSCAN+1
        jmp arriveevents

CURMAP: .byte 0
MAPCOUNT: .byte 1
MTN:    .byte 0
GOMAP:  .word 0
GOX:    .word 0
GOY:    .word 0
MTIN:   .fill 16
MAPTAB: .fill 16*24
