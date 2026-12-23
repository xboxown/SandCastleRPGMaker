; Sandcastle RPG Maker - MEGA65 loader (AUTOBOOT.C65, b907). BASIC65 runs line 10 SYS 8224; the code reads the hidden sectors
; (D81Disk.AddEncrypted: whole sectors one after another, the directory track skipped), decrypts each (m65disk.s) and jumps to
; what it loaded. The disk builder fills in the table at $2010 (Engine/Mega65.cs).
DST    = $fc                    ; where the next sector goes
* = $2001
        .word bnext, 10
        .byte $9e
        .text "8224"
        .byte 0
bnext:  .word 0
        .byte 0, 0, 0
; $2010: filled in by the disk builder
dtrk:   .byte 1
dsec:   .byte 0
count:  .word 1
dkey:   .byte 0, 0, 0, 0
dest:   .word $3000
run:    .word $3000
        .byte 0, 0, 0, 0
; $2020
go:     lda #1                  ; (the border shows the stage: white - started, yellow - reading, the player sets its own)
        sta $d020
        jsr dopen
        lda #7
        sta $d020
        lda dest
        sta DST
        lda dest+1
        sta DST+1
.next:  lda count
        ora count+1
        bne .one
        jsr dclose
        jmp (run)
.one:   jsr readsec
        jsr decrypt
        ldy #0
.cp:    lda buf,y
        sta (DST),y
        iny
        bne .cp
        inc DST+1
        lda count
        bne .dc
        dec count+1
.dc:    dec count
        jsr dnext
        jmp .next

        .include "m65disk.s"
        .fill (256 - (* & 255)) & 255
buf:    .fill 256
