; Sandcastle RPG Maker - Apple IIgs player: explosives (a powder keg), as the Windows Ultima 6 engine (U6GameWindow.Mechanisms.cs
; LightFuse / UpdateFuses / Explode - Ultima VII's powder keg): Use lights its fuse (if it is lit that way: its lit look, its
; fuse sound, "You light the fuse of {0}!"); the fuse burns down (its seconds), then it goes off - gone, its blast sound,
; everyone within its reach hurt (floor.s BlastAt: the Avatar, the party, everyone on the map), breakable things struck
; (break.s), other explosives in reach set off a moment later; "{0} explodes!". Struck (an attack, Attack Object) - it goes
; off at once, if set so. Water on a burning fuse puts it out (liquid.s: "You douse the fuse of {0}.").
; Special kind 13: fuse ticks (word), reach (cells, byte), damage least, most (bytes), lit look (sprite word, $FFFF none),
; fuse sound, blast sound (words), flags (1 lit by Use, 2 goes off when struck) - 14 bytes. Burning fuses: KgTab, up to 8
; (the keg, when it goes off, its unlit look); a map's left behind are forgotten.

SP_KEG = 13
W_KEGBOOM  = 128
W_KEGLIT   = 129
W_KEGDOUSE = 130

; Use on a keg at ItemPtr (SpRec its record). Carry set.
KegUse:
        lda SpRec+12
        and #1
        bne .l
        lda #W_NOEFFECT         ; not lit that way
        bra .say
.l:     jsr KegFind
        bcc .new
        sec                     ; already burning
        rts
.new:   lda SpRec+1
        jsr KegLight
        lda #W_KEGLIT
.say:   pha
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        pla
        jsr Format
        jsr DrawView
        jsr PromptLine
        sec
        rts

; ItemPtr's fuse lit, A ticks to go: into KgTab, its lit look, its fuse sound.
KegLight:
        sta KgT
        lda KgN
        cmp #8
        bcc .r
        rts
.r:     pha                     ; the tick now (first: the tool call uses X)
        pha
        tool $2503              ; GetTick
        pla
        sta KgW
        pla
        lda KgN
        asl a
        asl a
        asl a
        tax                     ; 8 bytes an entry
        lda ItemPtr
        sta KgTab,x
        lda ItemPtr+2
        sta KgTab+2,x
        lda KgW
        clc
        adc KgT
        bne .d
        inc a
.d:     sta KgTab+4,x
        ldy #4                  ; its unlit look, kept
        lda [ItemPtr],y
        sta KgTab+6,x
        inc KgN
        lda #H_IGNITED          ; Ignited explosive (hist.s)
        jsr HistItem
        lda SpRec+6             ; lit
        cmp #$FFFF
        beq .s
        sta [ItemPtr],y
.s:     lda SpRec+8
        cmp #$FFFF
        beq .o
        ldx #255
        jsr PlaySound
.o:     rts

; Carry set if ItemPtr's fuse burns (X its entry).
KegFind:
        ldx #0
        ldy KgN
.l:     cpy #0
        beq .no
        lda KgTab,x
        cmp ItemPtr
        bne .n
        lda KgTab+2,x
        cmp ItemPtr+2
        beq .y
.n:     txa
        clc
        adc #8
        tax
        dey
        bra .l
.y:     sec
        rts
.no:    clc
        rts

; Entry X out of KgTab (the last one moved into it).
KegDrop:
        dec KgN
        lda KgN
        asl a
        asl a
        asl a
        tay
        lda KgTab,y
        sta KgTab,x
        lda KgTab+2,y
        sta KgTab+2,x
        lda KgTab+4,y
        sta KgTab+4,x
        lda KgTab+6,y
        sta KgTab+6,x
        rts

; Each moment (combat.s IdleTurn): a fuse burnt down - it goes off.
KegRun:
        lda KgN
        bne .t
        rts
.t:     pha
        pha
        tool $2503
        pla
        sta KgW
        pla
        ldx #0
