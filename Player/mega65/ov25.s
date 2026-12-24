; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 25: the weather (the IIgs's weather.s - U6GameWindow.Weather.cs):
; each map's own (Edit > Map Weather) when the Avatar arrives - rain slanting with the wind, snow drifting, hail, storms
; (heavier rain); each hour it may turn (clear, or the map's own at a new strength); Change Weather (op 36). Drawn over the
; view after the night's shading; moved about 7 times a second while walking. b986. (Lightning, cloud shadows, the
; overcast, the rain sound, roofs and Caves: with their ports.)
        jmp wdraw               ; +0 the drops drawn into the view (the core's drawview, WXON on)
        jmp wtick               ; +3 each 7 frames: a new map's weather; the drops moved, the view drawn again
        jmp whour               ; +6 each game hour: it may turn
        jmp t_weather           ; +9 op 36 WEATHER kind strength clouds [variable]
        jmp wclear              ; +12 the weather clears (a weather egg's minutes run out)

wclear: lda #0
        sta WKIND
        sta WKIND+1
        jmp wbuild

W_CLEAR = 0
W_RAIN  = 1
W_SNOW  = 2
W_HAIL  = 3
W_STORM = 4
WMAXP   = 64
WP32    = $b0                   ; (overlay-local far pointer)

; ---- a new map: its own weather ----
wstart: lda CURMAP
        sta WMAP
        ldx #19                 ; clear
.z:     lda #0
        sta WT,x
        dex
        bpl .z
        lda #M_WEATHER
        jsr part
        ldz #0                  ; its count
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        bne .in
        lda CURMAP
        cmp T3
        bcs .b
.in:    lda CURMAP              ; its entry: 2 + map x 20
        sta T3
        lda #0
        sta T4
        asl T3                  ; x 4
        rol T4
        asl T3
        rol T4
        lda T3                  ; + x 16
        sta T5
        lda T4
        sta T6
        asl T5
        rol T6
        asl T5
        rol T6
        clc
        lda T3
        adc T5
        sta T3
        lda T4
        adc T6
        sta T4
        clc
        lda T3
        adc #2
        sta T3
        bcc .a
        inc T4
.a:     clc                     ; WP32 = P32 + it
        lda P32
        adc T3
        sta WP32
        lda P32+1
        adc T4
        sta WP32+1
        lda P32+2
        adc #0
        sta WP32+2
        lda P32+3
        adc #0
        sta WP32+3
        ldz #0
        ldx #0
.c:     lda [WP32],z
        sta WT,x
        inz
        inx
        cpx #20
        bne .c
.b:     lda WKIND
        sta WBASE
        jsr wcolours
        jmp wbuild

; the colours drops are drawn in: the palette's nearest to a pale blue (rain) and white (snow, hail) - INFO + 16 on
wcolours:
        lda WCOLS
        bne .o
        inc WCOLS
        lda #$aa
        sta CR
        lda #$bb
        sta CG
        lda #$dd
        sta CB
        jsr nearest
        sta RAINC
        lda #$ff
        sta CR
        sta CG
        sta CB
        jsr nearest
        sta ICEC
.o:     rts
; A = the palette's colour nearest CR, CG, CB (the sum of the three differences)
nearest:
        lda #0                  ; WP32 = INFO + 16 ($8040010)
        sta WP32+1
        lda #$10
        sta WP32
        lda #$04
        sta WP32+2
        lda #$08
        sta WP32+3
        lda #$ff
        sta BESTD
        sta BESTD+1
        lda #0
        sta BEST
        sta CI
.l:     ldz #0
        lda [WP32],z
        ldx CR
        jsr absdiff
        sta T3
        lda #0
        sta T4
        inz
        lda [WP32],z
        ldx CG
        jsr absdiff
        clc
        adc T3
        sta T3
        bcc .g
        inc T4
.g:     inz
        lda [WP32],z
        ldx CB
        jsr absdiff
        clc
        adc T3
        sta T3
        bcc .h
        inc T4
.h:     lda T4
        cmp BESTD+1
        bne .h1
        lda T3
        cmp BESTD
.h1:    bcs .n
        lda T3
        sta BESTD
        lda T4
        sta BESTD+1
        lda CI
        sta BEST
.n:     clc
        lda WP32
        adc #3
        sta WP32
        bcc .n1
        inc WP32+1
.n1:    inc CI
        bne .l
        lda BEST
        rts
; |A - X|
absdiff:
        stx T5
        sec
        sbc T5
        bcs .o
        eor #$ff
        adc #1
.o:     rts

; ---- the drops for the weather now ----
wbuild: lda #0
        sta WDROPS
        sta WXON
        jsr viewwh
        lda WKIND
        bne .some
        rts
.some:  ldx #30                 ; how many: base + strength x more / 100, a quarter of that (as the IIgs)
        ldy #140
        cmp #W_STORM
        bne .r
        ldx #80
        ldy #200
.r:     cmp #W_SNOW
        bne .h
        ldx #25
        ldy #110
.h:     cmp #W_HAIL
        bne .n
        ldx #20
        ldy #90
.n:     stx T7
        sty T5
        lda WINT                ; strength x more / 100
        jsr mul8
        jsr div100
        clc
        adc T7
        ror a                   ; (the carry in: the sum can pass 255)
        lsr a
        cmp #WMAXP
        bcc .p
        lda #WMAXP
.p:     sta WDROPS
        beq .o
        ldx #0
.d:     stx WI
        lda WVW
        jsr rndn
        ldx WI
        sta WPX,x
        lda WVH
        jsr rndn
        ldx WI
        sta WPY,x
        jsr dropspeed
        ldx WI
        inx
        cpx WDROPS
        bne .d
        lda #1
        sta WXON
.o:     rts

; X = a drop: its speed for the kind and wind (the IIgs's DropSpeed)
dropspeed:
        lda WKIND
        cmp #W_SNOW
        bne .nsnow
        lda WWX
        sta WVX,x
        lda #2
        sta WVY,x
        rts
.nsnow: cmp #W_HAIL
        bne .rain
        lda WWX
        asl a
        sta WVX,x
        lda #3
        jsr rndn
        ldx WI
        clc
        adc #8
        sta WVY,x
        rts
.rain:  lda WWX                 ; 3 a step sideways in the wind, a storm 6
        asl a
        clc
        adc WWX
        ldy WKIND
        cpy #W_STORM
        bne .rv
        asl a
.rv:    sta WVX,x
        lda #4
        jsr rndn
        ldx WI
        clc
        adc #10
        ldy WKIND
        cpy #W_STORM
        bne .rs
        clc
        adc #3
.rs:    sta WVY,x
        rts

; WVW, WVH: the view's size in pixels (at most 255)
viewwh: lda VCL
        jsr x16
        sta WVW
        lda VRL
        jsr x16
        sta WVH
        rts
x16:    cmp #16
        bcc .s
        lda #255
        rts
.s:     asl a
        asl a
        asl a
        asl a
        rts

; ---- each 7 frames ----
wtick:  lda CURMAP
        cmp WMAP
        beq .same
        jsr wstart
        jmp drawview
.same:  lda WXON
        bne .mv
        rts
.mv:    ldx #0                  ; each drop on: past the bottom - from the top again, somewhere new; across - wrapped
.d:     stx WI
        clc
        lda WPY,x
        adc WVY,x
        bcs .top
        cmp WVH
        bcc .y
.top:   sec
        sbc WVH
        cmp WVH
        bcc .t1
        lda #0
.t1:    sta WPY,x
        lda WVW
        jsr rndn
        ldx WI
        sta WPX,x
        bra .nx
.y:     sta WPY,x
        lda WVX,x               ; (signed)
        bmi .lft
        clc
        adc WPX,x
        bcs .wr
        cmp WVW
        bcc .x
.wr:    sec
        sbc WVW
        bra .x
.lft:   clc
        adc WPX,x
        bcs .x                  ; (still on)
        clc
        adc WVW
.x:     sta WPX,x
.nx:    ldx WI
        inx
        cpx WDROPS
        bne .d
        jmp drawview

; ---- each game hour: it may turn (changes by itself: its chance) ----
whour:  lda WCHG
        bne .c
        rts
.c:     lda #100
        jsr rndn
        cmp WCHANCE
        bcc .turn
        rts
.turn:  lda WKIND
        beq .on
        lda #W_CLEAR            ; over
        sta WKIND
        bra .b
.on:    lda WBASE               ; the map's own, at a new strength (20-100)
        beq .o
        sta WKIND
        lda #81
        jsr rndn
        clc
        adc #20
        sta WINT
.b:     jsr wbuild
        jmp drawview
.o:     rts

; ---- op 36 WEATHER kind strength clouds [u16 variable when the strength is 0] (4 / 6 bytes; weather.s OpWeather) ----
t_weather:
        ldz #1
        lda [TALKW],z
        sta WKIND
        inz
        lda [TALKW],z
        sta WINT
        inz
        lda [TALKW],z
        cmp #2
        bcs .k
        sta WCLOUDS
.k:     lda #4
        sta WLEN
        lda WINT                ; 0: the strength in the variable after (1-100)
        bne .b
        ldz #4
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA+1
        bmi .lo
        bne .hi
        lda EXA
        beq .lo
        cmp #101
        bcc .ok
.hi:    lda #100
        bra .ok
.lo:    lda #1
.ok:    sta WINT
        lda #6
        sta WLEN
.b:     lda CURMAP              ; (this map's from now on)
        sta WMAP
        jsr wcolours
        jsr wbuild
        jsr drawview
        lda WLEN
        jsr tpcadd
        jmp runtalk

; ---- the drops drawn: rain and storms streaks slanting with the wind, snow and hail dots ----
wdraw:  lda WDROPS
        bne .go
        rts
.go:    ldx #0
.d:     stx WI
        lda WPX,x
        sta PXX
        lda WPY,x
        sta PYY
        lda WKIND
        cmp #W_SNOW
        beq .dot
        cmp #W_HAIL
        beq .dot
        lda RAINC               ; a streak: 4 pixels (a storm 6) up and against the wind
        sta PCOL
        ldy #4
        lda WKIND
        cmp #W_STORM
        bne .s
        ldy #6
.s:     sty WK
.k:     jsr plot
        dec PYY
        sec
        lda PXX
        sbc WWX
        sta PXX
        dec WK
        bne .k
        bra .nx
.dot:   lda ICEC                ; a dot: 2 x 2
        sta PCOL
        jsr plot
        inc PXX
        jsr plot
        inc PYY
        jsr plot
        dec PXX
        jsr plot
.nx:    ldx WI
        inx
        cpx WDROPS
        bne .d
        rts

; the view's pixel PXX, PYY in PCOL (off the view: nothing)
plot:   lda PXX
        cmp WVW
        lbcs .o
        lda PYY
        cmp WVH
        lbcs .o
        clc                     ; X = VXL + PXX (16 bits), Y = VYL + PYY
        lda VXL
        adc PXX
        sta T3
        lda #0
        adc #0
        sta T4
        clc
        lda VYL
        adc PYY
        sta T5                  ; (at most 199)
        lda T3                  ; the column: X / 8 - x 1600 = x 1024 + x 512 + x 64
        sta T6
        lda T4
        lsr a
        ror T6
        lsr a
        ror T6
        lsr a
        ror T6
        lda T6
        sta Q0
        lda #0
        sta Q1
        ldx #6                  ; x 64
.m6:    asl Q0
        rol Q1
        dex
        bne .m6
        lda Q0
        sta L32
        lda Q1
        sta L32+1
        asl Q0                  ; x 512 = x 64 x 8
        rol Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        asl Q0                  ; x 1024
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        lda T5                  ; + Y x 8
        sta Q0
        lda #0
        sta Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        asl Q0
        rol Q1
        clc
        lda L32
        adc Q0
        sta L32
        lda L32+1
        adc Q1
        sta L32+1
        lda T3                  ; + X & 7
        and #7
        clc
        adc L32
        sta L32
        bcc .c
        inc L32+1
.c:     lda #(FB >> 16)
        sta L32+2
        lda #0
        sta L32+3
        ldz #0
        lda PCOL
        sta [L32],z
.o:     rts

; A = a random number 0..A-1 (A 1-255): RND's low byte x A, its high byte
rndn:   sta T5
        jsr rnd16
        lda RND
        jsr mul8
        lda Q1
        rts
; A x T5 into Q0 / Q1 (8 x 8)
mul8:   sta T6
        lda #0
        sta Q0
        sta Q1
        lda T5
        sta QL
        lda #0
        sta QH
        ldx #8
.m:     lsr T6
        bcc .s
        clc
        lda Q0
        adc QL
        sta Q0
        lda Q1
        adc QH
        sta Q1
.s:     asl QL
        rol QH
        dex
        bne .m
        rts
; A = Q0 / Q1 / 100 (at most 255)
div100: ldx #0
.d:     lda Q1
        bne .sub
        lda Q0
        cmp #100
        bcc .e
.sub:   sec
        lda Q0
        sbc #100
        sta Q0
        lda Q1
        sbc #0
        sta Q1
        inx
        bne .d
        dex
.e:     txa
        rts

WT:                             ; the map's entry (10 words)
WKIND:  .word 0
WINT:   .word 50
WCLOUDS: .word 0
WCOVER: .word 0
WWX:    .word 0                 ; the wind: -1, 0, 1 (the low bytes used)
WWY:    .word 0
WCHG:   .word 0
WCHANCE: .word 0
WRAINS: .word $ffff
WTHUNS: .word $ffff
WBASE:  .byte 0
WMAP:   .byte $ff
WLEN:   .byte 4
WCOLS:  .byte 0
RAINC:  .byte 15
ICEC:   .byte 1
CR:     .byte 0
CG:     .byte 0
CB:     .byte 0
CI:     .byte 0
BEST:   .byte 0
BESTD:  .word 0
WDROPS: .byte 0
WI:     .byte 0
WK:     .byte 0
WVW:    .byte 0
WVH:    .byte 0
PXX:    .byte 0
PYY:    .byte 0
PCOL:   .byte 0
Q0:     .byte 0
Q1:     .byte 0
QL:     .byte 0
QH:     .byte 0
WPX:    .fill WMAXP
WPY:    .fill WMAXP
WVX:    .fill WMAXP
WVY:    .fill WMAXP
