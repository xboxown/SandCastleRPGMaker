; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 24: sounds (sound.s). The sounds are in the attic (M2Snd $8780000, 512 KB at most: a
; count, then each its offset, length and the audio DMA's step); one plays from a buffer in chip RAM (bank 5, $56400: the
; audio DMA reads only there) on channels 0 (right) and 2 (left) - the documented audio DMA registers ($D711, $D71C-$D75F).
        jmp t_play              ; +0 op 6 PLAY u16 sound, u8 volume
        jmp xtstopsnd           ; +3 EXT 37 STOPSND u16 sound ($FFFF all)
        jmp playsnd             ; +6 sound A/X at volume Y (for other overlays)

SNDBUF = $56400                 ; (38 KB at most: to $5FC00 - one 64 KB bank, as the top address is 16 bits)

t_play: ldz #3
        lda [TALKW],z
        tay
        ldz #1
        jsr tword
        jsr playsnd
        lda #4
        jsr tpcadd
        jmp runtalk

; EXT 37 STOPSND sound: the sound stopped when it is the one playing (or $FFFF: any)
xtstopsnd:
        ldz #2
        jsr tword
        cmp #$ff
        bne .one
        cpx #$ff
        beq .stop
.one:   cmp SNDNOW
        bne .o
        cpx SNDNOW+1
        bne .o
.stop:  jsr sndoff
.o:     lda #4
        jsr tpcadd
        jmp runtalk

sndoff: lda #0
        sta $d720
        sta $d740
        lda #$ff
        sta SNDNOW
        sta SNDNOW+1
        rts

; sound A/X (from 0) at volume Y (0-255)
playsnd:
        sta SNDN
        stx SNDN+1
        sty SNDV
        lda #0                  ; the table: $8780000
        sta Q32
        sta Q32+1
        lda #$78
        sta Q32+2
        lda #$08
        sta Q32+3
        ldz #0                  ; the count
        lda [Q32],z
        sta T3
        inz
        lda [Q32],z
        sta T4
        lda SNDN+1              ; past them: nothing
        cmp T4
        bne .c
        lda SNDN
        cmp T3
.c:     bcc .ok
        rts
.ok:    jsr sndoff
        lda SNDN                ; its entry: 2 + n x 8
        sta T3
        lda SNDN+1
        sta T4
        ldx #3
.m:     asl T3
        rol T4
        dex
        bne .m
        clc
        lda T3
        adc #2
        tay
        lda T4
        adc #0
        sta Q32+1
        sty Q32
        ldz #0
        ldx #0
.e:     lda [Q32],z             ; offset (4), length (2), step (2)
        sta SNDE,x
        inz
        inx
        cpx #8
        bne .e
        lda SNDE+4
        ora SNDE+5
        bne .go
        rts
.go:    lda SNDE                ; the samples into the buffer 
        sta DSRC
        lda SNDE+1
        sta DSRC+1
        lda SNDE+2              ; ($8780000 + the offset: the $87 megabyte, $80000 on)
        clc
        adc #8
        and #$0f
        sta DSRC+2
        lda #$87
        sta DMBS
        lda #<SNDBUF
        sta DDST
        lda #>SNDBUF
        sta DDST+1
        lda #$05
        sta DDST+2
        lda #0
        sta DMBD
        sta DCMD
        lda SNDE+4
        sta DCNT
        lda SNDE+5
        sta DCNT+1
        lda #6
        sta DTRANS
        jsr dmago
        lda SNDN
        sta SNDNOW
        lda SNDN+1
        sta SNDNOW+1
        lda $d711               ; the audio DMA on, through the mixer
        ora #$80
        and #$ef
        sta $d711
        ldx #0                  ; channel 0 ($D720) and channel 2 ($D740): the same
        jsr .ch
        ldx #$20
.ch:    lda #<SNDBUF            ; base
        sta $d721,x
        sta $d72a,x             ; (the current address too)
        lda #>SNDBUF
        sta $d722,x
        sta $d72b,x
        lda #$05
        sta $d723,x
        sta $d72c,x
        lda SNDE+6              ; the step
        sta $d724,x
        lda SNDE+7
        sta $d725,x
        lda #0
        sta $d726,x
        clc                     ; the top: the buffer's end (16 bits)
        lda #<SNDBUF
        adc SNDE+4
        sta $d727,x
        lda #>SNDBUF
        adc SNDE+5
        sta $d728,x
        lda SNDV
        lsr a
        lsr a
        sta $d729,x
        lda #$a2                ; on, unsigned, 8 bits
        sta $d720,x
        rts
SNDN:   .word 0
SNDV:   .byte 0
SNDE:   .fill 8
SNDNOW: .word $ffff
