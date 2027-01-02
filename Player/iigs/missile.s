; Sandcastle RPG Maker - Apple IIgs player: shooting and throwing, as the Windows Ultima 6 engine (Exult's ranged weapons):
; a strike on someone further than a square flies its missile across the view first - the weapon's projectile, else its
; ammo, else the thrown weapon. The Avatar and members: the worn weapon's entry (Weapons): ammo of its family is taken
; from the party's things (none: Not possible.); a weapon thrown itself lands by the target (a stranger's after that).
; Characters: their missile in their word 23 (+62).

ParseWeapons:
        lda [Ptr]
        sta WpnCount
        lda #2
        jsr AddPtr
        ldy #0
.l:     cpy #64*8
        bcs .d
        tya
        lsr a
        lsr a
        lsr a
        cmp WpnCount
        bcs .d
        lda [Ptr],y
        sta WpnTab,y
        iny
        iny
        bra .l
.d:     lda WpnCount
        asl a
        asl a
        asl a
        jmp AddPtr

; Before a blow (AtkP strikes DefP): from afar, the missile; carry set if it can't be done (no ammo).
Shoot:
        lda [AtkP]              ; how far
        sec
        sbc [DefP]
        jsr AbsX
        sta T4
        ldy #2
        lda [AtkP],y
        sec
        sbc [DefP],y
        jsr AbsY
        cmp T4
        bcs .m
        lda T4
.m:     cmp #2
        bcs .far
        lda #$FFFF              ; next to it: a sling still needs its stones, as on Windows (the user, issues.odt 2026-12-21)
        sta MSprite
        stz MUses
        jsr AtkWeapon
        bcc .near
        lda MUses
        cmp #1
        beq .ammo
.near:  clc
        rts
.far:   lda #$FFFF
        sta MSprite
        stz MUses
        jsr AtkWeapon           ; the Avatar's or a member's: its worn weapon's entry
        bcc .chr
        lda MUses
        cmp #3                  ; charges: one used (items.s); none left - no shot
        bne .n3
        jsr UseCharge
        bcc .fly
        lda #9
        jsr Tell
        sec
        rts
.n3:    cmp #1
        bne .fly
.ammo:  jsr TakeAmmo            ; one of its family's ammo
        bcc .fly
        lda #140                ; Out of ammo.
        jsr Tell
        sec
        rts
.chr:   lda AtkP                ; a character: its own missile (word 23)
        cmp #AvRec
        beq .fly
        ldy #62
        lda [AtkP],y
        sta MSprite
.fly:   lda MSprite
        cmp #$FFFF
        beq .done
        jsr Fly
.done:  lda MUses               ; thrown itself: it lands by the target
        cmp #2
        bne .ok
        jsr ThrownLands
.ok:    clc
        rts

; The worn weapon of AtkP (the Avatar or a member): its entry - MSprite, MUses, MFamily, MWeapon (the object). Carry set if found.
AtkWeapon:
        stz MPow
        bra .go
.nj:    brl .no
.go:
        lda AtkP
        ldx AtkP+2
        cpx MyBank
        bne .nj
        cmp #AvRec
        bne .mem
        lda #$FFFF
        bra .own
.mem:   sec                     ; a member: its owner code
        sbc #PartyTab
        cmp #512
        bcs .nj
        lsr a
        lsr a
        lsr a
        lsr a
        lsr a
        lsr a
        jsr MemberAt
        jsr MPCode
.own:   sta MOwner
        lda ObjPtr              ; its worn weapon (Other: 1 weapon)
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta T5
        beq .nj
.l:     ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp #$1000+64
        bcc .n
        ldy #14
        lda [ItemPtr],y
        cmp MOwner
        bne .n
        ldy #10
        lda [ItemPtr],y
        cmp #$FFFF
        beq .n
        and #$C000
        cmp #$4000
        bne .n
        lda ItemPtr
        sta MWeapon
        lda ItemPtr+2
        sta MWeapon+2
        ldy #8                  ; its name: in Weapons?
        lda [ItemPtr],y
        sta T4
        ldx #0
.w:     txa
        lsr a
        lsr a
        lsr a
        cmp WpnCount
        bcc .wk
        clc
        rts
.wk:
        lda WpnTab,x
        cmp T4
        beq .got
        txa
        clc
        adc #8
        tax
        bra .w
.got:   lda WpnTab+2,x          ; (its powers in the high byte - b1196)
        pha
        and #$00FF
        sta MUses
        pla
        xba
        and #$00FF
        sta MPow
        lda WpnTab+4,x
        sta MFamily
        lda WpnTab+6,x
        sta MSprite
        sec
        rts
.n:     lda #16
        jsr NextItem
        dec T5
        beq .no
        brl .l
.no:    clc
        rts

; One ammo of family MFamily taken from the party's things ($C800 + family in Other). Carry set if there was none.
TakeAmmo:
        lda MFamily
        ora #$C800
        sta T4
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta T5
        beq .none
.l:     ldy #10
        lda [ItemPtr],y
        cmp T4
        bne .n
        ldy #6
        lda [ItemPtr],y
        and #96+256
        cmp #64
        bne .n
        jsr PartyOwns
        bcc .n
