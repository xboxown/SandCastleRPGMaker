; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlays (b920). The IIgs's engine is far bigger than bank 0, so the core stays
; and the commands come in groups of 8 KB: each kept in the attic RAM (OVLS + n x $2000, put there by the disk's data), DMA-copied
; to OV ($A000-$BFFF) when needed - a fraction of a millisecond. An overlay begins with a jump per entry (OVn_* below x 3).
OV     = $a000
OVLS   = $8020000               ; (the editor's M2Ovl)

; overlay A in the window (if it isn't already)
ovload: cmp CUROV
        beq .x
        sta CUROV
        sta T3                  ; the source: OVLS + A x $2000
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc #((OVLS >> 8) & $ff)
        sta DSRC+1
        lda #((OVLS >> 16) & $0f)
        sta DSRC+2
        lda #(OVLS >> 20)
        sta DMBS
        lda #0
        sta DSRC
        sta DDST
        sta DDST+2
        sta DMBD
        sta DCMD                ; copy
        lda #>OV
        sta DDST+1
        lda #<$2000
        sta DCNT
        lda #>$2000
        sta DCNT+1
        lda #6                  ; (transparency off)
        sta DTRANS
        jsr dmago
.x:     rts

; ovcall: overlay A's entry OVTGT, with OVA as its A - the caller's overlay brought back after (A and carry kept): the
; core's formulas call the texts' overlay so, even when an overlay's command asked for the formula
ovcall: sta OVN
        lda CUROV
        ldx OVSP
        sta OVSTK,x
        inc OVSP
        lda OVN
        jsr ovload
        lda OVA
        jsr .go
        sta OVA
        php
        dec OVSP
        ldx OVSP
        lda OVSTK,x
        cmp #$ff
        beq .k
        jsr ovload
.k:     plp
        lda OVA
        rts
.go:    jmp (OVTGT)

CUROV:  .byte $ff
OVN:    .byte 0
OVA:    .byte 0
OVTGT:  .word 0
OVSP:   .byte 0
OVSTK:  .fill 8
FREEMAP: .fill 96               ; the text slots kept (overlay 4; saved with the game)
TEMPNEXT: .byte 0
LISTN:  .fill 16                ; the arrays' lengths (at most 64 each - overlay 4)
GCOLS:  .fill 8                 ; the grids' columns, rows, first cells (from 1024)
GROWS:  .fill 8
GBASE:  .fill 16
GTOP:   .word 1024              ; the grids' next free cell
