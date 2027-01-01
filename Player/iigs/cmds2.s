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

; EXT 61 RUNHERE xvar yvar (6 bytes): Run Event Here - the map event on that square (the variables' values; $FFFF: the
; party's square) runs its By Run Event Here pages (trigger 9 for a map event - events.s), after this event.
XtRunHere:
        iny
        lda [TalkPtr],y
        cmp #$FFFF
        bne .v
        lda PX
        sta AdTX
        lda PY
        sta AdTY
        bra .q
.v:     asl a
        tax
        lda VarTab,x
        sta AdTX
        iny
        iny
        lda [TalkPtr],y
        asl a
        tax
        lda VarTab,x
        sta AdTY
.q:     ldx AdTX
        ldy AdTY
        lda #9
        jsr QueueEvent          ; (events.s)
        lda #6
        jmp Next

; EXT 62 SELECT textvar idvar n (name id)*n (7 + 4n bytes): Select Item - the grid's cursor; the thing picked: its name into
; textvar, its Object Editor id into idvar (n pairs: the names the editor knows; not among them: -1); Escape: "" and -1.
VERB_SELECT = 13
XtSelect:
        iny
        lda [TalkPtr],y
        sta SlTV
        iny
        iny
        lda [TalkPtr],y
        sta SlIV
        iny
        iny
        lda [TalkPtr],y
        and #$00FF
        sta SlN
        iny
        tya                     ; the pairs: TalkPtr + Y
        clc
        adc TalkPtr
        sta SlTab
        lda TalkPtr+2
        adc #0
        sta SlTab+2
        lda SlN
        asl a
        asl a
        clc
        adc #7
        clc
        adc TPC
        sta SlPC
        lda #VERB_SELECT
        sta Verb
        lda GridCols
        bne .g
        jmp SelectNone          ; (no grid: nothing to pick)
.g:     lda PanelView
        beq .inv
        stz PanelView
        jsr DrawPanel
.inv:   stz InvSel
        lda #5
        sta Mode
        jmp RefreshInventory

; The thing picked (GridRec): its name and id into the variables; the event goes on.
SelectPicked:
        lda GridHas
        bne .has
        jmp SelectNone
.has:   lda GridRec
        sta ItemPtr
        lda GridRec+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        sta SlName
        jsr NameNumber          ; FmtName: its words
        lda FmtName             ; (into the text variable: copied to a text of its own)
        sta T5
        jsr SlText
        lda #$FFFF              ; its id: by its name
        sta SlId
        lda SlTab
        sta Src
        lda SlTab+2
        sta Src+2
        ldy #0
        ldx SlN
.f:     cpx #0
        beq .id
        lda [Src],y
        cmp SlName
        bne .n
        iny
        iny
        lda [Src],y
        sta SlId
        bra .id
.n:     iny
        iny
        iny
        iny
        dex
        bra .f
.id:    lda SlIV
        cmp #$FFFF
        beq .nb
        asl a
        tax
        lda SlId
        jsr SetVarNum
.nb:    jmp SlBack

SelectNone:
        lda #SlEmpty
        sta T5
        lda MyBank
        sta FmtName+2
        jsr SlText
        lda SlIV
        cmp #$FFFF
        beq SlBack
        asl a
        tax
        lda #$FFFF
        jsr SetVarNum
SlBack: stz Verb
        lda #3
        sta Mode
        jsr RefreshInventory
        lda SlPC
        sta TPC
        jmp RunTalk

; The words at FmtName+2 : T5 (a C string) into the text variable SlTV.
SlText:
        lda FmtName+2
        cmp MyBank
        beq .here
        ldx #0                  ; (in another bank: copied here first)
        lda FmtName
        sta Src
        lda FmtName+2
        sta Src+2
        ldy #0
        sep #$20
        .a8
.c:     lda [Src],y
        sta SlBuf,x
        beq .cd
        inx
        iny
        cpx #47
        bcc .c
        lda #0
        sta SlBuf,x
.cd:    rep #$20
        .a16
        lda #SlBuf
        sta T5
.here:  lda T5
        jsr MineToTemp          ; (texts.s)
        sta SVal
        lda #1
        sta PTag
        lda SlTV
        asl a
        tax
        lda SVal
        jmp StoreVar

SlTV:     .dw 0
SlIV:     .dw 0
SlN:      .dw 0
SlTab:    .dd 0
SlPC:     .dw 0
SlName:   .dw 0
SlId:     .dw 0
SlEmpty:  .cstr ""
SlBuf:    .ds 48

; EXT 63 TILE x y n (map tile)*n (7 + 4n bytes): Change Tile - the square's new picture (the editor made it: on each map that
; has the square, its tile number); on the map the Avatar is on, the square takes it (its sight marks kept).
XtTile:
        iny
        lda [TalkPtr],y
        sta TlX
        iny
        iny
        lda [TalkPtr],y
        sta TlY
        iny
        iny
        lda [TalkPtr],y
        and #$00FF
        sta TlN
        asl a
        asl a
        clc
        adc #7
        sta TlLen
        iny
