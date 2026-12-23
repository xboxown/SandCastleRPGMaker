; Sandcastle RPG Maker - the MEGA65 Ultima 6 player (b910, the first stage): the game's data loaded where it belongs (the disk
; builder's sections - Editor/MainWindow.Mega65Pack.cs), the VIC-IV in 40 x 25 with 16-bit character numbers and full-colour
; characters above 255, the 11 x 11 squares round the Avatar drawn by the DMA (each square's picture, then the objects and the
; Avatar over it - the DMA's see-through byte 0), the cursor keys walk (KERNAL GETIN). Loaded at $3000 by loader.s.
P32    = $e0                    ; a 32-bit flat address ([P32],z)
L32    = $e4                    ; a count
INFO   = $18000                 ; the game's facts (bank 1): see MainWindow.Mega65Pack.cs
I_FLAGS = 1024
I_OBJS  = 6144
SCREEN = $10000                 ; 40 x 25, 2 bytes a character
CELLS  = $10800                 ; the 121 view squares' characters (4 each, 64 bytes a character)
CELLCH = CELLS / 64             ; the first one's number
GFX    = $40000                 ; the pictures (banks 4-5)
MAPMB  = $80                    ; the map: $8000000 (the attic RAM)
VIEW   = 11

* = $3000
start:  jmp main
title:  .fill 41                ; $3003: the game's name (the disk builder)
dtrk:   .byte 0                 ; $302C: where the game's data is (the disk builder)
dsec:   .byte 0
dcount: .word 0
dkey:   .fill 4
tkeys:  .fill 32                ; $3034: test keys (0-ended; a test disk only - Engine/Mega65.cs), used before the keyboard

main:   lda #0
        sta $d020
        jsr loaddata
        jsr video
        jsr palette
        jsr screen
        jsr facts
        jsr drawview
loop:   jsr getkey
        beq loop
        ldx #1                  ; facing 1 north
        ldy #$ff
        cmp #145
        beq .ns
        ldx #0                  ; south
        ldy #1
        cmp #17
        beq .ns
        ldx #2                  ; east
        ldy #1
        cmp #29
        beq .ew
        ldx #3                  ; west
        ldy #$ff
        cmp #157
        beq .ew
        jmp loop
.ns:    stx FACING
        tya
        clc
        adc PY
        sta NY
        lda PX
        sta NX
        jmp .try
.ew:    stx FACING
        tya
        clc
        adc PX
        sta NX
        lda PY
        sta NY
.try:   jsr mayenter
        bcc .stay
        lda NX
        sta PX
        lda NY
        sta PY
.stay:  jsr drawview
        jmp loop

; a key: the next test key (after a pause), else the KERNAL's GETIN (0: none)
getkey: ldx TKI
        lda tkeys,x
        beq .k
        inc TKI
        ldy #0                  ; (a pause: ~half a second)
        ldx #0
        ldz #40
.w:     dex
        bne .w
        dey
        bne .w
        dez
        bne .w
        ldx TKI
        lda tkeys-1,x
        rts
.k:     jmp GETIN

; ---- the game's data: the sections, each to its address ----
loaddata:
        jsr dopen
        lda #0
        sta HAVE
        jsr getb
        sta NSEC
        jsr getb                ; (at most 255 sections)
        ldx #0
.h:     cpx NSEC
        beq .hd
        stx T0
        ldy #0
.h1:    jsr getb                ; address (4), length (4)
        ldx T0
        pha
        txa
        asl a
        asl a
        asl a
        sta T1
        tya
        clc
        adc T1
        tax
        pla
        sta SECT,x
        iny
        cpy #8
        bne .h1
        ldx T0
        inx
        jmp .h
.hd:    lda #0
        sta T0
.s:     lda T0
        cmp NSEC
        beq .done
        asl a
        asl a
        asl a
        tax
        lda SECT,x
        sta P32
        lda SECT+1,x
        sta P32+1
        lda SECT+2,x
        sta P32+2
        lda SECT+3,x
        sta P32+3
        lda SECT+4,x
        sta L32
        lda SECT+5,x
        sta L32+1
        lda SECT+6,x
        sta L32+2
        lda SECT+7,x
        sta L32+3
.b:     lda L32
        ora L32+1
        ora L32+2
        ora L32+3
        beq .nexts
        jsr getb
        ldz #0
        sta [P32],z
        inc P32
        bne .i
        inc P32+1
        bne .i
        inc P32+2
        bne .i
        inc P32+3
.i:     lda L32
        bne .d0
        lda L32+1
        bne .d1
        lda L32+2
        bne .d2
        dec L32+3
.d2:    dec L32+2
.d1:    dec L32+1
.d0:    dec L32
        inc LOADED              ; (the border flickers while loading)
        lda LOADED
        and #$f0
        bne .b
        inc $d020
        jmp .b
.nexts: inc T0
        jmp .s
.done:  jsr dclose
        lda #0
        sta $d020
        rts

; the data's next byte (the sectors read and decrypted as they are needed)
getb:   stx GX                  ; (X and Y kept: the reading and decrypting use them)
        sty GY
        lda HAVE
        bne .h
        jsr readsec
        jsr decrypt
        jsr dnext
        lda #0
        sta BPOS
        lda #1
        sta HAVE
.h:     ldx BPOS
        lda buf,x
        inx
        stx BPOS
        bne .r
        ldx #0
        stx HAVE
.r:     ldx GX
        ldy GY
        rts

; ---- the VIC-IV: 320 x 200, 40 columns, 16-bit character numbers, full colour above 255 ----
video:  lda #$47                ; the VIC-IV's registers
        sta $d02f
        lda #$53
        sta $d02f
        lda $d031               ; 40 columns, 200 lines (first: $d031 resets the VIC-IV's own)
        and #%01110111
        sta $d031
        lda #0
        sta $d020
        sta $d021
        lda $d054               ; CHR16 + FCLRHI
        ora #%00000101
        sta $d054
        lda #80                 ; 80 bytes a row
        sta $d058
        lda #0
        sta $d059
        lda #40                 ; 40 characters a row
        sta $d05e
        lda $d063
        and #%11001111
        sta $d063
        lda #<SCREEN
        sta $d060
        lda #>SCREEN
        sta $d061
        lda #(SCREEN >> 16)
        sta $d062
        lda #0
        sta $d064
        sta $d065
        rts

; the game's colours into palette entries 16 on (0-15: the system's)
palette:
        lda $d070               ; the CPU and the screen both on palette bank 0
        and #%00001111
        sta $d070
        lda #<(INFO+22)
        jsr infoat
        ldz #0
        lda [P32],z
        sta PALN
        lda #16
        sta T0
        lda #<(INFO+24+48)      ; (entry 16: 24 + 16 x 3)
        jsr infoat
.p:     lda T0
        cmp PALN
        beq .x
        ldz #0
        lda [P32],z
        jsr swapn
        ldx T0
        sta $d100,x
        ldz #1
        lda [P32],z
        jsr swapn
        ldx T0
        sta $d200,x
        ldz #2
        lda [P32],z
        jsr swapn
        ldx T0
        sta $d300,x
        clc
        lda P32
        adc #3
        sta P32
        bcc .n
        inc P32+1
.n:     inc T0
        bne .p
.x:     rts
swapn:  sta T1                  ; a colour value as the palette wants it: its nybbles swapped
        asl a
        asl a
        asl a
        asl a
        sta T2
        lda T1
        lsr a
        lsr a
        lsr a
        lsr a
        ora T2
        rts
; P32 = INFO + A (A: the low byte of an address in INFO's first page)
infoat: sta P32
        lda #>INFO
        sta P32+1
        lda #(INFO >> 16)
        sta P32+2
        lda #0
        sta P32+3
        rts

; ---- the screen: spaces, then the view's 121 squares (each 2 x 2 characters of its own) ----
screen: lda #<SCREEN
        sta P32
        lda #>SCREEN
        sta P32+1
        lda #(SCREEN >> 16)
        sta P32+2
        lda #0
        sta P32+3
        ldx #0                  ; 1000 characters: space (32, 0)
        ldy #4
.f:     ldz #0
        lda #32
        sta [P32],z
        ldz #1
        lda #0
        sta [P32],z
        jsr p32add2
        dex
        bne .f
        dey
        bne .f
        lda #0                  ; colour RAM ($FF80000): 0, white for the text
        sta P32
        sta P32+1
        lda #$f8
        sta P32+2
        lda #$0f
        sta P32+3
        ldx #0
        ldy #4
.c:     ldz #0
        lda #0
        sta [P32],z
        ldz #1
        lda #1
        sta [P32],z
        jsr p32add2
        dex
        bne .c
        dey
        bne .c
        lda #<CELLCH            ; the squares' characters, row by row
        sta CH
        lda #>CELLCH
        sta CH+1
        lda #0
        sta T0                  ; cy
.r:     lda T0                  ; row 1 + cy x 2, column 1: SCREEN + ((1 + 2cy) x 40 + 1) x 2
        asl a
        tax
        inx
        stx T1                  ; the row
        lda #<(SCREEN+2)
        sta P32
        lda #>(SCREEN+2)
        sta P32+1
        lda #(SCREEN >> 16)
        sta P32+2
        lda #0
        sta P32+3
        ldx T1
.rr:    beq .rx
        clc
        lda P32
        adc #80
        sta P32
        bcc .rn
        inc P32+1
.rn:    dex
        jmp .rr
.rx:    lda #0
        sta T2                  ; cx
.cl:    ldz #0                  ; top left, top right (this row), bottom left, bottom right (the next)
        lda CH
        sta [P32],z
        ldz #1
        lda CH+1
        sta [P32],z
        jsr chinc
        ldz #2
        lda CH
        sta [P32],z
        ldz #3
        lda CH+1
        sta [P32],z
        jsr chinc
        ldz #80
        lda CH
        sta [P32],z
        ldz #81
        lda CH+1
        sta [P32],z
        jsr chinc
        ldz #82
        lda CH
        sta [P32],z
        ldz #83
        lda CH+1
        sta [P32],z
        jsr chinc
        clc
        lda P32
        adc #4
        sta P32
        bcc .cn
        inc P32+1
.cn:    inc T2
        lda T2
        cmp #VIEW
        bne .cl
        inc T0
        lda T0
        cmp #VIEW
        beq .sx
        jmp .r
.sx:    rts
chinc:  inc CH
        bne .x
        inc CH+1
.x:     rts
p32add2:
        clc
        lda P32
        adc #2
        sta P32
        bcc .x
        inc P32+1
        bne .x
        inc P32+2
.x:     rts

; ---- the game's facts: the map's size, the start, the Avatar's pictures; the map's row offsets ----
facts:  lda #<INFO
        jsr infoat
        ldz #0
        lda [P32],z
        sta MAPW
        ldz #1
        lda [P32],z
        sta MAPW+1
        ldz #2
        lda [P32],z
        sta MAPH
        ldz #3
        lda [P32],z
        sta MAPH+1
        ldz #4
        lda [P32],z
        sta PX
        ldz #6
        lda [P32],z
        sta PY
        ldz #12
        lda [P32],z
        sta OBJN
        ldz #13
        lda [P32],z
        sta OBJN+1
        ldx #0
.a:     txa
        clc
        adc #14
        taz
        lda [P32],z
        sta AVPIC,x
        inx
        cpx #8
        bne .a
        lda #0                  ; ROW[y] = y x width x 2
        sta T0
        sta T1
        sta T2
        ldx #0
.w:     lda T0
        sta ROWLO,x
        lda T1
        sta ROWMI,x
        lda T2
        sta ROWHI,x
        clc
        lda T0
        adc MAPW
        sta T0
        lda T1
        adc MAPW+1
        sta T1
        bcc .w1
        inc T2
.w1:    clc
        lda T0
        adc MAPW
        sta T0
        lda T1
        adc MAPW+1
        sta T1
        bcc .w2
        inc T2
.w2:    inx
        bne .w
        lda #0
        sta FACING
        rts

; the map's square at (MX, MY) (both in it): A = its picture's low byte, X = high
tileat: ldx MY
        clc
        lda MX
        asl a
        sta T3
        lda #0
        rol a
        sta T4
        lda ROWLO,x
        clc
        adc T3
        sta P32
        lda ROWMI,x
        adc T4
        sta P32+1
        lda ROWHI,x
        adc #0
        sta P32+2
        lda #$08                ; $8000000
        sta P32+3
        ldz #1
        lda [P32],z
        tax
        ldz #0
        lda [P32],z
        rts

; ---- the view: 11 x 11 squares round the Avatar ----
drawview:
        sec                     ; the view's corner: PX - 5, PY - 5 (16-bit, maybe below 0)
        lda PX
        sbc #5
        sta VX
        lda #0
        sbc #0
        sta VX+1
        sec
        lda PY
        sbc #5
        sta VY
        lda #0
        sbc #0
        sta VY+1
        lda #0
        sta K
        sta T5                  ; cy
.y:     lda #0
        sta T6                  ; cx
.x:     clc                     ; MX, MY = the corner + cx, cy - outside the map: nothing (black)
        lda VX
        adc T6
        sta MX
        lda VX+1
        adc #0
        bne .out
        lda MX
        ldx MAPW+1
        bne .xin
        cmp MAPW
        bcs .out
.xin:   clc
        lda VY
        adc T5
        sta MY
        lda VY+1
        adc #0
        bne .out
        lda MY
        ldx MAPH+1
        bne .yin
        cmp MAPH
        bcs .out
.yin:   jsr tileat
        sta DSRC+1              ; GFX + picture x 256
        txa
        clc
        adc #(GFX >> 16)
        sta DSRC+2
        lda #0
        sta DSRC
        sta DCMD                ; copy
        jmp .go
.out:   lda #3                  ; fill with 0
        sta DCMD
        lda #0
        sta DSRC
        sta DSRC+1
        sta DSRC+2
.go:    lda #6                  ; not see-through
        sta DTRANS
        jsr dmacell
        inc K
        inc T6
        lda T6
        cmp #VIEW
        bne .x
        inc T5
        lda T5
        cmp #VIEW
        lbne .y
        jsr drawobjects
        lda #60                 ; the Avatar in the middle (5, 5)
        sta K
        lda FACING
        asl a
        tax
        lda AVPIC,x
        ldy AVPIC+1,x
        jmp overlay

; the objects in view, over their squares
drawobjects:
        lda #<(INFO+I_OBJS)
        sta P32
        lda #>(INFO+I_OBJS)
        sta P32+1
        lda #(INFO >> 16)
        sta P32+2
        lda #0
        sta P32+3
        lda OBJN
        sta T5
        lda OBJN+1
        sta T6
.o:     lda T5
        ora T6
        bne .one
        rts
.one:   ldz #0                  ; dx = x - VX (0-10), dy = y - VY
        sec
        lda [P32],z
        sbc VX
        sta T3
        ldz #1
        lda [P32],z
        sbc VX+1
        bne .n
        lda T3
        cmp #VIEW
        bcs .n
        ldz #2
        sec
        lda [P32],z
        sbc VY
        sta T4
        ldz #3
        lda [P32],z
        sbc VY+1
        bne .n
        lda T4
        cmp #VIEW
        bcs .n
        lda T4                  ; K = dy x 11 + dx
        asl a
        asl a
        asl a
        clc
        adc T4
        adc T4
        adc T4
        adc T3
        sta K
        ldz #4
        lda [P32],z
        pha
        ldz #5
        lda [P32],z
        and #$7f
        tay
        pla
        jsr overlay
.n:     clc
        lda P32
        adc #6
        sta P32
        bcc .nc
        inc P32+1
        bne .nc
        inc P32+2
.nc:    lda T5
        bne .d
        dec T6
.d:     dec T5
        jmp .o

; picture A (low), Y (high) laid over square K - its byte 0 see-through
overlay:
        sta DSRC+1
        tya
        clc
        adc #(GFX >> 16)
        sta DSRC+2
        lda #0
        sta DSRC
        sta DCMD
        lda #7
        sta DTRANS
; the DMA: 256 bytes from DSRC (or a fill) into square K's characters
dmacell:
        lda #0
        sta DDST
        lda K
        clc
        adc #>CELLS
        sta DDST+1
        lda #(CELLS >> 16)
        sta DDST+2
        lda #0
        sta $d702               ; the list: bank 0, MB 0
        sta $d704
        lda #>dmalist
        sta $d701
        lda #<dmalist
        sta $d705               ; (an enhanced job)
        rts

dmalist:
        .byte $0b               ; F018B lists
        .byte $80, 0            ; source MB
        .byte $81, 0            ; destination MB
        .byte $86, 0            ; the see-through byte
DTRANS: .byte $06               ; $06 / $07: see-through off / on
        .byte 0
DCMD:   .byte 0                 ; 0 copy, 3 fill
        .word 256
DSRC:   .byte 0, 0, 0
DDST:   .byte 0, 0, 0
        .byte 0
        .word 0

; may the Avatar go onto (NX, NY)? carry set: yes - inside the map, a square one can walk on, no solid object there
mayenter:
        lda NX
        sta MX
        lda NY
        sta MY
        lda MAPW+1
        bne .x1
        lda MX
        cmp MAPW
        bcs .no
.x1:    lda MAPH+1
        bne .y1
        lda MY
        cmp MAPH
        bcs .no
.y1:    lda PX                  ; (NX = 255 from 0, wrapped: not next to the Avatar)
        sec
        sbc NX
        cmp #2
        bcc .ok1
        cmp #$ff
        bne .no
.ok1:   lda PY
        sec
        sbc NY
        cmp #2
        bcc .ok2
        cmp #$ff
        bne .no
.ok2:   jsr tileat              ; its square's rules (INFO + I_FLAGS + picture)
        stx T4
        clc
        adc #<(INFO+I_FLAGS)
        sta P32
        lda T4
        adc #>(INFO+I_FLAGS)
        sta P32+1
        lda #(INFO >> 16)
        sta P32+2
        lda #0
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
; carry set: a solid object at (NX, NY)
solidat:
        lda #<(INFO+I_OBJS)
        sta P32
        lda #>(INFO+I_OBJS)
        sta P32+1
        lda #(INFO >> 16)
        sta P32+2
        lda #0
        sta P32+3
        lda OBJN
        sta T5
        lda OBJN+1
        sta T6
.o:     lda T5
        ora T6
        beq .none
        ldz #0
        lda [P32],z
        cmp NX
        bne .n
        ldz #2
        lda [P32],z
        cmp NY
        bne .n
        ldz #5
        lda [P32],z
        bmi .yes
.n:     clc
        lda P32
        adc #6
        sta P32
        bcc .nc
        inc P32+1
        bne .nc
        inc P32+2
.nc:    lda T5
        bne .d
        dec T6
.d:     dec T5
        jmp .o
.none:  clc
        rts
.yes:   sec
        rts

        .include "m65disk.s"

TKI:    .byte 0
HAVE:   .byte 0
GX:     .byte 0
GY:     .byte 0
BPOS:   .byte 0
NSEC:   .byte 0
LOADED: .byte 0
PALN:   .byte 0
T0:     .byte 0
T1:     .byte 0
T2:     .byte 0
T3:     .byte 0
T4:     .byte 0
T5:     .byte 0
T6:     .byte 0
CH:     .word 0
K:      .byte 0
MAPW:   .word 0
MAPH:   .word 0
PX:     .byte 0
PY:     .byte 0
NX:     .byte 0
NY:     .byte 0
MX:     .byte 0
MY:     .byte 0
VX:     .word 0
VY:     .word 0
FACING: .byte 0
OBJN:   .word 0
AVPIC:  .fill 8
SECT:   .fill 64                ; 8 sections: address, length
ROWLO:  .fill 256
ROWMI:  .fill 256
ROWHI:  .fill 256
        .fill (256 - (* & 255)) & 255
buf:    .fill 256
