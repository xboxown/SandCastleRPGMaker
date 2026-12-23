; Sandcastle RPG Maker - MEGA65 Ultima 6 player, overlay 32 (the third room - b999): Play Animation Scene (the IIgs's anim.s -
; U6GameWindow.AnimScene.cs): a cutscene of pictures - the editor's scenes after GAME.DAT (their place at INFO + 1144): each
; frame's changed bytes copied onto the screen (DMA, runs in the framebuffer's order), its sound played, shown for its ticks
; (60ths); a key skips it (if so). Then the screen again (the HUD and the view).
        jmp xtanim              ; +0 EXT 54 ANIM file area skip (6 bytes)
AN32  = $b0                     ; (the scene: far)

xtanim: ldz #2
        jsr tword
        sta ANN
        stx ANN+1
        ldz #5
        lda [TALKW],z
        sta ANSKIP
        lda #<(INFO+1144)       ; the scenes' place (0: none)
        sta AN32
        lda #>(INFO+1144)
        sta AN32+1
        lda #((INFO >> 16) & 255)
        sta AN32+2
        lda #(INFO >> 24)
        sta AN32+3
        ldz #0
        ldx #0
.b:     lda [AN32],z
        sta ANBASE,x
        inz
        inx
        cpx #4
        bne .b
        lda ANBASE
        ora ANBASE+1
        ora ANBASE+2
        ora ANBASE+3
        bne .some
        jmp .nof
.some:  ldx #3
.c:     lda ANBASE,x
        sta AN32,x
        dex
        bpl .c
        lda ANN                 ; file n (1 on): past the count?
        ora ANN+1
        bne .n1
        jmp .nof
.n1:    ldz #0
        lda [AN32],z
        sta T3
        inz
        lda [AN32],z
        sta T4
        lda ANN+1
        cmp T4
        bne .n2
        lda ANN
        cmp T3
.n2:    beq .ok
        bcc .ok
        jmp .nof
.ok:    sec                     ; its offset: 2 + (n - 1) x 4
        lda ANN
        sbc #1
        sta T3
        lda ANN+1
        sbc #0
        sta T4
        asl T3
        rol T4
        asl T3
        rol T4
        clc
        lda T3
        adc #2
        sta T3
        bcc .o1
        inc T4
.o1:    clc
        lda AN32
        adc T3
        sta AN32
        lda AN32+1
        adc T4
        sta AN32+1
        bcc .o2
        inc AN32+2
.o2:    ldz #0                  ; the scene: base + its offset
        ldx #0
.of:    lda [AN32],z
        sta T5,x                ; (T5 T6 T7: its offset's three bytes - then added)
        inz
        inx
        cpx #3
        bne .of
        clc
        lda ANBASE
        adc T5
        sta AN32
        lda ANBASE+1
        adc T6
        sta AN32+1
        lda ANBASE+2
        adc T7
        sta AN32+2
        lda ANBASE+3
        sta AN32+3
        jsr anword
        sta ANFRAMES
        stx ANFRAMES+1
.frame: lda ANFRAMES
        ora ANFRAMES+1
        bne .f1
        jmp .end
.f1:    jsr anword
        sta ANTICKS
        stx ANTICKS+1
        jsr anword
        sta ANSND
        stx ANSND+1
        jsr anword
        sta ANRUNS
        stx ANRUNS+1
.run:   lda ANRUNS
        ora ANRUNS+1
        beq .shown
        jsr anword
        sta DDST                ; the screen's place
        stx DDST+1
        jsr anword
        sta DCNT
        stx DCNT+1
        lda #(FB >> 16)
        sta DDST+2
        lda #0
        sta DMBD
        lda AN32                ; the bytes: from here (attic: its megabyte, the bank's low 4 bits)
        sta DSRC
        lda AN32+1
        sta DSRC+1
        lda AN32+2
        and #$0f
        sta DSRC+2
        lda AN32+3              ; (megabyte: $08 x 16 + the bank's high 4 bits)
        asl a
        asl a
        asl a
        asl a
        sta T3
        lda AN32+2
        lsr a
        lsr a
        lsr a
        lsr a
        ora T3
        sta DMBS
        lda #0
        sta DCMD
        lda #6
        sta DTRANS
        lda DCNT
        ora DCNT+1
        beq .z
        jsr dmago
.z:     clc                     ; past them
        lda AN32
        adc DCNT
        sta AN32
        lda AN32+1
        adc DCNT+1
        sta AN32+1
        bcc .r1
        inc AN32+2
.r1:    lda ANRUNS
        bne .r2
        dec ANRUNS+1
.r2:    dec ANRUNS
        jmp .run
.shown: lda ANSND+1             ; its sound (overlay 24)
        cmp #$ff
        beq .w0
        lda ANSND
        sta SREQ
        lda ANSND+1
        sta SREQ+1
        lda #0
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #24
        jsr ovcall
.w0:    lda ANTICKS             ; its time: ticks x 5 / 6 frames (the MEGA65's 50 a second)
        sta T3
        lda ANTICKS+1
        sta T4
        ldx #0
.dv:    lda T4                  ; (/ 6: subtract)
        bne .sub
        lda T3
        cmp #6
        bcc .dd
.sub:   sec
        lda T3
        sbc #6
        sta T3
        lda T4
        sbc #0
        sta T4
        inx
        bne .dv
.dd:    stx T5                  ; frames = ticks - ticks / 6
        sec
        lda ANTICKS
        sbc T5
        sta ANW
        lda ANTICKS+1
        sbc #0
        sta ANW+1
.wait:  lda ANSKIP              ; a key: skipped
        beq .t
        lda $d610
        beq .t
        sta $d610
        jmp .end
.t:     lda ANW
        ora ANW+1
        beq .next
        jsr tick
        lda ANW
        bne .t1
        dec ANW+1
.t1:    dec ANW
        jmp .wait
.next:  lda ANFRAMES
        bne .n3
        dec ANFRAMES+1
.n3:    dec ANFRAMES
        jmp .frame
.end:   lda SCENEON             ; the screen again (a scene up: it waits - with the scene's redraw)
        bne .out
        jsr hudall
        jsr drawview
        bra .out
.nof:   lda #0                  ; no such scene: failed
        sta LASTOK
.out:   lda #6
        jsr tpcadd
        jmp runtalk

; A / X = the word at AN32; AN32 on past it
anword: ldz #0
        lda [AN32],z
        pha
        inz
        lda [AN32],z
        tax
        clc
        lda AN32
        adc #2
        sta AN32
        bcc .o
        inc AN32+1
        bne .o
        inc AN32+2
.o:     pla
        rts

ANN:    .word 0
ANSKIP: .byte 0
ANBASE: .fill 4
ANFRAMES: .word 0
ANTICKS: .word 0
ANSND:  .word 0
ANRUNS: .word 0
ANW:    .word 0
