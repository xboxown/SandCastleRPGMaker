; Sandcastle RPG Maker - MEGA65 Ultima 6 player: overlay 14 - breaking things (the IIgs's break.s - Windows StrikeThing /
; BreakObject, Exult's reduce_health). A thing whose kind is in the breakables part (name, hit points, defense, destroyed
; sound, flags 1 container - 10 bytes each) takes blows: the striker's Strength / 3 - 1 + a roll of it, + 1; its defense
; takes 1 + a roll of it off ("No damage."); not breakable: "No effect.". At 0 hit points: gone (a container's things fall
; out where it stood), its By Destroy Item event, "{0} breaks apart.". The blows so far: BRHP - 16 things (number + 1,
; hit points left). b960. Kegs (overlay 37), windows and glass (overlay 37), Object Kits' bodies (overlay 46), the destroyed
; sound (b1046).
W_NOEFFECT = 113
W_NODAMAGE = 114
W_BREAKS   = 115
T_DESTROYED = 22
H_DESTROYED = 1
        jmp attackthing         ; +0 the Avatar's blow on the thing OBJREC (Attack - overlay 6)
        jmp xtatkobj            ; +3 EXT 2 ATKOBJ
        jmp keyon               ; +6 a key or lockpick (DROPREC) on the door / container DEFP (keys.s KeyOn)
        jmp xtpick              ; +9 EXT 4 PICK
        jmp xtpickv             ; +12 EXT 65 PICKV - the door a variable holds (its number)
        jmp breakquiet          ; +15 DROPREC struck by A (a blast - overlay 37): only if it breaks

breakquiet:
        sta BRQ
        ldx #3
.c:     lda DROPREC,x
        sta BRREC,x
        dex
        bpl .c
        jsr brrec
        ldz #6
        lda [FP32],z
        and #32+64
        bne .o
        inz
        lda [FP32],z
        and #1
        bne .o
        jsr brkind
        bcc .o
        lda BRQ
        jsr breakhit
.o:     rts
BRQ:    .byte 0

; ---- keys and lockpicks (keys.s): a key (flag 512) whose code (+10) fits the door's (+14) / container's (+10) locks or
; unlocks it ("Unlocked." / "Locked."; another: "The key doesn't fit."); a lockpick (1024) on a locked one: Dexterity against
; its difficulty (a door's +12, a chest's 10) - 50% at equal, 5% a point either way, 5..95% - "Unlocked.", or the pick
; breaks. Magically locked (2048): neither works.
W_UNLOCKED = 47
W_NOFIT    = 48
W_PICKBROKE = 49
H_PICKED = 5
H_KEY    = 6
keyon:  jsr lktarget
        ldz #7                  ; magically locked
        lda [FP32],z
        and #8
        lbne .np
        ldx #3
.k:     lda DROPREC,x
        sta Q32,x
        dex
        bpl .k
        lda RINGON              ; the keychain: whichever key on it fits (travel.s RingFits)
        beq .nr
        lda #0
        sta RINGON
        jsr lockcode
        ldx #0
.rl:    txa
        lsr a
        cmp RINGN
        bcs .rno
        lda RINGKEYS,x
        cmp T5
        bne .rn
        lda RINGKEYS+1,x
        cmp T6
        beq .fits
.rn:    inx
        inx
        bra .rl
.rno:   lda #103                ; It's not on the keyring.
        ldx #0
        jsr printsaid
        jmp promptline
.nr:    ldz #7
        lda [Q32],z
        and #2
        beq .pick
        jsr lockcode            ; a key: does it fit?
        ldz #10
        lda [Q32],z
        cmp T5
        bne .nofit
        inz
        lda [Q32],z
        cmp T6
        beq .fits
.nofit: lda #W_NOFIT
        ldx #0
        jsr printsaid
        lda #8                  ; Wrong key: one of the party says so (b1134 - overlay 62)
        sta OVA
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #62
        jsr ovcall
        jmp promptline
