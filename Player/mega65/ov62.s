; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 62: the characters' own lines (b1134 - the IIgs's gcmore.s VBark,
; Windows' Bark and the Character Editor's Verbose tab; Ultima 6: in the text area, "Name: \"words\"" - word 143).
; GAME.DAT M_VERBOSE: u16 bytes after it, then u16 who - each u16 map, u16 place ($FFFF $FFFF the Avatar), u16 its set (bytes
; from the count); the sets: 30 situations, each u8 lines then each line's name.
        jmp vbark               ; +0 A = the situation, WP = who: carry set if a line was said
        jmp partybark           ; +3 A = the situation: one of the party's humans says a line (Windows' PartyBark)
        jmp avbark              ; +6 A = the situation: the Avatar says a line
        jmp hurtwp              ; +9 WP about to have HWNL / HWNH hit points (less): 1 in 2 "Ouch!" from half to below (Windows' Damage)
        jmp fleebark            ; +12 Q32 starts to run (under 3 HP): the first time, 2 in 3 its scream (Windows' RunAway)
        jmp floatdraw           ; +15 the floating lines into the view (drawview, no text area - b1139)
        jmp floatrun            ; +18 the idle loop: a line whose time is up goes (the view drawn again)
        jmp thpre               ; +21 Get, before: whose is FP32? ("stolen" kept) - theft (b1144)
        jmp thpost              ; +24 Get, after: seen taking what isn't ours?

W_SAYSLINE = 143
HWNL = $1150                    ; hurtwp's hit points to be (free RAM - its callers set them)
HWNH = $1151

vbark:  sta VBK
        lda #0
        sta VBSAID
        ldx #3
.sv:    lda P32,x
        sta VBP32,x
        lda WP,x
        sta VBWP,x
        dex
        bpl .sv
        lda EXA
        sta VBEA
        lda EXA+1
        sta VBEA+1
        lda EXC
        sta VBEC
        lda EXC+1
        sta VBEC+1
        jsr wpisav
        bcc .nav
        lda AVDEAD
        ora AVDOWN
        beq .av
        jmp .o
.av:    lda #$ff
        sta VBMAP
        sta VBMAP+1
        sta VBIDX
        sta VBIDX+1
        jmp .find
.nav:   ldz #C_FLAGS            ; dead or knocked out: nothing
        lda [WP],z
        and #4+32
        beq .up
        jmp .o
.up:    sec                     ; a member (PARTYT, 8 x 64): its map and place (58, 60)
        lda WP
        sbc #<PARTYT
        sta T3
        lda WP+1
        sbc #>PARTYT
        sta T4
        lda WP+2
        sbc #(PARTYT >> 16)
        bne .map
        lda WP+3
        bne .map
        lda T4
        cmp #2
        bcs .map
        ldz #58
        lda [WP],z
        sta VBMAP
        inz
        lda [WP],z
        sta VBMAP+1
        inz
        lda [WP],z
        sta VBIDX
        inz
        lda [WP],z
        sta VBIDX+1
        jmp .find
.map:   ldz #0                  ; one of this map's: on the screen?
        lda [WP],z
        sec
        sbc PX
        clc
        adc HALFC
        cmp VCL
        bcc .vx
        jmp .o
.vx:    ldz #2
        lda [WP],z
        sec
        sbc PY
        clc
        adc HALFR
        cmp VRL
        bcc .vy
        jmp .o
.vy:    sec                     ; its place: (WP - CHRS) / 64; its map: this one
        lda WP
        sbc CHRS
        sta T3
        lda WP+1
        sbc CHRS+1
        sta T4
        lda WP+2
        sbc CHRS+2
        sta T5
        ldx #6
.dv:    lsr T5
        ror T4
        ror T3
        dex
        bne .dv
        lda T3
        sta VBIDX
        lda T4
        sta VBIDX+1
        lda CURBITS
        lsr a
        lsr a
        lsr a
        lsr a
        sta VBMAP
        lda #0
        sta VBMAP+1
.find:  lda #M_VERBOSE
        jsr part
        ldz #2                  ; (b1137: no text area - the lines float; their colour)
        lda [P32],z
        sta VBFLT
        ldz #4
        lda [P32],z
        sta VBFLC
        lda #6                  ; past its byte count and those: the count
        jsr p32add
        ldx #3
.b:     lda P32,x
        sta VBB,x
        dex
        bpl .b
        ldz #0
        lda [P32],z
        sta VBN
        inz
        lda [P32],z
        sta VBN+1
        lda #2
        jsr p32add
.w:     lda VBN
        ora VBN+1
        bne .w1
        jmp .o
.w1:    ldz #0
        lda [P32],z
        cmp VBMAP
        bne .wn
        inz
        lda [P32],z
        cmp VBMAP+1
        bne .wn
        inz
        lda [P32],z
        cmp VBIDX
        bne .wn
        inz
        lda [P32],z
        cmp VBIDX+1
        beq .got
.wn:    lda #6
        jsr p32add
        lda VBN
        bne .w2
        dec VBN+1
.w2:    dec VBN
        jmp .w
.got:   lda #0                  ; (a set found: VBT its lines for the situation - theft's count)
        sta VBT
        ldz #4                  ; its set: the count's place + it
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        ldx #3
.c:     lda VBB,x
        sta P32,x
        dex
        bpl .c
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .k0
        inc P32+2
.k0:    lda VBK
        sta VBN
.k:     lda VBN                 ; past the situations before
        beq .kd
        ldz #0
        lda [P32],z
        asl a
        sta T3
        lda #0
        rol a
        sta T4
        inc T3
        bne .k1
        inc T4
.k1:    clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .k2
        inc P32+2
.k2:    dec VBN
        jmp .k
.kd:    ldz #0
        lda [P32],z
        bne .has
        jmp .o
.has:   sta VBT                 ; how many: one of them (screaming in fear: the first, 3 in 4 - Windows)
        lda VBCNT               ; (b1144: only how many - theft's warnings)
        beq .nc
        jmp .o
.nc:    lda VBFORCE             ; (b1144: this one - theft's warnings, in order)
        cmp #$ff
        beq .nf
        cmp VBT
        bcc .pk
        jmp .o
.nf:    lda VBT
        lda VBK
        cmp #4
        bne .r
        lda VBT
        cmp #2
        bcc .r
        lda #0
        ldx #3
        jsr rnd
        beq .r
        lda #0
        bra .pk
.r:     lda VBT
        sec
        sbc #1
        tax
        lda #0
        jsr rnd
.pk:    asl a                   ; its name: at 1 + 2 x it
        clc
        adc #1
        taz
        lda [P32],z
        sta VBL
        inz
        lda [P32],z
        sta VBL+1
        ldx #3                  ; the one saying it: {1} (the Avatar: its own name, USEWHO 0)
.rw:    lda VBWP,x
        sta WP,x
        dex
        bpl .rw
        jsr wpisav
        bcs .say
        ldz #C_NAME
        lda [WP],z
        pha
        inz
        lda [WP],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.wn2:   lda TP32,x
        sta WHONAME,x
        dex
        bpl .wn2
        lda #1
        sta USEWHO
.say:   lda VBL
        ldx VBL+1
        ldy #1
        jsr strof
        ldx #3
.fn:    lda TP32,x
        sta FMTNAME,x
        dex
        bpl .fn
        lda VBFLT               ; no text area: over its head instead (b1139 - as Windows)
        beq .tx
        lda #0
        sta USEWHO
        jsr floatadd
        jmp .sd
.tx:    lda #W_SAYSLINE
        ldx #0
        jsr format
        jsr newline             ; (its own line, as the IIgs's)
        lda #0
        sta USEWHO
.sd:
        lda #1
        sta VBSAID
.o:     ldx #3
.rs:    lda VBP32,x
        sta P32,x
        lda VBWP,x
        sta WP,x
        dex
        bpl .rs
        lda VBEA
        sta EXA
        lda VBEA+1
        sta EXA+1
        lda VBEC
        sta EXC
        lda VBEC+1
        sta EXC+1
        lda VBSAID              ; carry set: said
        lsr a
        rts

; A = a random number A..X (rand1: EXA..EXC)
rnd:    sta EXA
        stx EXC
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        rts

; P32 += A
p32add: clc
        adc P32
        sta P32
        bcc .o
        inc P32+1
        bne .o
        inc P32+2
.o:     rts

; A = the situation: the party's humans, from a random one on, till one says it
partybark:
        sta VBPK
        ldx #3
.s:     lda WP,x
        sta VBPW,x
        dex
        bpl .s
        lda PARTYN
        sta VBPN
        inc VBPN
        lda #0
        ldx PARTYN
        jsr rnd
        sta VBPI
        lda VBPN
        sta VBPC
.l:     lda VBPC
        beq .o
        lda VBPI
        bne .m
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        bra .b
.m:     sec                     ; member n - 1: PARTYT + (n - 1) x 64
        sbc #1
        sta T3
        lda #0
        sta T4
        ldx #6
.x64:   asl T3
        rol T4
        dex
        bne .x64
        clc
        lda T3
        adc #<PARTYT
        sta WP
        lda T4
        adc #>PARTYT
        sta WP+1
        lda #(PARTYT >> 16)
        adc #0
        sta WP+2
        lda #0
        sta WP+3
.b:     lda VBPK
        jsr vbark
        bcs .o
        inc VBPI
        lda VBPI
        cmp VBPN
        bcc .n
        lda #0
        sta VBPI
.n:     dec VBPC
        bra .l
.o:     ldx #3
.r:     lda VBPW,x
        sta WP,x
        dex
        bpl .r
        rts

; A = the situation: the Avatar says it
avbark: sta VBPK
        ldx #3
.s:     lda WP,x
        sta VBPW,x
        dex
        bpl .s
        lda #<AVREC
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        lda VBPK
        jsr vbark
        ldx #3
.r:     lda VBPW,x
        sta WP,x
        dex
        bpl .r
        rts

; WP about to have HWNL / HWNH hit points (signed, less than now): from half or more to below half, still up - 1 in 2
hurtwp: lda EXA                 ; (EXA, EXC kept: the caller's)
        sta VBEA2
        lda EXA+1
        sta VBEA2+1
        lda EXC
        sta VBEC2
        lda EXC+1
        sta VBEC2+1
        jsr .h
        php
        lda VBEA2
        sta EXA
        lda VBEA2+1
        sta EXA+1
        lda VBEC2
        sta EXC
        lda VBEC2+1
        sta EXC+1
        plp
        rts
.h:     ldz #C_MAXHP+1          ; the half
        lda [WP],z
        lsr a
        sta VBHH
        dez
        lda [WP],z
        ror a
        sta VBHL
        ldz #C_HP+1             ; now: half or more (and not below 0)
        lda [WP],z
        bmi .o
        cmp VBHH
        bcc .o
        bne .n
        dez
        lda [WP],z
        cmp VBHL
        bcc .o
.n:     lda HWNH                ; after: above 0 ...
        bmi .o
        ora HWNL
        beq .o
        lda HWNH                ; ... and below half
        cmp VBHH
        bcc .y
        bne .o
        lda HWNL
        cmp VBHL
        bcs .o
.y:     lda #0
        ldx #1
        jsr rnd
        bne .o
        lda #3
        jmp vbark
.o:     clc
        rts

VBK:    .byte 0
VBCNT:  .byte 0
VBFORCE: .byte $ff
VBFLT:  .byte 0
VBFLC:  .byte 0
VBSAID: .byte 0
VBT:    .byte 0
VBN:    .word 0
VBMAP:  .word 0
VBIDX:  .word 0
VBL:    .word 0
VBB:    .fill 4
VBP32:  .fill 4
VBWP:   .fill 4
VBEA:   .word 0
VBEC:   .word 0
VBPK:   .byte 0
VBPN:   .byte 0
VBPI:   .byte 0
VBPC:   .byte 0
VBPW:   .fill 4
VBEA2:  .word 0
VBEC2:  .word 0
VBHL:   .byte 0
VBHH:   .byte 0

; Q32 starts to run: the first time (the last 8 that ran remembered, FRTAB - free RAM, kept between overlays), 2 in 3 its scream
FRTAB = $1160                   ; 8 x 4 bytes, then FRNEXT
FRNEXT = $1180
fleebark:
        ldx #0
.f:     lda FRTAB,x
        cmp Q32
        bne .n
        lda FRTAB+1,x
        cmp Q32+1
        bne .n
        lda FRTAB+2,x
        cmp Q32+2
        beq .o                  ; ran before
.n:     inx
        inx
        inx
        inx
        cpx #32
        bcc .f
        lda FRNEXT
        and #7
        asl a
        asl a
        tax
        lda Q32
        sta FRTAB,x
        lda Q32+1
        sta FRTAB+1,x
        lda Q32+2
        sta FRTAB+2,x
        inc FRNEXT
        lda #0
        ldx #2
        jsr rnd
        beq .o
        ldx #3
.s:     lda WP,x
        sta VBFW,x
        lda Q32,x
        sta WP,x
        dex
        bpl .s
        lda #4
        jsr vbark
        ldx #3
.r:     lda VBFW,x
        sta WP,x
        dex
        bpl .r
.o:     rts
VBFW:   .fill 4

; ---- floating lines (a HUD with no text area - b1139, the IIgs's gcmore.s FloatAdd): 4 at most, 3 seconds each, at $1184 -
; each on, x, y (its square), the words (4: TP32 of FMTNAME), until (FRAMES, 2) - free RAM, kept between overlays
FLACT = $1183                   ; (free RAM: 1 while any line floats - the core's idle loop asks then)
floatadd:
        inc FLNX
        lda FLNX
        and #3
        tax
        lda FLOFS,x
        tax
        jsr wpisav
        bcc .c
        lda PX
        sta FLTB+1,x
        lda PY
        sta FLTB+2,x
        bra .w
.c:     ldz #0
        lda [WP],z
        sta FLTB+1,x
        ldz #2
        lda [WP],z
        sta FLTB+2,x
.w:     lda FMTNAME
        sta FLTB+3,x
        lda FMTNAME+1
        sta FLTB+4,x
        lda FMTNAME+2
        sta FLTB+5,x
        lda FMTNAME+3
        sta FLTB+6,x
        clc
        lda FRAMES
        adc #150                ; 3 seconds (50 frames a second)
        sta FLTB+7,x
        lda FRAMES+1
        adc #0
        sta FLTB+8,x
        lda #1
        sta FLTB,x
        sta FLACT
        jmp drawview
FLOFS:  .byte 0, 10, 20, 30
; into the view: each line over its square, centred (drawch: the hidden view while drawview draws)
floatdraw:
        ldy #0
.l:     ldx FLOFS,y
        lda FLTB,x
        bne .on
        jmp .n
.on:    sty FLY
        lda FLTB+1,x            ; its square in the view?
        sec
        sbc CVX
        clc
        adc HALFC
        cmp VCL
        bcc .ix
        jmp .n0
.ix:    sta FLC
        lda FLTB+2,x
        sec
        sbc CVY
        clc
        adc HALFR
        cmp VRL
        bcc .iy
        jmp .n0
.iy:    sta FLRW
        lda FLTB+3,x
        sta FP32
        lda FLTB+4,x
        sta FP32+1
        lda FLTB+5,x
        sta FP32+2
        lda FLTB+6,x
        sta FP32+3
        jsr fltwidth            ; FLW: its width in pixels
        lda FLC                 ; x: the view's left + square x 16 + 8 - width / 2
        sta PENX
        lda #0
        sta PENX+1
        ldx #4
.x16:   asl PENX
        rol PENX+1
        dex
        bne .x16
        clc
        lda PENX
        adc VXL
        sta PENX
        lda PENX+1
        adc VXL+1
        sta PENX+1
        lda FLW+1
        lsr a
        lda FLW
        ror a
        sta T5
        sec
        lda PENX
        adc #7                  ; (+8, with the carry)
        sta PENX
        bcc .xc
        inc PENX+1
.xc:    sec
        lda PENX
        sbc T5
        sta PENX
        lda PENX+1
        sbc #0
        sta PENX+1
        bpl .xp
        lda #0
        sta PENX
        sta PENX+1
.xp:    lda FLRW                ; y (the baseline): the view's top + square y x 16 - 2
        asl a
        asl a
        asl a
        asl a
        clc
        adc VYL
        sec
        sbc #2
        bcs .yp
        lda #8
.yp:    cmp #8
        bcs .yq
        lda #8
.yq:    sta PENY
        lda VBFLC               ; its colour ($FF: white)
        cmp #$ff
        bne .cl
        lda #1
.cl:    jsr setcolor
        ldz #0
.ch:    lda [FP32],z
        beq .n0
        phz
        jsr drawch
        plz
        inz
        bra .ch
.n0:    ldy FLY
.n:     iny
        cpy #4
        bcs .d
        jmp .l
.d:     rts
; FLW = the width of the C string at FP32
fltwidth:
        lda #0
        sta FLW
        sta FLW+1
        ldz #0
.l:     lda [FP32],z
        beq .d
        phz
        jsr chwidth
        plz
        clc
        adc FLW
        sta FLW
        bcc .n
        inc FLW+1
.n:     inz
        bra .l
.d:     rts
; the idle loop: lines whose time is up go - the view drawn again
floatrun:
        lda #0
        sta FLR
        ldy #0
.l:     ldx FLOFS,y
        lda FLTB,x
        beq .n
        sec                     ; now - until: not below 0 - over
        lda FRAMES
        sbc FLTB+7,x
        lda FRAMES+1
        sbc FLTB+8,x
        bmi .n
        lda #0
        sta FLTB,x
        inc FLR
.n:     iny
        cpy #4
        bcc .l
        lda FLTB                ; any still on?
        ora FLTB+10
        ora FLTB+20
        ora FLTB+30
        bne .on
        sta FLACT
.on:    lda FLR
        beq .o
        jmp drawview
.o:     rts
FLTB:   .fill 40                ; (b1139: its own - $1184 on is written by something else)
FLNX:   .byte 0
FLY:    .byte 0
FLC:    .byte 0                 ; (its square in the view: glyph uses T3 / T4)
FLRW:   .byte 0
FLW:    .word 0
FLR:    .byte 0

; ---- theft (b1144 - the IIgs's gcmore.s Theft; Windows' CheckTheft / Theft / AttackPlayer) ----
; GAME.DAT M_THEFT: u16 bytes; u16 owned (object, owner's map, place, faction - $FFFF none); u16 ally pairs; u16 penalties.
thpre:  lda #0
        sta THON
        ldx #3
.s:     lda FP32,x
        sta THFP,x
        dex
        bpl .s
        lda #4                  ; up through its bags (4 deep)
        sta THD
.up:    jsr thindex             ; THO = FP32's number
        jsr thfind
        bcs .own
        ldz #7                  ; inside: its bag (+14)
        lda [FP32],z
        and #1
        beq .o
        dec THD
        beq .o
        ldz #14
        lda [FP32],z
        sta T3
        inz
        lda [FP32],z
        sta T4
        ldx #4
.x16:   asl T3
        rol T4
        dex
        bne .x16
        clc
        lda OBJS
        adc T3
        sta FP32
        lda OBJS+1
        adc T4
        sta FP32+1
        lda OBJS+2
        adc #0
        sta FP32+2
        lda OBJS+3
        sta FP32+3
        bra .up
.own:   lda #1
        sta THON
        ldx #3
.r:     lda THFP,x
        sta FP32,x
        dex
        bpl .r
        lda #2                  ; "stolen" (history - H_STOLEN): its name
        sta HSK
        ldz #8
        lda [FP32],z
        sta HSA
        inz
        lda [FP32],z
        sta HSA+1
        lda #0
        sta HSB
        sta HSB+1
        jsr histrec
.o:     ldx #3
.r2:    lda THFP,x
        sta FP32,x
        dex
        bpl .r2
        rts
; THO = (FP32 - OBJS) / 16
thindex:
        sec
        lda FP32
        sbc OBJS
        sta T3
        lda FP32+1
        sbc OBJS+1
        sta T4
        lda FP32+2
        sbc OBJS+2
        sta T5
        ldx #4
.d:     lsr T5
        ror T4
        ror T3
        dex
        bne .d
        lda T3
        sta THO
        lda T4
        sta THO+1
        rts
; carry set: object THO owned - THMAP, THPLC, THFAC (P32 at the owned count after)
thfind: lda #M_THEFT
        jsr part
        lda #2
        jsr p32add
        ldz #0
        lda [P32],z
        sta THN
        inz
        lda [P32],z
        sta THN+1
        lda #2
        jsr p32add
.l:     lda THN
        ora THN+1
        beq .no
        ldz #0
        lda [P32],z
        cmp THO
        bne .n
        inz
        lda [P32],z
        cmp THO+1
        bne .n
        ldz #2
        lda [P32],z
        sta THMAP
        ldz #4
        lda [P32],z
        sta THPLC
        inz
        lda [P32],z
        sta THPLC+1
        ldz #6
        lda [P32],z
        sta THFAC
        inz
        lda [P32],z
        sta THFAC+1
        sec
        rts
.n:     lda #8
        jsr p32add
        lda THN
        bne .d
        dec THN+1
.d:     dec THN
        bra .l
.no:    clc
        rts
; Get, after: a theft if it was owned
thpost: lda THON
        bne .t
        rts
.t:     lda #0
        sta THON
        lda PX                  ; Exult's chunk (16 x 16) changed: the warnings start again
        lsr a
        lsr a
        lsr a
        lsr a
        cmp THCX
        bne .ch
        lda PY
        lsr a
        lsr a
        lsr a
        lsr a
        cmp THCY
        beq .sc
.ch:    lda PX
        lsr a
        lsr a
        lsr a
        lsr a
        sta THCX
        lda PY
        lsr a
        lsr a
        lsr a
        lsr a
        sta THCY
        lda #0
        sta THWARN
.sc:    lda #$ff
        sta THWIT
        sta THNEAR
        lda #99
        sta THWD
        sta THND
        lda #13
        sta THMAX
        lda #0
        sta THI
.l:     lda THI
        cmp CHRN
        bcs .scd
        jsr threc
        jsr thsym
        bcc .nx
        lda THDIST
        cmp THND
        bcs .nn
        sta THND
        lda THI
        sta THNEAR
.nn:    jsr thfacing
        bcc .nx
        lda THDIST
        cmp THWD
        bcs .nx
        sta THWD
        lda THI
        sta THWIT
.nx:    inc THI
        bra .l
.scd:   lda THWIT
        cmp #$ff
        bne .seen
        lda THNEAR              ; not seen: 1 in 2 the nearest heard something
        cmp #$ff
        beq .o
        lda #0
        ldx #1
        jsr rnd
        bne .o
        lda THNEAR
        sta THI
        jsr threc
        jsr newline
        lda #7
        jsr vbark
.o:     rts
.seen:  lda THFAC+1             ; its faction thinks less of the Avatar
        cmp #$ff
        beq .nf
        jsr thpenalty
.nf:    jsr newline
        lda THWIT
        sta THI
        jsr threc
        jsr thface
        lda #<(OV+21)           ; it follows the Avatar (overlay 12)
        sta OVTGT
        lda #>(OV+21)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #12
        jsr ovcall
        inc THWARN
        lda #1                  ; its warnings: how many (no lines at all: 3; its set, none for this: none)
        sta VBCNT
        lda #$ff
        sta VBT
        lda #6
        jsr vbark
        lda #0
        sta VBCNT
        lda VBT
        cmp #$ff
        bne .hl
        lda #3
        sta VBT
.hl:    lda THWARN
        cmp VBT
        beq .w
        bcs .atk
.w:     sec
        sbc #1
        sta VBFORCE
        lda #6
        jsr vbark
        lda #$ff
        sta VBFORCE
        rts
.atk:   lda #5                  ; all warned: it calls for help; it and up to 2 more of its side attack (within 20)
        jsr vbark
        jmp thattack
; WP = this map's character THI
threc:  lda THI
        sta T3
        lda #0
        sta T4
        ldx #6
.x:     asl T3
        rol T4
        dex
        bne .x
        clc
        lda CHRS
        adc T3
        sta WP
        lda CHRS+1
        adc T4
        sta WP+1
        lda CHRS+2
        adc #0
        sta WP+2
        lda CHRS+3
        sta WP+3
        rts
; carry set: WP up, on the owner's side, within THMAX, sees the Avatar - THDIST
thsym:  ldz #6                  ; dead, gone, asleep, knocked out
        lda [WP],z
        and #4+8+16+32
        beq .up
        jmp .no
.up:    ldz #0
        lda [WP],z
        sec
        sbc PX
        bcs .ax
        eor #$ff
        adc #1
.ax:    sta THDIST
        ldz #2
        lda [WP],z
        sec
        sbc PY
        bcs .ay
        eor #$ff
        adc #1
.ay:    cmp THDIST
        bcc .dd
        sta THDIST
.dd:    lda THDIST
        cmp THMAX
        bcc .in
        jmp .no
.in:    lda CURBITS             ; the owner itself?
        lsr a
        lsr a
        lsr a
        lsr a
        cmp THMAP
        bne .fa
        lda THPLC+1
        bne .fa
        lda THI
        cmp THPLC
        beq .sees
.fa:    lda THFAC+1
        cmp #$ff
        beq .no
        ldz #C_NAME             ; its faction (overlay 21)
        lda [WP],z
        sta $1152
        inz
        lda [WP],z
        sta $1153
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #21
        jsr ovcall
        bcc .no
        lda $1154
        cmp THFAC
        bne .al
        lda $1155
        cmp THFAC+1
        beq .sees
.al:    jsr thally
        bcc .no
.sees:  lda PX                  ; nothing between it and the Avatar (overlay 61)
        sta LCX0
        lda PY
        sta LCY0
        ldz #0
        lda [WP],z
        sta LCX1
        ldz #2
        lda [WP],z
        sta LCY1
        lda #30
        sta LCMAX
        lda #0
        sta LCSND
        lda #<OV
        sta OVTGT
        lda #>OV
        sta OVTGT+1
        lda #0
        sta OVA
        lda #61
        jsr ovcall
        bcs .no
        sec
        rts
.no:    clc
        rts
; carry set: faction $1154 and THFAC are allies (GAME.DAT's pairs)
thally: jsr thfind0
        ldz #0
        lda [P32],z
        sta THN
        inz
        lda [P32],z
        sta THN+1
        lda #2
        jsr p32add
.l:     lda THN
        ora THN+1
        beq .no
        ldz #0
        lda [P32],z
        cmp $1154
        bne .n
        inz
        lda [P32],z
        cmp $1155
        bne .n
        ldz #2
        lda [P32],z
        cmp THFAC
        bne .n
        inz
        lda [P32],z
        cmp THFAC+1
        bne .n
        sec
        rts
.n:     lda #4
        jsr p32add
        lda THN
        bne .d
        dec THN+1
.d:     dec THN
        bra .l
.no:    clc
        rts
; P32 = the ally pairs' count (past the owned things)
thfind0:
        lda #M_THEFT
        jsr part
        lda #2
        jsr p32add
        ldz #0
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        ldx #3                  ; x 8 + 2
.m:     asl T3
        rol T4
        dex
        bne .m
        lda #2
        jsr p32add
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .o
        inc P32+2
.o:     rts
; carry set: WP faces the Avatar (S 0, N 1, E 2, W 3) or follows someone already (overlay 12)
thfacing:
        lda #<(OV+24)
        sta OVTGT
        lda #>(OV+24)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #12
        jsr ovcall
        bcs .y
        jsr thtoward
        ldz #8
        cmp [WP],z
        beq .y
        clc
        rts
.y:     sec
        rts
; A = the way from WP to the Avatar
thtoward:
        lda PX
        sec
        ldz #0
        sbc [WP],z
        sta THDX
        bpl .px
        eor #$ff
        clc
        adc #1
.px:    sta THT
        lda PY
        sec
        ldz #2
        sbc [WP],z
        sta THDY
        bpl .py
        eor #$ff
        clc
        adc #1
.py:    cmp THT
        bcs .v
        lda THDX
        bmi .w
        lda #2
        rts
.w:     lda #3
        rts
.v:     lda THDY
        bmi .nn
        lda #0
        rts
.nn:    lda #1
        rts
thface: jsr thtoward
        ldz #8
        sta [WP],z
        rts
; THFAC's relationship less its theft penalty (overlay 21)
thpenalty:
        jsr thfind0             ; past the ally pairs
        ldz #0
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        lda #2
        jsr p32add
        clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .c
        inc P32+2
.c:     ldz #0
        lda [P32],z
        sta THN
        inz
        lda [P32],z
        sta THN+1
        lda #2
        jsr p32add
.l:     lda THN
        ora THN+1
        beq .o
        ldz #0
        lda [P32],z
        cmp THFAC
        bne .n
        inz
        lda [P32],z
        cmp THFAC+1
        bne .n
        ldz #2
        lda [P32],z
        sta $1156
        lda THFAC
        sta $1154
        lda THFAC+1
        sta $1155
        lda #<(OV+12)
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #21
        jmp ovcall
.n:     lda #4
        jsr p32add
        lda THN
        bne .d
        dec THN+1
.d:     dec THN
        bra .l
.o:     rts
; the witness and up to 2 more of its side (within 20, seeing the Avatar) turn on the Avatar
thattack:
        lda #21
        sta THMAX
        lda #3
        sta THT
        lda #0
        sta THI
.l:     lda THI
        cmp CHRN
        bcs .o
        jsr threc
        lda THI
        cmp THWIT
        beq .y
        jsr thsym
        bcc .n
.y:     ldz #6                  ; hostile now
        lda [WP],z
        ora #2
        sta [WP],z
        dec THT
        beq .o
.n:     inc THI
        bra .l
.o:     rts
THON:   .byte 0
THD:    .byte 0
THFP:   .fill 4
THO:    .word 0
THN:    .word 0
THMAP:  .byte 0
THPLC:  .word 0
THFAC:  .word 0
THCX:   .byte $ff
THCY:   .byte $ff
THWARN: .byte 0
THWIT:  .byte 0
THNEAR: .byte 0
THWD:   .byte 0
THND:   .byte 0
THMAX:  .byte 13
THI:    .byte 0
THDIST: .byte 0
THT:    .byte 0
THDX:   .byte 0
THDY:   .byte 0
