; Sandcastle RPG Maker - Apple IIgs player: characters' walking looks, as the Windows Ultima 6 engine (U6GameWindow.Schedules.cs
; MoveAlongPath: the Walking pose while a character goes along its way, Idle when it stands; PlayerWalk.cs: the Avatar's
; Walking pose while he moves). Each pose's look plays its own frames (sprite.s: animated sprites) - Idle's too. On the IIgs
; a character steps from cell to cell: for WALK_TICKS after a step it is shown in its Walking look (the facing it has),
; then Idle again. GAME.DAT (version 72, after the factions' pairs): the Avatar's first Walking sprite ($FFFF none), u16
; count, each (name, first Walking sprite: south, north, east, west).

WALK_TICKS = 24                 ; (0.4 s: a held arrow key steps again before it ends)
WK_MAX = 32
WM_MAX = 32

ParseWalk:
        lda [Ptr]
        sta WkAv
        ldy #2
        lda [Ptr],y
        cmp #WK_MAX+1
        bcc .n
        lda #WK_MAX
.n:     sta WkN
        asl a
        asl a
        sta WkT
        ldx #0
        ldy #4
.c:     cpx WkT
        bcs .d
        lda [Ptr],y
        sta WkTab,x
        iny
        iny
        inx
        inx
        bra .c
.d:     lda [Ptr],y             ; version 73: the crosshairs sprite (verbs.s DrawCursor; $FFFF none)
        sta CrossSpr
        iny                     ; version 74: the Character Sprite and the keys' events (charspr.s)
        iny
        jsr ParseCharSpr
        jsr ParseQty            ; version 75: stacks (qty.s)
        jsr ParseSit            ; version 76: chairs (sit.s)
        jsr ParseStk            ; version 77: what stacks, how many in one stack (qty.s)
        jsr ParseSlotRules      ; version 78: two-handed things, ammo's and bags' own slots (qty.s)
        stz WmN
        rts
CrossSpr: .dw $FFFF

; A new map: the characters remembered are another map's.
WalkForget:
        stz WmN
        rts

; The character at ItemPtr (64 bytes): carry set and A = its sprite now if it has a Walking look and stepped a moment ago
; (its Walking look + its facing).
CharWalk:
        ldy #C_NAME             ; its Walking look, by its name
        lda [ItemPtr],y
        ldx #0
.f:     cpx WkT
        bcc .fl
        clc
        rts
.fl:    cmp WkTab,x
        beq .has
        inx
        inx
        inx
        inx
        bra .f
.has:   lda WkTab+2,x
        sta WkBase
        jsr WkTick
        ldx #0                  ; remembered? where it was
.l:     cpx WmT
        bcs .new
        lda WmTab,x
        cmp ItemPtr
        bne .nx
        lda WmTab+2,x
        cmp ItemPtr+2
        beq .got
.nx:    txa
        clc
        adc #10
        tax
        bra .l
.new:   lda WmN                 ; not yet: remembered standing
        cmp #WM_MAX
        bcc .add
        stz WmN                 ; (full: from the first again)
        lda #0
.add:   asl a
        sta WkI
        asl a
        asl a
        clc
        adc WkI
        tax                     ; x 10
        inc WmN
        jsr .wt
        lda ItemPtr
        sta WmTab,x
        lda ItemPtr+2
        sta WmTab+2,x
        lda [ItemPtr]
        sta WmTab+4,x
        ldy #2
        lda [ItemPtr],y
        sta WmTab+6,x
        lda WkNow
        sec
        sbc #WALK_TICKS
        sta WmTab+8,x
        clc
        rts
.got:   lda [ItemPtr]           ; moved since: it steps now
        cmp WmTab+4,x
        bne .moved
        ldy #2
        lda [ItemPtr],y
        cmp WmTab+6,x
        beq .still
.moved: lda [ItemPtr]
        sta WmTab+4,x
        ldy #2
        lda [ItemPtr],y
        sta WmTab+6,x
        lda WkNow
        sta WmTab+8,x
.still: lda WkNow
        sec
        sbc WmTab+8,x
        cmp #WALK_TICKS
        bcs .no
        ldy #8                  ; walking: its Walking look, its facing
        lda [ItemPtr],y
        and #3
        clc
        adc WkBase
        sec
        rts
.no:    clc
        rts
.wt:    lda WmN                 ; (WmT = WmN x 10)
        asl a
        sta WkI
        asl a
        asl a
        clc
        adc WkI
        sta WmT
        rts

; The Avatar: carry set and A = its sprite now if he has a Walking look and walks - as Windows (b768): an arrow held, Walking
; (even against a wall: StepPlayerContinuous shows it before the step is tried), let go: Idle at once (_wasMovingLastFrame).
; Moved by something else (a click, a script): Walking for WALK_TICKS after the step.
AvWalk:
        lda WkAv
        cmp #$FFFF
        bne .has
        brl .no0
.has:   jsr WkTick
        lda WkArrow             ; an arrow pressed (main.s TryMove)
        beq .time
        jsr KeyHeld
        lda PX
        sta WkAX
        lda PY
        sta WkAY
        bcc .let
        lda WkNow               ; held: walking
        sta WkATick
        bra .walk
.let:   stz WkArrow             ; let go: Idle now
        lda WkNow
        sec
        sbc #WALK_TICKS
        sta WkATick
        bra .no
.time:  lda PX
        cmp WkAX
        bne .moved
        lda PY
        cmp WkAY
        beq .still
.moved: lda PX
        sta WkAX
        lda PY
        sta WkAY
        lda WkNow
        sta WkATick
.still: lda WkNow
        sec
        sbc WkATick
        cmp #WALK_TICKS
        bcs .no
.walk:  lda #1
        sta WkShowW
        lda WkAv
        clc
        adc Facing
        sec
        rts
.no:    stz WkShowW
.no0:   clc
        rts

; Each pass of the main loop: the Avatar shown walking and no longer walking (an arrow let go) - the view drawn again, Idle.
AvWatch:
        lda WkShowW
        beq .o
        lda Mode
        bne .o
        lda SceneOn
        bne .o
        jsr AvWalk
        bcs .o
        stz WkShowW
        jmp DrawView
.o:     rts

; The Avatar's look now (A, kept): another look than the last one drawn starts at its first frame (Windows: ApplyPoseSprite,
; a new SpriteAnimator).
AvFresh:
        cmp AvShown
        beq .o
        sta AvShown
        pha
        jsr SprAnimRestart      ; (sprite.s)
        pla
