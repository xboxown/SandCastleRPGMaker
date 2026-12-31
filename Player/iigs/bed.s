; Sandcastle RPG Maker - Apple IIgs player: beds and bedrolls, as the Windows Ultima 6 engine (U6GameWindow.Beds.cs,
; .Travel.cs UseBedroll / AskHowLongToSleep / SleepTheHoursAway): Use on a bed (or a bedroll laid on the ground) walks the
; Avatar up to it; with foes about: "We cannot rest with foes about!"; a bed that asks: its question, 0-9 hours typed
; (0 or Esc: its cancel line, no sleep; else at least its fewest, at most its most); a bedroll that doesn't ask: its own
; hours (or till dawn). Then the rest itself (stats.s DoRest: mealtime, the hours, healing) with no guard. A bedroll
; in the pack: "I should put it down first.". Sleep On Bed (EXT 8): the same with the bed nearest the Avatar.
; Special kind 12 (a bed): +1 flags (1 asks the hours, 2 a bedroll, 4 till dawn), +2 its question ($FFFF: "How many
; hours?"), +4 fewest, +5 most, +6 own hours, +7 its cancel line ($FFFF none), +9 how many sleeper looks, +10 the pairs
; (its look, its look with someone asleep in it).
; b845 (the user, issues.odt 2026-12-14 - as the Windows engine now): Use on a bed in play rests as the Rest verb does
; (R: refused with foes or others near, the hours 0-9, who guards); a bed not ticked to ask: just walked up to.

SP_BED     = 12
W_PUTDOWN  = 116
W_FOESREST = 117
W_ECHO     = 118

; Use on a bed or bedroll at ItemPtr (SpRec its record). Carry set (done).
BedUse:
        ldy #6
        lda [ItemPtr],y
        and #64                 ; carried: only a bedroll, and it must be put down
        beq .laid
        lda #W_PUTDOWN
        jsr PrintSaid
        jmp BdEnd
.laid:  lda ItemPtr              ; (the bed, for "can't get to it" - b1147)
        sta >BdThe
        lda ItemPtr+2
        sta >BdThe+2
        lda [ItemPtr]
        sta >BdCx
        ldy #2
        lda [ItemPtr],y
        sta >BdCy
        lda [ItemPtr]           ; up to it
        sta AcA
        sta AcA0
        ldy #2
        lda [ItemPtr],y
        sta AcB
        lda #AvRec
        sta WP
        lda MyBank
        sta WP+2
        lda PX
        sta AvRec
        lda PY
        sta AvRec+2
        jsr AcBeside            ; (acts.s)
        jsr DrawView
        jsr SeatReach           ; not got beside it: "You can't get to ... from here." (gcmore.s - b1147)
        bcc .rch
        jmp BdEnd
.rch:   jsr FoesNear            ; (stats.s)
        bcc .calm
        lda #W_FOESREST
        jsr PrintSaid
        jmp BdEnd
.calm:  lda BdEvent              ; a bed used in play (not Sleep On Bed): Ultima 6's Rest
        bne .old
        lda SpRec+1
        and #2
        bne .old
        lda SpRec+1
        and #1
        bne .rest
        jmp BdEnd
.rest:  jmp StartRest           ; (stats.s)
.old:   lda SpRec+1
        and #1
        beq .own
        lda SpRec+2             ; its question
        cmp #$FFFF
        bne .q
        lda #W_HOURS
        jsr PrintSaid
        bra .ask
.q:     jsr BdSay
.ask:   jsr BdHours             ; A = 0-9
        cmp #0
        bne .h
        lda SpRec+7             ; no sleep: its cancel line
        cmp #$FFFF
        beq .nl
        pha
        jsr NewLine
        pla
        jsr BdSay
.nl:    jmp BdEnd
.h:     sta RestH
        lda SpRec+4             ; at least its fewest, at most its most
        and #$00FF
        cmp RestH
        bcc .mx
        sta RestH
.mx:    lda SpRec+5
        and #$00FF
        beq .go
        cmp RestH
        bcs .go
        sta RestH
        bra .go
.own:   lda SpRec+1             ; a bedroll that doesn't ask: its hours, or till dawn
        and #4
        beq .oh
        lda #30                 ; (6 - hour + 24) mod 24, 0: 24
        sec
        sbc Hour
        cmp #24
        bcc .dw
        sbc #24
.dw:    cmp #0
        bne .set
        lda #24
        bra .set
.oh:    lda SpRec+6
        and #$00FF
        bne .set
        lda #8
.set:   sta RestH
.go:    lda #$FFFF              ; no guard
        sta RGuard
        lda #W_NOONE
        asl a
        asl a
        tax
        lda WordTab,x
        sta RGName
        lda WordTab+2,x
        sta RGName+2
        jsr NewLine
        jsr DoRest              ; (stats.s)
        sec
        rts

; ---- a bed with someone asleep in it (Nuvie's U6Actor::wt_sleep: the bed's "person sleeping" frame, the sleeper hidden) ----

; Src = the record of the object at ItemPtr if it is a bed with sleeper looks: carry set, A = how many pairs (Src changed).
BedLooks:
        ldy #10
        lda [ItemPtr],y
        and #$F000
        cmp #$D000
        bne .no
        lda [ItemPtr],y
        and #$0FFF
        cmp SpCount
        bcs .no
        asl a
        tay
        lda SpOffs
        sta Src
        lda SpOffs+2
        sta Src+2
        lda [Src],y
        clc
        adc SpBlob
        sta Src
        lda SpBlob+2
        adc #0
        sta Src+2
        lda [Src]
        and #$00FF
        cmp #SP_BED
        bne .no
        ldy #9
        lda [Src],y
        and #$00FF
        beq .no
        sec
        rts
.no:    clc
        rts

; DrawCharacters (main.s), a sleeper at ItemPtr: a bed with sleeper looks under it shows the sleeper in it (its record's
; look changed) - carry set: the sleeper isn't drawn. ItemPtr kept.
SleptInBed:
        lda T4
        pha
        lda T5
        pha
        lda CP
        pha
        lda CP+2
        pha
        lda Src
        pha
        lda Src+2
        pha
        lda ItemPtr
        sta SbChr
        lda ItemPtr+2
        sta SbChr+2
        lda [ItemPtr]
        sta SbX
        ldy #2
        lda [ItemPtr],y
        sta SbY
        stz SbI
        stz SbHit
.l:     lda SbI
        cmp ObjCount
        bcs .done
        jsr SbObj               ; ItemPtr = object SbI
        ldy #6                  ; on this map, not carried
        lda [ItemPtr],y
        and #$F000+96+256
        cmp CurBits
        bne .n
        lda [ItemPtr]           ; the sleeper on it: its cell or the one left of / above it
        sec
        sbc SbX
        cmp #2
        bcs .n
        ldy #2
        lda [ItemPtr],y
        sec
        sbc SbY
        cmp #2
        bcs .n
        jsr BedLooks
        bcc .n
        sta SbN
        ldy #10
.p:     lda [Src],y             ; its look: the look with the sleeper
        sta T4
        iny
        iny
        lda [Src],y
        sta T5
        iny
        iny
        phy
        ldy #4
        lda [ItemPtr],y
        cmp T5
        beq .in                 ; already
        cmp T4
        bne .np
        lda T5
        sta [ItemPtr],y
.in:    ply
        lda #1
        sta SbHit
        bra .done
.np:    ply
        dec SbN
        bne .p
.n:     inc SbI
        bra .l
.done:  lda SbChr
        sta ItemPtr
        lda SbChr+2
        sta ItemPtr+2
        pla
        sta Src+2
        pla
        sta Src
        pla
        sta CP+2
        pla
        sta CP
        pla
        sta T5
        pla
        sta T4
        lda SbHit
        cmp #1                  ; carry set: in a bed
        rts

; ItemPtr = object SbI (16 bytes each; past 64 KB the bank too).
SbObj:
        lda SbI
        stz SbHi
        asl a
        asl a
        asl a
        rol SbHi
        asl a
        rol SbHi
        clc
        adc ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        adc SbHi
        sta ItemPtr+2
        rts

; DrawObjects (main.s), the object at ItemPtr: a bed showing a sleeper in it with no one asleep on it any more - its own
; look back. ItemPtr kept.
BedAwake:
        lda T4
        pha
        lda T5
        pha
        lda CP
        pha
        lda CP+2
        pha
        lda Src
        pha
        lda Src+2
        pha
        jsr BedLooks
        bcc .out
        sta SbN
        ldy #10
.p:     lda [Src],y
        sta T4
        iny
        iny
        lda [Src],y
        sta T5
        iny
        iny
        phy
        ldy #4
        lda [ItemPtr],y
        cmp T5
        beq .slept
        ply
        dec SbN
        bne .p
        bra .out
.slept: ply
        lda ChrPtr              ; anyone asleep on it?
        sta CP
        lda ChrPtr+2
        sta CP+2
        lda ChrCount
        sta SbN
.c:     lda SbN
        beq .back
        ldy #6
        lda [CP],y
        and #16+4               ; asleep, not dead
        cmp #16
        bne .nc
        lda [ItemPtr]
        sec
        sbc [CP]
        cmp #2
        bcs .nc
        ldy #2
        lda [ItemPtr],y
        sec
        sbc [CP],y
        cmp #2
        bcc .out                ; still asleep in it
.nc:    jsr NextCP              ; (schedule.s)
        dec SbN
        bra .c
.back:  ldy #4                  ; its own look again
        lda T4
        sta [ItemPtr],y
.out:   pla
        sta Src+2
        pla
        sta Src
        pla
        sta CP+2
        pla
        sta CP
        pla
        sta T5
        pla
        sta T4
        rts

; ---- containers' looks by state (GAME.DAT version 80 - Container Editor, Ultima 6; Nuvie's chest frames) ----
; BxTab: 8 words each - world, locked, magically locked, open sprites, then the same four icons ($FFFF none).