.fits:  ldz #6
        lda [FP32],z
        and #8
        beq .lock
        lda [FP32],z            ; locked -> unlocked
        and #$f7
        sta [FP32],z
        lda #H_KEY
        jsr lkhist
        lda #W_UNLOCKED
        ldx #0
        jsr printsaid
        jmp promptline
.lock:  lda [FP32],z            ; an open door can't be locked
        and #4+16
        cmp #4+16
        beq .np
        lda [FP32],z
        ora #8
        sta [FP32],z
        lda #14                 ; Locked.
        ldx #0
        jsr printsaid
        jmp promptline
.np:    lda #9
        ldx #0
        jsr format
        jmp promptline
.pick:  ldz #6                  ; a lockpick: only on a locked one
        lda [FP32],z
        and #8
        beq .np
        lda AVREC+C_DEX
        jsr pickroll            ; (carry clear: it worked)
        bcs .broke
        jsr lkopen
        jmp promptline
.broke: jsr pickgone
        jmp promptline
; FP32 = the target (DEFP)
lktarget:
        ldx #3
.c:     lda DEFP,x
        sta FP32,x
        dex
        bpl .c
        rts
; T5, T6 = the key code that fits FP32 (a door's +14, a container's +10)
lockcode:
        ldz #6
        lda [FP32],z
        and #4
        beq .c
        ldz #14
        bra .g
.c:     ldz #10
        lda [FP32],z
        sta T5
        inz
        lda [FP32],z
        sta T6
        cmp #$ff                ; (b1102: a container's own picking may sit in bits 10-14 - the key is the low 10 bits)
        beq .o
        and #$03
        sta T6
.o:     rts
.g:     lda [FP32],z
        sta T5
        inz
        lda [FP32],z
        sta T6
        rts
; carry set: Dexterity A beats FP32's lock (50% + 5% a point over its difficulty, 5..95%)
pickroll:
        sta T5
        ldz #6                  ; its difficulty: a door's +12, a chest's 10
        lda [FP32],z
        and #4
        beq .ch
        ldz #12
        lda [FP32],z
        bra .df
.ch:    ldz #11                 ; a chest's own (b1102: bits 10-14 = level + 1; difficulty level x 2; level 0 - can't: the hardest, 5%), else 10
        lda [FP32],z
        cmp #$ff
        beq .c10
        lsr a
        lsr a
        and #$1f
        beq .c10
        sec
        sbc #1
        bne .cl
        lda #255
        bra .df
.cl:    asl a
        bra .df
.c10:   lda #10
.df:    sta T6
        sec
        lda T5
        sbc T6
        bcc .less
        cmp #10
        bcc .m
        lda #9
.m:     sta T5                  ; 50 + 5 x it
        asl a
        asl a
        clc
        adc T5
        clc
        adc #50
        bra .ch2
.less:  eor #$ff
        clc
        adc #1
        cmp #10
        bcc .m2
        lda #9
.m2:    sta T5
        asl a
        asl a
        clc
        adc T5
        sta T5
        sec
        lda #50
        sbc T5
.ch2:   sta PKCH
        lda #99                 ; 0..99 below it
        jsr roll0
        cmp PKCH
        rts                     ; (carry clear: below - it worked)
; A = a random number 0..A
roll0:  sta EXC
        lda #0
        sta EXA
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        rts
; FP32 unlocked: "Unlocked." (Picklocked)
lkopen: ldz #6
        lda [FP32],z
        and #$f7
        sta [FP32],z
        lda #H_PICKED
        jsr lkhist
        lda #W_UNLOCKED
        ldx #0
        jmp printsaid
; the pick (Q32) is gone: "the pick broke"
pickgone:
        ldz #6
        lda [Q32],z
        ora #32
        sta [Q32],z
        lda #<(OV+6)            ; the grid again (overlay 8)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #8
        jsr ovcall
        lda #W_PICKBROKE
        ldx #0
        jsr printsaid
        lda #9                  ; Lockpick broke: the Avatar says so (b1134 - overlay 62)
        sta OVA
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #62
        jsr ovcall
        rts
; history A for the thing FP32 (its name)
lkhist: sta HSK
        ldz #8
        lda [FP32],z
        sta HSA
        inz
        lda [FP32],z
        sta HSA+1
        lda #0
        sta HSB
        sta HSB+1
        jmp histrec

