# Beach-Head: rebuildable KickAssembler source

**Beach-Head** is by Bruce Carver, (C) 1983 Access Software Inc. RetroDubTRVA disassembled it
from the `beach-head+4/rem` release on `Beach-Head.d64`, cracked by Remember. This is for
study and preservation only, and all credit for the game goes to its authors.

| File | What it is |
|---|---|
| `beach-head.asm` | the game as KickAssembler source. **Generated**: rerun `tools/gen_source.py`, don't edit it |
| `beach-head.bas` | the BASIC part as a `petcat` listing, for reading only (the `.asm` holds it as bytes) |
| `bin/beach-head.prg` | the build. It is byte-identical to `orig/beach-head.game.prg`, and you `LOAD` and `RUN` it |
| `orig/beach-head.prg` | the release file as extracted from the `.d64` (packed, with the crack's intro, docs reader and trainer) |
| `orig/beach-head.game.prg` | the clean game image `$0801-$cd67`, cut out of RAM (see below) |
| `tools/` | `m6502.py` (decoder, recursive descent), `cov_loop.py` (run-time coverage in VICE), `gen_source.py` (source generator), `code_entries.txt` (entry points that coverage found) |

## Build

```sh
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py build beach-head.asm --odir bin
cmp bin/beach-head.prg orig/beach-head.game.prg && echo identical
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py run bin/beach-head.prg
```

## How the game is laid out

Beach-Head is a BASIC program that drives machine code, as it sits in RAM when BASIC
starts (`TXTTAB $0801`, `VARTAB $cd68`):

- `$0801-$146e`: BASIC text. It holds the skill menu, game flow and scoring, and enters the
  machine code with `SYS 15616` (`$3d00`), `25992` (`$6588`), `13255` (`$33c7`), `8289`
  (`$2061`) and `8790` (`$2256`).
- `$146f-$cd67`: machine code and data. In the source, `sys_NNNNN` marks a SYS entry,
  `L_xxxx` code and `D_xxxx` data that code references.

The code is found by recursive descent from the SYS entries and from `code_entries.txt`.
Bytes that never ran during coverage stay `.byte`. A routine reached only through a
computed jump, or on a path the coverage run never took (later stages, game over), can
still show up as data. If you find one, add its address to `code_entries.txt` and
regenerate.

`$c000-$c2xx` also holds the crack's trainer menu, which the crack wrote into the image
before the game started. It is inert in this build because nothing jumps to it. Whatever
the original had in those bytes is lost.

## How the clean image was cut out

The release unpacks in three stages. Each step can be repeated with `c64.py mon`:

1. **Depacker.** It copies itself to `$0340`, decrunches to `$0801-$dca7`, and jumps to
   `$0c40`, the crack's intro. Stop it with `break exec $0340`, `x`, `del`,
   `break exec 0500 ffff`, `x`.
2. **Mover.** On a key, the intro copies a stub from `$14c0` to `$0340`. The stub moves
   `$1740-$ffff` down to `$0800` and jumps to `$0810`, which is the docs reader.
3. **Docs reader.** It polls `$dc01` directly, so the KERNAL key buffer does not reach
   it. RUN/STOP (`$37e8`) moves a packed block to the top of memory, puts a decruncher
   at `$00fd`, unpacks the game, and jumps to `$c0f0`, the +4 trainer menu.
   - To get there in the monitor: run about 20 s, then `r pc=37e8`, `break exec c0f0`,
     `x`.
   - At that stop, the trainer has not patched anything yet. Saving `$0801-$cd67` gives
     `orig/beach-head.game.prg`.
   - The trainer itself only pokes its cheats into the game and then RUNs the BASIC
     program (`$a660` CLR, `$a68e`, `$a7ae` NEWSTT).

## Regenerate

```sh
python3 tools/cov_loop.py orig/beach-head.game.prg orig/beach-head.game.prg tools/code_entries.txt \
    --entry 3d00 --lo 146f --hi cd67 --wall 20 --emu 120 --keys 'keybuf 1'
python3 tools/gen_source.py orig/beach-head.game.prg tools/code_entries.txt beach-head.asm
```

`cov_loop.py` is the breakpoint-coverage method from `demos/Galactic Rasterbar/tools/`. It
puts a `break exec` on every range not yet known as code, runs the game, and records each
stop as a new entry. It skips `$a000-$bfff`: while BASIC runs, ROM sits on top of those
bytes and a break there stops on the interpreter, not on game code. It does not press the
joystick, so it only covers what the game does on its own: the menus and the first screens.
So far it has added no entries (`code_entries.txt` is empty), and all code in the source
comes from the SYS entries.

Like Galactic Rasterbar, this is a faithful rebuild of someone else's program. It keeps the
game's own behaviour, so it does not follow the repo's RUN/STOP-exit rule.
