#!/bin/bash
# A test folder for headless KEGS: copies of GS/OS and the game's disk (the user's own are never written)
set -e
[ -d ~/kegshl/src ] || { mkdir -p ~/kegshl && cp -r /mnt/e/Emulators/kegs.1.38/src ~/kegshl/; }
T=~/kegshl/run
mkdir -p $T
cd $T
[ -f System.po ] || cp /mnt/e/Emulators/kegs.1.38/System.po .
cp "/mnt/c/Users/Fahed Al Daye/AppData/Local/Temp/SandcastleRpgMaker/AppleIIgsTest/test.2mg" game.2mg
cp "/mnt/e/Emulators/Clemens IIGS/APPLE2GS.ROM2" ROM
cat > config.kegs <<EOF
s7d1 = $T/System.po
s7d2 = $T/game.2mg
g_cfg_rom_path = $T/ROM
g_zip_speed_mhz = 8
g_status_enable = 0
EOF
ls -la
