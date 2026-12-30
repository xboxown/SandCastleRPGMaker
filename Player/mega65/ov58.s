;@org $1200
; b1108: the MEGA65 main program grows past its window - $1200-$23FF (the system leaves it alone: tested) holds the
; talk and formulas (m65talk.s, m65expr.s); the music driver stays at $2400. Copied once at the start (u6.s), kept in saves (ov34).
        .include "m65talk.s"
        .include "m65expr.s"
        .fill $2400 - *

; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 58: THE MUSIC DRIVER (Task E, b1070) - not an overlay of the window: it
; lives at $2400 (free once the loader at $2001 has run - overlay 48 +6 copies it there at the start) and is called once a frame
; by the core's frame waits (tick, idle). A Sound Composer song (the editor's "SQ" blob, Engine/ComposerSong.cs Mega65Seq) in
; chip RAM (MUSBUF, bank 5): its first two channels on the audio DMA's channels 1 and 3 (8-bit instrument samples, looped while
; they sustain, the envelope stepped by the volume each frame), the next three on SID 1's voices ($D400 - its own envelope).
; Only documented registers: the audio DMA $D720-$D75F, the SID $D400-$D418.
;
; The blob: +0 "SQ", +2 version 1, +3 channels (1-5), +4 frames a row, +5 rows (2), +7 loops, +8 instruments (n),
; +9 n x 16: offset (2, from the blob), length (2), loops, volume 0-63, SID waveform, SID AD, SR, pulse (2), attack / decay /
; release steps a frame, sustain level, -; then the DMA steps (108 x 2), the SID frequencies (108 x 2), the rows (rows x channels
; x 2: note + 1 / 0 nothing / $FF off, instrument), then the samples (8-bit unsigned).

