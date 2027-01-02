; Sandcastle RPG Maker - Apple IIgs player: the HUD's PARTY LIST (b1106, the user 2026-12-29), as the Windows Ultima 6 engine
; (U6GameWindow.PartyList.cs): a row per party member (the Avatar first) - their sprite, name and hit points where the HUD Editor's
; row puts them; the name's colour and a little icon for the ailment that shows (a queue: the oldest till it ends, then the next);
; the hit points' colour by health. More members than rows: the down arrow shows. GAME.DAT: 40 words after the Object Kits
; (+0 present, +2 x, +4 y, +6 width, +8 rows, +10 row height, +12 shows, +14..+28 sprite / name / hp / icon x y, +30 name colour,
; +32 + k x 4 (below %, colour) k 0-3, +48 + a x 4 (colour, icon) a 0-6, +76 up arrow, +78 down arrow).

; Ptr + Y = the section: its 40 words into PlTab (or one 0: none). Then things on it (spots.s).
PlParse:
        lda [Ptr],y
        sta PlTab
        beq .none
        ldx #0
.c:     lda [Ptr],y
        sta PlTab,x
        iny
        iny
        inx
        inx
        cpx #80
        bcc .c
        jmp VbParse             ; the characters' own lines, then things on it (gcmore.s - b1134)
.none:  iny
        iny
        jmp VbParse

; ---- the ailments' queue (ailments.s AilOn, before the new one is set): the ones still on kept in their order, the new one last ----
PlQAdd:
        php
        rep #$30
        ldy AY
        lda AilTab+4,y
        sta PlF
        tya
        clc
        adc #8
        sta PlE
        ldx #0
.cp:    lda AilQ,y
        sta PlT,x
        iny
        iny
        inx
        inx
        cpx #8
        bcc .cp
        ldy AY
        ldx #0
        sep #$20
        .a8
.k:     cpx #8
        bcs .ap
        lda PlT,x
        beq .nk
        and PlF
        beq .nk
        lda PlT,x
        cmp ABit
        beq .nk
        sta AilQ,y
        iny
.nk:    inx
        bra .k
.ap:    lda ABit
        sta AilQ,y
        iny
.z:     cpy PlE
        bcs .d
        lda #0
        sta AilQ,y
        iny
        bra .z
.d:     rep #$20
        .a16
        plp
        rts

; A, X = a record's address: A = the ailment it shows (the oldest still on; 0 none).
PlShown:
        jsr AilFind
        bcs .have
        lda #0
        rts
.have:  lda AilTab+4,y
        and #127
        sta PlF
        beq .o
        sty PlY0
        ldx #0
.l:     lda AilQ,y
        and #$00FF
        beq .n
        bit PlF
        bne .o
.n:     iny
        inx
        cpx #8
        bcc .l
        lda #1                  ; (none queued: the lowest one on)
.lo:    bit PlF
        bne .o
        asl a
        bra .lo
.o:     rts

; ---- drawing ----
; The HUD was drawn again (inventory.s DrawPanel): the list too.
PlForce:
        lda #$FFFF
        sta PlSig
        jmp PlCheck

; Each pass of the main loop: the party's hit points or ailments changed - the list drawn again (only then).
PlCheck:
        lda PlTab
        bne .on0
.off:   rts
.on0:   lda Mode                ; (the title menu: no HUD under it - b1194)
        cmp #12
        beq .off
        cmp #13
        beq .off
        lda VwParty             ; only in its view (HUD Editor > Shows in view - Windows HudDesign.Shown, b1194)
        cmp #$FF
        beq .on
        cmp PanelView
        bne .off
.on:    lda PartyN
        sta PlS
        lda AvRec+C_HP
        clc
        adc PlS
        sta PlS
        lda #AvRec
        ldx MyBank
        jsr PlShown
        asl a
        clc
        adc PlS
        sta PlS
        stz PlI
.m:     lda PlI
        cmp PartyN
        bcs .chk
        jsr MemberAt
        ldy #C_HP
        lda [MP],y
        clc
        adc PlS
        sta PlS
        lda MP
        ldx MP+2
        jsr PlShown
        xba
        clc
        adc PlS
        sta PlS
        inc PlI
        bra .m
.chk:   lda PlS
        cmp PlSig
        bne .draw
        rts
.draw:  sta PlSig
        jmp PlDraw

PlDraw:
        jsr CurOff
        lda PlTab+2             ; the list's place: its background back
        sta RX
        lda PlTab+4
        sta RY
        lda PlTab+6
        sta RW
        lda PlTab+8
        sta PlRows
        lda PlTab+10
        sta PlRH
        stz T4
        ldx PlRows
.mh:    lda T4
        clc
        adc PlRH
        sta T4
        dex
        bne .mh
        lda T4
        sta RH
        jsr PanRestore          ; (what the view shows under it - the portrait's or the maker's view's picture, not the HUD's: b1194)
        stz PlI                 ; row PlI: 0 the Avatar, then the members
.r:     lda PlI
        cmp PlRows
        bcc .r1
        brl .arrows
.r1:    lda PlI
        beq .av
        dec a
        cmp PartyN
        bcc .mem
        brl .arrows
.mem:   jsr MemberAt
        lda MP
        sta PlRec
        lda MP+2
        sta PlRec+2
        bra .row
.av:    lda #AvRec
        sta PlRec
        lda MyBank
        sta PlRec+2
