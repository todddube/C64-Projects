#!/bin/bash
# make.sh: patch the decrunched image (img_0200.bin) for NTSC, assemble ext.asm, wrap it in the relocator loader.
# Output: ../the end is 2023 (NTSC+PAL).prg
cd "$(dirname "$0")" || exit 1
python3 patch.py && ./build.sh img_ntsc.bin "../the end is 2023 (NTSC+PAL).prg"