MUSBUF  = $59400                ; (overlay 24's: the music's room in bank 5, 26 KB)
MZP     = $f8                   ; (saved and given back: the driver runs inside anyone's code)

        jmp mframe              ; +0 a frame
        jmp mstart              ; +3 start the song at MUSBUF (MLOOP: loops, MVOL: volume 0-63)
        jmp mstop               ; +6 stop
MVOL:   .byte 63                ; +9 the music's volume (overlay 24 sets it - its fades)
MLOOP:  .byte 1                 ; +10
MON:    .byte 0                 ; +11 playing

MCH:    .byte 0
MRF:    .byte 0
MROWS:  .word 0
MROW:   .word 0
MLEFT:  .byte 0
MNI:    .byte 0
MSTEP:  .word 0                 ; offsets in the blob
MSIDF:  .word 0
MROWP:  .word 0
; each channel (5): the instrument's table entry (blob offset), its level 0-63, stage (0 off, 1 attack, 2 decay, 3 sustain, 4 release)
CINS:   .fill 10
CLEV:   .fill 5
CSTG:   .fill 5
TMP:    .fill 4
SAVZ:   .fill 4

mstop:  lda #0
        sta MON
        sta $d730               ; the DMA channels 1 and 3 off
        sta $d750
        sta $d404               ; the SID's voices' gates off
        sta $d40b
        sta $d412
        rts

; the pointer [MZP] = MUSBUF + A (low) / X (high) offset
mptr:   clc
        adc #<MUSBUF
        sta MZP
        txa
        adc #>MUSBUF
        sta MZP+1
        lda #((MUSBUF >> 16) & $ff)
        adc #0
        sta MZP+2
        lda #0
        sta MZP+3
        rts

msave:  ldx #3
.s:     lda MZP,x
        sta SAVZ,x
        dex
        bpl .s
        rts
mgive:  ldx #3
.g:     lda SAVZ,x
        sta MZP,x
        dex
        bpl .g
        rts

mstart: jsr mstop
        jsr msave
        phz
        lda #0
        tax
        jsr mptr
        ldz #0                  ; "SQ"?
        lda [MZP],z
        cmp #$53
        lbne .bad
        inz
        lda [MZP],z
        cmp #$51
        lbne .bad
        ldz #3
        lda [MZP],z
        sta MCH
        inz
        lda [MZP],z
        sta MRF
        inz
        lda [MZP],z
        sta MROWS
        inz
        lda [MZP],z
        sta MROWS+1
        ldz #8
        lda [MZP],z
        sta MNI
        ; the tables' offsets: 9 + n x 16, then + 216, then + 216
        lda MNI
        sta TMP
        lda #0
        sta TMP+1
        ldx #4
.m16:   asl TMP
        rol TMP+1
        dex
        bne .m16
        clc
        lda TMP
        adc #9
        sta MSTEP
        lda TMP+1
        adc #0
        sta MSTEP+1
        clc
        lda MSTEP
        adc #<216
        sta MSIDF
        lda MSTEP+1
        adc #>216
        sta MSIDF+1
        clc
        lda MSIDF
        adc #<216
        sta MROWP
        lda MSIDF+1
        adc #>216
        sta MROWP+1
        lda #0
        sta MROW
        sta MROW+1
        ldx #4
.cl:    sta CLEV,x
        sta CSTG,x
        dex
        bpl .cl
        lda #1
        sta MLEFT
        lda $d711               ; the audio DMA on, through the mixer
        ora #$80
        and #$ef
        sta $d711
        lda #$0f                ; the SID's volume
        sta $d418
        lda #1
        sta MON
.bad:   plz
        jmp mgive

mframe: lda MON
        bne .on
        rts
.on:    jsr msave
        phz
        phx
        phy
        dec MLEFT
        bne .env
        lda MRF
        sta MLEFT
        jsr mrow
.env:   ldx #0                  ; the DMA channels' envelopes (the SID's are its own)
        jsr menv
        ldx #1
        jsr menv
        ply
        plx
        plz
        jmp mgive

; channel X's envelope a frame on, its volume out
menv:   stx TMP+3
        lda CSTG,x
        lbeq .off
        txa                     ; the instrument's entry (its blob offset: CINS + channel x 2)
        asl a
        tay
        lda CINS,y
        pha
        lda CINS+1,y
        tax
        pla
        jsr mptr
        ldx TMP+3
        lda CSTG,x
        cmp #1
        bne .dc
        ldz #11                 ; attack
        clc
        lda CLEV,x
        adc [MZP],z
        cmp #63
        bcc .a1
        lda #63
        inc CSTG,x
.a1:    sta CLEV,x
        bra .out
.dc:    cmp #2
        bne .rl
        ldz #12                 ; decay to the sustain level
        sec
        lda CLEV,x
        sbc [MZP],z
        bcc .ds
        ldz #14
        cmp [MZP],z
        bcs .d1
.ds:    ldz #14
        lda [MZP],z
        inc CSTG,x
.d1:    sta CLEV,x
        bra .out
.rl:    cmp #4
        bne .out
        ldz #13                 ; release
        sec
        lda CLEV,x
        sbc [MZP],z
        bcs .r1
        lda #0
        sta CSTG,x
.r1:    sta CLEV,x
.out:   ldz #5                  ; volume = level x the instrument's x the music's (each 0-63)
        lda CLEV,x
        sta TMP
        lda [MZP],z
        jsr mmul
        lda MVOL
        jsr mmul
        lda TMP
        ldx TMP+3
        ldy DMAOF,x
        sta $d729,y
        lda CSTG,x
        bne .x
        ldx TMP+3
.off:   ldy DMAOF,x
        lda #0
        sta $d729,y
        sta $d720,y
.x:     rts
DMAOF:  .byte $10, $30          ; the song's channels 1 and 2 on the audio DMA's 1 and 3
SIDOF:  .byte 0, 7, 14

; TMP = TMP x A / 64
mmul:   sta TMP+1
        lda #0
        sta TMP+2
        ldy #8
.ml:    lsr TMP+1
        bcc .mn
        clc
        adc TMP
.mn:    ror a
        ror TMP+2
        dey
        bne .ml
        ; A:TMP+2 = product / 256 ... x 4 = / 64
        asl TMP+2
        rol a
        asl TMP+2
        rol a
        sta TMP
        rts

; the next row: each channel's note
mrow:   ldx #0
.ch:    cpx MCH
        lbcs .done
        stx TMP+3
        ; the cell: MROWP + (MROW x MCH + X) x 2
        lda MROW
        sta TMP
        lda MROW+1
        sta TMP+1
        lda #0
        sta TMP+2
        ldy MCH
        lda #0
        sta CELLO
        sta CELLO+1
.mu:    clc
        lda CELLO
        adc TMP
        sta CELLO
        lda CELLO+1
        adc TMP+1
        sta CELLO+1
        dey
        bne .mu
        clc
        lda CELLO
        adc TMP+3
        sta CELLO
        bcc .n1
        inc CELLO+1
.n1:    asl CELLO
        rol CELLO+1
        clc
        lda CELLO
        adc MROWP
        pha
        lda CELLO+1
        adc MROWP+1
        tax
        pla
        jsr mptr
        ldx TMP+3
        ldz #0
        lda [MZP],z
        lbeq .next
        cmp #$ff
        bne .on
        jsr moff
        bra .next
.on:    sta NOTE
        dec NOTE
        inz
        lda [MZP],z
        sta INST
        jsr mnote
.next:  ldx TMP+3
        inx
        jmp .ch
.done:  inc MROW
        bne .r2
        inc MROW+1
.r2:    lda MROW
        cmp MROWS
        bne .x
        lda MROW+1
        cmp MROWS+1
        bne .x
        lda #0
        sta MROW
        sta MROW+1
        lda MLOOP
        bne .x
        jmp mstop
.x:     rts
CELLO:  .word 0
NOTE:   .byte 0
INST:   .byte 0

; channel TMP+3 let go
moff:   ldx TMP+3
        cpx #2
        bcs .sid
        lda CSTG,x
        beq .x
        lda #4
        sta CSTG,x
.x:     rts
.sid:   txa
        sec
        sbc #2
        tax
        ldy SIDOF,x
        lda SIDW,x
        and #$fe
        sta $d404,y
        rts
SIDW:   .fill 3

; channel TMP+3 plays NOTE on INST
mnote:  lda INST                ; the instrument's entry: 9 + INST x 16
        cmp MNI
        bcc .ok
        rts
.ok:    sta TMP
        lda #0
        sta TMP+1
        ldy #4
.i16:   asl TMP
        rol TMP+1
        dey
        bne .i16
        clc
        lda TMP
        adc #9
        sta TMP
        bcc .i2
        inc TMP+1
.i2:    ldx TMP+3
        txa
        asl a
        tay
        lda TMP
        sta CINS,y
        lda TMP+1
        sta CINS+1,y
        cpx #2
        lbcs .sid
        ; ---- the audio DMA: the sample from MUSBUF + offset, its step for the note
        lda TMP
        ldx TMP+1
        jsr mptr
        ldx TMP+3
        ldy DMAOF,x
        lda #0
        sta $d720,y             ; (off while it is set)
        ldz #0
        clc
        lda [MZP],z             ; base = MUSBUF + offset
        adc #<MUSBUF
        sta $d721,y
        sta $d72a,y
        sta TMP
        inz
        lda [MZP],z
        adc #>MUSBUF
        sta $d722,y
        sta $d72b,y
        sta TMP+1
        lda #((MUSBUF >> 16) & $ff)
        adc #0
        sta $d723,y
        sta $d72c,y
        inz                     ; top = base + length (16 bits)
        clc
        lda TMP
        adc [MZP],z
        sta $d727,y
        inz
        lda TMP+1
        adc [MZP],z
        sta $d728,y
        inz
        lda [MZP],z             ; loops?
        sta TMP+2
        ; the step: MSTEP + NOTE x 2
        lda NOTE
        asl a
        sta TMP
        lda #0
        rol a
        sta TMP+1
        clc
        lda TMP
        adc MSTEP
        pha
        lda TMP+1
        adc MSTEP+1
        tax
        pla
        jsr mptr
        ldx TMP+3
        ldy DMAOF,x
        ldz #0
        lda [MZP],z
        sta $d724,y
        inz
        lda [MZP],z
        sta $d725,y
        lda #0
        sta $d726,y
        sta CLEV,x
        lda #1
        sta CSTG,x
        lda #$a2                ; on, unsigned, 8 bits (+ looping)
        ldz TMP+2
        beq .nl
        ora #$40
.nl:    sta $d720,y
        rts
        ; ---- SID 1's voice (channel - 2): its frequency, envelope, pulse, waveform + gate
.sid:   lda TMP
        ldx TMP+1
        jsr mptr
        lda TMP+3
        sec
        sbc #2
        tax
        ldy SIDOF,x
        ldz #6
        lda [MZP],z
        sta SIDW,x
        inz
        lda [MZP],z
        sta $d405,y             ; AD
        inz
        lda [MZP],z
        sta $d406,y             ; SR
        inz
        lda [MZP],z
        sta $d402,y             ; pulse
        inz
        lda [MZP],z
        sta $d403,y
        lda SIDW,x
        and #$fe
        sta $d404,y             ; (gate off first: the note starts again)
        ; the frequency: MSIDF + NOTE x 2
        lda NOTE
        asl a
        sta TMP
        lda #0
        rol a
        sta TMP+1
        clc
        lda TMP
        adc MSIDF
        pha
        lda TMP+1
        adc MSIDF+1
        tax
        pla
        jsr mptr
        lda TMP+3
        sec
        sbc #2
        tax
        ldy SIDOF,x
        ldz #0
        lda [MZP],z
        sta $d400,y
        inz
        lda [MZP],z
        sta $d401,y
        lda SIDW,x
        ora #1
        sta $d404,y
        rts
