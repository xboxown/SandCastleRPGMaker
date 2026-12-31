; Sandcastle RPG Maker - Apple IIgs player: THE MUSIC DRIVER (Task E, b1071). A Sound Composer song ("SQ" version 2 -
; Engine/ComposerExport.cs IigsSeq) played note by note on the Ensoniq DOC itself, through the sound GLU's documented registers
; ($C03C control, $C03D data, $C03E-$C03F address): its instruments' wavetables written into the DOC's RAM ($4000-$6FFF - the
; Sound Tool Set's generators keep $7000-$FFFF), up to five channels on oscillators 20-24 (the Sound Tool Set's generators 0-8
; use 0-17): each note its oscillator's table, size, mode (free-run while it sustains, one-shot for a drum), frequency (the
; song's tables, for 32 oscillators), the volume stepped by the envelope 60 times a second (GetTick - caught up if the game was
; busy). Started by PlaySound when a music generator's sound is a song (sound.s), stopped with that generator (music.s StopGen).
;
; The song: +0 "SQ", +2 version 2, +3 channels (1-5), +4 ticks a row, +5 rows (2), +7 loops, +8 instruments (n); +9 n x 16:
; DOC page, DOC size (table size << 3), mode (0 loops, 2 one-shot), volume, attack / decay / release steps a tick, sustain level
; (0-255 each), table (0 the cycles', 1 the one-shots'), offset (2), length (2), -; then the frequencies (2 x 108 words: the
; cycles', the one-shots'), the rows (rows x channels x 2: note + 1 / 0 nothing / $FF off, instrument), then the waves.

SQ_OSC  = 20                    ; the first oscillator