; EXT 4 PICK who x y (10 bytes; ext.s XtPick): Picklock Door - the door at x, y, then the one's lockpicks one after another
; (a try every 1.5 seconds; each that fails breaks) till it is unlocked; none left, or magically locked: given up.
; (Walking up to it first - overlay 19, b1040.)
; EXT 65 PICKV who thingvar (8 bytes): the same, the door being the thing whose number the variable holds
xtpickv:
        lda #8
        sta PKLEN
        ldz #6
        jsr tword
        sta T3
        stx T4
        jsr getvar
        lda EXA+1
        bmi .no
        cmp OBJN+1
        bcc .in
        bne .no
        lda EXA
        cmp OBJN
        bcs .no
.in:    lda EXA                 ; its place: OBJS + n x 16
        sta T3
        lda EXA+1
        sta T4
        ldx #4
.m:     asl T3
        rol T4
        dex
        bne .m
        clc
        lda OBJS
        adc T3
        sta Q32
        lda OBJS+1
        adc T4
        sta Q32+1
        lda OBJS+2
        adc #0
        sta Q32+2
        lda OBJS+3
        sta Q32+3
        ldz #0
        lda [Q32],z
        sta BRX
        ldz #2
        lda [Q32],z
        sta BRY
        jmp pkgo
.no:    lda #8
        jsr tpcadd
        jmp runtalk
xtpick: lda #10
        sta PKLEN
        ldz #6
        lda [TALKW],z
        sta BRX
        ldz #8
        lda [TALKW],z
        sta BRY
pkgo:   jsr readwho2
        jsr whorec
        lbcs .done
        ldx #3
.w:     lda WP,x
        sta BRWHO,x
        dex
        bpl .w
        lda BRX
        sta NX
        lda BRY
        sta NY
        lda #<(OV+3)            ; up to it first (overlay 19 - acts.s AcBeside)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #19
        jsr ovcall
        ldx #3
.w3:    lda BRWHO,x
        sta WP,x
        dex
        bpl .w3
        ldz #6                  ; the owner code (carried by them)
        lda JMAP
        and JMAP+1
        cmp #$ff
        bne .ch
        lda #$ff
        sta PKOWN
        sta PKOWN+1
        bra .door
.ch:    lda JMAP
        lsr a
        lsr a
        ora #$80
        sta PKOWN+1
        lda JMAP
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        ora JIDX
        sta PKOWN
.door:  lda #0                  ; (worked only if it is unlocked)
        sta LASTOK
.try:   jsr pkdoor
        bcc .done
        ldz #6                  ; unlocked already / magically locked
        lda [FP32],z
        and #8
        beq .done
        inz
        lda [FP32],z
        and #8
        bne .done
        jsr pkpick              ; a lockpick of theirs
        bcc .done
        ldx #3
.w2:    lda BRWHO,x
        sta WP,x
        dex
        bpl .w2
        ldz #C_DEX
        lda [WP],z
        jsr pickroll
        bcs .broke
        jsr lkopen
        lda #1
        sta LASTOK
        bra .done
.broke: jsr pickgone
        jsr drawview
        lda #90
        sta BRW
.t:     jsr tick
        dec BRW
        bne .t
        bra .try
.done:  jsr drawview
        lda PKLEN
        jsr tpcadd
        jmp runtalk
PKLEN:  .byte 10
; carry set: FP32 = the door at BRX, BRY on this map
pkdoor: jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #4+32+64
        cmp #4
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp BRX
        bne .n
        ldz #2
        lda [Q32],z
        cmp BRY
        bne .n
        ldx #3
.k:     lda Q32,x
        sta FP32,x
        dex
        bpl .k
        sec
        rts
.n:     jsr objs1
        bra .l
.no:    clc
        rts
