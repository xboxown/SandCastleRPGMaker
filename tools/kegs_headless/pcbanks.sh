#!/bin/bash
# Which banks the PC log ran in, and the game's own PCs (banks 0b / 0d) most often
cd ~/kegshl/run
grep -oE ' [0-9a-f]{2}/[0-9a-f]{4}: ' logpc_out > /tmp/pcs.txt
cut -c2-3 /tmp/pcs.txt | sort | uniq -c | sort -rn | head
echo ---
grep -E ' 0[bcd]/' /tmp/pcs.txt | sort | uniq -c | sort -rn | head -40
