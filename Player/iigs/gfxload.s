; Sandcastle RPG Maker - Apple IIgs player: GAME.DAT's pictures on other floppies (GFX.n) and its unscrambling (b1101 - main.s LoadData).

; GFX.1 .. GFX.n into the gap: from the game's folder, else from their disk (DISKS.DAT), else the disk asked for (Try Again / Quit).
GfxLoad:
        lda HdrBuf+8
        sta GfxAt
        lda HdrBuf+10
        sta GfxAt+2
        lda #1
        sta GfxK
.k:     lda GfxK
        cmp HdrBuf+16
        beq .one
        bcc .one
        rts
.one:   lda #$4647              ; "GF"
        sta FileName
        lda #$2E58              ; "X."
        sta FileName+2
        lda GfxK
        jsr NumName
.try:   lda #FileName
        jsr LocalPath
        jsr LoadFile
        bcc .got
        jsr DiskOf
        beq .ask
        jsr DiskPath
        jsr LoadFile
        bcc .got
.ask:   lda #AlertGfx
        ldx #bank(AlertGfx)
        jsr Alert
        cmp #0
        beq .try
        jmp Quit
.got:   lda LoadAddr+2          ; BlockMove: its bytes into the gap
        pha
        lda LoadAddr
        pha
        lda DataPtr
        clc
        adc GfxAt
        tax
        lda DataPtr+2
        adc GfxAt+2
        pha
        phx
        lda LoadSize+2
        pha
        lda LoadSize
        pha
        tool $2B02              ; BlockMove
        lda LoadHandle+2
        pha
        lda LoadHandle
        pha
        tool $1002              ; DisposeHandle
        lda GfxAt
        clc
        adc LoadSize
        sta GfxAt
        lda GfxAt+2
        adc LoadSize+2
        sta GfxAt+2
        inc GfxK
        brl .k

; Unscrambles GAME.DAT's bytes UsS .. UsE (offsets, even) in place - Engine/AppleIIgs.cs Scramble: each 512-byte block its own
; stream (seed: the block number, its bytes swapped, xor it, xor $A5C3; per word k << 1, xor $1021 if a bit fell off; word xor k).
Unscr:
.blk:   lda UsS+2
        cmp UsE+2
        bcc .go
        bne .done
        lda UsS
        cmp UsE
        bcc .go
.done:  rts
.go:    lda UsS                 ; the block: UsS >> 9
        xba
        and #$00FF
        lsr a
        sta UsB
        lda UsS+2
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora UsB
        sta UsB
        xba
        eor UsB
        eor #$A5C3
        bne .k
        lda #1
.k:     sta UsK
        lda UsS                 ; its start: Ptr = DataPtr + UsS & ~511
        and #$FE00
        sta UsBS
        clc
        adc DataPtr
        sta Ptr
        lda UsS+2
        adc DataPtr+2
        sta Ptr+2
        lda UsE                 ; how far in it: to its end, or to UsE
        sec
        sbc UsBS
        tax
        lda UsE+2
        sbc UsS+2
        bne .full
        txa
        cmp #512
        bcc .part
.full:  lda #512
.part:  sta UsEnd
        lda UsS
        and #$01FF
        sta UsY
        ldy #0
.w:     cpy UsEnd
        bcs .next
        lda UsK
        asl a
        bcc .nc
        eor #$1021
.nc:    sta UsK
        cpy UsY
        bcc .skip
        eor [Ptr],y
        sta [Ptr],y
.skip:  iny
        iny
        bra .w
.next:  lda UsBS                ; the next block
        clc
        adc #512
        sta UsS
        lda UsS+2
        adc #0
        sta UsS+2
        brl .blk