.o:     rts

; Walking on while an arrow is held (Windows: StepPlayerContinuous - not the keyboard's repeats, which never came through:
; holding an arrow walked one square, issues.odt 2026-12-08): after an arrow's step, that arrow still down - carry set, A = it
; (StepPace keeps Windows' 4.5 squares a second).
HeldArrow:
        lda Mode
        bne .no
        lda WkArrow
        beq .no
        jsr KeyHeld
        bcc .no
        sep #$20
        .a8
        lda >$E0C000            ; the key down (its code, waiting or not)
        rep #$20
        .a16
        and #$007F
        cmp #$08
        beq .yes
        cmp #$15
        beq .yes
        cmp #$0A
        beq .yes
        cmp #$0B
        beq .yes
.no:    clc
        rts
.yes:   sec
        rts

; Carry set if a key is down now (the keyboard's any-key-down, $C010 bit 7). A key waiting at $C000 counts as down and is left
; for the Event Manager to take (reading $C010 clears it).
KeyHeld:
        php
        sei
        sep #$20
        .a8
        lda >$E0C000
        bmi .dn
        lda >$E0C010
        bmi .dn
        plp
        .a16
        clc
        rts
.dn:    plp
        .a16
        sec
        rts

; An arrow's step: no sooner than STEP_TICKS after the last one - Windows walks 4.5 squares a second
; (U6GameWindow PlayerTilesPerSecond); the world's animations go on meanwhile. A (the facing), T2, T3 (the way) kept.
STEP_TICKS = 13
StepPace:
        pha
        lda T2
        pha
        lda T3
        pha
.w:     pha
        pha
        tool $2503              ; GetTick
        pla
        sta SpNow
        pla
        lda SpNow
        sec
        sbc SpLast
        ldx CombatOn            ; in combat a slower beat, turn by turn (the user, 2026-12-24 - as Savage Empire; b1055)
        beq .nc
        cmp #STEP_TICKS*2
        bcs .go
        bra .wt
.nc:    cmp #STEP_TICKS
        bcs .go
.wt:    jsr TimeGoesOn          ; (combat.s)
        bra .w
.go:    lda SpNow
        sta SpLast
        pla
        sta T3
        pla
        sta T2
        pla
        rts
SpNow:    .dw 0
SpLast:   .dw $8000

; WkNow = the tick now; WmT kept in step with WmN.
WkTick:
        pha
        pha
        tool $2503              ; GetTick
        pla
        sta WkNow
        pla
        lda WmN
        asl a
        sta WkI
        asl a
        asl a
        clc
        adc WkI
        sta WmT
        rts

WkAv:     .dw $FFFF
WkN:      .dw 0
WkT:      .dw 0
WkTab:    .ds WK_MAX*4
WkBase:   .dw 0
WkNow:    .dw 0
WkI:      .dw 0
WkAX:     .dw $FFFF
WkAY:     .dw $FFFF
WkATick:  .dw 0
WmN:      .dw 0
WmT:      .dw 0
WmTab:    .ds WM_MAX*10
WkArrow:  .dw 0
WkShowW:  .dw 0
AvShown:  .dw $FFFF