; DrawObjects (main.s): the object at ItemPtr - a box's look by its state, a bed's sleeper.
ObjLooks:
        jsr BoxLook
        jmp BedAwake

; X = the BxTab entry (bytes) of the container at ItemPtr (its sprite one of the entry's four): carry set.
BoxEntry:
        ldy #6
        lda [ItemPtr],y
        and #128
        beq .no
        ldy #4
        lda [ItemPtr],y
        sta BxS
        ldx #0
        lda BxCount
        sta BxN
.e:     lda BxN
        beq .no
        lda BxS
        cmp BxTab,x
        beq .yes
        cmp BxTab+2,x
        beq .yes
        cmp BxTab+4,x
        beq .yes
        cmp BxTab+6,x
        beq .yes
        txa
        clc
        adc #16
        tax
        dec BxN
        bra .e
.yes:   sec
        rts
.no:    clc
        rts

; The container at ItemPtr: its sprite and icon by its flags - magically locked (2048), locked (8), open (16, or the bag open
; in the grid) - each look only if it has one, else the next; else its world look. ItemPtr kept.
BoxLook:
        phx
        phy
        jsr TrapIcon            ; a trap: its real icon (its facing was in the icon's place on the map)
        jsr BoxEntry
        bcc .out
        stx BxE
        ldy #6
        lda [ItemPtr],y
        sta BxF
        ldy #0                  ; which column: 0 world, 2 locked, 4 magic, 6 open
        and #2048
        beq .nm
        lda BxTab+4,x
        cmp #$FFFF
        beq .nm
        ldy #4
        bra .set
.nm:    lda BxF
        and #8
        beq .nl
        lda BxTab+2,x
        cmp #$FFFF
        beq .set                ; (locked with no locked look: its world look - never open)
        ldy #2
        bra .set
.nl:    lda BxF
        and #16
        bne .op
        lda BxF                 ; carried: the bag open in the grid
        and #64+256
        beq .set
        jsr IndexOf
        cmp OpenBag
        bne .set
.op:    ldx BxE
        lda BxTab+6,x
        cmp #$FFFF
        beq .set
        ldy #6
.set:   sty BxC
        tya
        clc
        adc BxE
        tax
        lda BxTab,x             ; the sprite
        cmp #$FFFF
        beq .out
        ldy #4
        sta [ItemPtr],y
        lda BxTab+8,x           ; the icon
        cmp #$FFFF
        beq .out
        ldy #12
        sta [ItemPtr],y
.out:   ply
        plx
        rts

; A trap at ItemPtr whose icon word is still its facing (0-3, floor.s): its own icon (TrIcoTab by name) put there.
TrapIcon:
        ldy #12
        lda [ItemPtr],y
        cmp #4
        bcs .out
        ldy #8
        lda [ItemPtr],y
        ldx #0
        ldy TrIcoN
.f:     cpy #0
        beq .out
        cmp TrIcoTab,x
        beq .hit
        inx
        inx
        inx
        inx
        dey
        bra .f
.hit:   lda TrIcoTab+2,x
        ldy #12
        sta [ItemPtr],y
.out:   rts

TrIcoN:  .dw 0
TrIcoTab:    .ds 32*4

; Use on a box on the map (verbs.s UseContainer): one with an Open Sprite opens (16 on - carry clear: it spills) or, open,
; shuts again (carry set: done). None: carry clear (it spills, as ever).
BoxOpenToggle:
        jsr BoxEntry
        bcc .spill
        lda BxTab+6,x
        cmp #$FFFF
        beq .spill
        ldy #6
        lda [ItemPtr],y
        eor #16
        sta [ItemPtr],y
        and #16
        php
        jsr BoxLook
        jsr DrawView
        plp
        bne .spill              ; opened just now: what is inside spills out
        sec
        rts
.spill: clc
        rts

; ---- solid things bigger than a square (GAME.DAT version 80; the Windows engine's FootprintAt) ----
; MakeOcc (main.s): the solid object at ItemPtr marks every square of its footprint in OccPtr (FpTab by its name: dx0, dx1,
; dy0, dy1 around where it stands); not in the table: its own square. Squares off the map are left alone. ItemPtr kept.
OccMark:
        lda [ItemPtr]
        sta FpX
        ldy #2
        lda [ItemPtr],y
        sta FpY
        jsr FpFind
        bra OccMk2
; FpX0, FpX1, FpY0, FpY1: the squares the thing at ItemPtr covers, around where it stands
FpFind: stz FpX0
        stz FpX1
        stz FpY0
        stz FpY1
        ldy #8
        lda [ItemPtr],y
        ldx #0
        ldy FpCount
.f:     cpy #0
        beq .o
        cmp FpTab,x
        beq .hit
        pha
        txa
        clc
        adc #10
        tax
        pla
        dey
        bra .f
.hit:   lda FpTab+2,x
        sta FpX0
        lda FpTab+4,x
        sta FpX1
        lda FpTab+6,x
        sta FpY0
        lda FpTab+8,x
        sta FpY1
.o:     rts
OccMk2:
.go:    lda FpY0
        sta FpDy
.row:   lda FpX0
        sta FpDx
.col:   lda FpX
        clc
        adc FpDx
        bmi .skip               ; off the map
        cmp MapW
        bcs .skip
        tax
        lda FpY
        clc
        adc FpDy
        bmi .skip
        cmp MapH
        bcs .skip
        tay
        jsr OccAt
        sep #$20
        .a8
        lda [Ptr]
        ora #1
        sta [Ptr]
        rep #$20
        .a16
.skip:  lda FpDx
        cmp FpX1
        beq .ncol
        inc FpDx
        bra .col
.ncol:  lda FpDy
        cmp FpY1
        beq .done
        inc FpDy
        bra .row
.done:  rts

FpCount:  .dw 0
FpTab:    .ds 64*10
FpX:      .dw 0
FpY:      .dw 0
FpX0:     .dw 0
FpX1:     .dw 0
FpY0:     .dw 0
FpY1:     .dw 0
FpDx:     .dw 0
FpDy:     .dw 0

BxCount:  .dw 0
BxTab:    .ds 32*16
BxS:      .dw 0
BxN:      .dw 0
BxE:      .dw 0
BxF:      .dw 0
BxC:      .dw 0

SbChr:    .dd 0
SbX:      .dw 0
SbY:      .dw 0
SbI:      .dw 0
SbN:      .dw 0
SbHi:     .dw 0
SbHit:    .dw 0

; Done: the prompt (not in an event's command).
BdEnd:  lda BdEvent
        bne .e
        jsr PromptLine
.e:     sec
        rts

; A = a text's name number: written (wrapped).
BdSay:
        jsr NameNumber
        lda #W_ECHO
        jmp Format

; A = the hours typed: 0-9 (Esc: 0).
BdHours:
.l:     pha
        pea $0028               ; key down, auto-key
        pea #bank(EvRec)
        pea #EvRec
        tool $0A06              ; GetNextEvent
        pla
        beq .l
        lda EvMsg
        and #$007F
        cmp #$1B
        beq .esc
        cmp #'0'
        bcc .l
        cmp #'9'+1
        bcs .l
        sta RestCh
        sec
        sbc #'0'
        pha
        lda #RestCh
        jsr PrintMine           ; the figure typed
        pla
        rts
.esc:   lda #0
        rts

; EXT 8 BED (2 bytes): Sleep On Bed - the bed or bedroll on this map nearest the Avatar.
XtBedCmd:
        lda ObjPtr
        sta ItemPtr
        lda ObjPtr+2
        sta ItemPtr+2
        lda ObjCount
        sta BdN
        lda #$FFFF
        sta BdBest
        stz BdAt+2
.l:     lda BdN
        beq .found
        ldy #6
        lda [ItemPtr],y
        and #32+64+256
        bne .n
        lda [ItemPtr],y
        and #$F000
        cmp CurBits
        bne .n
        jsr IsSpecial           ; (crafting.s)
        bcc .n
        cmp #SP_BED
        bne .n
        lda [ItemPtr]           ; how far
        sec
        sbc PX
        jsr AbsX
        sta T5
        ldy #2
        lda [ItemPtr],y
        sec
        sbc PY
        jsr AbsY
        clc
        adc T5
        cmp BdBest
        bcs .n
        sta BdBest
        lda ItemPtr
        sta BdAt
        lda ItemPtr+2
        sta BdAt+2
.n:     lda #16
        jsr NextItem
        dec BdN
        bra .l
.found: lda BdAt+2
        beq .done
        lda BdAt
        sta ItemPtr
        lda BdAt+2
        sta ItemPtr+2
        jsr IsSpecial
        lda #1
        sta BdEvent
        jsr BedUse
        stz BdEvent
.done:  lda #2
        jmp Next

BdEvent:  .dw 0
BdN:      .dw 0
BdBest:   .dw 0
BdAt:     .dw 0,0
