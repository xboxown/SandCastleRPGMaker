; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 35: path finding (the IIgs's path.s - the Windows engine's FindPath,
; Exult's A* on map cells, 4 ways): a breadth-first search over a 64 x 64 window round the walker and its goal, only when stepping
; straight at the goal doesn't work; a way to the goal, else to the reachable cell nearest it. The way kept (8 walkers at a time,
; 64 steps each) and followed step by step - overlay 12 takes each step (its own checks); one that can't be made: the way
; forgotten. What stops a way: ground that can't be walked and solid things (characters don't: they step aside). At most 600
; squares looked at, one search each 5 frames for all walkers together; no way found: the next 8 tries skip the search. The
; window's map in this overlay; the search's queue in the attic past the save's image room (INFO + 1148 + $7E000). b1004.
        jmp e0                  ; +0 PQV's kept way toward PGX, PGY: carry set - its next step in PDX, PDY
        jmp e3                  ; +3 a way searched and kept (carry set: one of a step at least)
        jmp e6                  ; +6 the step was made
        jmp e9                  ; +9 it couldn't be: the way forgotten
PQ      = $bc                   ; (the walker's record: far - from the core's PQV)
; each entry: the zero page's $B0-$BF kept (overlay 12, calling, uses them) and given back
e0:     jsr zsave
        jsr pathnext
        jmp zback
e3:     jsr zsave
        jsr pathsearch
        jmp zback
e6:     jsr zsave
        jsr pathadvance
        jmp zback
e9:     jsr zsave
        jsr pathforget
        jmp zback
zsave:  ldx #15
.c:     lda $b0,x
        sta ZK,x
        dex
        bpl .c
        ldx #3
.p:     lda PQV,x
        sta PQ,x
        dex
        bpl .p
        rts
zback:  php                     ; (the carry kept)
        ldx #15
.c:     lda ZK,x
        sta $b0,x
        dex
        bpl .c
        plp
        rts
ZK:     .fill 16
PA_W    = 64
PA_LOOK = 600
SL_N    = 8
SL_SIZE = 9                     ; record (4), goal x y, length, at, tries left (the steps: STEPS + slot x 64)
QQ32    = $b0                   ; (the queue: far)
WP2     = $b4                   ; (a slot: bank 0)
OB32    = $b8                   ; (an object: far)

; Y = PQ's slot (goal within 3 of PGX, PGY) - carry set; else carry clear
slotof: ldy #0
        lda #0
        sta SI
