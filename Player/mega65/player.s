; Sandcastle RPG Maker - the MEGA65 Ultima 6 player (b910, the first stage): the game's data loaded where it belongs (the disk
; builder's sections - Editor/MainWindow.Mega65Pack.cs), the VIC-IV in 40 x 25 with 16-bit character numbers and full-colour
; characters above 255, the 11 x 11 squares round the Avatar drawn by the DMA (each square's picture, then the objects and the
; Avatar over it - the DMA's see-through byte 0), the cursor keys walk (KERNAL GETIN). Loaded at $3000 by loader.s.
P32    = $e0                    ; a 32-bit flat address ([P32],z)
L32    = $e4                    ; a count
INFO   = $8040000               ; the game's facts (the attic RAM - bank 1 holds the screen, the view's squares, the font): MainWindow.Mega65Pack.cs
I_FLAGS = 1024
I_OBJS  = 6144
SCREEN = $40000                 ; 40 x 25, 2 bytes a character (bank 4 - banks 0 and 1 are the system's, 2-3 its ROM)
CELLS  = $41000                 ; the 121 view squares' characters (4 each, 64 bytes a character)
CELLCH = CELLS / 64             ; the first one's number
GFXMB  = $81                    ; the pictures: $8100000 on (the attic RAM - the DMA copies them into the view's squares)
MAPMB  = $80                    ; the map: $8000000 (the attic RAM)
VIEW   = 11
FONT   = $40800                 ; the game's own in-game font (Ultima 6's), 1-bit characters 0-255 = ASCII
I_AVNAME = 800
I_MAPNAME = 840
Q32    = $e8                    ; the colour RAM's flat address (with P32's screen one)
STRP   = $ec                    ; a text in bank 0
PANELC = 24                     ; the panel: columns 24-39
MSGROW = 14                     ; the message scroll: rows 14-22, 16 columns
MSGW   = 16
MSGH   = 9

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
        jsr panel
        lda #<welcome
        ldx #>welcome
        jsr msg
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
        bcs .go
        lda #<blocked
        ldx #>blocked
        jsr msg
        jmp .stay
.go:    lda NX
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
        lbeq .done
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
.b:     lda L32                 ; the section unpacked into its own memory (MainWindow.Mega65Pack.cs Mega65Pack)
        ora L32+1
        ora L32+2
        ora L32+3
        bne .tok
        jmp .nexts
.tok:   inc LOADED              ; (the border flickers while loading)
        lda LOADED
        and #$0f
        bne .t
        inc $d020
.t:     jsr getb
        bmi .match
        tax                     ; $00-$7F: that many + 1 bytes as they are
        inx
.lit:   jsr getb
        ldz #0
        sta [P32],z
        jsr p32inc
        jsr ldec
        dex
        bne .lit
        jmp .b
.match: and #$7f                ; $80 on: (it - $80) + 3 bytes from the distance back that follows
        clc
        adc #3
        tax
        jsr getb
        sta T1
        jsr getb
        sta T2
        sec
        lda P32
        sbc T1
        sta Q32
        lda P32+1
        sbc T2
        sta Q32+1
        lda P32+2
        sbc #0
        sta Q32+2
        lda P32+3
        sbc #0
        sta Q32+3
.cp:    ldz #0
        lda [Q32],z
        sta [P32],z
        jsr p32inc
        inc Q32
        bne .q
        inc Q32+1
        bne .q
        inc Q32+2
        bne .q
        inc Q32+3
.q:     jsr ldec
        dex
        bne .cp
        jmp .b
.nexts: inc T0
        jmp .s
.done:  jsr dclose
        lda #0
        sta $d020
        rts

p32inc: inc P32
        bne .x
        inc P32+1
        bne .x
        inc P32+2
        bne .x
        inc P32+3
.x:     rts
; L32 one fewer
ldec:   lda L32
        bne .d0
        lda L32+1
        bne .d1
        lda L32+2
        bne .d2
        dec L32+3
