// ===========================================================================
//  GALACTIC RASTERBAR POWER  -  code+gfx+music: Obliterator918/STRATE
//  Rebuildable KickAssembler source, reverse-engineered by RetroDubTRVA.
//  The original is in orig/; this is their work, kept with their credits.
// ===========================================================================
//
//  What it does
//  ------------
//  A multicolour bitmap of a galaxy with "raster bars" that are not colour
//  splits alone: on every raster line of the bar area the VIC bank ($dd00) is
//  switched between four copies of the picture - bank 0 the galaxy (bitmap0),
//  bank 2 a version ANDed with a mask (bitmap2, stars only), bank 1 another
//  (bitmap1), bank 3 a blank bitmap that shows the $d021 colour only - while
//  $d020/$d021 follow a colour table. A story is typed into a band across the
//  middle (row 9, text mode through the band), a credits scroller runs in row
//  24, and a tune plays. The sequencer cycles through four bar styles
//  (odd states set one up, even states run it for 18-20 s).
//
//  Memory (the whole image is $0801-$ede6, see the data files)
//  -----------------------------------------------------------
//   $0801 BASIC stub "10 SYS (49152)", story text, bar style D tables
//   $0c00 screen0 (bank 0 text screen: story band row 9, credits row 24)
//   $1000 tune (init $1000 / play $1003), credits texts        music.asm
//   $2000 bitmap0, $4000 bar tables, $4400 screen1, $6000 bitmap1
//   $8000 bar tables, $8400 screen2, $9000 picture screen+colour, more tables
//   $a000 bitmap2, $c000 code, $c400 screen3, $e000 6581 tune, $ed92 SID detect
//
//  How it runs
//  -----------
//  start ($c000) banks out BASIC/KERNAL ($01=$35), detects the SID model and
//  the video standard, builds the picture copies, then lives entirely in a
//  raster IRQ chain. No handler ever executes rti: each one ends with cli and
//  a jmp-to-self spin, the next raster IRQ interrupts the spin, and the stack
//  simply wraps. The chain per frame:
//    line $2a irq_frame      -> frame_bars (bar area) or frame_text (story)
//    line $38 irq_bars       -> bars_line, one table entry per raster line
//    line $74/$80 band top/bottom (story mode)   line $bb irq_text_end
//    frame_end: music (every 6th frame skipped on NTSC), sequencer
//    line $ec irq_credits_band, line $fa irq_credits_end -> back to line $2a
//  Lines that must be cycle exact go through stable_irq (double IRQ).
//
//  NTSC / PAL
//  ----------
//  detect_video looks for raster line $120 (PAL only). On NTSC (the default,
//  65-cycle lines, 60 Hz) it pads bars_line by 2 cycles per line, keeps the
//  every-6th-frame music skip and uses 60-frame seconds; on PAL it shortens
//  the band delays, disables the skip, uses 50-frame timing and patches
//  " PAL" into the credits text (which otherwise says "NTSC / 8580").
//
//  Quirks of the original (kept so the build stays byte-identical)
//  ---------------------------------------------------------------
//  - No keyboard handling: RUN/STOP never exits. RESTORE is worse than
//    untrapped: with the KERNAL out the NMI goes through RAM $fffa/$fffb,
//    which nothing ever sets, so it most likely crashes the demo.
//  - No handler executes rti; the stack pointer drops 3 bytes per IRQ and
//    wraps inside page 1 (harmless here, nothing else lives in $0100-$01ff).
//  - text_put_char writes colour RAM outside row 9 at columns 0, 1 and 39
//    ($da66/$da67 and $d990, picture cells), and story_finished's restore
//    of row 9 is dead code: the memfill right after paints it brown again.
//  - NTSC tempo: skipping every 6th tune call averages 49.9 calls/s but
//    gives a one-frame hiccup every 0.1 s.
//  - Frame budget on NTSC was not measured: the tune and the sequencer run
//    between about lines $c4 and $ec, the table updates between $fb and
//    $2a. A late IRQ would drop a frame, not crash.
//
//  Build
//  -----
//    python3 ~/.claude/skills/c64-toolchain/scripts/c64.py build main.asm
//  gives bin/main.prg, the unpacked image: byte-identical to the RAM the
//  original's decruncher produces (cmp it against orig/*.unpacked.prg). It
//  runs in VICE as is (autostart injects RAM, RUN does SYS 49152) but a
//  KERNAL load would write $d000-$dfff into the I/O chips, so for disk or
//  the Ultimate use the packed file that build.sh makes with exomizer:
//    ./build.sh              -> bin/main.prg + bin/galactic_rasterbar.prg
//  The source is generated: do not hand-edit main.asm or the data files,
//  change tools/regen_source.py (names, comments, region split) and rerun it
//  (see the docstring there). The code was separated from data by running
//  the original in VICE with tools/cov_loop.py; tools/code_entries.txt lists
//  the entry points it found.
// ===========================================================================