; carry set: Q32 = a lockpick PKOWN carries (FP32 kept)
pkpick: jsr objs0
.l:     lda CNT
        ora CNT+1
        beq .no
        ldz #6
        lda [Q32],z
        and #32+64
        cmp #64
        bne .n
        inz
        lda [Q32],z
        and #4
        beq .n
        ldz #14
        lda [Q32],z
        cmp PKOWN
        bne .n
        inz
        lda [Q32],z
        cmp PKOWN+1
        bne .n
        sec
        rts
.n:     jsr objs1
        bra .l
.no:    clc
        rts
objs0:  ldx #3
.p:     lda OBJS,x
        sta Q32,x
        dex
        bpl .p
        lda OBJN
        sta CNT
        lda OBJN+1
        sta CNT+1
        rts
objs1:  clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .d
        dec CNT+1
.d:     dec CNT
        rts
PKCH:   .byte 0
PKOWN:  .word 0

; the Avatar's blow on the thing DROPREC (the core's: overlay 6's OBJREC - the thing within reach)
attackthing:
        ldx #3
.c:     lda DROPREC,x
        sta BRREC,x
        dex
        bpl .c
        lda AVREC+C_STR
        jsr blowof
        jsr breakhit
        jsr drawview
        jmp promptline

; EXT 2 ATKOBJ who x y name (11 bytes): Attack Object - blows (half a second apart) on the thing of that name at x, y till
; it breaks; two minutes of blows and it still stands: given up. Walked up to it first (overlay 19, b1040).
xtatkobj:
        jsr readwho2
        jsr whorec
        bcs .done
        ldx #3
.w:     lda WP,x
        sta BRWHO,x
        dex
        bpl .w
        ldz #6
        lda [TALKW],z
        sta BRX
        ldz #8
        lda [TALKW],z
        sta BRY
        ldz #10
        jsr tword
        sta BRT
        stx BRT+1
        lda #120
        sta BRLEFT
        lda BRX
        sta NX
        lda BRY
        sta NY
        lda #<(OV+3)            ; up to it first (overlay 19 - acts.s AcBeside)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #19
        jsr ovcall
.blow:  jsr brfind              ; still there?
        bcc .done
        ldx #3
.w2:    lda BRWHO,x
        sta WP,x
        dex
        bpl .w2
        ldz #C_STR
        lda [WP],z
        jsr blowof
        jsr breakhit
        bcs .done
        jsr drawview
        lda #30                 ; half a second
        sta BRW
.t:     jsr tick
        dec BRW
        bne .t
        dec BRLEFT
        bne .blow
.done:  jsr drawview
        lda #11
        jsr tpcadd
        jmp runtalk
; carry set: BRREC = the thing named BRT at BRX, BRY on this map (not gone, carried or inside)
brfind: ldx #3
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
        beq .no
        ldz #6
        lda [Q32],z
        and #32+64
        bne .n
        inz
        lda [Q32],z
        and #$f1
        cmp CURBITS
        bne .n
        ldz #0
        lda [Q32],z
        cmp BRX
        bne .n
        ldz #2
        lda [Q32],z
        cmp BRY
        bne .n
        ldz #8
        lda [Q32],z
        cmp BRT
        bne .n
        inz
        lda [Q32],z
        cmp BRT+1
        bne .n
        ldx #3
.k:     lda Q32,x
        sta BRREC,x
        dex
        bpl .k
        sec
        rts
.n:     clc
        lda Q32
        adc #16
        sta Q32
        bcc .c
        inc Q32+1
        bne .c
        inc Q32+2
.c:     lda CNT
        bne .d
        dec CNT+1
.d:     dec CNT
        bra .l
.no:    clc
        rts

; A = the striker's Strength: the blow's damage (Strength / 3 > 0: 1 + a roll of it; + 1)
blowof: ldx #0
.d:     cmp #3
        bcc .r
        sbc #3
        inx
        bra .d
.r:     txa
        beq .z
        jsr roll1
.z:     clc
        adc #1
        rts
; A = a random number 1..A
roll1:  sta EXC
        lda #1
        sta EXA
        lda #0
        sta EXA+1
        sta EXC+1
        jsr rand1
        lda EXA
        rts

; a blow of A at BRREC: what happens written; carry set - it broke
breakhit:
        sta BRDMG
        lda KITN                ; a piece of an Object Kit: a blow on the body (overlay 46 - kit.s KitBreakRedirect / After)
        beq breakhit0
        ldx #3
