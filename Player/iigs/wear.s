; Sandcastle RPG Maker - Apple IIgs player: wearing weapons and armour, as the Windows Ultima 6 engine's body slots
; (HUD Editor > Body Slot pieces; U6GameWindow.U6Verbs.cs Readies / Unreadies). A worn thing is carried (64) with its
; slot (EquipmentSlot + 1) in the flags' top 4 bits, drawn in that slot's piece; the grid's cursor reaches it after the
; pack's things. Use on a weapon or armour in the pack: readied in its slot (what was there goes back to the pack) -
; "{1} readies {0}."; Use on a worn one: "{1} puts away {0}.". A weapon's or armour's Other: 1 weapon / 2 armour (bits
; 14-15), its slot (10-13), reach 1/2/4/8 (8-9), damage or armour points (0-7). The Avatar's weapon damage and reach:
; the worn weapon's (none: bare hands); its armour: all worn armour's points.

W_READIES = 51
W_UNREADIES = 52

; GAME.DAT: the body slots (after the party's most).
ParseSlots:
        lda [Ptr]
        sta SlotCount
        lda #2
        jsr AddPtr
        ldy #0
        ldx #0
.l:     cpx SlotCount
        bcs .d
        lda [Ptr],y
        sta SlotTab,y
        iny
        iny
        lda [Ptr],y
        sta SlotTab,y
        iny
        iny
        lda [Ptr],y
        sta SlotTab,y
        iny
        iny
        inx
        bra .l
.d:     tya
        jsr AddPtr
        jmp ParseSpells         ; (magic.s)

; ItemPtr = the thing worn in slot A (carry set), else carry clear.
WornIn:
        xba
        asl a
        asl a
        asl a
        asl a
        and #$F000
        ora #64
        sta WSlot
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta WN
        beq .no
.l:     ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp WSlot
        bne .nw
        ldy #14                 ; the shown member's (owner.s)
        lda [ItemPtr],y
        cmp CurOwner
        beq .yes
.nw:
        lda #16
        jsr NextItem
        dec WN
        bne .l
.no:    clc
        rts
.yes:   sec
        rts

; WsTab: each body slot's worn thing (the shown member's; the first in the objects, as WornIn), 0 none - one look at the objects.
WornScan:
        ldx #0
.c:     stz WsTab,x
        inx
        inx
        cpx #64
        bcc .c
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta WN
        beq .o
.l:     ldy #6
        lda [ItemPtr],y
        bit #$F000
        beq .n                  ; not worn
        and #96+256
        cmp #64                 ; carried, not gone, not in a bag
        bne .n
        ldy #14
        lda [ItemPtr],y
        cmp CurOwner
        bne .n
        ldy #6
        lda [ItemPtr],y
        xba
        lsr a
        lsr a
        and #$003C              ; the slot x 4
        tax
        lda WsTab,x
        ora WsTab+2,x
        bne .n                  ; (the first one, as WornIn)
        lda ItemPtr
        sta WsTab,x
        lda ItemPtr+2
        sta WsTab+2,x
.n:     lda #16
        jsr NextItem
        dec WN
        bne .l
.o:     rts
WsTab:   .ds 64

; Slot WK (ShowWorn: CellX, CellY its place, WornSlot its code) set to hide or change while two-handed (CovTab), empty, and a
; two-handed thing worn in another slot: its picture drawn in its place (the HUD there without it / with the other sprite).
; Carry set: covered - not drawn as a slot, no cursor stop.
SlotCovered:
        lda WK
        asl a
        asl a
        tax
        cpx CovT
        bcs .no
        lda CovTab,x
        beq .no
        lda CovTab+2,x
        sta ScSpr
        lda WornSlot            ; something worn here: as ever
        and #$000F
        asl a
        asl a
        tax
        lda WsTab,x
        ora WsTab+2,x
        bne .no
        ldx #0                  ; a two-handed thing worn in any slot?
.f:     lda WsTab+2,x
        ora WsTab,x
        beq .nx
        lda WsTab,x
        sta ItemPtr
        lda WsTab+2,x
        sta ItemPtr+2
        phx
        ldy #8
        lda [ItemPtr],y
        jsr SlotRuleOf          ; (qty.s) minus: two-handed
        plx
        cmp #0
        bmi .yes
