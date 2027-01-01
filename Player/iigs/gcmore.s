; Sandcastle RPG Maker - Apple IIgs player: the rest of the Advanced If game conditions (b1114 - the parity clean-up), as the
; Windows Ultima 6 engine (U6GameWindow.Toughness.cs TestWorldCondition, .Conditions.cs): formula op 36 GAME, kinds 11-17.
;  11 In The Party   map, place, n: the Avatar / a member (anyone: at least n members besides the Avatar)
;  12 Character Is   map, place, what: 0 knocked out, 1 in combat, 2 dead, 3 controlled by the player, else ailment bits
;  13 Enemy Nearby   map, place, cells: a living foe of theirs (either way) within so many cells
;  14 Objects In An Area  map, place, name ($FFFF any), cells, lit only: pushes how many lie within (stacks counted whole)
;  15 Item Charges   map, place, name, charges a new one has, op, value: the first one they carry compared (none: false)
;  16 Weight On An Object  name, flat (1: flat or elevating - what is on its square rests on it; 0: nothing does), op, value
;     (tenths of a stone): any such object here whose weight compares so
;  17 It Has A Thing On It  name ($FFFF any): the event's own object's spots - else any holder on this map (spots.s)

; GcJump's 11-17 (hist.s)
GcInParty:
        jsr GcWord
        sta JMap
        jsr GcWord
        sta JIdx
        jsr GcWord
        sta GmN
        phy
        lda JMap
        cmp #$FFFE              ; anyone: at least n members (the Avatar not counted)
        bne .one
        lda GmN
        bne .n1
        inc a
.n1:    cmp PartyN
        beq .yes
        bcc .yes
        bra .no
.one:   jsr WhoRec
        bcs .no
        jsr WPInParty
        bcs .yes
.no:    ply
        jmp False
.yes:   ply
        jmp True

GcState:
        jsr GcWord
        sta JMap
        jsr GcWord
        sta JIdx
        jsr GcWord
        sta GmN
        phy
        jsr WhoRec
        bcs .no
        jsr WPIsAvatar
        bcc .chr
        lda GmN                 ; the Avatar
        bne .a1
        lda AvDown
        beq .no
        lda AvDead
        bne .no
        bra .yes
.a1:    cmp #1
        bne .a2
        lda CombatOn
        bne .yes
        bra .no
.a2:    cmp #2
        bne .a3
        lda AvDead
        bne .yes
        bra .no
.a3:    cmp #3
        beq .yes
        bra .ail
.chr:   lda GmN                 ; anyone else
        bne .c1
        ldy #C_FLAGS            ; knocked out (32), not dead
        lda [WP],y
        and #32+4
        cmp #32
        beq .yes
        bra .no
.c1:    cmp #1                  ; in combat: after the party (senses.s)
        bne .c2
        jsr GmAware
        bcs .yes
        bra .no
.c2:    cmp #2
        bne .c3
        ldy #C_FLAGS
        lda [WP],y
        and #4
        bne .yes
        bra .no
.c3:    cmp #3
        beq .no
.ail:   lda WP                  ; an ailment
        ldx WP+2
        jsr AilsOf
        and GmN
        bne .yes
.no:    ply
        jmp False
.yes:   ply
        jmp True

GcEnemy:
        jsr GcWord
        sta JMap
        jsr GcWord
        sta JIdx
        jsr GcWord
        bne .c
        inc a
.c:     sta GmN
        phy
        jsr WhoRec
        bcc .lf0
        brl .no
.lf0:
        jsr WPIsAvatar
        bcc .chr
        lda AvDead
        beq .lf1
        brl .no
.lf1:
        bra .party
.chr:   ldy #C_FLAGS
        lda [WP],y
        and #4
        beq .lf2
        brl .no
.lf2:
        jsr WPInParty           ; a member: the hostile ones near
        bcs .party
        ldy #C_FLAGS            ; hostile: the party near (the Avatar, the members)
        lda [WP],y
        and #2
        beq .calm
        lda [WP]
        sta GmX
        ldy #2
        lda [WP],y
        sta GmY
        lda PX
        ldx PY
        jsr GmNear
        bcc .lf3
        brl .yes
.lf3:
        stz GmK
.m:     lda GmK
        cmp PartyN
        bcs .no
        jsr MemberAt
        ldy #C_FLAGS
        lda [MP],y
        and #4
        bne .mn
        lda [MP]
        pha
        ldy #2
        lda [MP],y
        tax
        pla
        jsr GmNear
        bcs .yes
.mn:    inc GmK
        bra .m
.calm:  lda [WP]                ; calm: the hostile ones near it
        sta GmX
        ldy #2
        lda [WP],y
        sta GmY
        bra .foes
.party: lda [WP]
        sta GmX
        ldy #2
        lda [WP],y
        sta GmY
.foes:  lda ChrPtr              ; a living hostile character near
        sta CP
        lda ChrPtr+2
        sta CP+2
        lda ChrCount
        sta GmK
.f:     lda GmK
        beq .no
        ldy #C_FLAGS
        lda [CP],y
        and #4+2
        cmp #2
        bne .fn
        lda [CP]
        pha
        ldy #2
        lda [CP],y
        tax
        pla
        jsr GmNear
        bcs .yes
.fn:    jsr NextCP
        dec GmK
        bra .f
.no:    ply
        jmp False
.yes:   ply
        jmp True
; A, X = a square: carry set if within GmN of (GmX, GmY) - the larger of the two distances
GmNear: sec
        sbc GmX
        bpl .x
        eor #$FFFF
        inc a
.x:     cmp GmN
        beq .y
        bcs .no
.y:     txa
        sec
        sbc GmY
        bpl .y2
        eor #$FFFF
        inc a
.y2:    cmp GmN
        beq .ok
        bcs .no
.ok:    sec
        rts
.no:    clc
        rts
; carry set if the character at WP is after the party (SeTab - senses.s)
GmAware:
        lda WP
        sta CP
        lda WP+2
        sta CP+2
        jsr SeIdx
        bcs .no
        lda SeTab,x
        beq .no
        sec
        rts
.no:    clc
        rts

GcArea:
        jsr GcWord
        sta JMap
        jsr GcWord
        sta JIdx
        jsr GcWord
        sta GmNm
        jsr GcWord
        sta GmN
        jsr GcWord
        sta GmLit
        phy
        stz GmCnt
        jsr WhoRec
        bcs .d
        lda [WP]
        sta GmX
        ldy #2
        lda [WP],y
        sta GmY
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta GmK
.l:     lda GmK
        beq .d
        ldy #6                  ; on this map, not carried, gone or inside
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        lda GmNm
        cmp #$FFFF
        beq .any
        ldy #8
        cmp [ItemPtr],y
        bne .n
.any:   lda GmLit               ; lit ones only: a light (Other $F000) lit ($0100 - look.s)
        beq .al
        ldy #10
        lda [ItemPtr],y
        jsr IsLight
        bcc .n
        and #$0100
        beq .n
.al:    lda [ItemPtr]
        pha
        ldy #2
        lda [ItemPtr],y
        tax
        pla
        jsr GmNear
        bcc .n
        jsr IndexOf
        jsr QtyOf               ; a stack: all of it (qty.s)
        clc
        adc GmCnt
        sta GmCnt
.n:     lda #16
        jsr NextItem
        dec GmK
        bra .l
.d:     ply
        lda GmCnt
        jmp Push

GcCharges:
        jsr GcWord
        sta JMap
        jsr GcWord
        sta JIdx
        jsr GcWord
        sta GmNm
        jsr GcWord
        sta GmDef
        jsr GcWord
        sta GmOp
        jsr GcWord
        sta GmV
        phy
        jsr WhoRec
        bcs .none
        jsr WPIsAvatar          ; its owner code: $FFFF the Avatar, else the character's
        lda #$FFFF
        bcs .ow
        lda JMap
        cmp #$FFFF
        beq .ow
        jsr JOwner
.ow:    sta GmOwn
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        stz GmI
.l:     lda GmI
        cmp ObjCount
        bcs .none
        ldy #8
        lda [ItemPtr],y
        cmp GmNm
        bne .n
        jsr GmOwned
        bcc .n
        lda GmI
        ldx GmDef
        jsr ChargeGet           ; (items.s)
        jsr GmCmp
        bcc .none
        ply
        jmp True
.n:     lda #16
        jsr NextItem
        inc GmI
        bra .l
.none:  ply                     ; (none carried: false - as Windows)
        jmp False
; carry set if the thing at ItemPtr is carried by GmOwn - or inside what they carry (up to 4 bags deep). ItemPtr kept.
GmOwned:
        lda ItemPtr
        sta GmP
        lda ItemPtr+2
        sta GmP+2
        lda #5
        sta GmD
