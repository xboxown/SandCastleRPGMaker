; Sandcastle RPG Maker - MEGA65 Ultima 6 player: whom a command is about (the IIgs's cmds.s ReadWho / WhoRec) - the Avatar (its
; record AVREC: 64 bytes, its stats from GAME.DAT at +16, as combat.s's), or a map's character (64 bytes: x, y, sprite, flags,
; facing, talk, portrait, name, then the stats: C_HP +16, C_MAXHP +18 ... - combat.s). Party members come with the party.
C_FLAGS = 6
C_HP    = 16
C_MAXHP = 18
M_AVSTATS = 60
WP     = $c4                    ; the record ([WP],z)
W_PRESSKEY = 37                 ; GAME.DAT's word: press a key (the Avatar dead)

; the Avatar's record: its stats from GAME.DAT (48 bytes at +16)
avinit: lda #M_AVSTATS
        jsr part
        ldz #0
.c:     lda [P32],z
        pha
        tza
        tax
        pla
        sta AVREC+16,x
        inz
        cpz #48
        bne .c
        rts

; ReadWho: JMAP, JIDX from TALKW + 1 (u16 map, u16 place in its list; $FFFF $FFFF the Avatar)
readwho:
        ldz #1
        jsr tword
        sta JMAP
        stx JMAP+1
        ldz #3
        jsr tword
        sta JIDX
        stx JIDX+1
        rts

; WP = the record (carry clear), or carry set: none (another map's not loaded yet / no such character)
whorec: lda JMAP
        and JMAP+1
        cmp #$ff
        bne .c
        lda #<AVREC             ; the Avatar: where it stands, its record in bank 0
        sta WP
        lda #>AVREC
        sta WP+1
        lda #0
        sta WP+2
        sta WP+3
        lda PX
        sta AVREC
        lda PY
        sta AVREC+2
        clc
        rts
.c:     lda JMAP                ; a map's character: map 0 for now (the maps' port: the others)
        ora JMAP+1
        bne .no
        lda JIDX+1
        cmp CHRN+1
        bcc .in
        bne .no
        lda JIDX
        cmp CHRN
        bcs .no
.in:    lda JIDX                ; CHRS + JIDX x 64
        sta T3
        lda JIDX+1
        sta T4
        ldx #6
.s:     asl T3
        rol T4
        dex
        bne .s
        clc
        lda CHRS
        adc T3
        sta WP
        lda CHRS+1
        adc T4
        sta WP+1
        lda CHRS+2
        adc #0
        sta WP+2
        lda CHRS+3
        sta WP+3
        clc
        rts
.no:    sec
        rts
; carry set: WP is the Avatar
wpisav: lda WP+2
        ora WP+3
        bne .n
        lda WP+1
        cmp #>AVREC
        bne .n
        lda WP
        cmp #<AVREC
        bne .n
        sec
        rts
.n:     clc
        rts

; HP who, u8 op (0 add 1 subtract 2 set), i16 amount, u8 can kill
t_hp:   jsr readwho
        ldz #5
        lda [TALKW],z
        sta GOP
        ldz #6
        jsr tword
        sta GV16
        stx GV16+1
        ldz #8
        lda [TALKW],z
        sta GKILL
        jsr whorec
        bcs .skip
        lda #C_HP
        jsr apply               ; EXA = the new value (signed)
        lda EXA+1
        bmi .low
        ora EXA
        bne .clamp
.low:   lda GKILL               ; 0 or below: dead only if it may kill, else 1
        bne .dead
        lda #1
        sta EXA
        lda #0
        sta EXA+1
.clamp: ldz #C_MAXHP+1          ; at most its maximum
        lda [WP],z
        cmp EXA+1
        bcc .max
        bne .set
        dez
        lda [WP],z
        cmp EXA
        bcs .set
.max:   ldz #C_MAXHP
        lda [WP],z
        sta EXA
        inz
        lda [WP],z
        sta EXA+1
.set:   ldz #C_HP
        lda EXA
        sta [WP],z
        inz
        lda EXA+1
        sta [WP],z
.skip:  lda #9
        jsr tpcadd
        jmp runtalk
.dead:  ldz #C_HP
        lda #0
        sta [WP],z
        inz
        sta [WP],z
        jsr killwp
        lda MODE                ; the Avatar dead: the code is over
        cmp #7
        bne .skip
        rts

; EXA = WP's word at A by GOP (0 add, 1 subtract, 2 set) and GV16
apply:  taz
        lda GOP
        cmp #2
        beq .set
        cmp #1
        beq .sub
        clc
        lda [WP],z
        adc GV16
        sta EXA
        inz
        lda [WP],z
        adc GV16+1
        sta EXA+1
        rts
.sub:   sec
        lda [WP],z
        sbc GV16
        sta EXA
        inz
        lda [WP],z
        sbc GV16+1
        sta EXA+1
        rts
.set:   lda GV16
        sta EXA
        lda GV16+1
        sta EXA+1
        rts

; STAT who, u8 the stat's word (0 hit points ... 10 experience), u8 op, i16 value (never below 0)
t_stat: jsr readwho
        ldz #5
        lda [TALKW],z
        sta GWORD
        ldz #6
        lda [TALKW],z
        sta GOP
        ldz #7
        jsr tword
        sta GV16
        stx GV16+1
        jsr whorec
        bcs .skip
        lda GWORD               ; (word 20: a combat mode - with the party)
        cmp #20
        beq .skip
        asl a
        clc
        adc #16
        sta T3
        jsr apply
        lda EXA+1
        bpl .ok
        lda #0
        sta EXA
        sta EXA+1
.ok:    ldz T3
        lda EXA
        sta [WP],z
        inz
        lda EXA+1
        sta [WP],z
.skip:  lda #9
        jsr tpcadd
        jmp runtalk

; KILL who
t_kill: jsr readwho
        jsr whorec
        bcs .skip
        jsr killwp
        lda MODE
        cmp #7
        bne .skip
        rts
.skip:  lda #5
        jsr tpcadd
        jmp runtalk

; WP dies: a character - dead (flags 4), off the map; the Avatar - "press a key", the game over (MODE 7)
killwp: jsr wpisav
        bcc .other
        lda #0
        sta AVREC+C_HP
        sta AVREC+C_HP+1
        lda #1
        sta AVDEAD
        jsr newline
        lda #W_PRESSKEY
        jsr printsaid
        lda #0
        sta EVRUN
        sta QN
        lda #7
        sta MODE
        rts
.other: ldz #C_FLAGS
        lda [WP],z
        ora #4
        sta [WP],z
        jmp drawview

; PLACE who, u8 1 place / 0 remove, u16 x, u16 y: a map's character put at x, y or taken off its map
t_place:
        jsr readwho
        ldz #5
        lda [TALKW],z
        sta GOP
        ldz #6
        jsr tword
        sta GVAL
        ldz #8
        jsr tword
        sta GVAL+1
        jsr whorec
        bcs .skip
        jsr wpisav
        bcs .skip
        lda GOP
        bne .put
        ldz #C_FLAGS            ; removed: gone
        lda [WP],z
        ora #4+8
        sta [WP],z
        jmp .drawn
.put:   ldz #C_FLAGS
        lda [WP],z
        and #$f3
        sta [WP],z
        ldz #0
        lda GVAL
        sta [WP],z
        inz
        lda #0
        sta [WP],z
        ldz #2
        lda GVAL+1
        sta [WP],z
        inz
        lda #0
        sta [WP],z
.drawn: jsr drawview
.skip:  lda #10
        jsr tpcadd
        jmp runtalk

JMAP:   .word 0
JIDX:   .word 0
GV16:   .word 0
GKILL:  .byte 0
AVDEAD: .byte 0
AVREC:  .fill 64
