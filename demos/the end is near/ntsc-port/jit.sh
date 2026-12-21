#!/bin/bash
# jit.sh prg mode : jump page chosen by the NMI each time (JMP $xxxx at $DC04), 14 samples
C=~/Github/c64-agent-kit/skills/c64-toolchain/scripts/c64.py
a=(-c "break exec dc04" -c x)
for i in $(seq 1 14); do a+=(-c "d dc04 dc04" -c x); done
timeout 100 python3 $C mon "$1" --$2 --seconds 0 --boot 300000 --timeout 6 "${a[@]}" 2>&1 | grep -E "^\.C:dc04" | awk '{print $5$4}' | tr '\n' ' '; echo
