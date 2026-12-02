#!/bin/bash
# around.sh REGEX BEFORE AFTER: the PC log's instructions around the first line matching REGEX
cd ~/kegshl/run
N=$(grep -nE "$1" logpc_out | head -1 | cut -d: -f1)
echo "first at $N"
[ -n "$N" ] && sed -n "$((N-$2)),$((N+$3))p" logpc_out | grep -v '^INFO' | cut -c1-130
