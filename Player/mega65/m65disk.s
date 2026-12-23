; Sandcastle RPG Maker - MEGA65 disk routines, shared by the boot loader (loader.s) and the player (player.s): CBM DOS block reads
; through the KERNAL's jump table (no ROM addresses beyond it, nothing tied to one core) and the sectors' decryption (xorshift32
; 13/17/5 seeded by the key and the sector's place - Engine/D81Disk.cs Encrypt; done with the 32-bit Q register).
; The includer defines dtrk, dsec, dkey (4 bytes) and a page-aligned 256-byte buf; dopen first, dclose at the end.
SETBNK = $ff6b
SETLFS = $ffba
SETNAM = $ffbd
OPEN   = $ffc0
CLOSE  = $ffc3
CHKIN  = $ffc6
CHKOUT = $ffc9
CLRCHN = $ffcc
CHRIN  = $ffcf
CHROUT = $ffd2
GETIN  = $ffe4
XS     = $f0                    ; the keystream state (4 bytes)
PR     = $f4                    ; n x $9E3779B1 (4 bytes)
CK     = $f8                    ; the constant (4 bytes)

; OPEN 15,8,15 and OPEN 2,8,2,"#" (a disk error's flashing stops: the drive in use again)
dopen:  lda #0
        sta DSKERR
        lda $d080               ; (the drive's LED off: the F011's LED bit)
        and #$bf
        sta $d080
        lda #0
        tax
        jsr SETBNK
        lda #0
        jsr SETNAM
        lda #15
        ldx DEVNO
        ldy #15
        jsr SETLFS
        jsr OPEN
        lda #1
        ldx #<hash
        ldy #>hash
        jsr SETNAM
        lda #2
        ldx DEVNO
        ldy #2
        jsr SETLFS
        jmp OPEN

dclose: lda #2
        jsr CLOSE
        lda #15
        jsr CLOSE
        jmp CLRCHN

; the next sector (the directory track 40 skipped, as the disk builder allocates)
dnext:  inc dsec
        lda dsec
        cmp #40
        bcc .x
        lda #0
        sta dsec
        inc dtrk
        lda dtrk
        cmp #40
        bne .x
        inc dtrk
.x:     rts

; "U1 2 0 t s", then the 256 bytes from channel 2 into buf
readsec:
        ldx #15
        jsr CHKOUT
        ldx #0
.c:     lda u1,x
        beq .n
        jsr CHROUT
        inx
        bne .c
.n:     lda dtrk
        jsr decout
        lda #32
        jsr CHROUT
        lda dsec
        jsr decout
        lda #13
        jsr CHROUT
        jsr CLRCHN
        ldx #2
        jsr CHKIN
        ldy #0
.r:     jsr CHRIN
        sta buf,y
        iny
        bne .r
        jmp CLRCHN

; A (0-99) as decimal digits to the open channel
decout: ldx #0
.t:     cmp #10
        bcc .u
        sbc #10
        inx
        bne .t
.u:     pha
        txa
        beq .ones
        ora #'0'
        jsr CHROUT
.ones:  pla
        ora #'0'
        jmp CHROUT

; buf decrypted: x = dkey ^ (n * $9E3779B1), n = dtrk * 40 + sec; each 4 bytes ^= the next xorshift32 state
decrypt:
        lda #0
        sta PR
        sta PR+1
        sta PR+2
        sta PR+3
        lda #$b1
        sta CK
        lda #$79
        sta CK+1
        lda #$37
        sta CK+2
        lda #$9e
        sta CK+3
        lda dtrk                 ; n = dtrk * 40 + sec (in NL / NH)
        sta NL
        lda #0
        sta NH
        ldx #39
.m40:   clc                     ; (dtrk added 39 more times)
        lda NL
        adc dtrk
        sta NL
        bcc .m1
        inc NH
.m1:    dex
        bne .m40
        clc                     ; n = dtrk * 40 + sec (tracks counted from 1, as the disk builder does)
        lda NL
        adc dsec
        sta NL
        bcc .m2
        inc NH
.m2:    lda NL                  ; PR = n x CK
        ora NH
        beq .seed
        clc
        ldq PR
        adcq CK
        stq PR
        lda NL
        bne .m3
        dec NH
.m3:    dec NL
        jmp .m2
.seed:  lda dkey
        eor PR
        sta XS
        lda dkey+1
        eor PR+1
        sta XS+1
        lda dkey+2
        eor PR+2
        sta XS+2
        lda dkey+3
        eor PR+3
        sta XS+3
        ora XS
        ora XS+1
        ora XS+2
        bne .go
        lda #$f5
        sta XS
        lda #$79
        sta XS+1
        lda #$2b
        sta XS+2
        lda #$6d
        sta XS+3
.go:    lda #0                  ; (Q is A, X, Y and Z together: no counters in registers while it is used)
        sta IDX
.w:     ldq XS                  ; x ^= x << 13
        aslq
        aslq
        aslq
        aslq
        aslq
        aslq
        aslq
        aslq
        aslq
        aslq
        aslq
        aslq
        aslq
        eorq XS
        stq XS
        ldq XS                  ; x ^= x >> 17
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        lsrq
        eorq XS
        stq XS
        ldq XS                  ; x ^= x << 5
        aslq
        aslq
        aslq
        aslq
        aslq
        eorq XS
        stq XS
        ldy IDX
        lda buf,y
        eor XS
        sta buf,y
        iny
        lda buf,y
        eor XS+1
        sta buf,y
        iny
        lda buf,y
        eor XS+2
        sta buf,y
        iny
        lda buf,y
        eor XS+3
        sta buf,y
        iny
        sty IDX
        beq .wd
        jmp .w
.wd:    rts

NL:     .byte 0
NH:     .byte 0
IDX:    .byte 0
DEVNO:  .byte 8
DSKERR: .byte 0                 ; a disk error: the drive's LED flashes (the idle loop), as a 1541-II's - till the drive is used again                 ; the drive (8; the saved-game disk: 8 or 9 - overlay 34)
hash:   .text "#"
u1:     .text "U1 2 0 "
        .byte 0
