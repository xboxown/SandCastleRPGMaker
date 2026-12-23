; Sandcastle RPG Maker - MEGA65 Ultima 6 player: GAME.DAT's words with names and numbers put in (the IIgs's Format / FillFmt,
; Tell, Decimal - combat.s, stats.s). {0} FMTNAME, {1} who does it (USEWHO) or the Avatar, {2} NUMBUF. b921.
FP32   = $c0                    ; a name being copied ([FP32],z)

; A (low), X (high): word n written, {0} {1} {2} put in, wrapped
format: jsr fillfmt
        lda #<FMTBUF
        sta TP32
        lda #>FMTBUF
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jmp saytext

; Tell: the word on a line of its own, {1} who does it
tell:   pha
        lda #1
        sta USEWHO
        pla
        jsr format
        lda #0
        sta USEWHO
        jmp newline

; FMTBUF = word A/X with the names in (at most 127 letters)
fillfmt:
        ldy #0
        jsr strof               ; TP32 = the word
fillfmtp:                       ; (any string at TP32)
        ldx #0                  ; FMTBUF's place
        ldz #0
.c:     lda [TP32],z
        beq .end
        cmp #'{'
        beq .tag
        sta FMTBUF,x
        inx
        inz
        cpx #127
        bcc .c
        bra .end
.tag:   inz
        lda [TP32],z
        inz
        inz                     ; past "n}"
        phz
        cmp #'1'
        beq .who
        cmp #'2'
        beq .num
        lda FMTNAME             ; {0}
        sta FP32
        lda FMTNAME+1
        sta FP32+1
        lda FMTNAME+2
        sta FP32+2
        lda FMTNAME+3
        sta FP32+3
        bra .name
.num:   lda #<NUMBUF
        sta FP32
        lda #>NUMBUF
        sta FP32+1
        lda #0
        sta FP32+2
        sta FP32+3
        bra .name
.who:   lda USEWHO
        beq .av
        lda WHONAME
        sta FP32
        lda WHONAME+1
        sta FP32+1
        lda WHONAME+2
        sta FP32+2
        lda WHONAME+3
        sta FP32+3
        bra .name
.av:    jsr avname
.name:  ldz #0
.nc:    lda [FP32],z
        beq .named
        cpx #127
        bcs .named
        sta FMTBUF,x
        inx
        inz
        bne .nc
.named: plz
        jmp .c
.end:   lda #0
        sta FMTBUF,x
        rts

; FP32 = the Avatar's name (the last word)
avname: stx AVX                 ; (no phx on the 45GS02: kept here)
        phz
        lda AVNAMEN+1           ; Change Name: the name it was given (a name's number)
        cmp #$ff
        beq .word
        lda TP32
        pha
        lda TP32+1
        pha
        lda TP32+2
        pha
        lda TP32+3
        pha
        lda AVNAMEN
        ldx AVNAMEN+1
        ldy #1
        jmp .got
.word:
        lda TP32                ; (strof uses TP32: kept)
        pha
        lda TP32+1
        pha
        lda TP32+2
        pha
        lda TP32+3
        pha
        sec
        lda WORDN
        sbc #1
        pha
        lda WORDN+1
        sbc #0
        tax
        pla
        ldy #0
.got:   jsr strof
        lda TP32
        sta FP32
        lda TP32+1
        sta FP32+1
        lda TP32+2
        sta FP32+2
        lda TP32+3
        sta FP32+3
        pla
        sta TP32+3
        pla
        sta TP32+2
        pla
        sta TP32+1
        pla
        sta TP32
        plz
        ldx AVX
        rts
AVX:    .byte 0
AVNAMEN: .word $ffff                ; the Avatar's name if Change Name gave it one (a name's number)
LKAV:   .byte 0                 ; the Avatar's look changed (Change Look - overlay 9)
LKTAB:  .fill 96                ; looks changed: 16 x (owner code, own sprite, own pose flag)

; NUMBUF = EXA in figures (signed: a minus below 0)
decimals:
        ldx #0
        lda EXA+1
        bpl decimal
        lda #'-'
        sta NUMBUF
        inx
        sec
        lda #0
        sbc EXA
        sta EXA
        lda #0
        sbc EXA+1
        sta EXA+1
; NUMBUF from X on = EXA (unsigned) in figures; X after them (the end 0 written)
decimal:
        lda #0
        sta DECGO
        ldy #0
.p:     lda #0
        sta DECD
.s:     lda EXA+1               ; EXA >= the power?
        cmp DECPH,y
        bcc .w
        bne .sub
        lda EXA
        cmp DECPL,y
        bcc .w
.sub:   sec
        lda EXA
        sbc DECPL,y
        sta EXA
        lda EXA+1
        sbc DECPH,y
        sta EXA+1
        inc DECD
        bra .s
.w:     lda DECD
        ora DECGO
        bne .dig
        cpy #4                  ; the last figure always
        bne .skip
.dig:   sta DECGO
        lda DECD
        clc
        adc #'0'
        sta NUMBUF,x
        inx
.skip:  iny
        cpy #5
        bcc .p
        lda #0
        sta NUMBUF,x
        rts
DECPL:  .byte <10000, <1000, <100, <10, <1
DECPH:  .byte >10000, >1000, >100, >10, >1
DECD:   .byte 0
DECGO:  .byte 0

USEWHO: .byte 0
FMTNAME: .byte 0, 0, 0, 0
WHONAME: .byte 0, 0, 0, 0
WORDN:  .word 0
NUMBUF: .fill 8
FMTBUF: .fill 128
