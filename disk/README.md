# c64-projects.d81

By **RetroDubTRVA**. One disk image with an autostarting loader menu and eleven demos.

![menu](../docs/screenshots/diskmenu.png)

## Start

    LOAD"*",8,1

That is all: no `RUN`. In VICE, autostart the image (`x64sc -ntsc c64-projects.d81`); on an
Ultimate II+, mount it and type the line above.

## The menu

A chrome logo over raster bars, a parallax starfield, text that decrypts into place, a smooth
scroller, and a pixel dissolve into the demo you pick.

| Key | Entry | What it is |
|---|---|---|
| `1` | `kickmegademo` | its own menu and 13 effect scenes |
| `2` | `stardust` | space scroller |
| `3` | `spritemove` | boing balls |
| `4` | `hiresplasma` | hires plasma with open borders |
| `5` | `plasma` | colour plasma |
| `6` | `ascii hybrid` | text-mode demos; loads its SID tunes `t01`..`t20` from this disk |
| `7` | `spritro` | actraiser/Dustlayer's tutorial intro, turned into a shooter |
| `8` | `tetris` | Wiebo de Wit's Tetris, remastered; saves high scores to the disk |
| `9` | `galactic` | Galactic Rasterbar Power (Obliterator918/STRATE); never exits |
| `a` | `swinth` | 1985 line visualiser, reverse engineered |
| `b` | `the end is near` | a PAL 4K intro made to run on NTSC (not by RetroDubTRVA) |

Or move with the cursor keys / joystick 2 and press RETURN, SPACE or fire. RUN/STOP on the menu resets.

## Coming back

Every demo leaves with RUN/STOP (`galactic` needs RESET). Then `LOAD"*",8,1` again. Inside
`kickmegademo` and `ascii hybrid`, RUN/STOP first returns to their own menus.

## Notes

- Loading is plain KERNAL speed (about 400 bytes/s), so the large demos take over a minute. Use
  warp in VICE, or the Ultimate's turbo/fast-serial option.
- It is a D81 because the files do not fit on a D64 (664 blocks).
- Rebuild: `tools/make_disk.sh` (KickAssembler and `c1541`; the demos' `bin/` files must exist).
  `boot.asm` is the autostart file, `menu.asm` the menu.
