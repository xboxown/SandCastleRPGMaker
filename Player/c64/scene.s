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
        bcc over
        beq choice
        jmp name

; 0: the view black, nobody on it, then 2: the words away
begin:  sta $d015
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
; 1: a key
wait:   jsr GETIN
        beq wait
        rts
; 3: the hero back (the event's end draws the rest)
over:   lda #1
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
cnt:    .byte 0
