; Sandcastle RPG Maker - MEGA65 Ultima 6 player: whom a command is about (the IIgs's cmds.s ReadWho / WhoRec) - the Avatar (its
; record AVREC: 64 bytes, its stats from GAME.DAT at +16, as combat.s's), or a map's character (64 bytes: x, y, sprite, flags,
; facing, talk, portrait, name, then the stats: C_HP +16, C_MAXHP +18 ... - combat.s). Party members come with the party.
C_FLAGS = 6
C_HP    = 16
C_MAXHP = 18
M_AVSTATS = 15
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
        bra readwhoz
; the same at TALKW + 2 (an EXT command's: after its sub-command)
readwho2:
        ldz #2
; JMAP, JIDX from TALKW + Z
readwhoz:
        phz
        jsr tword
        sta JMAP
        stx JMAP+1
        plz
        inz
        inz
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
.c:     ldx #3                  ; a member: its party record (PARTYT - P_MAP / P_IDX: +58, +60) - talk.s FindMember
.pm:    lda PARTYP,x
        sta WP,x
        dex
        bpl .pm
        ldx PARTYN
        beq .mc
.ml:    ldz #58
        lda [WP],z
        cmp JMAP
        bne .mn
        inz
        lda [WP],z
        cmp JMAP+1
        bne .mn
        ldz #60
        lda [WP],z
        cmp JIDX
        bne .mn
        inz
        lda [WP],z
        cmp JIDX+1
        bne .mn
        clc
        rts
.mn:    clc
        lda WP
        adc #64
        sta WP
        bcc .mx
        inc WP+1
.mx:    dex
        bne .ml
.mc:    lda JMAP+1              ; a map's character: its map's list (MAPTAB - m65maps.s)
        bne .no
        lda JMAP
        jsr maptable
        bcs .no
        lda JMAP
        jsr mtp
        ldy #MT_CC
        lda (STRT),y
        sta WCN
        iny
        lda (STRT),y
        sta WCN+1
        ldx #0
        ldy #MT_CP
.cp:    lda (STRT),y
        sta WCP,x
        iny
        inx
        cpx #4
        bne .cp
        lda JIDX+1
        cmp WCN+1
        bcc .in
        bne .no
        lda JIDX
        cmp WCN
        bcs .no
.in:    lda JIDX                ; its list + JIDX x 64
        sta T3
        lda JIDX+1
        sta T4
        ldx #6
.s:     asl T3
        rol T4
        dex
        bne .s
        clc
        lda WCP
        adc T3
        sta WP
        lda WCP+1
        adc T4
        sta WP+1
        lda WCP+2
        adc #0
        sta WP+2
        lda WCP+3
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


; ---- leveling (levels.s): the rules from GAME.DAT ----
C_NAME  = 14
C_STR   = 20
C_DEX   = 22
C_INT   = 24
C_LEVEL = 34
C_EXP   = 36

; LVLON .. LVLNEEDS (the "levelling" sub-part: on, hits a level, the most hits, how many levels, each one's step), RISEBY and
; STATCAP (the "levels" sub-part)
lvinit: lda #M_LEVELLING
        jsr part
        ldz #0
        ldx #0
.h:     lda [P32],z             ; 4 words, then up to 16 steps
        sta LVLON,x
        inz
        inx
        cpx #8
        bne .h
        lda LVLCOUNT
        cmp #17
        bcc .n
        lda #16
        sta LVLCOUNT
.n:     asl a
        clc
        adc #8
        sta T3
.s:     cpx T3
        beq .sd
        lda [P32],z
        sta LVLON,x             ; (LVLNEEDS follows LVLCOUNT)
        inz
        inx
        bra .s
.sd:    lda #M_START            ; the hour the game starts, the party's most (combat.s ParseAvatar)
        jsr part
        ldz #0
        lda [P32],z
        sta HOUR
        ldz #2
        lda [P32],z
        sta PARTYMAX
        lda #M_LEVELS
        jsr part
        ldz #0
        lda [P32],z
        sta RISEBY
        ldz #2
        lda [P32],z
        sta STATCAP
        rts

; WHONAME = WP's name ({1}): the Avatar's, or a character's (its name number, NAMES)
wpname: jsr wpisav
        bcc .c
        jsr avname
        bra .set
.c:     ldz #C_NAME
        lda [WP],z
        pha
        inz
        lda [WP],z
        tax
        pla
        ldy #1
        jsr strof
        lda TP32
        sta FP32
        lda TP32+1
        sta FP32+1
        lda TP32+2
        sta FP32+2
        lda TP32+3
        sta FP32+3
.set:   lda FP32
        sta WHONAME
        lda FP32+1
        sta WHONAME+1
        lda FP32+2
        sta WHONAME+2
        lda FP32+3
        sta WHONAME+3
        rts

WCN:    .word 0
WCP:    .fill 4
LVLON:  .word 0
LVLHITS: .word 0
LVLMOST: .word 0
LVLCOUNT: .word 0
LVLNEEDS: .fill 32
RISEBY: .byte 0
PARTYMAX: .byte 1
STATCAP: .byte 30
LVNAME: .byte 0, 0, 0, 0        ; the leveling event's who ({SAYF name 1})
RGNAME: .byte 0, 0, 0, 0        ; (SAYF name 2: a rest's / gain's who)
NOTN:   .byte 0                 ; the levels noticed: up to 32 records (WP's low 3 bytes) and their level
NOTP:   .fill 96
NOTLV:  .fill 32
