# ASCII HYBRID

A text-mode C64 demo collection by **RetroDubTRVA**: a numbered menu, 9 ASCII/PETSCII
demos and 20 pickable SID tunes. NTSC first (6567R8, 17095 cycles/frame), PAL detected at
start-up (the 50 Hz tunes are held at tempo on NTSC by skipping every 6th play call).

## Run it

`./build.sh` assembles everything and writes `bin/ascii_hybrid.d64` (needs KickAssembler,
VICE's `c1541`, `exomizer`, Python 3). Autostart the disk (`LOAD"*",8,1`): the main file is
exomizer-crunched (41.8 KB to ~9.7 KB) and the tunes load on demand from files `T01`..`T20`.
On a real 1541 each tune is a 3-12 KB load, i.e. a few to ~15 seconds; VICE's virtual
drive is instant. Without the disk only tune 1 (Nightshift, linked into the PRG) is available.

## Keys

| Where | Key | Does |
|---|---|---|
| menu | 1-9 (one or two digits) | start that demo |
| menu | A | auto-cycle all demos |
| menu | M | music page: type 1-20 to pick a tune |
| menu | T | next tune |
| menu | RUN/STOP | exit to BASIC |
| demo | N / P | next / previous demo (wipe transition) |
| demo | T | next tune |
| demo | A | toggle auto-cycle |
| demo | RUN/STOP | back to the menu |

## Demos

1 Diagonal weave, 2 ASCII fire, 3 Plasma, 4 Matrix rain, 5 Starfield, 6 Sine bounce,
7 Game of Life (torus), 8 ASCII gallery (invader, ghost, heart, skull, C64), 9 Copper bars.
To add one: write `fx_<name>.asm` with an init and a per-frame routine, add the name to
`dn` and entries to `d_init`/`d_frame`/`d_repeat`/`d_time`/`d_flags` in `ascii_hybrid.asm`
(each table has an `.errorif` size check).

## Music

Tune 1 is Nightshift (Agemixer). Tunes 2-20 come from the High Voltage SID Collection and
belong to their composers; they were picked by `tools/sidscan.py` (emulator vetting: loads
inside `$1000-$3fff`, play call under ~9000 cycles, does not touch zero page `$30-$6f`,
not CIA-timed, not NTSC-only) and `tools/pick_tunes.py`; `tools/build_music.py` writes the
`Txx` files and the generated `tunes.asm`/`tunes_n.asm`.

| # | Tune | Composer | Released |
|---|---|---|---|
| 01 | Nightshift | Agemixer | |
| 02 | Wellenreiter | Chris Hülsbeck | 2021 C64 Vinyl Tribute |
| 03 | Third TFMX Song | Chris Hülsbeck | 1988 Chris Hülsbeck |
| 04 | Alloyrun (v2) | Jeroen Tel | 1988 Maniacs of Noise |
| 05 | Fun Fun | Jeroen Tel | 1988 Maniacs of Noise |
| 06 | Warhawk | Rob Hubbard | 1986 Firebird |
| 07 | Zoids | Rob Hubbard | 1986 Martech |
| 08 | One Man and his Droid | Rob Hubbard | 1985 Mastertronic |
| 09 | Gremlins | Rob Hubbard | 1985 Rob Hubbard |
| 10 | Gauntlet | Ben Daglish | 1986 Gremlin Graphics/US Gold |
| 11 | Future Knight II | Ben Daglish | 1987 Ben Daglish |
| 12 | Hunter's Moon | Matt Gray & Martin Walker | 1987 Thalamus |
| 13 | Hyper Sports | Martin Galway | 1985 Imagine/Konami |
| 14 | Commando | Kent Patfield (Patto) | 2020 Onslaught |
| 15 | Last Ninja 2 - Central Park | Kent Patfield (Patto) | 2020 Onslaught |
| 16 | Bubble Bobble | Kent Patfield (Patto) | 2020 Onslaught |
| 17 | Catalyst | Kamil Wolnikowski (Jammer) | 2020 Genesis Project/Triad |
| 18 | 64 Forever | Sascha Zeidler (Linus) | 2014 Viruz |
| 19 | Gloria | Mitch & Dane | 1996 Crest |
| 20 | Smold | Pex Tufvesson (Mahoney) | 2014 Mahoney |

## Tests

`tools/test_ui.py` (needs `py65`) runs the real menu, key scan, number entry, demo shell and
tune loader in a 6502 emulator with a simulated keyboard matrix, and plays every tune.
Test-only build switches: `:demo=N`, `:tune=N`, `:auto=1` passed to KickAss.

## Reference material

`reference/` holds other ASCII/PETSCII demos studied for ideas (see `reference/README.md`
for sources and licences; ones without a licence are study-only, none of their code is used).