.nx:    inx
        inx
        inx
        inx
        cpx #64
        bcc .f
.no:    clc
        rts
.yes:   lda ScSpr
        cmp #$FFFF
        beq .drawn
        sta SprId
        jsr DrawPic
.drawn: sec
        rts
ScSpr:  .dw 0

; After the pack's things in the grid: each slot's worn thing, drawn in its place, listed for the cursor.
ShowWorn:
        jsr WornScan            ; every slot's worn thing in one look at the objects (was a look per slot - 15 x every object)
        lda #1                  ; (a bag open too: the body slots stay listed - Windows' panel cells, Move from a bag readies)
        sta WornMode
        stz WK
.l:     lda WK
        cmp SlotCount
        bcs .d
        asl a
        sta T4
        asl a
        clc
        adc T4                  ; 6 bytes each
        tax
        lda SlotTab+2,x         ; the slot as the HUD shows it empty
        sta RX
        sta CellX
        lda SlotTab+4,x
        sta RY
        sta CellY
        lda GridCell
        sta RW
        sta RH
        lda SlotTab,x
        sta WornSlot
        jsr RestoreRect
        jsr SlotCovered         ; hidden / another picture while a two-handed weapon is held elsewhere (HUD Editor): no cursor stop
        bcc .nc
        brl .n
