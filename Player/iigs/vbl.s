; Sandcastle RPG Maker - Apple IIgs player: THE MUSIC ON THE VERTICAL BLANK (b1148 - the user, 2026-12-30: "like the Amiga - it
; marries the vertical blank"). The Sound Composer's songs (seq.s) are played a tick each vertical blank by a heartbeat task
; (Miscellaneous Tool Set SetHeartBeat), 60 times a second - however busy the game is. This engine is for NTSC (60 Hz) machines
; only, no exception: at the start the vertical blanks in one second of the clock chip's are counted - about 50, a PAL machine:
; no sound at all (every sound refused) and, once the game is up, "Wrong region ... Audio muted." in the text area (no text area:
; floating over the Avatar).
W_WRONGREG = 148

VblInstall:
        jsr VqMeasure           ; carry set: 50 Hz
        bcc .ntsc
        lda #1
        sta >VqPal
        stz SndCount            ; every sound refused (sound.s PlaySound)
        rts
.ntsc:  sep #$20                ; the handler's data bank and direct page: the program's
        .a8
        phb
        pla
        sta >VqB
        rep #$20
        .a16
        tdc
        sta >VqD
        lda #bank(VqTask)
        pha
        lda #VqTask
        pha
        tool $1203              ; SetHeartBeat
        bcs .o
        lda #1
        sta >VqOn
.o:     rts

VblRemove:
        lda >VqOn
        beq .o
        lda #0
        sta >VqOn
        lda #bank(VqTask)
        pha
        lda #VqTask
        pha
        tool $1303              ; DelHeartBeat
.o:     rts

; the heartbeat task (each vertical blank, interrupts off): the song a tick on
VqHandler:
        php
        rep #$30
        .a16
        .i16
        pha
        phx
        phy
        phb
        phd
        lda >VqD
        tcd
        sep #$20
        .a8
        lda >VqB
        pha
        plb
        rep #$20
        .a16
        lda #1                  ; again next vertical blank
        sta >VqCnt
        lda >VqOn
        beq .o
        jsr SeqBeat             ; (seq.s)
.o:     pld
        plb
        rep #$30
        ply
        plx
        pla
        plp
        rtl

; carry set: about 50 vertical blanks in a second of the clock chip's (a PAL machine). (A clock that never ticks: taken as NTSC.)
VqMeasure:
        jsr VqTick
        sta >VqT1
        jsr VqSec
        sta >VqS0
.w1:    jsr VqOut
        bcs .ok
        jsr VqSec
        cmp >VqS0
        beq .w1
        sta >VqS0
        jsr VqTick
        sta >VqT0
.w2:    jsr VqOut
        bcs .ok
        jsr VqSec
        cmp >VqS0
        beq .w2
        jsr VqTick
        sec
        sbc >VqT0
        cmp #55
        bcs .ok
        sec
        rts
.ok:    clc
        rts
; carry set: more than 3 seconds gone (the clock not ticking)
VqOut:  jsr VqTick
        sec
        sbc >VqT1
        cmp #180
        rts
VqTick: pha
        pha
        tool $2503              ; GetTick (each vertical blank)
        pla
        plx
        rts
; A = the clock's seconds
VqSec:  pha
        pha
        pha
        pha
        tool $0D03              ; ReadTimeHex
        pla
        plx
        plx
        plx
        and #$00FF
        rts

; at the first prompt (talk.s PromptLine): on a PAL machine the words, once
VqSay:  lda >VqPal
        beq .o
        lda >VqSaid
        bne .o
        lda #1
        sta >VqSaid
        lda >VbFloat
        beq .txt
        ldx #W_WRONGREG*4       ; no text area: over the Avatar
        lda WordTab,x
        sta FmtName
        lda WordTab+2,x
        sta FmtName+2
        lda #AvRec
        sta WP
        lda MyBank
        sta WP+2
        jmp FloatAdd
.txt:   jsr NewLine
        lda #W_WRONGREG
        jmp Format              ; (then the prompt after it)
.o:     rts

        .far
VqOn:   .dw 0
VqPal:  .dw 0
VqSaid: .dw 0
VqB:    .dw 0
VqD:    .dw 0
VqS0:   .dw 0
VqT0:   .dw 0
VqT1:   .dw 0
; the task record (the Miscellaneous Tool Set's): link, count, signature $A55A, then its code - a jump to the handler
VqTask: .dd 0
VqCnt:  .dw 1
        .dw $A55A
        .db $5C
        .dl VqHandler
        .near
