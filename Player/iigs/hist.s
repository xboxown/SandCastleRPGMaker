; Sandcastle RPG Maker - Apple IIgs player: the game conditions' history and tests (list item 51), as the Windows Ultima 6
; engine (U6GameWindow.Conditions.cs): what has happened in this game - destroyed, stolen, used, ignited, picklocked,
; unlocked by key or by magic, lights lit / put out / burnt out, characters killed, sounds played and stopped, things put
; on and taken off, events and their pages run - each with how often and the game minute it last did. A "happened"
; condition is true once it has happened at least so many times (and, if set, within so many game hours). Like Windows
; it is not kept in saves. Things are known by their name (as Having An Item), characters by their owner code (ext.s
; JOwner), events by their name's hash (the editor's), sounds by number. Kept in its own memory (HIST_MAX entries of 12
; bytes: kind, a, b, count, minute (long)); $FFFF asks for any.
; Formula op 36 GAME: sub (byte), then - 1 HAPPENED kind (byte) a b atleast within | 2 WORN map idx name how (byte: 0 worn,
; 1 carried not worn) | 3 GENDER map idx default (byte 1 male 2 female) want (byte) | 4 SEES map idx how (byte: 1 sees the
; Avatar, 0 on the screen) | 5 KILLED map idx atleast within (map $FFFE: anyone) | 6 LEVER name on (byte) | 7 OPEN name
; on (byte) bag (byte: 1 a container's) | 8 LASTOK.

HIST_MAX = 256
H_DESTROYED = 1
H_STOLEN    = 2
H_USED      = 3
H_IGNITED   = 4
H_PICKED    = 5
H_KEY       = 6
H_MAGIC     = 7
H_BURNTOUT  = 8
H_PUTOUT    = 9
H_LIT       = 10
H_KILLED    = 11
H_SOUND     = 12
H_SOUNDSTOP = 13
H_EQUIP     = 14
H_UNEQUIP   = 15
H_EVENT     = 16
H_EVENTPAGE = 17

; Something happened to the thing at ItemPtr (A = the kind): by its name. Everything kept.
HistItem:
        php
        rep #$30
        sta HsK
        phy
        ldy #8
        lda [ItemPtr],y
        ply
        sta HsA
        stz HsB
        bra HistGo
; The thing at ItemPtr put on / taken off (A = H_EQUIP / H_UNEQUIP): by its owner (+14) and its name. Everything kept.
HistWorn:
        php
        rep #$30
        sta HsK
        phy
        ldy #14
        lda [ItemPtr],y
        cmp #$FFFF              ; the Avatar's: $FFFE here ($FFFF asks for anyone)
        bne .o
        dec a
.o:     sta HsA
        ldy #8
        lda [ItemPtr],y
        sta HsB
        ply
        bra HistGo
; Kind A happened, about HsA, HsB (set first). Everything kept.
HistRec:
        php
        rep #$30
        sta HsK
HistGo: phx
        phy
        lda Dst
        pha
        lda Dst+2
        pha
        jsr HsMem
        bcs .out
        jsr HsNow
        jsr HsFind              ; the same kind, a, b: once more
        bcs .have
        lda HistN               ; else a new one (full: the oldest place again)
        cmp #HIST_MAX
        bcc .new
        stz HistN
        lda #0
.new:   jsr HsAt
        lda HsK
        sta [Dst]
        ldy #2
        lda HsA
        sta [Dst],y
        ldy #4
        lda HsB
        sta [Dst],y
        ldy #6
        lda #0
        sta [Dst],y
        inc HistN
.have:  ldy #6
        lda [Dst],y
        inc a
        beq .c
        sta [Dst],y
.c:     ldy #8
        lda HsNowM
        sta [Dst],y
        ldy #10
        lda HsNowM+2
        sta [Dst],y
.out:   pla
        sta Dst+2
        pla
        sta Dst
        ply
        plx
        plp
        rts

; The history's memory (once): carry set if there is none.
HsMem:  lda HistH
        ora HistH+2
        bne .p
        pha
        pha
        pea 0
        pea HIST_MAX*12
        lda UserId
        pha
        pea $C000               ; locked, fixed
        pea 0
        pea 0
        tool $0902              ; NewHandle
        pla
        sta HistH
        pla
        sta HistH+2
        bcc .p
        stz HistH
        stz HistH+2
        sec
        rts
.p:     lda HistH
        sta Dst
        lda HistH+2
        sta Dst+2
        lda [Dst]
        tax
        ldy #2
        lda [Dst],y
        sta HistP+2
        stx HistP
        clc
        rts

; Dst = entry A.
HsAt:   asl a
        asl a
        sta HsT
        asl a
        clc
        adc HsT                 ; x 12
        clc
        adc HistP
        sta Dst
        lda HistP+2
        adc #0
        sta Dst+2
        rts

; Carry set if HsK, HsA, HsB is kept (Dst it).
HsFind: stz HsI
.l:     lda HsI
        cmp HistN
        bcs .no
        jsr HsAt
        lda [Dst]
        cmp HsK
        bne .n
        ldy #2
        lda [Dst],y
        cmp HsA
        bne .n
        ldy #4
        lda [Dst],y
        cmp HsB
        beq .yes
.n:     inc HsI
        bra .l
.no:    clc
        rts
.yes:   sec
        rts

; HsNowM = the game minute now: Day x 1440 + Hour x 60 + Minute.
HsNow:  lda Day
        sta HsNowM
        stz HsNowM+2
        ldx #5                  ; x 32
.s1:    asl HsNowM
        rol HsNowM+2
        dex
        bne .s1
        lda HsNowM              ; x 45 (32 x 45 = 1440): 32 + 8 + 4 + 1
        sta HsT
        lda HsNowM+2
        sta HsT2
        ldx #5
.s2:    asl HsNowM
        rol HsNowM+2
        dex
        bne .s2
        jsr .add                ; + 1
        asl HsT
        rol HsT2
        asl HsT
        rol HsT2
        jsr .add                ; + 4
        asl HsT
        rol HsT2
        jsr .add                ; + 8
        lda Hour
        asl a
        asl a
        sta HsT
        asl a
        asl a
        asl a
        asl a
        sec
        sbc HsT                 ; x 60
        clc
        adc Minute
        clc
        adc HsNowM
        sta HsNowM
        lda HsNowM+2
        adc #0
        sta HsNowM+2
        rts
.add:   lda HsNowM
        clc
        adc HsT
        sta HsNowM
        lda HsNowM+2
        adc HsT2
        sta HsNowM+2
        rts

; Carry set if HsK, HsA, HsB ($FFFF: any) happened at least HsLeast times (and, HsWithin hours not 0, its last one within
; them): the matching ones added up, the latest of them.
HistAsk:
        lda Dst
        pha
        lda Dst+2
        pha
        stz HsSum
        stz HsLast
        stz HsLast+2
        jsr HsMem
        bcc .m
        brl .no
.m:     jsr HsNow
        stz HsI
.l:     lda HsI
        cmp HistN
        bcs .end
        jsr HsAt
        lda [Dst]
        cmp HsK
        bne .n
        lda HsA
        cmp #$FFFF
        beq .a
        ldy #2
        cmp [Dst],y
        bne .n
.a:     lda HsB
        cmp #$FFFF
        beq .b
        ldy #4
        cmp [Dst],y
        bne .n
.b:     ldy #6
        lda [Dst],y
        clc
        adc HsSum
        bcc .s
        lda #$FFFF
.s:     sta HsSum
        ldy #10                 ; the latest
        lda [Dst],y
        cmp HsLast+2
        bcc .n
        bne .late
        ldy #8
        lda [Dst],y
        cmp HsLast
        bcc .n
.late:  ldy #8
        lda [Dst],y
        sta HsLast
        ldy #10
        lda [Dst],y
        sta HsLast+2
.n:     inc HsI
        bra .l
.end:   lda HsLeast
        bne .lst
        inc a
.lst:   cmp HsSum
        beq .ok
        bcs .no
.ok:    lda HsWithin            ; within so many hours: now - last <= hours x 60
        beq .yes
        asl a
        asl a
        sta HsT
        asl a
        asl a
        asl a
        asl a
        sec
        sbc HsT
        sta HsT                 ; (hours x 60, up to 1092 hours)
        lda HsNowM
        sec
        sbc HsLast
        sta HsT2
        lda HsNowM+2
        sbc HsLast+2
        bne .no                 ; (65536 minutes or more ago)
        lda HsT2
        cmp HsT
        beq .yes
        bcs .no
.yes:   pla
        sta Dst+2
        pla
        sta Dst
        sec
        rts
.no:    pla
        sta Dst+2
        pla
        sta Dst
        clc
        rts

; A new game: nothing has happened yet.
HistClear:
        stz HistN
        rts

; ---- formula op 36 GAME (expr.s): the test's truth pushed ----
ExGameCond:
        lda Dst                 ; (Dst is borrowed: kept for whoever uses it)
        pha
        lda Dst+2
        pha
        jsr .go
        pla
        sta Dst+2
        pla
        sta Dst
        rts
.go:    lda [TalkPtr],y
        and #$00FF
        iny
        dec a
        cmp #17
        bcc .k
        jmp False
.k:     asl a
        tax
        jmp (GcJump,x)
GcJump:   .dw GcHappened,GcWorn,GcGender,GcSees,GcKilled,GcLever,GcOpen,GcLastOk,GcUsedCarried,GcUsedOnMap
          .dw GcInParty,GcState,GcEnemy,GcArea,GcCharges,GcWeight,GcThingOn ; (b1114: 11-17 - gcmore.s)

; Reads a word at [TalkPtr],y (Y past it).
GcWord: lda [TalkPtr],y
        iny
        iny
        rts
GcByte: lda [TalkPtr],y
        and #$00FF
        iny
        rts

GcHappened:
        jsr GcByte
        sta HsK
        jsr GcWord
        sta HsA
        jsr GcWord
        sta HsB
        jsr GcWord
        sta HsLeast
        jsr GcWord
        sta HsWithin
GcAsk:  phy
        jsr HistAsk
        ply
        bcs .t
        jmp False
.t:     jmp True

; Whom JMap, JIdx name (read): their owner code in GcOwner.
GcWho:  jsr GcWord
        sta JMap
        jsr GcWord
        sta JIdx
        phy
        jsr JOwner
        sta GcOwner
        ply
        rts

GcWorn: jsr GcWho
        jsr GcWord
        sta GcName
        jsr GcByte
        sta GcHow
        phy
        lda ObjPtr
        sta Dst
        lda ObjPtr+2
        sta Dst+2
        lda ObjCount
        sta GcN
.l:     lda GcN
        beq .no
        ldy #6                  ; carried, not gone, not inside something
        lda [Dst],y
        and #64+32+256
        cmp #64
        bne .n
        ldy #14
        lda [Dst],y
        cmp GcOwner
        bne .n
        lda GcName
        cmp #$FFFF
        beq .nm
        ldy #8
        cmp [Dst],y
        bne .n
.nm:    ldy #6                  ; worn: a slot in the top 4 bits
        lda [Dst],y
        and #$F000
        ldx GcHow
        bne .cw
        cmp #0
        bne .yes
        bra .n
.cw:    cmp #0
        beq .yes
.n:     lda Dst
        clc
        adc #16
        sta Dst
        lda Dst+2
        adc #0
        sta Dst+2
        dec GcN
        bra .l
.no:    ply
        jmp False
.yes:   ply
        jmp True

GcGender:
        jsr GcWho
        jsr GcByte
        sta GcHow               ; their own (the Character Editor's)
        jsr GcByte
        sta GcName
        ldx #0                  ; Set Gender's, if any (scene.s GenTab)
.l:     lda GenTab,x
        cmp GcOwner
        bne .n
        lda GenTab+2,x
        sta GcHow
        bra .c
.n:     inx
        inx
        inx
        inx
        cpx #64
        bcc .l
.c:     lda GcHow
        cmp GcName
        beq .t
        jmp False
.t:     jmp True

GcSees: jsr GcWord
        sta JMap
        jsr GcWord
        sta JIdx
        jsr GcByte
        sta GcHow
        phy
        jsr WhoRec              ; WP
        bcs .no
        jsr WPIsAvatar
        bcs .av
        ldy #C_FLAGS            ; not the dead
        lda [WP],y
        and #4
        bne .no
        lda [WP]
        sta GcX
        ldy #2
        lda [WP],y
        sta GcY
        lda GcHow
        beq .scr
        ldx GcX                 ; sees the Avatar: in sight of each other (sight.s)
        ldy GcY
        jsr CellSeen
        bcs .yes
        bra .no
.av:    lda GcHow               ; the Avatar seeing himself: no; on the screen: yes
        bne .no
        bra .yes
.scr:   ldx GcX                 ; on the screen: within the view
        ldy GcY
        jsr OnView
        bcs .yes
.no:    ply
        jmp False
.yes:   ply
        jmp True

GcKilled:
        jsr GcWord
        sta JMap
        jsr GcWord
        sta JIdx
        jsr GcWord
        sta HsLeast
        jsr GcWord
        sta HsWithin
        lda #H_KILLED
        sta HsK
        stz HsB
        lda JMap
        cmp #$FFFE
        bne .one
        lda #$FFFF              ; anyone killed
        sta HsA
        jmp GcAsk
.one:   phy
        lda JMap
        cmp #$FFFF
        bne .chr
        lda AvDead              ; the Avatar
        bne .yes
        ply
        jmp False
.chr:   jsr JOwner
        sta HsA
        jsr WhoRec              ; dead now
        bcs .h
        jsr WPIsAvatar
        bcs .av
        ldy #C_FLAGS
        lda [WP],y
        and #4
        bne .yes
.h:     jsr HistAsk
        bcs .yes
        ply
        jmp False
.av:    lda AvDead
        bne .yes
        bra .h
.yes:   ply
        jmp True

; A lever on this map (its name; $FFFF any) on (or off).
GcLever:
        jsr GcWord
        sta GcName
        jsr GcByte
        sta GcHow
        phy
        jsr LeverIsOn           ; (lever.s)
        ply
        bcs .t
        jmp False
.t:     jmp True

; A door on this map (its name; $FFFF any) open - or a container's own: its bag open in the grid.
GcOpen: jsr GcWord
        sta GcName
        jsr GcByte
        sta GcHow
        jsr GcByte
        sta GcBag
        phy
        lda GcBag
        beq .door
        lda OpenBag             ; the bag open (inventory.s)
        cmp #$FFFF
        beq .shut
        asl a                   ; its record: ObjPtr + 16 x it
        asl a
        asl a
        asl a
        clc
        adc ObjPtr
        sta Dst
        lda ObjPtr+2
        adc #0
        sta Dst+2
        ldy #8
        lda [Dst],y
        cmp GcName
        beq .open
        lda GcName
        cmp #$FFFF
        beq .open
.shut:  lda GcHow               ; not open
        beq .yes
        bra .no
.open:  lda GcHow
        bne .yes
        bra .no
.door:  lda ObjPtr
        sta Dst
        lda ObjPtr+2
        sta Dst+2
        lda ObjCount
        sta GcN
.l:     lda GcN
        beq .no
        ldy #6
        lda [Dst],y
        and #$F000+4+32+64+256  ; a door on this map
        sta GcX
        lda CurMap
        xba
        asl a
        asl a
        asl a
        asl a
        ora #4
        cmp GcX
        bne .n
        lda GcName
        cmp #$FFFF
        beq .d
        ldy #8
        cmp [Dst],y
        bne .n
.d:     ldy #6                  ; open (16) as asked
        lda [Dst],y
        and #16
        beq .sh
        lda GcHow
        bne .yes
        bra .n
.sh:    lda GcHow
        beq .yes
.n:     lda Dst
        clc
        adc #16
        sta Dst
        lda Dst+2
        adc #0
        sta Dst+2
        dec GcN
        bra .l
.no:    ply
        jmp False
.yes:   ply
        jmp True

; Carry set if the cell X, Y is in the Avatar's sight (sight.s CursorSeen: the last view's fill, roofs).
CellSeen:
        lda CurX
        pha
        lda CurY
        pha
        stx CurX
        sty CurY
        jsr CursorSeen
        pla
        sta CurY
        pla
        sta CurX                ; (carry kept)
        rts

; Carry set if the cell X, Y is within the view.
OnView: txa
        sec
        sbc ViewX0
        cmp VCols
        bcs .no
        tya
        sec
        sbc ViewY0
        cmp VRows
        bcs .no
        sec
        rts
.no:    clc
        rts

; Carry set if a lever, switch or button on this map named GcName ($FFFF any) is on (GcHow 1) / off (0).
LeverIsOn:
        lda ItemPtr
        pha
        lda ItemPtr+2
        pha
        ldx #0
        lda LvN
        sta GcN
.l:     lda GcN
        beq .no
        phx
        lda LvTab,x
        jsr ObjAt
        plx
        ldy #6                  ; on this map
        lda [ItemPtr],y
        and #$F000
        xba
        lsr a
        lsr a
        lsr a
        lsr a
        cmp CurMap
        bne .n
        lda GcName
        cmp #$FFFF
        beq .nm
        ldy #8
        cmp [ItemPtr],y
        bne .n
.nm:    lda LvTab+12,x
        cmp GcHow
        beq .yes
.n:     txa
        clc
        adc #32
        tax
        dec GcN
        bra .l
.no:    clc
        bra .o
.yes:   sec
.o:     pla
        sta ItemPtr+2
        pla
        sta ItemPtr
        rts

GcLastOk:
        lda LastOk
        bne .t
        jmp False
.t:     jmp True

; 9 / 10: the item used on it (ownev.s UseRec - a thing used on the one whose page runs) is carried / lies on the map (b1065)
GcUsedCarried:
        jsr GcUsedFlags
        bcc .f
        and #64
        beq .f
        jmp True
.f:     jmp False
GcUsedOnMap:
        jsr GcUsedFlags
        bcc .f
        and #64+256
        bne .f
        jmp True
.f:     jmp False
; A = UseRec's flags, carry set (none, or gone: carry clear)
GcUsedFlags:
        lda UseRec+2
        beq .no
        sta Dst+2
        lda UseRec
        sta Dst
        phy
        ldy #6
        lda [Dst],y
        ply
        bit #32
        bne .no
        sec
        rts
.no:    clc
        rts

HsK:      .dw 0
HsA:      .dw 0
HsB:      .dw 0
HsT:      .dw 0
HsT2:     .dw 0
HsI:      .dw 0
HsSum:    .dw 0
HsLast:   .dd 0
HsNowM:   .dd 0
HsLeast:  .dw 0
HsWithin: .dw 0
HistN:    .dw 0
HistH:    .dd 0
HistP:    .dd 0
GcOwner:  .dw 0
GcName:   .dw 0
GcHow:    .dw 0
GcBag:    .dw 0
GcN:      .dw 0
GcX:      .dw 0
GcY:      .dw 0
LastOk:   .dw 1                 ; the last command that can fail worked (OpExt / OpAct set it; their failures clear it)
