; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 31: the title menu (the IIgs's title.s - U6GameWindow.U6Title.cs, Nuvie's
; original menu): over the title picture (the editor's, $8010000 in the framebuffer's order; none: black) - Introduction (the
; intro commands; only if there are some), Create New Character (a new game), Acknowledgments (the maker's words), Journey Onward
; (the saved game; only if there is one - with the saves' port). Up / Down and Return. The game starts here; the Avatar's death
; comes back here. A title made as a HUD: its buttons (their looks; Return presses: its event, then Title Menu Action's). A new
; game after one was played: the MEGA65 starts again with a note in the attic ($801FFF0) - the title then starts it at once.
; b998.
        jmp titlestart          ; +0 at the start: the title (MODE 12), or (the note) a new game at once
        jmp titlekey            ; +3 A = a key in MODE 12 / 13
        jmp titleafter          ; +6 the title's event is over
        jmp xttitle             ; +9 EXT 50 TITLE what (4 bytes)
        jmp titleplay           ; +12 GAME 4 Return To Title / 5 the title in play (2 bytes)
        jmp showtitle           ; +15 the Avatar dead: a key
W_TINTRO = 64
TITLE_X  = 96
TITLE_Y  = 136
NOTE32   = $b0                  ; (the attic's note: far)
TT32     = $b4                  ; (the title's part: far)

titlestart:
        jsr note
        ldz #0
        lda [NOTE32],z
        cmp #$a6                ; a saved game asked for: loaded at once
        bne .nl
        lda #0
        sta [NOTE32],z
        lda #1
        sta PLAYED
        jsr loadit
        jmp showtitle
.nl:    cmp #$a5
        lbne showtitle
        lda #0                  ; a new game asked for: at once (the core goes on into the game)
        sta [NOTE32],z
        lda #1
        sta PLAYED
        rts
note:   lda #$f0
        sta NOTE32
        lda #$ff
        sta NOTE32+1
        lda #$01
        sta NOTE32+2
        lda #$08
        sta NOTE32+3
        rts

; the title's part: TT32 at it; HASPIC, ACKS (far), INTROLEN, INTRO (far), TTBN, TTB (far)
tparse: lda #M_TITLE
        jsr part
        ldx #3
.c:     lda P32,x
        sta TT32,x
        dex
        bpl .c
        ldz #0
        lda [TT32],z
        sta HASPIC
        lda #2
        jsr ttadd
        lda HASPIC              ; (the IIgs's picture: 32000 bytes - the MEGA65's own is at $8010000)
        beq .np
        lda #<32000
        ldx #>32000
        jsr ttaddw
.np:    ldx #3                  ; the Acknowledgments: a length, a C string
.a:     lda TT32,x
        sta ACKS,x
        dex
        bpl .a
        inc ACKS
        bne .a1
        inc ACKS+1
        bne .a1
        inc ACKS+2
.a1:    ldz #0
        lda [TT32],z
        clc
        adc #2
        jsr ttadd
        ldz #0                  ; the Introduction's code
        lda [TT32],z
        sta INTROLEN
        inz
        lda [TT32],z
        sta INTROLEN+1
        lda #2
        jsr ttadd
        ldx #3
.i:     lda TT32,x
        sta INTRO,x
        dex
        bpl .i
        lda INTROLEN
        ldx INTROLEN+1
        jsr ttaddw
        ldz #0                  ; its buttons (8 at most, 16 bytes each)
        lda [TT32],z
        cmp #9
        bcc .t
        lda #8
.t:     sta TTBN
        lda #2
        jsr ttadd
        ldx #3
.b:     lda TT32,x
        sta TTB,x
        dex
        bpl .b
        rts
ttadd:  ldx #0
ttaddw: clc
        adc TT32
        sta TT32
        txa
        adc TT32+1
        sta TT32+1
        bcc .o
        inc TT32+2
.o:     rts

; the title menu (MODE 12)
showtitle:
        jsr tparse
        lda #12
        sta MODE
        lda #0
        sta INTROON
        lda #1                  ; Create New Character first (Journey Onward asks for the saved-game disk - b1001)
        sta TPICK
        lda TTBN                ; a title HUD: its first button
        beq .d
        lda #0
        sta TPICK
.d:     lda #$ff
        sta TTBPRESSED
        jmp drawtitle

; carry set if choice A is on the menu
offered:
        cmp #0
        bne .c3
        lda INTROLEN
        ora INTROLEN+1
        beq .no
        sec
        rts
.c3:    sec                     ; (Journey Onward: always - the saved-game disk is asked for)
        rts
.no:    clc
        rts

; the picture, then the choices (the picked one bright) - or the title HUD's buttons
drawtitle:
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
        lda HASPIC
        beq .black
        lda #0
        sta DSRC
        sta DSRC+1
        lda #1                  ; $8010000
        sta DSRC+2
        lda #$80
        sta DMBS
        lda #0
        sta DCMD
        bra .dm
.black: lda #0
        sta DSRC
        sta DSRC+1
        sta DSRC+2
        sta DMBS
        lda #3
        sta DCMD
.dm:    jsr dmago
        lda TTBN
        beq .words
        jmp ttbdraw
.words: lda #0
        sta TK
        lda #TITLE_Y
        sta TY0
.l:     lda TK
        jsr offered
        bcc .n
        lda TK
        cmp TPICK
        bne .plain
        lda KWCOL
        bra .col
.plain: lda TXTCOL
.col:   jsr setcolor
        lda #<TITLE_X
        sta PENX
        lda #>TITLE_X
        sta PENX+1
        lda TY0
        clc
        adc #7
        sta PENY
        lda TK
        clc
        adc #W_TINTRO
        ldx #0
        ldy #0
        jsr strof
        jsr cstr
        lda TY0
        clc
        adc #12
        sta TY0
.n:     inc TK
        lda TK
        cmp #4
        bcc .l
        rts
; the C string at TP32 drawn at the pen
cstr:   ldz #0
.c:     lda [TP32],z
        beq .o
        phz
        jsr drawch
        plz
        inz
        bra .c
.o:     rts

; a key at the title menu (MODE 12) or its Acknowledgments (MODE 13)
titlekey:
        sta TKEY
        ldx MODE
        cpx #13
        bne .menu
        jmp showtitle           ; the Acknowledgments: any key back
.menu:  cmp #27                 ; Escape, q: quit (brought up in play: Escape - back to the game)
        bne .nesc
        lda TITLEINPLAY
        beq .q
        lda #0
        sta TITLEINPLAY
        jsr gamescreen
        jmp promptline
.nesc:  ora #$20
        cmp #'q'
        bne .k
.q:     jmp ($fffc)             ; (quit: the MEGA65 starts again - as the IIgs's back to GS/OS)
.k:     lda TTBN
        beq .k0
        jmp ttbkey
.k0:    lda TKEY
        cmp #145                ; up
        beq .up
        cmp #17                 ; down
        beq .down
        cmp #13
        beq .pick
        cmp #' '
        beq .pick
        rts
.up:    lda TPICK
.u:     sec
        sbc #1
        bmi .out
        pha
        jsr offered
        pla
        bcc .u
        bra .set
.down:  lda TPICK
.d:     clc
        adc #1
        cmp #4
        bcs .out
        pha
        jsr offered
        pla
        bcc .d
.set:   sta TPICK
        jmp drawtitle
.out:   rts
.pick:  lda TPICK
        bne .p1
        jmp introduction
.p1:    cmp #1
        bne .p2
        jmp newgame
.p2:    cmp #2
        bne .p3
        jmp showacks
.p3:    lda PLAYED              ; Journey Onward: a game played already - the MEGA65 starts again, then loads (the note $A6)
        beq .p4
        jsr note
        ldz #0
        lda #$a6
        sta [NOTE32],z
        jmp ($fffc)
.p4:    lda #1
        sta PLAYED
        jsr loadit              ; (back here: none loaded - the title again)
        jmp showtitle
loadit: lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #34
        jmp ovcall

; Acknowledgments: the maker's words on black (any key back)
showacks:
        lda #0
        sta DSRC
        sta DSRC+1
        sta DSRC+2
        sta DMBS
        sta DDST
        sta DDST+1
        sta DMBD
        lda #(FB >> 16)
        sta DDST+2
        lda #<64000
        sta DCNT
        lda #>64000
        sta DCNT+1
        lda #3
        sta DCMD
        jsr dmago
        lda TXTCOL
        jsr setcolor
        lda #16
        sta PENX
        lda #0
        sta PENX+1
        lda #97
        sta PENY
        ldx #3
.a:     lda ACKS,x
        sta TP32,x
        dex
        bpl .a
        jsr cstr
        lda #13
        sta MODE
        rts

; the Introduction: the game's screen, the intro commands run (as an event); at their end the menu again
introduction:
        jsr gamescreen
        ldx #3
.c:     lda INTRO,x
        sta TALKP,x
        dex
        bpl .c
        jmp runtitleev

; the title's event: TALKP's code from its start
runtitleev:
        lda #0
        sta TPC
        sta TPC+1
        lda #1
        sta INTROON
        sta EVRUN
        sta EVHIT
        lda #3
        sta MODE
        jmp runtalk

; Create New Character: the game from its start - played once already: the MEGA65 starts again with the note
newgame:
        lda PLAYED
        beq .first
        jsr note
        ldz #0
        lda #$a5
        sta [NOTE32],z
        lda #0                  ; the core as first loaded, back from the attic ($87A0000 - main kept it), then its start: a
        sta DSRC                ; fresh game (the note starts it at once). (b1056: jmp ($FFFC) went into RAM - a crash, $CBB0)
        sta DSRC+1
        sta DDST
        sta DDST+2
        sta DMBD
        sta DCMD
        lda #$0a
        sta DSRC+2
        lda #$87
        sta DMBS
        lda #>$3000
        sta DDST+1
        lda #<$7000
        sta DCNT
        lda #>$7000
        sta DCNT+1
        lda #6
        sta DTRANS
        jsr irqoff              ; (the music's interrupt off first: it lives in the core being copied over - b1188)
        jsr dmago
        jmp start
.first: lda #1
        sta PLAYED
gamestart:
        jsr gamescreen
        jmp arriveevents

; the game's screen
gamescreen:
        lda #0
        sta MODE
        jsr hudall
        jmp drawview

; EXT 50 TITLE what (4 bytes): what the title does when the button's event is over (0 start, 1 Journey Onward, 2
; Acknowledgments, 3 Introduction); outside the title: nothing
xttitle:
        lda INTROON
        beq .o
        ldz #2
        lda [TALKW],z
        sta TTBACTION
.o:     lda #4
        jsr tpcadd
        jmp runtalk

; the title's event is over: what Title Menu Action asked for, else the title
titleafter:
        jsr tparse
        lda TTBACTION
        ldx #$ff
        stx TTBACTION
        cmp #0
        bne .a1
        jmp newgame
.a1:    cmp #1
        bne .a2
        jmp newgame
.a2:    cmp #2
        bne .a3
        jmp showacks
.a3:    cmp #3
        bne .t
        lda INTROLEN
        ora INTROLEN+1
        beq .t
        jmp introduction
.t:     jmp showtitle

; GAME 4 Return To Title / 5 the title menu in play (Escape: back)
titleplay:
        ldz #1
        lda [TALKW],z
        ldx #0
        cmp #5
        bne .t
        inx
.t:     stx TITLEINPLAY
        lda #0
        sta EVRUN
        sta QN
        jmp showtitle

; ---- a title made as a HUD: its buttons over the picture (x, y, w, h, its look, under the mouse / picked, pressed, its code)
ttbdraw:
        lda #0
        sta TK
.l:     lda TK
        cmp TTBN
        bcc .one
        rts
.one:   jsr ttbent              ; TT32 = its entry
        ldz #0
        lda [TT32],z
        and #$fe
        sta X0
        sta XBEG
        inz
        lda [TT32],z
        sta X0+1
        sta XBEG+1
        ldz #2
        lda [TT32],z
        sta Y0
        lda #0
        sta Y0+1
        sta YBEG
        lda #<320
        sta XEND
        lda #>320
        sta XEND+1
        lda #200
        sta YEND
        lda #0
        sta XBEG
        sta XBEG+1
        ldz #8                  ; its own look
        lda TK
        cmp TPICK
        bne .pr
        ldz #10                 ; picked
.pr:    lda TK
        cmp TTBPRESSED
        bne .set
        ldz #12                 ; pressed
.set:   lda [TT32],z
        sta SPR
        inz
        lda [TT32],z
        sta SPR+1
        cmp #$ff
        beq .n
        jsr sprsetup
        jsr blit
.n:     inc TK
        bra .l
; TT32 = button TK's entry
ttbent: ldx #3
.c:     lda TTB,x
        sta TT32,x
        dex
        bpl .c
        lda TK
        asl a
        asl a
        asl a
        asl a
        jmp ttadd
ttbkey: lda TKEY
        cmp #145                ; up / left: the one before
        beq .prev
        cmp #157
        beq .prev
        cmp #17                 ; down / right / tab: the next
        beq .next
        cmp #29
        beq .next
        cmp #9
        beq .next
        cmp #13
        beq .press
        cmp #' '
        beq .press
        rts
.prev:  lda TPICK
        bne .p1
        lda TTBN
.p1:    sec
        sbc #1
        sta TPICK
        jmp drawtitle
.next:  lda TPICK
        clc
        adc #1
        cmp TTBN
        bcc .n1
        lda #0
.n1:    sta TPICK
        jmp drawtitle
.press: lda TPICK               ; its pressed look, then its event (as the Introduction's)
        sta TTBPRESSED
        jsr drawtitle
        lda #$ff
        sta TTBACTION
        sta TTBPRESSED
        lda TPICK
        sta TK
        jsr ttbent
        ldz #14
        lda [TT32],z
        sta T3
        inz
        lda [TT32],z
        sta T4
        jsr codeat
        lda #17                 ; (its page's trigger: a button's)
        sta CURTRIG
        jmp runtitleev

HASPIC: .word 0
ACKS:   .fill 4
INTROLEN: .word 0
INTRO:  .fill 4
TTBN:   .byte 0
TTB:    .fill 4
TPICK:  .byte 0
TTBPRESSED: .byte $ff
TK:     .byte 0
TY0:    .byte 0
TKEY:   .byte 0
PLAYED: .byte 0
