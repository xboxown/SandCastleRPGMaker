; Sandcastle RPG Maker - Apple IIgs player: breaking things, as the Windows Ultima 6 engine (U6GameWindow.ObjectCombat.cs
; StrikeThing, .Objects.cs StrikeObject, .Mechanisms.cs BreakObject - Exult's reduce_health): an object marked breakable
; (hit points, not "Cannot be destroyed", a door with no key and not magically locked) or a destructible container takes
; blows - the striker's Strength / 3: 1 + a roll of it, + 1; its Defense takes 1 + a roll of it off ("No damage."); not
; breakable: "No effect.". At 0 hit points: its destroyed sound, gone (a container's things fall out where it stood),
; "{0} breaks apart.". Attack on an object (combat.s AttackPicked) and the event command Attack Object (ext.s) strike.
; GAME.DAT (after the liquids): u16 kinds, each (name, hit points, defense, destroyed sound, flags 1 container) - 10 bytes.
; The blows so far: BrHp (saved) - up to 16 objects (object number, hit points left).

W_NOEFFECT = 113
W_NODAMAGE = 114
W_BREAKS   = 115

ParseBreak:
        lda [Ptr]
        cmp #33
        bcc .n
        lda #32
.n:     sta BrKN
        lda #2
        jsr AddPtr
        lda BrKN
        asl a
        sta T4
        asl a
        asl a
        clc
        adc T4                  ; x 10
        sta T4
        ldy #0
.l:     cpy T4
        bcs .d
        lda [Ptr],y
        sta BrKinds,y
        iny
        iny
        bra .l
.d:     lda T4
        jsr AddPtr
        jmp ParseSpellSys       ; (spellsys.s)

; ItemPtr = an object: carry set, BrK = its kind's place (x 10) if it can be broken.
BrKindOf:
        ldy #8
        lda [ItemPtr],y
        sta BrT
        ldx #0
        ldy BrKN
.l:     cpy #0
        beq .no
        lda BrKinds,x
        cmp BrT
        beq .y
        txa
        clc
        adc #10
        tax
        dey
        bra .l
.y:     stx BrK
        sec
        rts
.no:    clc
        rts

; A = the striker's Strength: the blow's damage (Windows StrikeThing: Strength / 3 > 0: 1 + a roll of it; + 1).
BlowOf:
        jsr Div3
        cmp #0
        beq .z
        jsr Random
        inc a
.z:     inc a
        rts
; A / 3
Div3:
        ldx #0
.l:     cmp #3
        bcc .d
        sec
        sbc #3
        inx
        bra .l
.d:     txa
        rts

; A blow of A at the object at ItemPtr: what happens written. Carry set: it broke.
BreakHit:                       ; (a piece of an Object Kit: the blow on its whole body - kit.s)
        sta KbDmg
        jsr KitBreakRedirect
        lda KbDmg
        jsr BreakHit0
        php
        jsr KitBreakAfter
        plp
        rts
KbDmg:  .dw 0
BreakHit0:
        sta BrDmg
        lda ItemPtr
        sta BrRec
        lda ItemPtr+2
        sta BrRec+2
        jsr IsSpecial           ; a powder keg struck: it goes off, if set so (keg.s)
        bcc .nk
        cmp #SP_KEG
        bne .nk
        lda SpRec+12
        and #2
        beq .nk
        jsr KegBoom
        clc
        rts
.nk:
        ldy #6
        lda [ItemPtr],y
        and #32+64+256          ; gone, carried, inside something
        bne .noeff
        jsr BrKindOf
        bcs .k
.noeff: lda #W_NOEFFECT
        bra .say
.k:     ldx BrK                 ; its defense
        lda BrKinds+4,x
        beq .d
        jsr Random
        inc a
        sta BrT
        lda BrDmg
        sec
        sbc BrT
        sta BrDmg
.d:     lda BrDmg
        beq .nod
        bpl .hit
.nod:   lda #W_NODAMAGE
.say:   pha
        jsr BrName
        pla
        jsr Format
        clc
        rts
.hit:   jsr IndexOf             ; its hit points so far
        sta BrIdx
        jsr BrSlot
        lda BrHp+2,x
        sec
        sbc BrDmg
        beq .broke
        bmi .broke
        sta BrHp+2,x
        clc
        rts
.broke: stz BrHp,x              ; its place free again
        ldx BrK
        lda BrKinds+6,x         ; the destroyed sound
        cmp #$FFFF
        beq .q
        ldx #255
        jsr PlaySound
.q:     lda #H_DESTROYED        ; Destroyed object (hist.s)
        jsr HistItem
        jsr BrName
        ldy #8                  ; its own By Destroy Item event (ownev.s T_DESTROYED - the user, 2026-12-10: a smashed mirror
        lda [ItemPtr],y         ; made in its place, as Windows FireObjectEvent)
        ldx #T_DESTROYED
        jsr ObjEvQueue
        jsr BrName              ; (ItemPtr again)
        lda [ItemPtr]           ; where it stood
        sta BrX
        ldy #2
        lda [ItemPtr],y
        sta BrY
        ldy #6
        lda [ItemPtr],y
        sta BrOld
        jsr WinBreak            ; a window that stays broken, glass that leaves its shards (window.s)
        bcc .gone
        ldy #6
        lda [ItemPtr],y
        and #1
        bne .said               ; (still in the way)
        lda BrOld
        and #1
        beq .said
        bra .free
.gone:  ldy #6                  ; gone
        lda [ItemPtr],y
        ora #32
        sta [ItemPtr],y
        and #1
        beq .ns
.free:
        ldx BrX                 ; no longer in the way (the cell map: verbs.s FreeCell)
        ldy BrY
        jsr OccAt
        sep #$20
        .a8
        lda [Ptr]
        and #$FE
        sta [Ptr]
        rep #$20
        .a16
.ns:    ldx BrK
        lda BrKinds+8,x
        and #1
        beq .said
        jsr BrSpill
.said:  lda #W_BREAKS
        jsr Format
        jsr DrawView
        sec
        rts

; FmtName = the struck thing's name.
BrName:
        lda BrRec
        sta ItemPtr
        lda BrRec+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        jmp NameNumber

; X = BrIdx's place in BrHp (a new one, full hit points, if it has none). Kept as the number + 1: 0 is free.
BrSlot:
        lda BrIdx
        inc a
        sta BrT
        ldx #0
.l:     lda BrHp,x
        cmp BrT
        beq .y
        inx
        inx
        inx
        inx
        cpx #64
        bcc .l
        ldx #0                  ; none: a free place (else the first)
.f:     lda BrHp,x
        beq .new
        inx
        inx
        inx
        inx
        cpx #64
        bcc .f
        ldx #0
.new:   lda BrT
        sta BrHp,x
        phx
        ldx BrK
        lda BrKinds+2,x
        plx
        sta BrHp+2,x
.y:     rts

; A broken container's things fall out where it stood.
BrSpill:
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta BrN
        beq .d
.l:     ldy #6
        lda [ItemPtr],y
        and #256+32
        cmp #256
        bne .n
        ldy #14
        lda [ItemPtr],y
        cmp BrIdx
        bne .n
        ldy #6
        lda [ItemPtr],y
        and #$FEFF              ; out
        sta [ItemPtr],y
        lda BrX
        sta [ItemPtr]
        ldy #2
        lda BrY
        sta [ItemPtr],y
.n:     lda #16
        jsr NextItem
        dec BrN
        bne .l
.d:     jmp BrName

; A blast's strike (keg.s): A = the harm, on ItemPtr - only if it can be broken (nothing said otherwise).
BreakQuiet:
        sta BrQ
        ldy #6
        lda [ItemPtr],y
        and #32+64+256
        bne .o
        jsr BrKindOf
        bcc .o
        lda BrQ
        jmp BreakHit
.o:     rts
BrQ:      .dw 0
BrOld:    .dw 0

; Attack picked an object (combat.s): within reach, the Avatar's blow (a turn).
AttackThing:
        lda AvRec+C_STR
        jsr BlowOf
        jsr BreakHit
        jsr DrawView
        jsr PromptLine
        lda #1
        sta TurnUsed
        rts

BrKN:     .dw 0
BrKinds:  .ds 320
BrT:      .dw 0
BrK:      .dw 0
BrDmg:    .dw 0
BrIdx:    .dw 0
BrRec:    .dw 0,0
BrX:      .dw 0
BrY:      .dw 0
BrN:      .dw 0
