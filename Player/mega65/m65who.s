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
