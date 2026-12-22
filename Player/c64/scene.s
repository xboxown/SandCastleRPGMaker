; Sandcastle RPG Maker - the Ultima 5 Commodore 64 player: scenes in words (Begin Scene, Scene Choice, Scene Wait For Key, Remove, End Scene) and the
; Avatar's new name. Handed over by the 1581 ($DF; extra3.s scenep, EXT 70): pvl = what, then its values.
        .include "mainsyms.s"
        .include "extrasyms.s"
        .include "extra3syms.s"
        .include "extra4syms.s"

* = $6d00
        lda pvl
        beq begin
        cmp #2
        beq wipe
        bcc wait
        cmp #4
        bcs .h
        jmp over
.h:     bne .n7
        jmp choice
.n7:    cmp #7
        bne .n8
        jmp picture
.n8:    cmp #8
        bne .nm
        jmp blackout
.nm:    jmp name

; 0: the view black, nobody on it, then 2: the words away
begin:  sta $d015
        sta ANIMN
        ldx #24
.r:     lda rowcllo,x
        sta col
        sta dst
        lda rowclhi,x
        sta col+1
        sec
        sbc #>(COLOUR-SCREEN)
        sta dst+1
        lda #0
        ldy #23
.c:     sta (col),y
        sta (dst),y
        dey
        bpl .c
        dex
        bpl .r
wipe:   lda #TXBOT-TXTOP
        sta cnt
.l:     lda #<mblank
        ldy #>mblank
        jsr say
        dec cnt
        bne .l
        rts
; 1: a key - an animated picture plays meanwhile (its frames from the 1581 in turn)
wait:   lda ANIMN
        cmp #2
        bcc .k
        lda #0
        sta frame
.f:     lda ANIM1
        clc
        adc frame
        sta pvl+1
        jsr show
        jsr GETIN
        bne .x
        inc frame
        lda frame
        cmp ANIMN
        bcc .f
        lda #0
        sta frame
        beq .f
.k:     jsr GETIN
        beq .k
.x:     rts
; 3: the hero back (the event's end draws the rest)
over:   lda #0
        sta ANIMN
        lda #1
        sta $d015
        rts
; 4: variable, how many, their letters: a number or a letter picks one
choice: jsr GETIN
        beq choice
        ldx #0
.l:     cmp pvl+3,x
        beq .got
        inx
        cpx pvl+2
        bne .l
        sec
        sbc #'1'
        bcc choice
        cmp pvl+2
        bcs choice
        tax
.got:   inx
        stx xv
        lda #0
        sta xv+1
        sta xty
        ldx #1
        jmp setpv
; 5: the Avatar's name from variable (a text); 6: a save loaded - his name among the names too
name:   cmp #6
        beq .in
        lda pvl+1
        asl
        tay
        lda vars,y
        jsr nameptr
        ldy #0
        lda (src),y
        cmp #32                 ; nothing typed: the name he has
        beq .var
        ldy #15
.c:     lda (src),y
        sta DATA+18,y
        dey
        bpl .c
.var:   lda DATA+214            ; the variable is his name from now on (the typed words go with the next ones typed)
        sta xv
        lda #0
        sta xv+1
        lda #1
        sta xty
        ldx #1
        jsr setpv
.in:    lda DATA+214
        jsr nameptr
        ldy #15
.d:     lda DATA+18,y
        sta (src),y
        dey
        bpl .d
        jmp showname

; 7: picture n (DATA+215: the pictures' table - track, sector, key: 4 bytes each) straight from the 1581 onto the screen: its cell column, row,
; width, height, then its bitmap rows, its screen rows (the colours 01 and 10), its colour rows (11). Nobody stands over it.
picture:
        lda #0
        sta ANIMN
        lda pvl+2               ; how many frames: an animation (wait plays it)
        cmp #2
        bcc show
        sta ANIMN
        lda pvl+1
        sta ANIM1
show:   lda #0
        sta $d015
        lda pvl+1
        asl
        asl
        clc
        adc DATA+215
        sta src
        lda DATA+216
        adc #0
        sta src+1
        jsr busup
        ldy #0
.rq:    lda (src),y
        jsr csend
        iny
        cpy #4
        bne .rq
        lda #0
        sta left
        ldx #0
.h:     jsr nb
        sta pcx,x
        inx
        cpx #4
        bne .h
        lda #0
        sta phase
.ph:    lda #0
        sta row
.rw:    lda row
        clc
        adc pcy
        tax
        lda phase
        bne .s
        lda pcx                 ; the bitmap: rowbm + column * 8, width * 8 bytes
        asl
        asl
        asl
        clc
        adc rowbmlo,x
        sta dst
        lda rowbmhi,x
        adc #0
        sta dst+1
        lda pcw
        asl
        asl
        asl
        bne .n
.s:     cmp #1
        bne .c
        lda rowsclo,x
        ldy rowschi,x
        bne .sc
.c:     lda rowcllo,x
        ldy rowclhi,x
.sc:    clc
        adc pcx
        sta dst
        tya
        adc #0
        sta dst+1
        lda pcw
.n:     sta cnt
        ldy #0
.b:     jsr nb
        sta (dst),y
        iny
        cpy cnt
        bne .b
        inc row
        lda row
        cmp pch
        bne .rw
        inc phase
        lda phase
        cmp #3
        bne .ph
.d:     jsr getbyte             ; the chunk's end
        beq .x
        tax
.e:     jsr getbyte
        dex
        bne .e
        beq .d
.x:     cli
        rts
nb:     lda left
        bne .g
        jsr getbyte
        sta left
.g:     dec left
        jmp getbyte
left:   .byte 0
phase:  .byte 0
row:    .byte 0
pcx:    .byte 0
pcy:    .byte 0
pcw:    .byte 0
pch:    .byte 0
; 8: the cells x, y, w, h black (Remove of a named picture)
blackout:
        lda pvl+2
        sta row
.r:     ldx row
        lda rowcllo,x
        clc
        adc pvl+1
        sta col
        lda rowclhi,x
        adc #0
        sta col+1
        lda col
        sta dst
        lda col+1
        sec
        sbc #>(COLOUR-SCREEN)
        sta dst+1
        ldy pvl+3
        dey
        lda #0
.c:     sta (col),y
        sta (dst),y
        dey
        bpl .c
        inc row
        lda row
        sec
        sbc pvl+2
        cmp pvl+4
        bcc .r
        rts
frame:  .byte 0
ANIM1   = $02f8                 ; the animated picture: its first frame, how many (page 2's last bytes)
ANIMN   = $02fd
cnt:    .byte 0
