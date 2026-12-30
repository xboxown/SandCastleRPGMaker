; Sandcastle RPG Maker - Apple IIgs player: liquid containers (buckets, bottles), as the Windows Ultima 6 engine
; (U6GameWindow.Consumables.cs - Exult's bucket.uc). Use it, "On what?", the cursor:
;  the Avatar - drunk ("Ahhh, how refreshing.", the liquid's effects; "No, thank thee." if it can't be drunk);
;  someone who gives a liquid (a cow) - milked into it if empty and it holds that;
;  anyone else - doused and woken ("Hey, stop that!"), the spill left at their feet;
;  a source (a well, a trough) - filled ("You fill {0}.");  a lit light - put out, if the liquid puts out fires;
;  anywhere else - emptied ("You empty {0}."), the spill left there.
; What a container holds is its look: each liquid it can hold has a look of its own (the editor makes copies where two
; would be the same), so it is saved with the objects. Used up when poured out (if set): gone.
; Special kind 11: empty sprite, icon; pour sound, fill sound; used up (1); the spill (name, sprite, icon, flags,
; other); how many liquids (1), each: liquid (1), sprite, icon - 5 bytes.
; GAME.DAT (after the money): u16 liquids, each name, flags (1 puts out fires, 2 can't be drunk), spell ($FFFF none);
; u16 sources, each object name, liquid; u16 givers, each character name, liquid, milking sound, bark (a name; $FFFF none).
; b750 (list item 41): poured from one container into another (a thing on the map: "You pour {0} into {1}."); milking
; as milking.uc - "Hold still..." (3 in 10), "You milk {0}...", its sound three times, "That's a good girl!", its bark,
; and 1 in 3 a party member "Don't we have a quest?" (Ultima 6 has no barks: all in the text area).

SP_LIQUID  = 11
VERB_POUR  = 12

W_LQEMPTY   = 104
W_LQFULL    = 105
W_LQDRUNK   = 106
W_LQNOTHANKS = 107
W_LQSTOP    = 108
W_LQFILL    = 109
W_LQDOUSE   = 110
W_LQSPILT   = 111
W_LQCANT    = 112
W_LQPOUR    = 122
W_HOLDSTILL = 123
W_GOODGIRL  = 124
W_AQUEST    = 125
W_YOUMILK   = 126

ParseLiquids:
        lda [Ptr]               ; the liquids: 6 bytes each
        sta LqN
        lda #2
        jsr AddPtr
        lda LqN
        asl a
        sta T4
        asl a
        clc
        adc T4
        sta T4
        ldy #0
.a:     cpy T4
        bcs .ad
        lda [Ptr],y
        sta LqLiq,y
        iny
        iny
        bra .a
.ad:    lda T4
        jsr AddPtr
        lda [Ptr]               ; the sources: 4 bytes each
        sta LqN+2
        lda #2
        jsr AddPtr
        lda LqN+2
        asl a
        asl a
        sta T4
        ldy #0
.b:     cpy T4
        bcs .bd
        lda [Ptr],y
        sta LqSrc,y
        iny
        iny
        bra .b
.bd:    lda T4
        jsr AddPtr
        lda [Ptr]               ; the givers: 8 bytes each
        sta LqN+4
        lda #2
        jsr AddPtr
        lda LqN+4
        asl a
        asl a
        asl a
        sta T4
        ldy #0
.c:     cpy T4
        bcs .cd
        lda [Ptr],y
        sta LqGiv,y
        iny
        iny
        bra .c
.cd:    lda T4
        jsr AddPtr
        jmp ParseBreak          ; (break.s)

; Use on a liquid container at ItemPtr: "On what?" and the cursor.
LiquidPicked:
        lda ItemPtr
        sta LqRec
        lda ItemPtr+2
        sta LqRec+2
        lda PenX
        clc
        adc SpaceW
        sta PenX
        lda #W_ONWHAT
        jsr PrintSaid
        lda #VERB_POUR
        sta Verb
        lda PX
        sta CurX
        lda PY
        sta CurY
        lda #4
        sta Mode
        jsr DrawView
        sec
        rts

; PickCell, the pour's verb: on what is on the cursor's cell.
PourOn:
        jsr WhatIsThere
        lda FmtName
        sta TP
        lda FmtName+2
        sta TP+2
        lda TxtColor
        jsr SetColor
        jsr PrintWord
        jsr NewLine
        jsr NextToCursor        ; within reach, else Out of range! (issues.odt 2026-12-29 - b1085)
        bcs .inr
        lda #10
        jsr Format
        jmp PromptLine
.inr:   lda Kind
        sta LqKind
        lda ItemPtr
        sta LqTgt
        lda ItemPtr+2
        sta LqTgt+2
        jsr LqSelf              ; ItemPtr = the container, SpRec its record, LqHas what it holds (0 nothing)
        lda LqKind
        cmp #1
        bne .k2
        jmp LqDrink
.k2:    cmp #2
        bne .k3
        jmp LqOnChar
.k3:    cmp #3
        bne .floor
        jsr LqOnThing
        bcc .floor
        rts
.floor: lda LqHas               ; the floor: spilt
        bne .sp
        jmp LqSayEmpty
.sp:    lda CurX
        sta LqX
        lda CurY
        sta LqY
        jsr LqPour
        lda #W_LQSPILT
        jmp LqSayName

; ItemPtr = LqRec, its record, LqHas.
LqSelf:
        lda LqRec
        sta ItemPtr
        lda LqRec+2
        sta ItemPtr+2
        jsr IsSpecial
        stz LqHas
        ldy #4
        lda [ItemPtr],y
        sta T4
        lda SpRec+20
        and #$00FF
        sta T5
        ldx #0
.l:     lda T5
        beq .o
        lda SpRec+22,x
        cmp T4
        beq .y
        inx
        inx
        inx
        inx
        inx
        dec T5
        bra .l
.y:     lda SpRec+21,x
        and #$00FF
        inc a
        sta LqHas
.o:     rts

; A = a liquid + 1 (0 empty): the container's look so.
LqSet:
        sta T4
        cmp #0
        bne .full
        lda SpRec+1
        ldx SpRec+3
        bra .put
.full:  lda SpRec+20
        and #$00FF
        sta T5
        ldx #0
.l:     lda T5
        beq .o
        lda SpRec+21,x
        and #$00FF
        inc a
        cmp T4
        beq .y
        inx
        inx
        inx
        inx
        inx
        dec T5
        bra .l
.y:     lda SpRec+24,x
        pha
        lda SpRec+22,x
        plx
.put:   ldy #4
        sta [ItemPtr],y
        txa
        ldy #12
        sta [ItemPtr],y
        lda T4
        sta LqHas
        jsr RefreshInventory
.o:     rts

; Poured out at LqX, LqY: the sound, empty (or gone), the spill there.
LqPour:
        lda SpRec+5
        cmp #$FFFF
        beq .q
        ldx #255
        jsr PlaySound
.q:     lda #0
        jsr LqSet
        lda SpRec+9
        and #$00FF
        beq .sp
        ldy #6                  ; used up: gone
        lda [ItemPtr],y
        ora #32
        sta [ItemPtr],y
        jsr RefreshInventory
.sp:    lda SpRec+10             ; the spill
        cmp #$FFFF
        beq .o
        lda ObjPtr
        sta Src
        lda ObjPtr+2
        sta Src+2
        lda ObjCount
        sta T5
.l:     lda T5
        beq .o
        ldy #6
        lda [Src],y
        and #32
        beq .n
        ldy #8
        lda [Src],y
        cmp #$FFFF
        bne .n
        lda LqX
        sta [Src]
        ldy #2
        lda LqY
        sta [Src],y
        ldy #4
        lda SpRec+12
        sta [Src],y
        ldy #6
        lda SpRec+16
        and #$0FFF-64-32
        ora CurBits
        sta [Src],y
        ldy #8
        lda SpRec+10
        sta [Src],y
        ldy #10
        lda SpRec+18
        sta [Src],y
        ldy #12
        lda SpRec+14
        sta [Src],y
        ldy #14
        lda #$FFFF
        sta [Src],y
        rts
.n:     clc
        lda Src
        adc #16
        sta Src
        lda Src+2
        adc #0
        sta Src+2
        dec T5
        bra .l
.o:     rts

; A = a liquid + 1: carry set if the container holds it.
LqCanHold:
        sta T4
        lda SpRec+20
        and #$00FF
        sta T5
        ldx #0
.l:     lda T5
        beq .no
        lda SpRec+21,x
        and #$00FF
        inc a
        cmp T4
        beq .y
        inx
        inx
        inx
        inx
        inx
        dec T5
        bra .l
.y:     sec
        rts
.no:    clc
        rts

; A = a liquid + 1: filled with it (if empty and it holds it) - "You fill {0}.". Carry set.
LqFill:
        sta LqNew
        lda LqHas
        beq .e
        lda #W_LQFULL
        jsr LqSayName
        sec
        rts
.e:     lda LqNew
        jsr LqCanHold
        bcs .ok
        lda LqNew
        jsr LqCantWho
        lda #W_LQCANT
        jsr LqSayName
        stz UseWho
        sec
        rts
.ok:    lda SpRec+5+2           ; the fill sound
        cmp #$FFFF
        beq .q
        ldx #255
        jsr PlaySound
.q:     lda LqNew
        jsr LqSet
        lda #W_LQFILL
        jsr LqSayName
        sec
        rts

; The Avatar drinks it.
LqDrink:
        lda LqHas
        bne .h
        jmp LqSayEmpty
.h:     dec a
        asl a
        sta T4
        asl a
        clc
        adc T4
        tax                     ; x 6
        lda LqLiq+2,x
        and #2
        beq .d
        lda #W_LQNOTHANKS
        jmp LqSay
.d:     lda LqLiq+4,x
        sta LqSpell
        lda #0
        jsr LqSet
        lda #W_LQDRUNK
        jsr PrintSaid
        lda LqSpell             ; its effects, on the Avatar
        cmp #$FFFF
        beq .o
        jsr SpellAt
        ldy #0
.cp:    lda [ItemPtr],y
        sta SpBuf,y
        iny
        iny
        cpy #64
        bcc .cp
        jsr AvatarWP
        jsr ApplySpell
.o:     jmp PromptLine

; On a character (LqTgt): a giver fills it, anyone else is doused.
LqOnChar:
        jsr LqWP
        ldy #C_NAME
        lda [WP],y
        ldx #4
        jsr LqLookup
        bcc .douse
        jmp LqMilk
.douse: lda LqHas
        bne .h
        jmp LqSayEmpty
.h:     ldy #C_FLAGS            ; awake
        lda [WP],y
        and #$FFEF
        sta [WP],y
        lda [WP]
        sta LqX
        ldy #2
        lda [WP],y
        sta LqY
        jsr LqPour
        lda #W_LQSTOP
        jmp LqSay

; On a thing (LqTgt): another container - poured between them; a source fills it, a lit light is put out. Carry clear:
; none of them (spilt there).
LqOnThing:
        jsr LqToCont
        bcc .nc
        rts
.nc:    jsr LqWP
        ldy #8
        lda [WP],y
        ldx #2
        jsr LqLookup
        bcc .keg
        jmp LqFill
.keg:   lda WP                  ; a burning fuse (keg.s): put out, if the liquid puts out fires
        sta ItemPtr
        lda WP+2
        sta ItemPtr+2
        jsr KegFind
        php
        jsr LqSelf
        plp
        bcc .light
        lda LqHas
        bne .kh
        jsr LqSayEmpty
        sec
        rts
.kh:    dec a
        asl a
        sta T4
        asl a
        clc
        adc T4
        tax
        lda LqLiq+2,x
        and #1
        bne .kd
        clc                     ; (it doesn't put out fires: spilt there)
        rts
.kd:    jsr KegDouse
        jsr LqSelf
        lda SpRec+10            ; (no spill on it)
        pha
        lda #$FFFF
        sta SpRec+10
        jsr LqPour
        pla
        sta SpRec+10
        ldy #8
        lda [WP],y
        jsr NameNumber
        lda #W_KEGDOUSE
        jsr Format
        jsr DrawView
        jsr PromptLine
        sec
        rts
.light: ldy #10
        lda [WP],y
        jsr IsLight
        bcc .no
        ldy #10
        lda [WP],y
        and #$0100
        beq .no
        lda LqHas
        bne .h
        jsr LqSayEmpty
        sec
        rts
.h:     dec a
        asl a
        sta T4
        asl a
        clc
        adc T4
        tax
        lda LqLiq+2,x
        and #1
        beq .no
        ldy #10
        lda [WP],y
        and #$FEFF
        sta [WP],y
        lda [WP]
        sta LqX
        ldy #2
        lda [WP],y
        sta LqY
        lda SpRec+10             ; (no spill on a fire)
        pha
        lda #$FFFF
        sta SpRec+10
        jsr LqPour
        pla
        sta SpRec+10
        ldy #8
        lda [WP],y
        jsr NameNumber
        lda #W_LQDOUSE
        jsr Format
        jsr DrawView
        jsr PromptLine
        sec
        rts
.no:    clc
        rts

; ---- Pouring (U6GameWindow.Consumables.cs PourBetween): the full one into the empty one. Carry set if LqTgt is a
; liquid container (done); clear, ItemPtr / SpRec / LqHas the used one's again.
LqToCont:
        lda LqTgt
        cmp LqRec
        bne .d
        lda LqTgt+2
        cmp LqRec+2
        beq .no                 ; itself: the floor under it
.d:     lda LqTgt
        sta ItemPtr
        lda LqTgt+2
        sta ItemPtr+2
        jsr IsSpecial
        bcc .no
        cmp #SP_LIQUID
        beq .yes
.no:    jsr LqSelf
        clc
        rts
.yes:   jsr LqHasNow            ; what the other holds
        lda LqHas
        sta LqThem
        jsr LqSelf
        lda LqHas
        ora LqThem
        bne .some
        jsr LqSayEmpty          ; both empty
        sec
        rts
.some:  lda LqHas
        beq .theirs
        lda LqThem
        beq .mine
        lda LqTgt               ; both full: "The {other} is full."
        sta ItemPtr
        lda LqTgt+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        lda #W_LQFULL
        jsr Format
        jsr DrawView
        jsr PromptLine
        sec
        rts
.mine:  lda LqHas               ; from this one into the other
        sta LqL
        lda LqRec
        sta LqFrom
        lda LqRec+2
        sta LqFrom+2
        lda LqTgt
        sta LqInto
        lda LqTgt+2
        sta LqInto+2
        bra .pour
.theirs: lda LqThem             ; from the other into this one
        sta LqL
        lda LqTgt
        sta LqFrom
        lda LqTgt+2
        sta LqFrom+2
        lda LqRec
        sta LqInto
        lda LqRec+2
        sta LqInto+2
.pour:  lda LqInto              ; the empty one: can it hold it?
        sta ItemPtr
        lda LqInto+2
        sta ItemPtr+2
        jsr IsSpecial
        lda LqL
        jsr LqCanHold
        bcs .can
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        lda LqL
        jsr LqCantWho
        lda #W_LQCANT
        jsr Format
        stz UseWho
        jsr DrawView
        jsr PromptLine
        sec
        rts
.can:   lda SpRec+5+2           ; its fill sound
        cmp #$FFFF
        beq .f
        ldx #255
        jsr PlaySound
.f:     lda LqL
        jsr LqSet
        lda LqFrom              ; the full one: poured out (its sound; empty, or used up), no spill
        sta ItemPtr
        lda LqFrom+2
        sta ItemPtr+2
        jsr IsSpecial
        lda SpRec+10
        pha
        lda #$FFFF
        sta SpRec+10
        jsr LqPour
        pla
        sta SpRec+10
        lda LqInto              ; "You pour {from} into {into}."
        sta ItemPtr
        lda LqInto+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        lda FmtName
        sta WhoName
        lda FmtName+2
        sta WhoName+2
        lda LqFrom
        sta ItemPtr
        lda LqFrom+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        lda #1
        sta UseWho
        lda #W_LQPOUR
        jsr Format
        stz UseWho
        jsr DrawView
        jsr PromptLine
        sec
        rts

; LqHas = what the container at ItemPtr (SpRec its record) holds + 1 (0 nothing).
LqHasNow:
        stz LqHas
        ldy #4
        lda [ItemPtr],y
        sta T4
        lda SpRec+20
        and #$00FF
        sta T5
        ldx #0
.l:     lda T5
        beq .o
        lda SpRec+22,x
        cmp T4
        beq .y
        inx
        inx
        inx
        inx
        inx
        dec T5
        bra .l
.y:     lda SpRec+21,x
        and #$00FF
        inc a
        sta LqHas
.o:     rts

; ---- Milking (milking.uc milkCow): A = the liquid + 1, LqGv its giver's place, WP the animal. ----
LqMilk:
        sta LqNew
        lda LqHas
        beq .e
        lda #W_LQFULL
        jmp LqSayName
.e:     lda LqNew
        jsr LqCanHold
        bcs .ok
        lda LqNew
        jsr LqCantWho
        lda #W_LQCANT
        jsr LqSayName
        stz UseWho
        rts
.ok:    lda #10                 ; "Hold still..." 3 in 10
        jsr Random
        cmp #3
        bcs .m
        lda #W_HOLDSTILL
        jsr PrintSaid
.m:     ldy #C_NAME             ; "You milk {0}..."
        lda [WP],y
        jsr NameNumber
        lda #W_YOUMILK
        jsr Format
        jsr DrawView
        lda #3                  ; its sound, three times, 0.8 seconds apart
        sta LqBeat
.b:     ldy LqGv
        lda LqGiv+4,y
        cmp #$FFFF
        beq .w
        ldx #255
        jsr PlaySound
.w:     lda #48
        jsr DoorWait
        dec LqBeat
        bne .b
        jsr LqSelf              ; full
        lda LqNew
        jsr LqSet
        lda #W_GOODGIRL
        jsr PrintSaid
        ldy LqGv                ; its bark
        lda LqGiv+6,y
        cmp #$FFFF
        beq .q
        jsr NameNumber
        lda #W_ECHO
        jsr Format
.q:     lda PartyN              ; 1 in 3, a member: "Don't we have a quest?"
        beq .o
        lda #3
        jsr Random
        cmp #0
        bne .o
        lda PartyN
        jsr Random
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc #PartyTab
        sta WP
        lda MyBank
        sta WP+2
        ldy #C_FLAGS
        lda [WP],y
        and #4+32               ; (gone or knocked out: quiet)
        bne .o
        ldy #C_NAME
        lda [WP],y
        jsr NameNumber
        lda FmtName
        sta WhoName
        lda FmtName+2
        sta WhoName+2
        lda #1
        sta UseWho
        lda #W_AQUEST
        jsr Format
        stz UseWho
.o:     jsr DrawView
        jmp PromptLine

; A = a name, X = 2 the sources / 4 the givers: carry set, A = its liquid + 1.
LqLookup:
        sta T4
        lda LqN,x
        sta T5
        ldy #0
        cpx #2
        bne .g
.l:     lda T5
        beq .no
        lda LqSrc,y
        cmp T4
        beq .ys
        iny
        iny
        iny
        iny
        dec T5
        bra .l
.ys:    lda LqSrc+2,y
        inc a
        sec
        rts
.g:     lda T5
        beq .no
        lda LqGiv,y
        cmp T4
        beq .yg
        tya
        clc
        adc #8
        tay
        dec T5
        bra .g
.yg:    sty LqGv                ; (its sound and bark: LqGiv+4, +6)
        lda LqGiv+2,y
        inc a
        sec
        rts
.no:    clc
        rts

; WP = the target.
LqWP:
        lda LqTgt
        sta WP
        lda LqTgt+2
        sta WP+2
        rts

LqSayEmpty:
        lda #W_LQEMPTY
; A = a word with {0} = the container's name: said, the prompt.
; A = a liquid + 1: {1} its name (b1130 - Windows' "\"jug\" can't hold water."); UseWho cleared after the words
LqCantWho:
        dec a
        pha
        asl a
        clc
        adc 1,s
        asl a
        tax
        pla
        lda LqLiq,x
        asl a
        asl a
        tax
        lda >NameTab,x
        sta WhoName
        lda >NameTab+2,x
        sta WhoName+2
        lda #1
        sta UseWho
        rts
LqSayName:
        pha
        lda LqRec               ; (ItemPtr may have moved: RefreshInventory)
        sta ItemPtr
        lda LqRec+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        pla
        jsr Format
        jsr DrawView
        jmp PromptLine
; A = a word: said, the prompt.
LqSay:
        jsr PrintSaid
        jsr DrawView
        jmp PromptLine

LqRec:    .dd 0
LqTgt:    .dd 0
LqKind:   .dw 0
LqHas:    .dw 0
LqNew:    .dw 0
LqX:      .dw 0
LqY:      .dw 0
LqSpell:  .dw 0
LqN:      .dw 0,0,0             ; liquids, sources, givers
LqLiq:    .ds 6*16
LqSrc:    .ds 4*16
LqGiv:    .ds 8*8
LqGv:     .dw 0
LqThem:   .dw 0
LqL:      .dw 0
LqFrom:   .dd 0
LqInto:   .dd 0
LqBeat:   .dw 0