; ---- the DOC's registers ----
; DOC register X (low byte) = A (low byte); interrupts held off (the Sound Tool Set's own handler uses the GLU)
DocW:   php
        sei
        sep #$30
        .a8
        .i8
        pha
.w:     lda >$E0C03C               ; (busy: wait)
        bmi .w
        and #$0F                ; registers (bit 5 clear), no auto-increment (bit 6 clear) - the volume kept
        sta >$E0C03C
        txa
        sta >$E0C03E
        pla
        sta >$E0C03D
        plp
        .a16
        .i16
        rts

; the song's bytes [Ptr] + SqT (offset) for SqN bytes into the DOC's RAM at SqD (address)
DocRam: php
        sei
        sep #$20
        .a8
.w:     lda >$E0C03C
        bmi .w
        and #$0F
        ora #$60                ; the RAM, auto-increment
        sta >$E0C03C
        lda SqD
        sta >$E0C03E
        lda SqD+1
        sta >$E0C03F
        rep #$20
        .a16
        ldy SqT
        ldx SqN
        beq .x
.b:     lda [Ptr],y
        sep #$20
        .a8
        sta >$E0C03D
        rep #$20
        .a16
        iny
        dex
        bne .b
.x:     plp
        rts

; ---- starting and stopping ----
; the song at SndBlock (its address, long) on generator PlayGen (loops PlayLoop, volume MVol): carry set if it is a song
SeqStart:                       ; (b1148: interrupts held off - the vertical blank plays the notes)
        php
        sei
        jsr SeqStart0
        bcs .c
        plp
        clc
        rts
.c:     plp
        sec
        rts
SeqStart0:
        lda SndBlock+2
        sta Ptr+2
        lda SndBlock
        sta Ptr
        lda [Ptr]
        cmp #$5153              ; "SQ"
        beq .sq
        clc
        rts
.sq:    ldy #2
        lda [Ptr],y
        and #$00FF
        cmp #2
        beq .v2
        clc
        rts
.v2:    jsr SeqStop
        lda Ptr
        sta SqP
        lda Ptr+2
        sta SqP+2
        ldy #3
        lda [Ptr],y
        and #$00FF
        sta SqCh
        ldy #4
        lda [Ptr],y
        and #$00FF
        sta SqRT
        ldy #5
        lda [Ptr],y
        sta SqRows
        ldy #8
        lda [Ptr],y
        and #$00FF
        sta SqNI
        asl a                   ; the tables: 9 + n x 16
        asl a
        asl a
        asl a
        clc
        adc #9
        sta SqFq
        clc
        adc #432
        sta SqRP
        ; the waves into the DOC's RAM
        ldx #0
.i:     cpx SqNI
        bcs .idone
        stx SqI
        txa
        asl a
        asl a
        asl a
        asl a
        clc
        adc #9
        tay
        lda [Ptr],y             ; the DOC page (low) - its address
        and #$00FF
        xba
        sta SqD
        tya
        clc
        adc #9
        tay
        lda [Ptr],y             ; offset
        sta SqT
        iny
        iny
        lda [Ptr],y             ; length
        sta SqN
        jsr DocRam
        ldx SqI
        inx
        bra .i
.idone: stz SqRow
        lda #1
        sta SqLeft
        ldx #8
.cl:    stz SqLev,x
        stz SqStg,x
        dex
        dex
        bpl .cl
        lda PlayLoop
        sta SqLoop
        lda MVol
        sta SqVol
        lda PlayGen
        sta SqGen
        pha
        pha
        tool $2503              ; GetTick
        pla
        sta SqLast
        pla
        lda #1
        sta SqOn
        sec
        rts

; every channel quiet
SeqStop:
        php
        sei
        jsr SeqStop0
        plp
        rts
SeqStop0:
        stz SqOn
        ldx #SQ_OSC
.o:     lda #1                  ; halted
        phx
        pha
        txa
        clc
        adc #$A0
        tax
        pla
        jsr DocW
        plx
        inx
        cpx #SQ_OSC+5
        bcc .o
        rts

; ---- a moment of play (TimeGoesOn) ----
SeqRun: lda >VqOn               ; (b1148: the vertical blank plays it - vbl.s)
        beq .nv
        rts
.nv:    lda SqOn
        bne .on
        rts
.on:    lda MVol                ; (the music's volume - its fades)
        sta SqVol
        lda Ptr                 ; (Ptr is borrowed: given back)
        pha
        lda Ptr+2
        pha
        lda SqP
        sta Ptr
        lda SqP+2
        sta Ptr+2
        pha
        pha
        tool $2503              ; GetTick
        pla
        sta SqNow
        pla
        lda SqNow
        sec
        sbc SqLast
        cmp #30                 ; (more than half a second behind: caught up at once)
        bcc .k
        lda SqNow
        dec a
        sta SqLast
.k:     lda SqLast
        cmp SqNow
        beq .x
        inc SqLast
        jsr SeqTick
        lda SqOn
        bne .k
.x:     pla
        sta Ptr+2
        pla
        sta Ptr
        rts

; the vertical blank's tick (vbl.s - b1148): a 60th of a second of the song
SeqBeat:
        lda SqOn
        beq .x
        lda MVol
        sta SqVol
        lda Ptr
        pha
        lda Ptr+2
        pha
        lda SqP
        sta Ptr
        lda SqP+2
        sta Ptr+2
        jsr SeqTick
        pla
        sta Ptr+2
        pla
        sta Ptr
.x:     rts

SeqTick:
        dec SqLeft
        bne .env
        lda SqRT
        sta SqLeft
        jsr SeqRow
.env:   ldx #0
.e:     cpx SqCh
        bcs .ex
        stx SqC
        jsr SeqEnv
        ldx SqC
        inx
        bra .e
.ex:    rts

; channel SqC's envelope a tick on, its volume out
SeqEnv: lda SqC
        asl a
        tax
        lda SqStg,x
        bne .go
        rts
.go:    lda SqIns,x             ; the instrument's entry
        tay
        lda SqStg,x
        cmp #1
        bne .dc
        iny                     ; attack (+4)
        iny
        iny
        iny
        lda [Ptr],y
        and #$00FF
        clc
        adc SqLev,x
        cmp #255
        bcc .a1
        lda #2
        sta SqStg,x
        lda #255
.a1:    sta SqLev,x
        bra .out
.dc:    cmp #2
        bne .rl
        tya                     ; decay (+5) to the sustain (+7)
        clc
        adc #5
        tay
        lda [Ptr],y
        and #$00FF
        sta SqT
        iny
        iny
        lda [Ptr],y
        and #$00FF
        sta SqN
        lda SqLev,x
        sec
        sbc SqT
        bcc .ds
        cmp SqN
        bcs .d1
.ds:    lda #3
        sta SqStg,x
        lda SqN
.d1:    sta SqLev,x
        bra .out
.rl:    cmp #4
        bne .out
        tya                     ; release (+6)
        clc
        adc #6
        tay
        lda [Ptr],y
        and #$00FF
        sta SqT
        lda SqLev,x
        sec
        sbc SqT
        bcs .r1
        stz SqStg,x
        lda #0
.r1:    sta SqLev,x
.out:   ldy SqIns,x             ; volume = level x the instrument's (+3) x the music's
        iny
        iny
        iny
        lda [Ptr],y
        and #$00FF
        sta SqT
        lda SqLev,x
        jsr SqMul
        sta SqT
        lda SqVol
        jsr SqMul
        pha
        lda SqC
        clc
        adc #SQ_OSC+$40
        tax
        pla
        jsr DocW
        lda SqC
        asl a
        tax
        lda SqStg,x
        bne .x
        lda SqC                 ; quiet: halted
        clc
        adc #SQ_OSC+$A0
        tax
        lda #1
        jsr DocW
.x:     rts

; A = A x SqT / 256 (each 0-255; SqT used up)
SqMul:  and #$00FF
        sta SqM
        lda #0
        ldy #8
.l:     lsr SqT
        bcc .s
        clc
        adc SqM
.s:     asl SqM
        dey
        bne .l
        xba
        and #$00FF
        rts

; the next row: each channel's note
SeqRow: ldx #0
.c:     cpx SqCh
        bcc .cg
        brl .done
.cg:    stx SqC
        lda SqRow               ; the cell: SqRP + (row x channels + channel) x 2
        sta SqT
        lda #0
        ldy SqCh
.mu:    clc
        adc SqT
        dey
        bne .mu
        clc
        adc SqC
        asl a
        clc
        adc SqRP
        tay
        lda [Ptr],y
        and #$00FF
        beq .next
        cmp #$FF
        bne .on
        lda SqC                 ; off: the release
        asl a
        tax
        lda SqStg,x
        beq .next
        lda #4
        sta SqStg,x
        bra .next
.on:    dec a
        sta SqNote
        iny
        lda [Ptr],y
        and #$00FF
        cmp SqNI
        bcs .next
        jsr SeqNote
.next:  ldx SqC
        inx
        bra .c
.done:  inc SqRow
        lda SqRow
        cmp SqRows
        bcc .x
        stz SqRow
        lda SqLoop
        bne .x
        jsr SeqStop
.x:     rts

; channel SqC plays SqNote on instrument A
SeqNote:
        asl a                   ; its entry: 9 + n x 16
        asl a
        asl a
        asl a
        clc
        adc #9
        sta SqT
        lda SqC
        asl a
        tax
        lda SqT
        sta SqIns,x
        stz SqLev,x
        lda #1
        sta SqStg,x
        lda SqC                 ; halted while it is set
        clc
        adc #SQ_OSC+$A0
        tax
        lda #1
        jsr DocW
        ldy SqT                 ; the table: its page
        lda [Ptr],y
        pha
        lda SqC
        clc
        adc #SQ_OSC+$80
        tax
        pla
        jsr DocW
        ldy SqT                 ; its size
        iny
        lda [Ptr],y
        pha
        lda SqC
        clc
        adc #SQ_OSC+$C0
        tax
        pla
        jsr DocW
        lda #0                  ; the volume (the envelope's from now)
        pha
        lda SqC
        clc
        adc #SQ_OSC+$40
        tax
        pla
        jsr DocW
        ldy SqT                 ; the frequency: SqFq + (table x 108 + note) x 2
        tya
        clc
        adc #8
        tay
        lda [Ptr],y
        and #$00FF
        beq .t0
        lda #216
.t0:    clc
        adc SqNote
        adc SqNote
        adc SqFq
        tay
        lda [Ptr],y
        sta SqT2
        pha
        lda SqC
        clc
        adc #SQ_OSC
        tax
        pla
        jsr DocW                ; low
        lda SqT2
        xba
        pha
        lda SqC
        clc
        adc #SQ_OSC+$20
        tax
        pla
        jsr DocW                ; high
        ldy SqT                 ; running: its mode (0 free-run, 2 one-shot), channel 0
        iny
        iny
        lda [Ptr],y
        and #$0006
        pha
        lda SqC
        clc
        adc #SQ_OSC+$A0
        tax
        pla
        jmp DocW

SqOn:   .dw 0
SqGen:  .dw $FFFF
SqP:    .ds 4
SqCh:   .dw 0
SqRT:   .dw 0
SqRows: .dw 0
SqNI:   .dw 0
SqFq:   .dw 0
SqRP:   .dw 0
SqRow:  .dw 0
SqLeft: .dw 0
SqLoop: .dw 0
SqVol:  .dw 255
SqLast: .dw 0
SqNow:  .dw 0
SqI:    .dw 0
SqC:    .dw 0
SqT:    .dw 0
SqT2:   .dw 0
SqN:    .dw 0
SqD:    .dw 0
SqM:    .dw 0
SqNote: .dw 0
SqIns:  .ds 10
SqLev:  .ds 10
SqStg:  .ds 10
