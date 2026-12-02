; Sandcastle RPG Maker - Apple IIgs player: windows, shutters and breakable glass (list item 55), as the Windows Ultima 6
; engine (U6GameWindow.Mechanisms.cs UseWindow / LetsSightThrough / BreakObject): Use on a window with shutters opens or
; shuts them (its open / shut look, its sound); shut ones can stop sight (sight.s FindDoors); a lever linked to it works
; them too (lever.s). Struck till it breaks (break.s): a window with a Broken look stays, broken (still solid, its
; shutters no more); breakable glass shatters - its shards (if any) where it stood, else gone.
; Special kind 14 (a window): flags (byte: 1 shutters, 4 shut ones stop sight), shut look, open look, broken look ($FFFF
; none), open sound, shut sound (words) - 12 bytes. Kind 15 (glass): its shards' name ($FFFF none), sprite, icon, flags,
; other (words) - 11 bytes. Open: the object's flag 16; broken: its look is the broken one.

SP_WINDOW = 14
SP_GLASS  = 15

; Use on a window at ItemPtr (SpRec its record). Carry set (nothing said - Windows' words are its status bar's).
WinUse:
        jsr WinBroken
        bcs .o
        lda SpRec+1
        and #1
        beq .o
        jsr WinToggle
        jsr DrawView
.o:     sec
        rts

; ItemPtr's shutters open <-> shut: its look, its sound.
WinToggle:
        ldy #6
        lda [ItemPtr],y
        eor #16
        sta [ItemPtr],y
        and #16
        beq .shut
        lda SpRec+4             ; open
        ldx SpRec+8
        bra .set
.shut:  lda SpRec+2
        ldx SpRec+10
.set:   cmp #$FFFF
        beq .snd
        ldy #4
        sta [ItemPtr],y
.snd:   txa
        cmp #$FFFF
        beq .o
        pha                     ; heard from where it is (moves.s)
        lda [ItemPtr]
        tax
        ldy #2
        lda [ItemPtr],y
        tay
        pla
        jsr PlaySoundAt
.o:     rts

; Carry set if the window at ItemPtr is broken (its look the broken one).
WinBroken:
        lda SpRec+6
        cmp #$FFFF
        beq .no
        ldy #4
        cmp [ItemPtr],y
        bne .no
        sec
        rts
.no:    clc
        rts

; Carry set if the thing at ItemPtr is a window whose shut shutters stop sight now (sight.s).
WinStopsSight:
        ldy #6                  ; (quick first: solid, with a special record - FindDoors runs over every thing)
        lda [ItemPtr],y
        and #1
        beq .no
        ldy #10
        lda [ItemPtr],y
        and #$F000
        cmp #$D000
        bne .no
        jsr IsSpecial
        bcc .no
        cmp #SP_WINDOW
        bne .no
        lda SpRec+1
        and #5
        cmp #5
        bne .no
        ldy #6
        lda [ItemPtr],y
        and #16
        bne .no
        jsr WinBroken
        bcs .no
        sec
        rts
.no:    clc
        rts

; Broken (break.s, ItemPtr; SpRec its record if special): carry set if it stays, changed - a window with a broken look;
; glass with shards becomes them. Carry clear: it is gone, as anything else.
WinBreak:
        jsr IsSpecial
        bcc .gone
        cmp #SP_WINDOW
        bne .gl
        lda SpRec+6
        cmp #$FFFF
        beq .gone
        ldy #4                  ; broken: that look, shutters gone with the glass
        sta [ItemPtr],y
        ldy #6
        lda [ItemPtr],y
        and #$FFFF-16
        sta [ItemPtr],y
        sec
        rts
.gl:    cmp #SP_GLASS
        bne .gone
        lda SpRec+1
        cmp #$FFFF
        beq .gone
        ldy #8                  ; its shards where it stood (its place reused - as Windows' new object there)
        sta [ItemPtr],y
        ldy #4
        lda SpRec+3
        sta [ItemPtr],y
        ldy #12
        lda SpRec+5
        sta [ItemPtr],y
        ldy #6
        lda [ItemPtr],y
        and #$F000              ; (its map)
        sta WnT
        lda SpRec+7
        and #$0FFF-32-64-256
        ora WnT
        sta [ItemPtr],y
        ldy #10
        lda SpRec+9
        sta [ItemPtr],y
        sec
        rts
.gone:  clc
        rts

WnT:      .dw 0
