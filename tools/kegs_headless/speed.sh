#!/bin/bash
cp "$1" ~/kegshl/run/game.2mg
bash ~/kegshl/run2.sh walkspeed.txt 1000 >/dev/null
python3 -c "
w=lambda b,o: b[o]|b[o+1]<<8
print([w(open('/mnt/h/SandcastleRpgMaker/tools/kegs_headless/dpw%d.bin'%j,'rb').read(),0x30) for j in range(9)])"
