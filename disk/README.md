# c64-projects.d81

By **RetroDubTRVA**. One disk image with a loader menu and the featured demos:
`kickmegademo`, `stardust`, `spritemove`, `hiresplasma`, `plasma`, `spritro`, `galactic`.

![menu](../docs/screenshots/diskmenu.png)

- Start: autostart the image in VICE (`x64sc -ntsc c64-projects.d81`) or `LOAD"*",8` then `RUN`
  (Ultimate II+: mount the image and run `menu`).
- Press `1`-`7`. The menu loads the file with the KERNAL and starts it like `RUN`.
- Back to the menu: every demo leaves with RUN/STOP (a reset to READY, except `galactic`, which never
  exits: RESET). Then `LOAD"*",8` and `RUN`. Inside `kickmegademo` RUN/STOP first returns to its own menu.
- Loading is plain KERNAL speed (about 400 bytes/s: `kickmegademo` takes a little over a minute). In VICE
  use warp or `-virtualdev` drive traps; on an Ultimate turn on its turbo/fast-serial option.
- Rebuild: `tools/make_disk.sh` (needs KickAssembler and `c1541`; the demos' `bin/*.prg` must exist).
  The loader source is `menu.asm`.
- It is a D81 because the seven demos are about 820 blocks, more than a D64 holds (664).
