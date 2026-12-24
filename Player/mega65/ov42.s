; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 42: making a character - EXT 45 SCENE 6-9 (the IIgs's scene.s - U6Create.cs):
; 6 Scene Type Text (the player types - Backspace takes a letter back, Enter keeps them in the variable), 7 Scene Pick Picture
; (the pictures one at a time - Left / Right, Enter or Space picks: its number into the variable, and Who's portrait if asked),
; 8 Set Gender (kept by owner code for the Gender condition - GENTAB), 9 Scene Distribute Points (Up / Down a stat, Right gives a
; point, Left takes one back, each between least and most; Enter done - "spend" only with none left). The words before (the
; prompt): LOGBUF. Shown in the text area (the IIgs's place on the scene: the text area here). b1016.
        .include "txeq.s"
        jmp sctype              ; +0
        jmp scpick              ; +3
        jmp scgender            ; +6
        jmp scpoints            ; +9

; the prompt (LOGBUF's words) on a new line
prompt: jsr newline
        ldx LOGLEN
        lda #0
        sta LOGBUF,x
        lda #<LOGBUF
        sta TP32
        lda #>LOGBUF
        sta TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        lda TXTCOL
        jsr setcolor
        jmp saytext
; the event on past Z bytes
onz:    tza
        jsr tpcadd
        jmp runtalk
; A = a key (0 none yet)
key:    jsr getkey
        beq key
        rts

; ---- 6 TYPE var (2) letters (1) x y (2 + 2) start-formula ----
sctype: ldz #3
        jsr tword
        sta TYV
        stx TYV+1
        ldz #5
        lda [TALKW],z
        cmp #41
        bcc .m
        lda #40
.m:     sta TYMAX
        lda #0
        sta TYLEN
        ldz #10                 ; what it starts as (a text: its letters)
        jsr evalexpr
        stz TYEND
        lda PTAG
        cmp #1
        bne .np
        lda EXV
        jsr slotptr
        ldz #0
.cp:    lda [TA32],z
        beq .np
        ldx TYLEN
        cpx TYMAX
        bcs .np
        sta TYBUF,x
        inc TYLEN
        inz
        bra .cp
.np:    lda #0
        sta LOGON
.show:  jsr prompt              ; the words before, what is typed, the cursor
        ldx #0
.sh:    cpx TYLEN
        bcs .cur
        lda TYBUF,x
        phx
        jsr drawch
        plx
        inx
        bra .sh
.cur:
.k:     jsr key
        cmp #13
        bne .n1
        lda TYLEN
        beq .k
        bra .done
.n1:    cmp #20                 ; Delete / Backspace
        beq .del
        cmp #8
        beq .del
        cmp #' '
        bcc .k
        cmp #128
        bcs .k
        ldx TYLEN
        cpx TYMAX
        bcs .k
        sta TYBUF,x
        inc TYLEN
        jsr drawch              ; echoed where the pen is (Backspace: the line written again)
        bra .k
.del:   lda TYLEN
        beq .k
        dec TYLEN
        bra .show
.done:  jsr newline
        jsr newtemp             ; into the variable as a text
        pha
        ldx #0
        ldz #0
.w:     cpx TYLEN
        bcs .we
        lda TYBUF,x
        sta [TA32],z
        inx
        inz
        bra .w
.we:    lda #0
        sta [TA32],z
        pla
        sta EXA
        lda #0
        sta EXA+1
        lda #1
        sta PTAG
        lda TYV
        sta T3
        lda TYV+1
        sta T4
        jsr storevar
        ldz TYEND
        jmp onz
drawch0:
        rts

; ---- 7 PICK var (2) x y (2 + 2) n (1) start (1) whomap whoidx (2 + 2) portrait (1), n x (picture, portrait) ----
scpick: ldz #3
        jsr tword
        sta TYV
        stx TYV+1
        ldz #5
        jsr tword
        sta PKX
        stx PKX+1
        ldz #7
        lda [TALKW],z
        sta PKY
        ldz #9
        lda [TALKW],z
        sta PKN
        ldz #10
        lda [TALKW],z
        sta PKAT
        ldz #11
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #13
        jsr tword
        sta JIDX
        stx JIDX+1
        ldz #15
        lda [TALKW],z
        sta PKPORT
        lda PKN                 ; past the list: 16 + n x 4
        asl a
        asl a
        clc
        adc #16
        sta TYEND
        lda PKN
        bne .some
        ldz TYEND
        jmp onz
.some:  lda PKAT                ; (1...: the one shown first)
        beq .a0
        sec
        sbc #1
        cmp PKN
        bcc .a1
.a0:    lda #0
.a1:    sta PKAT
        lda #0
        sta LOGON
.loop:  jsr pkshow
.k:     jsr key
        cmp #157                ; Left
        bne .r
        lda PKAT
        bne .dl
        lda PKN
.dl:    sec
        sbc #1
        sta PKAT
        bra .loop
.r:     cmp #29                 ; Right
        bne .e
        lda PKAT
        clc
        adc #1
        cmp PKN
        bcc .rs
        lda #0
.rs:    sta PKAT
        bra .loop
.e:     cmp #13
        beq .pick
        cmp #' '
        bne .k
.pick:  lda PKAT                ; its number (1...) into the variable
        clc
        adc #1
        sta EXA
        lda #0
        sta EXA+1
        lda TYV
        sta T3
        lda TYV+1
        sta T4
        jsr setvarnum
        lda PKPORT              ; and Who's portrait
        beq .cl
        jsr pkentry
        ldz #2
        jsr tword
        sta T5
        stx T6
        jsr whorec
        bcs .cl
        lda JMAP
        and JMAP+1
        cmp #$ff
        bne .s
        inc T5                  ; (the Avatar's: + 1)
        bne .s
        inc T6
.s:     ldz #12
        lda T5
        sta [WP],z
        inz
        lda T6
        sta [WP],z
.cl:    jsr newline
        jsr drawview
        ldz TYEND
        jmp onz
; Z = picture PKAT's entry (16 + PKAT x 4)
pkentry:
        lda PKAT
        asl a
        asl a
        clc
        adc #16
        taz
        rts
; the picture now at x, y, and "words < n / N >"
pkshow: jsr drawview            ; (the last one gone)
        jsr pkentry
        jsr tword
        sta SPR
        stx SPR+1
        jsr sprsetup
        lda PKX
        sta X0
        lda PKX+1
        sta X0+1
        lda PKY
        sta Y0
        lda #0
        sta Y0+1
        sta XBEG
        sta XBEG+1
        sta YBEG
        lda #<320
        sta XEND
        lda #>320
        sta XEND+1
        lda #200
        sta YEND
        jsr blit
        jsr prompt
        lda #'<'
        jsr drawch
        lda #' '
        jsr drawch
        lda PKAT
        clc
        adc #1
        jsr num
        lda #' '
        jsr drawch
        lda #'/'
        jsr drawch
        lda #' '
        jsr drawch
        lda PKN
        jsr num
        lda #' '
        jsr drawch
        lda #'>'
        jmp drawch
; A in figures at the pen
num:    sta EXA
        lda #0
        sta EXA+1
        ldx #0
        jsr decimal
        ldx #0
.l:     lda NUMBUF,x
        beq .o
        phx
        jsr drawch
        plx
        inx
        bra .l
.o:     rts

; ---- 8 GENDER whomap whoidx (2 + 2) how (1 - 1 male, 2 female, 0 by the variable) var (2) - 10 bytes ----
scgender:
        ldz #3
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #5
        jsr tword
        sta JIDX
        stx JIDX+1
        ldz #7
        lda [TALKW],z
        bne .h
        ldz #8                  ; by the variable: 2 female, else male
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA
        cmp #2
        beq .h
        lda #1
.h:     sta GDR
        jsr gowner              ; its owner code: GENTAB's entry (its own, else a free one)
        ldx #0
.f1:    lda GENTAB,x
        cmp GOWN
        bne .n1
        lda GENTAB+1,x
        cmp GOWN+1
        beq .put
.n1:    inx
        inx
        inx
        cpx #48
        bcc .f1
        ldx #0
.f2:    lda GENTAB,x
        ora GENTAB+1,x
        beq .put
        inx
        inx
        inx
        cpx #48
        bcc .f2
        bra .o
.put:   lda GOWN
        sta GENTAB,x
        lda GOWN+1
        sta GENTAB+1,x
        lda GDR
        sta GENTAB+2,x
.o:     lda #10
        jsr tpcadd
        jmp runtalk
gowner: lda JMAP
        and JMAP+1
        cmp #$ff
        bne .c
        lda #$ff
        sta GOWN
        sta GOWN+1
        rts
.c:     lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta GOWN
        lda JMAP
        lsr a
        lsr a
        ora #$80
        sta GOWN+1
        rts

; ---- 9 POINTS whomap whoidx (2 + 2) least most (2 + 2) spend (1) x y (2 + 2) leftvar (2) n (1), n x (stat (1), name 0),
; points-formula ----
scpoints:
        ldz #3
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #5
        jsr tword
        sta JIDX
        stx JIDX+1
        ldz #7
        lda [TALKW],z
        sta PLEAST
        ldz #9
        lda [TALKW],z
        bne .mo
        lda #99
.mo:    sta PMOST
        ldz #11
        lda [TALKW],z
        sta PSPEND
        ldz #16
        jsr tword
        sta PLEFTV
        stx PLEFTV+1
        ldz #18
        lda [TALKW],z
        cmp #9
        bcc .n
        lda #8
.n:     sta PN
        ldz #19                 ; each stat: its number, where its name is
        ldx #0
.st:    cpx PN
        bcs .ex
        lda [TALKW],z
        sta PCODE,x
        inz
        tza
        sta PNAMEZ,x
.sn:    lda [TALKW],z
        inz
        cmp #0
        bne .sn
        inx
        bra .st
.ex:    jsr evalexpr            ; the points
        stz TYEND
        lda EXV+1
        bmi .z
        lda EXV
        bra .pp
.z:     lda #0
.pp:    sta PPTS
        lda #0
        sta LOGON
        jsr whorec
        bcc .who
        ldz TYEND
        jmp onz
.who:   ldx #0                  ; the values: Who's, at least Least
.v:     cpx PN
        bcs .vd
        lda PCODE,x
        asl a
        clc
        adc #16
        taz
        lda [WP],z
        cmp PLEAST
        bcs .vk
        lda PLEAST
.vk:    sta PVAL,x
        inx
        bra .v
.vd:    lda #0
        sta PROW
.loop:  jsr ptshow
.k:     jsr key
        ldx PROW
        cmp #145                ; Up
        bne .dn
        lda PROW
        beq .k
        dec PROW
        bra .loop
.dn:    cmp #17                 ; Down
        bne .rt
        inx
        cpx PN
        bcs .k
        stx PROW
        bra .loop
.rt:    cmp #29                 ; Right: a point given
        bne .lt
        lda PPTS
        beq .k
        lda PVAL,x
        cmp PMOST
        bcs .k
        inc PVAL,x
        dec PPTS
        bra .loop
.lt:    cmp #157                ; Left: one taken back
        bne .en
        lda PVAL,x
        cmp PLEAST
        beq .k
        bcc .k
        dec PVAL,x
        inc PPTS
        bra .loop
.en:    cmp #13
        bne .k
        lda PSPEND              ; (spend: only with none left)
        beq .fin
        lda PPTS
        bne .k
.fin:   ldx #0                  ; the stats Who's
.w:     cpx PN
        bcs .wd
        lda PCODE,x
        asl a
        clc
        adc #16
        taz
        lda PVAL,x
        sta [WP],z
        inz
        lda #0
        sta [WP],z
        inx
        bra .w
.wd:    lda PLEFTV+1            ; the points left
        cmp #$ff
        beq .nl
        lda PPTS
        sta EXA
        lda #0
        sta EXA+1
        lda PLEFTV
        sta T3
        lda PLEFTV+1
        sta T4
        jsr setvarnum
.nl:    jsr newline
        ldz TYEND
        jmp onz
; the stat on its row: "> name value  (left n)"
ptshow: jsr prompt
        jsr newline
        ldx PROW
        lda PNAMEZ,x
        taz
.nm:    lda [TALKW],z
        beq .nd
        phz
        jsr drawch
        plz
        inz
        bra .nm
.nd:    lda #' '
        jsr drawch
        ldx PROW
        lda PVAL,x
        jsr num
        lda #' '
        jsr drawch
        lda #'('
        jsr drawch
        lda PPTS
        jsr num
        lda #')'
        jmp drawch

        .include "txhelp.s"
TYV:    .word 0
TYMAX:  .byte 0
TYLEN:  .byte 0
TYEND:  .byte 0
TYBUF:  .fill 42
PKX:    .word 0
PKY:    .byte 0
PKN:    .byte 0
PKAT:   .byte 0
PKPORT: .byte 0
GDR:    .byte 0
GOWN:   .word 0
PLEAST: .byte 0
PMOST:  .byte 0
PSPEND: .byte 0
PLEFTV: .word 0
PN:     .byte 0
PPTS:   .byte 0
PROW:   .byte 0
PCODE:  .fill 8
PNAMEZ: .fill 8
PVAL:   .fill 8