.take:  jsr QtyTakeOne          ; a stack: one of it (qty.s)
        bcs .kept
        ldy #6
        lda [ItemPtr],y
        ora #32
        sta [ItemPtr],y
.kept:  jsr RefreshInventory
        clc
        rts
.n:     lda #16
        jsr NextItem
        dec T5
        bne .l
        lda ObjPtr              ; none worn or carried: inside a bag the party carries (bags in bags too)
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta T5
        beq .none
.l2:    ldy #10
        lda [ItemPtr],y
        cmp T4
        bne .n2
        ldy #6
        lda [ItemPtr],y
        and #32+256
        cmp #256
        bne .n2
        jsr InPartyBag
        bcs .take
.n2:    lda #16
        jsr NextItem
        dec T5
        bne .l2
.none:  sec
        rts

; ItemPtr is inside a bag (256: its bag's place in the list in +14): carry set if the outermost bag is carried by the party.
; ItemPtr kept.
InPartyBag:
        lda ItemPtr
        pha
        lda ItemPtr+2
        pha
        ldx #8                  ; (8 bags deep at most)
.up:    ldy #14
        lda [ItemPtr],y
        cmp ObjCount
        bcs .no
        phx
        jsr ObjAt
        plx
        ldy #6
        lda [ItemPtr],y
        and #32+64+256
        cmp #256
        bne .top
        dex
        bne .up
        bra .no
.top:   cmp #64
        bne .no
        jsr PartyOwns
        bcc .no
        pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        sec
        rts
.no:    pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        clc
        rts

; The thrown weapon (MWeapon) lands on the target's square: on this map, no one's.
ThrownLands:
        lda MWeapon
        sta ItemPtr
        lda MWeapon+2
        sta ItemPtr+2
        lda [DefP]
        sta [ItemPtr]
        ldy #2
        lda [DefP],y
        sta [ItemPtr],y
        ldy #14
        lda #$FFFF
        sta [ItemPtr],y
        ldy #6
        lda [ItemPtr],y
        and #$0EBF
        ora CurBits
        sta [ItemPtr],y
        jmp RefreshInventory

; The missile (MSprite) flies from AtkP to DefP, a square at a time (the view drawn, it over it, put on the screen).
Fly:
        lda [AtkP]
        sta FlX
        ldy #2
        lda [AtkP],y
        sta FlY
        lda #1
        sta NoBlit
.l:     lda [DefP]              ; a step toward the target
        sec
        sbc FlX
        jsr Sign
        clc
        adc FlX
        sta FlX
        ldy #2
        lda [DefP],y
        sec
        sbc FlY
        jsr Sign
        clc
        adc FlY
        sta FlY
        lda FlX                 ; there: done
        cmp [DefP]
        bne .draw
        ldy #2
        lda FlY
        cmp [DefP],y
        beq .end
.draw:  jsr DrawView            ; (not put on the screen: NoBlit)
        jsr ViewCorner
        ldx FlX
        ldy FlY
        jsr CellOnScreen
        bcc .shown
        lda MSprite
        sta SprId
        jsr DrawSprite
.shown: jsr BlitView
        pha                     ; a moment: 3 ticks
        pha
        tool $2503
        pla
        sta FlT
        pla
.w:     pha
        pha
        tool $2503
        pla
        sta T4
        pla
        lda T4
        sec
        sbc FlT
        cmp #3
        bcc .w
        bra .l
.end:   stz NoBlit
        jmp DrawView

; Drop: the thing (DropRec) flies from the Avatar to the cursor's cell before it lands - as the Windows engine's FlyDrop and
; Nuvie's DropEffect (the user, issues.odt 2026-12-14: "see the item fly there when dropped instead of appear there").
DropFly:
        lda PX
        sta DfFrom
        lda PY
        sta DfFrom+2
        lda CurX
        sta DfTo
        lda CurY
        sta DfTo+2
        lda DropRec
        sta ItemPtr
        lda DropRec+2
        sta ItemPtr+2
        ldy #4                  ; its look
        lda [ItemPtr],y
        sta MSprite
        lda AtkP+2              ; (whoever AtkP / DefP were: kept)
        pha
        lda AtkP
        pha
        lda DefP+2
        pha
        lda DefP
        pha
        lda #DfFrom
        sta AtkP
        lda #DfTo
        sta DefP
        lda MyBank
        sta AtkP+2
        sta DefP+2
        jsr Fly
        pla
        sta DefP
        pla
        sta DefP+2
        pla
        sta AtkP
        pla
        sta AtkP+2
        lda #$FFFF
        sta MSprite
        rts

DfFrom:   .dw 0,0
DfTo:     .dw 0,0
NoBlit:   .dw 0
FlX:      .dw 0
FlY:      .dw 0
FlT:      .dw 0
MSprite:  .dw $FFFF
MUses:    .dw 0
MPow:     .dw 0                 ; the worn weapon's powers (b1196 - combat.s BlowPowers)
MFamily:  .dw 0
MOwner:   .dw 0
MWeapon:  .dd 0
WpnCount: .dw 0
WpnTab:   .ds 64*8
