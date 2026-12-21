#!/bin/bash
# usage: probe.sh prg mode seconds  -> LIN/CYC at each hit of $0002
C=~/Github/c64-agent-kit/skills/c64-toolchain/scripts/c64.py
args=(-c "break exec 0002" -c x -c r -c x -c r -c x -c r -c x -c r -c x -c r -c x -c r)
timeout 120 python3 $C mon "$1" --$2 --seconds $3 --boot 300000 --timeout 8 "${args[@]}" 2>&1 | grep -E "^\.;|no checkpoint"
