; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 24: sounds (sound.s). The sounds are in the attic (M2Snd $87C0000, 256 KB at most: a
; count, then each its offset, length and the audio DMA's step); one plays from a buffer in chip RAM (bank 5, $56400: the
; audio DMA reads only there) on channels 0 (right) and 2 (left) - the documented audio DMA registers ($D711, $D71C-$D75F).
        jmp t_play              ; +0 op 6 PLAY u16 sound, u8 volume
        jmp xtstopsnd           ; +3 EXT 37 STOPSND u16 sound ($FFFF all)
        jmp playsnd             ; +6 sound A/X at volume Y (for other overlays)
        jmp t_music             ; +9 op 33 MUSIC song loop volume fade
        jmp t_volume            ; +12 op 34 VOLUME music% sound% (two formulas)
        jmp t_resume            ; +15 op 35 RESUME: the event's music stops
        jmp playreq             ; +18 sound SREQ at full volume (SREQL: looping) - for other overlays (vehicles)
        jmp stopreq             ; +21 sound SREQ stopped, if it is the one playing
        jmp musplay             ; +24 music MUSRQ (MUSLP looping) at MUSVL (overlay 55)
        jmp musvolset           ; +27 the music's volume MUSVL now (a fade's step)
        jmp musoff              ; +30 the music stopped
        jmp resumenow           ; +33 RESUME's work, for other overlays (the Avatar raised - b1125)

musplay:
        lda MUSRQ
        sta SNDN
        lda MUSRQ+1
        sta SNDN+1
        lda MUSVL
        sta SNDV
        lda MUSLP
        sta SLOOP
        lda MUSPCT
        jsr pctof
        sta SNDV
        lda #1
        sta SKIND
        jmp playany
