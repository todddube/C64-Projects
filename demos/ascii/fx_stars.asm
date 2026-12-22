//==================================================================
// fx_stars.asm - STARFIELD (imported by ascii_hybrid.asm)
// by RetroDubTRVA
//
// 48 stars in three speed classes (1, 2 and 4 units per frame, six units
// to a character column): slow ones are a dim '.', medium '+', fast a
// white '*'. Only a star that crosses into a new column touches the screen
// (erase the old cell, draw the new one), so the cost scales with the
// movement, about 4K cycles per frame, far under the NTSC budget. A star
// leaving the left edge re-enters on the right in a random row.
//==================================================================
.const NSTARS = 48

init_stars:
    ldx #NSTARS-1
is_next:
is_x:
    jsr rand
    cmp #240
    bcs is_x                    // x must be 0..239
    sta sx,x
is_r:
    jsr rand
    and #$1f
    cmp #24
    bcs is_r                    // row 0..23
    sta srow,x
    lda star_spd,x
    sta sspd,x
    dex
    bpl is_next
    rts

stars_frame:
    ldx #NSTARS-1
sf_loop:
    stx sidx
    lda sx,x
    tay
    lda div6,y
    sta tmp                     // old column
    lda #$00
    sta tmp2                    // wrapped?
    lda sx,x
    sec
    sbc sspd,x
    bcs sf_store
    sec                         // left the edge: x - speed + 240
    sbc #16
    inc tmp2
sf_store:
    sta sx,x
    tay
    lda div6,y
    cmp tmp
    bne sf_move
    lda tmp2
    beq sf_next                 // same column, nothing to draw
    lda div6,y
sf_move:
    sta rtmp                    // new column
    lda srow,x                  // erase the old cell
    tax
    jsr setrow2
    ldy tmp
    lda #$20
    sta (rptr),y
    ldx sidx
    lda tmp2
    beq sf_draw
    jsr rand                    // re-entered: pick a new row 0..23
    and #$1f
    cmp #24
    bcc !+
    sbc #24
!:  ldx sidx
    sta srow,x
sf_draw:
    lda srow,x
    tax
    jsr setrow2
    ldx sidx
    lda sspd,x
    tax
    ldy rtmp
    lda star_chr,x
    sta (rptr),y
    lda star_col,x
    sta (cptr),y
sf_next:
    ldx sidx
    dex
    bmi sf_done
    jmp sf_loop
sf_done:
    rts

div6:     .fill 256, floor(i/6)
star_spd: .fill NSTARS, (i - 3*floor(i/3) == 0 ? 1 : (i - 3*floor(i/3) == 1 ? 2 : 4))
star_chr: .byte 0, $2e, $2b, 0, $2a            // indexed by speed 1, 2, 4
star_col: .byte 0, 11, 12, 0, 1
