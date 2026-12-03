; Sandcastle RPG Maker - Apple IIgs player: Play Animation Scene (Ultima 6 tab; IIgs list item 69 - the user), as the Windows
; Ultima 6 engine (U6GameWindow.AnimScene.cs): a cutscene of pictures, as the 1980s IIgs cartoon programs - the file ANIM.n
; (its folder, its disk, the Disk Swap screen: FindFile) read whole, then each frame's changed bytes written to the screen,
; its sound played, shown for its ticks; a key or a click skips it (if so). Then the screen again (a scene up: the scene).
; ANIM.n (AppleIIgsGamePack.AnimFile): "SCAN", u16 frames; a frame: u16 ticks, u16 sound ($FFFF none), u16 runs; a run: u16 the
; screen's offset from $E1/2000, u16 length, the bytes.

; EXT 54 ANIM file area skip (6 bytes).
XtAnimCmd:
        iny
        lda [TalkPtr],y
        sta AnN
        iny
        iny
        iny
        lda [TalkPtr],y
        and #$00FF
        sta AnSkip
        lda #$4E41              ; "ANIM." + its number
        sta FileName
        lda #$4D49
        sta FileName+2
        lda #$002E
        sta FileName+4
        lda AnN
        ldx #5
        jsr NumNameX            ; (sound.s)
        jsr FindFile            ; (sound.s: LoadAddr, LoadSize, LoadHandle)
        bcc .got
        stz LastOk
        brl .out
.got:   lda LoadHandle
        sta AnH
        lda LoadHandle+2
        sta AnH+2
        lda LoadAddr
        clc
        adc #4                  ; past "SCAN"
        sta AnP
        lda LoadAddr+2
        adc #0
        sta AnP+2
        jsr AnWord
        sta AnFrames
        jsr CurOff              ; (mouse.s)
.frame: lda AnFrames
        bne .f1
        brl .end
.f1:    jsr AnWord
        sta AnTicks
        jsr AnWord
        sta AnSnd
        jsr AnWord
        sta AnRuns
.run:   lda AnRuns
        beq .shown
        jsr AnWord
        sta AnOff
        jsr AnWord
        sta AnLen
        lda AnP
        sta Src
        lda AnP+2
        sta Src+2
        ldy #0
        ldx AnOff
        sep #$20
        .a8
.c:     lda [Src],y
        sta >$E12000,x
        inx
        iny
        cpy AnLen
        bne .c
        rep #$20
        .a16
        lda AnP
        clc
        adc AnLen
        sta AnP
        lda AnP+2
        adc #0
        sta AnP+2
        dec AnRuns
        bra .run
.shown: pha                     ; its time from now
        pha
        tool $2503              ; GetTick
        pla
        clc
        adc AnTicks
        sta AnUntil
        pla
        lda AnSnd
        cmp #$FFFF
        beq .wait
        ldx #255
        jsr PlaySound           ; (sound.s)
.wait:  lda AnSkip              ; a key or a click: skipped
        beq .t
        pha
        pea $000A               ; mouse down, key down
        pea #bank(AnEv)
        pea #AnEv
        tool $0A06              ; GetNextEvent
        pla
        bne .end
.t:     jsr TimeMusic
        pha
        pha
        tool $2503
        pla
        sta AnNow
        pla
        lda AnNow
        sec
        sbc AnUntil
        bmi .wait
        dec AnFrames
        brl .frame
.end:   lda AnH+2               ; the file's memory back
        pha
        lda AnH
        pha
        tool $1002              ; DisposeHandle
        lda SceneOn             ; the screen again (a scene up: the scene - scene.s)
        beq .rd
        jsr SceneDraw
        bra .out
.rd:    jsr Redraw              ; (sound.s)
.out:   lda #6
        jmp Next

; A = the word at AnP; AnP on past it.
AnWord:
        lda AnP
        sta Src
        lda AnP+2
        sta Src+2
        lda [Src]
        pha
        lda AnP
        clc
        adc #2
        sta AnP
        lda AnP+2
        adc #0
        sta AnP+2
        pla
        rts

; The music goes on while a scene plays (music.s).
TimeMusic:
        jmp MusicRun

AnN:      .dw 0
AnSkip:   .dw 0
AnH:      .dd 0
AnP:      .dd 0
AnFrames: .dw 0
AnTicks:  .dw 0
AnSnd:    .dw 0
AnRuns:   .dw 0
AnOff:    .dw 0
AnLen:    .dw 0
AnUntil:  .dw 0
AnNow:    .dw 0
AnEv:     .ds 16
