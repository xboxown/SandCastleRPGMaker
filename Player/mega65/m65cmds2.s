; Sandcastle RPG Maker - MEGA65 Ultima 6 player: Show / Erase Picture, the game's end / quit / save / load, gold (the IIgs's cmds.s,
; read.s, money.s). b919: PIC, ERASE, GAME (over, quit, saving allowed - save / load / the title with their ports), PAY, SELL,
; PAYV, EXT 51 PURSE.
GOLD   = 16+46                  ; AVREC: the gold (stat word 23 - read.s)

; the commands' variables (overlay 0 uses them; they outlive it)
GOP:    .byte 0
GVAL:   .word 0
GWORD:  .byte 0
DGX:     .byte 0
DGY:     .byte 0
DAY:    .word 0
JMAP:   .word 0
JIDX:   .word 0
GV16:   .word 0
GKILL:  .byte 0
AVDEAD: .byte 0
AVREC:  .fill 64
PAYPURSE: .byte 0
PURSE:  .fill 16
SAVEOFF: .byte 0
