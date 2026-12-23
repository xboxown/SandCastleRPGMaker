; Sandcastle RPG Maker - MEGA65 Ultima 6 player: op 48 EXT's sub-commands (the IIgs's ext.s; Engine/AppleIIgsTalk.cs ExtOp) and the
; game's history (hist.s). b915: the dispatcher, 52 HIST - the rest ported build by build (one not ported yet ends the code).
HIST_MAX = 256
HISTW  = $cc                    ; an entry ([HISTW],z: bank 5 - m65data.s HIST32)

t_ext:  ldz #1
        lda [TALKW],z
        cmp #52
        bne .x40
        jmp xthist
.x40:   cmp #40                 ; LOG (overlay 2)
        bne .x45
        lda #2
        jsr ovload
        jmp OV+0
.x45:   cmp #45                 ; SCENE (overlay 2)
        bne .x51
        lda #2
        jsr ovload
        jmp OV+3
.x51:   cmp #18                 ; objects (overlay 3): 18-22
        bcc .x51b
        cmp #23
        bcs .x51b
        sec
        sbc #18
        sta T3                  ; x 3
        asl a
        clc
        adc T3
        sta .jp+1
        lda #3
        jsr ovload
.jp:    jmp OV
.x51b:  cmp #60                 ; FIRE (overlay 7)
        bne .x51c
        lda #7
        jsr ovload
        jmp OV+0
.x51c:  cmp #46                 ; HUD (overlay 8)
        bne .x51d
        lda #8
        jsr ovload
        jmp OV+3
.x51d:  cmp #15                 ; LOOK, NAME, RES (overlay 9)
        bcc .x51e
        cmp #18
        bcs .x51e
        sec
        sbc #15
        sta T3
        asl a
        clc
        adc T3
        sta .j9+1
        lda #9
        jsr ovload
.j9:    jmp OV
.x51e:  cmp #23                 ; COUNT, INSIDE (overlay 10)
        bne .x24
        lda #10
        jsr ovload
        jmp OV+0
.x24:   cmp #24
        bne .x27
        lda #10
        jsr ovload
        jmp OV+3
.x27:   ldx #6                  ; 27 28 29 31 32 (overlay 10)
        cmp #27
        beq .o10
        ldx #9
        cmp #28
        beq .o10
        ldx #12
        cmp #29
        beq .o10
        ldx #15
        cmp #31
        beq .o10
        ldx #18
        cmp #32
        bne .x51f
.o10:   stx .j10+1
        lda #10
        jsr ovload
.j10:   jmp OV
.x51f:  cmp #9                  ; SHAKE, FADE, FLASH (overlay 11)
        bcc .x51g
        cmp #12
        bcs .x51g
        sec
        sbc #9
        sta T3
        asl a
        clc
        adc T3
        sta .j11+1
        lda #11
        jsr ovload
.j11:   jmp OV
.x51g:  cmp #3                  ; ANIM, POSE (overlay 11)
        bne .x1
        lda #11
        jsr ovload
        jmp OV+9
.x1:    cmp #1
        bne .x51h
        lda #11
        jsr ovload
        jmp OV+12
.x51h:  cmp #51
        bne .xs
        lda #0
        jsr ovload
        jmp OV+42
.xs:    jmp extskip
.x:     jmp endtalk

