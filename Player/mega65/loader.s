; Sandcastle RPG Maker - MEGA65 loader (AUTOBOOT.C65, b907). BASIC65 runs line 10 SYS 8224; the code reads the hidden sectors
; (D81Disk.AddEncrypted: whole sectors one after another, the directory track skipped) through the KERNAL's jump table and
; CBM DOS block reads ("U1") - no ROM addresses beyond the jump table, nothing tied to one core - decrypts each with its
; keystream (xorshift32 13/17/5 seeded by the key and the sector's place, done with the 32-bit Q register) and jumps to it.
; The disk builder fills in the table at $2010.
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
SECBUF = $0400 + 1000          ; (screen RAM is safe to skip: the buffer goes after the text screen... see below)
XS     = $f0                    ; the keystream state (4 bytes)
PR     = $f4                    ; n x $9E3779B1 (4 bytes)
CK     = $f8                    ; the constant (4 bytes)
DST    = $fc                    ; where the next sector goes
* = $2001
        .word bnext, 10
        .byte $9e
        .text "8224"
        .byte 0
bnext:  .word 0
        .byte 0, 0, 0
; $2010: filled in by the disk builder
trk:    .byte 1
sec:    .byte 0
count:  .word 1
key:    .byte 0, 0, 0, 0
dest:   .word $3000
run:    .word $3000
        .byte 0, 0, 0, 0
; $2020
go:     lda #1              ; (stage colours while testing: white - started)
        sta $d020
        lda #0
        tax
        jsr SETBNK
        lda #0                  ; OPEN 15,8,15
        jsr SETNAM
        lda #15
        ldx #8
        ldy #15
        jsr SETLFS
        jsr OPEN
        lda #1                  ; OPEN 2,8,2,"#"
        ldx #<hash
        ldy #>hash
        jsr SETNAM
        lda #2
        ldx #8
        ldy #2
        jsr SETLFS
        jsr OPEN
        lda #7                  ; yellow - both channels open
        sta $d020
        lda dest
        sta DST
        lda dest+1
        sta DST+1
.next:  lda count
        ora count+1
        bne .one
        lda #2
        jsr CLOSE
        lda #15
        jsr CLOSE
        jsr CLRCHN
        jmp (run)
.one:   jsr readsec
        jsr decrypt
        ldy #0
.cp:    lda buf,y
        sta (DST),y
        iny
        bne .cp
        inc DST+1
        lda count               ; one fewer
        bne .dc
        dec count+1
.dc:    dec count
        inc sec                 ; the next sector (the directory track skipped)
        lda sec
        cmp #40
        bcc .next
        lda #0
        sta sec
        inc trk
        lda trk
        cmp #40
        bne .next
        inc trk
        jmp .next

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
.n:     lda trk
        jsr decout
        lda #32
        jsr CHROUT
        lda sec
        jsr decout
        lda #13
        jsr CHROUT
        jsr CLRCHN
        lda #8                  ; orange - U1 sent
        sta $d020
        ldx #2
        jsr CHKIN
        ldy #0
.r:     jsr CHRIN
        sta buf,y
        iny
        bne .r
        lda #5                  ; green - a sector read
        sta $d020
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

; buf decrypted: x = key ^ (n * $9E3779B1), n = trk * 40 + sec; each 4 bytes ^= the next xorshift32 state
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
        lda trk                 ; n = trk * 40 + sec (in NL / NH)
        sta NL
        lda #0
        sta NH
        ldx #39
.m40:   clc                     ; (trk added 39 more times)
        lda NL
        adc trk
        sta NL
        bcc .m1
        inc NH
.m1:    dex
        bne .m40
        clc                     ; n = trk * 40 + sec (tracks counted from 1, as the disk builder does)
        lda NL
        adc sec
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
.seed:  lda key
        eor PR
        sta XS
        lda key+1
        eor PR+1
        sta XS+1
        lda key+2
        eor PR+2
        sta XS+2
        lda key+3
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

IDX:    .byte 0
NL:     .byte 0
NH:     .byte 0
hash:   .text "#"
u1:     .text "U1 2 0 "
        .byte 0
        .fill (256 - (* & 255)) & 255
buf:    .fill 256
