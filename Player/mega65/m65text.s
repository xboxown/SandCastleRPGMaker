; Sandcastle RPG Maker - MEGA65 Ultima 6 player: the text area (the IIgs's talk.s PrintWord / NewLine / ScrollText / SayText /
; PrintSaid): the game's in-game font (8 x 8, each glyph its own width) drawn into the framebuffer at the pen; words wrapped
; whole; at the bottom the area scrolls up a line (the DMA, a column of 8 pixels at a time) and the last line gets the HUD's own
; picture back. Colours as the IIgs's numbers (0-15, $FF the brightest), each the MEGA65 palette's nearest (INFO + 1100).
LINE_H = 10
M_WORDS = 8
M_NAMES = 9
TP32   = $d8                    ; a text in the attic RAM ([TP32],z)
STRT   = $dc                    ; a table in bank 0 ((STRT),y)
GLY    = $de                    ; a glyph in bank 0 ((GLY),y)

; the font, the colours, the text area, the words' and names' tables
textinit:
        jsr infop
        lda #>(INFO+2048)       ; the font: INFO + 2048, 96 glyphs of 9 bytes (width, 8 rows) into bank 0
        sta P32+1
        ldx #0
        ldz #0
.f:     lda [P32],z
        sta FONTB,x
        lda #>(INFO+2048+256)
        sta P32+1
        lda [P32],z
        sta FONTB+256,x
        lda #>(INFO+2048+512)
        sta P32+1
        lda [P32],z
        sta FONTB+512,x
        lda #>(INFO+2048+768)
        sta P32+1
        lda [P32],z
        sta FONTB+768,x
        lda #>(INFO+2048)
        sta P32+1
        inz
        inx
        bne .f
        lda #>(INFO+1100)       ; the IIgs's 16 colours, the text's and the keywords'
        sta P32+1
        ldx #0
