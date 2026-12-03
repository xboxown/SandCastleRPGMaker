; Sandcastle RPG Maker - Apple IIgs player: pets, as the Windows Ultima 6 engine (U6GameWindow.Pets.cs - Serpent Isle's
; and Ultima 8's): a creature that follows the Avatar without joining the party (its behaviour 3, combat.s calls PetFollow),
; talked to for orders. Through ACT (acts.s):
;  9 Call Character (a: 1 it follows after): from off the screen it is put at the view's edge on its side, then it walks
;    up to the Avatar.
; 10 Order On A Target (a: 0 attack, 1 fetch, 2 go to; c: the prompt's name): the verb cursor - the player picks someone
;    or something (Esc: no order) - it goes there and attacks it (blows till it is dead), takes it, or just goes.
; 11 / 12 Sniff And Lead to a character (a, b: its map and place) / to the nearest thing named a: it follows the scent,
;    the player walking the Avatar behind it (the arrows still work while the event waits); when the Avatar is more than
;    c's low byte cells behind it stops and shows its Sniffing look (the 4 words after the ACT: south, north, east, west)
;    till the Avatar catches up - as Windows does; it ends there, when the scent is lost, or after c's high byte seconds.

VERB_ORDER = 11
PET_FOLLOW = 3                  ; C_BEHAV: follows the Avatar

; combat.s's calm turn, behaviour 3: CP keeps near the Avatar (two cells). Carry set if it moved.
PetFollow:
        lda [CP]
        sec
        sbc PX
        jsr AbsX
        sta T5
        ldy #2
        lda [CP],y
        sec
        sbc PY
        jsr AbsY
        cmp T5
        bcs .m
        lda T5
.m:     cmp #3
        bcc .no
        jmp StepToward
.no:    clc
        rts

; ---- Call Character ----
AcCall:
        jsr WPIsAvatar
        bcc .c
        rts
.c:     jsr WPInParty
        bcc .c2
        rts
.c2:    jsr AcWhere
        ldx AcX
        ldy AcY
        jsr CellOnScreen
        bcs .walk
        lda AcX                 ; off the screen: at the view's edge, on its side
        sec
        sbc PX
        jsr ShortX
        jsr Sign
        sta T4
        lda AcY
        sec
        sbc PY
        jsr ShortY
        jsr Sign
        sta T5
        ora T4
        bne .e
        lda #1
        sta T4
.e:     lda HalfC
        jsr .times4
        clc
        adc PX
        sta AcNX
        lda T5
        sta T4
        lda HalfR
        jsr .times4
        clc
        adc PY
        tay
        ldx AcNX
        jsr WrapXY
        txa
        sta [WP]
        tya
        ldy #2
        sta [WP],y
.walk:  lda PX
        sta AcA
        lda PY
        sta AcB
        jsr AcBeside
        lda AcA0
        beq .o
        ldy #C_BEHAV            ; it follows from now on
        lda #PET_FOLLOW
        sta [WP],y
.o:     rts
; A x T4 (T4 -1, 0 or 1)
.times4: ldx T4
        beq .z
        cpx #1
        beq .r
        eor #$FFFF
        inc a
.r:     rts
.z:     lda #0
        rts

; ---- Order On A Target ----
AcOrder:
        jsr WPIsAvatar
        bcc .c
        rts
.c:     lda WP                  ; (WP: the pet, kept)
        sta PtP
        lda WP+2
        sta PtP+2
        lda AcC                 ; its prompt
        cmp #$FFFF
        beq .np
        asl a
        asl a
        tax
        lda >NameTab,x
        sta TP
        lda >NameTab+2,x
        sta TP+2
        lda TxtColor
        jsr SetColor
        jsr PrintWord
        jsr NewLine
.np:    lda PX                  ; the verb cursor, its own keys loop
        sta CurX
        lda PY
        sta CurY
        lda #VERB_ORDER
        sta Verb
        lda #$FFFF
        sta MoveIdx
        lda #4
        sta Mode
        stz PtPicked
        jsr DrawView
.l:     pha
        pea $0028               ; key down, auto-key
        pea #bank(EvRec)
        pea #EvRec
        tool $0A06              ; GetNextEvent
        pla
        beq .l
        lda EvMsg
        and #$007F
        sta Key
        cmp #$09                ; (no grid)
        beq .l
        jsr CursorKey           ; arrows, Enter / Space (PickCell -> OrderPicked), Esc
        lda Mode
        cmp #4
        beq .l
        lda PtP
        sta WP
        lda PtP+2
        sta WP+2
        lda PtPicked
        bne .go
        rts
.go:    lda PtX
        sta AcA
        lda PtY
        sta AcB
        lda AcA0                ; the order
        beq .atk
        cmp #1
        beq .fetch
        jmp AcBeside            ; go to
.fetch: jmp AcPickup
.atk:   lda PtKind              ; attack: a character
        cmp #2
        beq .a2
        cmp #3                  ; a thing (b747, list item 40): up to it, blows till it breaks (ext.s AoAttack)
        bne .a0
        lda PtC
        sta ItemPtr
        lda PtC+2
        sta ItemPtr+2
        ldy #8                  ; its name
        lda [ItemPtr],y
        sta AoName
        lda PtX
        sta AoX
        sta AcA
        lda PtY
        sta AoY
        sta AcB
        jsr AoAttack
        jmp DrawView
.a0:    rts
.a2:    jsr AcBeside
        lda #20
        sta PtBlows
.b:     lda PtP                 ; the pet strikes it
        sta AtkP
        lda PtP+2
        sta AtkP+2
        lda PtC
        sta DefP
        lda PtC+2
        sta DefP+2
        ldy #C_FLAGS
        lda [DefP],y
        and #4
        bne .o
        jsr Strike
        jsr DrawView
        lda #20
        jsr DoorWait
        dec PtBlows
        bne .b
.o:     lda PtP
        sta WP
        lda PtP+2
        sta WP+2
        rts

; PickCell, the order's verb: what is on the cursor's cell kept (Kind, ItemPtr), the loop ends (Mode 0).
OrderPicked:
        lda CurX
        sta PtX
        lda CurY
        sta PtY
        jsr WhatIsThere
        lda Kind
        sta PtKind
        lda ItemPtr
        sta PtC
        lda ItemPtr+2
        sta PtC+2
        lda #1
        sta PtPicked
        stz Mode
        rts

; ---- Sniff And Lead ----
; To a character: AcA, AcB its map and place (on this map).
AcSniffChr:
        lda AcA
        cmp CurMap
        bne .lost
        lda AcB
        cmp ChrCount
        bcs .lost
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc ChrPtr
        sta PtC
        lda ChrPtr+2
        adc #0
        sta PtC+2
        stz PtKind
        bra Lead
.lost:  rts
; To the nearest thing named AcA on this map (lying about, not carried).
AcSniffObj:
        lda AcA
        sta PtName
        lda #1
        sta PtKind
Lead:
        jsr WPIsAvatar
        bcc .fb2
        brl .o
.fb2:
        lda WP
        sta PtP
        lda WP+2
        sta PtP+2
        ldy #C_BEHAV            ; (not following while it leads)
        lda [WP],y
        sta PtBeh
        lda #0
        sta [WP],y
        lda AcC                 ; it waits when the Avatar is this many cells behind (at least 2)
        and #$00FF
        cmp #2
        bcs .wc
        lda #2
.wc:    sta PtWaitC
        lda AcC                 ; it gives up after so many seconds (at least 5): ticks
        xba
        and #$00FF
        cmp #5
        bcs .gs
        lda #5
.gs:    sta T4
        asl a                   ; x 60
        asl a
        sec
        sbc T4                  ; x 3
        asl a
        asl a                   ; x 12
        sta T4
        asl a
        asl a                   ; x 48
        clc
        adc T4                  ; x 60
        sta PtGive
        ldy #12                 ; its sniffing look, each facing ($FFFF: none)
        ldx #0
.sl:    lda [TalkPtr],y
        sta PtSniff,x
        iny
        iny
        inx
        inx
        cpx #8
        bcc .sl
        stz PtWait
        jsr PtTick
        sta PtT0
        sta PtThink
.l:     jsr AnimRun             ; the world's pictures go on
        jsr PtKeys              ; the player walks the Avatar meanwhile
        jsr PtTick
        sec
        sbc PtT0
        cmp PtGive
        bcc .fb5
        brl .end                ; given up
.fb5:   jsr PtTick
        sec
        sbc PtThink
        bmi .l
        jsr PtTick              ; a think each quarter second
        clc
        adc #15
        sta PtThink
        jsr Scent               ; GX, GY: where the scent is now
        bcs .fb3
        brl .end                ; the scent went cold
.fb3:
        lda PtP
        sta WP
        lda PtP+2
        sta WP+2
        jsr AcWhere
        lda AcX
        sec
        sbc GX
        jsr AbsX
        sta T4
        lda AcY
        sec
        sbc GY
        jsr AbsY
        cmp T4
        bcs .m
        lda T4
.m:     cmp #2
        bcs .fb6
        brl .end                ; there
.fb6:   lda AcX                 ; the Avatar fallen behind: it stops, sniffs and waits (U6GameWindow.Pets.cs)
        sec
        sbc PX
        jsr AbsX
        sta T4
        lda AcY
        sec
        sbc PY
        jsr AbsY
        cmp T4
        bcs .m2
        lda T4
.m2:    cmp PtWaitC
        beq .near
        bcc .near
        lda PtWait
        bne .l2
        lda #1
        sta PtWait
        ldy #8                  ; its sniffing look, the way it faces
        lda [WP],y
        and #3
        asl a
        tax
        lda PtSniff,x
        cmp #$FFFF
        beq .l2
        sta PoseSpr
        lda WP
        sta PoseRec
        lda WP+2
        sta PoseRec+2
        jsr DrawView
.l2:    brl .l
.near:  lda PtWait              ; on again
        beq .go
        stz PtWait
        jsr PtUnpose
.go:    jsr AcStep
        jsr DrawView
        brl .l
.end:   jsr PtUnpose
        lda PtP
        sta WP
        lda PtP+2
        sta WP+2
        ldy #C_BEHAV
        lda PtBeh
        sta [WP],y
        ldy #8                  ; it faces the scent
.o:     rts

; Its own look again (not sniffing).
PtUnpose:
        lda PoseRec
        cmp PtP
        bne .r
        lda PoseRec+2
        cmp PtP+2
        bne .r
        stz PoseRec+2
        stz PoseRec
        jsr DrawView
.r:     rts

; A = the tick now.
PtTick:
        pha
        pha
        tool $2503              ; GetTick
        pla
        sta PtT
        pla
        lda PtT
        rts

; An arrow pressed while it leads: the Avatar a step that way (not under Cinema Mode / Forbid Controls).
PtKeys:
        pha
        pea $0028               ; key down, auto-key
        pea #bank(EvRec)
        pea #EvRec
        tool $0A06              ; GetNextEvent
        pla
        beq .r
        lda EvRec
        cmp #3
        bcc .r
        lda EvMsg
        and #$007F
        jsr ArrowDelta
        bcc .r
        pha
        jsr NoControls
        pla
        bcs .r
        jsr StepOrDrive
.r:     rts

; Where the scent leads now (GX, GY); carry clear: nowhere.
Scent:
        lda PtKind
        bne .obj
        lda PtC
        sta Src
        lda PtC+2
        sta Src+2
        ldy #C_FLAGS            ; a character: alive
        lda [Src],y
        and #4
        beq .fb4
        brl .no
.fb4:
        lda [Src]
        sta GX
        ldy #2
        lda [Src],y
        sta GY
        sec
        rts
.obj:   lda PtP                 ; the nearest thing of that name lying on this map
        sta WP
        lda PtP+2
        sta WP+2
        jsr AcWhere
        lda #$FFFF
        sta PtBest
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta AcLeft
.l:     lda AcLeft
        beq .d
        ldy #8
        lda [ItemPtr],y
        cmp PtName
        bne .n
        ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        lda [ItemPtr]
        sec
        sbc AcX
        jsr AbsX
        sta T4
        ldy #2
        lda [ItemPtr],y
        sec
        sbc AcY
        jsr AbsY
        clc
        adc T4
        cmp PtBest
        bcs .n
        sta PtBest
        lda [ItemPtr]
        sta GX
        ldy #2
        lda [ItemPtr],y
        sta GY
.n:     lda #16
        jsr NextItem
        dec AcLeft
        bra .l
.d:     lda PtBest
        cmp #$FFFF
        beq .no
        sec
        rts
.no:    clc
        rts

AcA0:     .dw 0                 ; (AcA as it came: the order / follows)
PtP:      .dd 0
PtC:      .dd 0
PtPicked: .dw 0
PtX:      .dw 0
PtY:      .dw 0
PtKind:   .dw 0
PtBlows:  .dw 0
PtName:   .dw 0
PtBeh:    .dw 0
PtBest:   .dw 0
PtWaitC:  .dw 0
PtGive:   .dw 0
PtT0:     .dw 0
PtThink:  .dw 0
PtWait:   .dw 0
PtT:      .dw 0
PtSniff:  .dw 0,0,0,0