; EXT 52 HIST kind a b (7 bytes): something happened (an event's page starting: Event executed 16, Event page executed 17)
xthist: ldz #2
        lda [TALKW],z
        sta HSK
        ldz #3
        jsr tword
        sta HSA
        stx HSA+1
        ldz #5
        jsr tword
        sta HSB
        stx HSB+1
        jsr histrec
        lda #7
        jsr tpcadd
        jmp runtalk

; the history: kind HSK, a HSA, b HSB once more (a new entry - full: the oldest's place - with how many and the game minute)
; entries of 12 bytes: kind (2), a, b, how many, the minute (4)
histrec:
        lda #<HIST32            ; (bank 5: m65data.s)
        sta HISTW
        lda #>HIST32
        sta HISTW+1
        lda #(HIST32 >> 16)
        sta HISTW+2
        lda #0
        sta HISTW+3
        ldx #0
.f:     cpx HISTN
        beq .new
        ldz #0
        lda [HISTW],z
        cmp HSK
        bne .n
        ldz #2
        lda [HISTW],z
        cmp HSA
        bne .n
        inz
        lda [HISTW],z
        cmp HSA+1
        bne .n
        inz
        lda [HISTW],z
        cmp HSB
        bne .n
        inz
        lda [HISTW],z
        cmp HSB+1
        bne .n
        jmp .have
.n:     clc
        lda HISTW
        adc #12
        sta HISTW
        bcc .n1
        inc HISTW+1             ; (HIST32's 3 KB never crosses a bank)
.n1:    inx
        jmp .f
.new:   cpx #HIST_MAX-1         ; full: the first place again
        bcc .add
        ldx #0
        stx HISTN
        lda #<HIST32            ; (bank 5: m65data.s)
        sta HISTW
        lda #>HIST32
        sta HISTW+1
        lda #(HIST32 >> 16)
        sta HISTW+2
        lda #0
        sta HISTW+3
.add:   ldz #0
        lda HSK
        sta [HISTW],z
        inz
        lda #0
        sta [HISTW],z
        inz
        lda HSA
        sta [HISTW],z
        inz
        lda HSA+1
        sta [HISTW],z
        inz
        lda HSB
        sta [HISTW],z
        inz
        lda HSB+1
        sta [HISTW],z
        inz
        lda #0
        sta [HISTW],z
        inz
        sta [HISTW],z
        inc HISTN
.have:  ldz #6                  ; once more (at most 65535)
        lda [HISTW],z
        clc
        adc #1
        sta [HISTW],z
        inz
        lda [HISTW],z
        adc #0
        bcs .c
        sta [HISTW],z
.c:     jsr gamenow             ; the game minute (day x 1440 + hour x 60 + minute)
        ldz #8
        lda GNOW
        sta [HISTW],z
        inz
        lda GNOW+1
        sta [HISTW],z
        inz
        lda GNOW+2
        sta [HISTW],z
        inz
        lda GNOW+3
        sta [HISTW],z
        rts

HSK:    .byte 0
HSA:    .word 0
HSB:    .word 0
HISTN:  .byte 0
GNOW:   .fill 4
GT0:    .fill 3
GT1:    .fill 3

; GNOW = the game's minute: day x 1440 + hour x 60 + minute
gamenow:
        lda #0
        sta GNOW+2
        sta GNOW+3
        lda DAY
        sta GNOW
        lda DAY+1
        sta GNOW+1
        ldx #0                  ; x 1440 = x 1024 + x 256 + x 128 + x 32
        lda #0
        sta GT0
        sta GT0+1
        sta GT0+2
        ldy #0
.m:     lda GNOW                ; (shifting a copy: 5, 7, 8, 10)
        sta GT1
        lda GNOW+1
        sta GT1+1
        lda #0
        sta GT1+2
        lda SHIFTS,y
        tax
.sh:    asl GT1
        rol GT1+1
        rol GT1+2
        dex
        bne .sh
        clc
        lda GT0
        adc GT1
        sta GT0
        lda GT0+1
        adc GT1+1
        sta GT0+1
        lda GT0+2
        adc GT1+2
        sta GT0+2
        iny
        cpy #4
        bne .m
        lda HOUR                ; + hour x 60
        sta EXA
        lda #0
        sta EXA+1
        lda #60
        sta EXB
        lda #0
        sta EXB+1
        jsr smul
        clc
        lda GT0
        adc EXA
        sta GT0
        lda GT0+1
        adc EXA+1
        sta GT0+1
        bcc .h
        inc GT0+2
.h:     clc
        lda GT0
        adc MINUTE
        sta GNOW
        lda GT0+1
        adc #0
        sta GNOW+1
        lda GT0+2
        adc #0
        sta GNOW+2
        rts
SHIFTS: .byte 5, 7, 8, 10

; an EXT command not ported yet: stepped over (its length - the IIgs's ext.s; the variable ones worked out), the code goes on
extskip:
        ldz #1
        lda [TALKW],z
        cmp #72
        bcs .end
        tax
        lda EXTLEN,x
        bne .go
        cpx #1                  ; POSE: 9 + 3n (n at 6)
        bne .v3
        ldz #6
        lda [TALKW],z
        ldy #9
        bra .m3
.v3:    cpx #3                  ; ANIM: 11 + 3n (n at 8)
        bne .v26
        ldz #8
        lda [TALKW],z
        ldy #11
.m3:    sta T3                  ; Y + 3 x A
        asl a
        clc
        adc T3
        sta T3
        tya
        clc
        adc T3
        bra .go
.v26:   cpx #26                 ; EQUIPPED: 12 + 4n (n at 11)
        bne .v62
        ldz #11
        lda [TALKW],z
        ldy #12
        bra .m4
.v62:   cpx #62                 ; SELECT, TILE: 7 + 4n (n at 6)
        beq .s62
        cpx #63
        bne .v46
.s62:   ldz #6
        lda [TALKW],z
        ldy #7
.m4:    asl a
        asl a
        sta T3
        tya
        clc
        adc T3
        bra .go
.v46:   cpx #46                 ; HUD: by its mode
        bne .end
        ldz #2
        lda [TALKW],z
        tax
        lda HUDLEN,x
        bne .go
        ldz #5                  ; mode 3 MOVE i back x-formula y-formula: past both formulas
        jsr skipexpr
        jsr skipexpr
        tza
.go:    jsr tpcadd
        jmp runtalk
.end:   jmp endtalk
EXTLEN: .byte 9, 0, 11, 0, 8, 12, 11, 7, 2, 8, 6, 5, 3, 9, 6, 10, 8, 14, 17, 8, 2, 12, 11, 15, 13, 13, 0, 20, 18, 18, 17, 15, 12, 28, 4, 8, 7, 4, 14, 7, 3, 7, 3, 8, 23, 0, 0, 10, 16, 10, 4, 3, 7, 8, 6, 6, 6, 11, 3, 5, 20, 6, 0, 0, 13, 8, 0, 0, 0, 0, 0, 0
HUDLEN: .byte 5, 6, 4, 0, 5, 5, 4, 4

; Z (from TALKW) past the formula there (expr.s's codes and their lengths), without working it out
skipexpr:
.l:     lda [TALKW],z
        inz
        cmp #0
        beq .x
        cmp #1                  ; a number, a variable: 2 bytes
        beq .w
        cmp #2
        beq .w
        cmp #26                 ; has (u16), a vehicle (u16)
        beq .w
        cmp #28
        beq .w
        cmp #24                 ; a stat (u8)
        beq .b
        cmp #30                 ; an array, a grid (u8)
        beq .b
        cmp #31
        beq .b
        cmp #34                 ; a function: which, how many
        beq .w
        cmp #29                 ; a text: u8 length, the letters
        bne .n35
        lda [TALKW],z
        inz
        sta T3
.t:     lda T3
        beq .l
        inz
        dec T3
        bra .t
.n35:   cmp #35                 ; the game's: which, map, place (+ a stat byte / a name word)
        bne .n36
        lda [TALKW],z
        inz
        inz
        inz
        inz
        inz
        cmp #15
        beq .b
        cmp #16
        beq .w
        bra .l
.n36:   cmp #36                 ; a game condition: kind, then its bytes
        bne .l
        lda [TALKW],z
        inz
        tax
        lda GCLEN,x
        sta T3
        bra .t
.w:     inz
.b:     inz
        bra .l
.x:     rts
GCLEN:  .byte 0, 9, 7, 6, 5, 8, 3, 4, 0
