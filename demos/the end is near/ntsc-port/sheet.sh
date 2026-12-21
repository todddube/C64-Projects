#!/bin/bash
# sheet.sh prg mode out.png secs...
C=~/Github/c64-agent-kit/skills/c64-toolchain/scripts/c64.py
prg=$1; m=$2; out=$3; shift 3
d=$(mktemp -d /private/tmp/claude-501/s/300480083752/scratchpad/shXXXX)
for s in "$@"; do (timeout 100 python3 $C shot $prg --$m --seconds $s --out $d/$s.png >/dev/null 2>&1 &); done
sleep $(( $(echo "$@" | tr ' ' '\n' | sort -n | tail -1) / 3 + 25 ))
python3 -I - "$d" "$out" "$m" "$@" <<'P'
import sys
from PIL import Image, ImageDraw
d,out,m,*secs=sys.argv[1:]
ims=[Image.open(f"{d}/{s}.png").convert("RGB") for s in secs]
w,h=ims[0].size; w//=2;h//=2
cols=4; rows=(len(ims)+cols-1)//cols
sh=Image.new("RGB",(w*cols,h*rows),(60,60,60))
for i,(im,s) in enumerate(zip(ims,secs)):
    im=im.resize((w,h)); ImageDraw.Draw(im).text((4,4),f"{m} {s}s",fill=(255,0,0)); sh.paste(im,((i%cols)*w,(i//cols)*h))
sh.save(out)
P
