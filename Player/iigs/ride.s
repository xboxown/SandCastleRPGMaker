; Sandcastle RPG Maker - Apple IIgs player: Ultima 6 mode's vehicles (list item 64), as the Windows Ultima 6 engine
; (U6GameWindow.Ride.cs): a ship, a skiff, a balloon, a horse - one object. Use on it beside it: (with its deed, if it needs
; one) you board it - you stand where it stood, drawn in its Boarded look for the way you face (its Moving look a moment
; after each step), the party aboard out of sight. Land goes where one can walk, Ocean over water only, Flight anywhere.
; Use on yourself: off, beside it (never onto water) - it stays there, facing the way it went.
; Special kind 16 (34 bytes): kind (byte: 0 land, 1 ocean, 2 flight), its looks - empty south, north, east, west; boarded
; x 4; moving x 4 (words, $FFFF unset) -, the deed's name ($FFFF none), the words without it (a code: a Show Text - b852), board sound,
; leave sound. Boarded, the object is flagged 16 + 32 (gone from the map, kept in saves): a loaded game rides again.

SP_RIDE = 16
W_SAY0   = 131
W_NOLAND = 132

; Use on a vehicle at ItemPtr (SpRec its record). Carry set.
RideUse:
        lda RideObj
        cmp #$FFFF
        beq .deed
        sec                     ; (riding already)
        rts
.deed:  lda SpRec+26            ; its deed, carried by the party?
        cmp #$FFFF
        beq .go
        ldx ItemPtr             ; the boat's record, kept: CountItem walks the things with ItemPtr (b903 - boarded at
        phx                     ; the wrong place, the user's issues.odt 2026-12-22)
        ldx ItemPtr+2
        phx
        jsr CountItem
        plx
        stx ItemPtr+2
        plx
        stx ItemPtr
        cmp #0
        bne .go
        lda SpRec+28            ; its words: a Show Text of their own (a code - any length, paged; b852)
        tay
        lda #18
        ldx #$FFFE
        jsr QueueEvent          ; (events.s)
        jsr RunQueue
        sec
        rts
.go:    jsr IndexOf             ; aboard
        sta RideObj
        ldy #10
        lda [ItemPtr],y
        and #$0FFF
        sta RideSp
        lda [ItemPtr]           ; you stand where it stood
        sta PX
        ldy #2
        lda [ItemPtr],y
        sta PY
        ldy #6                  ; gone from the map while you ride (16: boarded)
        lda [ItemPtr],y
        ora #32+16
        sta [ItemPtr],y
        jsr MakeOccAgain        ; (spells2.s)
        lda SpRec+30
        jsr RdSound
        jsr DrawView
        jsr PromptLine
        sec
        rts

; Use on yourself while riding: off, beside it. Carry set if riding (done).
RideLeave:
        lda RideObj
        cmp #$FFFF
        bne .r
        clc
        rts
.r:     ldx #0
.l:     cpx #16
        bcc .t
        lda #W_NOLAND           ; nowhere to get off
        jsr Format
        jsr PromptLine
        sec
        rts
.t:     lda PX
        clc
        adc RdDX,x
        sta RdNX
        lda PY
        clc
        adc RdDY,x
        sta RdNY
        phx
        ldx RdNX
        ldy RdNY
        jsr MapTile
        plx
        cmp #$FFFF
        beq .n
        tay
        lda [FlagsPtr],y
        and #3
        cmp #1                  ; ground one can walk, not water
        bne .n
        phx
        ldx RdNX
        ldy RdNY
        jsr OccAt
        plx
        and #3
        beq .off
.n:     inx
        inx
        bra .l
.off:   lda RideObj             ; it stays where you got off, facing your way
        jsr ObjAt
        lda RideSp
        jsr CopySpec
        lda PX
        sta [ItemPtr]
        ldy #2
        lda PY
        sta [ItemPtr],y
        lda Facing
        and #3
        asl a
        tax
        lda SpRec+2,x
        cmp #$FFFF
        beq .nl
        ldy #4
        sta [ItemPtr],y
