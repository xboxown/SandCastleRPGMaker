; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 55: the music (the IIgs's music.s - U6GameWindow.Ambient.cs, CombatMusic.cs).
; One music stream (overlay 24's channels 1 and 3): an event's music (MUSIC) first, then the conversation's (while a reply is typed),
; then a combat cue, then the map's ambient sound - the part of the day's (GAME.DAT's M_AMBIENT: 4 songs a map - dawn, day, dusk,
; night) or a zone's (M_MUSIC's zones); combat music as Exult's: danger when a foe is near, battle when a fight starts (not within
; half a minute of the last), escaped when the foes are gone, run away when combat is left with a foe close, victory or battle
; over when the last foe falls, near death below a quarter of the hit points with a foe about, death. The event's fade: 16 steps.
; Every 8 frames (the core's idle loop). b1041.
        jmp musrun              ; +0 every 8 frames
        jmp combatchanged       ; +3 combat mode on / off (overlay 30)
        jmp partyhit            ; +6 a blow on the Avatar or a member (overlay 7)
        jmp killedmus           ; +9 a foe killed by the party (overlay 7)
        jmp deathmus            ; +12 the Avatar died
CUE_DANGER = 0
CUE_BATTLE = 1
CUE_RUN    = 3
CUE_ESC    = 4
CUE_WIN    = 5
CUE_OVER   = 6
CUE_NEAR   = 7
CUE_DEATH  = 8
C_HP    = 16
C_MAXHP = 18

; the stream: what the director started (NOWK 0 none, 1 ambient, 2 cue, 3 talk), NOWS its song
musrun: lda MODE                ; the title: none
        cmp #12
        bcc .g
        rts
.g:     jsr faderun
        inc HALF                ; the rest each half second (4 x 8 frames)
        lda HALF
        and #3
        beq .h
        rts
.h:     inc SECS
        lda MUSRSM              ; RESUME: the combat music stops too
        beq .r
        lda #0
        sta MUSRSM
        jsr stopcue
.r:     jsr nearnow             ; near death (not Exult)
        cmp NEARD
        beq .nd
        sta NEARD
        cmp #0
        beq .rec
        lda #CUE_NEAR
        jsr playcue
        bra .nd
.rec:   lda CUENOW
        cmp #CUE_NEAR
        bne .nd
        jsr stopcue
.nd:    lda COMBATON
        beq .dg
        jsr startbattle
.dg:    lda SECS                ; danger, once a second
        and #1
        bne .amb
        lda COMBATON
        bne .amb
        jsr foenear
        bcc .nof
        jsr cueplaying
        bcs .amb
        lda #CUE_DANGER
        jsr playcue
        bra .amb
.nof:   jsr cueplaying
        bcc .amb
        lda CUENOW
        cmp #CUE_ESC
        bcs .amb
        cmp #CUE_RUN
        beq .amb
        lda #CUE_ESC            ; danger or battle music, the foes gone: escaped
        jsr playcue
.amb:   jmp ambient

; carry set: the stream plays (on and not stopped)
streamon:
        lda $d730
        bpl .no
        and #8
        bne .no
        sec
        rts
.no:    clc
        rts
; carry set: the event's music plays (it ended: none)
evplaying:
        lda EVMUS
        and EVMUS+1
        cmp #$ff
        beq .no
        jsr streamon
        bcs .y
        lda #$ff
        sta EVMUS
        sta EVMUS+1
.no:    clc
.y:     rts

; ---- the event's fade: 16 steps over EVFADE ticks (50 a second here, near enough the IIgs's 60) ----
faderun:
        lda EVFDIR
        bne .go
        rts
.go:    lda FSTEP
        bne .s
        lda EVFADE+1            ; frames a step: fade / 16 (8 at least - how often this runs)
        sta T4
        lda EVFADE
        ldx #4
.d:     lsr T4
        ror a
        dex
        bne .d
        sta FLEN
.s:     clc
        lda FACC
        adc #8
        sta FACC
        cmp FLEN
        bcc .o
        lda #0
        sta FACC
        inc FSTEP
        lda FSTEP
        cmp #16
        bcs .done
        ldx EVFDIR              ; in: step / 16 of the volume; out: (16 - step) / 16
        cpx #1
        beq .in
        eor #$ff
        clc
        adc #17
