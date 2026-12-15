; Sandcastle RPG Maker - Apple IIgs player: Ultima 6 tab commands the IIgs left out before b850, as the Windows Ultima 6 engine
; (the user, issues.odt 2026-12-14: every Windows command must work on the IIgs) - Ask For Direction, Do Verb, Set Wind,
; Fire Missile. (Control Self Switch is a hidden variable the editor makes - no code here.)

; EXT 57 ASKDIR xvar yvar dirvar thingvar need (11 bytes): the event waits for an arrow (Escape: "last command succeeded"
; false) - the square that way from the party into xvar, yvar; the direction's word into dirvar (a text; $FFFF none); the
; thing there's handle (its number, -1 none) into thingvar ($FFFF none); need 1: false if nothing is there. Mode 22.
XtAskDir:
        ldx #0
.r:     iny
        lda [TalkPtr],y
        sta AdXV,x
        iny
        inx
        inx
        cpx #8
        bcc .r
        iny
        lda [TalkPtr],y
        and #$00FF
        sta AdNeed
        lda TPC
        clc
        adc #11
        sta AdPC
        lda #22
        sta Mode
        rts

; A key while waiting (Mode 22).
AskDirKey:
        cmp #$1B
        bne .k
        stz LastOk
        jmp AdBack
.k:     ldx #0
        ldy #0
        cmp #$08
        bne .r
        ldx #$FFFF
        lda #AdWest
        sta AdWord
.r:     cmp #$15
        bne .d
        ldx #1
        lda #AdEast
        sta AdWord
.d:     cmp #$0A
        bne .u
        ldy #1
        lda #AdSouth
        sta AdWord
.u:     cmp #$0B
        bne .go
        ldy #$FFFF
        lda #AdNorth
        sta AdWord
.go:    txa
        bne .ok
        tya
        bne .ok
        rts                     ; not a direction: waits on
.ok:    stx AdDX
        sty AdDY
        lda AdWord              ; the word, as Windows says it
        jsr PrintMine
        lda PX
        clc
        adc AdDX
        sta AdTX
        lda PY
        clc
        adc AdDY
        sta AdTY
        lda AdXV
        cmp #$FFFF
        beq .ny
        asl a
        tax
        lda AdTX
        jsr SetVarNum           ; (texts.s)
.ny:    lda AdYV
        cmp #$FFFF
        beq .nd
        asl a
        tax
        lda AdTY
        jsr SetVarNum
.nd:    lda AdDV
        cmp #$FFFF
        beq .nt
        lda AdWord
        jsr MineToTemp          ; (texts.s) its word as a text
        sta SVal
        lda #1
        sta PTag
        lda AdDV
        asl a
        tax
        lda SVal
        jsr StoreVar
.nt:    jsr ThingHere           ; AdThing: the thing on the square, -1 none
        lda AdTV
        cmp #$FFFF
        beq .nn
        asl a
        tax
        lda AdThing
        jsr SetVarNum
.nn:    lda AdNeed
        beq AdBack
        lda AdThing
        bpl AdBack
        stz LastOk
AdBack: jsr NewLine
        lda #3
        sta Mode
        lda AdPC
        sta TPC
        jmp RunTalk

; AdThing = the topmost thing on AdTX, AdTY on this map (not carried, gone or inside), -1 none. ItemPtr lost.
ThingHere:
        lda #$FFFF
        sta AdThing
        stz AdI
.l:     lda AdI
        cmp ObjCount
        bcs .o
        jsr ObjAt
        ldy #6
        lda [ItemPtr],y
        and #$F000+32+64+256
        cmp CurBits
        bne .n
        lda [ItemPtr]
        cmp AdTX
        bne .n
        ldy #2
        lda [ItemPtr],y
        cmp AdTY
        bne .n
        lda AdI
        sta AdThing
.n:     inc AdI
        bra .l
.o:     rts

; EXT 58 VERB key (3 bytes): Do Verb - the verb starts as its key would (its canonical key, actkeys.s), once the event is done.
XtVerb:
        iny
        lda [TalkPtr],y
        and #$00FF
        sta PendKey
        lda #3
        jmp Next

; EXT 59 WIND dir hours (5 bytes): Set Wind - this wind (0-7 N..NW, 8 calm; $FF its own again) for so many game hours.
XtWind:
        iny
        lda [TalkPtr],y
        and #$00FF
        cmp #$FF
        bne .set
        lda #$FFFF
        sta WsDir
        bra .o
.set:   sta WsDir
        iny
        lda [TalkPtr],y
        sta WsHrs
        jsr HoursNow
        clc
        adc WsHrs
        sta WsUntil
