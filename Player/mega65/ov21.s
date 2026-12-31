; (b988: factions at war with each other - facwar.s: how one faction thinks of another is Change Faction Relationship's
; (EXT 49 - FWOV), else the Faction Editor's (GAME.DAT's facwar part - FWTAB), else the default; a character near the Avatar
; looks round and attacks someone within 6 whose faction its own thinks badly enough of - the fight table, as Fight's.)
; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 21 - factions (the IIgs's fac.s - Engine/FactionModel.cs): who attacks
; the Avatar is whose faction thinks badly enough of the Avatar's (its relationship 0-100 falls in a band that attacks). Op 46
; FAC who (4) what (0 change faction, 1 relationship) a b c - 12 bytes: Change Faction puts a character in another faction;
; Change Faction Relationship sets / adds / takes away from how a faction thinks of the Avatar's - everyone of it on the map
; turns hostile or friendly as their band says. The factions part (copied here the first time - kept as the game goes): the
; Avatar's faction, bands (end, attacks), factions (id, relationship), characters (name, faction). b975. (Factions at war
; with each other - EXT 49: with facwar's port.)
        jmp t_fac               ; +0 op 46
        jmp xtfacrel            ; +3 EXT 49 FACREL
        jmp fwscan              ; +6 each other world turn: factions at war (facwar.s FwScan)
        jmp thname              ; +9 theft (b1144): name at $1152 -> its faction at $1154 (carry set)
        jmp thpenal             ; +12 theft: faction $1154's relationship less $1156 (its bands: who turns hostile)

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

; ---- factions at war (facwar.s) ----
FW_N  = 64
FW_OV = 16
FWQ   = $b0                     ; (a character: far)
FWD   = $b4                     ; (another: far)
fwload: lda FWREADY
        beq .go
        rts
.go:    inc FWREADY
        jsr fcload
        lda #M_FACWAR
        jsr part
        ldz #0                  ; the default, the pairs (viewer, target, value: 6 bytes)
        lda [P32],z
        sta FWDEF
        ldz #2
        lda [P32],z
        cmp #FW_N+1
        bcc .n
        lda #FW_N
.n:     sta FWN
        ldz #4
        ldx #0
        lda FWN
        sta T5
.c:     lda T5
        beq .d
        ldy #6
.c1:    lda [P32],z
        sta FWTAB,x
        inz
        bne .c2
        inc P32+1               ; (past 256 bytes: the pointer on, Z from 0)
        bne .c2
        inc P32+2
.c2:    inx
        dey
        bne .c1
        dec T5
        bra .c
.d:     rts

; FWV = how faction FWA thinks of faction FWB (0-100): its own 100; changed in play; the Faction Editor's; the default
fwrel:  lda FWA
        cmp FWB
        bne .o
        lda FWA+1
        cmp FWB+1
        bne .o
        lda #100
        sta FWV
        rts
.o:     ldx #0
.v:     lda FWOV,x
        cmp FWA
        bne .vn
        lda FWOV+1,x
        cmp FWA+1
        bne .vn
        lda FWOV+2,x
        cmp FWB
        bne .vn
        lda FWOV+3,x
        cmp FWB+1
        bne .vn
        lda FWOV+4,x
        sta FWV
        rts
.vn:    txa
        clc
        adc #6
        tax
        cpx #FW_OV*6
        bcc .v
        ldx #0
        ldy FWN
.t:     cpy #0
        beq .def
        lda FWTAB,x
        cmp FWA
        bne .tn
        lda FWTAB+1,x
        cmp FWA+1
        bne .tn
        lda FWTAB+2,x
        cmp FWB
        bne .tn
        lda FWTAB+3,x
        cmp FWB+1
        bne .tn
        lda FWTAB+4,x
        sta FWV
        rts
.tn:    txa
        clc
        adc #6
        tax
        dey
        bra .t
.def:   lda FWDEF
        sta FWV
        rts
; carry set: FWV's band attacks
fwattacks:
        ldx #0
        ldy FCBN
.b:     cpy #0
        beq .no
        lda FWV
        cmp FCBANDS,x
        bcc .got
        inx
        inx
        inx
        inx
        dey
        bra .b
.got:   lda FCBANDS+2,x
        beq .no
        sec
        rts
.no:    clc
        rts

; EXT 49 FACREL viewer target op value (10 bytes): op 0 set, 1 add, 2 take away; kept 0-100 (FWOV)
xtfacrel:
        jsr fwload
        ldz #2
        jsr tword
        sta FWA
        stx FWA+1
        ldz #4
        jsr tword
        sta FWB
        stx FWB+1
        ldz #6
        lda [TALKW],z
        sta FWOP
        ldz #8
        jsr tword
        sta FWC
        stx FWC+1
        jsr fwrel
        lda FWOP
        beq .set
        cmp #1
        beq .add
        sec                     ; take away
        lda FWV
        sbc FWC
        sta T3
        lda #0
        sbc FWC+1
        bpl .cl0
        lda #0
        sta T3
        bra .cl
.cl0:   bne .h
        bra .cl
.add:   clc
        lda FWV
        adc FWC
        sta T3
        lda #0
        adc FWC+1
        bne .h
        bra .cl
.set:   lda FWC+1
        bne .h
        lda FWC
        sta T3
.cl:    lda T3
        cmp #101
        bcc .c1
.h:     lda #100
        sta T3
.c1:    lda T3
        sta FWV
        ldx #0                  ; its own entry, else a free one
.f:     lda FWOV,x
        cmp FWA
        bne .fn
        lda FWOV+1,x
        cmp FWA+1
        bne .fn
        lda FWOV+2,x
        cmp FWB
        bne .fn
        lda FWOV+3,x
        cmp FWB+1
        beq .put
.fn:    txa
        clc
        adc #6
        tax
        cpx #FW_OV*6
        bcc .f
        ldx #0
.e:     lda FWOV,x
        ora FWOV+1,x
        beq .put
        txa
        clc
        adc #6
        tax
        cpx #FW_OV*6
        bcc .e
        bra .d
.put:   lda FWA
        sta FWOV,x
        lda FWA+1
        sta FWOV+1,x
        lda FWB
        sta FWOV+2,x
        lda FWB+1
        sta FWOV+3,x
        lda FWV
        sta FWOV+4,x
.d:     lda #10
        jsr tpcadd
        jmp runtalk

; each other world turn: each character near the Avatar (within 10), awake and alive, looks round - someone within 6 of a
; faction its own thinks badly enough of: it fights them (the fight table)
fwscan: jsr fwload
        lda FCBN
        bne .t
        rts
.t:     inc FWTICK
        lda FWTICK
        and #1
        beq .go
        rts
.go:    ldx #3
.p:     lda CHRS,x
        sta FWQ,x
        dex
        bpl .p
        lda #0
        sta FWI
.l:     lda FWI
        cmp CHRN
        bcc .one
        lda CHRN+1
        bne .one
        rts
.one:   ldz #6
        lda [FWQ],z
        and #4+8+16+32          ; dead, gone, asleep, knocked out
        bne .n
        ldz #0                  ; near the Avatar
        lda [FWQ],z
        sec
        sbc PX
        jsr absa
        cmp #11
        bcs .n
        ldz #2
        lda [FWQ],z
        sec
        sbc PY
        jsr absa
        cmp #11
        bcs .n
        ldz #14                 ; its faction
        lda [FWQ],z
        sta FCT
        inz
        lda [FWQ],z
        sta FCT+1
        jsr facofname
        bcc .n
        sta FWA
        sty FWA+1
        jsr looks
.n:     clc
        lda FWQ
        adc #64
        sta FWQ
        bcc .n1
        inc FWQ+1
        bne .n1
        inc FWQ+2
.n1:    inc FWI
        bra .l
; FWQ looks round for an enemy
looks:  ldx #3
.p:     lda CHRS,x
        sta FWD,x
        dex
        bpl .p
        lda #0
        sta FWJ
.l:     lda FWJ
        cmp CHRN
        bcc .one
        lda CHRN+1
        bne .one
        rts
.one:   lda FWJ
        cmp FWI
        beq .n                  ; itself
        ldz #6
        lda [FWD],z
        and #4+8+16+32
        bne .n
        ldz #0                  ; in sight: within 6
        lda [FWD],z
        sec
        ldz #0
        sbc [FWQ],z
        jsr absa
        cmp #7
        bcs .n
        ldz #2
        lda [FWD],z
        sec
        sbc [FWQ],z
        jsr absa
        cmp #7
        bcs .n
        ldz #14
        lda [FWD],z
        sta FCT
        inz
        lda [FWD],z
        sta FCT+1
        jsr facofname
        bcc .n
        sta FWB
        sty FWB+1
        jsr fwrel
        jsr fwattacks
        bcc .n
        lda FWI                 ; an enemy: FWQ fights it
        jsr ownerof
        sta FTA
        stx FTA+1
        lda FWJ
        jsr ownerof
        sta FTT
        stx FTT+1
        jmp ftput2
.n:     clc
        lda FWD
        adc #64
        sta FWD
        bcc .n1
        inc FWD+1
        bne .n1
        inc FWD+2
.n1:    inc FWJ
        lbra .l
; A = a character's place on this map: its owner code ($8000 | map x 64 | place) in A / X
ownerof:
        sta T3
        lda CURMAP
        lsr a
        lsr a
        ora #$80
        tax
        lda CURMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora T3
        rts
absa:   cmp #$80
        bcc .o
        eor #$ff
        clc
        adc #1
.o:     rts
; FTA fights FTT from now on (its own pair, else a free one - overlay 12's ftput, on the core's table)
ftput2: ldx #0
.f:     lda FIGHTTAB,x
        cmp FTA
        bne .fn
        lda FIGHTTAB+1,x
        cmp FTA+1
        beq .set
.fn:    inx
        inx
        inx
        inx
        cpx #FT_N*4
        bcc .f
        ldx #0
.e:     lda FIGHTTAB,x
        ora FIGHTTAB+1,x
        beq .set
        inx
        inx
        inx
        inx
        cpx #FT_N*4
        bcc .e
        rts
.set:   lda FTA
        sta FIGHTTAB,x
        lda FTA+1
        sta FIGHTTAB+1,x
        lda FTT
        sta FIGHTTAB+2,x
        lda FTT+1
        sta FIGHTTAB+3,x
        rts
FWREADY: .byte 0
FWDEF:  .byte 50
FWN:    .byte 0
FWA:    .word 0
FWB:    .word 0
FWC:    .word 0
FWV:    .byte 0
FWOP:   .byte 0
FWI:    .byte 0
FWJ:    .byte 0
FWTICK: .byte 0
FTA:    .word 0
FTT:    .word 0
FWOV:   .fill FW_OV*6
FWTAB:  .fill FW_N*6

; ---- theft (b1144 - overlay 62 thpost) ----
thname: lda $1152
        sta FCT
        lda $1153
        sta FCT+1
        jsr facofname
        bcc .o
        sta $1154
        sty $1155
        sec
.o:     rts
thpenal:
        lda $1154
        ldy $1155
        jsr facplace
        bcc .o
        lda FCFAC+2,x
        sec
        sbc $1156
        bcs .p
        lda #0
.p:     sta FCFAC+2,x
        lda $1154
        sta FCF
        lda $1155
        sta FCF+1
        lda #0
        sta FCNM
        sta FCNM+1
        jsr facrefresh
.o:     rts
