# KICKASS MEGADEMO

By **RetroDubTRVA**. All eleven KickAssembler example projects (`kickass_examples/`) folded into one
scene, NTSC first (PAL detected and handled).

Build and run:

```
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py build kickmegademo.asm
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py run bin/kickmegademo.prg
```

The first build takes a few seconds longer than usual: the camel is Floyd-Steinberg dithered by the
assembler's own script engine.

## The menu

After the title card the demo drops into a menu (ROM font, dark raster bars behind it). Page 1 is the
tour: what each pick is and which KickAssembler feature it shows; page 2 maps all eleven examples
and the lessons that were folded in.

| Key | In the menu | Inside a demo |
|---|---|---|
| `1` | Koala picture (example 10) | same |
| `2` | Floyd-Steinberg camel (example 11) | same |
| `3` | **Drift**, original ambient tune (`calm.asm`) | same |
| `4` | Nightshift (PSID import, example 09) | same |
| `5` | 80's Ad (SID tune from lesson 10) | same |
| `SPACE` | flip menu page | - |
| `RUN/STOP` | goodbye card, clean reset to READY | **back to the menu** |

From the lessons: the SID tune of lesson 10 (key 5) and the ball sprite of lesson 11 (two of the four
bouncing sprites). The lesson font (07-10b) was tried and dropped: unreadable at text size. The other
lessons are stand-alone drills that take over the machine; run them from their folders.

## Transitions

Every pick rolls a raster-bar curtain down over the picture (eased over 24 frames, text mode and
polled `$d021`/`$d020` bars under it), fades the SID volume out, swaps the picture or tune while the
screen is covered (a tune is copied back to `$1000` in 128-byte slices, colours in 120-byte slices,
one slice a frame), then rolls the curtain back up and fades the volume in. The demo opens that way
(title card, curtain up) and ends that way: RUN/STOP in the menu wipes the screen, the music fades, a goodbye
card shows, and the machine is handed back through the KERNAL reset vector. RESTORE does nothing.

## Where each example went

| # | Example | Here |
|---|---|---|
| 01 | MusicIrq | the IRQ chain; `#define DEBUG` shows music time as a red border |
| 02 | Simple Scripting | the assemble-time banner and sine printed by every build |
| 03 | Functions, multilabels, fill, virtual | `toD018()`, `sinus()`, the four 9-bit sine sprites, `!` labels, `virtual` buffers |
| 04 | Converting Graphics | `LoadPicture` of the 2x2 font gif, the 2x2 text printer |
| 05 | Scoping | the soft scroller lives in a `Scroller: { }` scope |
| 06 | PseudoCommands | `mov`, `mov16`, `pause` from `Libs/` (the 2x and 8x speed players are not used) |
| 07 | Preprocessor | `#if DEBUG` / `#if AUTOTEST` |
| 08 | Namespaces and libraries | `Libs/*.lib` through `#import "Libs/MyStdLibs.lib"` |
| 09 | PSID Import | `LoadSid("Nightshift.sid")`, tune 4 |
| 10 | Koala Import | `LoadBinary(..., BF_KOALA)`, picture 1 |
| 11 | Floyd-Steinberg | `floydSteinberg("camel.jpg")`, picture 2 |

The example sources shipped with `//` where KickAssembler needs `;` between statements and would not
assemble as written. The copies in `Libs/` and the code here use `;`.

## Frame (NTSC)

* **IRQ A**, line 252: video mode for the top of the screen, `music_play` (a PAL tune, so every sixth
  call is skipped on NTSC), state machine, keys, sprites, scroller. It has until line 48 (about 3800
  cycles); copies are sliced to 64 bytes a frame to stay inside that. Measured in VICE: IRQ R always
  enters on its expected line.
* **IRQ R**, three lines above the seam: switch to text mode at the end of the last picture line
  (sprites off for those three lines), then one `cpx $d012` wait per line down to line 250, writing
  `$d021`/`$d016`/`$d020` in the left border.

Memory: VIC bank 1 has the text screen `$4000`, Koala screen `$4400`, sprites `$4800`, 2x2 charset
`$5000`, bitmap `$6000`. Bank 2 has the camel screen `$8400`, sprites `$8800`, bitmap `$a000`. CPU
side: live tune `$1000`, code `$2400`, Koala colour RAM copy `$0c00`, Drift stash `$8c00`, Nightshift
stash `$c000` (nothing is loaded into `$d000-$dfff`).

## Drift (`calm.asm`)

Original, written for this demo: Am9 - Fmaj7 - Cmaj7 - G6/9, 32 steps of 20 frames each (about 50 s
loop). Voice 1 is a soft pulse pad with PWM, voice 2 a plucked arpeggio with rests, voice 3 a triangle
echo three steps late; the pad and echo run through a low-pass filter whose cutoff drifts on a slow sine.

## Test hook

`java -jar KickAss.jar kickmegademo.asm -define AUTOTEST` builds a version that walks the whole menu by
itself (2, 4, RUN/STOP, SPACE, 5, RUN/STOP, 1, RUN/STOP, RUN/STOP), for screenshot testing in VICE.
