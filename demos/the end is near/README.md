# THE END IS 2023 — "the end is near"

A 4K intro ("THE END IS 2023 / A 4K DEMO / RELEASED AT X-2023") whose first card reads
**CYCLEBURNER**. It is not by RetroDubTRVA; there is **no source in this repo**, only the
4096-byte `.prg` (it came in with the "sutff" commit). This folder holds the file, what could
be recovered from it, and why it fails on NTSC.

## Files

| File | What |
|---|---|
| `the end is 2023.prg` | the original, untouched (moved here from `demos/`) |
| `ntsc-port/` | the NTSC port attempt: patch script, extension code, loader, measuring scripts (see the end of this file) |
| `unpacked_0000-6bff.bin` | RAM `$0000-$6BFF` captured at the decruncher's exit (`$69B9`). The program proper is `$0200-$6BFF`; `$0000-$01FF` is BASIC/KERNAL state, ignore it |
| `disasm_excerpts.txt` | VICE-monitor disassembly of the setup code, IRQ chain and helpers |
| `screenshots/` | contact sheets, 4-25 s, PAL (works) and NTSC (blank white) |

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

## What a real NTSC fix needs

Not just two constants. The calibration, the delay routine, the ZP and `$0100` stubs and every
raster-split in the IRQ chain (`$6765-$6998`) have to be re-timed for 65 cycles/line and 263
lines. Practical route: take `unpacked_0000-6bff.bin`, rebuild it as KickAssembler source
(`c64-disassembly` skill / Regenerator 2000, like `demos/Galactic Rasterbar`), add PAL/NTSC
detection, re-crunch with `exomizer sfx`. Until then it only runs
correctly on a PAL machine or `c64.py run "the end is 2023.prg" --pal` in VICE.

## NTSC port: status (work in progress, not working yet)

Everything is in `ntsc-port/`. The decrunched image (`img_0200.bin`, `$0200-$6BFF`) is patched by
`patch.py`, extended with `ext.asm` (assembled at `$6C00`) and wrapped by `loader.asm` (BASIC stub +
relocator, uncompressed, ~33 KB; `pal_relocator_baseline.prg` is the unpatched image through the
same loader and plays correctly on PAL, so the loader is faithful). `build.sh <image> <out.prg>`.
(Re-crunching with exomizer does not work: the demo depends on state the original decruncher leaves behind.)

**Done and verified in VICE x64sc NTSC**

* Raster/NMI lock: the three probe delays (`JSR $6609`) get one NOP more (65-cycle line), CIA1 timer B
  and CIA2 timer A latches become 65-1 / 2x65-1 (`$65CD`, `$65D2`). Measured: the NMI stub now runs
  at a constant cycle, every 130 cycles, line after line (`probe.sh`, `jit.sh`).
* Jitter stub 1 (a border-flash placeholder with the wrong delay) fixed; stubs for counters 13-15 added.
* `SEI` before decrunching (see above).

**Still failing: the demo runs for a few frames, then falls out to BASIC.** Cause, measured:

* The NMI code jumps to `$xx02` where `xx` is timer B's low byte, so the 12 stubs at `$0102-$0C02` cover a
  window of only ~12 cycles. The NMI has to be taken inside it.
* The raster IRQs at lines 51 and 59 are **badlines**. VIC DMA stalls the CPU until about cycle 54, so the IRQ
  entry (and its first instruction) finishes late, and an NMI that fell due meanwhile is served 17+ cycles late.
  Timer B has wrapped by then, the page is `$3D`/`$40`, the CPU runs into data or code and the demo dies.
  On PAL the same lines never line up like that (63-cycle line, NMI grid on even lines).
* Tried and rejected: shifting the NMI phase earlier (it moves the NMI into the badline stall, worse);
  skip stubs on the wrapped pages (the page after the wrap, `$4002`, is real demo code, reached by
  design: the script hijacks the NMI stack frame to `RTI` into `$4000`); timer B at 130 cycles so the
  wrapped pages are free RAM `$6E-$81` (the late NMI sometimes needs pages below `$6E`, which are demo code).

**What would work** (needs a redesign, not more byte patches):

1. Rebuild the image as KickAssembler source (`c64-disassembly` skill) so cycle counts and
   stubs can be regenerated, and
2. move the NMI to arrive *after* the badline stall (counter <= 3) and retime the ZP effect code and stubs
   (about 7 cycles later start) so the whole window sits after cycle 55, with real stubs for wrapped counters, or
3. make the IRQ entry at lines 51/59 NMI-aware (e.g. handle those two splits from the NMI chain).

Measuring scripts: `probe.sh` (LIN/CYC at `$0002`), `jit.sh` / `jitline.sh` (counter pages the NMI jumps
to), `sheet.sh` (contact sheet of screenshots over time).
