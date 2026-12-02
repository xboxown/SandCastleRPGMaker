#!/bin/bash
# Headless KEGS (Sandcastle test harness): KEGS 1.38's core + hdriver.c, in WSL ~/kegshl/src
set -e
cd ~/kegshl/src
cp /mnt/h/SandcastleRpgMaker/tools/kegs_headless/hdriver.c .
for f in adb engine_c clock config debugger scc scc_socket_driver scc_windriver scc_unixdriver iwm joystick_driver moremem paddles mockingboard sim65816 smartport doc sound sound_driver woz unshk undeflate dynapro dyna_type dyna_filt dyna_validate applesingle video voc compile_time hdriver; do
  [ "$f.o" -nt "$f.c" ] || gcc -O2 -w -c $f.c -o $f.o
done
gcc -o hkegs adb.o engine_c.o clock.o config.o debugger.o scc.o scc_socket_driver.o scc_windriver.o scc_unixdriver.o iwm.o joystick_driver.o moremem.o paddles.o mockingboard.o sim65816.o smartport.o doc.o sound.o sound_driver.o woz.o unshk.o undeflate.o dynapro.o dyna_type.o dyna_filt.o dyna_validate.o applesingle.o video.o voc.o compile_time.o hdriver.o -lm 2>&1 | grep -o 'undefined reference to .*' | sort | uniq || true
ls -la hkegs
