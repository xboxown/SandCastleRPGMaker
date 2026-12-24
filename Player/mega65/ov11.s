; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 11 - the screen's effects (the IIgs's ext.s, fx.s): EXT 9 SHAKE,
; 10 FADE, 11 FLASH. b940. Fade: the view dissolves into the colour (or back) in 16 steps, a dithered sixteenth each; faded
; out it stays covered (DSHOLD: the core's drawview covers it again). Flash: covered, then back over the ticks (here before the
; event goes on - the IIgs went on at once). Shake: the whole picture moved each way (the VIC-IV's TEXTXPOS, $D04C).
        jmp xtshake
        jmp xtfade
        jmp xtflash
        jmp xtanim              ; +9 EXT 3
        jmp xtpose              ; +12 EXT 1
        jmp xtcamera            ; +15 EXT 13
        jmp xtcamfollow         ; +18 EXT 14
        jmp xthudframe          ; +21 EXT 42 HUDFRAME

; EXT 42 HUDFRAME n (3 bytes; actkeys.s): Change HUD Frame - the HUD as the other picture n (1-4, made by the editor; 0 its
; own) from now on (its count at INFO + 1060), the screen drawn again
xthudframe:
        ldz #2
        lda [TALKW],z
        sta T5
        lda #$24                ; INFO + 1060 = $8040424
        sta Q32
        lda #$04
        sta Q32+1
        sta Q32+2
        lda #$08
        sta Q32+3
        ldz #0
        lda [Q32],z
        cmp T5
        bcc .done               ; (past them: nothing)
        lda T5
        sta HUDNOW
        jsr hudall
        jsr drawview
.done:  lda #3
        jsr tpcadd
        jmp runtalk

; EXT 13 CAMERA back x y ticks (9 bytes; ext.s XtCamera): Move Camera - the view glides a cell at a time to x, y (back 1: to
; the Avatar, then follows it again) over so many ticks; the event waits.
xtcamera:
        ldz #2
        lda [TALKW],z
        sta CMBACK
        ldz #3
        lda [TALKW],z
        sta CMTX
        ldz #5
        lda [TALKW],z
        sta CMTY
        ldz #7
        lda [TALKW],z
        sta CMT
        inz
        lda [TALKW],z
        sta CMT+1
        jsr viewctr             ; from where the view is now
        lda CVX
        sta CAMX
        lda CVY
        sta CAMY
        lda #1
        sta CAMON
        lda CMBACK
        beq .to
        lda PX
        sta CMTX
        lda PY
        sta CMTY
.to:    lda CMTX                ; the steps: the longer way
        sec
        sbc CAMX
        jsr absb
        sta CMN
        lda CMTY
        sec
        sbc CAMY
        jsr absb
        cmp CMN
        bcc .n
        sta CMN
.n:     lda CMN
        beq .there
        lda #0                  ; each step's ticks: ticks / steps
        sta CMPER
        sta CMPER+1
.dv:    lda CMT+1
        bne .sub
        lda CMT
        cmp CMN
        bcc .step
.sub:   sec
        lda CMT
        sbc CMN
        sta CMT
        lda CMT+1
        sbc #0
        sta CMT+1
        inc CMPER
        bne .dv
        inc CMPER+1
        bra .dv
.step:  lda CMTX
        sec
        sbc CAMX
        jsr sgnb
        clc
        adc CAMX
        sta CAMX
        lda CMTY
        sec
        sbc CAMY
        jsr sgnb
        clc
        adc CAMY
        sta CAMY
        jsr drawview
        lda CMPER               ; (a tick: a frame - 1/60 as the IIgs's)
        sta CMW
        lda CMPER+1
        sta CMW+1
.w:     lda CMW
        ora CMW+1
        beq .nw
        jsr tick
        lda CMW
        bne .wd
        dec CMW+1
.wd:    dec CMW
        bra .w
.nw:    dec CMN
        bne .step
.there: lda CMBACK
        beq .hold
        lda #0                  ; back: the view follows the Avatar again
        sta CAMON
        bra .done
.hold:  lda CMTX
        sta CAMX
        lda CMTY
        sta CAMY
.done:  jsr drawview
        lda #9
        jsr tpcadd
        jmp runtalk

; EXT 14 CAMFOLLOW who (6 bytes): Camera Follows - the view follows that character (the Avatar: back to normal)
xtcamfollow:
        jsr readwho2
        jsr whorec
        bcs .done
        lda #0
        sta CAMON
        jsr wpisav
        bcs .done
        ldx #3
.c:     lda WP,x
        sta CAMREC,x
        dex
        bpl .c
        lda #2
        sta CAMON
.done:  jsr drawview
        lda #6
        jsr tpcadd
        jmp runtalk
absb:   bpl .p
        eor #$ff
        clc
        adc #1
.p:     rts
sgnb:   cmp #0
        beq .z
        bmi .m
        lda #1
        rts
.m:     lda #$ff
.z:     rts
CMBACK: .byte 0
CMTX:   .byte 0
CMTY:   .byte 0
CMT:    .word 0
CMN:    .byte 0
CMPER:  .word 0
CMW:    .word 0

; a colour (an IIgs colour, 0-15) as the MEGA65's
colof:  and #15
        tax
        lda COLMAP,x
        rts

; EXT 9 SHAKE pixels ticks wait sound (8 bytes): so many pixels each way for so many ticks, its sound once as it starts
xtshake:
        ldz #2
        lda [TALKW],z
        sta SHAMP
        ldz #3
        jsr tword
        sta SHLEFT
        stx SHLEFT+1
        ldz #6                  ; its sound once as it starts (overlay 24 - b1045)
        jsr tword
        sta SREQ
        stx SREQ+1
        and SREQ+1
        cmp #$ff
        beq .ns
        lda #0
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #24
        jsr ovcall
.ns:    lda $d04c
        sta SHX0
.l:     lda SHLEFT
        ora SHLEFT+1
        beq .done
        jsr tick
        lda SHLEFT              ; this way, that way
        and #2
        beq .m
        clc
        lda SHX0
        adc SHAMP
        bra .s
.m:     sec
        lda SHX0
        sbc SHAMP
.s:     sta $d04c
        lda SHLEFT
        bne .d
        dec SHLEFT+1
.d:     dec SHLEFT
        bra .l
.done:  lda SHX0
        sta $d04c
        lda #8
        jsr tpcadd
        jmp runtalk

; EXT 10 FADE out colour ticks (6 bytes): out (1) - the view dissolves into the colour over the ticks and stays covered;
; in (0) - a covered view dissolves back
xtfade: ldz #3
        lda [TALKW],z
        jsr colof
        sta FCOL
        ldz #4
        jsr tword
        jsr steps
        ldz #2
        lda [TALKW],z
        beq .in
        jsr fadeout
        lda #1
        sta DSHOLD
        lda FCOL
        sta DSCOL
        bra .done
.in:    lda DSHOLD
        beq .done
        jsr fadein
.done:  lda #6
        jsr tpcadd
        jmp runtalk

; EXT 11 FLASH colour ticks (5 bytes): the view all the colour at once, then back to itself over the ticks
xtflash:
        lda DSHOLD              ; (a covered view: no flash)
        bne .done
        ldz #2
        lda [TALKW],z
        jsr colof
        sta FCOL
        sta DSCOL
        ldz #3
        jsr tword
        jsr steps
        lda FCOL
        jsr viewfill
        lda #1
        sta DSHOLD
        jsr fadein
.done:  lda #5
        jsr tpcadd
        jmp runtalk

; FPER = the ticks a step (A, X: the ticks; a sixteenth each, at least 1)
steps:  stx T4
        lsr T4
        ror a
        lsr T4
        ror a
        lsr T4
        ror a
        lsr T4
        ror a
        bne .p
        lda #1
.p:     sta FPER
        rts
; FPER ticks
waitper:
        ldx FPER
.w:     phx
        jsr tick
        plx
        dex
        bne .w
        rts

; the view dissolves into FCOL: step k covers the pixels whose 4 x 4 dither number is k (16 steps)
fadeout:
        lda #0
        sta FK
.k:     lda FK
        jsr cover
        jsr waitper
        inc FK
        lda FK
        cmp #16
        bne .k
        rts
; a covered view dissolves back: drawn again, then covered where the dither number is below the step (16 down to 0)
fadein: lda #0
        sta DSHOLD
        lda #15
        sta FK
.k:     jsr drawview
        lda #0
        sta FJ
.j:     lda FJ
        cmp FK
        beq .w
        jsr cover
        inc FJ
        bra .j
.w:     jsr waitper
        dec FK
        bpl .k
        jmp drawview
; the view's pixels whose dither number (DITH[(y & 3) x 4 + (x & 3)]) is A covered with FCOL
cover:  sta FD
        lda FCOL
        sta PIX
        lda VYL
        sta YY
        lda VRL                 ; rows: VR x 16
        asl a
        asl a
        asl a
        asl a
        sta FROWS
.r:     lda #0                  ; this row's first x with the number: (y & 3) x 4 + (x & 3) = FD
        sta FXO
.f:     lda YY
        and #3
        asl a
        asl a
        ora FXO
        tax
        lda DITH,x
        cmp FD
        beq .got
        inc FXO
        lda FXO
        cmp #4
        bne .f
        bra .nr                 ; (none in this row)
.got:   clc
        lda VXL
        adc FXO
        sta XX
        lda #0
        sta XX+1
        lda VCL                 ; every 4th pixel of the row: VC x 4 of them
        asl a
        asl a
        sta FN
.p:     jsr plot
        clc
        lda XX
        adc #4
        sta XX
        bcc .pc
        inc XX+1
.pc:    dec FN
        bne .p
.nr:    inc YY
        dec FROWS
        bne .r
        rts
; EXT 3 ANIM where a b wait n ticks, then n frames (sprite word, ticks byte) - 11 + 3n bytes: where 0 at the cell a, b; 1 over
; the character a, b (map, place). Played through before the event goes on (the game's clock - the IIgs's background
; animations - comes with the people's port).
xtanim: ldz #2
        lda [TALKW],z
        sta XAWHERE
        ldz #3
        jsr tword
        sta XAA
        stx XAA+1
        ldz #5
        jsr tword
        sta XAB
        stx XAB+1
        ldz #8
        lda [TALKW],z
        sta XAN
        ldz #9                  ; its ticks in all (the frames round again till then)
        jsr tword
        sta POLEFT
        stx POLEFT+1
        lda #11
        sta XAFR                ; the frames' place
        lda XAN
        lbeq .done
        cmp #9
        lbcs .done
        lda XAWHERE             ; over a character: where it stands
        beq .cell
        lda XAA
        sta JMAP
        lda XAA+1
        sta JMAP+1
        lda XAB
        sta JIDX
        lda XAB+1
        sta JIDX+1
        jsr whorec
        lbcs .done
        jsr wpisav
        bcc .wc
        lda PX
        sta XAA
        lda PY
        sta XAB
        bra .cell
.wc:    ldz #0
        lda [WP],z
        sta XAA
        ldz #2
        lda [WP],z
        sta XAB
.cell:  lda #0
        sta XAK
.f:     lda XAK                 ; this frame: its sprite, its ticks
        asl a
        clc
        adc XAK
        clc
        adc XAFR
        taz
        lda [TALKW],z
        sta SPR
        inz
        lda [TALKW],z
        sta SPR+1
        inz
        lda [TALKW],z
        sta FPER
        jsr drawview
        lda XAA
        sta MX
        lda #0
        sta MX+1
        sta MY+1
        lda XAB
        sta MY
        jsr inview
        bcc .w
        jsr drawspr
.w:     lda FPER                ; its ticks (at most what is left)
        bne .t
        inc FPER
.t:     jsr tick
        lda POLEFT
        bne .d1
        dec POLEFT+1
.d1:    dec POLEFT
        lda POLEFT
        ora POLEFT+1
        beq .end
        dec FPER
        bne .t
        inc XAK                 ; the next frame (round again)
        lda XAK
        cmp XAN
        bcc .f2
        lda #0
        sta XAK
.f2:    jmp .f
.end:   jsr drawview
.done:  lda XAN                 ; 11 + 3n
        asl a
        clc
        adc XAN
        clc
        adc #11
        jsr tpcadd
        jmp runtalk

; EXT 1 POSE who n ticks, then n frames (sprite word, ticks byte) - 9 + 3n bytes: the pose's frames shown in place of its
; look, frame after frame, for so many ticks (0: once through); then its own look again. The event waits for it.
xtpose: jsr readwho2
        ldz #6
        lda [TALKW],z
        sta XAN
        ldz #7
        jsr tword
        sta POLEFT
        stx POLEFT+1
        lda #9
        sta XAFR
        jsr whorec
        bcc .got
        jmp .done
.got:   lda XAN
        bne .g1
        jmp .done
.g1:    lda POLEFT              ; once through: all the frames' ticks
        ora POLEFT+1
        bne .keep
        ldx XAN
        ldz #11
.sum:   clc
        lda [TALKW],z
        adc POLEFT
        sta POLEFT
        bcc .s1
        inc POLEFT+1
.s1:    inz
        inz
        inz
        dex
        bne .sum
.keep:  jsr wpisav              ; its own look kept
        sta POAV
        lda #0
        rol a
        sta POAV
        beq .kc
        lda LKAV
        sta POL1
        lda AVREC+4
        sta POL2
        lda AVREC+5
        sta POL3
        lda FACING
        sta POL4
        bra .go
.kc:    ldz #4
        lda [WP],z
        sta POL2
        inz
        lda [WP],z
        sta POL3
        ldz #8
        lda [WP],z
        sta POL4
.go:    lda #0
        sta XAK
.f:     lda XAK                 ; this frame
        asl a
        clc
        adc XAK
        clc
        adc XAFR
        taz
        lda [TALKW],z
        sta T3
        inz
        lda [TALKW],z
        sta T4
        inz
        lda [TALKW],z
        sta FPER
        lda POAV
        beq .fc
        lda #1
        sta LKAV
        lda T3
        sta AVREC+4
        lda T4
        sta AVREC+5
        lda #0
        sta FACING
        bra .dr
.fc:    ldz #4
        lda T3
        sta [WP],z
        inz
        lda T4
        sta [WP],z
        ldz #8
        lda #0
        sta [WP],z
.dr:    jsr drawview
        lda FPER                ; its ticks (at most what is left)
        bne .t
        inc FPER
.t:     jsr tick
        lda POLEFT
        bne .d1
        dec POLEFT+1
.d1:    dec POLEFT
        lda POLEFT
        ora POLEFT+1
        beq .end
        dec FPER
        bne .t
        inc XAK                 ; the next frame (round again)
        lda XAK
        cmp XAN
        bcc .f2
        lda #0
        sta XAK
.f2:    jmp .f
.end:   lda POAV                ; its own look again
        beq .ec
        lda POL1
        sta LKAV
        lda POL2
        sta AVREC+4
        lda POL3
        sta AVREC+5
        lda POL4
        sta FACING
        bra .ed
.ec:    ldz #4
        lda POL2
        sta [WP],z
        inz
        lda POL3
        sta [WP],z
        ldz #8
        lda POL4
        sta [WP],z
.ed:    jsr drawview
.done:  lda XAN                 ; 9 + 3n
        asl a
        clc
        adc XAN
        clc
        adc #9
        jsr tpcadd
        jmp runtalk

DITH:   .byte 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5

SHAMP:  .byte 0
SHLEFT: .word 0
SHX0:   .byte 0
FCOL:   .byte 0
FPER:   .byte 0
FK:     .byte 0
FJ:     .byte 0
FD:     .byte 0
FROWS:  .byte 0
FXO:    .byte 0
FN:     .byte 0
XAWHERE: .byte 0
XAA:    .word 0
XAB:    .word 0
XAN:    .byte 0
XAFR:   .byte 0
XAK:    .byte 0
POLEFT: .word 0
POAV:   .byte 0
POL1:   .byte 0
POL2:   .byte 0
POL3:   .byte 0
POL4:   .byte 0
