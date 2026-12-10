#!/bin/bash
# Walking pace on a fresh editor-made disk (the Finder doesn't open its window by itself): ten taps of KEY (hex, default 3b
# left) queued at once, the Avatar's x and y (direct page $2E / $30 at $0800) every 0.1 s - steps a second.
# pace_mtn.sh DISK [KEY]
cd /mnt/h/SandcastleRpgMaker/tools/kegs_headless
cp "$1" ~/kegshl/run/game.2mg
K=${2:-3b}
{
  head -8 cells1.txt
  for i in $(seq 1 10); do echo "tap $K"; done
  for j in $(seq 0 39); do printf 'mem /mnt/h/SandcastleRpgMaker/tools/kegs_headless/pm%02d.bin 800 100\nwait 6\n' $j; done
  echo "shot /mnt/h/_sandcastle_test_temp/gsp/k/pace_end.raw"
  echo quit
} > pace_mtn.tmp
bash ~/kegshl/run2.sh pace_mtn.tmp 1200 >/dev/null
python3 -c "
ps=[(lambda b: (b[0x2e]|b[0x2f]<<8, b[0x30]|b[0x31]<<8))(open('pm%02d.bin'%j,'rb').read()) for j in range(40)]
print('x,y every 0.1 s:', ps)
ch=[i for i in range(1,40) if ps[i]!=ps[i-1]]
if len(ch)>1: print('%d steps in %.1f s: %.1f steps a second' % (len(ch), (ch[-1]-ch[0])*0.1, (len(ch)-1)/((ch[-1]-ch[0])*0.1)))
"
