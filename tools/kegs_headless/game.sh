#!/bin/bash
# game.sh FROMREGEX N: N game instructions (banks 0b / 0d) from the first line matching FROMREGEX, with S
cd ~/kegshl/run
A=$(grep -nE "$1" logpc_out | head -1 | cut -d: -f1)
tail -n +"$A" logpc_out | grep -E ' 0[bd]/[0-9a-f]{4}: ' | head -n "$2" | sed -E 's/^.*(A:[0-9a-f]{4}).*(S:[0-9a-f]{4}).* (0[bd]\/[0-9a-f]{4}: .*)$/\1 \2 \3/'
