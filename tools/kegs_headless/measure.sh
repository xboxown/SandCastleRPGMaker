#!/bin/bash
# The redraw's time on a disk (b769): KEGS logs five steps (steplog.txt), timeprof.py says where the time went and how far
# apart the redraws started; a screenshot after them (measure.raw -> measure.png). measure.sh DISK
cd /mnt/h/SandcastleRpgMaker/tools/kegs_headless
cp "$1" ~/kegshl/run/game.2mg
sed 's#^quit#shot /mnt/h/SandcastleRpgMaker/tools/kegs_headless/measure.raw\nquit#' ${3:-steplog.txt} > measure.tmp
bash ~/kegshl/run2.sh measure.tmp 1000 >/dev/null
python3 timeprof.py ~/kegshl/run/logpc_out | head -${2:-40}