.u:     ldy #6
        lda [ItemPtr],y
        and #32
        bne .no
        lda [ItemPtr],y
        and #256
        beq .top
        dec GmD                 ; inside: its bag
        beq .no
        ldy #14
        lda [ItemPtr],y
        jsr ObjAt
        bra .u
.top:   lda [ItemPtr],y
        and #64
        beq .no
        ldy #14
        lda [ItemPtr],y
        cmp GmOwn
        bne .no
        jsr .back
        sec
        rts
.no:    jsr .back
        clc
        rts
.back:  lda GmP
        sta ItemPtr
        lda GmP+2
        sta ItemPtr+2
        rts

GcWeight:
        jsr GcWord
        sta GmNm
        jsr GcWord
        sta GmFlat
        jsr GcWord
        sta GmOp
        jsr GcWord
        sta GmV
        phy
        stz GmBest
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta GmK
.l:     lda GmK
        beq .d
        ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        ldy #8
        lda [ItemPtr],y
        cmp GmNm
        bne .n
        lda [ItemPtr]
        sta GmX
        ldy #2
        lda [ItemPtr],y
        sta GmY
        lda ItemPtr
        sta GmP
        lda ItemPtr+2
        sta GmP+2
        lda #0                  ; (not flat, not elevating: nothing rests on it - 0, as Windows)
        ldx GmFlat
        beq .w0
        jsr GmWeighCell
.w0:    jsr GmCmp
        bcc .k
        lda #1
        sta GmBest
.k:     lda GmP
        sta ItemPtr
        lda GmP+2
        sta ItemPtr+2
.n:     lda #16
        jsr NextItem
        dec GmK
        bra .l
.d:     ply
        lda GmBest
        beq .f
        jmp True
.f:     jmp False
; A = the weight on the square (GmX, GmY) of this map but the object at GmP itself: things lying there (stacks whole), who
; stands there (the Avatar, members, characters - their Body weight). In stones, as Windows' Weight.
GmWeighCell:
        stz GmW
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta GmJ
.l:     lda GmJ
        beq .c
        lda ItemPtr
        cmp GmP
        bne .t
        lda ItemPtr+2
        cmp GmP+2
        beq .n
.t:     ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        lda [ItemPtr]
        cmp GmX
        bne .n
        ldy #2
        lda [ItemPtr],y
        cmp GmY
        bne .n
        jsr GmThingWeight
        clc
        adc GmW
        sta GmW
.n:     lda #16
        jsr NextItem
        dec GmJ
        bra .l
.c:     lda PX                  ; who stands there
        cmp GmX
        bne .m
        lda PY
        cmp GmY
        bne .m
        lda #AvRec
        sta WP
        lda MyBank
        sta WP+2
        jsr GmBody
.m:     stz GmI
.ml:    lda GmI
        cmp PartyN
        bcs .ch
        jsr MemberAt
        lda [MP]
        cmp GmX
        bne .mn
        ldy #2
        lda [MP],y
        cmp GmY
        bne .mn
        lda MP
        sta WP
        lda MP+2
        sta WP+2
        jsr GmBody
.mn:    inc GmI
        bra .ml
.ch:    lda ChrPtr
        sta CP
        lda ChrPtr+2
        sta CP+2
        lda ChrCount
        sta GmI
.cl:    lda GmI
        beq .o
        ldy #C_FLAGS
        lda [CP],y
        and #4
        bne .cn
        lda [CP]
        cmp GmX
        bne .cn
        ldy #2
        lda [CP],y
        cmp GmY
        bne .cn
        lda CP
        sta WP
        lda CP+2
        sta WP+2
        jsr GmBody
.cn:    jsr NextCP
        dec GmI
        bra .cl
.o:     lda GmW
        rts