.kq:    lda BRREC,x
        sta DROPREC,x
        dex
        bpl .kq
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #46
        jsr ovcall
        ldx #3
.kr:    lda DROPREC,x
        sta BRREC,x
        dex
        bpl .kr
        lda BRDMG
        jsr breakhit1
        php
        lda #<(OV+9)
        sta OVTGT
        lda #>(OV+9)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #46
        jsr ovcall
        plp
        rts
breakhit0:
        lda BRDMG
breakhit1:
        sta BRDMG
        jsr brrec               ; a powder keg struck: it goes off, if set so (overlay 37)
        ldx #3
.kq:    lda FP32,x
        sta DROPREC,x
        dex
        bpl .kq
        lda #<(OV+6)
        sta OVTGT
        lda #>(OV+6)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #37
        jsr ovcall
        bcc .nk
        clc
        rts
.nk:    jsr brrec
        ldz #6                  ; gone, carried, inside: no effect
        lda [FP32],z
        and #32+64
        bne .noeff
        inz
        lda [FP32],z
        and #1
        bne .noeff
        jsr brkind
        bcs .k
.noeff: lda #W_NOEFFECT
        bra .say
.k:     ldz #4                  ; its defense: 1 + a roll of it off
        lda [P32],z
        beq .d
        jsr roll1
        sta T5
        sec
        lda BRDMG
        sbc T5
        bcs .ds
        lda #0
.ds:    sta BRDMG
.d:     lda BRDMG
        bne .hit
        lda #W_NODAMAGE
.say:   pha
        jsr brname
        pla
        ldx #0
        jsr format
        clc
        rts
.hit:   jsr brindex             ; its hit points so far
        jsr brslot
        sec
        lda BRHP+2,x
        sbc BRDMG
        sta T5
        lda BRHP+3,x
        sbc #0
        bcc .broke
        bne .left
        lda T5
        beq .broke
.left:  lda T5
        sta BRHP+2,x
        lda #0
        sta BRHP+3,x
        clc
        rts
.broke: lda #0                  ; its place free again
        sta BRHP,x
        sta BRHP+1,x
        jsr brrec               ; its destroyed sound (b1046: overlay 24)
        jsr brkind
        ldz #6
        lda [P32],z
        sta SREQ
        inz
        lda [P32],z
        sta SREQ+1
        and SREQ
        cmp #$ff
        beq .nsd
        lda #0
        sta SREQL
        lda #<(OV+18)
        sta OVTGT
        lda #>(OV+18)
        sta OVTGT+1
        lda #24
        jsr ovcall
.nsd:
        jsr brrec               ; Destroyed object (hist.s)
        ldz #8
        lda [FP32],z
        sta HSA
        inz
        lda [FP32],z
        sta HSA+1
        lda #0
        sta HSB
        sta HSB+1
        lda #H_DESTROYED
        sta HSK
        jsr histrec
        jsr brrec               ; its own By Destroy Item event
        ldx #3
