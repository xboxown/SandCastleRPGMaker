#!/bin/bash
# Walking pace (b769): ten down taps queued at once, the row every 0.1 s - steps a second. pace.sh DISK
cd /mnt/h/SandcastleRpgMaker/tools/kegs_headless
cp "$1" ~/kegshl/run/game.2mg
bash ~/kegshl/run2.sh pace.txt 1000 >/dev/null
python3 -c "
ys=[(lambda b: b[0x30]|b[0x31]<<8)(open('ps%02d.bin'%j,'rb').read()) for j in range(30)]
print('rows every 0.1 s:', ys)
ch=[i for i in range(1,30) if ys[i]!=ys[i-1]]
if len(ch)>1: print('%.1f steps a second' % ((ys[ch[-1]]-ys[ch[0]])/((ch[-1]-ch[0])*0.1)))
"