.row:   lda PlRec               ; MP = the record
        sta MP
        lda PlRec+2
        sta MP+2
        lda PlI                 ; its top: y + row x row height
        sta MulA
        lda PlRH
        sta MB0
        jsr Mul16
        lda MulR
        clc
        adc PlTab+4
        sta PlY0
        lda PlRec               ; the ailment it shows: its place in the 7 (0-6), else $FFFF
        ldx PlRec+2
        jsr PlShown
        ldx #$FFFF
        cmp #0
        beq .noa
        ldx #0
.ab:    lsr a
        bcs .noa
        inx
        bra .ab
.noa:   stx PlA
        lda PlTab+12            ; the sprite
        and #1
        beq .nsp
        ldy #4
        lda [MP],y
        sta SprId
        lda PlTab+2
        clc
        adc PlTab+14
        sta CellX
        lda PlY0
        clc
        adc PlTab+16
        sta CellY
        jsr DrawPic
.nsp:   lda PlTab+12            ; the name, in the ailment's colour (else the list's, else the text's)
        and #2
        beq .nnm
        lda PlTab+30
        jsr PlAilColour
        jsr SetColor
        lda PlTab+2
        clc
        adc PlTab+18
        pha
        lda PlY0
        clc
        adc PlTab+20
        clc
        adc #8
        pha
        tool $3A04              ; MoveTo
        lda PlI                 ; the Avatar: its name now (Change Name - ext.s AvNameWord), else the member's
        bne .mn
        ldx AvatarW
        lda WordTab,x
        sta FmtName
        lda WordTab+2,x
        sta FmtName+2
        bra .nm
.mn:    ldy #C_NAME
        lda [MP],y
        jsr NameNumber
.nm:    lda FmtName+2
        pha
        lda FmtName
        pha
        tool $A604              ; DrawCString
.nnm:   lda PlTab+12            ; the hit points: now / most, in their health's colour
        and #4
        bne .hp
        brl .icon
.hp:    ldy #C_HP
        lda [MP],y
        bpl .hp0
        lda #0
.hp0:   sta PlHP
        ldy #C_MAXHP
        lda [MP],y
        bne .mx
        inc a
.mx:    sta PlMax
        lda PlHP                ; percent = hp x 100 / most: the lowest "below" it is under
        sta MulA
        lda #100
        sta MB0
        jsr Mul16
        lda TxtColor
        sta PlCol
        ldx #12                 ; the 4 (below, colour) from the highest down: the last that fits wins
.hc:    lda PlTab+32,x          ; (+32 + k x 4: below, +34: colour)
        beq .hn
        sta MulA
        lda PlMax
        sta MB0
        lda MulR
        sta PlT
        lda MulR+2
        sta PlT+2
        phx
        jsr Mul16               ; below x most
        plx
        lda PlT+2               ; hp x 100 < below x most?
        cmp MulR+2
        bcc .fits
        bne .rest
        lda PlT
        cmp MulR
        bcs .rest
.fits:  lda PlTab+34,x
        cmp #$FFFF
        beq .rest
        sta PlCol
.rest:  lda PlT
        sta MulR
        lda PlT+2
        sta MulR+2
.hn:    dex
        dex
        dex
        dex
        bpl .hc
        lda PlCol
        jsr SetColor
        ldx #0
        lda PlHP
        jsr Decimal
        lda #'/'
        sep #$20
        .a8
        sta StatBuf,x
        rep #$20
        .a16
        inx
        lda PlMax
        jsr Decimal
        lda #0
        sta StatBuf,x
        lda PlTab+2
        clc
        adc PlTab+22
        pha
        lda PlY0
        clc
        adc PlTab+24
        clc
        adc #8
        pha
        tool $3A04              ; MoveTo
        lda MyBank
        pha
        pea StatBuf
        tool $A604              ; DrawCString
.icon:  lda PlA                 ; the ailment's little icon
        cmp #$FFFF
        beq .nxt
        asl a
        asl a
        tax
        lda PlTab+50,x
        cmp #$FFFF
        beq .nxt
        sta SprId
        lda PlTab+2
        clc
        adc PlTab+26
        sta CellX
        lda PlY0
        clc
        adc PlTab+28
        sta CellY
        jsr DrawPic
.nxt:   inc PlI
        brl .r
.arrows:
        lda PartyN              ; more members than rows: the down arrow, bottom right
        inc a
        cmp PlRows
        beq .done
        bcc .done
        lda PlTab+78
        cmp #$FFFF
        beq .done
        sta SprId
        lda PlTab+2
        clc
        adc PlTab+6
        sec
        sbc #8
        sta CellX
        lda RY
        clc
        adc RH
        sec
        sbc #8
        sta CellY
        jsr DrawPic
.done:  jmp CurOn

; A = the list's own name colour ($FFFF: the text's): the shown ailment's instead, if it has one.
PlAilColour:
        sta PlCol
        lda PlA
        cmp #$FFFF
        beq .own
        asl a
        asl a
        tax
        lda PlTab+48,x
        cmp #$FFFF
        beq .own
        rts
.own:   lda PlCol
        cmp #$FFFF
        bne .o
        lda TxtColor
.o:     rts

PlTab:   .ds 80
PlF:     .dw 0
PlE:     .dw 0
PlT:     .ds 8
PlS:     .dw 0
PlSig:   .dw 0
PlI:     .dw 0
PlRows:  .dw 0
PlRH:    .dw 0
PlRec:   .dd 0
PlY0:    .dw 0
PlA:     .dw 0
PlHP:    .dw 0
PlMax:   .dw 0
PlCol:   .dw 0
AilQ:    .ds 24*16
