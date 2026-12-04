#!/bin/bash
# The Ultima 5 Commodore 64 player: 6502 assembly, assembled by our own asm6502.py (only Python needed). Output:
# Editor/Runtimes/C64/boot.prg (the one file the D81 lists: the boot screen and the 1581 marriage) and game.prg (the player,
# hidden and scrambled on the disk). Test: Test the Engine runs the D81 in VICE (x64sc, the 1581 emulated in full).
set -e
# (font.s is made by c64/gen_font.py)
cd "$(dirname "$0")"
mkdir -p ../Editor/Runtimes/C64
PY=$(command -v python3 || command -v python)
"$PY" c64/asm6502.py c64/boot.s -o ../Editor/Runtimes/C64/boot.prg -s c64/boot.sym
"$PY" c64/asm6502.py c64/main.s -o ../Editor/Runtimes/C64/game.prg -s c64/main.sym
echo "built Editor/Runtimes/C64/boot.prg and game.prg"