musvolset:
        lda MUSVL
        sta SNDV
        lda MUSPCT
        jsr pctof
        lsr a
        lsr a
        sta MDRV+9              ; (a song: its driver's volume)
        ldx MDRV+11
        bne .sq
        sta $d739
        sta $d759
.sq:    rts

playreq:
        lda SREQ
        ldx SREQ+1
        ldy #255
        jmp playsnd
stopreq:
        lda SREQ
        cmp SNDNOW
        bne .o
        lda SREQ+1
        cmp SNDNOW+1
        bne .o
        jmp sndoff
.o:     rts

SNDBUF = $56400                 ; sound effects: 12 KB at most (channels 0 and 2)
SNDCAP = 12288
MUSBUF = $59400                 ; music: 26 KB at most (channels 1 and 3) - both within bank 5 (the top address is 16 bits)
MUSCAP = 26624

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

; op 33 MUSIC u16 song ($FFFF stop), u8 loop, u8 volume, u16 fade (music.s OpMusic - the fade: at once, here)
t_music:
        ldz #1
        jsr tword
        sta SNDN
        stx SNDN+1
        and SNDN+1
        cmp #$ff
        bne .play
        ldz #5                  ; stop: at once, or faded out (overlay 55)
        jsr tword
        sta EVFADE
        stx EVFADE+1
        ora EVFADE+1
        beq .st
        lda #2
        sta EVFDIR
        bra .n
.st:    jsr musoff
        lda #$ff
        sta EVMUS
        sta EVMUS+1
        bra .n
.play:  lda SNDN                ; (the music director: the event's, its fade - overlay 55)
        sta EVMUS
        lda SNDN+1
        sta EVMUS+1
        ldz #5
        jsr tword
        sta EVFADE
        stx EVFADE+1
        ldz #4
        lda [TALKW],z
        sta EVVOL
        lda EVFADE
        ora EVFADE+1
        beq .nf
        lda #1                  ; faded in from silence
        sta EVFDIR
        lda #0
        bra .vs
.nf:    lda #0
        sta EVFDIR
        lda EVVOL
.vs:    pha
        ldz #3
        lda [TALKW],z
        sta SLOOP
        pla
        sta SNDV
        lda MUSPCT
        jsr pctof
        sta SNDV
        lda #1
        sta SKIND
        jsr playany
.n:     lda #7
        jsr tpcadd
        jmp runtalk

; op 34 VOLUME music%, sound% (formulas; 0-100): the music's and the sounds' share
t_volume:
        ldz #1
        jsr evalexpr
        bcs .a
        jmp endtalk
.a:     jsr pct
        sta MUSPCT
        jsr evalexpr_z
        bcs .b
        jmp endtalk
.b:     jsr pct
        sta SNDPCT
        tza
        jsr tpcadd
        jmp runtalk
evalexpr_z:
        jmp evalexpr
; EXV clamped 0-100 into A
pct:    lda EXV+1
        bmi .z
        bne .h
        lda EXV
        cmp #101
        bcc .o
.h:     lda #100
.o:     rts
.z:     lda #0
        rts
; SNDV x A / 100 (A 0-100) into A
pctof:  sta T5
        lda SNDV
        sta T3
        lda #0
        sta T4
        sta MQ
        sta MQ+1
        ldx #8                  ; SNDV x T5 (16 bits)
.m:     lsr T5
        bcc .s
        clc
        lda MQ
        adc T3
        sta MQ
        lda MQ+1
        adc T4
        sta MQ+1
.s:     asl T3
        rol T4
        dex
        bne .m
        ldx #0                  ; / 100: subtract
.d:     lda MQ+1
        bne .sub
        lda MQ
        cmp #100
        bcc .e
.sub:   sec
        lda MQ
        sbc #100
        sta MQ
        lda MQ+1
        sbc #0
        sta MQ+1
        inx
        bra .d
.e:     txa
        rts
MQ:     .word 0

; op 35 RESUME: the event's music stops
t_resume:
        jsr resumenow
        lda #1
        jsr tpcadd
        jmp runtalk
resumenow:
        jsr musoff
        lda #$ff
        sta EVMUS
        sta EVMUS+1
        lda #0
        sta EVFDIR
        lda #1                  ; (the combat music too: the map's own sound again - overlay 55)
        sta MUSRSM
        rts
musoff: sei                     ; a song's driver stopped too (held off the raster interrupt - b1148)
        jsr MDRV+6
        cli
        lda #0
        sta $d730
        sta $d750
        rts

; sound A/X (from 0) at volume Y (0-255)
playsnd:
        sta SNDN
        stx SNDN+1
        sty SNDV
        lda SNDPCT
        jsr pctof
        sta SNDV
        lda #0
        sta SKIND
        lda SREQL               ; (a vehicle's moving sound: looping)
        sta SLOOP
; SNDN at SNDV, SKIND 0 a sound effect / 1 music, SLOOP looping
playany:
        lda REGBAD              ; (an NTSC machine: no sound at all - b1148)
        beq .rg
        rts
.rg:    lda #0                  ; the table: $87C0000
        sta Q32
        sta Q32+1
        lda #$7c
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
.ok:    lda SKIND
        bne .om
        jsr sndoff
        bra .oe
.om:    jsr musoff
.oe:    lda SNDN                ; its entry: 2 + n x 8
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
        bne .g0
        rts
.g0:    lda SKIND               ; the buffer and its room
        bne .gm
        lda #<SNDBUF
        sta SBUF
        lda #>SNDBUF
        sta SBUF+1
        lda #>SNDCAP
        bra .gc
.gm:    lda #<MUSBUF
        sta SBUF
        lda #>MUSBUF
        sta SBUF+1
        lda #>MUSCAP
.gc:    cmp SNDE+5              ; longer: cut to it
        bcs .go
        sta SNDE+5
        lda #0
        sta SNDE+4
.go:    lda SNDE                ; the samples into the buffer 
        sta DSRC
        lda SNDE+1
        sta DSRC+1
        lda SNDE+2              ; ($87C0000 + the offset: the $87 megabyte, $C0000 on)
        clc
        adc #$0c
        and #$0f
        sta DSRC+2
        lda #$87
        sta DMBS
        lda SBUF
        sta DDST
        lda SBUF+1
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
        lda SKIND
        beq .sn
        lda SLOOP               ; music: a Sound Composer song ("SQ") - the driver plays it note by note (overlay 58, b1070)
        sta MDRV+10
        lda SNDV
        lsr a
        lsr a
        sta MDRV+9
        sei                     ; (the raster interrupt plays it - b1148)
        jsr MDRV+3
        cli
        lda MDRV+11
        beq .nn                 ; (not a song: the recording, as before)
        rts
.sn:    lda SBUF                ; a sound effect made in the Sound Composer ("SQ" - its notes): played once by the song driver
        sta Q32                 ; (issues.odt 2026-12-29: the spittoon's Play Sound was silent - b1087)
        lda SBUF+1
        sta Q32+1
        lda #$05
        sta Q32+2
        lda #0
        sta Q32+3
        ldz #0
        lda [Q32],z
        cmp #$53
        bne .sn2
        inz
        lda [Q32],z
        cmp #$51
        bne .sn2
        lda #1
        sta SKIND
        lda #0
        sta SLOOP
        jmp playany
.sn2:   lda SNDN
        sta SNDNOW
        lda SNDN+1
        sta SNDNOW+1
.nn:    lda $d711               ; the audio DMA on, through the mixer
        ora #$80
        and #$ef
        sta $d711
        ldx #0                  ; channels 0 and 2 (sounds) / 1 and 3 (music): the same
        lda SKIND
        beq .c0
        ldx #$10
.c0:    stx T5
        jsr .ch
        clc
        lda T5
        adc #$20
        tax
.ch:    lda SBUF                ; base
        sta $d721,x
        sta $d72a,x             ; (the current address too)
        lda SBUF+1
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
        lda SBUF
        adc SNDE+4
        sta $d727,x
        lda SBUF+1
        adc SNDE+5
        sta $d728,x
        lda SNDV
        lsr a
        lsr a
        sta $d729,x
        lda #$a2                ; on, unsigned, 8 bits (+ looping)
        ldy SLOOP
        beq .nl
        ora #$40
.nl:    sta $d720,x
        rts
SNDN:   .word 0
SNDV:   .byte 0
SNDE:   .fill 8
SNDNOW: .word $ffff
SKIND:  .byte 0
SLOOP:  .byte 0
SBUF:   .word 0
MUSPCT: .byte 100
SNDPCT: .byte 100
