#!/bin/bash
cd ~/kegshl/run
KEGS_SCRIPT=/mnt/h/SandcastleRpgMaker/tools/kegs_headless/$1 timeout ${2:-600} ~/kegshl/src/hkegs > ~/kegshl/log.txt 2>&1
echo exit $?
