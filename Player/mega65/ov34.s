; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 34: saving and loading (the user, 2026-12-23). The saved game goes on a
; saved-game disk of its own, in Sandcastle's own filesystem (only this game reads it: every block encrypted with the game's key):
;   block 1/0 the header ("SANDCASTLE SAVE ", the game's key, its state - 0 none or being written, 1 saved - the image's length,
;   its regions: where each goes and how many blocks), blocks 1/1-1/24 every image block's checksum, the image from 1/25 on (track
;   40 left to the DOS). A disk that isn't one yet is prepared (asked first): formatted - CBM DOS's N:, through the KERNAL - then
;   given the header.
; Saving is a transaction (the user's): 1 requested - the game's state frozen (every overlay's into its place), the disk asked for
; and checked / prepared; 2 a 40-second preparation - the save image built in the attic (INFO + 1148: the core's memory, its data in
; bank 5, every overlay's room, the objects, every map's characters), each block's checksum, the blocks allocated, the drive kept
; busy now and then; 3 the physical write - the header first marked "being written", the checksums, the image; 4 a full
; verification - every block read back and checked against its checksum (a bad one written again once; still bad: not saved);
; 5 committed - the header marked saved, read back - only then "Game saved." Loading reads every block into the image, checks
; each one, and only then puts the game in place (a damaged save changes nothing). b1001.
        jmp savegame            ; +0 Ctrl+S
        jmp loadgame            ; +3 Ctrl+R; Journey Onward
        jmp opsave              ; +6 GAME 2 (2 bytes)
        jmp opload              ; +9 GAME 3 (2 bytes)
SV32  = $b0                     ; (a far pointer: the image, a region)
CK32  = $b4                     ; (the checksums: far)
DS32  = $b8                     ; (a region's place: far)
SVC   = $bc                     ; (a command's words: bank 0)
W_SAVED    = 22
W_NOSAVING = 119
CKSOFF  = $be800                ; the checksums: image + $BE800 (b1045: the image at most $BE800 - 3048 blocks, its room 768 KB)
MAXBLK  = 3048
CKBLKS  = 24                    ; (the checksums' blocks: 1/1 - 1/24 - b1045)
REG_N   = 16
CORELEN = $9E00 - $1200          ; (b1045: all of the core's code and variables - $9400 on hold the position, the map...)

opsave: jsr savegame
        lda #2
        jsr tpcadd
        jmp runtalk
opload: jmp loadgame

; ======== saving ========
savegame:
        jsr newline
        lda SAVEOFF             ; Allow / Forbid Saving
        beq .may
        lda #W_NOSAVING
        ldx #0
        jsr printsaid
        jmp promptline
.may:   jsr imgat               ; room for the image?
        bcc .room
        jmp failsay
.room:  lda SOLOON              ; 1 requested: the Avatar moved again first (overlay 30), every overlay's state in its place
        ora SOLOCTL
        beq .ns
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #30
        jsr ovcall
.ns:    jsr ovsave
        jsr askdisk             ; the saved-game disk: its drive
        bcc .d
        jmp done8
.d:     jsr dopen
        jsr readhead            ; a saved-game disk of this game? else prepared (asked)
        bcc .ok
        lda #<SFMT
        ldx #>SFMT
        jsr say
        jsr yesno
        bcc .fmt
        jsr dclose
        jmp done8
.fmt:   lda #<SFMTW
        ldx #>SFMTW
        jsr say
        lda #<FMTCMD
        ldx #>FMTCMD
        jsr dcmd
        jsr dstatus
        pha
        jsr dclose              ; (formatting closes every channel: opened again)
        pla
        cmp #20
        bcc .reop
        jmp failsay
.reop:  jsr dopen
.ok:    lda #<SPREP             ; 2 the 40-second preparation
        ldx #>SPREP
        jsr say
        jsr buildregions
        jsr buildimage
        bcc .bi
        jsr dclose
        jmp failsay
.bi:    jsr checksums
        lda #<2000              ; (40 seconds at 50 frames: the drive kept busy now and then)
        sta WAITF
        lda #>2000
        sta WAITF+1
.w:     lda WAITF
        ora WAITF+1
        beq .wd
        jsr tick
        lda WAITF
        bne .w1
        dec WAITF+1
.w1:    dec WAITF
        lda WAITF
        and #$7f                ; (every 128 frames: the header read - the drive's motor and head in use)
        bne .w
        jsr readhd0
        bra .w
.wd:    lda #<SWRITE            ; 3 the physical write: the header "being written" first
        ldx #>SWRITE
        jsr say
        lda #0
        sta HDSTATE
        jsr writehead
        jsr writeall
        lda #<SVERIFY           ; 4 the full verification
        ldx #>SVERIFY
        jsr say
        jsr verifyall
        bcc .v
        jsr dclose
        jmp failsay
.v:     lda #1                  ; 5 committed: the header marked saved, read back
        sta HDSTATE
        jsr writehead
        jsr readhead
        bcs .vf
        lda HDSTATE
        cmp #1
        beq .c
.vf:    jsr dclose
        jmp failsay
.c:     jsr dclose
        lda #8
        sta DEVNO
        lda #W_SAVED            ; Game saved.
        ldx #0
        jsr printsaid
        jsr newline
        jmp promptline
failsay:
        lda #1                  ; a disk error: the drive's LED flashes till the drive is used again
        sta DSKERR
        lda #<SFAIL
        ldx #>SFAIL
        jsr say
done8:  lda #8
        sta DEVNO
        jmp promptline

; IMG = the image's place (INFO + 1148); carry set: none
imgat:  lda #<(INFO+1148)
        sta SV32
        lda #>(INFO+1148)
        sta SV32+1
        lda #((INFO >> 16) & 255)
        sta SV32+2
        lda #(INFO >> 24)
        sta SV32+3
        ldz #0
        ldx #0
.c:     lda [SV32],z
        sta IMG,x
        inz
        inx
        cpx #4
        bne .c
        lda IMG
        ora IMG+1
        ora IMG+2
        ora IMG+3
        bne .y
        sec
        rts
.y:     clc
        rts

; the regions: where each part of the game is and how many blocks
buildregions:
        lda #0
        sta REGN
        lda #$00                ; the core: $1200 - $9DFF (b1045; b1108 from $1200 - the talk and formulas there, overlay 58)
        ldx #$12
        ldy #$00
        jsr reg0
        lda #<(CORELEN / 256)
        ldx #>(CORELEN / 256)
        jsr regadd
        lda #$00                ; bank 5's data: $50800 - $563FF
        ldx #$08
        ldy #$05
        jsr reg0
        lda #$5c
        ldx #0
        jsr regadd
        lda #$00                ; the overlays' rooms: $8020000, $8060000 (16 each), $8050000 (8)
        ldx #$00
        ldy #$02
        jsr regat
        lda #<512
        ldx #>512
        jsr regadd
        lda #$00
        ldx #$00
        ldy #$06
        jsr regat
        lda #<512
        ldx #>512
        jsr regadd
        lda #$00
        ldx #$00
        ldy #$05
        jsr regat
        lda #<256
        ldx #>256
        jsr regadd
        lda #$00                ; and $82D0000 - $82FFFFF (16 - overlays 40-63, b1008 / b1028 / b1043)
        ldx #$00
        ldy #$2d
        jsr regat
        lda #<768
        ldx #>768
        jsr regadd
        ldx #3                  ; the objects: OBJN x 16
.o:     lda OBJS,x
        sta RT,x
        dex
        bpl .o
        clc
        lda OBJN
        adc #15
        sta T3
        lda OBJN+1
        adc #0
        sta T4
        ldx #4
.o2:    lsr T4
        ror T3
        dex
        bne .o2
        lda T3
        ldx T4
        jsr regadd
        lda #0                  ; every map loaded: its characters (count x 64)
        sta SVM
.m:     lda SVM
        cmp MAPCOUNT
        bcs .d
        lda REGN
        cmp #REG_N
        bcs .d
        ldx SVM
        beq .mi                 ; (map 0: always)
        lda MTIN,x
        beq .mn
.mi:    lda SVM
        jsr mtp
        ldy #MT_CP
        ldx #0
.mp:    lda (STRT),y
        sta RT,x
        iny
        inx
        cpx #4
        bne .mp
        ldy #MT_CC              ; blocks: (count + 3) / 4
        lda (STRT),y
        clc
        adc #3
        sta T3
        iny
        lda (STRT),y
        adc #0
        lsr a
        ror T3
        lsr a
        ror T3
        tax
        lda T3
        jsr regadd
.mn:    inc SVM
        bra .m
.d:     rts
; RT = A (low) X Y (bank): bank 0-5 / the attic
reg0:   sta RT
        stx RT+1
        sty RT+2
        lda #0
        sta RT+3
        rts
regat:  sta RT
        stx RT+1
        sty RT+2
        lda #$08
        sta RT+3
        rts
; region REGN: RT, A / X blocks
regadd: stx REGXH
        pha
        lda REGN
        asl a
        asl a
        tay
        ldx #0
.c:     lda RT,x
        sta REGADR,y
        iny
        inx
        cpx #4
        bne .c
        lda REGN
        asl a
        tay
        pla
        sta REGBLK,y
        lda REGXH
        sta REGBLK+1,y
        inc REGN
        rts
REGXH:  .byte 0

; the image built in the attic: every region copied there, one after another (blocks of 256); carry set: too big
buildimage:
        jsr imgstart            ; SV32 = IMG
        lda #0
        sta IMGBLK
        sta IMGBLK+1
        sta REGI
.r:     lda REGI
        cmp REGN
        bcs .d
        jsr regload             ; DS32 = its place, BN its blocks
        clc                     ; (too big for the room: no)
        lda IMGBLK
        adc BN
        sta T3
        lda IMGBLK+1
        adc BN+1
        sta T4
        cmp #>MAXBLK
        bcc .ok
        bne .big
        lda T3
        cmp #<MAXBLK
        bcc .ok
.big:   sec
        rts
.ok:    lda T3
        sta IMGBLK
        lda T4
        sta IMGBLK+1
        lda #0                  ; DS32 -> SV32
        sta DIR
        jsr copyblocks
        inc REGI
        bra .r
.d:     clc
        rts
; DS32 = region REGI's place, BN its blocks
regload:
        lda REGI
        asl a
        asl a
        tay
        ldx #0
.c:     lda REGADR,y
        sta DS32,x
        iny
        inx
        cpx #4
        bne .c
        lda REGI
        asl a
        tay
        lda REGBLK,y
        sta BN
        lda REGBLK+1,y
        sta BN+1
        rts
imgstart:
        ldx #3
.c:     lda IMG,x
        sta SV32,x
        dex
        bpl .c
        rts
; BN blocks between DS32 and SV32 (DIR 0: DS32 -> SV32; 1: SV32 -> DS32), 64 blocks a DMA job; both moved on
copyblocks:
.l:     lda BN
        ora BN+1
        beq .o
        lda #64                 ; this job: at most 64 blocks (16 KB)
        sta CJ
        lda BN+1
        bne .j
        lda BN
        cmp #64
        bcs .j
        sta CJ
.j:     lda #0
        sta DCNT
        lda CJ
        sta DCNT+1              ; (CJ x 256)
        lda DIR
        bne .back
        ldx #DS32
        jsr dmsrc
        ldx #SV32
        jsr dmdst
        bra .go
.back:  ldx #SV32
        jsr dmsrc
        ldx #DS32
        jsr dmdst
.go:    lda #0
        sta DCMD
        lda #6
        sta DTRANS
        jsr dmago
        lda CJ                  ; both on by CJ blocks
        ldx #DS32
        jsr fpadd
        lda CJ
        ldx #SV32
        jsr fpadd
        sec
        lda BN
        sbc CJ
        sta BN
        lda BN+1
        sbc #0
        sta BN+1
        bra .l
.o:     rts
; the DMA's source / destination = the far pointer at zero page X
dmsrc:  lda 0,x
        sta DSRC
        lda 1,x
        sta DSRC+1
        lda 2,x
        and #$0f
        sta DSRC+2
        jsr mbof
        sta DMBS
        rts
dmdst:  lda 0,x
        sta DDST
        lda 1,x
        sta DDST+1
        lda 2,x
        and #$0f
        sta DDST+2
        jsr mbof
        sta DMBD
        rts
; A = the megabyte (bits 20-27) of the far pointer at zero page X
mbof:   lda 3,x
        asl a
        asl a
        asl a
        asl a
        sta T5
        lda 2,x
        lsr a
        lsr a
        lsr a
        lsr a
        ora T5
        rts
; the far pointer at zero page X += A blocks (A x 256)
fpadd:  clc
        adc 1,x
        sta 1,x
        bcc .o
        inc 2,x
        bne .o
        inc 3,x
.o:     rts

; every image block's checksum into the checksums (image + CKSOFF): 16 bits, rotated sum
checksums:
        jsr imgstart
        jsr ckstart
        lda IMGBLK
        sta BN
        lda IMGBLK+1
        sta BN+1
.l:     lda BN
        ora BN+1
        beq .o
        jsr blocksum            ; T3 / T4 = SV32's block's
        ldz #0
        lda T3
        sta [CK32],z
        inz
        lda T4
        sta [CK32],z
        jsr ck2
        lda #1
        ldx #SV32
        jsr fpadd
        lda BN
        bne .n
        dec BN+1
.n:     dec BN
        bra .l
.o:     rts
ckstart:
        clc
        lda IMG
        adc #<CKSOFF
        sta CK32
        lda IMG+1
        adc #>CKSOFF
        sta CK32+1
        lda IMG+2
        adc #(CKSOFF >> 16)
        sta CK32+2
        lda IMG+3
        adc #0
        sta CK32+3
        rts
ck2:    clc
        lda CK32
        adc #2
        sta CK32
        bcc .o
        inc CK32+1
.o:     rts
; T3 / T4 = the checksum of the 256 bytes at SV32
blocksum:
        lda #0
        sta T3
        sta T4
        ldz #0
.l:     asl T3                  ; rotated left (the top bit round)
        rol T4
        bcc .n
        inc T3
.n:     clc
        lda [SV32],z
        adc T3
        sta T3
        bcc .n2
        inc T4
.n2:    inz
        bne .l
        rts
; T3 / T4 = the checksum of buf
bufsum: lda #0
        sta T3
        sta T4
        ldy #0
.l:     asl T3
        rol T4
        bcc .n
        inc T3
.n:     clc
        lda buf,y
        adc T3
        sta T3
        bcc .n2
        inc T4
.n2:    iny
        bne .l
        rts

; the checksums (1/1 - 1/16), then the image (from 1/17), written
writeall:
        jsr ckblocks            ; SV32 = the checksums
        lda #1
        sta dtrk
        sta dsec
        lda #CKBLKS
        sta BN
        lda #0
        sta BN+1
        jsr wblocks
        jsr imgstart
        jsr imgfirst
        lda IMGBLK
        sta BN
        lda IMGBLK+1
        sta BN+1
        jmp wblocks
ckblocks:
        jsr ckstart
        ldx #3
.c:     lda CK32,x
        sta SV32,x
        dex
        bpl .c
        rts
imgfirst:
        lda #1                  ; (the image's first block: 1/25)
        sta dtrk
        lda #CKBLKS+1
        sta dsec
        rts
; BN blocks from SV32 to the disk from dtrk / dsec on (each encrypted)
wblocks:
.l:     lda BN
        ora BN+1
        beq .o
        jsr tobuf
        jsr decrypt
        jsr writesec
        jsr dnext
        lda #1
        ldx #SV32
        jsr fpadd
        lda BN
        bne .n
        dec BN+1
.n:     dec BN
        bra .l
.o:     rts
; SV32's block -> buf (DMA)
tobuf:  ldx #SV32
        jsr dmsrc
        lda #<buf
        sta DDST
        lda #>buf
        sta DDST+1
        lda #0
        sta DDST+2
        sta DMBD
dm256:  lda #0
        sta DCMD
        sta DCNT
        lda #1
        sta DCNT+1
        lda #6
        sta DTRANS
        jmp dmago
; buf -> SV32's block (DMA)
frombuf:
        lda #<buf
        sta DSRC
        lda #>buf
        sta DSRC+1
        lda #0
        sta DSRC+2
        sta DMBS
        ldx #SV32
        jsr dmdst
        bra dm256

; every block read back: the checksums' blocks byte for byte, the image's against their checksums; a bad one written again
; once. Carry set: still bad.
verifyall:
        jsr ckblocks
        lda #1
        sta dtrk
        sta dsec
        lda #CKBLKS
        sta BN
.c:     jsr readsec
        jsr decrypt
        ldy #0
        ldz #0
.cb:    lda buf,y
        cmp [SV32],z
        lbne .bad
        iny
        inz
        bne .cb
        jsr dnext
        lda #1
        ldx #SV32
        jsr fpadd
        dec BN
        bne .c
        jsr imgstart            ; the image: each block's checksum
        jsr ckstart
        jsr imgfirst
        lda IMGBLK
        sta BN
        lda IMGBLK+1
        sta BN+1
.i:     lda BN
        ora BN+1
        beq .ok
        lda #0
        sta TRIED
.again: jsr readsec
        jsr decrypt
        jsr bufsum
        ldz #0
        lda T3
        cmp [CK32],z
        bne .ib
        inz
        lda T4
        cmp [CK32],z
        beq .ig
.ib:    lda TRIED               ; written again once
        bne .bad
        inc TRIED
        jsr tobuf
        jsr decrypt
        jsr writesec
        bra .again
.ig:    jsr dnext
        jsr ck2
        lda #1
        ldx #SV32
        jsr fpadd
        lda BN
        bne .n
        dec BN+1
.n:     dec BN
        bra .i
.ok:    clc
        rts
.bad:   sec
        rts

; ======== loading ========
loadgame:
        jsr newline
        jsr imgat
        bcc .room
        jmp failsay
.room:  jsr askdisk
        bcc .d
        jmp done8
.d:     jsr dopen
        jsr readhead
        lbcs .none
        lda HDSTATE
        cmp #1
        lbne .none
        lda #<SLOAD
        ldx #>SLOAD
        jsr say
        jsr ckblocks            ; the checksums read in
        lda #1
        sta dtrk
        sta dsec
        lda #CKBLKS
        sta BN
.c:     jsr readsec
        jsr decrypt
        jsr frombuf
        jsr dnext
        lda #1
        ldx #SV32
        jsr fpadd
        dec BN
        bne .c
        jsr imgstart            ; the image read in, each block checked
        jsr ckstart
        jsr imgfirst
        lda IMGBLK
        sta BN
        lda IMGBLK+1
        sta BN+1
.i:     lda BN
        ora BN+1
        beq .all
        jsr readsec
        jsr decrypt
        jsr bufsum
        ldz #0
        lda T3
        cmp [CK32],z
        bne .dmg
        inz
        lda T4
        cmp [CK32],z
        bne .dmg
        jsr frombuf
        jsr dnext
        jsr ck2
        lda #1
        ldx #SV32
        jsr fpadd
        lda BN
        bne .n
        dec BN+1
.n:     dec BN
        bra .i
.dmg:   jsr dclose
        lda #1
        sta DSKERR
        lda #<SDAMAGED          ; (nothing changed)
        ldx #>SDAMAGED
        jsr say
        jmp done8
.none:  jsr dclose
        lda #<SNONE
        ldx #>SNONE
        jsr say
        jmp done8
.all:   jsr dclose              ; all good: every region but the core into its place, then the core
        lda #8
        sta DEVNO
        jsr imgstart
        lda #0                  ; (past the core's blocks)
        sta REGI
        jsr regload
        lda BN
        ldx #SV32
        jsr fpadd
        lda #1
        sta REGI
.r:     lda REGI
        cmp REGN
        bcs .core
        jsr regload
        lda #1                  ; SV32 -> DS32
        sta DIR
        jsr copyblocks
        inc REGI
        bra .r
.core:  lda TKI                 ; (kept as they are: a test's keys, the key queue, the disk in the drive)
        sta KTKI
        lda KQ
        sta KKQ
        lda DISKNO
        sta KDISK
        jsr imgstart            ; the core last: the image's first blocks -> $3000 (the stack begun again, into the loop)
        lda #0
        sta REGI
        jsr regload
        lda #1
        sta DIR
        jsr copyblocks
        lda KTKI
        sta TKI
        lda KKQ
        sta KQ
        lda KDISK
        sta DISKNO
        ldx #$ff
        txs
        lda #0
        sta MODE
        sta EVRUN
        sta QN
        sta OVSP
        sta INTROON
        lda #8
        sta DEVNO
        lda #34                 ; (this overlay in the window)
        sta CUROV
        jsr hudall
        jsr drawview
        lda #<SLOADED
        ldx #>SLOADED
        jsr say
        jsr promptline
        jmp loop

; ======== the disk ========
; "Insert the saved game disk..." - 8 or 9 (its drive), Escape no. Carry set: no.
askdisk:
        lda #<SASK
        ldx #>SASK
        jsr say
.k:     jsr getkey              ; (the core's: a test's keys first, then the MEGA65's queue)
        beq .k
        cmp #27
        beq .esc
        cmp #'8'
        beq .d
        cmp #'9'
        bne .k
.d:     sec
        sbc #'0'
        sta DEVNO
        clc
        rts
.esc:   sec
        rts
; Y / N - carry clear: yes
yesno:  jsr getkey
        beq yesno
        ora #$20
        cmp #'y'
        beq .y
        cmp #'n'
        bne yesno
        sec
        rts
.y:     clc
        rts

; the header read only (the preparation's drive activity: its words kept)
readhd0:
        lda #1
        sta dtrk
        lda #0
        sta dsec
        jsr readsec
        jmp dstatus
; the header (block 1/0): magic, the game's key, its state, the image's length, the regions. Carry set: not ours.
readhead:
        lda #1
        sta dtrk
        lda #0
        sta dsec
        jsr readsec
        jsr dstatus             ; (not formatted: an error)
        cmp #20
        bcs .no
        jsr decrypt
        ldx #15
.m:     lda buf,x
        cmp MAGIC,x
        bne .no
        dex
        bpl .m
        ldx #3
.k:     lda buf+16,x
        cmp dkey,x
        bne .no
        dex
        bpl .k
        lda buf+20
        sta HDSTATE
        lda buf+22
        sta IMGBLK
        lda buf+23
        sta IMGBLK+1
        lda buf+24
        sta REGN
        ldx #0
.r:     lda buf+32,x            ; the regions: 16 x 4 places, 16 x 2 blocks
        sta REGADR,x
        inx
        cpx #REG_N*6
        bne .r
        clc
        rts
.no:    sec
        rts
writehead:
        ldx #0
        lda #0
.z:     sta buf,x
        inx
        bne .z
        ldx #15
.m:     lda MAGIC,x
        sta buf,x
        dex
        bpl .m
        ldx #3
.k:     lda dkey,x
        sta buf+16,x
        dex
        bpl .k
        lda HDSTATE
        sta buf+20
        lda IMGBLK
        sta buf+22
        lda IMGBLK+1
        sta buf+23
        lda REGN
        sta buf+24
        ldx #0
.r:     lda REGADR,x
        sta buf+32,x
        inx
        cpx #REG_N*6
        bne .r
        lda #1
        sta dtrk
        lda #0
        sta dsec
        jsr decrypt
        jmp writesec

; ---- CBM DOS: a block written ("B-P 2 0", the 256 bytes to channel 2, "U2 2 0 t s"), a command, the status ----
writesec:
        lda #<BP
        ldx #>BP
        jsr dcmd
        ldx #2
        jsr CHKOUT
        ldy #0
.w:     lda buf,y
        jsr CHROUT
        iny
        bne .w
        jsr CLRCHN
        ldx #15
        jsr CHKOUT
        ldx #0
.c:     lda U2,x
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
        jsr dstatus             ; (a test: the first error kept)
        ldx WSTAT
        bne .k
        sta WSTAT
.k:     rts
WSTAT:  .byte 0
; the C string A / X to channel 15, Return after it
dcmd:   sta SVC
        stx SVC+1
        ldx #15
        jsr CHKOUT
        ldy #0
.c:     lda (SVC),y
        beq .e
        jsr CHROUT
        iny
        bne .c
.e:     lda #13
        jsr CHROUT
        jmp CLRCHN
; A = the drive's status number (its first two figures), the rest of the line read
dstatus:
        ldx #15
        jsr CHKIN
        jsr CHRIN
        and #$0f
        sta T5
        asl a                   ; x 10
        asl a
        clc
        adc T5
        asl a
        sta T5
        jsr CHRIN
        and #$0f
        clc
        adc T5
        sta T5
.r:     jsr CHRIN               ; (to the line's end)
        cmp #13
        bne .r
        jsr CLRCHN
        lda T5
        rts
; words of mine (A / X) on a line
say:    sta TP32
        stx TP32+1
        lda #0
        sta TP32+2
        sta TP32+3
        lda TXTCOL
        jsr setcolor
        jsr saytext
        jmp newline

MAGIC:  .text "SANDCASTLE SAVE "
FMTCMD: .text "N0:SANDCASTLE SAVE,SC"
        .byte 0
BP:     .text "B-P 2 0"
        .byte 0
U2:     .text "U2 2 0 "
        .byte 0
SASK:   .text "Insert the saved game disk in drive 8 or 9, then press 8 or 9 (Escape: not now)."
        .byte 0
SFMT:   .text "That isn't a saved game disk. Prepare it? Everything on it will be erased. (Y/N)"
        .byte 0
SFMTW:  .text "Formatting..."
        .byte 0
SPREP:  .text "Preparing the save (40 seconds)..."
        .byte 0
SWRITE: .text "Writing..."
        .byte 0
SVERIFY: .text "Checking every block..."
        .byte 0
SFAIL:  .text "The game could not be saved."
        .byte 0
SLOAD:  .text "Reading the saved game..."
        .byte 0
SNONE:  .text "There is no saved game on that disk."
        .byte 0
SDAMAGED: .text "That saved game is damaged: nothing was changed."
        .byte 0
SLOADED: .text "Thy journey continues."
        .byte 0
IMG:    .fill 4
IMGBLK: .word 0
REGN:   .byte 0
REGI:   .byte 0
RT:     .fill 4
REGADR: .fill REG_N*4
REGBLK: .fill REG_N*2
DIR:    .byte 0
BN:     .word 0
CJ:     .byte 0
SVM:    .byte 0
TRIED:  .byte 0
WAITF:  .word 0
HDSTATE: .byte 0
KTKI:   .byte 0
KKQ:    .byte 0
KDISK:  .byte 0
