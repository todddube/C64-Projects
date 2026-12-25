#!/usr/bin/env python3
"""Build the featured projects and take an NTSC VICE screenshot of each.

Usage:  python3 tools/screenshots.py            # all featured projects
        python3 tools/screenshots.py stardust   # just one (slug)

Writes docs/screenshots/<slug>.png, which the top-level README shows.
Needs the c64-agent-kit (c64.py) from ~/.claude/skills/c64-toolchain.
Edit PROJECTS to change what is featured or when the shot is taken.
"""
import os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
C64 = os.path.expanduser("~/.claude/skills/c64-toolchain/scripts/c64.py")

# slug, folder, source or build script (None = use the committed prg), prg, seconds into the demo
PROJECTS = [
    ("stardust",  "scroller",                  "scroller.asm",           "bin/scroller.prg",         25),
    ("spritemove","spritemove",                "main.asm",               "bin/main.prg",             45),
    ("megademo",  "demos/kickass-megademo",    "build.sh",               "bin/kickmegademo.prg",     10),
    ("hiresplasma","demos/hiresPlasma",        "hiresplasma.asm",        "bin/hiresplasma.prg",      45),
    ("spritro",   "demos/Dust Tutorial - Spritro", "dustlayer-spritro.asm", "bin/dustlayer-spritro.prg", 6),
    ("galactic",  "demos/Galactic Rasterbar",  None,                     "bin/main.prg",             25),
]

def run(cmd, cwd):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if r.returncode:
        print(r.stdout[-800:], r.stderr[-800:])
        sys.exit(f"failed: {' '.join(cmd)}")

want = set(sys.argv[1:])
for slug, folder, src, prg, secs in PROJECTS:
    if want and slug not in want:
        continue
    d = os.path.join(ROOT, folder)
    if src:
        print(f"build  {folder}/{src}")
        run(["sh", src] if src.endswith(".sh") else ["python3", C64, "build", src], d)
    out = os.path.join(ROOT, "docs", "screenshots", slug + ".png")
    print(f"shot   {slug} at {secs}s -> docs/screenshots/{slug}.png")
    run(["python3", C64, "shot", prg, "--out", out, "--seconds", str(secs), "--ntsc"], d)
