# KICKASS MEGADEMO

By **RetroDubTRVA**. The eleven KickAssembler example projects (`kickass_examples/`), each grown into
an effect scene, plus two bonus 3D scenes, in one 27 KB file. NTSC first; PAL is detected.

![menu](../../docs/screenshots/megademo.png)

| # | Example | Scene | What it does |
|---|---|---|---|
| 1 | Music IRQ | copper bars | seven bars on a turning ring, border to border, kicked by every new note |
| 2 | Scripting | tunnel | angle and depth of all 840 cells computed by the assembler; the 6502 adds the time |
| 3 | Functions, multilabels, fill | 40 balls | 8 sprites reused by five IRQs, sorted and coloured by depth |
| 4 | Converting graphics | LED wall | the GIF font, one lamp per pixel, two screens flipped |
| 5 | Scoping | DYCP | 40 letters drawn into the charset, each at its own height, three waves |
| 6 | PseudoCommands | plasma | 49 dithered shades of four colours, a sideways shift per row |
| 7 | Preprocessor | fire | `-define BLUEFIRE` builds the blue one |
| 8 | Namespaces and libraries | tech-tech | a logo bent on every raster line with `$d016` and `$d018` |
| 9 | PSID import | spectrum analyser | reads the real SID register stream of whatever tune plays |
| 0 | Koala import | water | the picture with a per-line `$d016` ripple |
| - | Floyd-Steinberg | colour flow | the dithered camel stands still, its colours move in rings |
| F | Bonus 1 | fireworks | shells of 48 sparks with burning trails, reflected in the bay |
| C | Bonus 2 | the cube | real-time shaded 3D and its mirror image in rippling water |

![fireworks](../../docs/screenshots/megademo-fireworks.png)
![the cube](../../docs/screenshots/megademo-cube.png)

Lesson 10's SID tune and lesson 11's ball sprite are in here too.

## Keys

| Key | In the menu | In a scene |
|---|---|---|
| CRSR up/down, joystick 2 | move the bar | |
| `RETURN`, `SPACE`, fire | start | `SPACE`: next scene |
| `1`-`9`, `0`, `-`, `F`, `C` | start that scene | jump to that scene |
| `T` | tour of all thirteen, 15 s each (also starts by itself after 25 s) | |
| `M` | next tune | next tune |
| `RUN/STOP` | goodbye card, reset to READY | back to the menu |

Tunes: **Drift** (original, `calm.asm`), Nightshift (Agemixer), 80's Ad (Fegolhuzz).

## Build

```
./build.sh                    # -> bin/kickmegademo.prg (needs exomizer: brew install exomizer)
./build.sh -define BLUEFIRE   # the other fire
./build.sh :scene=8           # goes straight to scene 8 (12 fireworks, 13 cube)
python3 ~/.claude/skills/c64-toolchain/scripts/c64.py run bin/kickmegademo.prg
```

The assembled image covers `$0801-$dfff`, RAM under the I/O area included, so only the crunched file
can be loaded. `c64.py build` alone makes a PRG that does **not** run.

Test hook: `./build.sh -define AUTOTEST :keys=TTKKTTKK...` presses key `KK` at time `TT` (hex, 16
frames each; key codes `K_UP`... in `kickmegademo.asm`). `:keys=1e16` plays the whole tour.

## How it works

`kickmegademo.asm` is the engine, `scenes.asm` and `scenes3d.asm` the scenes, `data.asm` tables, texts and graphics.

* **IRQ A**, line 252: video mode, music, state machine, keys, sprites, scroller. If it runs late it
  jumps straight into the next handler, so a long frame costs a few lines, not a frame.
* **IRQ K**: the scene's own line kernel or sprite multiplexer over rows 0-20, if it has one.
* **IRQ R**: at the seam it switches to the text screen, then draws the bars down to line 250. The
  curtain between scenes is this seam moving.
* **Main thread**: scene set-up behind the title card, and the heavy rendering.

**Bar kernel** (`BarGroups`): one colour per line, written in the horizontal blank, in groups of eight
lines with a separate line type for the badline. It resynchronises on `$d012` every line, so it needs
no stable raster, but it has no room for sprite DMA: sprites are parked before they reach the bars.

**SID shadow**: the players run with I/O banked out, so their writes land in the RAM under `$d400`; the
25 registers are then copied to the SID. The analyser reads them, and one volume fade works for every
tune. It is only right for players that write each register once a frame and never read the chip:
checked for these three with a 6502 simulator over 9000 frames each. Check any new tune the same way.

**Fireworks** (`scenes3d.asm`): a spark is a direction times a radius, and one step builds the 16
multiples of the radius, so nothing is multiplied per spark. A flight depends only on the shell's age,
so the eraser flies it again 14 steps later: long trails without a list of what was drawn. About 16
steps a second with two shells up.

**The cube**: rotation about two axes from sums of sine table values, perspective through a table of
1/z, back faces dropped, each face lit and filled with one of 49 dither patterns by unrolled stores.
Double buffered, about 15 pictures a second. The mirror image is every second line copied bottom up.

**The water** in both is one raster IRQ every four lines that moves `$d016`.

**PAL**: everything runs, but the bar kernel counts 65-cycle lines, so the bars slant slightly.

**Memory**: bank 1 has the text screen `$4000`, fonts `$5000`/`$5800`, the bonus scenes and the packed
Koala (`$6000`, unpacked into bank 3). Bank 2 has the camel (`$8400`, `$a000`). Bank 3 is the scenes' work area: screen
`$cc00`, and `$e000-$fbff`, built at run time. Tune stashes: `$8c00`, `$ba40`, `$d440` (under I/O).
`$0400-$07ff` holds the line buffers.

## Drift (`calm.asm`)

Original, written for this demo: Am9 - Fmaj7 - Cmaj7 - G6/9, 32 steps of 20 frames each (about 50 s
loop). Voice 1 is a soft pulse pad with PWM, voice 2 a plucked arpeggio with rests, voice 3 a triangle
echo three steps late; the pad and echo run through a low-pass filter whose cutoff drifts on a slow sine.