.in:    sta T5
        lda EVVOL
        lsr a
        lsr a
        lsr a
        lsr a
        sta T6
        lda #0
        ldx T5
.m:     cpx #0
        beq .mv
        clc
        adc T6
        dex
        bra .m
.mv:    sta MUSVL
        lda #<(OV+27)
        sta OVTGT
        lda #>(OV+27)
        sta OVTGT+1
        lda #24
        jmp ovcall
.o:     rts
.done:  lda #0
        sta FSTEP
        lda EVFDIR
        ldx #0
        stx EVFDIR
        cmp #2
        beq .end
        lda EVVOL
        sta MUSVL
        lda #<(OV+27)
        sta OVTGT
        lda #>(OV+27)
        sta OVTGT+1
        lda #24
        jmp ovcall
.end:   lda #$ff
        sta EVMUS
        sta EVMUS+1
        jmp streamoff

; ---- starting and stopping the stream ----
; song A / X (loop Y) on the stream: the director's (kind NOWK)
streamplay:
        sta MUSRQ
        stx MUSRQ+1
        sta NOWS
        stx NOWS+1
        sty MUSLP
        lda #255
        sta MUSVL
        lda #<(OV+24)
        sta OVTGT
        lda #>(OV+24)
        sta OVTGT+1
        lda #24
        jmp ovcall
streamoff:
        lda #0
        sta NOWK
        lda #$ff
        sta NOWS
        sta NOWS+1
        lda #<(OV+30)
        sta OVTGT
        lda #>(OV+30)
        sta OVTGT+1
        lda #24
        jmp ovcall

; ---- combat cues ----
; cue A (Battle: Battle or Battle 2, either if both) - the music part's 9 (sound, loop)
playcue:
        cmp #CUE_BATTLE
        bne playcuex
        jsr cuetab
        ldz #4
        lda [P32],z
        and #$ff
        inz
        and [P32],z
        cmp #$ff
        beq .b2
        ldz #8
        lda [P32],z
        inz
        and [P32],z
        cmp #$ff
        beq .b1
        lda RNDB
        eor SECS
        sta RNDB
        and #1
        beq .b1
.b2:    lda #2
        bra playcuex
