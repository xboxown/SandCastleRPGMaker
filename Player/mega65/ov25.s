; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 25: the weather (the IIgs's weather.s - U6GameWindow.Weather.cs):
; each map's own (Edit > Map Weather) when the Avatar arrives - rain slanting with the wind, snow drifting, hail, storms
; (heavier rain); each hour it may turn (clear, or the map's own at a new strength); Change Weather (op 36). Drawn over the
; view after the night's shading; moved about 7 times a second while walking. b986. b1042: cloud shadows drifting with the
; wind, the overcast greying the colours (Day & Night's overcast strength), a storm's lightning (the colours white a moment, not
; under a roof) and thunder after it, the rain sound looping on the sound channels; in a Cave (a Cave zone) none of it.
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
        lda #0                  ; the cloud shadows: the nearest black
        sta CR
        sta CG
        sta CB
        jsr nearest
        sta SHADEC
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
        sta WFLASH
        jsr viewwh
        jsr clouds              ; cloud shadows (b1042)
        lda #$ff                ; the overcast again
        sta GLOOMNOW
        jsr gloom
        jsr rainsound
        lda WKIND
        bne .some
        rts
.some:  jsr .drops
        lda WDROPS
        beq .o2
        lda #1
        sta WXON
.o2:    rts
.drops: ldx #30                 ; how many: base + strength x more / 100, a quarter of that (as the IIgs)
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
.same:  jsr incave              ; (b1042) a Cave: no weather at all
        cmp WCAVE
        beq .cv
        sta WCAVE
        jsr wbuild
        jsr drawview
.cv:    jsr flashrun
        jsr thunderrun
        jsr gloom
        jsr rainsound
        lda WKIND               ; a storm: lightning now and then
        cmp #W_STORM
        bne .nl
        sec
        lda WLIGHT
        sbc #7
        sta WLIGHT
        lda WLIGHT+1
        sbc #0
        sta WLIGHT+1
        bpl .nl
        jsr lightning
.nl:    lda WCN
        beq .nc
        jsr moveclouds
.nc:    lda WXON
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
        bcc .d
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
wdraw:  lda WCAVE                ; (a Cave: nothing)
        beq .w0
        rts
.w0:    jsr drawclouds
        lda WDROPS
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
.c:     jsr ptrbank             ; (the screen, or the hidden view while it is drawn - b1049)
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

; ---- b1042: Caves, clouds, the overcast, lightning, thunder, the rain sound ----
; A = 1: a Cave zone holds the Avatar (GAME.DAT's music part's zones: 14 bytes - map, x, y, w, h, sound, cave)
incave: lda #M_MUSIC
        jsr part
        ldz #0
        lda [P32],z
        sta ZN
        inz
        lda [P32],z
        sta ZN+1
        clc
        lda P32
        adc #2
        sta P32
        bcc .l
        inc P32+1
        bne .l
        inc P32+2
.l:     lda ZN
        ora ZN+1
        beq .no
        ldz #0
        lda [P32],z
        cmp CURMAP
        bne .n
        ldz #12
        lda [P32],z
        beq .n
        lda PX
        sec
        ldz #2
        sbc [P32],z
        bcc .n
        ldz #6
        cmp [P32],z
        bcs .n
        lda PY
        sec
        ldz #4
        sbc [P32],z
        bcc .n
        ldz #8
        cmp [P32],z
        bcs .n
        lda #1
        rts
.n:     clc
        lda P32
        adc #14
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     lda ZN
        bne .c2
        dec ZN+1
.c2:    dec ZN
        bra .l
.no:    lda #0
        rts

; the cloud shadows: their cover / 8 (1-14), + 3 in rain or a storm, half of that (8 at most), scattered round the view
clouds: lda #0
        sta WCN
        lda WCAVE
        bne .o
        lda #0
        ldx WCLOUDS
        beq .k
        lda WCOVER
        lsr a
        lsr a
        lsr a
        bne .c1
        lda #1
.c1:    cmp #15
        bcc .k
        lda #14
.k:     ldx WKIND
        cpx #W_RAIN
        beq .c3
        cpx #W_STORM
        bne .c4
.c3:    clc
        adc #3
.c4:    clc
        adc #1
        lsr a
        cmp #9
        bcc .c5
        lda #8
.c5:    sta WCN
        beq .o
        ldx #0
.cl:    stx WI
        lda WVW                 ; x: -40 .. width + 40
        clc
        adc #80
        bcc .x1
        lda #255
.x1:    jsr rndn
        ldx WI
        sec
        sbc #40
        sta WCXL,x
        lda #0
        sbc #0
        sta WCXH,x
        lda WVH                 ; y: -20 .. height + 20
        clc
        adc #40
        jsr rndn
        ldx WI
        sec
        sbc #20
        sta WCYL,x
        lda #0
        sbc #0
        sta WCYH,x
        inx
        cpx WCN
        bcc .cl
        lda #1
        sta WXON
.o:     lda #180                ; a storm's first lightning: 3 to 9 seconds (frames)
        jsr rndn
        clc
        adc #150
        sta WLIGHT
        lda #0
        adc #0
        sta WLIGHT+1
        rts
; the clouds drift with the wind (none: east, slowly); off one side - back on the other
moveclouds:
        lda WWX
        ora WWY
        bne .w
        lda #1
        sta DX
        lda #0
        sta DY
        bra .g
.w:     lda WWX
        sta DX
        lda WWY
        sta DY
.g:     ldx #0
.l:     lda DX                  ; x (16-bit signed) + dx
        clc
        adc WCXL,x
        sta WCXL,x
        lda DX
        and #$80
        beq .p
        lda #$ff
.p:     adc WCXH,x
        sta WCXH,x
        bmi .xneg
        bne .xr                 ; past 255: back on the left
        lda WCXL,x
        sec
        sbc WVW
        bcc .y
        cmp #40
        bcc .y
.xr:    lda #<(-40)
        sta WCXL,x
        lda #>(-40)
        sta WCXH,x
        bra .y
.xneg:  lda WCXL,x              ; below -40: back on the right
        cmp #<(-40)
        bcs .y
        lda WVW
        clc
        adc #39
        sta WCXL,x
        lda #0
        adc #0
        sta WCXH,x
.y:     lda DY
        clc
        adc WCYL,x
        sta WCYL,x
        lda DY
        and #$80
        beq .q
        lda #$ff
.q:     adc WCYH,x
        sta WCYH,x
        bmi .yneg
        bne .yr
        lda WCYL,x
        sec
        sbc WVH
        bcc .n
        cmp #20
        bcc .n
.yr:    lda #<(-20)
        sta WCYL,x
        lda #>(-20)
        sta WCYH,x
        bra .n
.yneg:  lda WCYL,x
        cmp #<(-20)
        bcs .n
        lda WVH
        clc
        adc #19
        sta WCYL,x
        lda #0
        adc #0
        sta WCYH,x
.n:     inx
        cpx WCN
        lbcc .l
        rts
; each cloud: 32 rows round its top, every other row, its half width (CLOUDHW, doubled: pixels) round its middle, every other
; pixel (alternating by the row) in the shadow's colour - as light as Windows' shadow
drawclouds:
        lda WCN
        bne .go
        rts
.go:    lda SHADEC
        sta PCOL
        ldx #0
.c:     stx WCI
        lda #0
        sta WR
.r:     ldx WCI                 ; this row on the view?
        clc
        lda WCYL,x
        adc WR
        sta T3
        lda WCYH,x
        adc #0
        bne .nr
        lda T3
        cmp WVH
        bcs .nr
        and #1
        bne .nr
        sta T7                  ; (0)
        lda T3
        sta PYY
        ldx WR                  ; its half width x 2
        lda CLOUDHW,x
        asl a
        sta T5
        ldx WCI                 ; from middle - hw to middle + hw (16-bit, clipped to the view)
        sec
        lda WCXL,x
        sbc T5
        sta T3
        lda WCXH,x
        sbc #0
        sta T4
        lda T5
        asl a
        sta T6                  ; how many
        lda T3                  ; (the row's alternate pixels: by the row / 2)
        eor WR
        and #2
        beq .px
        inc T3
        bne .px
        inc T4
.px:    lda T4
        bne .skip
        lda T3
        cmp WVW
        bcs .nr
        sta PXX
        jsr plot
.skip:  clc
        lda T3
        adc #2
        sta T3
        bcc .s2
        inc T4
.s2:    lda T6
        sec
        sbc #2
        sta T6
        bcs .px
.nr:    inc WR
        inc WR
        lda WR
        cmp #32
        lbcc .r
        ldx WCI
        inx
        cpx WCN
        lbcc .c
        rts

; the overcast: (strength if not clear, + half the cloud cover if clouds) x the overcast strength (GAME.DAT's, sixteenths) / 100,
; the colours that much towards a dark grey; none in a Cave or during a flash
gloom:  lda WFLASH
        beq gloom2
        rts
gloom2: lda #0
        ldx WCAVE
        bne .s
        lda WKIND
        beq .k
        lda WINT
.k:     sta T3
        lda WCLOUDS
        beq .c
        lda WCOVER
        lsr a
        clc
        adc T3
        sta T3
.c:     lda T3
        cmp #101
        bcc .m
        lda #100
.m:     sta GLV
        jsr over16              ; x the overcast strength / 100 (part changes T3-T6: after it)
        pha
        lda GLV
        sta T5
        pla
        jsr mul8
        jsr div100
.s:     cmp GLOOMNOW
        beq .o
        sta GLOOMNOW
        sta WG
        lda #$22
        sta TR
        sta TG
        lda #$33
        sta TB
        jmp tint
.o:     rts
; A = the overcast strength in sixteenths (GAME.DAT's, after the weather's colours: the word after the shadow colour)
over16: lda #M_WEATHER
        jsr part
        ldz #0                  ; past the maps' entries (20 bytes each) and the three colours
        lda [P32],z
        sta T3
        inz
        lda [P32],z
        sta T4
        lda T3                  ; x 20 = x 16 + x 4
        asl a
        rol T4
        asl a
        rol T4
        sta T3
        lda T4
        sta T6
        lda T3
        asl a
        rol T6
        asl a
        rol T6
        clc
        adc T3
        sta T3
        lda T6
        adc T4
        sta T4
        clc
        lda T3
        adc #8                  ; + 2 (the count) + 6 (the colours)
        sta T3
        bcc .a
        inc T4
.a:     clc
        lda P32
        adc T3
        sta P32
        lda P32+1
        adc T4
        sta P32+1
        bcc .b
        inc P32+2
.b:     ldz #0
        lda [P32],z
        cmp #17
        bcc .o
        lda #4
.o:     rts
; the colours WG sixteenths towards TR, TG, TB (the game's own from INFO + 16; the palette's nybbles swapped)
tint:   lda #$10                ; WP32 = INFO + 16
        sta WP32
        lda #0
        sta WP32+1
        lda #$04
        sta WP32+2
        lda #$08
        sta WP32+3
        lda #0
        sta CI
.l:     ldz #0
        lda [WP32],z
        ldx TR
        jsr mix
        ldx CI
        sta $d100,x
        ldz #1
        lda [WP32],z
        ldx TG
        jsr mix
        ldx CI
        sta $d200,x
        ldz #2
        lda [WP32],z
        ldx TB
        jsr mix
        ldx CI
        sta $d300,x
        clc
        lda WP32
        adc #3
        sta WP32
        bcc .n
        inc WP32+1
.n:     inc CI
        bne .l
        rts
; A = (A x (16 - WG) + X x WG) / 16, its nybbles swapped
mix:    stx MX2
        sta MX1
        lda #16
        sec
        sbc WG
        sta T5
        lda MX1
        jsr mul8                ; Q0/Q1 = A x (16 - WG)
        lda Q0
        sta MS
        lda Q1
        sta MS+1
        lda WG
        sta T5
        lda MX2
        jsr mul8
        clc
        lda Q0
        adc MS
        sta MS
        lda Q1
        adc MS+1
        lsr a                   ; / 16
        ror MS
        lsr a
        ror MS
        lsr a
        ror MS
        lsr a
        ror MS
        lda MS
        jmp swapn               ; nybbles swapped (the core's)

; lightning: the next in 4 s + up to 9 s x (1.5 - strength / 100); thunder 0.3 to 1.8 s after (its sound); the flash (not under a
; roof - overlay 36 +12)
lightning:
        lda #255
        jsr rndn                ; (up to 9 s: 0-255 x (150 - strength) / 100 x 2)
        pha
        lda #150
        sec
        sbc WINT
        sta T5
        pla
        jsr mul8
        jsr div100
        asl a
        sta WLIGHT
        lda #0
        rol a
        sta WLIGHT+1
        clc
        lda WLIGHT
        adc #200
        sta WLIGHT
        bcc .a
        inc WLIGHT+1
.a:     lda WCAVE
        bne .o
        lda WTHUNS
        and WTHUNS+1
        cmp #$ff
        beq .f
        lda #75
        jsr rndn
        clc
        adc #15
        sta WTHUN
.f:     lda #<(OV+12)           ; under a roof: no flash
        sta OVTGT
        lda #>(OV+12)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #36
        jsr ovcall
        bcs .o
        lda #1
        sta WFLASH
        lda #14                 ; nearly white
        jmp flashtint
.o:     rts
; the flash's steps (a step each 7 frames): white, the colours, paler white, the colours
flashrun:
        lda WFLASH
        bne .go
        rts
.go:    inc WFLASH
        lda WFLASH
        cmp #3
        beq .pale
        cmp #2
        beq .col
        lda #0
        sta WFLASH
.col:   lda #$ff
        sta GLOOMNOW
        jmp gloom2
.pale:  lda #10
flashtint:
        sta WG
        lda #$ff
        sta TR
        sta TG
        sta TB
        jmp tint
; thunder: its sound when its time comes (counted in 7-frame steps)
thunderrun:
        lda WTHUN
        bne .go
        rts
.go:    sec
        sbc #7
        bcs .s
        lda #0
.s:     sta WTHUN
        bne .o
        lda WCAVE
        bne .o
        lda WTHUNS
        ldx WTHUNS+1
        ldy #255
        sta OVA
        lda WTHUNS
        sta SREQ
        lda WTHUNS+1
        sta SREQ+1
        lda #0
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #24
        jsr ovcall
        lda #0
        sta RAINNOW             ; (the rain again after it)
        sta RAINNOW+1
.o:     rts
; the rain sound: rain or a storm with a sound, not in a Cave - looping on the sound channels, again when a sound has ended
rainsound:
        lda #$ff
        sta T3
        sta T4
        lda WCAVE
        bne .w
        lda WKIND
        cmp #W_RAIN
        beq .r
        cmp #W_STORM
        bne .w
.r:     lda WRAINS
        sta T3
        lda WRAINS+1
        sta T4
.w:     lda T3
        and T4
        cmp #$ff
        bne .on
        lda RAINNOW             ; none now: the one playing stopped
        and RAINNOW+1
        cmp #$ff
        beq .o
        lda RAINNOW
        sta SREQ
        lda RAINNOW+1
        sta SREQ+1
        lda #$ff
        sta RAINNOW
        sta RAINNOW+1
        lda #<(OV+21)
        sta OVTGT
        lda #>(OV+21)
        sta OVTGT+1
        lda #24
        jmp ovcall
.on:    lda T3                  ; the same, still playing: nothing
        cmp RAINNOW
        bne .play
        lda T4
        cmp RAINNOW+1
        bne .play
        lda $d720
        bpl .play
        and #8
        beq .o
.play:  lda T3
        sta RAINNOW
        sta SREQ
        lda T4
        sta RAINNOW+1
        sta SREQ+1
        lda #1
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #24
        jsr ovcall
        lda #0
        sta SREQL
.o:     rts

CLOUDHW: .byte 4,7,9,10,11,12,13,14,14,15,15,15,16,16,16,16,16,16,16,16,15,15,15,14,14,13,12,11,10,9,7,4
ZN:     .word 0
WCAVE:  .byte 0
WCN:    .byte 0
WCI:    .byte 0
WR:     .byte 0
DX:     .byte 0
DY:     .byte 0
WCXL:   .fill 8
WCXH:   .fill 8
WCYL:   .fill 8
WCYH:   .fill 8
SHADEC: .byte 0
GLOOMNOW: .byte $ff
GLV:    .byte 0
WG:     .byte 0
TR:     .byte 0
TG:     .byte 0
TB:     .byte 0
MX1:    .byte 0
MX2:    .byte 0
MS:     .word 0
WLIGHT: .word 300
WFLASH: .byte 0
WTHUN:  .byte 0
RAINNOW: .word $ffff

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
