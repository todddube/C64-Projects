#!/bin/bash
# build.sh - tunes + program + disk image for ASCII HYBRID
# needs: java + KickAss.jar, c1541 (VICE), python3. Output: bin/ascii_hybrid.d64
set -e
cd "$(dirname "$0")"
KICK=${KICKASS:-/Applications/KickAssembler/KickAss.jar}
C1541=${C1541:-/Applications/vice-arm64-gtk3/bin/c1541}
mkdir -p bin
python3 -I tools/build_music.py > bin/tunes.txt          # tunes.asm + bin/disk/Txx.prg
rm -f bin/ascii_hybrid.prg
java -jar "$KICK" ascii_hybrid.asm -odir bin > bin/kick.log 2>&1 || { grep -E "Error|error|^\s+at |\(.*\)" bin/kick.log | head -30; echo "ASSEMBLY FAILED"; exit 1; }
grep -E "Code ends|Music" bin/kick.log || true
test -f bin/ascii_hybrid.prg
# The PRG KickAssembler writes is contiguous from $0801 (BASIC stub) to the end,
# gaps zero-filled: 41 KB. Slice off the stub + the empty $0810-$0fff, then
# crunch the rest into a self-extracting file that jumps to start ($4000).
python3 -I - <<PY
d = open("bin/ascii_hybrid.prg", "rb").read()
off = 2 + (0x1000 - 0x0801)
open("bin/payload.prg", "wb").write(bytes([0x00, 0x10]) + d[off:])
PY
exomizer sfx 0x4000 bin/payload.prg -o bin/ascii_hybrid_sfx.prg -q
echo "crunched: $(wc -c < bin/ascii_hybrid.prg | tr -d ' ') -> $(wc -c < bin/ascii_hybrid_sfx.prg | tr -d ' ') bytes"
args=(-format "ascii hybrid,ah" d64 bin/ascii_hybrid.d64 -write bin/ascii_hybrid_sfx.prg "ascii hybrid")
# c1541 maps lower-case ASCII to plain PETSCII letters, which is what the loader asks for ("T12")
for f in bin/disk/T??.prg; do n=$(basename "$f" .prg | tr A-Z a-z); args+=(-write "$f" "$n"); done
"$C1541" "${args[@]}" >/dev/null
echo "built bin/ascii_hybrid.d64 ($(ls bin/disk/T??.prg | wc -l | tr -d ' ') tunes)"
