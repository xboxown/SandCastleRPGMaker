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
# extra.s ($0800, loaded at the start from the disk): main.s's labels as its equates
"$PY" - <<'EOF'
import os
lines = open('c64/main.sym').read().split()
with open('c64/mainsyms.s', 'w') as f:
    f.write('; main.s labels for extra.s - made by build_c64.sh\n')
    for v, k in zip(lines[0::2], lines[1::2]):
        if '.' not in k: f.write(f'{k} = ${v}\n')
EOF
"$PY" c64/asm6502.py c64/extra.s --raw -o ../Editor/Runtimes/C64/extra.bin -s c64/extra.sym
# extra2.s ($D000, under the I/O chips): main.s's and extra.s's labels as its equates
"$PY" - <<'EOF'
main = set(open('c64/main.sym').read().split()[1::2])
lines = open('c64/extra.sym').read().split()
with open('c64/extrasyms.s', 'w') as f:
    f.write('; extra.s labels for extra2.s - made by build_c64.sh\n')
    for v, k in zip(lines[0::2], lines[1::2]):
        if '.' not in k and k not in main: f.write(f'{k} = ${v}\n')
EOF
"$PY" c64/asm6502.py c64/extra3.s --raw -o ../Editor/Runtimes/C64/extra3.bin -s c64/extra3.sym
"$PY" - <<'EOP'
have = set(open('c64/main.sym').read().split()[1::2]) | set(open('c64/extra.sym').read().split()[1::2])
lines = open('c64/extra3.sym').read().split()
with open('c64/extra3syms.s', 'w') as f:
    f.write('; extra3.s labels for extra4.s - made by build_c64.sh\n')
    for v, k in zip(lines[0::2], lines[1::2]):
        if '.' not in k and k not in have: f.write(f'{k} = ${v}\n')
EOP
"$PY" c64/asm6502.py c64/extra4.s --raw -o ../Editor/Runtimes/C64/extra4.bin -s c64/extra4.sym
"$PY" - <<'EOP'
have = set()
for f in ('main', 'extra', 'extra3'): have |= set(open(f'c64/{f}.sym').read().split()[1::2])
lines = open('c64/extra4.sym').read().split()
with open('c64/extra4syms.s', 'w') as f:
    f.write('; extra4.s labels for magic1-3.s - made by build_c64.sh\n')
    for v, k in zip(lines[0::2], lines[1::2]):
        if '.' not in k and k not in have: f.write(f'{k} = ${v}\n')
EOP
for m in magic1 magic2 magic3 magic4 magic5 magic6 magic7 magic8 ztats ready camp useitem haggle rise join ride scene create drive9 tshoot dswap whocast; do
  "$PY" c64/asm6502.py c64/$m.s --raw -o ../Editor/Runtimes/C64/$m.bin || exit 1
  "$PY" -c "import os,sys; n=os.path.getsize('../Editor/Runtimes/C64/$m.bin'); most=768 if '$m' in ('ztats','ready','camp','useitem','rise','scene') else 512; sys.exit('$m.bin is %d bytes - more than %d' % (n, most) if n > most else 0)" || exit 1
done
"$PY" -c "import os,sys; n=os.path.getsize('../Editor/Runtimes/C64/game.prg'); sys.exit('game.prg is %d bytes - main.s runs into DATA (\$3800)' % n if n > 10242 else 0)" || exit 1
"$PY" -c "import os,sys; n=os.path.getsize('../Editor/Runtimes/C64/extra4.bin'); sys.exit('extra4.bin is %d bytes - more than 1664 (B900-BF7F)' % n if n > 1664 else 0)"
"$PY" -c "import os,sys; n=os.path.getsize('../Editor/Runtimes/C64/extra3.bin'); sys.exit('extra3.bin is %d bytes - more than 1248 (6800-6CDF)' % n if n > 1248 else 0)"
"$PY" c64/asm6502.py c64/extra2.s --raw -o ../Editor/Runtimes/C64/extra2.bin
"$PY" -c "import os,sys; n=os.path.getsize('../Editor/Runtimes/C64/extra2.bin'); sys.exit('extra2.bin is %d bytes - more than 4096 (\$D000-\$DFFF)' % n if n > 4096 else 0)"
"$PY" -c "import os,sys; n=os.path.getsize('../Editor/Runtimes/C64/extra.bin'); sys.exit('extra.bin is %d bytes - more than 3148 ($0334-$0F7F)' % n if n > 3148 else 0)"
echo "built Editor/Runtimes/C64/boot.prg, game.prg, extra.bin, extra2.bin, extra3.bin and extra4.bin"
