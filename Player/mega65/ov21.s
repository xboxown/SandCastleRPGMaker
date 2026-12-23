; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 21 - factions (the IIgs's fac.s - Engine/FactionModel.cs): who attacks
; the Avatar is whose faction thinks badly enough of the Avatar's (its relationship 0-100 falls in a band that attacks). Op 46
; FAC who (4) what (0 change faction, 1 relationship) a b c - 12 bytes: Change Faction puts a character in another faction;
; Change Faction Relationship sets / adds / takes away from how a faction thinks of the Avatar's - everyone of it on the map
; turns hostile or friendly as their band says. The factions part (copied here the first time - kept as the game goes): the
; Avatar's faction, bands (end, attacks), factions (id, relationship), characters (name, faction). b975. (Factions at war
; with each other - EXT 49: with facwar's port.)
        jmp t_fac               ; +0 op 46

fcload: lda FCREADY
        beq .go
        rts
.go:    inc FCREADY
        lda #M_FACTIONS
        jsr part
        ldz #0                  ; the Avatar's faction
        lda [P32],z
        sta FCAV
        inz
        lda [P32],z
        sta FCAV+1
        jsr skip2
        jsr countat             ; bands (8 at most)
        cmp #9
        bcc .b
        lda #8
.b:     sta FCBN
        jsr skip2
        lda FCBN                ; (skip2 uses A)
        asl a
        asl a
        ldx #<FCBANDS
        ldy #>FCBANDS
        jsr copyn
        jsr countat             ; factions (32 at most)
        cmp #33
        bcc .f
        lda #32
.f:     sta FCFN
        jsr skip2
        lda FCFN
        asl a
        asl a
        ldx #<FCFAC
        ldy #>FCFAC
        jsr copyn
        jsr countat             ; characters (63 at most)
        cmp #64
        bcc .c
        lda #63
.c:     sta FCCN
        jsr skip2
        lda FCCN
        asl a
        asl a
        ldx #<FCCHR
        ldy #>FCCHR
        jmp copyn
; A bytes from P32 to X / Y; P32 on past them
copyn:  sta CPN
        stx .d+1
        sty .d+2
        ldz #0
        ldx #0
.l:     cpx CPN
        beq .o
        lda [P32],z
.d:     sta $ffff,x
        inz
        inx
        bra .l
.o:     clc
        lda P32
        adc CPN
        sta P32
        bcc .x
        inc P32+1
        bne .x
        inc P32+2
.x:     rts

t_fac:  jsr fcload
        jsr readwho
        ldz #5
        lda [TALKW],z
        sta FCWHAT
        ldz #6
        jsr tword
        sta FCA
        stx FCA+1
        ldz #8
        lda [TALKW],z
        sta FCB
        ldz #10
        jsr tword
        sta FCC
        stx FCC+1
        lda FCWHAT
        bne .rel
        jsr whorec              ; Change Faction: its name now of faction FCA
        bcs .done
        jsr wpisav
        bcs .done
        ldz #C_NAME
        lda [WP],z
        sta FCNM
        inz
        lda [WP],z
        sta FCNM+1
        jsr charfacset
        lda FCA
        sta FCF
        lda FCA+1
        sta FCF+1
        jsr facrefresh
        bra .done
.rel:   lda FCA                 ; a relationship towards the Avatar's faction
        ldy FCA+1
        jsr facplace
        bcc .done
        lda FCFAC+2,x
        ldy FCB
        beq .set
        cpy #1
        beq .add
        sec
        sbc FCC
        bra .clamp
.add:   clc
        adc FCC
        bra .clamp
.set:   lda FCC
.clamp: bpl .c0
        lda #0
.c0:    cmp #101
        bcc .c1
        lda #100
.c1:    sta FCFAC+2,x
        lda #0
        sta FCFAC+3,x
        lda FCA
        sta FCF
        lda FCA+1
        sta FCF+1
        lda #0                  ; (everyone of that faction)
        sta FCNM
        sta FCNM+1
        jsr facrefresh
.done:  jsr drawview
        lda #12
        jsr tpcadd
        jmp runtalk

; A (low) Y (high) = a faction's id: carry set, X = its place in FCFAC
facplace:
        sta FCT
        sty FCT+1
        ldx #0
        ldy FCFN
.l:     cpy #0
        beq .no
        lda FCFAC,x
        cmp FCT
        bne .n
        lda FCFAC+1,x
        cmp FCT+1
        beq .y
.n:     inx
        inx
        inx
        inx
        dey
        bra .l
.y:     sec
        rts
.no:    clc
        rts
; name FCNM's faction set to FCA (a new entry if it had none)
charfacset:
        ldx #0
        ldy FCCN
.l:     cpy #0
        beq .new
        lda FCCHR,x
        cmp FCNM
        bne .n
        lda FCCHR+1,x
        cmp FCNM+1
        beq .set
.n:     inx
        inx
        inx
        inx
        dey
        bra .l
.new:   lda FCCN
        cmp #63
        bcs .o
        inc FCCN
        lda FCNM
        sta FCCHR,x
        lda FCNM+1
        sta FCCHR+1,x
.set:   lda FCA
        sta FCCHR+2,x
        lda FCA+1
        sta FCCHR+3,x
.o:     rts
; carry set: name FCT's faction in A (low) Y (high)
facofname:
        ldx #0
        ldy FCCN
.l:     cpy #0
        beq .no
        lda FCCHR,x
        cmp FCT
        bne .n
        lda FCCHR+1,x
        cmp FCT+1
        beq .y
.n:     inx
        inx
        inx
        inx
        dey
        bra .l
.y:     lda FCCHR+2,x
        ldy FCCHR+3,x
        sec
        rts
.no:    clc
        rts
; everyone on this map of faction FCF (FCNM: only that name; 0 everyone of it): hostile if its relationship's band attacks
facrefresh:
        lda FCF
        ldy FCF+1
        jsr facplace
        bcs .go
        rts
.go:    lda FCFAC+2,x           ; its band
        sta FCT2
        lda #0
        sta FCHOST
        ldx #0
        ldy FCBN
.b:     cpy #0
        beq .bd
        lda FCT2
        cmp FCBANDS,x
        bcc .got
        inx
        inx
        inx
        inx
        dey
        bra .b
.got:   lda FCBANDS+2,x
        sta FCHOST
.bd:    ldx #3
.p:     lda CHRS,x
        sta WP,x
        dex
        bpl .p
        lda CHRN
        sta FCLEFT
        lda CHRN+1
        sta FCLEFT+1
.l:     lda FCLEFT
        ora FCLEFT+1
        beq .o
        ldz #6
        lda [WP],z
        and #4
        bne .n
        ldz #C_NAME
        lda [WP],z
        sta FCT
        inz
        lda [WP],z
        sta FCT+1
        lda FCNM
        ora FCNM+1
        beq .any
        lda FCT
        cmp FCNM
        bne .n
        lda FCT+1
        cmp FCNM+1
        bne .n
.any:   jsr facofname
        bcc .n
        cmp FCF
        bne .n
        cpy FCF+1
        bne .n
        ldz #6
        lda [WP],z
        and #$fd
        ldx FCHOST
        beq .s
        ora #2
.s:     sta [WP],z
.n:     clc
        lda WP
        adc #64
        sta WP
        bcc .c
        inc WP+1
        bne .c
        inc WP+2
.c:     lda FCLEFT
        bne .d
        dec FCLEFT+1
.d:     dec FCLEFT
        bra .l
.o:     rts
FCREADY: .byte 0
FCAV:   .word 0
FCBN:   .byte 0
FCBANDS: .fill 32
FCFN:   .byte 0
FCFAC:  .fill 128
FCCN:   .byte 0
FCCHR:  .fill 252
FCWHAT: .byte 0
FCA:    .word 0
FCB:    .byte 0
FCC:    .word 0
FCNM:   .word 0
FCF:    .word 0
FCT:    .word 0
FCT2:   .byte 0
FCHOST: .byte 0
FCLEFT: .word 0
CPN:    .byte 0
