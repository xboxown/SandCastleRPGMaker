#!/bin/bash
# Tool calls in the PC log: the tool number (X) and the caller's PC
cd ~/kegshl/run
grep -B1 ' e1/0000: ' logpc_out | grep -v ' e1/0000: ' | grep -oE 'X:[0-9a-f]{4}|[0-9a-f]{2}/[0-9a-f]{4}: ' | paste - - | sort | uniq -c | sort -rn | head -30
echo ---- GS/OS calls
grep -B1 ' e1/00a8: ' logpc_out | grep -v ' e1/00a8: ' | grep -oE '[0-9a-f]{2}/[0-9a-f]{4}: ' | sort | uniq -c | sort -rn | head
echo ---- last 5 lines
tail -5 logpc_out
