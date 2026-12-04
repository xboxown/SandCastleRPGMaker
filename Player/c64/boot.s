; Sandcastle RPG Maker - the Ultima 5 Commodore 64 boot program (the one file the D81's directory lists).
; ultima5.txt C4 (the user): a black screen, a border of * in light green, the maker's words inside in white, then (if asked)
; "press any key" in the maker's own words - then the game, always through the 1581's own fast loader.
; The editor fills the configuration block at the end (found by its "SCFG" mark) when it builds the D81: nothing here is
; reassembled for a project.  Build: python asm6502.py boot.s -o boot.prg

SCREEN  = $0400
COLOUR  = $d800
BORDER  = $d020
PAPER   = $d021
GETIN   = $ffe4
ptr     = $fb                   ; 2 bytes: a screen pointer
cptr    = $fd                   ; 2 bytes: a colour pointer

* = $0801
        .word basend, 2026      ; 2026 SYS 2061
        .byte $9e
        .text "2061"
        .byte 0
basend: .word 0

start:  sei
        lda #0
        sta BORDER
        sta PAPER
        lda #$15                ; upper case and graphics
        sta $d018
        cli
        jsr clear
        jsr frame
        jsr words
        lda cfgwait
        beq go
        jsr flushkeys
.wait:  jsr GETIN
        beq .wait
go:     jmp marry               ; the 1581 takes over the loading (marry.s)

; ---- the screen ----
clear:  ldx #0
.c1:    lda #$20
        sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        lda #1
        sta COLOUR,x
        sta COLOUR+$100,x
        sta COLOUR+$200,x
        sta COLOUR+$2e8,x
        inx
        bne .c1
        rts

; a border of * in light green: the top and bottom rows, the left and right columns
frame:  ldx #39
.f1:    lda #$2a
        sta SCREEN,x
        sta SCREEN+24*40,x
        lda #13
        sta COLOUR,x
        sta COLOUR+24*40,x
        dex
        bpl .f1
        lda #<SCREEN
        sta ptr
        lda #>SCREEN
        sta ptr+1
        lda #<COLOUR
        sta cptr
        lda #>COLOUR
        sta cptr+1
        ldx #25
.f2:    ldy #0
        lda #$2a
        sta (ptr),y
        ldy #39
        sta (ptr),y
        lda #13
        sta (cptr),y
        ldy #0
        sta (cptr),y
        lda ptr
        clc
        adc #40
        sta ptr
        sta cptr
        bcc .f3
        inc ptr+1
        inc cptr+1
.f3:    dex
        bne .f2
        rts

; the maker's words: 23 lines of 38 screen codes (already centred by the editor), inside the frame
words:  lda #<(SCREEN+41)
        sta ptr
        lda #>(SCREEN+41)
        sta ptr+1
        lda #<cfgtext
        sta src
        lda #>cfgtext
        sta src+1
        ldx #23
.w1:    ldy #37
.w2:    lda (src),y
        sta (ptr),y
        dey
        bpl .w2
        lda ptr
        clc
        adc #40
        sta ptr
        bcc .w3
        inc ptr+1
.w3:    lda src
        clc
        adc #38
        sta src
        bcc .w4
        inc src+1
.w4:    dex
        bne .w1
        rts
src     = $02                   ; 2 bytes: where the words are read from (unused by BASIC while we run)

flushkeys:
        jsr GETIN
        bne flushkeys
        rts

        .include "marry.s"

; ---- the configuration block: the editor writes it (Engine/Commodore64Build.cs) ----
cfg:    .text "SCFG"
cfgwait:   .byte 1              ; 1: wait for a key after the words
cfgkey:    .word $ace1          ; the disk's scrambling key
cfggame:   .byte 1, 0           ; the game's hidden chain: first track, sector
cfgblocks: .word 0              ; ... and how many sectors
cfgload:   .word $1000          ; where the game goes in the C64's memory (and starts)
cfgtext:   .fill 23*38, $20     ; the words: 23 lines of 38 screen codes
