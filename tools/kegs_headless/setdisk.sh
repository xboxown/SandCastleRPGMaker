#!/bin/bash
# Put a disk (a Windows path in /mnt form) in as the game disk of the headless KEGS (a copy; setup.sh run once first)
cp "$1" ~/kegshl/run/game.2mg && echo "game disk: $1"
