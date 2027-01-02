; Sandcastle RPG Maker - the MEGA65 Ultima 6 player (b913: the port of the Apple IIgs player begins - Player/mega65/PORT.md).
; The game's data is the IIgs's own (GAME.DAT and the maps, MakeAppleIIgsPack) in the attic RAM, beside it the same pictures in
; 256 colours (MainWindow.Mega65Data.cs). The screen: a 320 x 200 framebuffer of full-colour characters in column order - pixel
; (x, y) at FB + (x >> 3) x 1600 + y x 8 + (x & 7), as the IIgs's 320 x 200 SHR screen. Loaded at $3000 by loader.s.
P32    = $e0                    ; flat addresses ([zp],z)
L32    = $e4
Q32    = $e8
S32    = $ec
FB     = $40000                 ; the framebuffer (bank 4, 64000 bytes)
SCRN   = $50000                 ; the screen RAM: 40 x 25 characters, 2 bytes each
FBCH   = FB / 64                ; the framebuffer's first character
INFO   = $8040000               ; the facts (MainWindow.Mega65Data.cs)
GAME   = $8300000               ; GAME.DAT (the attic RAM's map: MainWindow.Mega65Data.cs)
TILEMB = $81                    ; the tiles: $8100000 + tile x 256 (two strips of 8 x 16)
SPRT   = $8180000               ; the sprites' table (offset 4, width 2, height 2)
SPRD   = $8190000               ; the sprites' pixels
HUDFB  = $8140000               ; the HUD's background, in the framebuffer's order
M_TILES = 0                     ; GAME.DAT's parts: their offsets at INFO + 3072 + n x 4 (m65marks.s)
M_MAP   = 1
M_OBJS  = 5
M_CHRS  = 6

* = $3000
start:  jmp main
title:  .fill 41                ; $3003: the game's name (the disk builder)
dtrk:   .byte 0                 ; $302C: where the game's data is (the disk builder)
dsec:   .byte 0
dcount: .word 0
dkey:   .fill 4
tkeys:  .fill 32                ; $3034: test keys (a test disk only)
dmore:  .byte 0                 ; $3054: how many more disks the data goes on to (the disk builder; b934)
dtab2:  .fill 7*6               ; $3055: each one's sectors (2) and its first 4 data bytes (to know it is in)

main:   lda #$60                ; the music driver's place ($2400): a lone RTS until it is copied in (b1070)
        sta MDRV
        lda COREKEPT            ; the first start: the core as loaded kept in the attic ($87A0000) - a new game after one was
        bne .kept               ; played copies it back and starts here again, as fresh (b1056: the reset vector crashed it)
        inc COREKEPT
        lda #0
        sta DSRC
        sta DSRC+2
        sta DMBS
        sta DDST
        sta DDST+1
        sta DCMD
        lda #>$3000
        sta DSRC+1
        lda #$0a
        sta DDST+2
        lda #$87
        sta DMBD
        lda #<$7000
        sta DCNT
        lda #>$7000
        sta DCNT+1
        lda #6
        sta DTRANS
        jsr dmago
.kept:  lda #0
        sta $d020
        jsr loaddata
        lda #58                 ; the music driver (overlay 58) to $2400 - it stays (b1070)
        jsr ovaddr
        lda OVAL
        sta DSRC+1
        lda OVAH
        sta DSRC+2
        lda OVAM
        sta DMBS
        lda #0
        sta DSRC
        sta DDST
        sta DDST+2
        sta DMBD
        sta DCMD
        lda #$12                ; (b1108: overlay 58 is $1200 - $2BFF: the talk and formulas, then the music driver at $2400)
        sta DDST+1
        lda #0
        sta DCNT
        lda #$1a
        sta DCNT+1
        lda #6
        sta DTRANS
        jsr dmago
        jsr irqinit             ; the music on the raster interrupt - PAL only (b1148)
        jsr video
        jsr palette
        jsr screen
        jsr facts
        jsr bxinit              ; the containers' looks (b1109)
        jsr spinit              ; things on it: the holders' spots (b1110)
        jsr hudback
        jsr textinit
        jsr livedraw            ; the HUD's live pieces (overlay 8: the font is in now)
        lda #<title             ; the game's name, then the prompt (m65text.s)
        sta TP32
        lda #>title
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        jsr saytext
        jsr promptline
        jsr keyquiet            ; the keys pressed while it loaded: dropped
        jsr avinit              ; the Avatar's record (m65who.s)
        jsr lvinit              ; the leveling rules
        jsr varsinit            ; the variables, the map's events; its Always events (m65talk.s, m65events.s)
        jsr eventsinit
        jsr mapsinit            ; the maps' table (m65maps.s)
        lda #M_DAYNIGHT         ; night and light: the game's Day / Night on?
        jsr part
        ldz #0
        lda [P32],z
        sta DKCHK
        lda #0                  ; everyone to the period's activity (overlay 12)
        jsr people
        jsr keysinit            ; the maker's keys (actkeys.s)
        lda #<(OV+9)            ; the custom panels (overlay 28)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #28
        jsr ovcall
        jsr pnany               ; (one open at the start: the HUD's pieces again, with it)
        bcc .np0
        jsr livedraw
.np0:
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #31
        jsr ovcall               ; the title menu (overlay 31): the game starts there - or at once (a new game asked for)
        lda MODE
        beq .go0
        jmp loop
.go0:
        jsr drawview
        jsr arriveevents
loop:   jsr deadwait            ; the Avatar dead, his death events over: a key goes to the title (main.s DeadKey - b1125)
        jsr plcheck             ; the HUD's Party List: drawn again when hit points / ailments changed (overlay 59 - b1113)
        lda QN                  ; events left queued by a command (a thing broken - its By Destroy Item): run now, while SELFREC
        beq .lk                 ; is still it (b1052: they waited for the next step - "at itself" was then another's square)
        lda MODE
        ora EVRUN
        bne .lk
        jsr runqueue
.lk:    jsr getkey
        bne .key
        jsr heldwalk            ; an arrow still held: the next step once the beat is up - as Windows, not the keyboard's repeat (b1188)
        bne .key
        jsr idle                ; nothing pressed: the clock, the people's turns
        jmp loop
.key:
        ldx MODE                ; the Avatar knocked out: no keys (the world goes on - the idle loop)
        bne .nkd
        ldx AVDOWN
        beq .nkd
        jmp loop
.nkd:   ldx MODE                ; the Avatar dead: a key - the title (overlay 31)
        cpx #7
        bne .nd7
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #31
        jsr ovcall
        jmp loop
.nd7:   cpx #12                 ; the title menu, its Acknowledgments (overlay 31)
        bcc .nt12
        cpx #14
        bcs .nt12
        sta OVA
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #31
        jsr ovcall
        jmp loop
.nt12:  cpx #20                 ; Wizard Eye open (overlay 33)
        bne .nt20
        sta OVA
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #33
        jsr ovcall
        jmp loop
.nt20:
        cpx #23                 ; "How many?" (overlay 54: a stack's Drop)
        bne .n23
        sta OVA
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #54
        jsr ovcall
        jmp loop
.n23:   cpx #2                  ; typing a reply: the key is the reply's (m65talk.s)
        bne .pk
        jsr talkkey
        jmp loop
.pk:    cpx #16                 ; a choice: its key (m65talk.s PICK)
        bne .in
        jsr pickkey
        jmp loop
.in:    cpx #4                  ; the verbs' cursor (overlay 6)
        bne .in17
        pha
        lda #6
        jsr ovload
        pla
        jsr OV+3
        jmp loop
.in17:  cpx #22                 ; Ask Direction waits (overlay 13)
        bne .in22
        pha
        lda #13
        jsr ovload
        pla
        jsr OV+24
        jmp loop
.in22:  cpx #14                 ; an offer typed (overlay 0: HAGGLE)
        bne .in14
        pha
        lda #0
        jsr ovload
        pla
        jsr OV+54
        jmp loop
.in14:  cpx #8                  ; Rest's hours (overlay 23)
        bne .in8
        pha
        lda #23
        jsr ovload
        pla
        jsr OV+3
        jmp loop
.in8:   cpx #15                 ; who guards (overlay 23)
        bne .in15
        pha
        lda #23
        jsr ovload
        pla
        jsr OV+6
        jmp loop
.in15:  cpx #9                  ; the syllables typed (overlay 17: Cast)
        bne .in17a
        pha
        lda #17
        jsr ovload
        pla
        jsr OV+3
        jmp loop
.in17a: cpx #5                  ; the grid's cursor (overlay 8: Drop)
        bne .in17b
        pha
        lda #8
        jsr ovload
        pla
        jsr OV+12
        jmp loop
.in17b: cpx #17                 ; typing into a variable (overlay 5: INPUT)
        bne .walk
        pha
        lda #5
        jsr ovload
        pla
        jsr OV+3
        jmp loop
.walk:  ldx SCENEON             ; a scene up: the world waits (scene.s)
        lbne loop
        ldx MODE                ; (anything else waiting: nothing)
        lbne loop
        ldx CINON               ; Cinema Mode / Forbid Controls: no controls
        lbne loop
        ldx CTLOFF
        lbne loop
        ldx PNN                 ; a custom panel's key (overlay 28): taken
        beq .npk
        pha
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        pla
        pha
        sta OVA
        lda #28
        jsr ovcall
        pla
        lbcs loop
.npk:   jsr mapkey              ; (the keys changed in play - actkeys.s)
        cmp #0
        lbeq loop
        cmp #19                 ; Ctrl+S: save, Ctrl+R: load (overlay 34)
        bne .nsv
        lda #34
        jsr ovload
        jsr OV
        jmp loop
.nsv:   cmp #18
        bne .nld
        lda #34
        jsr ovload
        jsr OV+3
        jmp loop
.nld:   cmp #'b'                ; B: combat mode on / off (overlay 30)
        bne .nb
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
        jmp loop
.nb:    cmp #' '                ; Space: Pass, a turn
        bne .nsp
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
        jsr fightturn
        jmp loop
.nsp:   cmp #'*'                ; the panel's other view (overlay 29)
        bne .nst
        lda #<(OV+3)
        bra .p29
.nst:   cmp #'0'                ; 1-9 solo mode on that member, 0 party mode (overlay 30)
        bcc .ndg
        cmp #'9'+1
        bcs .ndg
        sta OVA
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #30
        jsr ovcall
        jmp loop
.p29:   sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #29
        jsr ovcall
        jmp loop
.ndg:
        ldx KYOFF               ; keys forbidden: only the arrows walk
        lbne .walk2
        pha                     ; the verbs' letters, either case: L G U T (overlay 6)
        and #$7f
        ora #$20
        ldx #1
        cmp #'l'
        beq .verb
        ldx #2
        cmp #'g'
        beq .verb
        ldx #3
        cmp #'u'
        beq .verb
        ldx #4
        cmp #'t'
        beq .verb
        ldx #7                  ; (A: Attack)
        cmp #'a'
        beq .verb
        ldx #6                  ; (M: Move)
        cmp #'m'
        beq .verb
        cmp #'r'                ; R: Rest (overlay 23)
        bne .nr
        pla
        lda #23
        jsr ovload
        jsr OV+0
        jmp loop
.nr:    cmp #'c'                ; C: Cast (overlay 17)
        bne .nc
        pla
        lda #17
        jsr ovload
        jsr OV+0
        jmp loop
.nc:    cmp #'d'                ; D: Drop (overlay 8 - the grid's cursor)
        bne .nd
        pla
        lda #8
        jsr ovload
        jsr OV+9
        jmp loop
.nd:    pla
        jmp .walk2
.verb:  pla
        phx
        lda #6
        jsr ovload
        pla
        jsr OV+0
        jmp loop
.walk2:
        jsr stalearrow          ; (a repeat left in the queue after the arrow was let go: dropped - Windows stops at once, b1188)
        bcc .wk0
        jmp loop
.wk0:   sta WKKEY               ; an arrow (the IIgs's StepPace - b1049/1050): the keys piled up behind it taken now - the latest
.wd:    jsr realkey             ; arrow is the one walked; any other key kept for after the step (PENDKEY) - then the world's
        beq .wp                 ; time goes on (the idle loop: the clock, the looks' frames, the people) till 10 frames since
                                ; the last step
        cmp #17
        beq .wa
        cmp #145
        beq .wa
        cmp #29
        beq .wa
        cmp #157
        beq .wa
        sta PENDKEY
        bra .wp
.wa:    jsr stalearrow          ; (let go already: not the one walked)
        bcs .wd
        sta WKKEY
        bra .wd
.wp:    sec
        lda FRAMES
        sbc LSTEP
        ldx COMBATON            ; (in combat twice the beat - turn by turn, b1055)
        beq .wn
        lsr a
.wn:    cmp #10
        bcs .wg
        jsr idle
        lda MODE                ; (something began meanwhile: the step not taken)
        lbne loop
        bra .wp
.wg:    lda FRAMES
        sta LSTEP
        lda WKKEY
        ldx #1                  ; facing 1 north
        ldy #$ff
        cmp #145
        beq .ns
        ldx #0                  ; south
        ldy #1
        cmp #17
        beq .ns
        ldx #2                  ; east
        ldy #1
        cmp #29
        beq .ew
        ldx #3                  ; west
        ldy #$ff
        cmp #157
        beq .ew
        jmp loop
.ns:    stx FACING
        tya
        clc
        adc PY
        sta NY
        lda PX
        sta NX
        jmp .try
.ew:    stx FACING
        tya
        clc
        adc PX
        sta NX
        lda PY
        sta NY
.try:   lda DRVV                ; driving: the vehicle (overlay 26 +3)
        cmp #$ff
        beq .try2
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #26
        jsr ovcall
        jmp loop
.try2:  lda NX                  ; a Character Kit creature's body there: in the way (overlay 63 +6 - b1178)
        sta MX
        lda #0
        sta MX+1
        sta MY+1
        lda NY
        sta MY
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #63
        jsr ovcall
        bcc .try3
        jmp loop
.try3:  jsr mayenter
        bcs .go
        lda #<(OV+33)           ; a character there: it steps aside, or they swap (overlay 62 - moves.s AsideForAvatar, b1147)
        sta OVTGT
        lda #>(OV+33)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #62
        jsr ovcall
        lbcc .stay
.go:    lda PX
        sta OLDX
        lda PY
        sta OLDY
        lda NX
        sta PX
        lda NY
        sta PY
        lda RIDEON              ; riding: the party aboard (out of sight - with the Avatar); its moving look a moment
        beq .fp
        jsr ridestep
        bra .fd
.fp:    jsr followparty         ; the members behind the Avatar
.fd:    lda FRAMES              ; (his Walking look from now - walk.s AvWalk)
        sta AVWT
        lda FRAMES+1
        sta AVWT+1
        jsr drawview
        jsr steppedevents       ; stepped off there, onto here (m65events.s)
        lda LIGHTLEFT           ; the Light spell burns down a turn
        beq .ll
        dec LIGHTLEFT
.ll:    lda FLOORON             ; the floor's turn: traps re-arm, shooting traps, fires (overlay 44 - floor.s FloorTurn)
        beq .lf
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #1
        sta OVA
        lda #44
        jsr ovcall
.lf:    lda DOORN               ; doors that open by themselves (overlay 49 - door.s DoorTurn)
        beq .ld
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #49
        jsr ovcall
.ld:    lda RSN                 ; those whose time is up get back up (overlay 43 - tough.s RiseTurn)
        beq .lr
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #43
        jsr ovcall
.lr:    lda LVPRESS             ; pressed buttons spring back (overlay 38)
        beq .lv
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #38
        jsr ovcall
.lv:    jsr fightturn
        jmp loop
.stay:  jsr drawview
        lda FLOORON             ; standing: Stand On, the fire under him (overlay 44)
        beq .sf
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #44
        jsr ovcall
.sf:    lda DOORN
        beq .sd
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #49
        jsr ovcall
.sd:    jsr fightturn
        jmp loop

; the keys pressed while the game loaded: dropped (the MEGA65's key queue emptied)
keyquiet:
.l:     lda $d610
        beq .x
        sta $d610
        jmp .l
.x:     rts

; a key: the next test key (after a pause), else the KERNAL's GETIN (0: none)
getkey: lda PENDKEY             ; Do Verb's key (overlay 13), once the event is over
        beq .t
        ldx #0
        stx PENDKEY
        cmp #0
        rts
.t:     ldx TKI
        lda tkeys,x
        beq .k
        inc TKI
        ldx #25                 ; (a pause: half a second - frames counted, as the idle loop would)
.w:     phx
        jsr tick
        plx
        inc FRAMES
        bne .w1
        inc FRAMES+1
.w1:    dex
        bne .w
        ldx TKI
        lda tkeys-1,x
        cmp #$ff                ; (255: a pause only)
        bne .tk
        lda #0
.tk:    rts
.k:     jmp realkey
; ---- held arrows (b1188 - Windows U6GameWindow: the held direction polled every frame, the most recent one held winning;
; a whole square a step, then the beat): up / left the MEGA65's own keys ($D60F bits 1 / 0), down / right the keyboard's matrix
; (CIA 1 column 0: row 7 down, row 2 right - not while up / left is held: the MEGA65 makes those from them with a shift) ----
; carry set if arrow A (17 145 29 157) is held now (A kept)
isheld: pha
        cmp #145
        bne .n1
        lda $d60f
        and #2
        bne .yes
        bra .no
.n1:    cmp #157
        bne .n2
        lda $d60f
        and #1
        bne .yes
        bra .no
.n2:    php
        sei
        lda $dc00
        sta HLDC
        lda #$fe
        sta $dc00
        lda $dc01
        sta HLDM
        lda HLDC
        sta $dc00
        plp
        pla
        pha
        cmp #17
        bne .n3
        lda $d60f
        and #2
        bne .no
        lda HLDM
        and #$80
        beq .yes
        bra .no
.n3:    cmp #29
        bne .no
        lda $d60f
        and #1
        bne .no
        lda HLDM
        and #$04
        beq .yes
.no:    pla
        clc
        rts
.yes:   pla
        sec
        rts
; A = the arrow held (the one walked if it still is), 0 none
heldarrow:
        lda WKKEY
        beq .any
        jsr isheld
        bcs .o
.any:   lda #145
        jsr isheld
        bcs .o
        lda #17
        jsr isheld
        bcs .o
        lda #29
        jsr isheld
        bcs .o
        lda #157
        jsr isheld
        bcs .o
        lda #0
.o:     cmp #0
        rts
; in the idle loop: an arrow still held and the beat up since the last step - that arrow (else 0)
heldwalk:
        lda MODE
        ora tkeys               ; (a test disk's keys: as typed)
        bne .no
        sec
        lda FRAMES
        sbc LSTEP
        ldx COMBATON
        beq .b
        lsr a
.b:     cmp #10
        bcc .no
        jmp heldarrow
.no:    lda #0
        rts
; arrow A from the queue: carry set if it is a stale repeat - not held now, a step taken lately (A kept)
stalearrow:
        ldx tkeys               ; (a test disk: as typed)
        bne .ok
        cmp #17
        beq .ar
        cmp #145
        beq .ar
        cmp #29
        beq .ar
        cmp #157
        bne .ok
.ar:    jsr isheld
        bcs .ok
        pha
        sec
        lda FRAMES
        sbc LSTEP
        cmp #30
        pla
        bcs .ok
        sec
        rts
.ok:    clc
        rts
HLDC:   .byte 0
HLDM:   .byte 0
; a key from the MEGA65's own queue (0 none) - down / right turned back into up / left while those are held
realkey: lda $d610               ; the MEGA65's own key queue (the keys pressed - the KERNAL's buffer also holds the boot's own
        beq .kn                 ; typing, HELP and RUN "*"): 0 none; the key taken by writing to it
        sta $d610
        cmp #17                 ; down / right while the real cursor up / left key is held ($D60F bits 1 / 0): up / left - the
        bne .kr                 ; MEGA65 makes up and left from down and right with a shift, and two held together came out as
        lda $d60f               ; down or right (the user: left and up held walked 3-4 steps down; b1060)
        and #2
        beq .kd
        lda #145
        bra .kx
.kd:    lda #17
        bra .kx
.kr:    cmp #29
        bne .kx
        lda $d60f
        and #1
        beq .kt
        lda #157
        bra .kx
.kt:    lda #29
.kx:    cmp #0
.kn:    rts

; ---- the game's data: the sections, each to its address ----
loaddata:
        lda dcount              ; (this disk's sectors of data)
        sta SLEFT
        lda dcount+1
        sta SLEFT+1
        lda #1
        sta DISKNO
        jsr dopen
        lda #0
        sta HAVE
        jsr getb
        sta NSEC
        beq .bad                ; (none, or more than SECT holds: the data is damaged - PURPLE)
        cmp #33
        bcc .nok
.bad:   lda #4
        lbra loadfail
.nok:   jsr getb                ; (at most 255 sections)
        ldx #0
.h:     cpx NSEC
        beq .hd
        stx T0
        ldy #0
.h1:    jsr getb                ; address (4), length (4)
        ldx T0
        pha
        txa
        asl a
        asl a
        asl a
        sta T1
        tya
        clc
        adc T1
        tax
        pla
        sta SECT,x
        iny
        cpy #8
        bne .h1
        ldx T0
        inx
        jmp .h
.hd:    lda #0
        sta T0
.s:     lda T0
        cmp NSEC
        lbeq .done
        asl a
        asl a
        asl a
        tax
        lda SECT,x
        sta P32
        lda SECT+1,x
        sta P32+1
        lda SECT+2,x
        sta P32+2
        lda SECT+3,x
        sta P32+3
        lda SECT+4,x
        sta L32
        lda SECT+5,x
        sta L32+1
        lda SECT+6,x
        sta L32+2
        lda SECT+7,x
        sta L32+3
.b:     lda L32                 ; the section unpacked into its own memory (MainWindow.Mega65Pack.cs Mega65Pack)
        ora L32+1
        ora L32+2
        ora L32+3
        bne .tok
        jmp .nexts
.tok:   inc LOADED              ; (the border flickers while loading - random colours, b1074)
        lda LOADED
        and #$0f
        bne .t
        lda RNDB
        asl a
        bcc .rn
        eor #$1d
.rn:    sta RNDB
        sta $d020
.t:     jsr getb
        bmi .match
        tax                     ; $00-$7F: that many + 1 bytes as they are
        inx
.lit:   jsr getb
        ldz #0
        sta [P32],z
        jsr p32inc
        jsr ldec
        dex
        bne .lit
        jmp .b
.match: and #$7f                ; $80 on: (it - $80) + 3 bytes from the distance back that follows
        clc
        adc #3
        tax
        jsr getb
        sta T1
        jsr getb
        sta T2
        sec
        lda P32
        sbc T1
        sta Q32
        lda P32+1
        sbc T2
        sta Q32+1
        lda P32+2
        sbc #0
        sta Q32+2
        lda P32+3
        sbc #0
        sta Q32+3
.cp:    ldz #0
        lda [Q32],z
        sta [P32],z
        jsr p32inc
        inc Q32
        bne .q
        inc Q32+1
        bne .q
        inc Q32+2
        bne .q
        inc Q32+3
.q:     jsr ldec
        dex
        bne .cp
        jmp .b
.nexts: inc T0
        jmp .s
.done:  jsr dclose
        lda #0
        sta $d020
        rts

; a load error (Kickstart style): the whole screen colour A (2 red: the drive, 4 purple: the data), the drive's light on - stopped
loadfail:
        sta $d020
        sta $d021
        lda $d080
        ora #$40
        sta $d080
.f:     bra .f
RNDB:   .byte $a5

p32inc: inc P32
        bne .x
        inc P32+1
        bne .x
        inc P32+2
        bne .x
        inc P32+3
.x:     rts
; L32 one fewer
ldec:   lda L32
        bne .d0
        lda L32+1
        bne .d1
        lda L32+2
        bne .d2
        dec L32+3
.d2:    dec L32+2
.d1:    dec L32+1
.d0:    dec L32
        rts

; the data's next byte (the sectors read and decrypted as they are needed)
getb:   stx GX                  ; (X and Y kept: the reading and decrypting use them)
        sty GY
        lda HAVE
        bne .h
        lda SLEFT               ; this disk's data read: the next disk (the Disk Swap screen - m65swap.s)
        ora SLEFT+1
        bne .rd
        jsr swapdisk
        bra .got
.rd:    jsr readsec
        jsr $ffb7               ; READST (the KERNAL's jump table): a timeout or no drive - the load stops, the screen RED
        and #$83                ; (Kickstart style - b1074)
        beq .rok
        lda #2
        bra loadfail
.rok:   jsr decrypt
        jsr dnext
        lda SLEFT
        bne .dl
        dec SLEFT+1
.dl:    dec SLEFT
.got:   lda #0
        sta BPOS
        lda #1
        sta HAVE
.h:     ldx BPOS
        lda buf,x
        inx
        stx BPOS
        bne .r
        ldx #0
        stx HAVE
.r:     pha                     ; (the flags: the byte's own, after X and Y are back)
        ldx GX
        ldy GY
        pla
        rts


; ---- the VIC-IV: 40 x 25, 16-bit character numbers, every character full colour (the framebuffer) ----
video:  lda #$47
        sta $d02f
        lda #$53
        sta $d02f
        lda $d031               ; 40 columns, 200 lines
        and #%01110111
        sta $d031
        lda $d05d               ; the hot registers off
        and #$7f
        sta $d05d
        lda #0
        sta $d020
        sta $d021
        lda $d054               ; CHR16 + FCLRHI (the framebuffer's characters are all above 255)
        ora #%00000101
        sta $d054
        lda #80
        sta $d058
        lda #0
        sta $d059
        lda #40
        sta $d05e
        lda $d063
        and #%11001111
        sta $d063
        lda #<SCRN
        sta $d060
        lda #>SCRN
        sta $d061
        lda #(SCRN >> 16)
        sta $d062
        lda #0
        sta $d064
        sta $d065
        rts

; the palette: INFO + 14 how many, + 16 on red, green, blue
palette:
        lda $d070
        and #%00001111
        sta $d070
        jsr infop
        ldz #14
        lda [P32],z
        sta PALN
        lda #16
        sta P32
        lda #0
        sta T0
.p:     ldz #0
        lda [P32],z
        jsr swapn
        ldx T0
        sta $d100,x
        ldz #1
        lda [P32],z
        jsr swapn
        ldx T0
        sta $d200,x
        ldz #2
        lda [P32],z
        jsr swapn
        ldx T0
        sta $d300,x
        clc
        lda P32
        adc #3
        sta P32
        bcc .n
        inc P32+1
.n:     inc T0
        beq .x
        lda T0
        cmp PALN
        bne .p
.x:     rts
swapn:  sta T1                  ; a colour value as the palette wants it: its nybbles swapped
        asl a
        asl a
        asl a
        asl a
        sta T2
        lda T1
        lsr a
        lsr a
        lsr a
        lsr a
        ora T2
        rts

; P32 = INFO
infop:  lda #<INFO
        sta P32
        lda #>INFO
        sta P32+1
        lda #((INFO >> 16) & 255)
        sta P32+2
        lda #(INFO >> 24)
        sta P32+3
        rts

; ---- the screen RAM: character (column c, row r) = FBCH + c x 25 + r - the framebuffer; the colour RAM all 0 ----
screen: lda #<SCRN
        sta P32
        lda #>SCRN
        sta P32+1
        lda #(SCRN >> 16)
        sta P32+2
        lda #0
        sta P32+3
        sta T1                  ; r
.r:     lda #0
        sta T2                  ; c
        lda T1                  ; CH = FBCH + r
        clc
        adc #<FBCH
        sta CH
        lda #>FBCH
        adc #0
        sta CH+1
.c:     ldz #0
        lda CH
        sta [P32],z
        ldz #1
        lda CH+1
        sta [P32],z
        clc
        lda P32
        adc #2
        sta P32
        bcc .c1
        inc P32+1
.c1:    clc                     ; the next column: + 25
        lda CH
        adc #25
        sta CH
        bcc .c2
        inc CH+1
.c2:    inc T2
        lda T2
        cmp #40
        bne .c
        inc T1
        lda T1
        cmp #25
        bne .r
        lda #0                  ; the colour RAM ($FF80000): 2000 bytes of 0
        sta DSRC
        sta DSRC+1
        sta DSRC+2
        sta DDST
        sta DDST+1
        lda #$08
        sta DDST+2
        lda #$ff
        sta DMBD
        lda #0
        sta DMBS
        lda #<2000
        sta DCNT
        lda #>2000
        sta DCNT+1
        lda #3
        sta DCMD
        lda #6
        sta DTRANS
        jmp dmago

; ---- the game's facts: the view, the start, GAME.DAT's parts ----
facts:  jsr infop
        ldx #0
.v:     txa                     ; INFO + 1024 on: VX VY VC VR TX TY TW TH SX SY AVFIRST AVN HASHUD (words)
        clc
        adc #<1024
        taz
        lda #>1024
        clc
        adc #>INFO
        sta P32+1
        lda [P32],z
        sta VXL,x
        lda #>INFO
        sta P32+1
        inx
        cpx #26
        bne .v
        lda SXL                 ; the Avatar where the game starts
        sta PX
        lda SYL
        sta PY
        lda #0
        sta FACING
        lda #M_MAP              ; the map: width, height (GAME.DAT's first map)
        jsr part
        ldz #0
        lda [P32],z
        sta MAPW
        ldz #1
        lda [P32],z
        sta MAPW+1
        ldz #2
        lda [P32],z
        sta MAPH
        ldz #3
        lda [P32],z
        sta MAPH+1
        clc                     ; its cells: + 8
        lda P32
        adc #8
        sta CELLS
        lda P32+1
        adc #0
        sta CELLS+1
        lda P32+2
        adc #0
        sta CELLS+2
        lda P32+3
        sta CELLS+3
        lda #M_TILES            ; the tiles' flags: + 2 + count x 128
        jsr part
        ldz #0
        lda [P32],z
        sta T3
        sta TILEN
        ldz #1
        lda [P32],z
        sta T4
        sta TILEN+1
        lda #0                  ; count x 128 = count << 7
        sta T5
        ldx #7
.sh:    asl T3
        rol T4
        rol T5
        dex
        bne .sh
        clc
        lda P32
        adc #2
        sta P32
        bcc .t1
        inc P32+1
        bne .t1
        inc P32+2
.t1:    clc
        lda P32
        adc T3
        sta TFLAGS
        lda P32+1
        adc T4
        sta TFLAGS+1
        lda P32+2
        adc T5
        sta TFLAGS+2
        lda P32+3
        adc #0
        sta TFLAGS+3
        lda #M_OBJS             ; the objects: how many, then 16 bytes each
        jsr part
        jsr countat
        sta OBJN
        stx OBJN+1
        jsr skip2
        ldx #3
.o:     lda P32,x
        sta OBJS,x
        dex
        bpl .o
        lda #<(OV+15)           ; the stacks' counts (qty.s - overlay 54)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #54
        jsr ovcall
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #44
        jsr ovcall          ; the floor: hidden traps, FLOORON (overlay 44)
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #45
        jsr ovcall          ; spawn points: EGGN (overlay 45)
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #46
        jsr ovcall          ; Object Kits: KITN (overlay 46)
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #48
        jsr ovcall          ; animated tiles and sprites: ANIMON (overlay 48)
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #49
        jsr ovcall          ; doors: DOORN (overlay 49)
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #50
        jsr ovcall          ; weapons in hand: HANDSON (overlay 50)
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #53
        jsr ovcall          ; line of sight: SIGHTON (overlay 53)
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #48
        jsr ovcall              ; the walking and sitting looks (overlay 48)
        lda #M_CHRS             ; the characters: how many, then 64 bytes each
        jsr part
        jsr countat
        sta CHRN
        stx CHRN+1
        jsr skip2
        ldx #3
.ch:    lda P32,x
        sta CHRS,x
        dex
        bpl .ch
        ldx #0                  ; the framebuffer's columns: COLOFF[c] = c x 1600
        lda #0
        sta T3
        sta T4
.co:    lda T3
        sta COLLO,x
        lda T4
        sta COLHI,x
        clc
        lda T3
        adc #<1600
        sta T3
        lda T4
        adc #>1600
        sta T4
        inx
        cpx #40
        bne .co
        lda VCL                 ; half the view (the Avatar in the middle)
        lsr a
        sta HALFC
        lda VRL
        lsr a
        sta HALFR
        rts
; P32 = GAME + GAME.DAT's part A (its offset at INFO + 3072 + A x 4 - m65marks.s)
part:   pha
        jsr infop
        pla
        pha
        asl a
        asl a
        taz
        pla
        lsr a                   ; INFO + 3072 + (A >> 6) x 256
        lsr a
        lsr a
        lsr a
        lsr a
        lsr a
        clc
        adc #>(INFO+3072)
        sta P32+1
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        inz
        lda [P32],z
        sta T5
        lda #<GAME
        clc
        adc T3
        sta P32
        lda #>GAME
        adc T4
        sta P32+1
        lda #((GAME >> 16) & 255)
        adc T5
        sta P32+2
        lda #(GAME >> 24)
        adc #0
        sta P32+3
        rts
; A, X = the word at P32
countat: ldz #1
        lda [P32],z
        tax
        ldz #0
        lda [P32],z
        rts
skip2:  clc
        lda P32
        adc #2
        sta P32
        bcc .x
        inc P32+1
        bne .x
        inc P32+2
.x:     rts

; ---- the HUD's background into the framebuffer (none: black) ----
hudback:
        lda #0
        sta DDST
        sta DDST+1
        lda #(FB >> 16)
        sta DDST+2
        lda #0
        sta DMBD
        lda #<64000
        sta DCNT
        lda #>64000
        sta DCNT+1
        lda #6
        sta DTRANS
        lda HASHUD
        beq .black
        lda #0                  ; the HUD's picture now (Change HUD Frame: HUDNOW - 0 its own, n the other n at $8780000)
        sta DSRC
        sta DSRC+1
        lda HUDNOW
        bne .alt
        lda #((HUDFB >> 16) & 15)
        sta DSRC+2
        lda #(HUDFB >> 20)
        sta DMBS
        bra .cp
.alt:   clc                     ; $8780000 + (n - 1) x $10000
        adc #7
        sta DSRC+2
        lda #$87
        sta DMBS
.cp:
        lda #0
        sta DCMD
        jmp dmago
.black: lda #0
        sta DSRC
        sta DSRC+1
        sta DSRC+2
        sta DMBS
        lda #3
        sta DCMD
        jmp dmago

; ---- the DMA: one job (DCMD 0 copy / 3 fill, DCNT bytes, DSRC / DDST: low, high, bank (bits 16-19); DMBS / DMBD their MB) ----
dmago:  lda #0
        sta $d702
        sta $d704
        lda #>dmalist
        sta $d701
        lda #<dmalist
        sta $d705
        rts
dmalist:
        .byte $0b
        .byte $80
DMBS:   .byte 0
        .byte $81
DMBD:   .byte 0
        .byte $86, 0
DTRANS: .byte $06
        .byte 0
DCMD:   .byte 0
DCNT:   .word 0
DSRC:   .byte 0, 0, 0
DDST:   .byte 0, 0, 0
        .byte 0
        .word 0

; ---- the view (main.s DrawView): the tiles, the objects, the characters, the Avatar ----
drawview:
        lda #1                  ; drawn into the hidden view, shown in one go at the end (present - b1049: no flicker)
        sta VBON
        jsr viewctr             ; the middle: the Avatar's cell, Move Camera's spot, or the one Camera Follows
        sec                     ; the corner: CVX - HALFC, CVY - HALFR (16-bit)
        lda CVX
        sbc HALFC
        sta CX0
        lda #0
        sbc #0
        sta CX0+1
        sec
        lda CVY
        sbc HALFR
        sta CY0
        lda #0
        sbc #0
        sta CY0+1
        lda SIGHTON             ; line of sight first (overlay 53 - sight.s: b1045, no flicker): the view's squares not seen
        beq .nsg                ; drawn black at once, nothing on them drawn (unseen / inview)
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #53
        jsr ovcall
.nsg:   lda #0
        sta ROW
.r:     lda #0
        sta COL
.c:     jsr unseen              ; not seen: black
        bcs .out
        clc                     ; the cell: (CX0 + COL, CY0 + ROW) - outside the map: black
        lda CX0
        adc COL
        sta MX
        lda CX0+1
        adc #0
        bne .out
        lda MX
        ldx MAPW+1
        bne .xin
        cmp MAPW
        bcs .out
.xin:   clc
        lda CY0
        adc ROW
        sta MY
        lda CY0+1
        adc #0
        bne .out
        lda MY
        ldx MAPH+1
        bne .yin
        cmp MAPH
        bcs .out
.yin:   jsr cellat
        and #$1f                ; (bits 13-15: sight and sound marks - sight.s, senses.s)
        sta DSRC+2              ; $8100000 + tile x 256: bank = tile >> 8, high byte = tile & 255
        stx DSRC+1
        lda #0
        sta DSRC
        lda #TILEMB
        sta DMBS
        lda #0
        sta DCMD
        jmp .go
.out:   lda #0
        sta DSRC
        sta DSRC+1
        sta DSRC+2
        lda #3
        sta DCMD
.go:    jsr cellfb              ; T3, T4: the cell's top left strip in the framebuffer
        lda #6
        sta DTRANS
        lda #0
        sta DMBD
        lda #128
        sta DCNT
        lda #0
        sta DCNT+1
        lda T3
        sta DDST
        lda T4
        sta DDST+1
        jsr dstbank
        jsr dmago               ; the left strip
        lda DCMD
        bne .f2
        lda #128                ; (a copy: the right strip's pixels 128 on)
        sta DSRC
.f2:    clc
        lda T3
        adc #<1600
        sta DDST
        lda T4
        adc #>1600
        sta DDST+1
        jsr dmago               ; the right strip
        inc COL
        lda COL
        cmp VCL
        beq .nr
        jmp .c
.nr:    inc ROW
        lda ROW
        cmp VRL
        beq .things
        jmp .r
.things:
        lda #<(OV+12)           ; a death's blood, under everything (overlay 57 - b1050)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #57
        jsr ovcall
        jsr drawobjects
        jsr drawchars
        lda RIDEON              ; riding: the vehicle's look (overlay 39; none set - the Avatar's own)
        beq .nride
        lda RIDELOOK+1
        cmp #$ff
        beq .nride
        lda RIDELOOK
        sta SPR
        lda RIDELOOK+1
        sta SPR+1
        bra .av
.nride: lda LKAV                ; the Avatar, in the middle (Change Look: as a character's sprite - AVREC + 4)
        beq .own
        lda AVREC+4
        clc
        adc FACING
        sta SPR
        lda AVREC+5
        adc #0
        sta SPR+1
        bra .av
.own:   lda AVFIRST
        clc
        adc FACING
        sta SPR
        lda AVFIRST+1
        adc #0
        sta SPR+1
        jsr avlook              ; walking: his Walking look; on a chair: sitting (walk.s AvWalk, sit.s AvSit)
.av:    lda PX                  ; at its cell (the camera elsewhere: in view or not)
        sta MX
        lda PY
        sta MY
        lda #0
        sta MX+1
        sta MY+1
        jsr inview
        bcc .noav
        jsr drawspr
.noav:  lda HANDSON              ; weapons in the hand (overlay 50 - inhand.s)
        beq .nh
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #50
        jsr ovcall
.nh:    lda ROOFSEEN            ; roofs over everything, unless the Avatar is under one (look.s DrawRoofs - overlay 36 +12)
        beq .nrf
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #36
        jsr ovcall
        bcs .nrf
        jsr drawroofs
.nrf:   lda DKCHK               ; night and light (overlay 15)
        beq .nd
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #15
        jsr ovcall
.nd:    lda WXON                ; the weather's drops (overlay 25)
        beq .nw
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #25
        jsr ovcall
.nw:    jsr pnany               ; an open panel: drawn again over the view (hudlive.s LiveOverView)
        bcc .npv
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #28
        jsr ovcall
.npv:
        lda DSHOLD              ; a faded-out view stays covered (Fade Screen - overlay 11)
        beq .x
        lda DSCOL
        jsr viewfill
.x:     lda NOTXT               ; no text area: the floating lines over it (overlay 62 - b1139)
        beq .xp
        lda #0
        sta OVA
        lda #<(OV+15)
        sta OVTGT
        lda #>(OV+15)
        sta OVTGT+1
        lda #62
        jsr ovcall
.xp:    jmp present

; ---- the hidden view (b1049 - the IIgs's VIEWBUF): while drawview draws (VBON), the view goes to VIEW ($8770000, the
; framebuffer's order), then present copies its columns onto the screen in one go - nothing half-drawn is ever seen ----
VIEWB = $8770000
; DDST+2 / DMBD: the screen's, or the hidden view's while it is drawn
dstbank:
        lda VBON
        beq .s
        lda #((VIEWB >> 16) & $0f)
        sta DDST+2
        lda #(VIEWB >> 20)
        sta DMBD
        rts
.s:     lda #(FB >> 16)
        sta DDST+2
        lda #0
        sta DMBD
        rts
; L32+2 / +3: the same for a pointer
ptrbank:
        lda VBON
        beq .s
        lda #((VIEWB >> 16) & 255)
        sta L32+2
        lda #(VIEWB >> 24)
        sta L32+3
        rts
.s:     lda #(FB >> 16)
        sta L32+2
        lda #0
        sta L32+3
        rts
; the hidden view's columns onto the screen: each 8-pixel column of the view, its rows (VRL x 16 x 8 bytes) - a DMA each
present:
        lda #0
        sta VBON
        lda VXL
        lsr a
        lsr a
        lsr a
        sta PSX
        lda VCL
        asl a
        sta PSN
        lda VYL                 ; the rows' start in a column: VY x 8
        sta T3
        lda #0
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        lda VRL                 ; how many: VR x 128
        lsr a
        sta DCNT+1
        lda #0
        ror a
        sta DCNT
.l:     ldx PSX
        clc
        lda COLLO,x
        adc T3
        sta DSRC
        sta DDST
        lda COLHI,x
        adc T4
        sta DSRC+1
        sta DDST+1
        lda #((VIEWB >> 16) & $0f)
        sta DSRC+2
        lda #(VIEWB >> 20)
        sta DMBS
        lda #(FB >> 16)
        sta DDST+2
        lda #0
        sta DMBD
        sta DCMD
        lda #6
        sta DTRANS
        jsr dmago
        inc PSX
        dec PSN
        bne .l
        rts
VBON:   .byte 0
PSX:    .byte 0
PSN:    .byte 0

; ---- the party's members (overlay 22: Join / Leave): PARTYN of them at PARTYP (bank 5), 64 bytes each - each steps to
; the cell the one before it left (party.s FollowParty) ----
followparty:
        lda SOLOCTL             ; solo mode: no one follows
        bne .no
        lda PARTYN
        bne .go
.no:    rts
.go:    lda OLDX
        sta FOX
        lda OLDY
        sta FOY
        ldx #3
.p:     lda PARTYP,x
        sta L32,x
        dex
        bpl .p
        lda PARTYN
        sta FOK
.l:     ldz #0                  ; already there (it was standing still behind)
        lda [L32],z
        cmp FOX
        bne .go2
        ldz #2
        lda [L32],z
        cmp FOY
        beq .d
.go2:   ldz #0
        lda [L32],z
        sta FOT
        ldz #2
        lda [L32],z
        sta FOT+1
        lda FOX                 ; facing the way it goes: 0 south, 1 north, 2 east, 3 west
        cmp FOT
        beq .v
        bcc .w
        lda #2
        bra .f
.w:     lda #3
        bra .f
.v:     lda FOY
        cmp FOT+1
        bcc .n
        lda #0
        bra .f
.n:     lda #1
.f:     ldz #8
        sta [L32],z
        ldz #0
        lda FOX
        sta [L32],z
        ldz #2
        lda FOY
        sta [L32],z
        lda FOT
        sta FOX
        lda FOT+1
        sta FOY
        clc
        lda L32
        adc #64
        sta L32
        bcc .c
        inc L32+1
.c:     dec FOK
        bne .l
.d:     rts
FOX:    .byte 0
FOY:    .byte 0
FOT:    .word 0
FOK:    .byte 0
PARTYN: .byte 0
PARTYP: .byte <PARTYT, >PARTYT, (PARTYT >> 16) & 255, PARTYT >> 24
PARTYT = $56000                 ; (bank 5: 8 members x 64)
TALKER: .fill 4                 ; the one talked to (overlay 6 - op 8's $FFFF)

; CVX, CVY = the view's middle (main.s ViewCenter): CAMON 0 the Avatar, 1 CAMX / CAMY, 2 the one at CAMREC (alive)
viewctr:
        lda CAMON
        beq .av
        cmp #1
        bne .fol
        lda CAMX
        sta CVX
        lda CAMY
        sta CVY
        rts
.fol:   ldx #3
.p:     lda CAMREC,x
        sta L32,x
        dex
        bpl .p
        ldz #6
        lda [L32],z
        and #4
        bne .av
        ldz #0
        lda [L32],z
        sta CVX
        ldz #2
        lda [L32],z
        sta CVY
        rts
.av:    lda PX
        sta CVX
        lda PY
        sta CVY
        rts
CAMON:  .byte 0
PENDKEY: .byte 0
LIGHTLEFT: .byte 0              ; the Light spell's turns left (overlay 17; overlay 15 lights the Avatar's globe)
HUDNOW: .byte 0                 ; the HUD's frame (EXT 42 - overlay 11)
WXON:   .byte 0                 ; the weather's drops drawn (overlay 25)
FR7:    .byte 0
DKCHK:  .byte 0                 ; night and light on (the game's Day / Night, or Change Day/Night)
DNOVL:  .byte 0                 ; Change Day/Night's level, till the hour DNOVH is over ($FF none)
DNOVH:  .byte $ff
CAMX:   .byte 0
CAMY:   .byte 0
CAMREC: .fill 4
CVX:    .byte 0
CVY:    .byte 0

; the Game View filled with colour A: its 8-pixel columns, one DMA fill each (VX is a multiple of 8)
viewfill:
        sta VFC
        lda VXL
        lsr a
        lsr a
        lsr a
        sta VFX
        lda VCL                 ; 2 columns a cell
        asl a
        sta VFN
.c:     ldx VFX
        lda VYL                 ; + VY x 8
        sta T3
        lda #0
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        clc
        lda COLLO,x
        adc T3
        sta DDST
        lda COLHI,x
        adc T4
        sta DDST+1
        jsr dstbank
        lda #0
        sta DMBS
        sta DSRC+1
        sta DSRC+2
        lda VFC
        sta DSRC
        lda VRL                 ; VR x 16 rows x 8 bytes
        sta DCNT
        lda #0
        sta DCNT+1
        ldy #7
.m:     asl DCNT
        rol DCNT+1
        dey
        bne .m
        lda #3
        sta DCMD
        lda #6
        sta DTRANS
        jsr dmago
        inc VFX
        dec VFN
        bne .c
        rts
; nothing pressed (the IIgs's IdleTurn): a frame counted; half a second - the people's turn (overlay 12); five seconds - a
; game minute (every 3 hours: the schedules). Not while a scene is up or anything waits.
idle:   jsr regsay              ; (an NTSC machine: "Wrong region ... Audio muted." once - b1148)
        lda $d011               ; a frame: the raster's top bit falling
        and #$80
        tax
        eor RASTB
        lbeq .o
        stx RASTB
        cpx #0
        lbne .o
        inc FRAMES              ; (vehicles' speed - overlay 26)
        bne .fr
        inc FRAMES+1
.fr:    lda NOTXT               ; floating lines: their times, every 16 frames (overlay 62 - b1139)
        beq .nf
        lda FRAMES
        and #15
        bne .nf
        lda $1183               ; (FLACT: any line floating)
        beq .nf
        lda #0
        sta OVA
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #62
        jsr ovcall
.nf:    lda FRAMES              ; kites in flight: every other frame (overlay 62 +39 - b1147)
        and #1
        bne .nk
        lda KFON
        ora KFON+1
        ora KFON+2
        ora KFON+3
        beq .nk
        lda #0
        sta OVA
        lda #<(OV+39)
        sta OVTGT
        lda #>(OV+39)
        sta OVTGT+1
        lda #62
        jsr ovcall
.nk:
        lda DSKERR              ; a disk error: the drive's LED flashes ($D080 bit 6, every 16 frames)
        beq .nde
        lda FRAMES
        and #15
        bne .nde
        lda $d080
        eor #$40
        sta $d080
        lda #DSKBORDER          ; (plan Z, off: the border flashing orange too)
        beq .nde
        lda $d020
        eor #8
        sta $d020
.nde:
        lda MODE
        ora SCENEON
        ora EVRUN
        lbne .o
        lda RIDEMV              ; riding: the moving look back to the boarded one a moment after a step
        beq .irm
        sec
        lda FRAMES
        sbc RIDET
        cmp #24
        bcc .irm
        lda #0
        sta RIDEMV
        jsr ridelook0
        jsr drawview
.irm:   sec                     ; every half minute (1500 frames): the knocked out may mend (overlay 7 - bodies.s MendRun)
        lda FRAMES
        sbc MENDT
        tax
        lda FRAMES+1
        sbc MENDT+1
        cmp #>1500
        bcc .imd
        bne .imd2
        cpx #<1500
        bcc .imd
.imd2:  lda FRAMES
        sta MENDT
        lda FRAMES+1
        sta MENDT+1
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #7
        jsr ovcall
.imd:   lda AVDOWN              ; the Avatar knocked out: the world goes on without him (a turn each 25 frames)
        beq .iav
        lda FRAMES
        and #31
        cmp #25
        bne .iav
        jsr fightturn
.iav:   lda AVWALK              ; the Avatar's Walking look over: drawn standing again
        beq .iaw
        sec
        lda FRAMES
        sbc AVWT
        cmp #WALKF
        bcc .iaw
        lda #0
        sta AVWALK
        jsr drawview
.iaw:   lda HUDMIN              ; a game minute on: the HUD's date, compass, sun and moons (overlay 8 +30)
        beq .ihm
        lda #0
        sta HUDMIN
        lda #<(OV+30)
        sta OVTGT
        lda #>(OV+30)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jsr ovcall
.ihm:   lda TPMIN               ; a game minute on: the cold and the heat (overlay 51)
        beq .itp
        lda #0
        sta TPMIN
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #51
        jsr ovcall
.itp:   lda FRAMES              ; every 8 frames: the music (overlay 55 - music.s MusicRun)
        and #$f8
        cmp MUSF
        beq .imu
        sta MUSF
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #55
        jsr ovcall
.imu:   lda FRAMES              ; every 2 frames: the mouse (overlay 56 - mouse.s)
        and #$fe
        cmp MSF
        beq .ims
        sta MSF
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #56
        jsr ovcall
        lda $10d0               ; the open bag scrolled by a click on its arrows: drawn again (overlay 8 +6 - b1191)
        beq .ims
        lda #0
        sta $10d0
        lda #<(OV+6)            ; (the Carried Items grid drawn again)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #8
        jsr ovcall
.ims:   lda ANIMON              ; animated tiles and sprites: their frames (overlay 48)
        beq .ian
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #48
        jsr ovcall
.ian:   lda FRAMES              ; every 16 frames: the HUD's Character Sprite again - an animated look's frames (overlay 57 +15 -
        and #15                 ; b1054)
        bne .ics
        lda MODE
        bne .ics
        lda #<(OV+39)           ; (b1073: only the stacks' cells - their numbers pulse; and the Character Sprite)
        sta OVTGT
        lda #>(OV+39)
        sta OVTGT+1
        lda #8
        jsr ovcall
.ics:   lda SPTIMERS            ; every half second: Time Stop, summoned members', fields' times (overlay 47)
        beq .isp
        lda FRAMES
        and #31
        cmp #12
        bne .isp
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #47
        jsr ovcall
.isp:   lda EGGN                ; spawn points: four times a second (every 12 frames - overlay 45)
        beq .ieg
        inc EGT
        lda EGT
        cmp #12
        bcc .ieg
        lda #0
        sta EGT
        lda #<(OV+0)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #45
        jsr ovcall
.ieg:   lda PLANTHR             ; a game hour on: the plants grow (overlay 41)
        beq .ipl
        lda #0
        sta PLANTHR
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #41
        jsr ovcall
.ipl:   lda JOBN                ; crafting stations at work (overlay 41)
        beq .ijb
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #41
        jsr ovcall
.ijb:   lda KGN                 ; powder kegs' fuses (overlay 37)
        beq .ikg
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #37
        jsr ovcall
.ikg:
        inc FR30
        inc FR7                 ; 7 frames: the weather (overlay 25 +3)
        lda FR7
        cmp #7
        bcc .w7
        lda #0
        sta FR7
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #25
        jsr ovcall
        lda VMOVING             ; a vehicle rolling or travelling (overlay 26 +6)
        bne .vr
        lda VAUTO
        cmp #$ff
        beq .w7
.vr:    lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #26
        jsr ovcall
.w7:    inc FR300
        bne .m
        inc FR300+1
.m:     lda FR300+1             ; 250 frames (5 seconds at 50): a game minute
        bne .min
        lda FR300
        cmp #250
        bcc .t
.min:   lda #0
        sta FR300
        sta FR300+1
        jsr addminute
        lda #<OV                ; lights burn down (overlay 16)
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #16
        jsr ovcall
        lda MINUTE              ; a new period every 3 hours
        bne .t
        lda #<(OV+6)            ; the hour's weather (overlay 25)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #25
        jsr ovcall
        lda HOUR
.p3:    cmp #3
        bcc .p0
        sbc #3
        bra .p3
.p0:    cmp #0
        bne .t
        lda #0
        jsr people
.t:     lda FR30                ; 25 frames: everyone's turn - not in a fight (it waits for the Avatar's)
        cmp #25
        bcc .o
        lda #0
        sta FR30
        lda #<OV                ; the ailments' times (overlay 20)
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #20
        jsr ovcall
        lda #<(OV+6)            ; factions at war look round (overlay 21)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #21
        jsr ovcall
        lda PANELVIEW           ; the portrait view's numbers changed: drawn again (overlay 29 +12)
        beq .npv2
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #29
        jsr ovcall
.npv2:  lda #6
        jsr people
        bcs .o
        lda #3
        jsr people
        bcc .o
        jsr drawview            ; (someone moved)
.o:     rts
; the Avatar's turn taken: in a fight the world takes its own (the IIgs's AfterTurn - TurnWorld)
fightturn:
        lda MODE
        ora EVRUN
        bne .o
        lda #6
        jsr people
        bcc .o
        lda #18                 ; a fight: the world's turn by points (overlay 12 - turns.s TurnWorld)
        jsr people
        bcc .o
        jsr drawview
.o:     lda SOLOON              ; combat mode: the next Command member is moved (overlay 30 - solo.s NextCommander)
        bne .x
        lda COMBATON
        ora SOLOCTL
        beq .x
        lda #<(OV+21)
        sta OVTGT
        lda #>(OV+21)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
.x:     rts
; overlay 12's entry A (0 the schedules now, 3 everyone's turn, 6 a fight on?): carry kept
people: clc
        adc #<OV
        sta OVTGT
        lda #>OV
        adc #0
        sta OVTGT+1
        lda #0
        sta OVA
        lda #12
        jmp ovcall

MDRV   = $2400                  ; the music driver (overlay 58 +0 a frame, +3 start, +6 stop)

; ---- THE MUSIC ON THE RASTER INTERRUPT (b1148 - the user: "like the Amiga, it marries the vertical blank"): the song driver
; (overlay 58 at MDRV) a frame on each time the raster reaches line 250 - 50 times a second, however busy the game is - then the
; KERNAL's own interrupt as before ($0314 chained). This engine is for PAL (50 Hz) MEGA65s only, no exception: on NTSC ($D06F
; bit 7) no sound at all (overlay 24 refuses every one) and "Wrong region ... Audio muted." at the first prompt.
irqinit:
        lda $d06f
        bpl .pal
        lda #1
        sta REGBAD
        rts
.pal:   sei
        lda $0315               ; (already ours - a new game after one: never chained to itself, a freeze - b1188)
        cmp #>musirq
        bne .sv
        lda $0314
        cmp #<musirq
        beq .vec
.sv:    lda $0314
        sta OLDIRQ
        lda $0315
        sta OLDIRQ+1
.vec:
        lda #<musirq
        sta $0314
        lda #>musirq
        sta $0315
        lda #250
        sta $d012
        lda $d011
        and #$7f
        sta $d011
        lda $d01a
        ora #1
        sta $d01a
        lda #$0f
        sta $d019
        cli
        rts
musirq: lda $d019
        and #1
        beq .ch
        sta $d019
        phz
        jsr MDRV
        plz
.ch:    jmp (OLDIRQ)
OLDIRQ: .word 0
; the raster interrupt off, the KERNAL's own back (a new game: the core is copied over itself - b1188)
irqoff: sei
        lda $d01a
        and #$fe
        sta $d01a
        lda #$0f
        sta $d019
        lda OLDIRQ+1
        beq .o
        sta $0315
        lda OLDIRQ
        sta $0314
.o:     rts
REGBAD: .byte 0
REGSAID: .byte 0
; once nothing waits (idle): on an NTSC machine the words, once (no text area: floating over the Avatar)
regsay: lda REGBAD
        beq .o
        lda REGSAID
        bne .o
        inc REGSAID
        lda NOTXT
        beq .txt
        lda #<(OV+42)
        sta OVTGT
        lda #>(OV+42)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #62
        jmp ovcall
.txt:   jsr newline
        lda #149
        ldx #0
        jsr format
        jmp promptline
.o:     rts

; a tick (a frame: the raster at the screen's bottom once more - the VIC's own register, $D012 / $D011 bit 7)
tick:   lda $d011
        bpl tick
.w:     lda $d011
        bmi .w
        rts                     ; (the music: the raster interrupt's now - b1148)

; the map cell (MX, MY): X = its low byte, A = its high byte (bits 13-15 marks)
cellat: lda MY                  ; CELLS + (MY x width + MX) x 2
        sta T3
        lda #0
        sta T4
        sta T5
        lda MAPW                ; MY x width (width up to 256)
        sta T6
        lda MAPW+1
        sta T7
        lda #0
        sta MUL
        sta MUL+1
        sta MUL+2
        ldx #8
.m:     lsr T3
        bcc .m1
        clc
        lda MUL
        adc T6
        sta MUL
        lda MUL+1
        adc T7
        sta MUL+1
        lda MUL+2
        adc #0
        sta MUL+2
.m1:    asl T6
        rol T7
        dex
        bne .m
        clc
        lda MUL
        adc MX
        sta MUL
        bcc .m2
        inc MUL+1
        bne .m2
        inc MUL+2
.m2:    asl MUL
        rol MUL+1
        rol MUL+2
        clc
        lda CELLS
        adc MUL
        sta P32
        lda CELLS+1
        adc MUL+1
        sta P32+1
        lda CELLS+2
        adc MUL+2
        sta P32+2
        lda CELLS+3
        adc #0
        sta P32+3
        ldz #0                  ; X = the low byte, A = the high one (the tile: A & $1F, X)
        lda [P32],z
        tax
        ldz #1
        lda [P32],z
        rts

; T3, T4 = the framebuffer offset of view cell (COL, ROW): ((VX >> 3) + COL x 2) x 1600 + (VY + ROW x 16) x 8
cellfb: lda VXL
        lsr a
        lsr a
        lsr a
        sta T5
        lda COL
        asl a
        clc
        adc T5
        tax
        lda ROW                 ; (VY + ROW x 16) x 8 = VY x 8 + ROW x 128
        sta T5
        lda #0
        sta T6
        ldy #7
.y:     asl T5
        rol T6
        dey
        bne .y
        lda VYL
        sta T7
        lda #0
        sta MUL
        ldy #3
.v:     asl T7
        rol MUL
        dey
        bne .v
        clc
        lda T5
        adc T7
        sta T5
        lda T6
        adc MUL
        sta T6
        clc
        lda COLLO,x
        adc T5
        sta T3
        lda COLHI,x
        adc T6
        sta T4
        rts

; the objects on this map in view (main.s DrawObjects: not carried, gone, inside or on another map; roofs not drawn here)
drawobjects:
        lda #0                  ; (roofs: seen in this pass; chairs: this pass's)
        sta ROOFSEEN
        sta CHN
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        bne .one
        rts
.one:   ldz #6                  ; flags: & ($F000 + 96 + 256) = 0 (map 0)
        lda [Q32],z
        and #$60
        lbne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS             ; (this map: its bits - m65maps.s)
        lbne .n
        ldz #10                 ; other $FFFD: a roof (drawn last, over everything - drawroofs)
        lda [Q32],z
        cmp #$fd
        bne .vis
        inz
        lda [Q32],z
        cmp #$ff
        bne .vis
        lda #1
        sta ROOFSEEN
        jmp .n
.vis:   ldz #11                 ; a chair (Other $FFF0 + its way): noted for who stands on it (sit.s ChairAt)
        lda [Q32],z
        cmp #$ff
        bne .nch
        dez
        lda [Q32],z
        and #$fc
        cmp #$f0
        bne .nch
        ldx CHN
        cpx #16*3
        bcs .nch
        lda [Q32],z
        and #3
        sta CHTAB+2,x
        ldz #0
        lda [Q32],z
        sta CHTAB,x
        ldz #2
        lda [Q32],z
        sta CHTAB+1,x
        inx
        inx
        inx
        stx CHN
.nch:   lda HIDN                ; a hidden trap not sprung: not drawn (floor.s HiddenTrap)
        beq .vs
        jsr ishidden
        bcc .vs
        jmp .n
.vs:    ldz #0
        lda [Q32],z
        sta MX
        ldz #1
        lda [Q32],z
        sta MX+1
        ldz #2
        lda [Q32],z
        sta MY
        ldz #3
        lda [Q32],z
        sta MY+1
        jsr inview
        bcc .n
        jsr boxlook             ; a container: its look by its state (bed.s BoxLook - b1109)
        ldz #4
        lda [Q32],z
        sta SPR
        ldz #5
        lda [Q32],z
        sta SPR+1
        jsr kiteraise           ; a kite up: drawn up and left by its height (b1147)
        jsr drawspr
        lda #0
        sta KRAISE
        jsr spdraw              ; the things on it, on its picture (spots.s SpotsDraw - b1110)
        lda COL                 ; a stack: how many under it (qty.s QtyDrawMap)
        asl a
        asl a
        asl a
        asl a
        clc
        adc VXL
        sta QDX
        lda #0
        adc #0
        sta QDX+1
        lda ROW
        asl a
        asl a
        asl a
        asl a
        clc
        adc VYL
        sta QDY
        lda #16
        sta QDC
        jsr qtydigits
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda CNT
        bne .d1
        dec CNT+1
.d1:    dec CNT
        jmp .l

; the characters of this map in view, alive: their first sprite + facing (main.s DrawCharacters)
drawchars:
        lda #<(OV+0)            ; Character Kit creatures: their bodies follow, the leaders' heads (overlay 63 - b1173)
        sta OVTGT
        lda #>(OV+0)
        sta OVTGT+1
        lda #63
        jsr ovcall
        jsr .list
        lda #<(OV+3)            ; their bodies (overlay 63)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #63
        jsr ovcall
        ldx #3                  ; then the party's members (bank 5 - overlay 22)
.pp:    lda PARTYP,x
        sta Q32,x
        dex
        bpl .pp
        lda PARTYN
        sta CNT
        lda #0
        sta CNT+1
        jmp .l
.list:  ldx #3
.p:     lda CHRS,x
        sta Q32,x
        dex
        bpl .p
        lda CHRN
        sta CNT
        lda CHRN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        bne .one
        rts
.one:   ldz #6                  ; dead: not there
        lda [Q32],z
        and #4
        bne .n
        ldz #0
        lda [Q32],z
        sta MX
        ldz #1
        lda [Q32],z
        sta MX+1
        ldz #2
        lda [Q32],z
        sta MY
        ldz #3
        lda [Q32],z
        sta MY+1
        jsr inview
        bcc .n
        ldz #8                  ; its facing + its first sprite
        lda [Q32],z
        ldz #4
        clc
        adc [Q32],z
        sta SPR
        ldz #5
        lda [Q32],z
        adc #0
        sta SPR+1
        jsr charlook            ; stepping: its Walking look; on a chair: sitting (walk.s CharWalk, sit.s CharSit)
        jsr drawspr
.n:     clc
        lda Q32
        adc #64
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda CNT
        bne .d1
        dec CNT+1
.d1:    dec CNT
        jmp .l

; ---- containers' looks by state (the IIgs's bed.s BoxLook, b1109): 32 entries of 8 words - world, locked, magically locked, open
; sprites, then the same four icons ($FFFF none) - kept as columns: word w of entry e at BXLO / BXHI + w x 32 + e ----
bxinit: lda #M_BOXLOOKS
        jsr part
        ldz #0
        lda [P32],z
        cmp #33
        bcc .c
        lda #32
.c:     sta BXN
        lda #2
.e0:    clc                     ; P32 += A
        adc P32
        sta P32
        bcc .e1
        inc P32+1
        bne .e1
        inc P32+2
.e1:    ldx #0                  ; entry x
.e:     cpx BXN
        bcs .d
        stx BXE
        ldz #0
.w:     lda [P32],z
        sta BXLO,x
        inz
        lda [P32],z
        sta BXHI,x
        inz
        txa
        clc
        adc #32
        tax
        cpz #16
        bne .w
        ldx BXE
        inx
        lda #16
        clc
        adc P32
        sta P32
        bcc .e
        inc P32+1
        bne .e
        inc P32+2
        bra .e
.d:     rts

; Q32's object: a container whose sprite is one of an entry's four - its sprite and icon set by its flags: magically locked
; (2048), locked (8), open (16), each look only if it has one; else its world look
boxlook:
        lda BXN
        beq .o
        ldz #6
        lda [Q32],z
        and #128
        beq .o
        ldz #4
        lda [Q32],z
        sta BXSL
        inz
        lda [Q32],z
        sta BXSH
        ldx #0
.e:     cpx BXN
        bcs .o
        txa
        ldy #4
.w:     tax
        lda BXSL
        cmp BXLO,x
        bne .nw
        lda BXSH
        cmp BXHI,x
        beq .f
.nw:    txa
        clc
        adc #32
        dey
        bne .w
        txa
        and #31
        tax
        inx
        bra .e
.o:     rts
.f:     txa
        and #31
        sta BXE
        ldz #7                  ; magically locked
        lda [Q32],z
        and #8
        beq .nm
        lda #64
        jsr .has
        bcs .set
.nm:    ldz #6                  ; locked: its locked look, else its world look (never open)
        lda [Q32],z
        and #8
        beq .nl
        lda #32
        jsr .has
        bcs .set
        lda #0
        bra .set
.nl:    lda [Q32],z             ; open
        and #16
        beq .w0
        lda #96
        jsr .has
        bcs .set
.w0:    lda #0
.set:   clc
        adc BXE
        tay
        lda BXHI,y
        and BXLO,y
        cmp #$ff
        beq .o
        ldz #4
        lda BXLO,y
        sta [Q32],z
        inz
        lda BXHI,y
        sta [Q32],z
        tya
        clc
        adc #128
        tay
        lda BXHI,y
        and BXLO,y
        cmp #$ff
        beq .o
        ldz #12
        lda BXLO,y
        sta [Q32],z
        inz
        lda BXHI,y
        sta [Q32],z
        rts
; A = the column's offset (0 / 32 / 64 / 96): carry set if entry BXE has that look (A kept)
.has:   sta BXC
        clc
        adc BXE
        tay
        lda BXHI,y
        and BXLO,y
        cmp #$ff
        beq .no
        lda BXC
        sec
        rts
.no:    lda BXC
        clc
        rts
BXN:    .byte 0
BXE:    .byte 0
BXC:    .byte 0
BXSL:   .byte 0
BXSH:   .byte 0
BXLO:   .fill 256
BXHI:   .fill 256
KCTAB:  .fill 8*70                ; the Character Kit bodies (overlay 63): here, not in the overlay - it is reloaded and would forget them (b1186)

; ---- THINGS ON IT (the IIgs's spots.s, b1110): GAME.DAT's "spots" - a count, then each holder kind: name, spots, each spot x, y
; (on the holder's picture, from its top-left), takes (n), n names - copied to SPTAB ($0800, free RAM). A thing on a spot is an
; object inside its holder: flag 256, In (+14) the holder's number, x (+0) the spot, y (+2) $FFFE ----
SPTAB  = $0800
spinit: lda #M_SPOTS
        jsr part
        lda #>SPTAB
        sta .w+2
        ldx #8
.p:     ldz #0
        ldy #0
.b:     lda [P32],z
.w:     sta SPTAB,y
        iny
        inz
        bne .b
        inc P32+1
        bne .q
        inc P32+2
.q:     inc .w+2
        dex
        bne .p
        lda SPTAB+1
        bne .bad
        lda SPTAB
        cmp #33
        bcc .o
.bad:   lda #0
        sta SPTAB
.o:     rts
; A = byte A of the spot SPP points at
sprd:   clc
        adc SPP
        sta .m+1
        lda SPP+1
        adc #0
        sta .m+2
.m:     lda $ffff
        rts
; SPP past its spot (6 + 2 x its takes)
spnext: lda #4
        jsr sprd
        asl a
        clc
        adc #6
        clc
        adc SPP
        sta SPP
        bcc .o
        inc SPP+1
.o:     rts
; SPNM = a name: carry set if a holder kind - SPP0 its first spot, SPC its spots
spkind: lda SPTAB
        sta SPK2
        lda #<(SPTAB+2)
        sta SPP
        lda #>(SPTAB+2)
        sta SPP+1
.k:     lda SPK2
        bne .one
        clc
        rts
.one:   lda #2
        jsr sprd
        sta SPC
        lda #0
        jsr sprd
        sta T3
        lda #1
        jsr sprd
        sta T4
        clc
        lda SPP
        adc #4
        sta SPP
        bcc .c
        inc SPP+1
.c:     lda T3
        cmp SPNM
        bne .sk
        lda T4
        cmp SPNM+1
        bne .sk
        lda SPP
        sta SPP0
        lda SPP+1
        sta SPP0+1
        sec
        rts
.sk:    lda SPC
        sta T3
.s:     lda T3
        beq .nk
        jsr spnext
        dec T3
        bra .s
.nk:    dec SPK2
        bra .k
; HIX = Q32's number (Q32 - OBJS) / 16
spidx:  sec
        lda Q32
        sbc OBJS
        sta HIX
        lda Q32+1
        sbc OBJS+1
        sta HIX+1
        lda Q32+2
        sbc OBJS+2
        sta T3
        ldx #4
.s:     lsr T3
        ror HIX+1
        ror HIX
        dex
        bne .s
        rts
; Q32 = the first object, SPK its count; spadv the next
spfirst:
        ldx #3
.c:     lda OBJS,x
        sta Q32,x
        dex
        bpl .c
        lda OBJN
        sta SPK
        lda OBJN+1
        sta SPK+1
        rts
spadv:  clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda SPK
        bne .d1
        dec SPK+1
.d1:    dec SPK
        rts
; carry set if Q32 is a thing on the holder HIX
spis:   ldz #7
        lda [Q32],z
        and #1
        beq .no
        ldz #2
        lda [Q32],z
        cmp #$fe
        bne .no
        inz
        lda [Q32],z
        cmp #$ff
        bne .no
        ldz #14
        lda [Q32],z
        cmp HIX
        bne .no
        inz
        lda [Q32],z
        cmp HIX+1
        bne .no
        sec
        rts
.no:    clc
        rts
spsave: ldx #3
.c:     lda Q32,x
        sta SPSQ,x
        dex
        bpl .c
        rts
sprest: ldx #3
.c:     lda SPSQ,x
        sta Q32,x
        dex
        bpl .c
        rts
; the holder Q32 (just drawn - its corner HLX0 / HLY0): the things on it drawn on its picture
spdraw: lda SPTAB
        beq .o
        ldz #8
        lda [Q32],z
        sta SPNM
        inz
        lda [Q32],z
        sta SPNM+1
        jsr spkind
        bcs .go
.o:     rts
.go:
        jsr spsave
        jsr spidx
        jsr spfirst
.l:     lda SPK
        ora SPK+1
        lbeq .d
        jsr spis
        bcc .n
        ldz #0                  ; its spot
        lda [Q32],z
        cmp SPC
        bcs .n
        tax
        lda SPP0
        sta SPP
        lda SPP0+1
        sta SPP+1
.f:     cpx #0
        beq .at
        phx
        jsr spnext
        plx
        dex
        bra .f
.at:    lda #1                  ; (sprd changes the carry: each word fetched first)
        jsr sprd
        sta T4
        lda #0
        jsr sprd
        clc
        adc HLX0
        sta SPFX
        lda T4
        adc HLX0+1
        sta SPFX+1
        lda #3
        jsr sprd
        sta T4
        lda #2
        jsr sprd
        clc
        adc HLY0
        sta SPFY
        lda T4
        adc HLY0+1
        sta SPFY+1
        ldz #4
        lda [Q32],z
        sta SPR
        inz
        lda [Q32],z
        sta SPR+1
        lda #1
        sta SPFRC
        jsr drawspr
        lda #0
        sta SPFRC
.n:     jsr spadv
        lbra .l
.d:     jmp sprest
SPFRC:  .byte 0
SPFX:   .word 0
SPFY:   .word 0
HLX0:   .word 0
HLY0:   .word 0
SPP:    .word 0
SPP0:   .word 0
SPC:    .byte 0
SPK2:   .byte 0
SPK:    .word 0
SPNM:   .word 0
HIX:    .word 0
SPSQ:   .fill 4
SPHREC: .fill 4
SPBEST: .fill 4
SPBS:   .byte 0

; ---- the HUD's Party List (b1113): drawn by overlay 59 when the party's hit points change, or PLDIRTY (an ailment, the HUD) ----
plcheck:
        lda PLON
        cmp #2
        beq .o
        lda AVREC+C_HP          ; the signature: the hit points' low bytes, how many
        clc
        adc PARTYN
        sta T3
        ldx #3
.p:     lda PARTYP,x
        sta S32,x
        dex
        bpl .p
        ldx PARTYN
.m:     beq .c
        ldz #C_HP
        lda [S32],z
        clc
        adc T3
        sta T3
        clc
        lda S32
        adc #64
        sta S32
        bcc .n
        inc S32+1
        bne .n
        inc S32+2
.n:     dex
        bra .m
.c:     lda PLON
        beq .dr
        lda PLDIRTY
        bne .dr
        lda T3
        cmp PLSIG
        beq .o
.dr:    lda T3
        sta PLSIG
        lda #0
        sta PLDIRTY
        sta OVA
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #59
        jmp ovcall
.o:     rts
deadwait:
        lda AVDEAD
        beq .o
        lda MODE
        bne .o
        lda QN
        ora EVRUN
        bne .o
        lda #7                  ; (no message - Windows' own death has none; MODE 7: a key, the title)
        sta MODE
.o:     rts
PLON:   .byte 0                 ; 0 not looked yet, 1 on the HUD, 2 none
PLSIG:  .byte 0
PLDIRTY: .byte 0

; (MX, MY) in the view? carry set: COL, ROW its cell
inview: sec
        lda MX
        sbc CX0
        sta COL
        lda MX+1
        sbc CX0+1
        bne .no
        lda COL
        cmp VCL
        bcs .no
        sec
        lda MY
        sbc CY0
        sta ROW
        lda MY+1
        sbc CY0+1
        bne .no
        lda ROW
        cmp VRL
        bcs .no
        jsr unseen              ; (b1045: on a square not seen - not drawn)
        bcs .no
        sec
        rts
.no:    clc
        rts
; carry set: line of sight on and view square COL, ROW not seen (overlay 53's table: $5FD00 + ROW x 32 + COL)
unseen: lda SIGHTON
        beq .s
        lda ROW
        lsr a
        lsr a
        lsr a
        clc
        adc #$fd
        sta QP+1
        lda ROW
        asl a
        asl a
        asl a
        asl a
        asl a
        ora COL
        sta QP
        lda #5
        sta QP+2
        lda #0
        sta QP+3
        ldz #0
        lda [QP],z
        beq .u
.s:     clc
        rts
.u:     sec
        rts

; ---- a sprite (SPR) standing on view cell (COL, ROW): its bottom middle on the cell's (main.s DrawSprite), clipped to the view,
; colour 0 see-through ----
; KRAISE = the height of the kite Q32 if it is up (KFON / KFP / KFH: overlay 62's flights - b1147)
kiteraise:
        ldx #0
.l:     lda KFON,x
        beq .n
        txa
        asl a
        asl a
        tay
        lda KFP,y
        cmp Q32
        bne .n
        lda KFP+1,y
        cmp Q32+1
        bne .n
        lda KFP+2,y
        cmp Q32+2
        bne .n
        lda KFH,x
        sta KRAISE
        rts
.n:     inx
        cpx #4
        bcc .l
        rts
KFON:   .fill 4
KFP:    .fill 16
KFH:    .fill 4
KRAISE: .byte 0
drawspr:
        jsr sprsetup
        jmp drawspr2
; S32 = the pixels of sprite SPR, SW / SH its size
sprsetup:
        lda SPR                 ; its record: SPRT + SPR x 8
        sta T3
        lda SPR+1
        sta T4
        ldx #3
.s8:    asl T3
        rol T4
        dex
        bne .s8
        clc
        lda #<SPRT
        adc T3
        sta S32
        lda #>SPRT
        adc T4
        sta S32+1
        lda #((SPRT >> 16) & 255)
        adc #0
        sta S32+2
        lda #(SPRT >> 24)
        sta S32+3
        ldz #4
        lda [S32],z
        sta SW
        ldz #6
        lda [S32],z
        sta SH
        ldz #0                  ; its pixels: SPRD + offset
        clc
        lda [S32],z
        adc #<SPRD
        sta T3
        inz
        lda [S32],z
        adc #>SPRD
        sta T4
        inz
        lda [S32],z
        adc #((SPRD >> 16) & 255)
        sta T5
        lda #(SPRD >> 24)
        adc #0
        sta S32+3
        lda T3
        sta S32
        lda T4
        sta S32+1
        lda T5
        sta S32+2
        rts
drawspr2:
        ; the corner on the screen: x = VX + COL x 16 + 8 - SW / 2, y = VY + ROW x 16 + 16 - SH (16-bit, signed)
        lda COL
        asl a
        asl a
        asl a
        asl a
        clc
        adc VXL
        sta X0
        lda #0
        adc #0
        sta X0+1
        clc
        lda X0
        adc #8
        sta X0
        bcc .a1
        inc X0+1
.a1:    lda SW
        lsr a
        sta T3
        sec
        lda X0
        sbc T3
        sta X0
        lda X0+1
        sbc #0
        sta X0+1
        lda ROW
        asl a
        asl a
        asl a
        asl a
        clc
        adc VYL
        sta Y0
        lda #0
        adc #0
        sta Y0+1
        clc
        lda Y0
        adc #16
        sta Y0
        bcc .a2
        inc Y0+1
.a2:    sec
        lda Y0
        sbc SH
        sta Y0
        lda Y0+1
        sbc #0
        sta Y0+1
        lda KRAISE              ; a kite up (b1147): up and left by its height
        beq .nkr
        sec
        lda X0
        sbc KRAISE
        sta X0
        lda X0+1
        sbc #0
        sta X0+1
        sec
        lda Y0
        sbc KRAISE
        sta Y0
        lda Y0+1
        sbc #0
        sta Y0+1
.nkr:   lda SPFRC               ; a thing on a spot: its corner given (spdraw); else this corner kept (a holder's - b1110)
        beq .spk
        lda SPFX
        sta X0
        lda SPFX+1
        sta X0+1
        lda SPFY
        sta Y0
        lda SPFY+1
        sta Y0+1
        bra .spd
.spk:   lda X0
        sta HLX0
        lda X0+1
        sta HLX0+1
        lda Y0
        sta HLY0
        lda Y0+1
        sta HLY0+1
.spd:
        ; the clip: the view's edges - VX .. VX + VC x 16, VY .. VY + VR x 16
        lda VXL
        sta XBEG
        lda #0
        sta XBEG+1
        lda VYL
        sta YBEG
        lda VCL
        asl a
        asl a
        asl a
        asl a
        clc
        adc VXL
        sta XEND
        lda #0
        adc #0
        sta XEND+1
        lda VRL
        asl a
        asl a
        asl a
        asl a
        clc
        adc VYL
        sta YEND
; the sprite at S32 (SW x SH) with its corner at X0, Y0, inside XBEG..XEND, YBEG..YEND (0 see-through)
blit:   lda #0
        sta JY
.row:   lda JY
        cmp SH
        bne .rgo
        rts
.rgo:   clc                     ; y = Y0 + JY: inside the view's rows?
        lda Y0
        adc JY
        sta YY
        lda Y0+1
        adc #0
        bne .nrow
        lda YY
        cmp YBEG
        bcc .nrow
        cmp YEND
        bcs .nrow
        lda #0
        sta IX
.px:    ldz #0                  ; the pixel (0: see-through)
        lda [S32],z
        beq .np
        sta PIX
        clc                     ; x = X0 + IX: inside the view's columns?
        lda X0
        adc IX
        sta XX
        lda X0+1
        adc #0
        sta XX+1
        bmi .np                 ; (left of 0)
        cmp XBEG+1              ; XBEG <= XX < XEND (16-bit)
        bcc .np
        bne .x1
        lda XX
        cmp XBEG
        bcc .np
.x1:    lda XX+1
        cmp XEND+1
        bcc .x2
        bne .np
        lda XX
        cmp XEND
        bcs .np
.x2:    jsr plot
.np:    inc S32
        bne .p2
        inc S32+1
        bne .p2
        inc S32+2
.p2:    inc IX
        lda IX
        cmp SW
        bne .px
.nr:    inc JY
        jmp .row
.nrow:  clc                     ; (a row not drawn: its pixels skipped)
        lda S32
        adc SW
        sta S32
        bcc .nrw
        inc S32+1
        bne .nrw
        inc S32+2
.nrw:   inc JY
        jmp .row

; PIX at (XX, YY): FB + COLOFF[XX >> 3] + YY x 8 + (XX & 7)
plot:   lda XX+1                ; off the screen (x 320 on, y 200 on): nothing (QuickDraw's clipping)
        beq .in
        cmp #1
        bne .off
        lda XX
        cmp #<320
        bcs .off
.in:    lda YY
        cmp #200
        bcs .off
        lda XX+1                ; (XX up to 319: its column from all 9 bits)
        lsr a
        lda XX
        ror a
        lsr a
        lsr a
        tax
        lda YY
        sta T3
        lda #0
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        asl T3
        rol T4
        lda XX
        and #7
        clc
        adc T3
        sta T3
        bcc .a
        inc T4
.a:     clc
        lda COLLO,x
        adc T3
        sta L32
        lda COLHI,x
        adc T4
        sta L32+1
        jsr ptrbank             ; (the screen, or the hidden view while it is drawn - b1049)
        ldz #0
        lda PIX
        sta [L32],z
.off:   rts

; may the Avatar go onto (NX, NY)? inside the map, a tile one can walk on (its flags bit 0), no solid object or character there
mayenter:
        lda NX
        sta MX
        lda NY
        sta MY
        lda #1                  ; (WHY: why not - a test build's clue)
        sta WHY
        lda MAPW+1
        bne .x1
        lda MX
        cmp MAPW
        lbcs .no
.x1:    lda #2
        sta WHY
        lda MAPH+1
        bne .y1
        lda MY
        cmp MAPH
        lbcs .no
.y1:    lda #3
        sta WHY
        lda PX                  ; (wrapped from 0 to 255: not next to the Avatar)
        sec
        sbc NX
        cmp #2
        bcc .k1
        cmp #$ff
        bne .no
.k1:    lda #4
        sta WHY
        lda PY
        sec
        sbc NY
        cmp #2
        bcc .k2
        cmp #$ff
        bne .no
.k2:    jsr cellat              ; the tile's flags: TFLAGS + tile
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta P32
        lda TFLAGS+1
        adc T4
        sta P32+1
        lda TFLAGS+2
        adc #0
        sta P32+2
        lda TFLAGS+3
        sta P32+3
        lda #5
        sta WHY
        ldz #0
        lda [P32],z
        sta WHY+1
        ldx RIDEKIND            ; riding (overlay 39): flight anywhere; ocean - water, no one there; land - walking's rules
        beq .walk
        cpx #2
        beq .yes
        and #2
        beq .no
        jsr solidat
        bcs .no
.yes:   lda #0
        sta WHY
        sec
        rts
.walk:  lda WHY+1
        and #1
        beq .no
        lda #6
        sta WHY
        jsr solidat
        bcs .no
        lda #0
        sta WHY
        sec
        rts
.no:    clc
        rts
; riding, a step: the party aboard (where the Avatar is), its moving look for the way he faces (else boarded) - ride.s RideLook
ridestep:
        ldx #3
.p:     lda PARTYP,x
        sta WP,x
        dex
        bpl .p
        ldy PARTYN
.m:     cpy #0
        beq .lk
        ldz #0
        lda PX
        sta [WP],z
        ldz #2
        lda PY
        sta [WP],z
        clc
        lda WP
        adc #64
        sta WP
        bcc .c
        inc WP+1
.c:     dey
        bra .m
.lk:    lda FRAMES
        sta RIDET
        lda FRAMES+1
        sta RIDET+1
        lda FACING
        and #3
        asl a
        tax
        lda RIDELOOKS+17,x
        cmp #$ff
        beq ridelook0
        lda RIDELOOKS+16,x
        sta RIDELOOK
        lda RIDELOOKS+17,x
        sta RIDELOOK+1
        lda #1
        sta RIDEMV
        rts
; RIDELOOK = the boarded look for the way the Avatar faces (else the empty one)
ridelook0:
        lda FACING
        and #3
        asl a
        tax
        lda RIDELOOKS+9,x
        cmp #$ff
        beq .e
        lda RIDELOOKS+8,x
        sta RIDELOOK
        lda RIDELOOKS+9,x
        sta RIDELOOK+1
        rts
.e:     lda RIDELOOKS,x
        sta RIDELOOK
        lda RIDELOOKS+1,x
        sta RIDELOOK+1
        rts

; ---- stacks (qty.s): one count an object (0: 1) in bank 5 - QTY32, 2048 objects; GAME.DAT's (M_QTY): the digits' first sprite,
; then u16 count, each (object, how many) ----
QTY32  = $55000
QP     = $fc                    ; (VP32's: free between variable reads)
; QP = the count's place of object X (low) A (high); carry set: past the table (2048)
qtyptr: cmp #8
        bcs .o
        sta QP+1
        txa
        asl a
        sta QP
        rol QP+1
        lda QP+1
        and #$0f
        clc
        adc #>QTY32
        sta QP+1
        lda #(QTY32 >> 16)
        sta QP+2
        lda #0
        sta QP+3
        clc
.o:     rts
; A / X = how many the object Q32 is (1 for most)
qtyof:  jsr qtyidx
        jsr qtyptr
        bcs .one
        ldz #1
        lda [QP],z
        tax
        dez
        lda [QP],z
        bne .o
        cpx #0
        bne .o
.one:   lda #1
        ldx #0
.o:     rts
; one less of the object Q32: carry set if some are left (it stays), clear if that was the last
qtytake:
        jsr qtyidx
        jsr qtyptr
        bcs .last
        ldz #1
        lda [QP],z
        bne .dec
        dez
        lda [QP],z
        cmp #2
        bcc .last
.dec:   ldz #0
        lda [QP],z
        sec
        sbc #1
        sta [QP],z
        inz
        lda [QP],z
        sbc #0
        sta [QP],z
        sec
        rts
.last:  clc
        rts
; X (low) A (high) = Q32's object number
qtyidx: sec
        lda Q32
        sbc OBJS
        sta QI
        lda Q32+1
        sbc OBJS+1
        sta QI+1
        lda Q32+2
        sbc OBJS+2
        ldx #4
.d:     lsr a
        ror QI+1
        ror QI
        dex
        bne .d
        ldx QI
        lda QI+1
        rts
; the object Q32's count under it, if more than one - its digits (QTYDIGIT + d) centred at the bottom of the cell QDX, QDY
; (QDC square), inside the clip set (XBEG..YEND)
qtydigits:                      ; (b1050: in overlay 57 +6 - the core's room)
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #57
        jmp ovcall
QTYDIGIT: .word $ffff
QN2:    .word 0
QI:     .word 0
QDX:    .word 0
QDXX:   .word 0
QDY:    .byte 0
QDC:    .byte 0
QDN:    .byte 0
QDS:    .fill 4

; ---- walking looks and chairs (walk.s, sit.s): the tables in bank 5 (overlay 48 +6 fills them at the start) - WKTAB 32 x
; (name, first Walking sprite S N E W), STTAB 32 x (name, first Sit sprite), WMTAB 32 x (the character's place, x, y, the frame
; it stepped); the Avatar's (WKAV, STAV - $FFFF none). A step shows the Walking look for 20 frames (0.4 s). ----
WKTAB  = $56200                 ; (bank 5: saved with the game)
STTAB  = $56280
WMTAB  = $56300
LK32   = $f8                    ; (the tables: m65disk's CK, free outside the disk)
WALKF  = 20
; Q32 (a character), SPR its look now: its Walking look if it stepped a moment ago, else its Sit look on a chair
charlook:
        lda #<WKTAB
        jsr lkname              ; its Walking look (T5 / T6), carry set
        bcc .sit
        jsr wmstep              ; stepped a moment ago?
        bcc .sit
        ldz #8                  ; + its facing
        lda [Q32],z
        and #3
        clc
        adc T5
        sta SPR
        lda T6
        adc #0
        sta SPR+1
        rts
.sit:   lda CHN
        beq .o
        lda #<STTAB
        jsr lkname
        bcc .o
        ldz #0
        lda [Q32],z
        tax
        ldz #2
        lda [Q32],z
        tay
        jsr chairat
        bcc .o
        clc
        adc T5
        sta SPR
        lda T6
        adc #0
        sta SPR+1
.o:     rts
; A = the table's low byte (WKTAB / STTAB): carry set, T5 / T6 = Q32's name's sprite there
lkname: sta LK32
        lda #>WKTAB
        sta LK32+1
        lda #(WKTAB >> 16)
        sta LK32+2
        lda #0
        sta LK32+3
        ldy #32
.l:     ldz #0
        lda [LK32],z
        sta T7
        ldz #C_NAME
        lda [Q32],z
        cmp T7
        bne .n
        ldz #1
        lda [LK32],z
        sta T7
        ldz #C_NAME+1
        lda [Q32],z
        cmp T7
        bne .n
        ldz #2
        lda [LK32],z
        sta T5
        inz
        lda [LK32],z
        sta T6
        cmp #$ff
        beq .no
        sec
        rts
.n:     clc
        lda LK32
        adc #4
        sta LK32
        dey
        bne .l
.no:    clc
        rts
; carry set: Q32 stepped within WALKF frames (WMTAB remembers each one's place and when it changed)
wmstep: lda #<WMTAB
        sta LK32
        lda #>WMTAB
        sta LK32+1
        ldy #32
.l:     ldz #0                  ; its entry (its place's low two bytes)
        lda [LK32],z
        cmp Q32
        bne .n
        inz
        lda [LK32],z
        cmp Q32+1
        beq .got
.n:     clc
        lda LK32
        adc #8
        sta LK32
        dey
        bne .l
        lda WMNEXT              ; new: remembered standing (an entry by turns)
        and #31
        asl a
        asl a
        asl a
        sta LK32
        inc WMNEXT
        ldz #0
        lda Q32
        sta [LK32],z
        inz
        lda Q32+1
        sta [LK32],z
        jsr wmpos
        sec
        lda FRAMES
        sbc #WALKF
        ldz #4
        sta [LK32],z
        lda FRAMES+1
        sbc #0
        inz
        sta [LK32],z
        clc
        rts
.got:   ldz #0                  ; moved since: it steps now
        lda [Q32],z
        sta T7
        ldz #2
        lda [LK32],z
        cmp T7
        bne .mv
        ldz #2
        lda [Q32],z
        sta T7
        ldz #3
        lda [LK32],z
        cmp T7
        beq .still
.mv:    jsr wmpos
        ldz #4
        lda FRAMES
        sta [LK32],z
        inz
        lda FRAMES+1
        sta [LK32],z
.still: ldz #4
        lda [LK32],z
        sta T3
        inz
        lda [LK32],z
        sta T4
        sec
        lda FRAMES
        sbc T3
        sta T7
        lda FRAMES+1
        sbc T4
        bne .no
        lda T7
        cmp #WALKF
        bcs .no
        sec
        rts
.no:    clc
        rts
wmpos:  ldz #0
        lda [Q32],z
        ldz #2
        sta [LK32],z
        ldz #2
        lda [Q32],z
        ldz #3
        sta [LK32],z
        rts
; X, Y: carry set and A = the way the chair there faces (this pass's chairs in view)
chairat:
        stx T3
        sty T4
        ldx #0
.l:     cpx CHN
        bcs .no
        lda CHTAB,x
        cmp T3
        bne .n
        lda CHTAB+1,x
        cmp T4
        bne .n
        lda CHTAB+2,x
        sec
        rts
.n:     inx
        inx
        inx
        bra .l
.no:    clc
        rts
; the Avatar's look (SPR): walking a moment after a step; else on a chair, sitting
avlook: lda AVDOWN              ; down (knocked out, dead): his Body look (overlay 7 avdies - b1073)
        ora AVSLP               ; asleep too (b1088)
        beq .up
        lda AVBODYS+1
        cmp #$ff
        beq .up
        sta SPR+1
        lda AVBODYS
        sta SPR
        rts
.up:    lda WKAV+1
        cmp #$ff
        beq .sit
        sec
        lda FRAMES
        sbc AVWT
        tax
        lda FRAMES+1
        sbc AVWT+1
        bne .sit
        cpx #WALKF
        bcs .sit
        lda #1
        sta AVWALK
        lda WKAV
        clc
        adc FACING
        sta SPR
        lda WKAV+1
        adc #0
        sta SPR+1
        rts
.sit:   lda STAV+1
        cmp #$ff
        beq .o
        ldx PX
        ldy PY
        jsr chairat
        bcc .o
        clc
        adc STAV
        sta SPR
        lda STAV+1
        adc #0
        sta SPR+1
.o:     rts
WKAV:   .word $ffff
STAV:   .word $ffff
AVBODYS: .word $ffff
AVWT:   .word 0
AVWALK: .byte 0
COREKEPT: .byte 0               ; (the core kept in the attic - main; not in the header at $3003: the disk builder fills that)
WKKEY:  .byte 0
LSTEP:  .byte 0
WMNEXT: .byte 0
CHN:    .byte 0
CHTAB:  .fill 48

; carry set: Q32 is in HIDTAB (a hidden trap not sprung)
ishidden:
        jsr qtyidx              ; X low, A high: its number
        sta T4
        stx T3
        ldx #0
.l:     txa
        lsr a
        cmp HIDN
        bcs .no
        lda HIDTAB,x
        cmp T3
        bne .n
        lda HIDTAB+1,x
        cmp T4
        beq .y
.n:     inx
        inx
        bra .l
.y:     sec
        rts
.no:    clc
        rts
; this map's roofs (other $FFFD) in view, drawn
drawroofs:
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        bne .one
        rts
.one:   ldz #10
        lda [Q32],z
        cmp #$fd
        bne .n
        inz
        lda [Q32],z
        cmp #$ff
        bne .n
        ldz #6
        lda [Q32],z
        and #$60
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        sta MX
        inz
        lda [Q32],z
        sta MX+1
        inz
        lda [Q32],z
        sta MY
        inz
        lda [Q32],z
        sta MY+1
        jsr inview
        bcc .n
        ldz #4
        lda [Q32],z
        sta SPR
        inz
        lda [Q32],z
        sta SPR+1
        jsr drawspr
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda CNT
        bne .d1
        dec CNT+1
.d1:    dec CNT
        bra .l
ROOFSEEN: .byte 0

; carry set: a solid object (flags bit 0) or a living character at (NX, NY) on this map
solidat:
        ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
.l:     lda CNT
        ora CNT+1
        beq .chars
        ldz #0
        lda [Q32],z
        cmp NX
        bne .n
        ldz #2
        lda [Q32],z
        cmp NY
        bne .n
        ldz #6
        lda [Q32],z
        and #$61                ; solid, and not carried / gone
        cmp #1
        bne .n
        inz
        lda [Q32],z
        and #$f1                ; this map, not inside
        cmp CURBITS             ; (this map: its bits - m65maps.s)
        bne .n
        sec
        rts
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .d
        inc Q32+1
        bne .d
        inc Q32+2
.d:     lda CNT
        bne .d1
        dec CNT+1
.d1:    dec CNT
        jmp .l
.chars: ldx #3
.p2:    lda CHRS,x
        sta Q32,x
        dex
        bpl .p2
        lda CHRN
        sta CNT
        lda CHRN+1
        sta CNT+1
.l2:    lda CNT
        ora CNT+1
        beq .none
        ldz #0
        lda [Q32],z
        cmp NX
        bne .n2
        ldz #2
        lda [Q32],z
        cmp NY
        bne .n2
        ldz #6
        lda [Q32],z
        and #4
        bne .n2
        sec
        rts
.n2:    clc
        lda Q32
        adc #64
        sta Q32
        bcc .d2
        inc Q32+1
        bne .d2
        inc Q32+2
.d2:    lda CNT
        bne .d3
        dec CNT+1
.d3:    dec CNT
        jmp .l2
.none:  clc
        rts

        .include "m65disk.s"
        .include "m65text.s"
        .include "m65events.s"
        .include "m65ext.s"
        .include "m65cmds.s"
        .include "m65who.s"
        .include "m65cmds2.s"
        .include "m65ov.s"
        .include "m65fmt.s"
        .include "m65marks.s"
        .include "m65data.s"
        .include "m65own.s"
        .include "m65maps.s"
        .include "m65swap.s"
        .include "lowsyms.s"    ; (b1108: m65talk.s and m65expr.s live at $1200 - overlay 58; their addresses, made by lowsyms.py)

TKI:    .byte 0
KQ:     .byte 0
KLOGN:  .byte 0
KLOG:   .fill 16
HAVE:   .byte 0
GX:     .byte 0
GY:     .byte 0
BPOS:   .byte 0
NSEC:   .byte 0
LOADED: .byte 0
PALN:   .byte 0
; the scene (overlay 2; scene.s): on, its area and colour, its parts (16: kind 1 picture / 2 words, name, x, y, width,
; colour, picture; their words 96 bytes each)
SC_N   = 16
SCENEON: .byte 0
SCNX:   .word 0
SCNY:   .byte 0
SCNW:   .word 0
SCNH:   .byte 0
SCNCOL: .byte 0
SCKIND: .fill SC_N
SCNAME: .fill SC_N*2
SCPX:   .fill SC_N*2
SCPY:   .fill SC_N*2
SCPW:   .fill SC_N*2
SCPCOL: .fill SC_N
SCPIC:  .fill SC_N*2
LCX0:   .byte 0                 ; a line's two ends, how far, sound (overlay 61 lineclear - b1120)
LCY0:   .byte 0
LCX1:   .byte 0
LCY1:   .byte 0
LCMAX:  .byte 6
LCSND:  .byte 0
RUNISOWN: .byte 0               ; a thing's or character's own event runs (ownev.s RunIsOwn - b1115)
NWHI:   .byte 0                 ; (overlay 60 asks overlay 8 for a weight - b1115)
NWRES:  .word 0
SELFREC: .byte 0, 0, 0, 0        ; the object whose own event runs (ownev.s SelfRec; 0 none)
CURBITS: .byte 0                ; this map's bits in an object's flags' high byte (map n: n << 4)
OLTAB:  .fill 64                ; objects' looks changed: their number + 1 (0 free), their own sprite (EXT 22)
RASTB:  .byte 0
FR30:   .byte 0
FR300:  .word 0
DSHOLD: .byte 0                 ; the view covered (faded out - overlay 11)
DSCOL:  .byte 0                 ; its colour (the MEGA65's)
VFC:    .byte 0
VFX:    .byte 0
VFN:    .byte 0
T0:     .byte 0
T1:     .byte 0
T2:     .byte 0
T3:     .byte 0
T4:     .byte 0
T5:     .byte 0
T6:     .byte 0
T7:     .byte 0
MUL:    .fill 3
CH:     .word 0
CNT:    .word 0
VXL:    .byte 0                 ; INFO + 1024 on (words): the view, the text area, the start, the Avatar's frames, the HUD
VXH:    .byte 0
VYL:    .byte 0
VYH:    .byte 0
VCL:    .byte 0
VCH:    .byte 0
VRL:    .byte 0
VRH:    .byte 0
TXL:    .word 0
TYL:    .word 0
TWL:    .word 0
THL:    .word 0
SXL:    .word 0
SYL:    .word 0
AVFIRST: .word 0
AVN:    .word 0
HASHUD: .word 0
HALFC:  .byte 0
HALFR:  .byte 0
MAPW:   .word 0
MAPH:   .word 0
CELLS:  .fill 4
TFLAGS: .fill 4
TILEN:  .word 0                 ; how many tiles (their names: TFLAGS + TILEN + tile x 2)
OBJS:   .fill 4
OBJN:   .word 0
CHRS:   .fill 4
NOTXT  = $1182                  ; b1139: a HUD with no text area (free RAM) - floating lines at $1184 (4 x 10), next $11AC
CHRN:   .word 0
PX:     .byte 0
PY:     .byte 0
NX:     .byte 0
NY:     .byte 0
MX:     .word 0
MY:     .word 0
CX0:    .word 0
CY0:    .word 0
COL:    .byte 0
ROW:    .byte 0
FACING: .byte 0
SPR:    .word 0
SW:     .byte 0
SH:     .byte 0
X0:     .word 0
Y0:     .word 0
XEND:   .word 0
XBEG:   .word 0
YBEG:   .byte 0
YEND:   .byte 0
JY:     .byte 0
IX:     .byte 0
XX:     .word 0
YY:     .byte 0
PIX:    .byte 0
WHY:    .byte 0, 0
COLLO:  .fill 40
COLHI:  .fill 40
SECT:   .fill 256               ; 32 sections: address, length (the maps alone can be 16)
        .fill (256 - (* & 255)) & 255
buf:    .fill 256
