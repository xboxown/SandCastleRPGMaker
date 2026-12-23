; Sandcastle RPG Maker - MEGA65 Ultima 6 player: the Disk Swap screen (the IIgs's sound.s SwapFor). A game too big for one D81
; goes on to more disks (the disk builder: disk n's data from track 1 sector 0, its sectors and first 4 bytes in dtab2). While
; the data loads the game's swap words (GAME.DAT's "swap" part: {0} the game's name, {2} the
; disk's number) ask for the next disk on the player's own screen; a key: is it in (its first 4 bytes)? Then the loading
; goes on. b934.
GETKEY = $d610
SWAPPIC = $8150000                ; the Disk Swap picture (the editor's M2Swap)
SWAPFR = $8160000                 ; its animation's frames (M2SwapFrames)

; the next disk asked for until it is in: buf = its first sector (decrypted), SLEFT its sectors left
swapdisk:
        inc DISKNO
.ask:   jsr swapwords
        lda #0
        sta SWI
.k:     jsr swapframe           ; its animation's frames in turn
        lda #8                  ; (a while between them: about the IIgs's 8 ticks)
        sta SWD
        ldx #0
        ldy #0
.dl:    lda GETKEY
        bne .key
        dex
        bne .dl
        dey
        bne .dl
        dec SWD
        bne .dl
        inc SWI
        lda SWI
        jsr swapfn
        cmp SWI
        beq .k0
        bcs .k2
.k0:    lda #0
        sta SWI
        bra .k
        lda #0
        sta SWI
.k2:    jmp .k
.key:   sta GETKEY
        jsr dclose              ; the drive again: its first sector
        jsr dopen
        lda #1
        sta dtrk
        lda #0
        sta dsec
        jsr readsec
        jsr decrypt
        lda DISKNO              ; this disk's place in dtab2: (n - 2) x 6
        sec
        sbc #2
        sta T3
        asl a
        clc
        adc T3
        asl a
        tax
        ldy #0
.c:     lda dtab2+2,x           ; its first 4 bytes?
        cmp buf,y
        bne .ask
        inx
        iny
        cpy #4
        bne .c
        txa                     ; its sectors - 1 left
        sec
        sbc #4
        tax
        sec
        lda dtab2,x
        sbc #1
        sta SLEFT
        lda dtab2+1,x
        sbc #0
        sta SLEFT+1
        jmp dnext

; the animation's frame SWI at its place (over the picture): from its own frames (SWAPFR: count, then each w, h, pixels)
swapframe:
        lda #<SWAPFR
        sta S32
        lda #>SWAPFR
        sta S32+1
        lda #((SWAPFR >> 16) & $ff)
        sta S32+2
        lda #(SWAPFR >> 24)
        sta S32+3
        ldz #0
        lda [S32],z
        beq .o
        cmp SWI
        beq .o
        bcc .o
        jsr .next1              ; past the count
        ldx SWI
.sk:    jsr .size
        cpx #0
        beq .got
        clc                     ; past this frame: 4 + w x h
        lda S32
        adc T5
        sta S32
        lda S32+1
        adc T6
        sta S32+1
        bcc .s1
        inc S32+2
.s1:    dex
        bra .sk
.got:   lda SW                  ; S32 past its 4 bytes: the pixels
        jsr .next4
        lda SWAX
        sta X0
        lda SWAX+1
        sta X0+1
        lda SWAY
        sta Y0
        lda #0
        sta Y0+1
        sta XBEG
        sta XBEG+1
        sta YBEG
        lda #<320
        sta XEND
        lda #>320
        sta XEND+1
        lda #200
        sta YEND
        jmp blit
.o:     rts
.size:  ldz #0                  ; SW, SH (at most 255 each); T5, T6 = 4 + w x h
        lda [S32],z
        sta SW
        ldz #2
        lda [S32],z
        sta SH
        lda #4
        sta T5
        lda #0
        sta T6
        ldy SH
.m:     cpy #0
        beq .md
        clc
        lda T5
        adc SW
        sta T5
        lda T6
        adc #0
        sta T6
        dey
        bra .m
.md:    rts
.next1: inc S32
        bne .x
        inc S32+1
.x:     rts
.next4: clc
        lda S32
        adc #4
        sta S32
        bcc .x4
        inc S32+1
.x4:    rts

; the swap words: the player's own screen (black) and text - not the ROM's (its screen editor's zero page is the player's)
swapwords:
        lda SWVID               ; the screen, its colours, the font (INFO and GAME.DAT are in by now: the data's first)
        bne .v
        jsr video
        jsr palette
        jsr screen
        jsr facts
        jsr textinit
        inc SWVID
.v:     jsr infop               ; its picture (INFO + 1118: the editor's), else black
        ldz #<1118
        lda #>(INFO+1118)
        sta P32+1
        lda [P32],z
        beq .blk
        lda #<SWAPPIC           ; DMA: the picture (in the framebuffer's order) into the framebuffer
        sta DSRC
        lda #>SWAPPIC
        sta DSRC+1
        lda #((SWAPPIC >> 16) & $0f)
        sta DSRC+2
        lda #(SWAPPIC >> 20)
        sta DMBS
        lda #0
        sta DCMD
        bra .dm
.blk:   lda #0                  ; black
        sta DMBS
        sta DSRC
        sta DSRC+1
        sta DSRC+2
        lda #3
        sta DCMD
.dm:    lda #0
        sta DMBD
        sta DDST
        sta DDST+1
        lda #(FB >> 16)
        sta DDST+2
        lda #<64000
        sta DCNT
        lda #>64000
        sta DCNT+1
        lda #6
        sta DTRANS
        jsr dmago
        lda #M_SWAP             ; GAME.DAT's swap part: a picture (u16 has, + 32000), frames (u16 n, x, y, n words), the
        jsr part                ; words' x, y, colour (6 bytes), then u8 length, the words
        ldz #0
        lda [P32],z
        beq .np
        clc
        lda P32
        adc #<32000
        sta P32
        lda P32+1
        adc #>32000
        sta P32+1
        bcc .np
        inc P32+2
.np:    jsr skip2
        jsr countat             ; the frames: how many, the place, each a sprite
        sta SWFN
        sta T3
        jsr skip2
        jsr countat
        sta SWAX
        stx SWAX+1
        jsr skip2
        jsr countat
        sta SWAY
        jsr skip2
        lda #0
        sta SWK
.f:     lda T3
        beq .fd
        lda SWK
        cmp #16
        bcs .fs
        jsr countat             ; A low, X high
        ldy SWK
        sta SWFR,y
        txa
        sta SWFR+1,y
        inc SWK
        inc SWK
.fs:    jsr skip2
        dec T3
        bra .f
.fd:    ldz #0                  ; the words' x, y, colour (an IIgs colour)
        lda [P32],z
        sta TXL
        inz
        lda [P32],z
        sta TXL+1
        ldz #2
        lda [P32],z
        sta TYL
        ldz #4
        lda [P32],z
        sta TXTCOL
        clc
        lda TXL
        adc #2
        sta PENX
        lda TXL+1
        adc #0
        sta PENX+1
        lda TYL
        clc
        adc #LINE_H-2
        sta PENY
        jsr skip2
        jsr skip2
        jsr skip2
        ldx #0                  ; the words into FMTBUF: {0} the game's name, {2} the disk's number
        ldz #1
.w:     lda [P32],z
        beq .x
        cmp #'{'
        bne .ch
        inz
        lda [P32],z
        inz                     ; (past "n}")
        cmp #'2'
        beq .num
        ldy #0                  ; {0}: the game's name
.t:     lda title,y
        beq .nx
        sta FMTBUF,x
        inx
        iny
        bne .t
.num:   lda DISKNO              ; {2}: the disk's number
        clc
        adc #'0'
.ch:    sta FMTBUF,x
        inx
.nx:    inz
        cpx #120
        bcc .w
.x:     lda #0
        sta FMTBUF,x
        lda #<FMTBUF
        sta TP32
        lda #>FMTBUF
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jmp saytext


; A = how many frames the animation has (SWAPFR's count)
swapfn: lda #<SWAPFR
        sta S32
        lda #>SWAPFR
        sta S32+1
        lda #((SWAPFR >> 16) & $ff)
        sta S32+2
        lda #(SWAPFR >> 24)
        sta S32+3
        ldz #0
        lda [S32],z
        rts

SWVID:  .byte 0
SWFN:   .byte 0
SWAX:   .word 0
SWAY:   .byte 0
SWFR:   .fill 16
SWI:    .byte 0
SWK:    .byte 0
SWD:    .byte 0
SWT:    .word 0
DISKNO: .byte 1
SLEFT:  .word 0