; the Body weight of WP (its name in the weights table - the editor puts characters' Body weights there, b1114): added
GmBody: ldy #C_NAME
        lda [WP],y
        jsr NameWt
        clc
        adc GmW
        sta GmW
        rts
; A = the weight of the thing at ItemPtr in tenths (a stack: all of it). ItemPtr kept.
GmThingWeight:
        ldy #8
        lda [ItemPtr],y
        jsr NameWt
        sta GmTW
        jsr IndexOf
        jsr QtyOf
        sta GmQ
        lda #0
.m:     ldx GmQ
        beq .d
        clc
        adc GmTW
        dec GmQ
        bra .m
.d:     rts
; A = a holder's number: carry set if a thing lies on one of its spots (its name GmNm, $FFFF any). ItemPtr not kept.
SpotHasThing:
        sta GmH
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta GmJ
.l:     lda GmJ
        beq .no
        ldy #6
        lda [ItemPtr],y
        and #256+32
        cmp #256
        bne .n
        ldy #14
        lda [ItemPtr],y
        cmp GmH
        bne .n
        ldy #2
        lda [ItemPtr],y
        cmp #SPOT_Y
        bne .n
        lda GmNm
        cmp #$FFFF
        beq .yes
        ldy #8
        cmp [ItemPtr],y
        beq .yes
.n:     lda #16
        jsr NextItem
        dec GmJ
        bra .l
.yes:   sec
        rts
.no:    clc
        rts

GcThingOn:
        jsr GcWord
        sta GmNm
        phy
        lda RunIsOwn            ; a thing's own event: that thing's spots (ownev.s SelfRec - as kit.s)
        beq .any
        lda SelfRec
        ora SelfRec+2
        beq .any
        lda SelfRec
        sta ItemPtr
        lda SelfRec+2
        sta ItemPtr+2
        jsr IndexOf
        jsr SpotHasThing
        bcs .yes
        bra .no
.any:   lda ObjPtr              ; else any holder on this map
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        stz GmI
.l:     lda GmI
        cmp ObjCount
        bcs .no
        ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        lda GmI
        jsr SpotHasThing
        bcs .yes
        lda GmI
        jsr ObjAt
.n:     lda #16
        jsr NextItem
        inc GmI
        bra .l
.no:    ply
        jmp False
.yes:   ply
        jmp True

; carry set if A (op GmOp: 0 =, 1 !=, 2 >, 3 >=, 4 <, 5 <= - ConditionComparisonOperator) GmV - unsigned
GmCmp:  ldx GmOp
        cmp GmV
        beq .eq
        bcc .lt
        cpx #1                  ; greater
        beq .y
        cpx #2
        beq .y
        cpx #3
        beq .y
        bra .n
.eq:    cpx #0
        beq .y
        cpx #3
        beq .y
        cpx #5
        beq .y
        bra .n
.lt:    cpx #1
        beq .y
        cpx #4
        beq .y
        cpx #5
        beq .y
.n:     clc
        rts
.y:     sec
        rts
GmOp:   .dw 0
GmLit:  .dw 0
GmV:    .dw 0
GmN:    .dw 0
GmK:    .dw 0
GmI:    .dw 0
GmJ:    .dw 0
GmD:    .dw 0
GmX:    .dw 0
GmY:    .dw 0
GmNm:   .dw 0
GmCnt:  .dw 0
GmDef:  .dw 0
GmOwn:  .dw 0
GmFlat: .dw 0
GmBest: .dw 0
GmW:    .dw 0
GmP:    .dd 0
GmTW:   .dw 0
GmQ:    .dw 0
GmH:    .dw 0

; The Avatar raised (Resurrect in an event - Windows' ResurrectPlayer, b1125): only when dead - alive, up, full health, no
; ailments, the death music over and the map's own sound again.
AvRaise:
        lda AvDead
        bne .go
        rts
.go:    stz AvDead
        stz AvDown
        lda AvRec+C_MAXHP
        sta AvRec+C_HP
        lda #AvRec
        ldx MyBank
        jsr AilFind
        bcc .na
        lda #0
        sta AilTab+4,y
.na:    ldx #GEN_EVT            ; (music.s OpResume's)
        jsr StopGen
        lda #$FFFF
        sta EvtNow
        stz FadeDir
        jsr StopCue
        lda #$FFFE
        sta AmbNow
        lda Mode                ; no key wait for the title any more
        cmp #7
        bne .m
        stz Mode
.m:     jsr DrawView
        jmp RefreshInventory

; EXT 66 COMBATON (2 bytes): Attack with the Avatar as the attacker - combat mode on, as Windows' AttackCommand (b1128)
XtCombatOn:
        lda CombatOn
        bne .o
        jsr ToggleCombat
.o:     lda #2
        jmp Next

; ---- Cast Spell by anyone (b1129 - Windows' CastSpellCommand / WhyCannotCast): CcMap, CcIdx the caster ----
; CcRec / CcOwn / CcX / CcY = the caster's record, owner code, square. Carry set: not to be had, dead, or can't cast now (knocked
; out, asleep, paralyzed, cursed - "The caster can't act." / "is cursed." on Windows: refused quietly here). JMap, JIdx kept.
CcFind:
        lda JMap
        pha
        lda JIdx
        pha
        lda CcMap
        sta JMap
        lda CcIdx
        sta JIdx
        jsr WhoRec
        bcs .no
        lda WP
        sta CcRec
        lda WP+2
        sta CcRec+2
        lda [WP]
        sta CcX
        ldy #2
        lda [WP],y
        sta CcY
        jsr WPIsAvatar
        bcc .chr
        lda AvDead
        ora AvDown
        bne .no
        lda #$FFFF
        sta CcOwn
        lda PX
        sta CcX
        lda PY
        sta CcY
        bra .ail
.chr:   ldy #C_FLAGS            ; dead or knocked out
        lda [WP],y
        and #4+32
        bne .no
        jsr JOwner
        sta CcOwn
.ail:   lda WP
        ldx WP+2
        jsr AilsOf
        and #A_SLEEP+A_PARA+A_CURSE
        bne .no
        pla
        sta JIdx
        pla
        sta JMap
        clc
        rts
.no:    pla
        sta JIdx
        pla
        sta JMap
        sec
        rts
; WP = the caster
CcWP:   lda CcRec
        sta WP
        lda CcRec+2
        sta WP+2
        rts
; A = how many things named A the caster carries (bags too); EvName = A
CountOwned:
        sta EvName
        stz CCount
        lda CcOwn
        sta GmOwn
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta GmK
.l:     lda GmK
        beq .d
        ldy #8
        lda [ItemPtr],y
        cmp EvName
        bne .n
        jsr GmOwned
        bcc .n
        jsr IndexOf             ; a stack: all of it
        jsr QtyOf
        clc
        adc CCount
        sta CCount
.n:     lda #16
        jsr NextItem
        dec GmK
        bra .l
.d:     lda CCount
        rts
; GCount things named EvName taken from what the caster carries
TakeOwned:
        lda CcOwn
        sta GmOwn
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta GmK
.l:     lda GCount
        beq .d
        lda GmK
        beq .d
        ldy #8
        lda [ItemPtr],y
        cmp EvName
        bne .n
        jsr GmOwned
        bcc .n
.one:   lda GCount              ; one at a time off a stack (qty.s QtyTakeOne), the last one gone
        beq .d
        dec GCount
        jsr QtyTakeOne
        bcs .one
        ldy #6
        lda [ItemPtr],y
        ora #32
        sta [ItemPtr],y
.n:     lda #16
        jsr NextItem
        dec GmK
        bra .l
.d:     rts
CcMap:  .dw 0
CcIdx:  .dw 0
CcOwn:  .dw 0
CcX:    .dw 0
CcY:    .dw 0
CcRec:  .dd 0

; ---- EXT 67 TELEOTHER world, then a PLACE (who, 1, x, y) - Teleport someone with a World (b1131 - Windows' TeleportEventCommand):
; that world not the Avatar's map: the Avatar (and the party) go there, as Change Map; else the PLACE - but only if they are on this
; map (Windows finds them among this map's characters), else nothing. 14 bytes.
XtTeleOther:
        iny
        lda [TalkPtr],y         ; the world's map
        cmp CurMap
        beq .here
        sta GoMap
        tya
        clc
        adc #8
        tay
        lda [TalkPtr],y
        sta GoX
        iny
        iny
        lda [TalkPtr],y
        sta GoY
        jsr ChangeMap           ; another map: what comes after doesn't run (TalkMap's way)
        jsr DrawView
        jsr NewMapEvents
        jmp EndTalk
.here:  iny                     ; the PLACE's who: on this map?
        iny
        iny
        lda [TalkPtr],y
        cmp CurMap
        beq .on
        lda #14
        jmp Next
.on:    lda #4                  ; on to the PLACE
        jmp Next

; ---- EXT 68 NAMEV who variable (8 bytes) - Change Name to a text worked out (b1132, Windows' ChangeNameCommand with a formula):
; the name goes into one of 8 slots of its own (texts.s NAMESLOT0-95: saved with the game), shaped as GAME.DAT's names (its
; length, the letters, 0), name numbers 504-511 (NameTab - so no more than 504 of the game's own). A character renamed this way
; before keeps its slot; else the next of the 8 in turn.
XtNameV:
        jsr ReadWho
        lda [TalkPtr],y
        sta >NvVar
        lda >NameN
        cmp #505
        bcc .room
        brl .done
.room:  jsr WhoRec
        bcc .who
        brl .done
.who:
        ldy #C_NAME
        lda [WP],y
        sec
        sbc #504
        cmp #8
        bcc .k
        lda >NvNext
        inc a
        sta >NvNext
        dec a
        and #7
.k:     sta >NvK
        lda >NvVar              ; the variable's text (a number: in figures)
        asl a
        tax
        lda VarTag,x
        pha
        lda VarTab,x
        plx
        jsr ValText
        jsr TxtAddr
        txa
        sta >NvSrc
        lda >NvK
        clc
        adc #NAMESLOT0
        jsr TxtAddr
        txa
        sta >NvDst
        tay
        iny
        lda >NvSrc
        tax
        lda #0
        sta >NvLen
        sep #$20
        .a8
.c:     lda TextHeap,x
        sta TextHeap,y
        beq .e
        inx
        iny
        lda >NvLen
        inc a
        sta >NvLen
        cmp #46
        bcc .c
        lda #0
        sta TextHeap,y
.e:     rep #$20
        .a16
        lda >NvDst
        tax
        sep #$20
        .a8
        lda >NvLen
        sta TextHeap,x
        rep #$20
        .a16
        lda >NvK
        clc
        adc #504
        ldy #C_NAME
        sta [WP],y
        jsr WPIsAvatar
        bcc .done
        jsr AvNameWord
.done:  jsr HpChanged
        jsr DrawPanel
        lda #8
        jmp Next
; Names 504-511 = slots 88-95's letters (after the names are read; a load keeps them: the slots are saved)
NmInit:
        lda >NameN
        cmp #505
        bcs .o
        ldx #504*4
        lda #NAMESLOT0
.l:     pha
        phx
        jsr TxtAddr
        txa
        clc
        adc #TextHeap+1
        plx
        sta >NameTab,x
        lda MyBank
        sta >NameTab+2,x
        pla
        inc a
        inx
        inx
        inx
        inx
        cpx #512*4
        bcc .l
.o:     rts
        .far
NameN:  .dw 0
NvVar:  .dw 0
NvK:    .dw 0
NvNext: .dw 0
NvSrc:  .dw 0
NvDst:  .dw 0
NvLen:  .dw 0
        .near

; ---- The characters' own lines (b1134 - Windows' Bark, the Character Editor's Verbose tab; Ultima 6: in the text area) ----
; GAME.DAT (Ptr + Y): u16 bytes after it, then u16 who - each u16 map, u16 place ($FFFF $FFFF the Avatar), u16 its set (bytes
; from the count); the sets: 30 situations, each u8 lines then each line's name. VbPtr = the count. Then things on it (spots.s).
W_SAYSLINE = 143
VbParse:
        tya
        clc
        adc Ptr
        sta Src
        lda Ptr+2
        adc #0
        sta Src+2
        lda [Src]
        sta T4
        phy                     ; (b1137: no text area - the lines float; their colour)
        ldy #2
        lda [Src],y
        sta >VbFloat
        ldy #4
        lda [Src],y
        sta >VbFlCol
        ply
        lda Src
        clc
        adc #6
        sta >VbPtr
        lda Src+2
        adc #0
        sta >VbPtr+2
        tya
        clc
        adc #2
        adc T4
        tay
        jmp ThParse             ; theft's facts, then things on it (b1143)
; A = the situation (VerboseKind 0-29), WP = who: one of its lines, "Name: \"words\"" (word 143) - if it has any for that, is up
; (not dead, not knocked out) and, not the Avatar or a member, on the screen. WP, Y kept.
VBark:
        phy
        sta >VbKind
        lda #0
        sta >VbSaid
        lda WP
        sta >VbWP
        lda WP+2
        sta >VbWP+2
        jsr WPIsAvatar
        bcc .nav
        lda AvDead
        ora AvDown
        beq .av
        brl .o
.av:    lda #$FFFF
        sta >VbMap
        sta >VbIdx
        brl .find
.nav:   ldy #C_FLAGS            ; dead or knocked out: nothing
        lda [WP],y
        and #4+32
        beq .up
        brl .o
.up:    lda WP+2                ; a member: its map and place (ownev.s FireWP's way)
        cmp MyBank
        bne .map
        lda WP
        sec
        sbc #PartyTab
        cmp #512
        bcs .map
        ldy #P_MAP
        lda [WP],y
        sta >VbMap
        ldy #P_IDX
        lda [WP],y
        sta >VbIdx
        bra .find
.map:   lda [WP]                ; one of this map's: on the screen?
        sec
        sbc PX
        clc
        adc HalfC
        cmp VCols
        bcc .vx
        brl .o
.vx:    ldy #2
        lda [WP],y
        sec
        sbc PY
        clc
        adc HalfR
        cmp VRows
        bcc .vy
        brl .o
.vy:    lda CurMap
        sta >VbMap
        lda WP
        sec
        sbc ChrPtr
        lsr a
        lsr a
        lsr a
        lsr a
        lsr a
        lsr a
        sta >VbIdx
.find:  lda >VbPtr
        sta Src
        lda >VbPtr+2
        sta Src+2
        ora Src
        bne .some
        brl .o
.some:  lda [Src]
        sta >VbN
        ldy #2
.w:     lda >VbN
        bne .w1
        brl .o
.w1:    lda [Src],y
        cmp >VbMap
        bne .wn
        iny
        iny
        lda [Src],y
        dey
        dey
        cmp >VbIdx
        beq .got
.wn:    iny
        iny
        iny
        iny
        iny
        iny
        lda >VbN
        dec a
        sta >VbN
        bra .w
.got:   lda #0                  ; (a set found: VbT its lines for the situation)
        sta >VbT
        iny
        iny
        iny
        iny
        lda [Src],y             ; its set
        tay
        lda >VbKind
        sta >VbN
.k:     lda >VbN                ; past the situations before
        beq .kd
        lda [Src],y
        and #$00FF
        asl a
        sta >VbT
        tya
        clc
        adc >VbT
        inc a
        tay
        lda >VbN
        dec a
        sta >VbN
        bra .k
.kd:    lda [Src],y
        and #$00FF
        bne .has
        brl .o
.has:   sta >VbT                ; how many: one of them (screaming in fear: the first, 3 in 4 - Windows)
        iny
        tya
        sta >VbY
        lda >VbCnt              ; (b1143: only how many - theft's warnings)
        beq .nc
        brl .o
.nc:    lda >VbForce            ; (b1143: this one - theft's warnings, in order)
        cmp #$FFFF
        beq .nf
        cmp >VbT
        bcc .pk
        brl .o
.nf:
        lda >VbKind
        cmp #4
        bne .r
        lda >VbT
        cmp #2
        bcc .r
        lda #4
        jsr Random
        cmp #0
        beq .r
        lda #0
        bra .pk
.r:     lda >VbT
        jsr Random
.pk:    asl a
        clc
        adc >VbY
        tay
        lda [Src],y
        sta >VbLine
        lda >VbWP               ; the one saying it: {1} (the Avatar: its word, UseWho 0)
        sta WP
        lda >VbWP+2
        sta WP+2
        jsr WPIsAvatar
        bcs .say
        ldy #C_NAME
        lda [WP],y
        jsr NameNumber
        lda FmtName
        sta WhoName
        lda FmtName+2
        sta WhoName+2
        lda #1
        sta UseWho
.say:   lda >VbLine
        jsr NameNumber
        lda >VbFloat            ; no text area: over its head instead (b1137 - as Windows)
        beq .txt
        stz UseWho
        jsr FloatAdd
        bra .sd
.txt:   lda #W_SAYSLINE
        jsr Format
        stz UseWho
.sd:
        lda #1
        sta >VbSaid
.o:     lda >VbWP
        sta WP
        lda >VbWP+2
        sta WP+2
        ply
        lda >VbSaid             ; carry set: said
        lsr a
        rts
; A = the situation: one of the party's humans says a line (Windows' PartyBark: picked at random - here from a random one on)
PartyBark:
        sta >VbPk
        lda PartyN
        inc a
        sta >VbPn
        jsr Random
        sta >VbPi
        lda >VbPn
        sta >VbPc
.l:     lda >VbPc
        beq .o
        lda >VbPi
        bne .m
        jsr AvatarWP
        bra .b
.m:     dec a
        jsr MemberAt
        lda MP
        sta WP
        lda MP+2
        sta WP+2
.b:     lda >VbPk
        jsr VBark
        bcs .o
        lda >VbPi
        inc a
        cmp >VbPn
        bcc .s
        lda #0
.s:     sta >VbPi
        lda >VbPc
        dec a
        sta >VbPc
        bra .l
.o:     rts
; The Avatar says a line for situation A
AvBark: pha
        jsr AvatarWP
        pla
        jmp VBark
        .far
VbPtr:  .dd 0
VbKind: .dw 0
VbWP:   .dd 0
VbMap:  .dw 0
VbIdx:  .dw 0
VbN:    .dw 0
VbT:    .dw 0
VbY:    .dw 0
VbLine: .dw 0
VbSaid: .dw 0
VbCnt:  .dw 0
VbForce: .dw $FFFF
VbFloat: .dw 0
VbFlCol: .dw 0
VbNew:  .dw 0
VbPk:   .dw 0
VbPn:   .dw 0
VbPi:   .dw 0
VbPc:   .dw 0
        .near

; DefP struck for Dmg (before it's taken off): HurtWP for it (WP kept)
HurtBark:
        lda WP
        pha
        lda WP+2
        pha
        lda DefP
        sta WP
        lda DefP+2
        sta WP+2
        ldy #C_HP
        lda [WP],y
        sec
        sbc Dmg
        jsr HurtWP
        pla
        sta WP+2
        pla
        sta WP
        rts
; WP's hit points about to be A (less): from half or more to below half, still up - 1 in 2 "Ouch!" (Windows' Damage). A, Y kept.
HurtWP:
        phy
        pha
        sta >VbNew
        ldy #C_MAXHP
        lda [WP],y
        lsr a
        sta >VbT
        ldy #C_HP
        lda [WP],y
        bmi .o
        cmp >VbT
        bcc .o                  ; below half already
        lda >VbNew
        beq .o
        bmi .o                  ; knocked out or dead by it
        cmp >VbT
        bcs .o                  ; still half or more
        lda #2
        jsr Random
        bne .o
        lda #3
        jsr VBark
.o:     pla
        ply
        rts
; DefP calls for help (A kept)
HelpBark:
        pha
        lda WP
        pha
        lda WP+2
        pha
        lda DefP
        sta WP
        lda DefP+2
        sta WP+2
        lda #5
        jsr VBark
        pla
        sta WP+2
        pla
        sta WP
        pla
        rts

; CP starts to run (low hit points, afraid): the first time, 2 in 3 its scream (Windows' RunAway, FleeCount 1). The last 8 that
; ran are remembered (a new map forgets them). WP, X, Y kept.
FleeBark:
        phx
        phy
        ldx #0
.f:     lda >FrTab,x
        cmp CP
        bne .n
        lda >FrTab+2,x
        cmp CP+2
        beq .o                  ; ran before
.n:     inx
        inx
        inx
        inx
        cpx #8*4
        bcc .f
        lda >FrNext
        asl a
        asl a
        tax
        lda CP
        sta >FrTab,x
        lda CP+2
        sta >FrTab+2,x
        lda >FrNext
        inc a
        and #7
        sta >FrNext
        lda #3
        jsr Random
        cmp #0
        beq .o
        lda WP
        pha
        lda WP+2
        pha
        lda CP
        sta WP
        lda CP+2
        sta WP+2
        lda #4
        jsr VBark
        pla
        sta WP+2
        pla
        sta WP
.o:     ply
        plx
        rts
; a new map: no one has run yet
FleeForget:
        ldx #8*4-2
        lda #0
.c:     sta >FrTab,x
        dex
        dex
        bpl .c
        rts
        .far
FrTab:  .ds 8*4
FrNext: .dw 0
        .near

; ---- Floating lines (b1137 - a HUD with no text area, as Windows: Ultima 6 has no floating text otherwise) ----
; 4 at most, 3 seconds each, over the one saying it (FmtName the words, WP who): drawn on the screen after each view (DrawView),
; gone when their time is up (FloatRun, the idle turn: the view drawn again).
FLN = 4
FloatAdd:
        lda >FqNx
        inc a
        and #FLN-1
        sta >FqNx
        asl a
        asl a
        asl a
        asl a                   ; 16 bytes each: x, y, words (4), until (4), on
        tax
        jsr WPIsAvatar
        bcc .c
        lda PX
        sta >FqLn,x
        lda PY
        sta >FqLn+2,x
        bra .w
.c:     lda [WP]
        sta >FqLn,x
        ldy #2
        lda [WP],y
        sta >FqLn+2,x
.w:     lda FmtName
        sta >FqLn+4,x
        lda FmtName+2
        sta >FqLn+6,x
        phx
        pha
        pha
        tool $2503              ; GetTick
        pla
        clc
        adc #180                ; 3 seconds
        ply
        plx
        sta >FqLn+8,x
        tya
        adc #0
        sta >FqLn+10,x
        lda #1
        sta >FqLn+12,x
        jmp FloatDraw
; the floating lines on the screen (after the view is) - in their own font if the game has one (b1151)
FloatDraw:
        jsr FfOn
        jsr FloatDraw0
        jmp FfOff
FloatDraw0:
        ldx #0
.l:     lda >FqLn+12,x
        bne .on
        brl .n
.on:    lda >FqLn,x              ; its square in the view?
        sec
        sbc CvX
        clc
        adc HalfC
        cmp VCols
        bcc .ix
        brl .n
.ix:    asl a
        asl a
        asl a
        asl a
        clc
        adc VX
        adc #8
        sta >FqX
        lda >FqLn+2,x
        sec
        sbc CvY
        clc
        adc HalfR
        cmp VRows
        bcc .iy
        brl .n
.iy:    asl a
        asl a
        asl a
        asl a
        clc
        adc VY
        sec
        sbc #2
        bpl .yp
        lda #8
.yp:    sta >FqY
        phx
        pha                     ; its width: centred
        lda >FqLn+6,x
        pha
        lda >FqLn+4,x
        pha
        tool $AA04              ; CStringWidth
        pla
        lsr a
        sta >FqW
        lda >VbFlCol
        cmp #$FFFF
        bne .col
        lda Bright
.col:   pha
        tool $A004              ; SetForeColor
        lda >FqX
        sec
        sbc >FqW
        bpl .xp
        lda #0
.xp:    pha
        lda >FqY
        pha
        tool $3A04              ; MoveTo
        plx
        phx
        lda >FqLn+6,x
        pha
        lda >FqLn+4,x
        pha
        tool $A604              ; DrawCString
        plx
.n:     txa
        clc
        adc #16
        tax
        cpx #FLN*16
        bcs .d
        brl .l
.d:     rts
; the idle turn: a line whose time is up goes (the view drawn again without it)
FloatRun:
        pha
        pha
        tool $2503              ; GetTick
        pla
        sta >FqX
        pla
        sta >FqY
        lda #0
        sta >FqW
        ldx #0
.l:     lda >FqLn+12,x
        beq .n
        lda >FqX                ; now - until: not below 0 - over
        sec
        sbc >FqLn+8,x
        lda >FqY
        sbc >FqLn+10,x
        bmi .n
        lda #0
        sta >FqLn+12,x
        lda #1
        sta >FqW
.n:     txa
        clc
        adc #16
        tax
        cpx #FLN*16
        bcc .l
        lda >FqW
        beq .o
        jmp DrawView
.o:     rts
        .far
FqLn:    .ds FLN*16
FqNx:   .dw 0
FqX:    .dw 0
FqY:    .dw 0
FqW:    .dw 0
        .near

; ---- Theft (b1143 - Windows' CheckTheft / Theft / AttackPlayer, Exult's Game_window::theft) ----
; GAME.DAT (Ptr + Y): u16 bytes after it; u16 owned things (object, owner's map, place, faction - $FFFF none); u16 ally pairs
; (faction, faction); u16 factions (id, theft penalty). ThPtr = the owned things' count.
ThParse:
        tya
        clc
        adc Ptr
        sta Src
        lda Ptr+2
        adc #0
        sta Src+2
        lda [Src]
        sta T4
        lda Src
        clc
        adc #2
        sta >ThPtr
        lda Src+2
        adc #0
        sta >ThPtr+2
        tya
        clc
        adc #2
        adc T4
        tay
        jmp KtParse             ; then the kites (b1147)
; Get, before taking the thing at index A (ItemPtr it): whose is it? (an owned bag's things: the bag's) ThOn 1, and "stolen" kept
ThPre:
        sta >ThObj
        lda #0
        sta >ThOn
        lda #4                  ; up through its bags (4 deep)
        sta >ThD
.up:    jsr ThFind
        bcs .own
        ldy #6
        lda [ItemPtr],y
        and #256                ; inside: its bag (+14)
        beq .o
        lda >ThD
        dec a
        sta >ThD
        beq .o
        ldy #14
        lda [ItemPtr],y
        sta >ThObj
        jsr ObjAt
        bra .up
.own:   lda #1
        sta >ThOn
        lda >ThObj0
        jsr ObjAt               ; (ItemPtr: the thing taken again)
        lda #H_STOLEN
        jsr HistItem
.o:     lda >ThObj0
        jmp ObjAt
; carry set: object ThObj is owned - ThMap, ThPlc, ThFac
ThFind:
        lda >ThPtr
        sta Src
        lda >ThPtr+2
        sta Src+2
        ora Src
        beq .no
        lda [Src]
        tax
        ldy #2
.l:     cpx #0
        beq .no
        lda [Src],y
        cmp >ThObj
        beq .y
        iny
        iny
        iny
        iny
        iny
        iny
        iny
        iny
        dex
        bra .l
.y:     iny
        iny
        lda [Src],y
        sta >ThMap
        iny
        iny
        lda [Src],y
        sta >ThPlc
        iny
        iny
        lda [Src],y
        sta >ThFac
        sec
        rts
.no:    clc
        rts
; Get, after: a theft if it was owned
ThPost:
        lda >ThOn
        bne .t
        rts
.t:     lda #0
        sta >ThOn
        lda PX                  ; Exult's chunk (16 x 16 squares) changed: the warnings start again
        lsr a
        lsr a
        lsr a
        lsr a
        cmp >ThCx
        bne .ch
        lda PY
        lsr a
        lsr a
        lsr a
        lsr a
        cmp >ThCy
        beq .sc
.ch:    lda PX
        lsr a
        lsr a
        lsr a
        lsr a
        sta >ThCx
        lda PY
        lsr a
        lsr a
        lsr a
        lsr a
        sta >ThCy
        lda #0
        sta >ThWarn
.sc:    lda #13                 ; (within 12)
        sta >ThMax
        lda #$FFFF              ; who saw it (nearest facing), who is nearest (sympathetic)
        sta >ThWit
        sta >ThNear
        lda #99
        sta >ThWD
        sta >ThND
        lda CurMap
        jsr MapOff
        lda MapTab+MT_CC,x
        sta >ThN
        lda #0
        sta >ThI
.l:     lda >ThI
        cmp >ThN
        bcc .one
        brl .scd
.one:   jsr ThRec               ; WP = character ThI
        jsr ThSym               ; up, sympathetic, within 12, sees the Avatar: carry set, ThDist
        bcc .nx
        lda >ThDist
        cmp >ThND
        bcs .nn
        sta >ThND
        lda >ThI
        sta >ThNear
.nn:    jsr ThFacing            ; facing the Avatar, or hounding it
        bcc .nx
        lda >ThDist
        cmp >ThWD
        bcs .nx
        sta >ThWD
        lda >ThI
        sta >ThWit
.nx:    lda >ThI
        inc a
        sta >ThI
        bra .l
.scd:   lda >ThWit
        cmp #$FFFF
        bne .seen
        lda >ThNear             ; not seen: 1 in 2 the nearest heard something
        cmp #$FFFF
        beq .o
        lda #2
        jsr Random
        cmp #0
        bne .o
        lda >ThNear
        sta >ThI
        jsr ThRec
        jsr NewLine             ; (its own line, after "gets ...")
        lda #7
        jsr VBark
.o:     rts
.seen:  lda >ThFac              ; its faction thinks less of the Avatar (its theft penalty)
        cmp #$FFFF
        beq .nf
        jsr ThPenalty
.nf:    jsr NewLine             ; (its own line, after "gets ...")
        lda >ThWit
        sta >ThI
        jsr ThRec
        jsr ThFace              ; it turns to the Avatar, and follows it (hounding)
        jsr ThHound
        lda >ThWarn
        inc a
        sta >ThWarn
        lda #1                  ; its warnings: how many lines (no lines of its own at all: 3; its set, none for this: none)
        sta >VbCnt
        lda #$FFFF
        sta >VbT
        lda #6
        jsr VBark
        lda #0
        sta >VbCnt
        lda >VbT
        cmp #$FFFF
        bne .hl
        lda #3
        sta >VbT
.hl:    lda >ThWarn
        cmp >VbT
        beq .w
        bcs .atk
.w:     dec a                   ; this warning: its line, in order
        sta >VbForce
        lda #6
        jsr VBark
        lda #$FFFF
        sta >VbForce
        rts
.atk:   lda #5                  ; all warned: it calls for help, and it and up to 2 more on its side attack (within 20)
        jsr VBark
        jmp ThAttack
; WP = this map's character ThI
ThRec:  lda >ThI
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc ChrPtr
        sta WP
        lda ChrPtr+2
        adc #0
        sta WP+2
        rts
; carry set: WP is up, on the owner's side (the owner, its faction, an ally of it), within ThMax (12) and sees the Avatar - ThDist
ThSym:  ldy #C_FLAGS
        lda [WP],y
        and #4+8+16+32          ; dead, gone (in the party), asleep, knocked out
        beq .lb0
        brl .no
.lb0:
        lda [WP]                ; how far (the longer way)
        sec
        sbc PX
        bpl .ax
        eor #$FFFF
        inc a
.ax:    sta >ThDist
        ldy #2
        lda [WP],y
        sec
        sbc PY
        bpl .ay
        eor #$FFFF
        inc a
.ay:    cmp >ThDist
        bcc .dd
        sta >ThDist
.dd:    lda >ThDist
        cmp >ThMax
        bcs .no
        lda >ThMap              ; the owner itself?
        cmp CurMap
        bne .fa
        lda >ThI
        cmp >ThPlc
        beq .sees
.fa:    lda >ThFac
        cmp #$FFFF
        beq .no
        ldy #C_NAME
        lda [WP],y
        jsr FacOfName
        bcc .no
        cmp >ThFac
        beq .sees
        jsr ThAlly
        bcc .no
.sees:  lda CurX                ; nothing between it and the Avatar
        pha
        lda CurY
        pha
        lda [WP]
        sta CurX
        ldy #2
        lda [WP],y
        sta CurY
        jsr LineClear
        pla
        sta CurY
        pla
        sta CurX
        bcs .no
        sec
        rts
.no:    clc
        rts
; carry set: factions A and ThFac are allies
ThAlly: sta >ThT
        lda >ThPtr
        sta Src
        lda >ThPtr+2
        sta Src+2
        lda [Src]               ; past the owned things
        asl a
        asl a
        asl a
        clc
        adc #2
        tay
        lda [Src],y
        tax
        iny
        iny
.l:     cpx #0
        beq .no
        lda [Src],y
        cmp >ThT
        bne .n
        iny
        iny
        lda [Src],y
        dey
        dey
        cmp >ThFac
        beq .y
.n:     iny
        iny
        iny
        iny
        dex
        bra .l
.y:     sec
        rts
.no:    clc
        rts
; carry set: WP faces the Avatar (S 0, N 1, E 2, W 3 - the longer way) or follows it
ThFacing:
        lda WP
        sta FlF
        lda WP+2
        sta FlF+2
        jsr FlFind
        cpx #$FFFF
        beq .f
        lda FlTab+2,x
        beq .f
        lda FlTab,x
        cmp FlF
        bne .f
        sec                     ; hounding already
        rts
.f:     jsr ThToward
        ldy #8
        cmp [WP],y
        beq .y
        clc
        rts
.y:     sec
        rts
; A = the way from WP to the Avatar
ThToward:
        lda PX
        sec
        sbc [WP]
        sta >ThDx
        bpl .px
        eor #$FFFF
        inc a
.px:    sta >ThT
        ldy #2
        lda PY
        sec
        sbc [WP],y
        sta >ThDy
        bpl .py
        eor #$FFFF
        inc a
.py:    cmp >ThT
        bcs .v
        lda >ThDx               ; across: east or west
        bmi .w
        lda #2
        rts
.w:     lda #3
        rts
.v:     lda >ThDy               ; up or down: south or north
        bmi .n
        lda #0
        rts
.n:     lda #1
        rts
; WP turns to the Avatar
ThFace: jsr ThToward
        ldy #8
        sta [WP],y
        rts
; WP follows the Avatar (Hound_schedule - the follow table, ext.s)
ThHound:
        lda WP
        sta FlF
        lda WP+2
        sta FlF+2
        jsr FlFind
        cpx #$FFFF
        beq .o
        lda FlF
        sta FlTab,x
        lda FlF+2
        sta FlTab+2,x
        lda #AvRec
        sta FlTab+4,x
        lda MyBank
        sta FlTab+6,x
.o:     rts
; faction ThFac's relationship to the Avatar's less its theft penalty (bands: who turns hostile - fac.s)
ThPenalty:
        lda >ThPtr
        sta Src
        lda >ThPtr+2
        sta Src+2
        lda [Src]               ; past the owned things and the ally pairs
        asl a
        asl a
        asl a
        clc
        adc #2
        tay
        lda [Src],y
        asl a
        asl a
        sta >ThT
        tya
        clc
        adc #2
        adc >ThT
        tay
        lda [Src],y
        tax
        iny
        iny
.l:     cpx #0
        beq .o
        lda [Src],y
        cmp >ThFac
        beq .got
        iny
        iny
        iny
        iny
        dex
        bra .l
.got:   iny
        iny
        lda [Src],y
        sta >ThT
        lda >ThFac
        jsr FacPlace
        bcc .o
        lda FcFac+2,x
        sec
        sbc >ThT
        bpl .p
        lda #0
.p:     sta FcFac+2,x
        lda >ThFac
        sta FcF
        stz FcNm
        jsr FacRefresh
.o:     rts
; the witness and up to 2 more on its side (within 20, seeing the Avatar) turn on the Avatar
ThAttack:
        lda #21                 ; (within 20)
        sta >ThMax
        lda #3
        sta >ThT
        lda #0
        sta >ThI
.l:     lda >ThI
        cmp >ThN
        bcs .o
        jsr ThRec
        jsr ThSym20
        bcc .n
        ldy #C_FLAGS            ; hostile now
        lda [WP],y
        ora #2
        sta [WP],y
        lda >ThT
        dec a
        sta >ThT
        beq .o
.n:     lda >ThI
        inc a
        sta >ThI
        bra .l
.o:     rts
; ThSym within 20 (the witness itself: on its side)
ThSym20:
        lda >ThI
        cmp >ThWit
        beq .y
        jmp ThSym
.y:     sec
        rts
        .far
ThPtr:  .dd 0
ThObj:  .dw 0
ThObj0: .dw 0
ThOn:   .dw 0
ThD:    .dw 0
ThMap:  .dw 0
ThPlc:  .dw 0
ThFac:  .dw 0
ThCx:   .dw $FFFF
ThCy:   .dw $FFFF
ThWarn: .dw 0
ThWit:  .dw 0
ThNear: .dw 0
ThWD:   .dw 0
ThND:   .dw 0
ThN:    .dw 0
ThI:    .dw 0
ThDist: .dw 0
ThT:    .dw 0
ThDx:   .dw 0
ThDy:   .dw 0
ThMax:  .dw 13
        .near

; ---- Not feeling safe (b1147 - Windows' MaybeFeelUneasy): a fight on, an onlooker near the Avatar who isn't in it (not hostile,
; up, sees the Avatar) - each turn (half a second) its wait counts down; at 0, 1 in 3 it says one of its Uneasy lines and waits 30
; seconds, else it looks again in a second. UnCd: each character's wait (this map's - a new map starts them again).
UneasyRun:
        jsr FightOn
        bcs .f
        rts
.f:     lda WP
        pha
        lda WP+2
        pha
        lda CurMap
        jsr MapOff
        lda MapTab+MT_CC,x
        cmp #64
        bcc .n
        lda #64
.n:     sta >UnN
        lda #0
        sta >UnI
.l:     lda >UnI
        cmp >UnN
        bcc .one
        brl .o
.one:   tax
        sep #$20
        .a8
        lda >UnCd,x
        beq .z
        dec a
        sta >UnCd,x
        rep #$20
        .a16
        brl .nx
.z:     rep #$20
        .a16
        lda >UnI                ; its record
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc ChrPtr
        sta WP
        lda ChrPtr+2
        adc #0
        sta WP+2
        ldy #C_FLAGS            ; in the fight (hostile), dead, gone, asleep, knocked out: not an onlooker
        lda [WP],y
        and #2+4+8+16+32
        bne .wait1
        lda [WP]                ; near the Avatar (10), and nothing between them
        sec
        sbc PX
        bpl .ax
        eor #$FFFF
        inc a
.ax:    cmp #11
        bcs .wait1
        ldy #2
        lda [WP],y
        sec
        sbc PY
        bpl .ay
        eor #$FFFF
        inc a
.ay:    cmp #11
        bcs .wait1
        lda CurX
        pha
        lda CurY
        pha
        lda [WP]
        sta CurX
        ldy #2
        lda [WP],y
        sta CurY
        jsr LineClear
        pla
        sta CurY
        pla
        sta CurX
        bcs .wait1
        lda #3                  ; 1 in 3
        jsr Random
        cmp #0
        bne .wait1
        lda #10                 ; Uneasy
        jsr VBark
        bcc .wait1
        lda #60                 ; said: 30 seconds
        bra .set
.wait1: lda #2                  ; a second
.set:   pha
        lda >UnI
        tax
        pla
        sep #$20
        .a8
        sta >UnCd,x
        rep #$20
        .a16
.nx:    lda >UnI
        inc a
        sta >UnI
        brl .l
.o:     pla
        sta WP+2
        pla
        sta WP
        rts
; a new map: everyone's wait from 0
UneasyForget:
        ldx #62
        lda #0
.c:     sta >UnCd,x
        dex
        dex
        bpl .c
        rts
        .far
UnCd:   .ds 64
UnN:    .dw 0
UnI:    .dw 0
        .near

; ---- Chairs and beds out of reach (b1147 - Windows' CantReachSeat): the words, and the Avatar's own Can't Sit line ----
W_CANTSEAT = 144
; Use on a chair (ItemPtr; Other $FFF0 + its way): onto it - whoever stands still on a chair sits (sit.s). Someone on it, or not
; got there: "You can't get to "chair" from here." Carry set if a chair.
ChairUse:
        ldy #10
        lda [ItemPtr],y
        and #$FFF0
        cmp #$FFF0
        beq .ch
        clc
        rts
.ch:    lda ItemPtr
        sta >BdThe
        lda ItemPtr+2
        sta >BdThe+2
        lda [ItemPtr]
        sta AcA
        sta >BdCx
        ldy #2
        lda [ItemPtr],y
        sta AcB
        sta >BdCy
        ldx AcA                 ; someone on it already
        ldy AcB
        jsr OccAt
        lda [Ptr]
        and #$0006
        bne .cant
        lda #AvRec              ; onto it
        sta WP
        lda MyBank
        sta WP+2
        lda PX
        sta AvRec
        lda PY
        sta AvRec+2
        stz AcNear
        jsr AcGo
        jsr DrawView
        lda PX
        cmp >BdCx
        bne .cant
        lda PY
        cmp >BdCy
        bne .cant
        jsr PromptLine
        sec
        rts
.cant:  jsr CantSeat
        sec
        rts
; after a bed's walk up (AcA0, AcB the bed): carry set (and the words said) if not beside it
SeatReach:
        lda PX
        sec
        sbc >BdCx
        bpl .x
        eor #$FFFF
        inc a
.x:     cmp #2
        bcs .far
        lda PY
        sec
        sbc >BdCy
        bpl .y
        eor #$FFFF
        inc a
.y:     cmp #2
        bcs .far
        clc
        rts
.far:   jsr CantSeat
        sec
        rts
; "You can't get to "{0}" from here." (BdThe its name), and the Avatar's Can't Sit line
CantSeat:
        lda >BdThe
        sta ItemPtr
        lda >BdThe+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        jsr NewLine
        lda #W_CANTSEAT
        jsr Format
        lda #16                 ; Can't Sit
        jsr AvBark
        jmp PromptLine
        .far
BdThe:  .dd 0
BdCx:   .dw 0
BdCy:   .dw 0
        .near

; ---- the HUD's Member Name (b1147 - Windows' MemberName: the shown member's name): FmtName = the Avatar's word (as it is now -
; Change Name's too), or the shown member's name ----
LblName:
        lda ItemPtr
        pha
        lda ItemPtr+2
        pha
        lda ViewIdx
        beq .av
        dec a
        jsr MemberAt
        ldy #C_NAME
        lda [MP],y
        jsr NameNumber
        bra .o
.av:    ldx AvatarW
        lda WordTab,x
        sta FmtName
        lda WordTab+2,x
        sta FmtName+2
.o:     pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        rts

; ---- Kites (b1147 - Windows' U6GameWindow.Kite.cs): Use - "is already up." if flying; outdoors only - "can only be used outdoors."
; and the user's Outdoors Only line; from the pack it goes up from the Avatar's feet; its sound, "takes to the air.", then its rise
; frames (climbing), its fly frames round and round for its time, its land frames (coming down), its ground look again. While up
; it is drawn up and left by its height (Windows: its lifts x 4). GAME.DAT's kites (100 bytes each): name, sound, flags (1 outdoors
; only), ticks a frame, fly steps, ground look, rise / fly / land counts, rise[8], fly[8], land[8], rise heights[8], land heights[8].
W_KUP   = 145
W_KOUT  = 146
W_KAIR  = 147
KF_N    = 4                     ; flights at once
KtParse:
        tya
        clc
        adc Ptr
        sta Src
        lda Ptr+2
        adc #0
        sta Src+2
        lda [Src]
        sta T4
        lda Src
        clc
        adc #2
        sta >KtPtr
        lda Src+2
        adc #0
        sta >KtPtr+2
        tya
        clc
        adc #2
        adc T4
        tay
        jmp FfParse
; A = a name: carry set, Src = its kite's record
KtFind: sta >KtNm
        lda >KtPtr
        ora >KtPtr+2
        beq .no
        lda >KtPtr
        sta Src
        lda >KtPtr+2
        sta Src+2
        lda [Src]
        sta >KtI
        inc Src
        inc Src
.l:     lda >KtI
        beq .no
        lda [Src]
        cmp >KtNm
        beq .y
        lda Src
        clc
        adc #100
        sta Src
        lda Src+2
        adc #0
        sta Src+2
        lda >KtI
        dec a
        sta >KtI
        bra .l
.y:     sec
        rts
.no:    clc
        rts
; X = the flight of ItemPtr (carry set), else clear
KtFly:  ldx #0
.l:     lda >KfOn,x
        beq .n
        lda >KfP,x
        cmp ItemPtr
        bne .n
        lda >KfP+2,x
        cmp ItemPtr+2
        beq .y
.n:     txa
        clc
        adc #32
        tax
        cpx #KF_N*32
        bcc .l
        clc
        rts
.y:     sec
        rts
; Use (ItemPtr; A = 1 carried): carry set if it was a kite
KiteUse:
        sta >KtCar
        ldy #8
        lda [ItemPtr],y
        jsr KtFind
        bcs .k
        clc
        rts
.k:     lda Src
        sta >KtD
        lda Src+2
        sta >KtD+2
        jsr KtFly
        bcc .nup
        lda #W_KUP
        brl .say
.nup:   ldy #4                  ; outdoors only: not under a roof (nor it, where it lies)
        lda [Src],y
        and #1
        beq .out
        jsr UnderRoof
        bcs .cant
        lda >KtCar
        bne .out
        lda PX
        pha
        lda PY
        pha
        lda [ItemPtr]
        sta PX
        ldy #2
        lda [ItemPtr],y
        sta PY
        jsr UnderRoof
        pla
        sta PY
        pla
        sta PX
        bcc .out
.cant:  ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        jsr NewLine
        lda #W_KOUT
        jsr Format
        lda #17                 ; Outdoors Only
        jsr AvBark
        jsr PromptLine
        sec
        rts
.out:   lda >KtCar              ; out of the pack: on the ground at the Avatar's feet
        beq .pl
        lda PX
        sta [ItemPtr]
        ldy #2
        lda PY
        sta [ItemPtr],y
        ldy #14
        lda #$FFFF
        sta [ItemPtr],y
        ldy #6
        lda [ItemPtr],y
        and #$0EBF
        ora CurBits
        sta [ItemPtr],y
        lda ItemPtr             ; (RefreshInventory moves ItemPtr)
        pha
        lda ItemPtr+2
        pha
        jsr RefreshInventory
        pla
        sta ItemPtr+2
        pla
        sta ItemPtr
.pl:    ldx #0                  ; a free flight
.f:     lda >KfOn,x
        beq .got
        txa
        clc
        adc #32
        tax
        cpx #KF_N*32
        bcc .f
        ldx #0
.got:   lda #1
        sta >KfOn,x
        lda ItemPtr
        sta >KfP,x
        lda ItemPtr+2
        sta >KfP+2,x
        lda >KtD
        sta >KfD,x
        lda #0
        sta >KfPh,x
        sta >KfK,x
        sta >KfH,x
        phx
        pha
        pha
        tool $2503              ; GetTick
        pla
        plx
        stx T4
        plx
        sta >KfT,x
        lda T4
        sta >KfT+2,x
        lda >KtD                ; its first rise frame
        sta Src
        lda >KtD+2
        sta Src+2
        ldy #18
        lda [Src],y
        ldy #4
        sta [ItemPtr],y
        lda >KtD
        sta Src
        ldy #2                  ; its sound
        lda [Src],y
        cmp #$FFFF
        beq .ns
        ldx ItemPtr
        phx
        ldx ItemPtr+2
        phx
        ldx #255
        jsr PlaySound
        plx
        stx ItemPtr+2
        plx
        stx ItemPtr
.ns:    lda #W_KAIR
.say:   pha
        ldy #8
        lda [ItemPtr],y
        jsr NameNumber
        jsr NewLine
        pla
        jsr Format
        jsr DrawView
        jsr PromptLine
        sec
        rts
; every idle turn: each flight a frame on for each of its ticks gone by
KiteRun:
        lda >KfOn
        ora >KfOn+32
        ora >KfOn+64
        ora >KfOn+96
        bne .go
        rts
.go:    lda ItemPtr
        pha
        lda ItemPtr+2
        pha
        pha
        pha
        tool $2503
        pla
        sta >KtNowL
        pla
        sta >KtNowH
        lda #0
        sta >KtDirty
        ldx #0
.l:     lda >KfOn,x
        beq .nx
        lda >KfP,x
        sta ItemPtr
        lda >KfP+2,x
        sta ItemPtr+2
        ldy #6                  ; got, gone or carried: no more a flight (Windows: off the map)
        lda [ItemPtr],y
        and #32+64+256
        beq .on
        lda #0
        sta >KfOn,x
        bra .nx
.on:    lda >KfD,x
        sta Src
        lda >KtPtr+2
        sta Src+2
.t:     lda >KtNowL             ; a frame's ticks gone by?
        sec
        sbc >KfT,x
        sta T4
        lda >KtNowH
        sbc >KfT+2,x
        bmi .nx
        bne .st
        ldy #6
        lda T4
        cmp [Src],y
        bcc .nx
.st:    ldy #6                  ; the next frame's time
        lda >KfT,x
        clc
        adc [Src],y
        sta >KfT,x
        lda >KfT+2,x
        adc #0
        sta >KfT+2,x
        jsr KtStep
        lda #1
        sta >KtDirty
        lda >KfOn,x
        bne .t
.nx:    txa
        clc
        adc #32
        tax
        cpx #KF_N*32
        bcs .ld
        brl .l
.ld:    pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        lda >KtDirty
        beq .o
        jsr DrawView
.o:     rts
; flight X a frame on (Src its kite, ItemPtr it)
KtStep: lda >KfPh,x
        bne .nr
        brl .rise
.nr:    cmp #1
        bne .nf
        brl .fly
.nf:
        lda >KfK,x              ; coming down
        inc a
        sta >KfK,x
        ldy #16
        cmp [Src],y
        bcc .lf
        lda #0                  ; down: its ground look, an ordinary thing again
        sta >KfOn,x
        sta >KfH,x
        ldy #10
        lda [Src],y
        ldy #4
        sta [ItemPtr],y
        rts
.lf:    asl a                   ; land[k], its height
        clc
        adc #50
        jsr KtPic
        lda >KfK,x
        asl a
        clc
        adc #82
        tay
        lda [Src],y
        sta >KfH,x
        rts
.rise:  lda >KfK,x
        inc a
        sta >KfK,x
        ldy #12
        cmp [Src],y
        bcs .up
        asl a
        clc
        adc #18
        jsr KtPic
        lda >KfK,x
        asl a
        clc
        adc #66
        tay
        lda [Src],y
        sta >KfH,x
        rts
.up:    lda #1                  ; up: flying, its time
        sta >KfPh,x
        lda #0
        sta >KfK,x
        ldy #8
        lda [Src],y
        sta >KfLeft,x
        beq .down
        ldy #34
        lda [Src],y
        ldy #4
        sta [ItemPtr],y
        ldy #82                 ; (its whole height: the first land frame's)
        lda [Src],y
        sta >KfH,x
        rts
.fly:   lda >KfLeft,x
        dec a
        sta >KfLeft,x
        beq .down
        lda >KfK,x
        inc a
        ldy #14
        cmp [Src],y
        bcc .fk
        lda #0
.fk:    sta >KfK,x
        asl a
        clc
        adc #34
        jmp KtPic
.down:  lda #2
        sta >KfPh,x
        lda #0
        sta >KfK,x
        lda #50
        jsr KtPic
        ldy #82
        lda [Src],y
        sta >KfH,x
        rts
; its picture: the word at offset A of its kite
KtPic:  tay
        lda [Src],y
        ldy #4
        sta [ItemPtr],y
        rts
; drawing a thing (ItemPtr): a kite up - CellX, CellY up and left by its height
KiteRaise:
        lda >KfOn
        ora >KfOn+32
        ora >KfOn+64
        ora >KfOn+96
        beq .o
        jsr KtFly
        bcc .o
        lda CellX
        sec
        sbc >KfH,x
        sta CellX
        lda CellY
        sec
        sbc >KfH,x
        sta CellY
.o:     rts
        .far
KtPtr:  .dd 0
KtD:    .dd 0
KtNm:   .dw 0
KtI:    .dw 0
KtCar:  .dw 0
KtNowL: .dw 0
KtNowH: .dw 0
KtDirty: .dw 0
KfOn:   .dw 0                   ; a flight: 32 bytes
KfP:    .dd 0
KfD:    .dw 0
KfPh:   .dw 0
KfK:    .dw 0
KfH:    .dw 0
KfT:    .dd 0
KfLeft: .dw 0
        .ds 12
        .ds 32*(KF_N-1)
        .near

; ---- HUD Panel: Show a member (5), Open a carried bag (6) - b1151, as Windows: EXT HUD 6 act, map, place ($FFFF the Avatar, $FFFE the
; member shown now), and for 6 the bag's name ($FFFF any bag): that member shown; for 6 the inventory view, the bag open in the grid ----
XtPanelMore:
        ldy HlLvY0
        lda [TalkPtr],y
        sta >PmMap
        iny
        iny
        lda [TalkPtr],y
        sta >PmIdx
        iny
        iny
        lda #$FFFF
        sta >PmBag
        lda HlLvIdx
        cmp #6
        bne .n6
        lda [TalkPtr],y
        sta >PmBag
.n6:    lda >PmMap
        cmp #$FFFE
        beq .shown
        cmp #$FFFF
        bne .find
        lda #0
        bra .set
.find:  lda #0
        sta >PmI
.l:     lda >PmI
        cmp PartyN
        bcc .one
        brl .done               ; (not a member: nothing - as Windows)
.one:   jsr MemberAt
        ldy #P_MAP
        lda [MP],y
        cmp >PmMap
        bne .nx
        ldy #P_IDX
        lda [MP],y
        cmp >PmIdx
        bne .nx
        lda >PmI
        inc a
        bra .set
.nx:    lda >PmI
        inc a
        sta >PmI
        bra .l
.set:   sta ViewIdx
.shown: jsr SetOwner
        lda HlLvIdx
        cmp #6
        beq .bag
        jsr DrawPanel
        jsr RefreshInventory
        brl .done
.bag:   lda PanelView           ; the inventory view
        beq .inv
        jsr ToggleView
.inv:   lda #0
        sta >PmI
.b:     lda >PmI
        cmp ObjCount
        bcs .nb
        jsr ObjAt
        ldy #6                  ; carried, a bag, this member's
        lda [ItemPtr],y
        and #64+128
        cmp #64+128
        bne .bn
        ldy #14
        lda [ItemPtr],y
        cmp CurOwner
        bne .bn
        lda >PmBag
        cmp #$FFFF
        beq .got
        ldy #8
        cmp [ItemPtr],y
        beq .got
.bn:    lda >PmI
        inc a
        sta >PmI
        bra .b
.got:   lda >PmI
        sta OpenBag
        stz InvSel
.nb:    jsr DrawPanel
        jsr RefreshInventory
.done:  lda HlLvIdx
        cmp #6
        beq .l10
        lda #8
        jmp Next
.l10:   lda #10
        jmp Next
        .far
PmMap:  .dw 0
PmIdx:  .dw 0
PmBag:  .dw 0
PmI:    .dw 0
        .near

; ---- the floating lines' own font (b1151 - System Settings > Floating Text: font and size, as Windows): GAME.DAT's floatfont - u16
; length, a QuickDraw font record (padded even); none: the game's font ----
FfParse:
        tya
        clc
        adc Ptr
        sta Src
        lda Ptr+2
        adc #0
        sta Src+2
        lda [Src]
        sta >FfLen
        lda Src
        clc
        adc #2
        sta >FfPtr
        lda Src+2
        adc #0
        sta >FfPtr+2
        lda >FfLen
        inc a
        and #$FFFE
        clc
        adc #2
        sta T4
        tya
        clc
        adc T4
        tay
        jsr KcParse             ; Character Kit creatures (creature.s - b1171)
        jmp ParseSpots
; switched to it (the font in use kept)
FfOn:   lda >FfLen
        bne .go
        rts
.go:
        pha
        pha
        tool $9504              ; GetFont
        pla
        sta >FfOld
        pla
        sta >FfOld+2
        lda >FfHdl
        ora >FfHdl+2
        bne .set
        pha
        pha
        pea 0
        lda >FfLen
        pha
        lda UserId
        pha
        pea $C000
        pea 0
        pea 0
        tool $0902              ; NewHandle
        pla
        sta >FfHdl
        pla
        sta >FfHdl+2
        bcs .no
        lda >FfPtr+2
        pha
        lda >FfPtr
        pha
        lda >FfHdl+2
        pha
        lda >FfHdl
        pha
        pea 0
        lda >FfLen
        pha
        tool $2802              ; PtrToHand
.set:   lda >FfHdl+2
        pha
        lda >FfHdl
        pha
        tool $9404              ; SetFont
        lda #1
        sta >FfIn
.o:     rts
.no:    lda #0
        sta >FfHdl
        sta >FfHdl+2
        sta >FfLen
        rts
; and back to the font it had
FfOff:  lda >FfIn
        beq .o
        lda #0
        sta >FfIn
        lda >FfOld+2
        pha
        lda >FfOld
        pha
        tool $9404              ; SetFont
.o:     rts
        .far
FfLen:  .dw 0
FfPtr:  .dd 0
FfHdl:  .dd 0
FfOld:  .dd 0
FfIn:   .dw 0
        .near