.nc:    lda WornSlot            ; (WornScan's table: WornIn for this slot)
        and #$000F
        asl a
        asl a
        tax
        lda WsTab,x
        ora WsTab+2,x
        beq .empty
        lda WsTab,x
        sta ItemPtr
        lda WsTab+2,x
        sta ItemPtr+2
        jsr ShowOne
.n:     inc WK
        bra .l
.empty: jsr AddEmpty            ; an empty slot: in the list all the same - the cursor stops there (Windows' panel cells: every
        bra .n                  ; body slot), Move readies into it (inventory.s)
.d:     stz WornMode
        stz WornSlot
.out:   rts

; The portrait view: the worn things listed too (not drawn).
CountWorn:
        lda OpenBag
        cmp #$FFFF
        bne .out
        stz WK
.l:     lda WK
        cmp SlotCount
        bcs .out
        asl a
        sta T4
        asl a
        clc
        adc T4
        tax
        lda SlotTab,x
        jsr WornIn
        bcc .n
        jsr CountOne
.n:     inc WK
        bra .l
.out:   rts

; Use on a weapon or armour in the grid (GridRec; its name written).
WearUse:
        jsr NewLine
        stz Mode
        lda GridRec
        sta Src
        lda GridRec+2
        sta Src+2
        ldy #6
        lda [Src],y
        and #$F000
        beq .ready
        lda [Src],y             ; worn: back to the pack
        and #$0FFF
        sta [Src],y
        lda Src                 ; Unequip (hist.s)
        sta ItemPtr
        lda Src+2
        sta ItemPtr+2
        lda #H_UNEQUIP
        jsr HistWorn
        lda #T_UNEQUIPPED       ; its On Unequip (ownev.s)
        sta EquipTrig
        lda #W_UNREADIES
        bra WearSaid
.ready: lda Src                 ; Ultima 6: what is worn and held at most their Strength (weights.s, b847)
        sta ItemPtr
        lda Src+2
        sta ItemPtr+2
        jsr IndexOf
        jsr WearWeightOk
        bcs .wok
        jsr RefreshInventory
        jmp PromptLine
.wok:   jsr WearSlot            ; into its slot, a hand if it has none (fight2.s): what is there goes back to the pack
        bne .slot
        jsr RefreshInventory
        lda #9                  ; Not possible.
        jsr Format
        jmp PromptLine
.slot:  sta WK
        jsr WornIn
        bcc .free
        ldy #6
        lda [ItemPtr],y
        and #$0FFF
        sta [ItemPtr],y
        lda #H_UNEQUIP          ; (hist.s)
        jsr HistWorn
.free:  jsr OutOfBag            ; (fight2.s)
        lda WK
        xba
        asl a
        asl a
        asl a
        asl a
        and #$F000
        ldy #6
        ora [Src],y
        sta [Src],y
        lda Src                 ; Equip (hist.s)
        sta ItemPtr
        lda Src+2
        sta ItemPtr+2
        lda #H_EQUIP
        jsr HistWorn
        lda #T_EQUIPPED         ; its On Equip (ownev.s)
        sta EquipTrig
        lda #W_READIES
WearSaid:
        pha
        lda Src                 ; {0} the thing
        sta ItemPtr
        lda Src+2
        sta ItemPtr+2
        ldy #8
        lda [ItemPtr],y
        sta EquipName
        jsr NameNumber
        stz InvSel
        jsr RefreshInventory
        pla
        jsr Format
        jsr HpChanged
        jsr PromptLine
        ; then its On Equip / On Unequip Common Event (b806, issues.odt: they never ran on the IIgs) - after the words, as Windows
        lda GridRec
        sta ItemPtr
        lda GridRec+2
        sta ItemPtr+2
        lda EquipName
        ldx EquipTrig
        jmp ObjEvent

; Move's second pick on a body slot (GridSlot: EquipmentSlot + 1): the thing moved (MoveIdx) readied there if it goes there - a
; weapon's or armour's own slot, or a hand (Windows TryEquipInSlot: "only in a hand, or its own slot"); what was there goes back
; to the pack. "{1} readies {0}." and its On Equip, as Use.
ReadyIn:
        stz Mode
        lda MoveIdx             ; Ultima 6: what is worn and held at most their Strength (weights.s, b847)
        jsr WearWeightOk
        bcs .wok
        jsr RefreshInventory
        jmp PromptLine
.wok:   lda MoveIdx
        jsr ObjAt
        ldy #8                  ; its rule (two-handed; ammo's and a bag's own slot - Object / Container Editor)
        lda [ItemPtr],y
        jsr SlotRuleOf
        sta RdRule
        lda MoveIdx
        jsr ObjAt
        ldy #10
        lda [ItemPtr],y
        cmp #$FFFF
        beq .rule
        sta RdOther
        and #$FC00              ; ammo ($C800 + its family): its slot from the rule
        cmp #$C800
        beq .rule
        lda RdOther
        and #$C000              ; a weapon, armour, a spellbook: its own slot
        beq .rule
        lda RdOther
        xba
        lsr a
        lsr a
        and #$000F
        cmp GridSlot
        beq .fits
.rule:  lda RdRule
        and #$000F
        beq .hand
        cmp GridSlot
        beq .fits
.hand:  lda GridSlot
        cmp #10                 ; the right hand (EquipmentSlot.RightHand + 1)
        beq .fits
        cmp #11                 ; the left hand
        beq .fits
.no:    lda #$FFFF
        sta MoveIdx
        jsr RefreshInventory
        lda #9                  ; Not possible.
        jsr Format
        jmp PromptLine
.fits:  lda RdRule              ; two hands (Windows TryEquipInSlot): a two-handed thing only in the right hand, the left free
        bpl .one
        lda GridSlot
        cmp #11
        beq .no
        cmp #10
        bne .one
        lda #11
        jsr WornIn
        bcs .no
.one:   lda GridSlot            ; and nothing into the left hand while the right holds a two-handed one
        cmp #11
        bne .wt
        lda #10
        jsr WornIn
        bcc .wt
        ldy #8
        lda [ItemPtr],y
        jsr SlotRuleOf
        bmi .no
.wt:    lda MoveIdx             ; weight (drag.cc Check_weight): from the map or another member - can the member carry it?
        jsr ObjAt
        ldy #6
        lda [ItemPtr],y
        and #256
        bne .ok                 ; (in a bag carried here)
        lda [ItemPtr],y
        and #64
        beq .chk                ; on the map
        ldy #14
        lda [ItemPtr],y
        cmp CurOwner
        beq .ok
.chk:   lda MoveIdx
        ldx CurOwner
        jsr WeightCheck
        bcs .ok
        lda #$FFFF              ; (too heavy: said)
        sta MoveIdx
        jsr RefreshInventory
        jmp PromptLine
.ok:    lda GridSlot            ; what is there: back to the pack
        jsr WornIn
        bcc .free
        lda MoveIdx             ; (it is the thing itself: nothing to do but say so)
        pha
        jsr IndexOf
        sta WK
        pla
        cmp WK
        beq .free
        ldy #6
        lda [ItemPtr],y
        and #$0FFF
        sta [ItemPtr],y
        lda #H_UNEQUIP          ; (hist.s)
        jsr HistWorn
.free:  jsr LeaveMap            ; (off the map, if it was picked there - verbs.s)
        lda MoveIdx
        jsr ObjAt
        ldy #6                  ; carried by the shown member, out of any bag, worn in the slot
        lda [ItemPtr],y
        and #$0EFF
        ora #64
        sta [ItemPtr],y
        lda GridSlot
        xba
        asl a
        asl a
        asl a
        asl a
        and #$F000
        ora [ItemPtr],y
        sta [ItemPtr],y
        ldy #14
        lda CurOwner
        sta [ItemPtr],y
        lda ItemPtr
        sta Src
        sta GridRec
        lda ItemPtr+2
        sta Src+2
        sta GridRec+2
        lda #H_EQUIP            ; Equip (hist.s)
        jsr HistWorn
        lda #$FFFF
        sta MoveIdx
        lda #T_EQUIPPED         ; its On Equip (ownev.s)
        sta EquipTrig
        lda #W_READIES
        jmp WearSaid

EquipName: .dw 0
EquipTrig: .dw 0

; The Avatar's weapon damage, reach and armour from what it wears.
RecalcGear:
        lda #$FFFF
        sta GearOwner
        jsr GearOf
        lda GWeapon
        sta AvRec+C_WEAPON
        lda GReach
        sta AvRec+C_REACH
        lda GArmour
        sta AvRec+C_ARMOUR
        lda WP                  ; its worn magic's stats (worn.s)
        pha
        lda WP+2
        pha
        lda #AvRec
        sta WP
        lda MyBank
        sta WP+2
        lda #0
        jsr MagicApply
        pla
        sta WP+2
        pla
        sta WP
        jmp MembersGear         ; (owner.s)

; GWeapon, GReach, GArmour: what GearOwner wears.
GearOf:
        jsr MagicClear          ; worn magic (worn.s)
        stz GWeapon
        lda #1
        sta GReach
        stz GArmour
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta WN
        beq .d
.l:     ldy #6
        lda [ItemPtr],y
        and #$F000+96+256
        cmp #$1000+64
        bcc .n
        and #$0FFF
        cmp #64
        bne .n
        ldy #14
        lda [ItemPtr],y
        cmp GearOwner
        bne .n
        jsr WornMagic           ; its magic counted (worn.s)
        ldy #10
        lda [ItemPtr],y
        cmp #$FFFF
        beq .n
        sta T4
        and #$C000
        cmp #$4000
        bne .arm
        lda T4                  ; a weapon: its damage, its reach
        and #$00FF
        sta GWeapon
        lda T4
        xba
        and #$0003
        tax
        lda ReachTab,x
        sta GReach
        bra .n
.arm:   cmp #$8000
        bne .n
        lda T4
        and #$00FF
        clc
        adc GArmour
        sta GArmour
.n:     lda #16
        jsr NextItem
        dec WN
        bne .l
.d:     jmp MagicGear           ; the magic's defense and reach (worn.s)

SlotCount: .dw 0
SlotTab:  .ds 96
WornMode: .dw 0
WSlot:    .dw 0
WN:       .dw 0
WK:       .dw 0
GWeapon:  .dw 0
GearOwner: .dw $FFFF
GReach:   .dw 1
GArmour:  .dw 0
ReachTab: .dw 1,2,4,8
RdRule:   .dw 0
RdOther:  .dw 0
InvSlot:  .ds 192                ; each grid entry's body slot (0: none)
WornSlot: .dw 0
GridSlot: .dw 0
InvRX:    .ds 192
InvRY:    .ds 192
