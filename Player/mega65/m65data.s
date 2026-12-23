; Sandcastle RPG Maker - MEGA65 Ultima 6 player: the game's state in chip RAM bank 5 (b924 - bank 0 is the code's): the
; screen RAM's 2 KB, then the variables and their kinds, the history, the texts, arrays and grids, the scenes' words.
; Read and written through 32-bit pointers ([VP32],z).
VP32   = $fc                    ; a variable / its kind ([VP32],z; $fc-$ff: free after the loading)
VARS32 = $50800                 ; the variables: 1024 x 2 bytes
VTAGS  = $51000                 ; their kinds: 1024 x 1 (0 a number, 1 a text, 2 an array, 3 a grid - expr.s)
HIST32 = $51400                 ; the history: 256 x 12 bytes
TEXTS  = $52000                 ; the text slots: 96 x 48 (texts.s)
SCTXT  = $53200                 ; the scenes' parts' words: 16 x 96

; VP32 = variable T3, T4's value (VARS32 + n x 2)
varptr: lda T3
        asl a
        sta VP32
        lda T4
        rol a
        clc
        adc #>VARS32
        sta VP32+1
        lda #(VARS32 >> 16)
        sta VP32+2
        lda #0
        sta VP32+3
        rts
; VP32 = variable T3, T4's kind (VTAGS + n)
vtagptr:
        lda T3
        sta VP32
        lda T4
        clc
        adc #>VTAGS
        sta VP32+1
        lda #(VTAGS >> 16)
        sta VP32+2
        lda #0
        sta VP32+3
        rts
; variable T3, T4 = EXA (a number: its kind 0)
setvarnum:
        lda #0
        sta PTAG
; variable T3, T4 = EXA, its kind PTAG
setvar: jsr varptr
        ldz #0
        lda EXA
        sta [VP32],z
        inz
        lda EXA+1
        sta [VP32],z
        jsr vtagptr
        ldz #0
        lda PTAG
        sta [VP32],z
        rts
; EXA = variable T3, T4, PTAG its kind
getvar: jsr varptr
        ldz #0
        lda [VP32],z
        sta EXA
        inz
        lda [VP32],z
        sta EXA+1
        jsr vtagptr
        ldz #0
        lda [VP32],z
        sta PTAG
        rts

; the variables and kinds cleared (before GAME.DAT's starting values) - one DMA fill each
datainit:
        lda #0
        sta DMBD
        sta DMBS
        sta DSRC
        sta DSRC+1
        sta DSRC+2
        lda #<VARS32
        sta DDST
        lda #>VARS32
        sta DDST+1
        lda #(VARS32 >> 16)
        sta DDST+2
        lda #<(VTAGS+1024-VARS32)
        sta DCNT
        lda #>(VTAGS+1024-VARS32)
        sta DCNT+1
        lda #3
        sta DCMD
        lda #6
        sta DTRANS
        jmp dmago
