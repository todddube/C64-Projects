#!/bin/bash
# build.sh <image.bin> <out.prg>   (image = $0200.. contents)
cd "$(dirname "$0")"
cp "$1" img.bin
java -jar /Applications/KickAssembler/KickAss.jar loader.asm -o "$2" 2>&1 | grep -iE "error" 
exit 0
