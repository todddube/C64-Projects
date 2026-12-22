# THE END IS 2023 — "the end is near"

A 4K intro ("THE END IS 2023 / A 4K DEMO / RELEASED AT X-2023") whose first card reads
**CYCLEBURNER**. It is not by RetroDubTRVA; there is **no source in this repo**, only the
4096-byte `.prg` (it came in with the "sutff" commit). This folder holds the file, what could
be recovered from it, the reason it failed on NTSC, and the **NTSC+PAL patched build**.

## Files

| File | What |
|---|---|
| `the end is 2023.prg` | the original, untouched (moved here from `demos/`) |
| `the end is 2023 (NTSC+PAL).prg` | **the one to run.** 34 KB, plays the whole demo on NTSC and PAL (detects which at start-up). Built by `ntsc-port/make.sh` |
| `ntsc-port/` | how that build is made: patch script, extension code (`ext.asm`), loader, measuring scripts (see the end of this file) |
| `unpacked_0000-6bff.bin` | RAM `$0000-$6BFF` captured at the decruncher's exit (`$69B9`). The program proper is `$0200-$6BFF`; `$0000-$01FF` is BASIC/KERNAL state, ignore it |
| `disasm_excerpts.txt` | VICE-monitor disassembly of the setup code, IRQ chain and helpers |
| `screenshots/` | contact sheets: `pal_timeline.png` (original on PAL), `ntsc_timeline.png` (patched build on NTSC), `ntsc_n1_crash.png` (an early failed attempt) |

## How the file is built

1. BASIC `2023 SYS 4*1024` (a decoy `2024 GOTO 1982` follows) -> `$1000` is `JMP $17D7`.
2. `$17D7` slides the data down 38 bytes (`$0827 -> $0801`) and jumps to `$080D`.
3. `$080D` copies a decruncher into `$00FD-$01F2` (zero page + **stack page**) and runs
   it. It is an Exomizer-style backward decruncher: reads down from `$16B1`, writes down from
   `$6B00`. No `SEI`.
4. It ends with `JMP $69B9`: `SEI`, `CLD`, setup, then `$01=$35`, `$FFFE/F = $6765`, `CLI`.
   The main loop at `$6A2A` only polls `$0382`/`$D012`; everything else is a chain of raster
   IRQs (state kept in self-modified operands such as `$676F`, `$699F`).

## Why it does not run on NTSC

Measured in VICE x64sc (`--ntsc` vs `--pal`) with `c64.py shot/mon`:

* **PAL:** runs the whole show: CYCLEBURNER -> PRESENTS -> THE END IS 2023 -> typed text.
* **NTSC, original:** blank white screen forever; the CPU ends up in KERNAL ROM (`$E54F`,
  `$01=$37`) and zero page holds garbage (`$22` JAM opcodes where PAL has `A2 09`).
* **NTSC, the failure is two layers deep:**
  1. **The decruncher runs with IRQs on.** The KERNAL IRQ pushes onto the stack page at
     `$01F6` and down while the decruncher lives there and the output is being written
     there. Whether it survives depends on where the frame boundary falls, which differs
     between NTSC (59.8 Hz) and PAL. Adding `SEI` before the decruncher lets NTSC get past this
     and show CYCLEBURNER in some runs. This is observed (the outcome changes with the
     patch), not proven line by line.
  2. **The effects are cycle-exact for PAL (63 cycles/line, 312 lines).** `$6542-$6608`
     locks the CPU to the raster with CIA2 NMI timing, then puts `JMP`/`RTI` code in the
     CIA registers (`$FFFA/B = $DC04`, `$DD0C = $40` = RTI) and burns cycles per line:
     * CIA1 timer B latch `$3E` (= 63-1) and CIA2 timer A `$7D` (= 2x63-1) at `$65CD`/`$65D4`
       are the PAL line length; NTSC needs `$40` and `$81` (65 cycles/line).
     * `$6609` (the delay routine called 3x per probe line) and its callers are padded
       to exactly 63 cycles per line; the ZP stream at `$0002-$003A` (rows of
       `STA $D026`) and the `$0100` jump table (`$6689-$66CC`) assume the same.
     * Inferred, not single-stepped: the sync probe cannot lock on 65-cycle lines, the
       NMI/RTI path lands in the wrong place, and the machine ends at a reset (`READY.`
       with `$01=$37`, seen at 9 s). Runs vary with boot timing; one NTSC run was still
       looping at `$6A2A` with no picture after 47 s.

## The NTSC port (done: `the end is 2023 (NTSC+PAL).prg`)

Re-timing every effect was not needed. The decrunched image (`ntsc-port/img_0200.bin`, `$0200-$6BFF`)
is patched byte-wise by `ntsc-port/patch.py`, extended with `ntsc-port/ext.asm` (assembled at `$6C00-$6EFF`)
and wrapped in an uncompressed relocator loader (`loader.asm`: BASIC `SYS 36864`, copies the image to `$0200`
with IRQs off, jumps to `$69B9`). `ntsc-port/make.sh` does all of it. Verified in VICE x64sc, NTSC and PAL,
from the start to the demo's own final reset (NTSC 108.0 s, PAL 107.4 s).

