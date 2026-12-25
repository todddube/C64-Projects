#!/bin/sh
# Build disk/c64-projects.d81: the autostart boot file first, the menu, then the demos.
# Needs KickAssembler and VICE's c1541 (paths as in CLAUDE.md). Run from anywhere.
set -e
cd "$(dirname "$0")/.."
C1541=${C1541:-/Applications/vice-arm64-gtk3/bin/c1541}
C64PY=~/.claude/skills/c64-toolchain/scripts/c64.py
python3 "$C64PY" build disk/boot.asm >/dev/null
python3 "$C64PY" build disk/menu.asm >/dev/null
OUT=disk/c64-projects.d81
rm -f "$OUT"
# ascii hybrid loads its SID tunes on demand from files t01..t20
TUNES=""
for f in demos/ascii/bin/disk/T??.prg; do
  TUNES="$TUNES -write $f $(basename "$f" .prg | tr A-Z a-z)"
done
# $TUNES is split on purpose: the paths have no spaces
"$C1541" -format "c64 projects,rd" d81 "$OUT" \
  -write disk/bin/boot.prg "boot" \
  -write disk/bin/menu.prg "menu" \
  -write demos/kickass-megademo/bin/kickmegademo.prg "kickmegademo" \
  -write scroller/bin/scroller.prg "stardust" \
  -write spritemove/bin/main.prg "spritemove" \
  -write demos/hiresPlasma/bin/hiresplasma.prg "hiresplasma" \
  -write demos/plasma/bin/plasma.prg "plasma" \
  -write demos/ascii/bin/ascii_hybrid_sfx.prg "ascii" \
  -write "demos/Dust Tutorial - Spritro/bin/dustlayer-spritro.prg" "spritro" \
  -write games/tetris.c64/bin/tetris64.prg "tetris" \
  -write demos/swinth/bin/swinth.prg "swinth" \
  -write "demos/the end is near/the end is 2023 (NTSC+PAL).prg" "theend" \
  -write "demos/Galactic Rasterbar/bin/galactic_rasterbar.prg" "galactic" \
  $TUNES \
  -list
