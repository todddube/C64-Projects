//==================================================================
// fx_gallery.asm - ASCII GALLERY (imported by ascii_hybrid.asm)
// by RetroDubTRVA
//
// Five pictures drawn from tiny bitmaps (INVADER, GHOST, HEART, SKULL and
// a C64 logo) at assembly time: every set pixel becomes a 2 x 2 block of '#'
// centred on the screen, with the picture's name on the bottom line. At run
// time a picture is revealed one row per two frames, held for about three
// seconds while a colour ring rolls down the rows, then the next one cuts in.
//==================================================================
.const NART = 5

init_gallery:
    lda #$00
    sta t1                      // picture index
    jsr gal_begin
    rts

gal_begin:                      // blank screen, caption, row counter and hold timer to 0
    lda #$20
    jsr fill_screen
    ldx t1
    lda gcap_lo,x
    sta sptr
    lda gcap_hi,x
    sta sptr+1
    ldy #39
!:  lda (sptr),y
    sta SCREEN+24*40,y
    dey
    bpl !-
    lda #$00
    sta t2
    sta t3
    lda #$01
    ldy #39
!:  sta COLOR+24*40,y           // the caption row stays white
    dey
    bpl !-
    rts

gallery_frame:
    lda t2
    cmp #24
    bcs gf_hold
    lda frame                   // reveal one row every second frame
    and #$01
    bne gf_color
    ldx t2
    jsr gal_row
    inc t2
    jmp gf_color
gf_hold:
    inc t3
    lda t3
    cmp #180
    bcc gf_color
    ldx t1                      // next picture
    inx
    cpx #NART
    bcc !+
    ldx #$00
!:  stx t1
    jmp gal_begin
gf_color:
    lda frame                   // rows roll through the colour ring
    lsr
    sta tmp
    ldx #23
gc_row:
    txa
    clc
    adc tmp
    and #$0f
    tay
    lda ring16,y
    pha
    lda scr_lo,x
    sta cptr
    lda scr_hi,x
    clc
    adc #$d4
    sta cptr+1
    pla
    ldy #39
!:  sta (cptr),y
    dey
    bpl !-
    dex
    bpl gc_row
    rts

// gal_row: X = row 0..24 -> copy that row of the current picture to the screen
gal_row:
    lda scr_lo,x
    sta sptr
    sta dptr
    lda scr_hi,x
    sta dptr+1
    sec
    sbc #>SCREEN                // row offset within a 1024-byte picture block
    sta sptr+1
    lda t1                      // + picture * 4 pages
    asl
    asl
    clc
    adc sptr+1
    clc
    adc #>gal_base
    sta sptr+1
    ldy #39
!:  lda (sptr),y
    sta (dptr),y
    dey
    bpl !-
    rts

// ---- the pictures ----
.var art = List()
.eval art.add(List().add("INVADER", 2, 2).add("..#.....#..", "...#...#...", "..#######..", ".##.###.##.", "###########", "#.#######.#", "#.#.....#.#", "...##.##..."))
.eval art.add(List().add("GHOST", 2, 2).add("...#####...", ".#########.", "###########", "##..###..##", "##..###..##", "###########", "###########", "###########", "###########", "##.##.##.##", "#...#.#...#"))
.eval art.add(List().add("HEART", 2, 2).add(".###...###.", "#####.#####", "###########", "###########", "###########", ".#########.", "..#######..", "...#####...", "....###....", ".....#....."))
.eval art.add(List().add("SKULL", 2, 2).add("..#######..", ".#########.", "###########", "##..###..##", "##..###..##", "###########", "####.#.####", ".#########.", "..#.#.#.#..", "..#.#.#.#..", "...#####..."))
.eval art.add(List().add("C64", 2, 2).add(".####..###.....#.", "#.....#.......##.", "#.....####...#.#.", "#.....#...#.#####", ".####..###.....#."))
.errorif art.size() != NART, "NART does not match the art list"

.align 256
gal_base:
.for (var k = 0; k < NART; k++) {
    .var a = art.get(k)
    .var h = a.size() - 3                       // entries 0..2 are name, sx, sy
    .var w = a.get(3).size()
    .var asx = a.get(1)
    .var asy = a.get(2)
    .var x0 = floor((40 - w*asx) / 2)
    .var y0 = floor((24 - h*asy) / 2)
    .var scr = List()
    .for (var i = 0; i < 1024; i++) .eval scr.add($20)
    .for (var r = 0; r < h; r++) {
        .for (var c = 0; c < w; c++) {
            .if (a.get(3 + r).substring(c, c + 1) == "#") {
                .for (var dy = 0; dy < asy; dy++) {
                    .for (var dx = 0; dx < asx; dx++) {
                        .eval scr.set((y0 + r*asy + dy)*40 + x0 + c*asx + dx, $23)
                    }
                }
            }
        }
    }
    .fill 1024, scr.get(i)
}

// captions: "  NAME   n/5  "
gcap_lo: .fill NART, <(gcap + i*40)
gcap_hi: .fill NART, >(gcap + i*40)
gcap:
.for (var k = 0; k < NART; k++) {
    .text center(art.get(k).get(0) + "    " + toIntString(k + 1) + "/" + toIntString(NART), 40)
}