.d2:    dec L32+2
.d1:    dec L32+1
.d0:    dec L32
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
.r:     pha                     ; (the flags: the byte's own, after X and Y are back)
        ldx GX
        ldy GY
        pla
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
        lda $d05d               ; the "hot registers" off: nothing writing $d011 / $d016 / $d018 / $d031 undoes this
        and #$7f
        sta $d05d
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
        lda #<FONT              ; the text characters: the game's font
        sta $d068
        lda #>FONT
        sta $d069
        lda #(FONT >> 16)
        sta $d06a
        rts

; the game's palette (all of it: 0 black, 1 white, 2 yellow, 3 grey - the text's - and its own colours from 4)
palette:
        lda $d070               ; the CPU and the screen both on palette bank 0
        and #%00001111
        sta $d070
        lda #<(INFO+22)
        jsr infoat
        ldz #0
        lda [P32],z
        sta PALN
        lda #0                  ; every entry the game gives: 0 black, 1-3 the text's, 4 on its own colours
        sta T0
        lda #<(INFO+24)
        jsr infoat
.p:     ldz #0                  ; (PALN 0: all 256 - the loop ends when T0 wraps)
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
        beq .x
        lda T0
        cmp PALN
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
        lda #((INFO >> 16) & 255)
        sta P32+2
        lda #(INFO >> 24)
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


; ---- text: the game's font on the screen (characters below 256 are text; their colour from the colour RAM) ----
; P32 / Q32 on row TROW, column TCOL
textat: lda TROW                ; (row x 40 + column) x 2
        sta T3
        lda #0
        sta T4
        ldx #5                  ; row x 32 + row x 8
.m1:    asl T3
        rol T4
        dex
        bne .m1
        lda TROW
        sta T1
        lda #0
        sta T2
        ldx #3
.m2:    asl T1
        rol T2
        dex
        bne .m2
        clc
        lda T3
        adc T1
        sta T3
        lda T4
        adc T2
        sta T4
        clc
        lda T3
        adc TCOL
        sta T3
        bcc .m3
        inc T4
.m3:    asl T3
        rol T4
        clc
        lda T3
        adc #<SCREEN
        sta P32
        lda T4
        adc #>SCREEN
        sta P32+1
        lda #(SCREEN >> 16)
        sta P32+2
        lda #0
        sta P32+3
        lda T3
        sta Q32
        lda T4
        sta Q32+1
        lda #$f8
        sta Q32+2
        lda #$0f
        sta Q32+3
        rts
; character A at P32 / Q32 in colour TCOLR, both moved on
putch:  ldz #0
        sta [P32],z
        lda #0
        sta [Q32],z             ; (byte 0: the attributes - plain text; byte 1: the colour)
        ldz #1
        lda #0
        sta [P32],z
        lda TCOLR
        sta [Q32],z
        clc
        lda P32
        adc #2
        sta P32
        bcc .a
        inc P32+1
.a:     clc
        lda Q32
        adc #2
        sta Q32
        bcc .b
        inc Q32+1
.b:     rts
; the text at STRP (0-ended), from TROW / TCOL; at most TMAX characters, the rest of them spaces
puts:   jsr textat
        ldy #0
.p:     lda (STRP),y
        beq .sp
        sty T6
        jsr putch
        ldy T6
        iny
        cpy TMAX
        bne .p
        rts
.sp:    cpy TMAX
        beq .x
        sty T6
        lda #32
        jsr putch
        ldy T6
        iny
        jmp .sp
.x:     rts

; the panel: the Avatar's name; under the view, the map's name
panel:  lda #1
        sta TROW
        lda #PANELC
        sta TCOL
        lda #16
        sta TMAX
        lda #2                  ; yellow
        sta TCOLR
        lda #<AVNAME
        sta STRP
        lda #>AVNAME
        sta STRP+1
        jsr puts
        lda #23
        sta TROW
        lda #1
        sta TCOL
        lda #22
        sta TMAX
        lda #3                  ; grey
        sta TCOLR
        lda #<MAPNAME
        sta STRP
        lda #>MAPNAME
        sta STRP+1
        jmp puts