.l:     txa
        lsr a
        lsr a
        lsr a
        cmp KgN
        bcs .o
        lda KgW
        sec
        sbc KgTab+4,x
        bmi .n
        lda KgTab,x             ; this one goes off
        sta ItemPtr
        lda KgTab+2,x
        sta ItemPtr+2
        jsr KegDrop
        jsr IsSpecial
        jsr KegBoom
        ldx #0                  ; (the list changed: again from the start)
        bra .l
.n:     txa
        clc
        adc #8
        tax
        bra .l
.o:     rts

; ItemPtr (a keg, SpRec its record) goes off.
KegBoom:
        ldy #6
        lda [ItemPtr],y
        and #32+64+256          ; gone, carried, inside something: not here
        beq .go
        rts
.go:    jsr KegFind             ; (off the burning list)
        bcc .nb
        jsr KegDrop
.nb:    ldy #6                  ; gone
        lda [ItemPtr],y
        ora #32
        sta [ItemPtr],y
        and #1                  ; its cell free if it filled it
        beq .nf
        jsr FreeTrapCell
.nf:    lda SpRec+10            ; its blast
        cmp #$FFFF
        beq .q
        ldx #255
        jsr PlaySound
.q:     ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        lda #W_KEGBOOM
        jsr Format
        lda SpRec+4             ; everyone in reach hurt (floor.s)
        and #$00FF
        sta FzMin
        lda SpRec+5
        and #$00FF
        sta FzMax
        lda SpRec+3
        and #$00FF
        sta FzRad
        sta KgR
        lda [ItemPtr]
        sta FzTX
        sta KgX
        ldy #2
        lda [ItemPtr],y
        sta FzTY
        sta KgY
        jsr BlastAt
        lda FzMin               ; the things in reach: kegs set off, breakable things struck
        sta KgMin
        lda FzMax
        sta KgMax
        lda ObjPtr
        sta KgP
        lda ObjPtr+2
        sta KgP+2
        lda ObjCount
        sta KgLeft
.l:     lda KgLeft
        bne .th
        brl .done
.th:    lda KgP
        sta ItemPtr
        lda KgP+2
        sta ItemPtr+2
        ldy #6
        lda [ItemPtr],y
        and #32+64+256
        bne .nx
        lda [ItemPtr]
        sec
        sbc KgX
        jsr AbsX
        cmp KgR
        beq .ix
        bcs .nx
.ix:    ldy #2
        lda [ItemPtr],y
        sec
        sbc KgY
        jsr AbsY
        cmp KgR
        beq .iy
        bcs .nx
.iy:    jsr IsSpecial
        bcc .br
        cmp #SP_KEG
        bne .br
        jsr KegFind             ; a keg: set off a moment later
        bcs .nx
        lda #15
        jsr KegLight
        bra .nx
.br:    lda KgMax               ; anything else: struck, if it breaks (break.s)
        sec
        sbc KgMin
        inc a
        jsr Random
        clc
        adc KgMin
        jsr BreakQuiet
.nx:    clc
        lda KgP
        adc #16
        sta KgP
        lda KgP+2
        adc #0
        sta KgP+2
        dec KgLeft
        brl .l
.done:  jsr DrawView
        jmp PromptLine

; The liquid on a burning keg (liquid.s): carry set if WP is one - its fuse out, its unlit look again.
KegDouse:
        lda WP
        sta ItemPtr
        lda WP+2
        sta ItemPtr+2
        jsr KegFind
        bcc .no
        lda KgTab+6,x
        ldy #4
        sta [ItemPtr],y
        jsr KegDrop
        sec
        rts
.no:    clc
        rts

; A new map: the fuses burning on the one left behind are forgotten.
KegForget:
        stz KgN
        rts

KgN:      .dw 0
KgTab:    .ds 64
KgT:      .dw 0
KgW:      .dw 0
KgR:      .dw 0
KgX:      .dw 0
KgY:      .dw 0
KgMin:    .dw 0
KgMax:    .dw 0
KgP:      .dd 0
KgLeft:   .dw 0
