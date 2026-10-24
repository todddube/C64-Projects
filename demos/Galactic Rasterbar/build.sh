#!/bin/sh
# Build Galactic Rasterbar Power: bin/main.prg (the unpacked image, VICE only)
# and bin/galactic_rasterbar.prg (exomizer self-extracting, loads anywhere).
set -e
cd "$(dirname "$0")"
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py build main.asm
if cmp -s bin/main.prg "orig/Galactic Rasterbar Power.unpacked.prg"; then
    echo "bin/main.prg is byte-identical to the original's unpacked image"
else
    echo "WARNING: bin/main.prg differs from orig/Galactic Rasterbar Power.unpacked.prg" >&2
fi
exomizer sfx 0xc000 -q -o bin/galactic_rasterbar.prg bin/main.prg
ls -l bin/galactic_rasterbar.prg
