; The marriage to the 1581 (ultima5.txt C4, the user: the game uses the 1581's own CPU and RAM, its own fast loader, no 1541 or
; 1571; the drive off, the game dies). The C64 puts our code into the 1581's RAM through the command channel (M-W, M-E); from then
; on the 1581's 6502 reads the hidden sectors itself (its job queue), unscrambles them with its own processor, and sends them over
; the serial bus's CLK and DATA lines with our own handshaked protocol - the C64 never asks DOS again, and never pulls ATN.
;
; The protocol, one byte (the drive sends - b829, twice as fast as a two-way handshake a bit):
;   C64: DATA low (ready) ...... drive: sees DATA low, CLK low (a byte ready) ...... C64: sees CLK low, then 8 edges of DATA
;   (high, low, high ... low), each asking for the next bit, the highest first ...... drive: sees each edge, puts that bit on CLK at
;   once (low = 1) - within ~9 of the C64's cycles; the C64 reads CLK 16 cycles after its edge (no timing but that: a bad line or
;   a sprite only makes the C64 slower) ...... C64: a 9th edge (DATA high) - got it ...... drive: CLK released ...... C64: sees it.
; A count byte before each sector's bytes (0: the end). The C64 sends (requests, cop.s commands) with the old handshake a bit.

SETLFS  = $ffba
SETNAM  = $ffbd
OPEN    = $ffc0
CHKOUT  = $ffc9
CLRCHN  = $ffcc
CHROUT  = $ffd2
DRIVE   = $0500                 ; where our code goes in the 1581's RAM (buffers 2 and 3)

