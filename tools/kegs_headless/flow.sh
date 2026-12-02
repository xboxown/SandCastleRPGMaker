#!/bin/bash
# flow.sh REGEX N: the last N game instructions (banks 0b / 0d, calls and returns only) before the first line matching REGEX
cd ~/kegshl/run
L=$(grep -nE "$1" logpc_out | head -1 | cut -d: -f1)
head -n "$L" logpc_out | grep -E ' 0[bd]/[0-9a-f]{4}: ' | grep -E 'JSR|JSL|RTS|RTL|JMP|JML|BRK|RTI|TCS|PLD|TXS' | tail -n "$2" | cut -c1-20,40-135