.o:     jsr HudForce            ; (hud.s) the date and the wind again
        lda #5
        jmp Next

; Carry set (WindI set) while Set Wind's wind blows (hud.s Wind).
WindSet:
        lda WsDir
        cmp #$FFFF
        beq .no
        jsr HoursNow
        cmp WsUntil
        bcs .over
        lda WsDir
        sta WindI
        sec
        rts
.over:  lda #$FFFF
        sta WsDir
.no:    clc
        rts

; A = the game's hours so far (day x 24 + hour).
HoursNow:
        lda Day
        asl a
        asl a
        asl a
        sta T4
        asl a
        clc
        adc T4
        clc
        adc Hour
        rts

; EXT 60 FIRE sprite min max xvar yvar who (16 bytes): Fire Missile - the missile flies from who (the Avatar, a member, a
; character) toward the square in xvar, yvar; whoever stands there is hurt (min..max) - as a trap's shot.
XtFire:
        iny
        lda [TalkPtr],y
        sta MSprite
        iny
        iny
        lda [TalkPtr],y
        sta FmMin
        iny
        iny
        lda [TalkPtr],y
        sta FmMax
        iny
        iny
        lda [TalkPtr],y
        asl a
        tax
        lda VarTab,x
        sta FmTo
        iny
        iny
        lda [TalkPtr],y
        asl a
        tax
        lda VarTab,x
        sta FmTo+2
        iny                     ; who: ReadWho reads the 4 bytes after Y
        jsr ReadWho
        jsr WhoRec
        bcc .from
        lda #AvRec              ; no one there: from the Avatar
        sta WP
        lda MyBank
        sta WP+2
.from:  lda WP
        sta AtkP
        lda WP+2
        sta AtkP+2
        lda #FmTo
        sta DefP
        lda MyBank
        sta DefP+2
        jsr Fly                 ; (missile.s)
        lda #$FFFF
        sta MSprite
        ldx FmTo
        ldy FmTo+2
        jsr ChrOnCell
        bcc .done
        lda FmMax
        sec
        sbc FmMin
        inc a
        jsr Random
        clc
        adc FmMin
        sta Dmg
        beq .done
        jsr DefName
        ldy #C_HP
        lda [DefP],y
        sec
        sbc Dmg
        sta [DefP],y
        lda #9                  ; its own By Hit event (ownev.s)
        jsr FireDef
        jsr DefState            ; told: wounded, knocked out, killed (bodies.s)
        bcc .alive
        jsr Dies
        bra .done
.alive: jsr HpChanged
.done:  jsr DrawView
        lda #16
        jmp Next

; X, Y = a square: DefP = whoever stands there (the Avatar, a member, a living character) - carry set.
ChrOnCell:
        stx FmCX
        sty FmCY
        cpx PX
        bne .m
        cpy PY
        bne .m
        lda #AvRec
        sta DefP
        lda MyBank
        sta DefP+2
        sec
        rts
.m:     jsr PartyAt             ; (party.s)
        bcc .c
        lda ItemPtr
        sta DefP
        lda ItemPtr+2
        sta DefP+2
        sec
        rts
.c:     lda ChrPtr
        sta DefP
        lda ChrPtr+2
        sta DefP+2
        lda ChrCount
        sta FmN
.l:     lda FmN
        beq .no
        ldy #6
        lda [DefP],y
        and #4
        bne .n
        lda [DefP]
        cmp FmCX
        bne .n
        ldy #2
        lda [DefP],y
        cmp FmCY
        bne .n
        sec
        rts
.n:     lda DefP
        clc
        adc #64
        sta DefP
        lda DefP+2
        adc #0
        sta DefP+2
        dec FmN
        bra .l
.no:    clc
        rts

AdXV:     .dw 0                 ; xvar, yvar, dirvar, thingvar (as the EXT has them)
AdYV:     .dw 0
AdDV:     .dw 0
AdTV:     .dw 0
AdNeed:   .dw 0
AdPC:     .dw 0
AdDX:     .dw 0
AdDY:     .dw 0
AdTX:     .dw 0
AdTY:     .dw 0
AdWord:   .dw 0
AdThing:  .dw 0
AdI:      .dw 0
AdNorth:  .cstr "North"
AdSouth:  .cstr "South"
AdEast:   .cstr "East"
AdWest:   .cstr "West"
PendKey:  .dw 0
WsDir:    .dw $FFFF
WsHrs:    .dw 0
WsUntil:  .dw 0
FmMin:    .dw 0
FmMax:    .dw 0
FmTo:     .dw 0,0
FmCX:     .dw 0
FmCY:     .dw 0
FmN:      .dw 0