marry:  ; the drive code's settings: where the game's chain starts, the key
        lda cfggame             ; (into the copy here, before it is sent: drvcode + its place in the drive's code)
        sta drvcode+dtrack-DRIVE
        lda cfggame+1
        sta drvcode+dsector-DRIVE
        lda cfgkey
        sta drvcode+dkey-DRIVE
        lda cfgkey+1
        sta drvcode+dkey+1-DRIVE
        ; a second 1581 (drive 9), if there is one: the same code, waiting till it is chosen (dpark) - the game uses it by itself
        lda #0
        sta TWO81
        lda #9
        sta drvcode+dme-DRIVE
        ldx #9
        ldy #14
        jsr upload
        bcs .one
        lda #<dpark
        ldx #>dpark
        jsr mexec
        inc TWO81
.one:   lda #8
        sta drvcode+dme-DRIVE
        ldx #8
        ldy #15
        jsr upload
        lda #<dboot
        ldx #>dboot
        jsr mexec
        sei
        lda #$0b                ; the screen off while loading: no bad lines (a steady C64)
        sta $d011
        lda $dd00
        and #$07                ; the VIC bank and RS-232 bits kept; ATN, CLK, DATA released
        sta busfree
        ora #$20
        sta busdata
        lda cfgload             ; (kept here: the configuration block may lie where the game goes)
        sta ptr
        sta golo
        lda cfgload+1
        sta ptr+1
        sta golo+1
.sector:
        jsr getbyte             ; the sector's count (0: the end)
        beq .done
        sta count
        ldy #0
.byte:  jsr getbyte
        sta (ptr),y
        iny
        cpy count
        bne .byte
        tya
        clc
        adc ptr
        sta ptr
        bcc .sector
        inc ptr+1
        bne .sector
.done:  lda #$1b
        sta $d011
        cli
        jmp (golo)

; one byte from the 1581 (the protocol above) - A, flags set by it
; open Y,X,15 and M-W the drive code into it, 32 bytes at a time - carry set: no such drive
upload: sty lfn
        txa
        tay
        pha
        lda #0
        jsr SETNAM
        pla
        tax
        lda lfn
        ldy #15
        jsr SETLFS
        jsr OPEN
        lda #<drvcode
        sta ptr
        lda #>drvcode
        sta ptr+1
        lda #<DRIVE
        sta mwaddr
        lda #>DRIVE
        sta mwaddr+1
        lda #<drvend
        sta mwend
        lda #>drvend
        sta mwend+1
        jsr .blk
        bcs .x
        lda #<stkcode
        sta ptr
        lda #>stkcode
        sta ptr+1
        lda #0
        sta mwaddr
        lda #1
        sta mwaddr+1
        lda #<stkend
        sta mwend
        lda #>stkend
        sta mwend+1
.blk:
.chunk: ldx lfn
        jsr CHKOUT
        bcc .ok
        jmp CLRCHN              ; (carry kept)
.ok:    lda #'M'
        jsr CHROUT
        lda #'-'
        jsr CHROUT
        lda #'W'
        jsr CHROUT
        lda mwaddr
        jsr CHROUT
        lda mwaddr+1
        jsr CHROUT
        lda #32
        jsr CHROUT
        ldy #0
.b:     lda (ptr),y
        jsr CHROUT
        iny
        cpy #32
        bne .b
        jsr CLRCHN
        lda ptr
        clc
        adc #32
        sta ptr
        bcc .p
        inc ptr+1
.p:     lda mwaddr
        clc
        adc #32
        sta mwaddr
        bcc .q
        inc mwaddr+1
.q:     lda ptr
        cmp mwend
        lda ptr+1
        sbc mwend+1
        bcc .chunk
        clc
.x:     rts
; M-E at XA on file lfn
mexec:  pha
        txa
        pha
        ldx lfn
        jsr CHKOUT
        lda #'M'
        jsr CHROUT
        lda #'-'
        jsr CHROUT
        lda #'E'
        jsr CHROUT
        pla
        tax
        pla
        jsr CHROUT
        txa
        jsr CHROUT
        jmp CLRCHN
lfn:     .byte 0
mwend:   .word 0
TWO81   = $02fe                 ; 1: a second 1581 runs our code too (the game reads it: main.s)

getbyte:
        lda busdata             ; DATA low: ready for a byte
        sta $dd00
.ready: bit $dd00               ; CLK in (bit 6): 0 = low - a byte ready
        bvs .ready
        txa
        pha
        ldx #4
.two:   lda busfree             ; an edge (DATA high): the next bit - the 1581 has it on CLK within ~9 of our cycles
        sta $dd00
        jsr bwait               ; (16 cycles from the edge to the read)
        lda $dd00               ; CLK in: 0 = low = a 1
        asl                     ; bit 6 to bit 7
        asl                     ; ... to the carry: 0 for a 1
        rol value
        lda busdata             ; an edge (DATA low): the next bit
        sta $dd00
        jsr bwait
        lda $dd00
        asl
        asl
        rol value
        dex
        bne .two
        lda busfree             ; the 9th edge (DATA high): got it
        sta $dd00
.free:  bit $dd00               ; until the 1581 lets CLK go
        bvc .free
        pla
        tax
        lda value
        eor #$ff                ; (the bits came in inverted)
bwait:  rts

busfree: .byte 0
busdata: .byte 0
value:   .byte 0
count:   .byte 0
mwaddr:  .word 0
golo:    .word 0

; ---- the code that runs in the 1581 (assembled for $0500, sent there by M-W) ----
drvcode:
        .logical DRIVE
DJOB    = $03                   ; buffer 1's job (the job queue: $02 + buffer)
DHDR    = $0d                   ; buffer 1's track, sector (the header table: $0b + 2 x buffer)
DBUF    = $0400                 ; buffer 1
DPORT   = $4001                 ; the 1581's serial port: bit 0 DATA in, 1 DATA out, 2 CLK in, 3 CLK out (in: 1 = low)
dinit:  lda #0                  ; (cop.s's variables are in buffer 0: the mode set here)
        sta dmode
dstart: lda dtrack
        beq dend
        sta DHDR
        lda dsector
        sta DHDR+1
        lda #$80                ; read
        jsr djob
        cmp #2
        bcs dend                ; a read error: nothing more (the C64 waits for ever - as a drive switched off)
        ldx #255                ; bytes in this sector: 254, or the last sector's own count
        lda DBUF
        sta dtrack
        bne .full
        ldx DBUF+1
.full:  lda DBUF+1
        sta dsector
        dex                     ; X = how many (from byte 2)
        txa
        ldy dmode               ; (a chunk kept here - cop.s LOAD: no counts)
        bne .nc
        jsr dsend               ; the count
.nc:    ldy #2
        bit dmode
        bvs dsave               ; cop.s SAVE: this sector is written, not read
.one:   jsr dlfsr               ; unscramble
        eor DBUF,y
        jsr dout
        iny
        dex
        bne .one
        beq dstart
; SAVE: the sector in DBUF (its link kept) filled with X bytes from the C64, scrambled, written
dsave:  txa                     ; ready (not 0)
        jsr dsend
.b:     jsr drecv
        sta DBUF,y
        jsr dlfsr
        eor DBUF,y
        sta DBUF,y
        iny
        dex
        bne .b
        lda #$90                ; write: into the 1581's track buffer ...
        jsr djob
        lda #$a2                ; ... and that onto the disk now (a write-protected disk: the error is this one's)
        jsr djob
        pha
        jsr dsend
        pla
        cmp #2
        bcc dstart
dend:
        lda #0
        sta dmode
        jsr dsend               ; the end (a chunk kept here: done)
        ; ---- then the drive serves the game for good: a request (track, sector, key) - that chain sent; or $FF and a
        ; command (cop.s: the drive as the game's second computer) ----
dserve: cli                     ; (the 1581's own interrupt runs while it waits: its motor, its timers)
        jsr drecv
        cmp #$ff
        bne .chain
        jmp dcmd
.chain: sta dtrack
        ldx #1
        jsr dwhere1
        jmp dstart

djob:   sta DJOB                ; a job of buffer 1's, done by the 1581's interrupt: A its result
        cli
.w:     lda DJOB
        bmi .w
        sei
        rts

; the scrambling's next byte (the same 16-bit Galois LFSR as the editor's D81Disk.Scramble)
dlfsr:  txa
        pha
        ldx #8
.l:     lsr dkey+1
        ror dkey
        bcc .n
        lda dkey+1
        eor #$b4
        sta dkey+1
.n:     dex
        bne .l
        pla
        tax
        lda dkey
        rts

; one byte to the C64 (the protocol above): wait for DATA low (the C64 ready), CLK low (a byte); each edge of DATA asks for the
; next bit - put on CLK at once (X holds it ready: ~17 of our cycles from the edge, ~9 of the C64's); the 9th edge (DATA high):
; CLK released. X and Y kept.
dsend:  sta dbyte
        txa
        pha
.i:     lda DPORT               ; until DATA is low (in bit 0 = 1)
        lsr
        bcc .i
        lda #$08                ; CLK low: a byte ready
        sta DPORT
        lda #4
        sta dsb
.b:     asl dbyte               ; the next bit (highest first): CLK low for a 1
        ldx #0
        bcc .h
        ldx #$08
.h:     lda DPORT               ; the edge: DATA high
        lsr
        bcs .h
        stx DPORT
        asl dbyte
        ldx #0
        bcc .l
        ldx #$08
.l:     lda DPORT               ; the edge: DATA low
        lsr
        bcc .l
        stx DPORT
        dec dsb
        bne .b
.e:     lda DPORT               ; the 9th edge: DATA high - the C64 has the byte
        lsr
        bcs .e
        lda #0                  ; CLK released
        sta DPORT
        pla
        tax
        rts

; one byte from the C64: it pulls CLK low (attention), we answer with DATA low; it lets CLK go, we let DATA go; then 8 bits,
; the highest first, each: the C64 sets DATA (low = 1), pulls CLK low, holds; we read DATA while CLK is low
drecv:  jsr dwait               ; until CLK is low (or the C64 chooses a drive: STACK.s)
        sei
        lda #$02                ; DATA low: seen
        sta DPORT
.b:     lda DPORT               ; until CLK is high again
        and #4
        bne .b
        lda #0
        sta DPORT
        txa
        pha
        ldx #8
.c:     lda DPORT               ; a bit: CLK low
        and #4
        beq .c
        lda DPORT               ; DATA in: 1 = low = a 1
        lsr
        rol dbyte
.d:     lda DPORT               ; until CLK is high
        and #4
        bne .d
        dex
        bne .c
        pla
        tax
        lda dbyte
        rts


dme:    .byte 8

        .include "cop.s"

dtrack:  .byte 0
dsector: .byte 0
dkey:    .word 0
dbyte    = $039D
        .endlogical
drvend:

; ---- the choosing between two 1581s, in the 1581's stack page ($0100-$014F: its stack never comes down that far) - sent after the rest ----
stkcode:
        .logical $0100
; the drive 8 starts here (M-E): ATN no longer the DOS's (its interrupt, the CIA's FLAG, off) - ATN chooses between two 1581s
dboot:  lda #$10
        sta $400d
        jmp DRIVE
; until CLK is low; ATN low with CLK free for ~2 ms (the kernal's own ATN always has CLK low within microseconds): the C64
; choosing - this one: serving again; the other: parked
dwait:  lda DPORT
        and #4
        bne .r
        bit DPORT
        bpl dwait
        jsr dcount
        bcc dwait
        pla
        pla
        pla
        pla
        jmp psel
.r:     rts
dcount: ldy #0
.c:     lda DPORT
        bpl .no
        and #4
        bne .no
        dey
        bne .c
        sec
        rts
.no:    clc
        rts
; drive 9 starts here (M-E): not chosen - the bus let alone (the hardware's ATN answer cancelled: ATNA follows ATN) till it is
dpark:  lda #$10
        sta $400d
        lda #0
        sta dmode
park:   cli
.l:     lda DPORT
        and #$80
        lsr
        lsr
        lsr
        eor #$10                ; (the 1581: ATNA must differ from the ATN it reads, or it holds DATA)
        sta DPORT
        cmp #$10
        beq .l
        jsr dcount
        bcc .l
psel:
.w:     lda DPORT               ; chosen: which one, after ATN is let go
        bmi .w
        lda #0
        sta DPORT
        jsr drecv
        cmp dme
        bne park
        jmp dserve
        .endlogical
stkend:
