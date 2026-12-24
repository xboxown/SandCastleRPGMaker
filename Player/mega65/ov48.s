; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 48 (the first of the fifth room): animated tiles and sprites (the IIgs's
; look.s TileAnim, sprite.s - the Windows engine's SpriteAnimator). The editor's tables in INFO (Editor/MainWindow.Mega65Data.cs):
; tiles at INFO + 4096 (b1050 - was 3584; count, 20 bytes each: the tile, frames, 8 frames' tiles - the first its own pixels' spare copy) - every 17
; frames (3 a second) each animated tile's next frame copied over it (one DMA of 256 bytes); sprites at INFO + 3400 (count, 8
; bytes each: the sprite, its first other frame, frames - bit 15 once, staying on the last -, ticks a frame) - the sprite's table
; entry (offset, width, height) swapped for its frame's (its own kept here). The view drawn again when something changed. b1028.
        jmp animrun             ; +0 every frame while ANIMON
        jmp animinit            ; +3 the game starts: ANIMON
        jmp lookinit            ; +6 the game starts: the walking and sitting looks' tables (bank 5 - the core's WKTAB, STTAB)

; GAME.DAT: after the factions' pairs (mark "facwar": u16 count, 6 bytes each) the Avatar's first Walking sprite, u16 count, each
; (name, first Walking sprite); after the stacks (mark "qty": the digits' sprite, u16 count, 4 bytes each) the Avatar's first Sit
; sprite, u16 count, each (name, first Sit sprite)
lookinit:
        lda #$00                ; the tables emptied (names $FFFF, no look): WKTAB, STTAB 256 bytes
        sta LT32
        lda #$62
        sta LT32+1
        lda #$05
        sta LT32+2
        lda #0
        sta LT32+3
        ldz #0
        lda #$ff
.z:     sta [LT32],z
        inz
        bne .z
        lda #M_FACWAR           ; the walking looks: past the factions' default and pairs
        jsr part
        ldz #2
        lda [P32],z
        sta T3
        asl a
        clc
        adc T3
        asl a                   ; x 6
        clc
        adc #4
        jsr padd
        ldz #0                  ; the Avatar's first Walking sprite
        lda [P32],z
        sta WKAV
        inz
        lda [P32],z
        sta WKAV+1
        lda #0
        sta LT32
        jsr copylooks
        lda #M_QTY              ; the sitting looks: past the stacks
        jsr part
        ldz #2
        lda [P32],z
        asl a
        asl a
        clc
        adc #4
        jsr padd
        ldz #0                  ; the Avatar's first Sit sprite
        lda [P32],z
        sta STAV
        inz
        lda [P32],z
        sta STAV+1
        lda #$80
        sta LT32
; P32: the Avatar's sprite (2), u16 count, each 4 bytes -> LT32's table (32 at most)
copylooks:
        ldz #2
        lda [P32],z
        cmp #33
        bcc .n
        lda #32
.n:     asl a
        asl a
        sta T3
        lda #4
        jsr padd
        ldy #0
.c:     cpy T3
        bcs .o
        tya
        taz
        lda [P32],z
        sta [LT32],z
        iny
        bra .c
.o:     rts
padd:   clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts
AT32  = $b0

animinit:
        lda #<(INFO+4096)       ; anything to animate?
        sta AT32
        lda #>(INFO+4096)
        sta AT32+1
        lda #((INFO >> 16) & 255)
        sta AT32+2
        lda #(INFO >> 24)
        sta AT32+3
        ldz #0
        lda [AT32],z
        sta TN
        lda #<(INFO+3400)
        sta AT32
        lda #>(INFO+3400)
        sta AT32+1
        lda [AT32],z
        sta SN
        ora TN
        sta ANIMON
        lda SN                  ; each animated sprite's own table entry kept
        beq .o
        ldx #0
.s:     cpx SN
        bcs .o
        jsr sprent              ; T5 / T6 its sprite
        jsr tabat               ; AT32 = its table entry
        txa
        asl a
        asl a
        asl a
        tay
        ldz #0
.c:     lda [AT32],z
        sta ORIG,y
        iny
        inz
        cpz #8
        bne .c
        lda #0
        sta SFR,x
        sta STK,x
        inx
        bra .s
.o:     rts
; T5 / T6 = sprite anim X's sprite (INFO + 3401 + X x 8 + Z)
sprent: ldz #0
sprfld: txa
        asl a
        asl a
        asl a
        clc
        adc #<(INFO+3401)
        sta AT32
        lda #>(INFO+3401)
        adc #0
        sta AT32+1
        lda #((INFO >> 16) & 255)
        sta AT32+2
        lda #(INFO >> 24)
        sta AT32+3
        lda [AT32],z
        sta T5
        inz
        lda [AT32],z
        sta T6
        rts
; AT32 = sprite T5 / T6's table entry (SPRT + n x 8)
tabat:  lda T5
        sta T3
        lda T6
        sta T4
        ldy #3
.m:     asl T3
        rol T4
        dey
        bne .m
        clc
        lda #<SPRT
        adc T3
        sta AT32
        lda #>SPRT
        adc T4
        sta AT32+1
        lda #((SPRT >> 16) & 255)
        adc #0
        sta AT32+2
        lda #(SPRT >> 24)
        sta AT32+3
        rts

animrun:
        lda #0
        sta DREW
        inc TT                  ; tiles: every 17 frames (3 a second, as the IIgs)
        lda TT
        cmp #17
        bcc .sp
        lda #0
        sta TT
        jsr tiles
.sp:    jsr sprites
        lda DREW
        beq .o
        lda MODE
        ora EVRUN
        bne .o
        jmp drawview
.o:     rts

tiles:  lda TN
        bne .go
        rts
.go:    inc TFR
        ldx #0
.l:     cpx TN
        bcc .one
        inc DREW
        rts
.one:   txa                     ; its entry: INFO + 4097 + X x 20 (16 bits; 20 bytes each - tile, frames, 8 frames: b1055 - at 10 the
        sta T3                  ; 4th frame was the next entry's tile, the shore pasted over the grass)
        lda #0
        sta T4
        asl T3                  ; x 4
        rol T4
        asl T3
        rol T4
        lda T3
        sta T5
        lda T4
        sta T6
        asl T3                  ; x 16
        rol T4
        asl T3
        rol T4
        clc                     ; x 20
        lda T3
        adc T5
        sta T3
        lda T4
        adc T6
        sta T4
        clc
        lda T3
        adc #<(INFO+4097)
        sta AT32
        lda T4
        adc #>(INFO+4097)
        sta AT32+1
        lda #((INFO >> 16) & 255)
        sta AT32+2
        lda #(INFO >> 24)
        sta AT32+3
        ldz #2                  ; the frame now: TFR mod frames
        lda [AT32],z
        sta T5
        lda TFR
.md:    cmp T5
        bcc .f
        sec
        sbc T5
        bra .md
.f:     asl a
        clc
        adc #4
        taz
        lda [AT32],z            ; that frame's tile -> the tile (256 bytes, attic to attic)
        sta DSRC+1
        inz
        lda [AT32],z
        sta DSRC+2
        ldz #0
        lda [AT32],z
        sta DDST+1
        inz
        lda [AT32],z
        sta DDST+2
        lda #0
        sta DSRC
        sta DDST
        sta DCMD
        lda #TILEMB
        sta DMBS
        sta DMBD
        lda #<256
        sta DCNT
        lda #>256
        sta DCNT+1
        lda #6
        sta DTRANS
        phx
        jsr dmago
        plx
        inx
        lbra .l

sprites:
        ldx #0
.l:     cpx SN
        bcc .one
        rts
.one:   inc STK,x               ; its ticks (60ths - frames x 6 / 5: a frame is 1.2 of them)
        inc STK,x
        ldz #6
        jsr sprfld
        lda STK,x
        lsr a                   ; (ticks counted x 2: 2.4 a frame ~ x 2 / 2)
        cmp T5
        bcc .n
        lda #0
        sta STK,x
        ldz #4                  ; frames (bit 15 once)
        jsr sprfld
        lda T6
        and #$80
        sta T7
        lda SFR,x
        clc
        adc #1
        cmp T5
        bcc .k
        lda T7                  ; once: stays on the last
        bne .n
        lda #0
.k:     sta SFR,x
        phx
        jsr setframe
        plx
        inc DREW
.n:     inx
        bra .l
; sprite anim X's table entry: its own (frame 0) or its frame's (first other frame + frame - 1)
setframe:
        lda SFR,x
        bne .other
        jsr sprent
        jsr tabat
        txa
        asl a
        asl a
        asl a
        tay
        ldz #0
.c:     lda ORIG,y
        sta [AT32],z
        iny
        inz
        cpz #8
        bne .c
        rts
.other: ldz #2                  ; its first other frame
        jsr sprfld
        lda SFR,x
        sec
        sbc #1
        clc
        adc T5
        sta T5
        bcc .t
        inc T6
.t:     jsr tabat               ; the frame's entry: kept
        ldz #0
        ldy #0
.r:     lda [AT32],z
        sta FBUF,y
        inz
        iny
        cpy #8
        bne .r
        jsr sprent              ; into the sprite's
        jsr tabat
        ldz #0
        ldy #0
.w:     lda FBUF,y
        sta [AT32],z
        inz
        iny
        cpy #8
        bne .w
        rts

TN:     .byte 0
LT32  = $b4
SN:     .byte 0
TT:     .byte 0
TFR:    .byte 0
DREW:   .byte 0
SFR:    .fill 31                ; (b1050: 31 animated sprites - was 20)
STK:    .fill 31
FBUF:   .fill 8
ORIG:   .fill 248
