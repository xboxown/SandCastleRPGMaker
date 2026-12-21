#!/bin/bash
# Run the player on the real PS2 through ps2link (WSL): ps2run.sh FOLDER [IP]
#   FOLDER holds GAME.ELF and DATA/ (the game's files, short upper-case names - as on the disc: Engine/Ps2Iso.cs).
#   The PS2 loads host:GAME.ELF and reads host:DATA/... from this folder over the network - ps2client serves those files,
#   so it must keep running as long as the game does (-t 36000: ten hours; a ps2client that quit mid-read left the game
#   reading part of a file, or waiting for ever). Its printf log comes back to Windows (run tools/ps2log.py there first -
#   WSL is behind NAT, so the PS2 answers the Windows side).
#   ps2run.sh reset   - sends ps2link's reset (the PS2 back to ps2link, ready for the next run; only while ps2link answers)
export PS2DEV=${PS2DEV:-$HOME/ps2dev-tc/ps2dev}
CLIENT=$PS2DEV/bin/ps2client
IP=${2:-192.168.1.10}
if [ "$1" = "reset" ]; then exec "$CLIENT" -h "$IP" reset; fi
cd "$1" || exit 1
exec "$CLIENT" -h "$IP" -t 36000 execee host:GAME.ELF
