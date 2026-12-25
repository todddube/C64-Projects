#!/usr/bin/env python3
"""Rebuild the generated part of README.md (between the auto markers).

    python3 tools/readme.py                      # uses ../c64-agent-kit
    python3 tools/readme.py --kit path/to/kit
    python3 tools/readme.py --check              # exit 1 if README.md is stale

A new demo or game goes in PROJECTS below, with its credit. Dates, line counts
and the skill list are read from git and from c64-agent-kit.
"""
import argparse, os, re, subprocess, sys
from urllib.parse import quote

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT_URL = "https://github.com/todddube/c64-agent-kit"
START, END = "<!-- auto:start -->", "<!-- auto:end -->"

# (folder, name, features)
PROJECTS = {
    "Original work by RetroDubTRVA": [
        ("scroller", "STARDUST", "space scroller, DYCP over copper bars, ARCADE homage"),
        ("spritemove", "spritemove", "4-16 colliding balls, sprite multiplexer, raster-bar intro"),
        ("demos/kickass-megademo", "KICKASS MEGADEMO", "menu, 13 effect scenes, real-time 3D cube, fireworks (grown from the KickAssembler examples)"),
        ("demos/hiresPlasma", "HIRESPLASMA", "hires plasma, all borders open, fake-loader intro, SID tune"),
        ("demos/plasma", "PLASMA", "three-layer colour plasma"),
        ("demos/ascii", "ASCII HYBRID", "menu of PETSCII demos with pickable SID tunes"),
    ],
    "Built on someone else's work": [
        ("demos/Dust Tutorial - Spritro", "SPRITRO shooter", "actraiser/Dustlayer's tutorial intro grown into a shooter"),
        ("games/tetris.c64", "Tetris", "2026 remaster of Wiebo de Wit's game"),
    ],
    "Reverse engineered (the programs belong to their authors)": [
        ("demos/Galactic Rasterbar", "Galactic Rasterbar", "byte-identical source of Obliterator918/STRATE's demo"),
        ("demos/swinth", "SWINTH", "byte-identical source of a music visualiser"),
        ("games/Beach-Head", "Beach-Head", "byte-identical source of Bruce Carver's 1983 game"),
        ("demos/the end is near", "THE END IS 2023", "NTSC port of a PAL 4K intro"),
    ],
}

def git(*args):
    return subprocess.run(["git", "-C", ROOT, *args], capture_output=True, text=True, check=True).stdout

def facts(folder):
    """(date of the last commit, lines of tracked assembly; submodules have no lines)"""
    date = git("log", "-1", "--format=%as", "--", folder).strip()
    lines = 0
    for f in git("ls-files", "-z", "--", folder).split("\0"):
        if f.endswith(".asm"):
            with open(os.path.join(ROOT, f), "rb") as fh:
                lines += fh.read().count(b"\n")
    return date, f"{lines:,}" if lines else "-"

def kit_skills(kit):
    """the skill rows of the kit's own README, so the wording lives in one place"""
    with open(os.path.join(kit, "README.md"), encoding="utf-8") as f:
        rows = re.findall(r"^\| \[`([\w-]+)`\]\((skills/[^)]+)\) \| (.+?) \|$", f.read(), re.M)
    if not rows:
        sys.exit(f"no skill table found in {kit}/README.md")
    return rows

def block(kit):
    out = ["## What's mine", ""]
    for title, items in PROJECTS.items():
        out += [f"### {title}", "", "| Project | Features | Assembly lines | Last change |", "|---|---|---:|---|"]
        for folder, name, what in items:
            if not os.path.isdir(os.path.join(ROOT, folder)):
                sys.exit(f"PROJECTS lists a folder that does not exist: {folder}")
            date, lines = facts(folder)
            out.append(f"| [{name}]({quote(folder)}) | {what} | {lines} | {date} |")
        out.append("")
    out += ["## Skills and agent kit", "",
            f"[c64-agent-kit]({KIT_URL}) by RetroDubTRVA gives an AI coding agent these C64 skills, plus a "
            "review subagent. They work in Claude Code, Codex, Cursor, Copilot, Gemini CLI and opencode.", "",
            "| Skill | What it does |", "|---|---|"]
    out += [f"| [`{n}`]({KIT_URL}/tree/main/{os.path.dirname(p)}) | {what} |" for n, p, what in kit_skills(kit)]
    out += ["", "The `6502-*` skills that ship with it are [sunsided's](https://github.com/sunsided/6502-skills), not mine."]
    return "\n".join(out)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--kit", default=os.path.join(os.path.dirname(ROOT), "c64-agent-kit"))
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    path = os.path.join(ROOT, "README.md")
    with open(path, encoding="utf-8") as f:
        old = f.read()
    if old.count(START) != 1 or old.count(END) != 1:
        sys.exit("README.md needs exactly one pair of auto markers")
    new = old[:old.index(START) + len(START)] + "\n" + block(a.kit) + "\n" + old[old.index(END):]
    if a.check:
        sys.exit(0 if new == old else "README.md is stale: run tools/readme.py")
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    print("README.md", "updated" if new != old else "already current")

if __name__ == "__main__":
    main()
