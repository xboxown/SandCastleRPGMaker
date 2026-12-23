; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 18 - books and signs (the IIgs's read.s, ext.s XtBookText): a book's or
; sign's Other: $C000 (bits 14-15: 3), slot 0 (bits 10-13), its text's number (bits 0-9). Use on one beside (or carried) reads
; it: its text's code (the texts part: a count, then each - its length, its code) run as a talk, a screenful at a time;
; nothing in it: "There is nothing written.". EXT 39 BOOKTEXT. b971.
W_NOTHINGWRITTEN = 63
        jmp readthing           ; +0 the book DROPREC read
        jmp xtbooktext          ; +3 EXT 39

readthing:
        ldx #3
.c:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .c
        ldz #10
        lda [Q32],z
        sta T3
        inz
        lda [Q32],z
        and #3
        sta T4
; text T3, T4 read: its code run as a talk (no one talking)
readtext:
        lda T3
        sta RDN
        lda T4
        sta RDN+1
        lda #M_TEXTS
        jsr part
        ldz #0                  ; beyond the count: nothing
        lda [P32],z
        sta T5
        inz
        lda [P32],z
        sta T6
        lda RDN+1
        cmp T6
        bcc .in
        lbne .none
        lda RDN
        cmp T5
        lbcs .none
.in:    jsr skip2
.w:     lda RDN
        ora RDN+1
        beq .got
        ldz #0                  ; past one: 2 + its length
        lda [P32],z
        clc
        adc #2
        sta T5
        inz
        lda [P32],z
        adc #0
        sta T6
        clc
        lda P32
        adc T5
        sta P32
        lda P32+1
        adc T6
        sta P32+1
        bcc .c
        inc P32+2
.c:     lda RDN
        bne .d
        dec RDN+1
.d:     dec RDN
        bra .w
.got:   clc                     ; its code after the length
        lda P32
        adc #2
        sta TALKP
        lda P32+1
        adc #0
        sta TALKP+1
        lda P32+2
        adc #0
        sta TALKP+2
        lda P32+3
        sta TALKP+3
        ldx #3
.t:     lda TALKP,x
        sta P32,x
        dex
        bpl .t
        ldz #0
        lda [P32],z
        beq .none               ; END at once: no words
        lda #0
        sta TPC
        sta TPC+1
        sta EVHIT
        lda #1
        sta EVRUN
        lda #3
        sta MODE
        jmp runtalk
.none:  lda #W_NOTHINGWRITTEN
        ldx #0
        jsr printsaid
        jmp promptline

; EXT 39 BOOKTEXT self old new (7 bytes): the book's words from now on are text new - self 1: the book whose event runs
; (SELFREC), else every book that reads text old
xtbooktext:
        ldz #3
        jsr tword
        sta BTOLD
        stx BTOLD+1
        ldz #5
        jsr tword
        sta BTNEW
        stx BTNEW+1
        ldz #2
        lda [TALKW],z
        beq .all
        lda SELFREC+2
        ora SELFREC+3
        beq .done
        ldx #3
.s:     lda SELFREC,x
        sta Q32,x
        dex
        bpl .s
        jsr setnew
        bra .done
.all:   ldx #3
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
        beq .done
        ldz #11                 ; a book (kind 3, slot 0) reading text old
        lda [Q32],z
        cmp #$ff
        beq .n
        and #$fc
        cmp #$c0
        bne .n
        lda [Q32],z
        and #3
        cmp BTOLD+1
        bne .n
        dez
        lda [Q32],z
        cmp BTOLD
        bne .n
        jsr setnew
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .dd
        dec CNT+1
.dd:    dec CNT
        bra .l
.done:  lda #7
        jsr tpcadd
        jmp runtalk
setnew: ldz #10
        lda BTNEW
        sta [Q32],z
        inz
        lda BTNEW+1
        and #3
        ora #$c0
        sta [Q32],z
        rts
RDN:    .word 0
BTOLD:  .word 0
BTNEW:  .word 0