; ---- the message scroll: a message (A low, X high: 0-ended) on a new line, words kept whole ----
msg:    sta STRP
        stx STRP+1
        lda MCOL
        beq .w
        jsr mnewline
.w:     ldy #0
.word:  lda (STRP),y            ; the word's length
        beq .show
        cmp #32
        bne .len
        iny                     ; a space: one between words (none at a line's start)
        lda MCOL
        beq .word
        cmp #MSGW
        beq .word
        lda #32
        jsr mput
        jmp .word
.len:   sty T5
        ldx #0
.l:     lda (STRP),y
        beq .ld
        cmp #32
        beq .ld
        inx
        iny
        bne .l
.ld:    ldy T5
        txa                     ; it doesn't fit what is left of the line: the next line
        clc
        adc MCOL
        cmp #MSGW+1
        bcc .c
        lda MCOL
        beq .c
        jsr mnewline
.c:     lda (STRP),y
        beq .show
        cmp #32
        beq .word
        jsr mput
        iny
        jmp .c
.show:  jmp mshow
; a character into the scroll (a full line: the next one first)
mput:   pha
        lda MCOL
        cmp #MSGW
        bcc .in
        sty T6
        jsr mnewline
        ldy T6
.in:    lda #MSGH-1             ; the last line
        asl a
        asl a
        asl a
        asl a
        clc
        adc MCOL
        tax
        pla
        sta MSGBUF,x
        inc MCOL
        rts
; the lines up one, the last one empty
mnewline:
        ldx #0
.u:     lda MSGBUF+MSGW,x
        sta MSGBUF,x
        inx
        cpx #MSGW*(MSGH-1)
        bne .u
        lda #32
.e:     sta MSGBUF,x
        inx
        cpx #MSGW*MSGH
        bne .e
        lda #0
        sta MCOL
        rts
; the scroll on the screen
mshow:  lda #0
        sta T5
.r:     clc
        lda T5
        adc #MSGROW
        sta TROW
        lda #PANELC
        sta TCOL
        jsr textat
        lda #1                  ; white
        sta TCOLR
        lda T5
        asl a
        asl a
        asl a
        asl a
        tax
        ldy #MSGW
.c:     lda MSGBUF,x
        stx T6
        sty T4
        jsr putch
        ldx T6
        ldy T4
        inx
        dey
        bne .c
        inc T5
        lda T5
        cmp #MSGH
        bne .r
        rts

welcome: .text "Welcome to Britannia."
        .byte 0
blocked: .text "Blocked!"
        .byte 0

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
        lda #<(INFO+I_AVNAME)   ; the Avatar's and the map's names into bank 0
        sta P32
        lda #>(INFO+I_AVNAME)
        sta P32+1
        ldz #0
.n:     lda [P32],z
        pha
        tza
        tax
        pla
        sta AVNAME,x
        inz
        cpz #80
        bne .n
        ldx #0                  ; the scroll empty
        lda #32
.e:     sta MSGBUF,x
        inx
        cpx #MSGW*MSGH
        bne .e
        lda #0
        sta MCOL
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
        sta DSRC+1              ; $8100000 + picture x 256
        stx DSRC+2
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
        lda #((INFO >> 16) & 255)
        sta P32+2
        lda #(INFO >> 24)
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
        sty DSRC+2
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
        .byte $80, GFXMB        ; source MB (the pictures; a fill ignores it)
        .byte $81, 0            ; destination MB (chip RAM)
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
        lda #((INFO >> 16) & 255)
        sta P32+2
        lda #(INFO >> 24)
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
        lda #((INFO >> 16) & 255)
        sta P32+2
        lda #(INFO >> 24)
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
TROW:   .byte 0
TCOL:   .byte 0
TMAX:   .byte 0
TCOLR:  .byte 1
MCOL:   .byte 0
MSGBUF: .fill 16*9
AVNAME: .fill 40                ; (the names: INFO + 800 on, copied whole - the map's at +40)
MAPNAME: .fill 40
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
