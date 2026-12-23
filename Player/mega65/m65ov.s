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

CUROV:  .byte $ff
