# MY C64-Projects

Commodore 64 demos in 6502 assembly ([KickAssembler](http://theweb.dk/KickAssembler/)) by **RetroDubTRVA**.
Everything targets the **NTSC** C64 first (65 cycles a line, 17095 cycles a frame) and detects PAL at
start-up. RUN/STOP ends every demo that takes over the machine.

## Featured

| [STARDUST](scroller/) | [spritemove](spritemove/) | [KICKASS MEGADEMO](demos/kickass-megademo/) |
|---|---|---|
| ![STARDUST](docs/screenshots/stardust.png) | ![spritemove](docs/screenshots/spritemove.png) | ![KICKASS MEGADEMO](docs/screenshots/megademo.png) |
| Space scroller: sprite logo, ringed planet, DYCP text over copper bars, then the ARCADE homage | Rolling "Boing" balls with elastic collisions, sprite multiplexer, raster-bar intro | Menu and 13 effect scenes: the eleven KickAssembler examples, real-time 3D cube and fireworks over water |

| [HIRESPLASMA](demos/hiresPlasma/) | [SPRITRO shooter](demos/Dust%20Tutorial%20-%20Spritro/) | [Galactic Rasterbar](demos/Galactic%20Rasterbar/) |
|---|---|---|
| ![HIRESPLASMA](docs/screenshots/hiresplasma.png) | ![SPRITRO](docs/screenshots/spritro.png) | ![Galactic Rasterbar](docs/screenshots/galactic.png) |
| Hires bitmap plasma with all four borders open, a cycle-counted frame kernel and a 25 s fake-loader intro | Dustlayer's Spritro tutorial intro grown into a small shooter: rockets, asteroids, explosions, SID effects | A rebuilt, byte-identical source of Obliterator918/STRATE's "Galactic Rasterbar Power" (reverse engineering, credits theirs) |

<!-- auto:start -->
## What's mine

### Original work by RetroDubTRVA

| Project | Features | Assembly lines | Last change |
|---|---|---:|---|
| [STARDUST](scroller) | space scroller, DYCP over copper bars, ARCADE homage | 4,505 | 2026-10-18 |
| [spritemove](spritemove) | 4-16 colliding balls, sprite multiplexer, raster-bar intro | 5,531 | 2026-10-18 |
| [KICKASS MEGADEMO](demos/kickass-megademo) | menu, 13 effect scenes, real-time 3D cube, fireworks (grown from the KickAssembler examples) | 5,637 | 2026-12-25 |
| [HIRESPLASMA](demos/hiresPlasma) | hires plasma, all borders open, fake-loader intro, SID tune | 2,086 | 2026-12-21 |
| [PLASMA](demos/plasma) | three-layer colour plasma | 763 | 2026-12-21 |
| [ASCII HYBRID](demos/ascii) | menu of PETSCII demos with pickable SID tunes | 10,134 | 2026-12-22 |

### Built on someone else's work

| Project | Features | Assembly lines | Last change |
|---|---|---:|---|
| [SPRITRO shooter](demos/Dust%20Tutorial%20-%20Spritro) | actraiser/Dustlayer's tutorial intro grown into a shooter | 1,698 | 2026-10-24 |
| [Tetris](games/tetris.c64) | 2026 remaster of Wiebo de Wit's game | - | 2026-12-25 |

### Reverse engineered (the programs belong to their authors)

| Project | Features | Assembly lines | Last change |
|---|---|---:|---|
| [Galactic Rasterbar](demos/Galactic%20Rasterbar) | byte-identical source of Obliterator918/STRATE's demo | 4,707 | 2026-10-24 |
| [SWINTH](demos/swinth) | byte-identical source of a music visualiser | 4,158 | 2026-12-21 |
| [Beach-Head](games/Beach-Head) | byte-identical source of Bruce Carver's 1983 game | 10,257 | 2026-12-21 |
| [THE END IS 2023](demos/the%20end%20is%20near) | NTSC port of a PAL 4K intro | 173 | 2026-12-22 |

## Skills and agent kit

[c64-agent-kit](https://github.com/todddube/c64-agent-kit) by RetroDubTRVA gives an AI coding agent these C64 skills, plus a review subagent. They work in Claude Code, Codex, Cursor, Copilot, Gemini CLI and opencode.

| Skill | What it does |
|---|---|
| [`c64-code-review`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-code-review) | a hardware-correctness review against a fixed checklist, with STATIC / MEASURED / FOLLOW-UP modes | 1 reference |
| [`c64-demo-framework`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-demo-framework) | a tested skeleton for programs that take over the machine (NMI/RESTORE-proof, NTSC/PAL detection, frame loop, clean RUN/STOP exit), music tempo on NTSC, open borders, screen blanking | 2 references, 3 templates |
| [`c64-disassembly`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-disassembly) | binary → KickAssembler source that rebuilds byte-identical, unpacking, separating code from data, Regenerator 2000's MCP server | - |
| [`c64-fli-graphics`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-fli-graphics) | FLI, AFLI, IFLI, FLD and DMA delay; cycle tables for NTSC and PAL; a stable-raster FLI template measured in VICE | 3 references, 1 template |
| [`c64-game-architecture`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-game-architecture) | frame loop and state machines, entity pools, fixed point, input, collision, animation, data formats, genre patterns; a runnable game skeleton | 6 references, 1 template |
| [`c64-hardware`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-hardware) | register-level reference: memory map and banking, VIC-II, SID, CIAs, keyboard matrix, 6502 cycles and pitfalls | 4 references |
| [`c64-kickassembler`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-kickassembler) | KickAssembler v5 syntax, the complete directive table, idioms (sine tables, PSID import), error messages and their fixes | 1 reference |
| [`c64-scrolling-and-banking`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-scrolling-and-banking) | page flipping, hard and soft scrolling, tile maps, `$01`/`$DD00` banking and memory layout, d64 / Exomizer / release checklist; scroll template and release script | 4 references, 2 templates |
| [`c64-sid-music`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-sid-music) | SID registers, waveforms, ADSR bug, filters, PAL and NTSC frequency tables (generated and checked), player design, SFX voice stealing, PSID format; a 3-voice player template | 4 references, 1 template, 1 script |
| [`c64-sprites`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-sprites) | sprite hardware in depth, DMA cost, Y-sorted multiplexing past 8 sprites, collisions, borders, animation tables, with a building multiplexer template | 2 references, 1 template |
| [`c64-toolchain`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-toolchain) | find the tools (`doctor`), **build** with KickAssembler showing only what matters, **run** in VICE, take a **screenshot** at an exact moment, **peek** at memory, drive the VICE **monitor** headless. One stdlib Python script, macOS/Linux/Windows | 1 script |
| [`c64-vice-debugging`](https://github.com/todddube/c64-agent-kit/tree/main/skills/c64-vice-debugging) | breakpoints conditioned on raster line and cycle, cycle stopwatch, profiler, CPU history, labels from your build; symptom → cause table | 1 reference |

The `6502-*` skills that ship with it are [sunsided's](https://github.com/sunsided/6502-skills), not mine.
<!-- auto:end -->

## Run one

```sh
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py build scroller/scroller.asm
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py run   scroller/bin/scroller.prg
```

or `/build` and `/run` from Claude Code. Tooling comes from
[c64-agent-kit](https://github.com/todddube/c64-agent-kit). On real hardware, copy the `.prg` to the
Ultimate II+ (`/Usb0/Dev/`).

## Disk image

[`disk/c64-projects.d81`](disk/) holds eleven demos behind an animated menu. Autostart it in VICE, or
mount it on an Ultimate and type `LOAD"*",8,1` (no `RUN`). `tools/make_disk.sh` rebuilds it.

![disk menu](docs/screenshots/diskmenu.png)

## Everything else

- [`demos/`](demos/): the rest of the demos (PLASMA, ASCII hybrid, swinth, "The End Is 2023" NTSC port, ...)
- [`games/`](games/): `1nvader-c64` and `tetris.c64` (submodules)
- [`c64_lessons/`](c64_lessons/): progressive tutorials, lessons 1 to 11
- [`kickass_examples/`](kickass_examples/): the official KickAssembler examples (the source of the megademo)
- [`C64-Standards/`](C64-Standards/): shared KickAssembler includes

## Keep the screenshots current

`tools/screenshots.py` rebuilds each featured project and takes an NTSC screenshot into
`docs/screenshots/`, which this page shows:

```sh
python3 tools/screenshots.py              # all six
python3 tools/screenshots.py megademo     # just one
```

To feature a different project, edit the `PROJECTS` table at the top of that script (slug, folder,
source, prg, seconds into the demo) and the tables above. Screenshots need VICE, so this is run by hand.

The **What's mine** and **Skills and agent kit** sections are generated by `tools/readme.py`. The
[`readme` action](.github/workflows/readme.yml) reruns it on every push to `main` and once a week, and
commits the result, so `git pull` before your next change. Don't edit between the `auto` markers.
