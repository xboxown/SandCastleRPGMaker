; the texts' equates (overlays 4 and 5)
SLOT   = 48
TEMPS  = 16
FIRSTKEEP = 17
SLOTS  = 96
TA32   = $e4                    ; slot A's letters ([TA32],z - L32's place: no drawing here)
TB32   = $ec                    ; slot B's (S32's place)
CV32   = $e8                    ; a cell's value ([CV32],z - Q32's place: no things counted here)
CT32   = $e0                    ; its kind ([CT32],z - P32's place: no GAME.DAT parts here)
CELLV  = $53800                 ; the cells (bank 5): 2048 x 2 - arrays 16 x 64 (cell = array x 64 + i), grids from 1024
CELLT  = $54800                 ; their kinds: 2048 x 1