.f:     lda TlN
        beq .no
        lda [TalkPtr],y
        cmp CurMap
        beq .hit
        iny
        iny
        iny
        iny
        dec TlN
        bra .f
.hit:   iny
        iny
        lda [TalkPtr],y
        sta TlT
        ldx TlX
        ldy TlY
        jsr MapTile             ; Ptr: the square's word (main.s)
        cmp #$FFFF
        beq .no
        lda [Ptr]
        and #$E000
        ora TlT
        sta [Ptr]
        jsr DrawView
        bra .o
.no:    stz LastOk
.o:     lda TlLen
        jmp Next

TlX:      .dw 0
TlY:      .dw 0
TlN:      .dw 0
TlT:      .dw 0
TlLen:    .dw 0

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

; EXT 60 FIRE sprite min max xvar yvar who range from aim (20 bytes): Fire Missile, as Windows (U6GameWindow.Wind.cs):
; the missile flies from who (the Avatar, a member, a character) - or from this object (from 1: ownev.s SelfRec, a cannon) -
; straight one way, at most range squares: toward the square in xvar, yvar (aim 0: from where it starts; aim 1: from the
; party - the way Ask For Direction chose). The first one in its path is hurt (min..max); a tile that Blocks Missiles or
; something solid stops it (floor.s ShotLine, as a trap's shot - b852).
XtFire:
        iny
        lda [TalkPtr],y
        sta MSprite
        iny
        iny
        lda [TalkPtr],y
        sta FzMin
        iny
        iny
        lda [TalkPtr],y
        sta FzMax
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
        sty FmY
        jsr ReadWho
        ldy FmY
        iny
        iny
        iny
        iny
        iny
        lda [TalkPtr],y         ; range (squares)
        sta FzK
        iny
        iny
        lda [TalkPtr],y
        and #$00FF
        sta FmFrom
        iny
        lda [TalkPtr],y
        and #$00FF
        sta FmAim
        lda FmFrom              ; from this object
        beq .who
        lda SelfRec+2
        bne .self
        brl .done
.self:  sta ItemPtr+2
        lda SelfRec
        sta ItemPtr
        lda [ItemPtr]
        sta FmFrom0
        ldy #2
        lda [ItemPtr],y
        sta FmFrom0+2
        bra .start
.who:   jsr WhoRec
        bcc .from
        lda #AvRec              ; no one there: from the Avatar
        sta WP
        lda MyBank
        sta WP+2
.from:  lda [WP]
        sta FmFrom0
        ldy #2
        lda [WP],y
        sta FmFrom0+2
.start: lda FmFrom0             ; the way: from the start, or from the party (aim 1)
        ldx FmFrom0+2
        ldy FmAim
        beq .base
        lda PX
        ldx PY
.base:  sta FmBX
        stx FmBY
        lda FmTo
        sec
        sbc FmBX
        jsr FmSign
        sta FzDX
        lda FmTo+2
        sec
        sbc FmBY
        jsr FmSign
        sta FzDY
        ora FzDX
        bne .go
        brl .done
.go:    lda FmFrom0
        sta FzEX
        lda FmFrom0+2
        sta FzEY
        lda ItemPtr
        sta FzSvL
        lda ItemPtr+2
        sta FzSvL+2
        jsr ShotLine            ; (floor.s) FzWho, FzEX, FzEY
        lda #0
        rol a
        sta FmHit
        lda FzEX
        sta FmTo
        lda FzEY
        sta FmTo+2
        lda #FmFrom0
        sta AtkP
        lda #FmTo
        sta DefP
        lda MyBank
        sta AtkP+2
        sta DefP+2
        jsr Fly                 ; (missile.s)
        lda #$FFFF
        sta MSprite
        lda FmHit
        beq .done
        jsr HarmWho             ; (floor.s: FzMin..FzMax to FzWho - told, killed, as a trap's shot)
.done:  jsr DrawView
        lda #20
        jmp Next

; A = a difference: -1, 0 or 1.
FmSign:
        cmp #0
        beq .z
        bmi .m
        lda #1
        rts
.m:     lda #$FFFF
.z:     rts

FmY:      .dw 0
FmFrom:   .dw 0
FmAim:    .dw 0
FmFrom0:  .dw 0, 0
FmBX:     .dw 0
FmBY:     .dw 0
FmHit:    .dw 0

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
.no:    ldx FmCX                ; a Character Kit creature's body there: its leader (creature.s - b1172)
        ldy FmCY
        jsr KcBodyAt
        bcc .no2
        lda KcHit
        sta DefP
        lda KcHit+2
        sta DefP+2
        sec
        rts
.no2:   clc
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
