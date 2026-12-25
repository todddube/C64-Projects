#!/bin/sh
# Build disk/c64-projects.d81: the loader menu first, then the featured demos.
# Needs KickAssembler and VICE's c1541 (paths as in CLAUDE.md). Run from anywhere.
set -e
cd "$(dirname "$0")/.."
C1541=${C1541:-/Applications/vice-arm64-gtk3/bin/c1541}
C64PY=~/.claude/skills/c64-toolchain/scripts/c64.py
python3 "$C64PY" build disk/menu.asm >/dev/null
OUT=disk/c64-projects.d81
rm -f "$OUT"
"$C1541" -format "c64 projects,rd" d81 "$OUT" \
  -write disk/bin/menu.prg "menu" \
  -write demos/kickass-megademo/bin/kickmegademo.prg "kickmegademo" \
  -write scroller/bin/scroller.prg "stardust" \
  -write spritemove/bin/main.prg "spritemove" \
  -write demos/hiresPlasma/bin/hiresplasma.prg "hiresplasma" \
  -write demos/plasma/bin/plasma.prg "plasma" \
  -write "demos/Dust Tutorial - Spritro/bin/dustlayer-spritro.prg" "spritro" \
  -write "demos/Galactic Rasterbar/bin/galactic_rasterbar.prg" "galactic" \
  -list