What the patch does:

1. **Raster lock for 65-cycle lines.** The three probe delays (`JSR $6609` at `$65A2/$65AF/$65BC`) go to a
   copy in `ext.asm` with one NOP more, and both CIA latches become 130 cycles (`$81` at `$65CD`/`$65D2`;
   the PAL values are 63-1 / 2x63-1). The tail of the sync (`$65ED`) is re-timed so timer B starts on the same
   cycle relative to the raster. Result: the NMI jitter stub is entered at a constant cycle, every 130 cycles.
2. **The real killer was the odd line count, not badline stalls.** My first diagnosis (an NMI served late behind
   the badline IRQs at lines 51/59) was wrong. NTSC has 263 lines, so a 2-line NMI grid slides one line against
   the raster every frame, and in every second frame the NMI lands in a place the code was never built for.
   PAL has 312 lines, an even number, so the grid never moves. Fix: once per frame (bottom border) one NMI
   interval is 3 lines instead of 2: 131 x 130 + 65 = 17095 cycles = exactly one NTSC frame.
   * The NMI handler is 100 of its 130 cycles and acknowledges the CIA only through the dummy read of the
     `RTI` at `$DD0C`. Any code added to the normal NMI path makes it overrun and every second NMI is lost
     (the first attempt did that: NMIs every 4 lines, the machine died within a second). So the normal
     path only got `JMP $6C0C` (a pass-through to `$DD0C`, +3 cycles), and the line-`$F8` IRQ (hook at `$6991`)
     changes **one byte** (the low byte of that `JMP`, ZP `$0032`) to send exactly two NMIs through
     `act1` (both latches to 195 cycles) and `act2` (back to 130). A one-byte store is atomic, a two-byte patch is
     not (that bug crashed the first version).
3. **`SEI` before the decruncher**, which the original lacks (its decruncher lives in the stack page).
   In the rebuilt loader the image is copied in with IRQs off anyway.
4. **Pace.** The script and the tune tick once per frame inside the line-`$F8` IRQ, so 60 Hz NTSC runs them
   fast. Every 16th frame that block is skipped (`skip6` at `$6C70`, patched in at `$67FD`). Measured end to end:
   PAL 107.4 s, NTSC unskipped 100.9 s, NTSC with every 16th frame skipped 108.0 s. (Skipping every 6th, the
   naive 60-to-50 Hz, gave 120 s: part of the timeline does not run off the frame count.)
5. **PAL/NTSC detection** (`init_ntsc` at `$6D40`, replacing `JSR $6500` at `$6A13`): on a PAL machine
   (`$D011` bit 7 set with `$D012` >= `$10`) it writes the original bytes back (table `pal_tab`, generated by
   `patch.py`), on NTSC it fills the pages `$6E-$81` with `JMP $002B` (a counter that wrapped lands in a
   harmless page: run only the ZP tail). The PAL path is the original code plus the `$6C0C` pass-through.
6. A bug the old code had unnoticed: jitter stub 1 at `$6689` was a border-flash placeholder
   with the wrong delay; replaced, and spare stubs for counters 13-15 added.

What did **not** work, so nobody repeats it: shifting the NMI phase earlier, skip stubs on wrapped
counter pages, a 130-cycle timer B alone, and `exomizer sfx` on the patched image (it does not boot, probably
because the demo depends on what the original decruncher leaves in zero page/stack). Also my earlier `init_ntsc`
fill loop assembled `sta $0002` as a zero-page store (use `sta.abs` for self-modified operands).

Not done: a real-hardware test (only VICE x64sc), and the one-frame text scramble around 21 s NTSC (the typed
text is distorted for a frame before the left-shift wobble into the counter scene) was not compared frame by frame with
the original on PAL; the wobble itself appears on PAL too.

## Tools in `ntsc-port/`

| File | What |
|---|---|
| `make.sh` | `patch.py` + `build.sh` -> `../the end is 2023 (NTSC+PAL).prg` |
| `patch.py` | byte patches on `img_0200.bin`, assembles `ext.asm`, writes `img_ntsc.bin` and `pal_tab.asm` |
| `ext.asm` | NTSC delay routine, sync tail, frame-stretch hook, frame skip, PAL/NTSC init |
| `loader.asm` / `build.sh` | KickAssembler relocator loader |
| `probe.sh prg ntsc` | line/cycle at each hit of the NMI ZP code (shows the constant-cycle lock) |
| `jit.sh prg ntsc` | counter pages the NMI jumps to |
| `sheet.sh prg ntsc out.png secs...` | screenshot contact sheet |
