#!/bin/sh
# The MEGA65 Ultima 6 player: 45GS02 assembly, assembled by our own asm45.py (only Python needed). Output: the boot loader
# (AUTOBOOT.C65) and the player, put by the editor into the D81's encrypted sectors (Game > MEGA65 > Build Disk).
cd "$(dirname "$0")"
PY=$(command -v python3 || command -v python)
mkdir -p ../Editor/Runtimes/Mega65
"$PY" mega65/asm45.py mega65/loader.s -o ../Editor/Runtimes/Mega65/loader.prg -s mega65/loader.sym || exit 1
# b1108: the core and overlay 58 ($1200: the talk and formulas) need each other's addresses - round again till they settle
[ -f mega65/lowsyms.s ] || (cd mega65 && "$PY" lowsyms.py --fresh)
n=0
while :; do
  (cd mega65 && "$PY" farfix.py u6.s --raw -o ../../Editor/Runtimes/Mega65/player.bin -s u6.sym) || exit 1
  (cd mega65 && "$PY" mkov.py ../../Editor/Runtimes/Mega65/overlays.bin) || exit 1
  ch=$(cd mega65 && "$PY" lowsyms.py)
  [ -z "$ch" ] && break
  n=$((n+1)); [ $n -gt 5 ] && { echo "lowsyms: did not settle"; exit 1; }
done
echo "built Editor/Runtimes/Mega65"
