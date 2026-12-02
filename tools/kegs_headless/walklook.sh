#!/bin/bash
# The Avatar's look while an arrow is held and after it is let go (b768): walklook.sh DISK
cp "$1" ~/kegshl/run/game.2mg
bash ~/kegshl/run2.sh walklook.txt 1000 >/dev/null
python3 -c "
import os
d='/mnt/h/SandcastleRpgMaker/tools/kegs_headless/'
w=lambda b,o: b[o]|b[o+1]<<8
names=['start','held 40','held 100','let go 30','let go 90','up held 90','up let go 30']
for j in range(7):
    b=open(d+'wl%d.bin'%j,'rb').read()
    p=''
    if os.path.exists(d+'wp%d.bin'%j):
        q=open(d+'wp%d.bin'%j,'rb').read(); p=' pos %d,%d'%(w(q,0x2E),w(q,0x30))
    print('%-14s arrow %d walking shown %d look %d%s'%(names[j],w(b,0),w(b,2),w(b,4),p))
"
