#!/bin/bash
# jitline.sh prg mode hexline : JMP page (counter) of NMIs taken on raster line hexline
C=~/Github/c64-agent-kit/skills/c64-toolchain/scripts/c64.py
a=(-c "break exec dc04 if RL == \$$3" -c x)
for i in 1 2 3 4 5 6 7 8 9 10; do a+=(-c "d dc04 dc04" -c x); done
timeout 100 python3 $C mon "$1" --$2 --seconds 0 --boot 300000 --timeout 8 "${a[@]}" 2>&1 | grep -E "^\.C:dc04" | awk '{printf "%s ", $4}'; echo