.oe:    lda FP32,x
        sta OEOBJ,x
        dex
        bpl .oe
        ldz #8
        lda [FP32],z
        sta OENAME
        inz
        lda [FP32],z
        sta OENAME+1
        lda #T_DESTROYED
        jsr objevqueue
        jsr brrec               ; (it runs once the command is over - the core's loop: b1052)
        ldz #0                  ; where it stood
        lda [FP32],z
        sta BRX
        ldz #2
        lda [FP32],z
        sta BRY
        ldx #3                  ; a window that stays broken, glass that leaves its shards (overlay 37)
.wb:    lda FP32,x
        sta DROPREC,x
        dex
        bpl .wb
        lda #<(OV+3)
        sta OVTGT
        lda #>(OV+3)
        sta OVTGT+1
        lda #0
        sta OVA
        lda #37
        jsr ovcall
        bcs .said
        jsr brrec
        ldz #6                  ; gone
        lda [FP32],z
        ora #32
        sta [FP32],z
        jsr brkind              ; a container: its things fall out
        ldz #8
        lda [P32],z
        and #1
        beq .said
        jsr brspill
.said:  jsr brname
        lda #W_BREAKS
        ldx #0
        jsr format
        jsr drawview
        sec
        rts
; FP32 = BRREC
brrec:  ldx #3
.c:     lda BRREC,x
        sta FP32,x
        dex
        bpl .c
        rts
; FMTNAME = the struck thing's name
brname: jsr brrec
        ldz #8
        lda [FP32],z
        pha
        inz
        lda [FP32],z
        tax
        pla
        ldy #1
        jsr strof
        ldx #3
.c:     lda TP32,x
        sta FMTNAME,x
        dex
        bpl .c
        rts
; carry set: P32 = BRREC's kind in the breakables part (by its name)
brkind: jsr brrec               ; (its name kept apart: part uses T3 - T5)
        ldz #8
        lda [FP32],z
        sta BKN
        inz
        lda [FP32],z
        sta BKN+1
        lda #M_BREAKABLES
        jsr part
        ldz #0
        lda [P32],z
        cmp #33
        bcc .n
        lda #32
.n:     sta T5
        clc
        lda P32
        adc #2
        sta P32
        bcc .l
        inc P32+1
        bne .l
        inc P32+2
.l:     lda T5
        beq .no
        ldz #0
        lda [P32],z
        cmp BKN
        bne .nx
        inz
        lda [P32],z
        cmp BKN+1
        bne .nx
        sec
        rts
.nx:    clc
        lda P32
        adc #10
        sta P32
        bcc .c
        inc P32+1
        bne .c
        inc P32+2
.c:     dec T5
        bra .l
.no:    clc
        rts
; BRIDX = BRREC's number
brindex:
        sec
        lda BRREC
        sbc OBJS
        sta BRIDX
        lda BRREC+1
        sbc OBJS+1
        sta BRIDX+1
        ldx #4
.dv:    lsr BRIDX+1
        ror BRIDX
        dex
        bne .dv
        rts
; X = BRIDX's place in BRHP (a new one: full hit points - P32's kind - if none; kept as the number + 1, 0 free)
brslot: clc
        lda BRIDX
        adc #1
        sta BRT
        lda BRIDX+1
        adc #0
        sta BRT+1
        ldx #0
.l:     lda BRHP,x
        cmp BRT
        bne .n
        lda BRHP+1,x
        cmp BRT+1
        beq .y
.n:     inx
        inx
        inx
        inx
        cpx #64
        bcc .l
        ldx #0                  ; a free place (else the first)
.f:     lda BRHP,x
        ora BRHP+1,x
        beq .new
        inx
        inx
        inx
        inx
        cpx #64
        bcc .f
        ldx #0
.new:   lda BRT
        sta BRHP,x
        lda BRT+1
        sta BRHP+1,x
        ldz #2
        lda [P32],z
        sta BRHP+2,x
        inz
        lda [P32],z
        sta BRHP+3,x
.y:     rts
; a broken container's things fall out where it stood
brspill:
        ldx #3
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
        beq .d
        ldz #6
        lda [Q32],z
        and #32
        bne .n
        inz
        lda [Q32],z
        and #1
        beq .n
        ldz #14
        lda [Q32],z
        cmp BRIDX
        bne .n
        inz
        lda [Q32],z
        cmp BRIDX+1
        bne .n
        ldz #7                  ; out, on this map, where it stood
        lda [Q32],z
        and #$0e
        ora CURBITS
        sta [Q32],z
        ldz #0
        lda BRX
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        inz
        lda BRY
        sta [Q32],z
        inz
        lda #0
        sta [Q32],z
        ldz #14
        lda #$ff
        sta [Q32],z
        inz
        sta [Q32],z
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
.d:     rts
BKN:    .word 0
BRREC:  .fill 4
BRWHO:  .fill 4
BRX:    .byte 0
BRY:    .byte 0
BRT:    .word 0
BRDMG:  .byte 0
BRIDX:  .word 0
BRLEFT: .byte 0
BRW:    .byte 0
BRHP:   .fill 64
