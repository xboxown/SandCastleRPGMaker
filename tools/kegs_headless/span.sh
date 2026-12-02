#!/bin/bash
# span.sh FROMREGEX TOREGEX: the PC log from the first FROM line to the next TO line (game banks, stack column kept)
cd ~/kegshl/run
A=$(grep -nE "$1" logpc_out | head -1 | cut -d: -f1)
B=$(tail -n +"$A" logpc_out | grep -nE "$2" | head -1 | cut -d: -f1)
sed -n "${A},$((A+B-1))p" logpc_out | grep -v '^INFO' | cut -c1-140