.b1:    lda #CUE_BATTLE
playcuex:
        sta MCUE
        jsr evplaying           ; (an event's music: it keeps the stream)
        bcs .x
        jsr cuetab
        lda MCUE
        asl a
        asl a
        taz
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        inz
        lda [P32],z
        tay
        lda T3
        and T4
        cmp #$ff
        beq .none
        lda MCUE
        sta CUENOW
        lda #2
        sta NOWK
        lda T3
        ldx T4
        jmp streamplay
.none:  lda #$ff
        sta CUENOW
.x:     rts
stopcue:
        lda CUENOW
        cmp #$ff
        beq .o
        lda #$ff
        sta CUENOW
        lda NOWK
        cmp #2
        bne .o
        jmp streamoff
.o:     rts
; carry set: a combat cue plays (one that ended: none)
cueplaying:
        lda CUENOW
        cmp #$ff
        beq .no
        lda NOWK
        cmp #2
        bne .gone
        jsr streamon
        bcs .y
.gone:  lda #$ff
        sta CUENOW
.no:    clc
.y:     rts
; P32 = the music part's combat cues (after the zones: 14 bytes each)
cuetab: lda #M_MUSIC
        jsr part
        ldz #0
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        lda T3                  ; x 14 + 2
        asl a
        sta T5
        lda T4
        rol a
        sta T6
        ldx #3                  ; x 16 - x 2
.m:     asl T3
        rol T4
        dex
        bne .m
        asl T3
        rol T4
        sec
        lda T3
        sbc T5
        sta T3
        lda T4
        sbc T6
        sta T4
        clc
        lda T3
        adc #2
        sta T3
        bcc .a
        inc T4
.a:     clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .o
        inc P32+2
.o:     rts

; A = 1: the Avatar below a quarter of his hit points with a foe about
nearnow:
        lda AVDEAD
        bne .no
        lda AVREC+C_MAXHP
        lsr a
        lsr a
        sta T3
        lda AVREC+C_HP+1
        bne .no
        lda AVREC+C_HP
        cmp T3
        bcs .no
        lda COMBATON
        bne .yes
        jsr foenear
        bcc .no
.yes:   lda #1
        rts
.no:    lda #0
        rts
; Exult's start_battle: battle music if half a minute has gone since the last
startbattle:
        lda STARTED
        bne .o
        jsr foenear
        bcc .o
        lda BEVER
        beq .play
        sec
        lda SECS
        sbc BATTLET
        cmp #60                 ; (half seconds)
        bcc .st
.play:  lda #CUE_BATTLE
        jsr playcue
        lda SECS
        sta BATTLET
        lda #1
        sta BEVER
        sta RAGING
.st:    lda #1
        sta STARTED
.o:     rts
; combat mode on / off: off with a foe close by - run away
combatchanged:
        lda #0
        sta STARTED
        lda COMBATON
        bne .o
        lda AVDEAD
        bne .o
        jsr foenear
        bcc .o
        lda #CUE_RUN
        jmp playcue
.o:     rts
; a blow on the Avatar or a member during the danger music: the battle music (Battle 2 if there is no Battle)
partyhit:
        lda CUENOW
        cmp #CUE_DANGER
        bne .o
        jsr cueplaying
        bcc .o
        jsr cuetab
        ldz #4
        lda [P32],z
        inz
        and [P32],z
        cmp #$ff
        beq .b2
        lda #CUE_BATTLE
        jmp playcuex
.b2:    lda #2
        jmp playcuex
.o:     rts
; a foe killed by the party: none left near - victory, or after a long fight now and then battle over
killedmus:
        lda RAGING
        beq .o
        jsr foenear
        bcs .o
        lda #0
        sta RAGING
        sec                     ; the fight's minutes: (now - its start) / 120 half seconds
        lda SECS
        sbc BATTLET
        cmp #240                ; (2 minutes and more: now and then battle over)
        bcc .win
        lda RNDB
        eor SECS
        sta RNDB
        and #3
        bne .win
        lda #CUE_OVER
        jmp playcue
.win:   lda #CUE_WIN
        jmp playcue
.o:     rts
; the Avatar died: the death music
deathmus:
        lda #0
        sta NEARD
        jsr stopcue
        lda #CUE_DEATH
        jmp playcue

; carry set: a living hostile character within 9 squares of the Avatar
foenear:
        ldx #3
.p:     lda CHRS,x
        sta FQ32,x
        dex
        bpl .p
        lda CHRN
        sta FN
        lda CHRN+1
        sta FN+1
.l:     lda FN
        ora FN+1
        beq .no
        ldz #6
        lda [FQ32],z
        and #2+4
        cmp #2
        bne .n
        ldz #0
        lda [FQ32],z
        sec
        sbc PX
        bpl .x
        eor #$ff
        clc
        adc #1
.x:     cmp #9
        bcs .n
        ldz #2
        lda [FQ32],z
        sec
        sbc PY
        bpl .y
        eor #$ff
        clc
        adc #1
.y:     cmp #9
        bcc .yes
.n:     clc
        lda FQ32
        adc #64
        sta FQ32
        bcc .c
        inc FQ32+1
        bne .c
        inc FQ32+2
.c:     lda FN
        bne .c2
        dec FN+1
.c2:    dec FN
        bra .l
.no:    clc
        rts
.yes:   sec
        rts

; ---- the map's ambient sound (the part of the day's, a zone's), or the conversation's ----
ambient:
        jsr evplaying           ; an event's music: it keeps the stream
        bcc .e
        rts
.e:     lda MODE                ; a reply being typed: the conversation's music
        cmp #2
        bne .nt
        jsr talksong
        cmp #$ff
        bne .t1
        cpx #$ff
        beq .nt
.t1:    sta T3
        stx T4
        lda NOWK
        cmp #3
        lbeq .o
        lda #3
        sta NOWK
        lda T3
        ldx T4
        ldy #1
        jmp streamplay
.nt:    lda NOWK                ; the talk over: the map's again
        cmp #3
        bne .nt2
        jsr streamoff
.nt2:   jsr cueplaying
        bcs .o
        lda COMBATON
        beq .want
        lda STARTED
        beq .want
        jsr foenear
        bcc .want
        lda NOWK                ; silenced
        cmp #1
        bne .o
        jmp streamoff
.want:  jsr mapsong             ; MSONG: the part of the day's
        lda T3
        sta MSONG
        lda T4
        sta MSONG+1
        jsr zonesong            ; a zone's of its own (MSONG)
        lda MSONG
        sta T3
        lda MSONG+1
        sta T4
        lda NOWK
        cmp #1
        bne .new
        lda T3
        cmp NOWS
        bne .new
        lda T4
        cmp NOWS+1
        bne .new
        jsr streamon            ; (still going)
        bcs .o
.new:   lda T3
        and T4
        cmp #$ff
        bne .pl
        lda NOWK
        cmp #1
        bne .o
        jmp streamoff
.pl:    lda #1
        sta NOWK
        lda T3
        ldx T4
        ldy #1
        jmp streamplay
.o:     rts
; A / X = the conversation's song ($FFFF none): after the cues (36 bytes)
talksong:
        jsr cuetab
        ldz #37
        lda [P32],z
        tax
        dez
        lda [P32],z
        rts
; T3 / T4 = this map's song for the hour now ($FFFF none)
mapsong:
        lda #$ff
        sta T3
        sta T4
        lda #M_AMBIENT
        jsr part
        ldz #1
        lda [P32],z
        bne .in
        dez
        lda CURMAP
        cmp [P32],z
        bcc .in
        rts
.in:    lda CURMAP              ; 2 + map x 8
        asl a
        asl a
        asl a
        sta T5
        lda #0
        rol a
        sta T6
        clc
        lda T5
        adc #2
        sta T5
        bcc .a
        inc T6
.a:     clc
        lda P32
        adc T5
        sta P32
        lda P32+1
        adc T6
        sta P32+1
        bcc .b
        inc P32+2
.b:     ldz #0                  ; its four songs (before dayhours' part)
        ldx #0
.sg:    lda [P32],z
        sta SONGS,x
        inz
        inx
        cpx #8
        bne .sg
        jsr dayhours
        ldz #6                  ; night
        lda HOUR
        cmp HRS
        bcc .p
        ldz #0                  ; dawn
        cmp HRS+1
        bcc .p
        ldz #2                  ; day
        cmp HRS+2
        bcc .p
        ldz #4                  ; dusk
        cmp HRS+3
        bcc .p
        ldz #6
.p:     tza
        tax
        lda SONGS,x
        sta T3
        lda SONGS+1,x
        sta T4
        rts
; HRS: dawn, day, dusk, night hours (GAME.DAT's M_DAYNIGHT; P32 kept)
dayhours:
        ldx #3
.s:     lda P32,x
        sta SV32,x
        dex
        bpl .s
        lda #M_DAYNIGHT
        jsr part
        ldz #2
        ldx #0
.l:     lda [P32],z
        sta HRS,x
        inz
        inz
        inx
        cpx #4
        bne .l
        ldx #3
.r:     lda SV32,x
        sta P32,x
        dex
        bpl .r
        rts
; the first zone of this map holding the Avatar (14 bytes: map, x, y, w, h, sound, ...): T3 / T4 its sound
zonesong:
        lda #M_MUSIC
        jsr part
        ldz #0
        lda [P32],z
        sta FN
        inz
        lda [P32],z
        sta FN+1
        clc
        lda P32
        adc #2
        sta P32
        bcc .l
        inc P32+1
        bne .l
        inc P32+2
.l:     lda FN
        ora FN+1
        beq .o
        ldz #0
        lda [P32],z
        cmp CURMAP
        bne .n
        lda PX
        sec
        ldz #2
        sbc [P32],z
        bcc .n
        ldz #6
        cmp [P32],z
        bcs .n
        lda PY
        sec
        ldz #4
        sbc [P32],z
        bcc .n
        ldz #8
        cmp [P32],z
        bcs .n
        ldz #10
        lda [P32],z
        sta MSONG
        inz
        lda [P32],z
        sta MSONG+1
.o:     rts
.n:     clc
        lda P32
        adc #14
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     lda FN
        bne .c2
        dec FN+1
.c2:    dec FN
        bra .l

FQ32 = $b0
SV32 = $b4
HALF:   .byte 0
SECS:   .byte 0
NEARD:  .byte 0
CUENOW: .byte $ff
MCUE:   .byte 0
NOWK:   .byte 0
NOWS:   .word $ffff
STARTED: .byte 0
BEVER:  .byte 0
BATTLET: .byte 0
RAGING: .byte 0
RNDB:   .byte $5a
FN:     .word 0
HRS:    .fill 4
MSONG:  .word 0
SONGS:  .fill 8
FSTEP:  .byte 0
FACC:   .byte 0
FLEN:   .byte 0