.nl:    ldy #6
        lda [ItemPtr],y
        and #$FFFF-32-16
        sta [ItemPtr],y
        lda #$FFFF
        sta RideObj
        lda SpRec+32
        jsr RdSound
        lda RdNX                ; you, beside it; the party with you
        sta PX
        lda RdNY
        sta PY
        jsr RdParty
        jsr MakeOccAgain
        jsr DrawView
        jsr PromptLine
        sec
        rts

; The party members to where the Avatar is (aboard they were out of sight).
RdParty:
        stz RdK
.m:     lda RdK
        cmp PartyN
        bcs .o
        jsr MemberAt
        lda PX
        sta [MP]
        ldy #2
        lda PY
        sta [MP],y
        inc RdK
        bra .m
.o:     rts

; TryMove while riding (main.s): Y = the tile's place in the flags. A = 0 walking's own rules, 1 it may go, 2 it may not.
RideMay:
        lda RideObj
        cmp #$FFFF
        beq .walk
        lda RideSp
        phy
        jsr CopySpec
        ply
        lda SpRec+1
        and #$00FF
        beq .walk               ; land: walking
        cmp #2
        beq .go                 ; flight: anywhere
        lda [FlagsPtr],y        ; ocean: water, no one there
        and #2
        beq .no
        ldx NX
        ldy NY
        jsr OccAt
        and #3
        bne .no
.go:    lda #1
        rts
.walk:  lda #0
        rts
.no:    lda #2
        rts

; The Avatar riding (main.s DrawAvatar): carry set and A = his sprite - the Moving look a moment after a step, else Boarded.
RideLook:
        lda RideObj
        cmp #$FFFF
        bne .r
        clc
        rts
.r:     lda RideSp
        jsr CopySpec
        pha                     ; moved a moment ago? (as walk.s AvWalk)
        pha
        tool $2503              ; GetTick
        pla
        sta RdNow
        pla
        lda PX
        cmp RdAX
        bne .mv
        lda PY
        cmp RdAY
        beq .st
.mv:    lda PX
        sta RdAX
        lda PY
        sta RdAY
        lda RdNow
        sta RdTick
.st:    lda Facing
        and #3
        asl a
        tax
        lda RdNow
        sec
        sbc RdTick
        cmp #24
        bcs .board
        lda SpRec+18,x          ; moving
        cmp #$FFFF
        bne .y
.board: lda SpRec+10,x          ; boarded
        cmp #$FFFF
        bne .y
        lda SpRec+2,x           ; (else its empty look)
.y:     sec
        rts

; A loaded game: a vehicle flagged boarded - riding it again, where the Avatar is.
RideResume:
        lda #$FFFF
        sta RideObj
        stz RdK
.l:     lda RdK
        cmp ObjCount
        bcs .o
        jsr ObjAt
        ldy #6
        lda [ItemPtr],y
        and #32+16+64
        cmp #32+16
        bne .n
        jsr IsSpecial
        bcc .n
        cmp #SP_RIDE
        bne .n
        lda RdK
        sta RideObj
        ldy #10
        lda [ItemPtr],y
        and #$0FFF
        sta RideSp
        rts
.n:     inc RdK
        bra .l
.o:     rts

RdSound:
        cmp #$FFFF
        beq .o
        ldx #255
        jsr PlaySound
.o:     rts

RdDX:     .dw 0,1,$FFFF,0,1,$FFFF,1,$FFFF
RdDY:     .dw 1,0,0,$FFFF,1,1,$FFFF,$FFFF
RideObj:  .dw $FFFF
RideSp:   .dw 0
RdNX:     .dw 0
RdNY:     .dw 0
RdK:      .dw 0
RdNow:    .dw 0
RdAX:     .dw $FFFF
RdAY:     .dw $FFFF
RdTick:   .dw 0