.c:     txa
        clc
        adc #<(1100)
        taz
        lda [P32],z
        sta COLMAP,x
        inx
        cpx #18
        bne .c
        lda TXL                 ; the pen at the area's top left
        clc
        adc #2
        sta PENX
        lda TXL+1
        adc #0
        sta PENX+1
        lda TYL
        clc
        adc #LINE_H-2
        sta PENY
        jsr coltabinit          ; the colours words ask for ([COLOR=...], scenes)
        lda #M_WORDS
        ldx #<WORDP
        ldy #>WORDP
        jsr strtab
        lda STRN                ; how many words (the last: the Avatar's name - m65fmt.s)
        sta WORDN
        lda STRN+1
        sta WORDN+1
        lda #M_NAMES
        ldx #<NAMEP
        ldy #>NAMEP
        jsr strtab
        lda #M_VERBOSE          ; a HUD with no text area (b1139): the words go nowhere, lines float - NOTXT (free RAM)
        jsr part
        ldz #2
        lda [P32],z
        sta NOTXT
        lda #0
        sta $1183
        lda STRN+1              ; Change Name's own names (b1132 - overlay 5 xtnamev): 504-511 = text slots 88-95's
        cmp #>505               ; letters (+1: a length first, as GAME.DAT's), if the game has no more than 504
        bcc .nm
        bne .nmo
        lda STRN
        cmp #<505
        bcs .nmo
.nm:    ldx #0
.nml:   lda NMPTRS,x
        sta NAMEP+504*3,x
        inx
        cpx #24
        bcc .nml
.nmo:   rts
NMPTRS: .byte (TEXTS+88*48+1) >> 16, >(TEXTS+88*48+1), <(TEXTS+88*48+1)
        .byte (TEXTS+89*48+1) >> 16, >(TEXTS+89*48+1), <(TEXTS+89*48+1)
        .byte (TEXTS+90*48+1) >> 16, >(TEXTS+90*48+1), <(TEXTS+90*48+1)
        .byte (TEXTS+91*48+1) >> 16, >(TEXTS+91*48+1), <(TEXTS+91*48+1)
        .byte (TEXTS+92*48+1) >> 16, >(TEXTS+92*48+1), <(TEXTS+92*48+1)
        .byte (TEXTS+93*48+1) >> 16, >(TEXTS+93*48+1), <(TEXTS+93*48+1)
        .byte (TEXTS+94*48+1) >> 16, >(TEXTS+94*48+1), <(TEXTS+94*48+1)
        .byte (TEXTS+95*48+1) >> 16, >(TEXTS+95*48+1), <(TEXTS+95*48+1)

; GAME.DAT's part A (words / names: how many, then each a length, its letters, 0) as a table at X, Y: each a 3-byte address
strtab: stx STRT
        sty STRT+1
        jsr part
        jsr countat
        sta T6
        stx T7
        sta STRN
        stx STRN+1
        jsr skip2
        ldy #0
.l:     lda T6
        ora T7
        beq .x
        clc                     ; the letters: P32 + 1
        lda P32
        adc #1
        pha
        lda P32+1
        adc #0
        pha
        lda P32+2
        adc #0
        ldy #0
        sta (STRT),y            ; (bank byte first, then high, low - read back as such)
        iny
        pla
        sta (STRT),y
        iny
        pla
        sta (STRT),y
        clc                     ; (STRT on by 3: Y would wrap at 256, not a multiple of 3 - b921)
        lda STRT
        adc #3
        sta STRT
        bcc .ny
        inc STRT+1
.ny:    ldz #0                  ; the next: + length + 2
        lda [P32],z
        clc
        adc #2
        clc
        adc P32
        sta P32
        bcc .nx
        inc P32+1
        bne .nx
        inc P32+2
.nx:    lda T6
        bne .d
        dec T7
.d:     dec T6
        jmp .l
.x:     rts

; TP32 = the text of entry A, X (word / name number) of the table at Y (0 words, 1 names)
strof:  sta T6
        stx T7
        lda #<WORDP
        sta STRT
        lda #>WORDP
        sta STRT+1
        cpy #0
        beq .w
        lda #<NAMEP
        sta STRT
        lda #>NAMEP
        sta STRT+1
.w:     lda T6                  ; x 3
        asl a
        sta T3
        lda T7
        rol a
        sta T4
        clc
        lda T3
        adc T6
        sta T3
        lda T4
        adc T7
        sta T4
        clc
        lda STRT
        adc T3
        sta STRT
        lda STRT+1
        adc T4
        sta STRT+1
        ldy #0
        lda (STRT),y
        sta TP32+2
        iny
        lda (STRT),y
        sta TP32+1
        iny
        lda (STRT),y
        sta TP32
        lda #(GAME >> 24)
        ldx TP32+2              ; (below $10: chip RAM - Change Name's own names, the text slots: b1132)
        cpx #$10
        bcs .g
        lda #0
.g:     sta TP32+3
        rts

; the colour: A an IIgs number (0-15; $FF the brightest)
setcolor:
        cmp #16
        bcc .m
        lda #1
        sta FGCOL
        rts
.m:     tax
        lda COLMAP,x
        sta FGCOL
        rts

; GLY = the glyph of character A (FONTB + (A - 32) x 9); carry clear: none (not 32-127)
glyph:  sec
        sbc #32
        bcc .no
        cmp #96
        bcs .no
        sta T3
        lda #0
        sta T4
        lda T3
        asl a
        rol T4
        asl a
        rol T4
        asl a
        rol T4
        clc
        adc T3
        sta GLY
        lda T4
        adc #0
        sta GLY+1
        clc
        lda GLY
        adc #<FONTB
        sta GLY
        lda GLY+1
        adc #>FONTB
        sta GLY+1
        sec
        rts
.no:    clc
        rts

; A's width in pixels
chwidth:
        jsr glyph
        bcc .z
        ldy #0
        lda (GLY),y
        rts
.z:     lda #0
        rts

; character A at the pen in FGCOL, the pen moved on (its top row at PENY - 7)
drawch: jsr glyph
        bcs .g
        rts
.g:     ldy #0
        lda (GLY),y             ; its width
        sta GW
        lda FGCOL
        sta PIX
        lda PENY
        sec
        sbc #7
        sta GY0
        lda #0
        sta GR
.r:     ldy GR
        iny
        lda (GLY),y
        sta GBITS
        lda GY0
        clc
        adc GR
        sta YY
        lda PENX
        sta XX
        lda PENX+1
        sta XX+1
.b:     asl GBITS
        bcc .nb
        jsr plot
.nb:    inc XX
        bne .b1
        inc XX+1
.b1:    lda GBITS
        bne .b
        inc GR
        lda GR
        cmp #8
        bne .r
        clc
        lda PENX
        adc GW
        sta PENX
        bcc .x
        inc PENX+1
.x:     rts

; the C string at TP32's width
strwidth:
        lda #0
        sta SWID
        sta SWID+1
        ldz #0
.l:     lda [TP32],z
        beq .x
        stz ZS
        jsr chwidth
        clc
        adc SWID
        sta SWID
        bcc .n
        inc SWID+1
.n:     ldz ZS
        inz
        bne .l
.x:     rts

; the C string at TP32 as one piece (a word): on the next line if it doesn't fit on this one (talk.s PrintWord)
printword:
        lda NOTXT               ; (no text area - b1139)
        beq .pw
        rts
.pw:    jsr strwidth
        clc                     ; does it end before the area's right edge - 2?
        lda PENX
        adc SWID
        sta T3
        lda PENX+1
        adc SWID+1
        sta T4
        clc
        lda TXL
        adc TWL
        sta T5
        lda TXL+1
        adc TWL+1
        sta T6
        sec
        lda T5
        sbc #2
        sta T5
        lda T6
        sbc #0
        sta T6
        lda T6                  ; the edge >= the end: it fits
        cmp T4
        bcc .no
        bne .fit
        lda T5
        cmp T3
        bcs .fit
.no:    clc                     ; too wide: a new line, unless this one is still empty
        lda TXL
        adc #2
        sta T3
        lda TXL+1
        adc #0
        sta T4
        lda T3
        cmp PENX
        bne .nl
        lda T4
        cmp PENX+1
        beq .fit
.nl:    jsr newline
.fit:   ldz #0
.p:     lda [TP32],z
        beq .x
        stz ZS
        jsr drawch
        ldz ZS
        inz
        bne .p
.x:     rts

; a key (the test keys too): waits till there is one
waitkey:
        phz                     ; (Z kept: the words being written index with it - b1062: the cursor's wait changed it, a long
        phx                     ; text then ended in the wrong place and its event went on into the next page - the cannon
        phy                     ; loaded, then set back to empty)
        lda #<(OV+3)            ; (the text area's cursor sprite while it waits - overlay 57, b1049)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #57
        jsr ovcall
        ply
        plx
        plz
        cmp #0
        rts

; the next line; at the bottom the area scrolls up a line (talk.s NewLine)
newline:
        lda LOGON               ; (a line being caught: nothing on the screen)
        ora NOTXT               ; (no text area - b1139: the words go nowhere, as Windows)
        beq .go
        rts
.go:    inc DBGNL               ; (test counters)
        lda SAYON               ; a Show Text filling the area: a key first (talk.s SayText - a screenful, then the key)
        beq .nl
        inc SAYPG
        inc DBGSP
        lda THL                 ; the lines the area holds - 1
        ldx #0
.dv:    cmp #LINE_H
        bcc .dd
        sbc #LINE_H
        inx
        bne .dv
.dd:    dex
        cpx SAYPG
        bcs .nl
        jsr waitkey
        lda #0
        sta SAYPG
.nl:    lda TXL
        clc
        adc #2
        sta PENX
        lda TXL+1
        adc #0
        sta PENX+1
        lda PENY
        clc
        adc #LINE_H
        sta PENY
        lda TYL                 ; past the area's bottom - 2: scroll
        clc
        adc THL
        sec
        sbc #2
        cmp PENY
        bcs .ok
        jsr scrolltext
        lda PENY
        sec
        sbc #LINE_H
        sta PENY
.ok:    rts

; the text area up by a line: each 8-pixel column's rows TY + 10 .. TY + TH moved up by 10 (one DMA copy, the rows of a column
; one after another); its last line the HUD's own picture again
scrolltext:
        lda TXL                 ; the first column: TX >> 3, the last: (TX + TW - 1) >> 3
        lsr a
        lsr a
        lsr a
        sta SC0
        clc
        lda TXL
        adc TWL
        sta T3
        lda TXL+1
        adc TWL+1
        sta T4
        lda T3
        bne .d
        dec T4
.d:     dec T3
        lsr T4
        ror T3
        lsr T4
        ror T3
        lsr T4
        ror T3
        lda T3
        sta SC1
.col:   ldx SC0                 ; this column's top row: COLOFF + TY x 8
        lda TYL
        sta T3
        lda #0
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        clc
        lda COLLO,x
        adc T3
        sta DDST
        lda COLHI,x
        adc T4
        sta DDST+1
        clc                     ; the source: 10 rows (80 bytes) lower
        lda DDST
        adc #LINE_H*8
        sta DSRC
        lda DDST+1
        adc #0
        sta DSRC+1
        lda #(FB >> 16)
        sta DSRC+2
        sta DDST+2
        lda #0
        sta DMBS
        sta DMBD
        sta DCMD
        lda #6
        sta DTRANS
        lda THL                 ; (TH - 10) x 8 bytes
        sec
        sbc #LINE_H
        sta T3
        lda #0
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        lda T3
        sta DCNT
        lda T4
        sta DCNT+1
        jsr dmago
        clc                     ; the last line: the HUD's picture there (HUDFB, the same place)
        lda DDST
        adc DCNT
        sta DDST
        sta DSRC
        lda DDST+1
        adc DCNT+1
        sta DDST+1
        sta DSRC+1
        lda HUDNOW              ; (the HUD's frame now - Change HUD Frame)
        bne .alt
        lda #((HUDFB >> 16) & 15)
        sta DSRC+2
        lda #(HUDFB >> 20)
        sta DMBS
        bra .hs
.alt:   clc
        adc #7
        sta DSRC+2
        lda #$87
        sta DMBS
.hs:    lda #<(LINE_H*8)
        sta DCNT
        lda #0
        sta DCNT+1
        lda BOXON               ; Conversation Style's box: its colour
        beq .nbx
        lda #3
        sta DCMD
        lda #0
        sta DMBS
        sta DSRC+1
        sta DSRC+2
        lda BOXCOLM
        sta DSRC
        bra .h
.nbx:   lda HASHUD
        bne .h
        lda #3                  ; (no HUD: black)
        sta DCMD
        lda #0
        sta DSRC
        sta DSRC+1
        sta DSRC+2
.h:     jsr dmago
        inc SC0
        lda SC0
        cmp SC1
        lbeq .col
        lbcc .col
        rts

; words from TP32: the text (a C string; \1 word \2 a keyword - the keyword colour; \n a new line), word by word, each
; wrapped whole (talk.s SayText). (Z: the place in the text - kept apart from the drawing, which uses Z.)
saytext:
        lda LOGON               ; a line being caught (EXT 40 LOG): into LOGBUF, not on the screen (ext.s LogText)
        beq .show
        jmp logtext
.show:  lda NOTXT               ; no text area (b1139): nothing written, nothing waited for (Windows' U6Say)
        beq .sh
        clc
        rts
.sh:    lda TXTCOL
        jsr setcolor
.w:     ldz #0                  ; a word: up to a space, \n, a mark or the end, into WBUF (X letters)
        ldx #0
.c:     lda [TP32],z
        beq .end
        cmp #10
        beq .mark
        cmp #1
        beq .mark
        cmp #2
        beq .mark
        cmp #32
        beq .mark
        sta WBUF,x
        inx
        inz
        cpx #60
        bne .c
        lda #32
.mark:  sta MARK                ; what ended the word
        inz
        stz ZS2
        jsr flushw              ; the word
        jsr advance             ; TP32 past it and its mark
        lda MARK
        cmp #32
        bne .m1
        lda #32                 ; a space after it
        jsr drawch
        jmp .w
.m1:    cmp #10
        bne .m2
        jsr newline
        jmp .w
.m2:    cmp #1
        bne .m3
        jsr kwcolnow            ; (Conversation Style's keyword colour)
        jsr setcolor
        jmp .w
.m3:    lda TXTCOL              ; \2
        jsr setcolor
        jmp .w
.end:   stz ZS2
        jmp flushw
; TP32 + ZS2
advance:
        clc
        lda TP32
        adc ZS2
        sta TP32
        bcc .x
        inc TP32+1
        bne .x
        inc TP32+2
.x:     rts
; WBUF's word (X letters) written as one piece
flushw: cpx #0
        beq .x
        lda #0
        sta WBUF,x
        ldx #3
.sv:    lda TP32,x
        sta TPS,x
        dex
        bpl .sv
        lda #<WBUF
        sta TP32
        lda #>WBUF
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jsr printword
        ldx #3
.rs:    lda TPS,x
        sta TP32,x
        dex
        bpl .rs
.x:     rts

; GAME.DAT's word A (0 you say, 1 bye, 2 no help, 3 funny no response, 4 talk, 5 nothing...) in the text area (talk.s PrintSaid)
printsaid:
        ldx #0
        ldy #0
        jsr strof
        jmp saytext

; the prompt on a new line (talk.s PromptLine)
promptline:
        lda NOTXT               ; (no text area - b1139: no prompt either)
        beq .pl
        rts
.pl:    lda KITN                ; after each command: Object Kits put down unfolded where they lie (overlay 46 - kit.s KitSettle)
        beq .nk
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #46
        jsr ovcall
.nk:    jsr newline
        lda TXTCOL
        jsr setcolor
        lda #'>'
        jmp drawch

; COLTAB = GAME.DAT's colour slots (each the IIgs palette's nearest: 0-15) - talk.s ColTab
coltabinit:
        lda #M_COLOURS
        jsr part
        ldz #0
        lda [P32],z
        cmp #65
        bcc .n
        lda #64
.n:     sta T3
        ldx #0
        ldz #2
.l:     cpx T3
        beq .x
        lda [P32],z
        and #15
        sta COLTAB,x
        inz
        inz
        inx
        bra .l
.x:     rts
COLTAB: .fill 64

; ---- Conversation Style (talkstyle.s - b991): EXT 44's settings, kept; all 0: Ultima 6's ----
TSON:   .byte 0                 ; on
TSANS:  .byte 0                 ; answers: 0 typed, 1 picked from a list, 2 either
TSMARK: .byte 0                 ; keywords coloured
TSPORT: .byte 0                 ; the portrait: 0 the HUD's, 1 in the box, 2 none
TSWORDS: .byte 0                ; the words: 0 the text area, 1 a box of their own
TSKEY:  .word $ffff             ; the keywords' colour ($FFFF the game's)
TSBX:   .word 0                 ; the box: place, size
TSBY:   .word 0
TSBW:   .word 0
TSBH:   .word 0
TSBCOL: .word 0                 ; its colour, picture, the words' colour
TSBPIC: .word $ffff
TSTCOL: .word $ffff
TSTALK: .byte 0                 ; a talk with someone on (its box opens at its first words)
BOXON:  .byte 0                 ; the words' box up
BOXCOLM: .byte 0                ; (its colour, the MEGA65's)
PORTDRAWN: .byte 0              ; the talker's portrait drawn (the HUD again when the talk ends)
TALKPORT: .word $ffff           ; the talker's portrait (a picture)
; words to say in a talk (SAY, ASK): the style's box opened first, if it has one (overlay 27)
boxcheck:
        lda TSTALK
        beq .o
        lda TSON
        beq .o
        lda TSWORDS
        beq .o
        lda BOXON
        bne .o
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #27
        jmp ovcall
.o:     rts
; A = a keyword's colour now
kwcolnow:
        lda TSON
        beq .k
        lda TSMARK
        beq .t                  ; not marked: the words' own colour
        lda TSKEY+1
        cmp #$ff
        beq .k
        lda TSKEY
        rts
.t:     lda TXTCOL
        rts
.k:     lda KWCOL
        rts

; the words at TP32 added to LOGBUF (marks left out: \3 and its number, the others below 6; \n a space)
logtext:
        ldz #0
.l:     lda [TP32],z
        beq .e
        inz
        cmp #3
        bne .n3
        inz
        bra .l
.n3:    cmp #6
        bcc .l
        cmp #10
        bne .add
        lda #' '
.add:   ldx LOGLEN
        cpx #250
        bcs .l
        sta LOGBUF,x
        inc LOGLEN
        bra .l
.e:     clc
        rts

STRN:   .word 0
LOGON:  .byte 0
LOGLEN: .byte 0
LOGBUF: .fill 256
DBGNL:  .byte 0
DBGWK:  .byte 0
DBGKEY: .byte 0
DBGSP:  .byte 0
PENX:   .word 0
PENY:   .byte 0
FGCOL:  .byte 1
COLMAP: .fill 16
TXTCOL: .byte $ff
KWCOL:  .byte $ff
GW:     .byte 0
GY0:    .byte 0
GR:     .byte 0
GBITS:  .byte 0
SWID:   .word 0
ZS:     .byte 0
ZS2:    .byte 0
MARK:   .byte 0
SC0:    .byte 0
SC1:    .byte 0
TPS:    .fill 4
WBUF:   .fill 64
FONTB:  .fill 1024
WORDP:  .fill 3*256
NAMEP:  .fill 3*1024
