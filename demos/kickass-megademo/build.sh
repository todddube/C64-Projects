#!/bin/sh
# Build bin/kickmegademo.prg. The assembled image covers $0801-$dfff, including the RAM
# under the I/O area, so it cannot be loaded as it is: exomizer (brew install exomizer)
# packs it into a normal self-starting PRG of about 23 KB.
# Extra arguments go to KickAssembler:   ./build.sh -define BLUEFIRE
#                                        ./build.sh :scene=8       (start with scene 8)
set -e
cd "$(dirname "$0")"
KICKASS=${KICKASS:-/Applications/KickAssembler/KickAss.jar}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p bin
java -jar "$KICKASS" kickmegademo.asm -odir "$TMP" "$@" > "$TMP/log" || { cat "$TMP/log"; exit 1; }
exomizer sfx 0x1e00 -q -o bin/kickmegademo.prg "$TMP/kickmegademo.prg"
ls -l bin/kickmegademo.prg
