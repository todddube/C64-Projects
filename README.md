# MY C64-Projects

Commodore 64 demos in 6502 assembly ([KickAssembler](http://theweb.dk/KickAssembler/)) by **RetroDubTRVA**.
Everything targets the **NTSC** C64 first (65 cycles a line, 17095 cycles a frame) and detects PAL at
start-up. RUN/STOP ends every demo that takes over the machine.

## Featured

| [STARDUST](scroller/) | [spritemove](spritemove/) | [KICKASS MEGADEMO](demos/kickass-megademo/) |
|---|---|---|
| ![STARDUST](docs/screenshots/stardust.png) | ![spritemove](docs/screenshots/spritemove.png) | ![KICKASS MEGADEMO](docs/screenshots/megademo.png) |
| Space scroller: sprite logo, ringed planet, DYCP text over copper bars, then the ARCADE homage | Rolling "Boing" balls with elastic collisions, sprite multiplexer, raster-bar intro | All eleven KickAssembler examples in one scene, with raster-bar curtain transitions and an original ambient tune. Keys 1-4 |

| [HIRESPLASMA](demos/hiresPlasma/) | [SPRITRO shooter](demos/Dust%20Tutorial%20-%20Spritro/) | [Galactic Rasterbar](demos/Galactic%20Rasterbar/) |
|---|---|---|
| ![HIRESPLASMA](docs/screenshots/hiresplasma.png) | ![SPRITRO](docs/screenshots/spritro.png) | ![Galactic Rasterbar](docs/screenshots/galactic.png) |
| Hires bitmap plasma with all four borders open, a cycle-counted frame kernel and a 25 s fake-loader intro | Dustlayer's Spritro tutorial intro grown into a small shooter: rockets, asteroids, explosions, SID effects | A rebuilt, byte-identical source of Obliterator918/STRATE's "Galactic Rasterbar Power" (reverse engineering, credits theirs) |

## Run one

```sh
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py build scroller/scroller.asm
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py run   scroller/bin/scroller.prg
```

or `/build` and `/run` from Claude Code. Tooling comes from
[c64-agent-kit](https://github.com/todddube/c64-agent-kit). On real hardware, copy the `.prg` to the
Ultimate II+ (`/Usb0/Dev/`).

## Disk image

[`disk/c64-projects.d81`](disk/) has a loader menu and the seven featured demos (`tools/make_disk.sh`
rebuilds it). Autostart it in VICE or mount it on an Ultimate; press `1`-`7`.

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
source, prg, seconds into the demo) and the tables above. There are no GitHub Actions here; this is
run by hand, or by asking Claude to refresh the README.