.l:     cpy #SL_N*SL_SIZE
        bcs .no
        lda SLOTS,y
        cmp PQ
        bne .n
        lda SLOTS+1,y
        cmp PQ+1
        bne .n
        lda SLOTS+2,y
        cmp PQ+2
        bne .n
        lda SLOTS+4,y           ; its goal near this one (a pet's Avatar moves)
        sec
        sbc PGX
        jsr absa
        sta T5
        lda SLOTS+5,y
        sec
        sbc PGY
        jsr absa
        clc
        adc T5
        cmp #4
        bcs .n
        sec
        rts
.n:     inc SI
        tya
        clc
        adc #SL_SIZE
        tay
        bcc .l
.no:    clc
        rts
absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts

pathnext:
        jsr slotof
        bcc .no
        sty SY
        lda SLOTS+6,y           ; length 0: "no way there" - nothing to follow
        beq .no
        lda SLOTS+7,y           ; at
        cmp SLOTS+6,y
        bcs .forget
        pha
        jsr stepsp              ; WP2 = slot SI's steps
        ply
        lda (WP2),y
        jsr padir
        sec
        rts
.forget:
        lda #0
        sta SLOTS+6,y
        sta SLOTS+7,y
.no:    clc
        rts
pathadvance:
        jsr slotof
        bcc .o
        lda SLOTS+7,y
        clc
        adc #1
        sta SLOTS+7,y
.o:     rts
pathforget:
        jsr slotof
        bcc .o
        lda #0
        sta SLOTS+6,y
        sta SLOTS+7,y
.o:     rts
; PDX, PDY = way A (1 +x, 2 -x, 3 +y, 4 -y)
padir:  ldx #0
        stx PDX
        stx PDY
        cmp #1
        bne .d2
        inc PDX
        rts
.d2:    cmp #2
        bne .d3
        dec PDX
        rts
.d3:    cmp #3
        bne .d4
        inc PDY
        rts
.d4:    dec PDY
        rts

; ---- a search: from PQ (its place) to PGX, PGY ----
pathsearch:
        jsr imgq                ; (no room in the attic: none)
        bcc .q
        clc
        rts
.q:     jsr slotof              ; searched lately for this goal and none found: not again yet
        bcc .s
        lda SLOTS+6,y
        bne .s
        lda SLOTS+8,y
        beq .s
        sec
        sbc #1
        sta SLOTS+8,y
.no0:   clc
        rts
.s:
        sec                     ; at most one search each 5 frames, for all walkers together
        lda FRAMES
        sbc PLAST
        sta T5
        lda FRAMES+1
        sbc PLAST+1
        bne .go
        lda T5
        cmp #5
        bcs .go
        clc
        rts
.go:    lda FRAMES
        sta PLAST
        lda FRAMES+1
        sta PLAST+1
        jsr search
        bcs .way
        jsr slotfor             ; none: marked - the next 8 tries skip the search
        lda #0
        sta SLOTS+6,y
        sta SLOTS+7,y
        lda #8
        sta SLOTS+8,y
        clc
        rts
.way:   sec
        rts

; QQ32 = the queue's place (IMG + $7E000); carry set: no room
imgq:   lda #<(INFO+1148)
        sta OB32
        lda #>(INFO+1148)
        sta OB32+1
        lda #((INFO >> 16) & 255)
        sta OB32+2
        lda #(INFO >> 24)
        sta OB32+3
        ldz #0
        lda [OB32],z
        sta QBASE
        inz
        lda [OB32],z
        sta QBASE+1
        inz
        lda [OB32],z
        sta QBASE+2
        inz
        lda [OB32],z
        sta QBASE+3
        ora QBASE+2
        ora QBASE+1
        ora QBASE
        bne .y
        sec
        rts
.y:     clc
        lda QBASE+2
        adc #$07
        sta QBASE+2
        lda QBASE+1
        adc #$e0
        sta QBASE+1
        bcc .c
        inc QBASE+2
.c:     clc
        rts
; QQ32 = queue entry A / X (words)
qat:    sta T5
        stx T6
        asl T5
        rol T6
        clc
        lda QBASE
        adc T5
        sta QQ32
        lda QBASE+1
        adc T6
        sta QQ32+1
        lda QBASE+2
        adc #0
        sta QQ32+2
        lda QBASE+3
        sta QQ32+3
        rts

; the search; the way (to the goal, else the reachable cell nearest it) into a slot. Carry set: a way of a step at least.
search: ldz #0
        lda [PQ],z
        sta SX
        ldz #2
        lda [PQ],z
        sta SY0
        sec                     ; the goal from here
        lda PGX
        sbc SX
        sta DXG
        sec
        lda PGY
        sbc SY0
        sta DYG
        lda DXG                 ; the window: the start at 32 - half the way (at most 30 off the middle)
        jsr half
        sta T5
        lda #32
        sec
        sbc T5
        sta WSX
        lda DYG
        jsr half
        sta T5
        lda #32
        sec
        sbc T5
        sta WSY
        lda #1                  ; the goal in the window (kept inside it; then not the goal itself)
        sta REAL
        clc
        lda WSX
        adc DXG
        sta T5
        jsr clamp
        sta WGX
        cmp T5
        beq .gx
        lda #0
        sta REAL
.gx:    clc
        lda WSY
        adc DYG
        sta T5
        jsr clamp
        sta WGY
        cmp T5
        beq .gy
        lda #0
        sta REAL
.gy:    sec                     ; the window's first column and row on the map
        lda SX
        sbc WSX
        sta OX
        sec
        lda SY0
        sbc WSY
        sta OY
        lda #<PD                ; nothing reached yet
        sta WP2
        lda #>PD
        sta WP2+1
        ldx #16
        ldy #0
        lda #0
.z:     sta (WP2),y
        iny
        bne .z
        inc WP2+1
        dex
        bne .z
        lda WSX                 ; the start
        ldx WSY
        jsr cellix              ; the start's cell: CUR
        lda CUR2
        sta CUR
        sta BEST
        lda CUR2+1
        sta CUR+1
        sta BEST+1
        lda #5
        jsr dset
        lda #0                  ; the queue: the start
        ldx #0
        jsr qat
        ldz #0
        lda CUR
        sta [QQ32],z
        inz
        lda CUR+1
        sta [QQ32],z
        lda #0
        sta HEAD
        sta HEAD+1
        lda #1
        sta TAIL
        lda #0
        sta TAIL+1
        lda #$ff
        sta BESTH
        lda #<PA_LOOK
        sta LEFT
        lda #>PA_LOOK
        sta LEFT+1
.loop:  lda HEAD+1              ; the queue empty, or looked at enough: done
        cmp TAIL+1
        bne .h1
        lda HEAD
        cmp TAIL
.h1:    bcc .more
        jmp .done
.more:  lda LEFT
        bne .lf
        dec LEFT+1
.lf:    dec LEFT
        lda LEFT
        ora LEFT+1
        bne .go
        jmp .done
.go:    lda HEAD
        ldx HEAD+1
        jsr qat
        ldz #0
        lda [QQ32],z
        sta CUR
        inz
        lda [QQ32],z
        sta CUR+1
        inc HEAD
        bne .h2
        inc HEAD+1
.h2:    lda CUR                 ; its x, y in the window
        and #PA_W-1
        sta CX
        lda CUR+1
        sta T5
        lda CUR
        asl a
        rol T5
        asl a
        rol T5
        lda T5
        sta CY
        sec                     ; nearer the goal than any so far?
        lda WGX
        sbc CX
        jsr absa
        sta T5
        sec
        lda WGY
        sbc CY
        jsr absa
        clc
        adc T5
        cmp BESTH
        bcs .nb
        sta BESTH
        lda CUR
        sta BEST
        lda CUR+1
        sta BEST+1
        lda BESTH
        bne .nb
        jmp .done               ; the goal
.nb:    lda #1                  ; its 4 neighbours
        sta WAY
.nbr:   lda WAY
        cmp #5
        bcc .try
        jmp .loop
.try:   lda CX
        sta NX2
        lda CY
        sta NY2
        lda WAY
        cmp #1
        bne .w2
        inc NX2
        bra .wd
.w2:    cmp #2
        bne .w3
        dec NX2
        bra .wd
.w3:    cmp #3
        bne .w4
        inc NY2
        bra .wd
.w4:    dec NY2
.wd:    lda NX2
        cmp #PA_W
        bcs .next               ; (below 0: big)
        lda NY2
        cmp #PA_W
        bcs .next
        lda NX2
        ldx NY2
        jsr cellix              ; CUR2
        jsr dget
        bne .next               ; reached already, or shut
        lda REAL                ; the goal itself: open (someone may stand there)
        beq .chk
        lda NX2
        cmp WGX
        bne .chk
        lda NY2
        cmp WGY
        beq .open
.chk:   clc
        lda OX
        adc NX2
        sta MAPX
        clc
        lda OY
        adc NY2
        sta MAPY
        jsr open
        bcs .open
        lda #6
        jsr dset2
        bra .next
.open:  lda WAY
        jsr dset2
        lda TAIL+1              ; into the queue (room for 2048)
        cmp #8
        bcs .next
        lda TAIL
        ldx TAIL+1
        jsr qat
        ldz #0
        lda CUR2
        sta [QQ32],z
        inz
        lda CUR2+1
        sta [QQ32],z
        inc TAIL
        bne .next
        inc TAIL+1
.next:  inc WAY
        jmp .nbr
.done:  lda BESTH               ; nowhere nearer than the start: no way
        cmp #$ff
        bne .back
        clc
        rts
.back:  lda #0                  ; the way back from the best cell to the start (into the queue's room)
        sta LEN
        sta LEN+1
        lda BEST
        sta CUR2
        lda BEST+1
        sta CUR2+1
.b:     jsr dget
        cmp #5
        beq .rev
        sta WAY
        lda LEN
        ldx LEN+1
        jsr qat
        ldz #0
        lda WAY
        sta [QQ32],z
        inc LEN
        bne .b0
        inc LEN+1
.b0:    lda WAY                 ; to the cell it came from
        cmp #1
        bne .b2
        sec
        lda CUR2
        sbc #1
        sta CUR2
        bcs .b
        dec CUR2+1
        bra .b
.b2:    cmp #2
        bne .b3
        inc CUR2
        bne .b
        inc CUR2+1
        bra .b
.b3:    cmp #3
        bne .b4
        sec
        lda CUR2
        sbc #PA_W
        sta CUR2
        bcs .b
        dec CUR2+1
        bra .b
.b4:    clc
        lda CUR2
        adc #PA_W
        sta CUR2
        bcc .b
        inc CUR2+1
        bra .b
.rev:   lda LEN
        ora LEN+1
        bne .some
        clc
        rts
.some:  jsr slotfor             ; Y = PQ's slot (SI its number)
        sty SY
        jsr stepsp
        lda LEN+1               ; the first 64 steps
        bne .l64
        lda LEN
        cmp #65
        bcc .ln
.l64:   lda #64
.ln:    sta SLOTS+6,y
        sta NS
        lda #0
        sta SLOTS+7,y
        sta SLOTS+8,y
        sta K
.c:     lda K                   ; step k = the way back's (length - 1 - k)
        cmp NS
        bcs .cd
        sec
        lda LEN
        sbc #1
        sta T5
        lda LEN+1
        sbc #0
        sta T6
        sec
        lda T5
        sbc K
        sta T5
        lda T6
        sbc #0
        tax
        lda T5
        jsr qat
        ldz #0
        lda [QQ32],z
        ldy K
        sta (WP2),y
        inc K
        bra .c
.cd:    sec
        rts

; Y = PQ's slot if it has one, else the next in turn (its record and goal written)
slotfor:
        ldy #0
        lda #0
        sta SI
.l:     cpy #SL_N*SL_SIZE
        bcs .new
        lda SLOTS,y
        cmp PQ
        bne .n
        lda SLOTS+1,y
        cmp PQ+1
        bne .n
        lda SLOTS+2,y
        cmp PQ+2
        beq .o
.n:     inc SI
        tya
        clc
        adc #SL_SIZE
        tay
        bcc .l
.new:   lda PNEXT
        clc
        adc #1
        and #SL_N-1
        sta PNEXT
        sta SI
        tax
        lda #0
.m:     cpx #0
        beq .mo
        clc
        adc #SL_SIZE
        dex
        bra .m
.mo:    tay
.o:     ldx #0
.w:     lda PQ,x
        sta SLOTS,y
        iny
        inx
        cpx #4
        bne .w
        lda PGX
        sta SLOTS,y
        lda PGY
        sta SLOTS+1,y
        dey
        dey
        dey
        dey
        rts

; WP2 = slot SI's steps (STEPS + SI x 64)
stepsp: lda SI
        sta T5
        lda #0
        sta T6
        ldx #6
.m:     asl T5
        rol T6
        dex
        bne .m
        clc
        lda #<STEPS
        adc T5
        sta WP2
        lda #>STEPS
        adc T6
        sta WP2+1
        rts
; CUR2 = cell A (x), X (y) of the window: y x 64 + x
cellix: sta T5
        stx T6
        lda #0
        sta CUR2+1
        lda T6
        lsr a
        ror CUR2+1
        lsr a
        ror CUR2+1
        sta T7                  ; (y x 64: y >> 2 high, (y & 3) << 6 low)
        lda CUR2+1
        ora T5
        sta CUR2
        lda T7
        sta CUR2+1
        rts
; A = the window's mark at CUR2 / set it (dset2) - dset: at CUR
dget:   jsr dptr2
        ldy #0
        lda (WP2),y
        rts
dset2:  pha
        jsr dptr2
        pla
        ldy #0
        sta (WP2),y
        rts
dset:   pha
        lda CUR
        sta CUR2
        lda CUR+1
        sta CUR2+1
        jsr dptr2
        pla
        ldy #0
        sta (WP2),y
        rts
dptr2:  clc
        lda #<PD
        adc CUR2
        sta WP2
        lda #>PD
        adc CUR2+1
        sta WP2+1
        rts
; A (signed) halved, at most 30 either way
half:   cmp #$80
        bcc .p
        eor #$ff
        clc
        adc #1
        lsr a
        cmp #31
        bcc .n
        lda #30
.n:     eor #$ff
        clc
        adc #1
        rts
.p:     lsr a
        cmp #31
        bcc .o
        lda #30
.o:     rts
; A (signed) kept within the window: 0-63
clamp:  cmp #$80
        bcc .p
        lda #0
        rts
.p:     cmp #PA_W
        bcc .o
        lda #PA_W-1
.o:     rts

; carry set: MAPX, MAPY can be walked (the map's ground) and nothing solid is on it
open:   lda MAPW+1              ; on the map
        bne .x
        lda MAPX
        cmp MAPW
        lbcs .no
.x:     lda MAPH+1
        bne .y
        lda MAPY
        cmp MAPH
        lbcs .no
.y:     lda MAPX
        sta MX
        lda MAPY
        sta MY
        lda #0
        sta MX+1
        sta MY+1
        jsr cellat
        and #$1f
        sta T4
        stx T3
        clc
        lda TFLAGS
        adc T3
        sta OB32
        lda TFLAGS+1
        adc T4
        sta OB32+1
        lda TFLAGS+2
        adc #0
        sta OB32+2
        lda TFLAGS+3
        sta OB32+3
        ldz #0
        lda [OB32],z
        and #1
        beq .no
        ldx #3                  ; a solid thing there (not carried, not gone; this map)
.p:     lda OBJS,x
        sta OB32,x
        dex
        bpl .p
        lda OBJN
        sta ON
        lda OBJN+1
        sta ON+1
.l:     lda ON
        ora ON+1
        beq .yes
        ldz #0
        lda [OB32],z
        cmp MAPX
        bne .n
        ldz #2
        lda [OB32],z
        cmp MAPY
        bne .n
        ldz #6
        lda [OB32],z
        and #$61
        cmp #1
        bne .n
        inz
        lda [OB32],z
        and #$f1
        cmp CURBITS
        beq .no
.n:     clc
        lda OB32
        adc #16
        sta OB32
        bcc .d
        inc OB32+1
        bne .d
        inc OB32+2
.d:     lda ON
        bne .d1
        dec ON+1
.d1:    dec ON
        bra .l
.yes:   sec
        rts
.no:    clc
        rts

SY:     .byte 0
SX:     .byte 0
SY0:    .byte 0
DXG:    .byte 0
DYG:    .byte 0
WSX:    .byte 0
WSY:    .byte 0
WGX:    .byte 0
WGY:    .byte 0
REAL:   .byte 0
OX:     .byte 0
OY:     .byte 0
CUR:    .word 0
CUR2:   .word 0
BEST:   .word 0
BESTH:  .byte 0
HEAD:   .word 0
TAIL:   .word 0
LEFT:   .word 0
CX:     .byte 0
CY:     .byte 0
NX2:    .byte 0
NY2:    .byte 0
WAY:    .byte 0
MAPX:   .byte 0
MAPY:   .byte 0
LEN:    .word 0
NS:     .byte 0
K:      .byte 0
ON:     .word 0
PNEXT:  .byte 0
PLAST:  .word 0
QBASE:  .fill 4
SI:     .byte 0
SLOTS:  .fill SL_N*SL_SIZE
STEPS:  .fill SL_N*64
PD:     .fill PA_W*PA_W
