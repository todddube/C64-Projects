//==================================================================
// fx_classic.asm - the four original effects
//   DIAGONAL WEAVE, ASCII FIRE, PLASMA, MATRIX RAIN
// by RetroDubTRVA. Imported by ascii_hybrid.asm; not buildable alone.
// Each effect has init_x (once, screen already cleared by the shell)
// and x_frame (every frame). The shell owns timers, labels and wipes.
//==================================================================

//==================================================================
// PART 1 - DIAGONAL WEAVE
// Static character weave, colours = pal[ xs[c] + rowv[r] ] where
// xs[c] = (3c + t) & 127 and rowv[r] = 3r & 127: diagonal bands that
// slide as t advances. The routines update ONE PARITY OF ROWS PER FRAME
// (30 Hz), 480 cells x 17 cycles = 8.2K cycles, starting at line 250 so the
// writes stay ahead of the beam.
//==================================================================
init_diag:
    lda #<diag_screen
    sta sptr
    lda #>diag_screen
    sta sptr+1
    lda #<SCREEN
    sta dptr
    lda #>SCREEN
    sta dptr+1
    ldx #$04
    jsr copy_pages
    lda #<pal_diag
    sta sptr
    lda #>pal_diag
    sta sptr+1
    jsr copy_pal
    ldx #23
!:  lda rowmul3,x
    and #$7f
    sta rowv,x
    dex
    bpl !-
    lda #$00
    sta t1
    rts

diag_frame:
    lda t1                      // xs[c] = (3c + t1) & 127
    sta a1
    ldx #$00
!:  lda a1
    and #$7f
    sta xs,x
    lda a1
    clc
    adc #$03
    sta a1
    inx
    cpx #40
    bne !-
    lda t1
    clc
    adc #$02
    sta t1
    jmp cf_dispatch

// cf_dispatch - run the even or odd row routine by frame parity
cf_dispatch:
    lda frame
    and #$01
    bne !+
    jmp cf_even
!:  jmp cf_odd

//==================================================================
// colour-field routines. Per cell: lda xs+c / adc rv / tay / lda pal,y /
// sta COLOR+. Sums never exceed 254 so the carry stays clear after the
// one clc.
//==================================================================
.macro CFRows(par) {
    clc
    .for (var r = par; r < 24; r += 2) {
        lda rowv + r
        sta rv
        .for (var c = 0; c < 40; c++) {
            lda xs + c
            adc rv
            tay
            lda pal,y
            sta COLOR + r*40 + c
        }
    }
    rts
}
cf_even:
    CFRows(0)
cf_odd:
    CFRows(1)

//==================================================================
// PART 2 - FIRE
// Heat map 20 x 12 (values 0..15) at `heat`, row stride 24, column c at
// index c+1 (padding either side stays 0), a 13th row at the bottom is
// the random seed. One tick = 3 frames, one slice of 4 heat rows per
// frame: simulate (new = ftab[left + 2*mid + right] of the row below),
// then draw those rows as 2x2 characters: top pair = ramp[h], bottom
// pair = ramp[h-1] (softens the blocks), colours the same way.
//==================================================================
init_fire:
    lda #$20
    jsr fill_screen
    lda #$00
    jsr fill_color
    ldx #$00                    // clear the heat map (13*24 = 312 bytes)
    lda #$00
!:  sta heat,x
    sta heat+$38,x              // overlaps; covers $c438..$c537
    inx
    bne !-
    lda #$00
    sta fslice
    rts

fire_frame:
    ldx fslice
    cpx #$02
    bne ff_sim
    // last slice: seed the bottom row before row 11 reads it
    ldy #20
seed_loop:
    jsr rand
    and #$0f
    cmp #$03
    bcs seed_hot
    lda #$00                    // cold gap
seed_hot:
    sta heat + 12*24,y
    dey
    bne seed_loop               // y = 20..1 = columns 0..19
ff_sim:
    lda fslice
    asl
    asl
    sta frow
    lda #$04
    sta fcnt
!:  ldx frow
    jsr sim_row
    inc frow
    dec fcnt
    bne !-
    jsr fire_draw               // draw the same rows
    inc fslice
    lda fslice
    cmp #$03
    bcc !+
    lda #$00
    sta fslice
!:  rts

// sim_row - X = heat row 0..11, computed from row X+1
sim_row:
    lda ft_hi,x                 // pick this row's cooling table
    sta sr_tab+2
    lda heat_lo+1,x
    sta hn
    lda heat_hi+1,x
    sta hn+1
    lda heat_lo,x
    sec
    sbc #$01                    // hp = row base - 1 (store at y = c+2)
    sta hp
    lda heat_hi,x
    sbc #$00
    sta hp+1
    ldy #$00
sr_loop:
    lda (hn),y                  // left  (index c)
    iny
    clc
    adc (hn),y                  // mid   (index c+1)
    adc (hn),y                  // mid again (sum <= 60, no carry)
    iny
    adc (hn),y                  // right (index c+2)
    tax
sr_tab:
    lda ftab_hot,x              // operand's high byte is set per row (cooling band)
    sta (hp),y                  // index (c+2)-1 = c+1
    dey                         // y = c+1: the next column's c
    cpy #20
    bne sr_loop
    rts

// fire_draw - draw the 4 heat rows of slice `fslice` as 2x2 characters:
// top pair = chT[h], bottom pair = chB[h] (one level cooler, softens the
// blocks), colours coT / coB. A loop, not unrolled: ~95 cycles a cell,
// 80 cells a slice = ~7.6K cycles (the unrolled version was 9K of code).
// Pointers: hn = heat row (column 0 at +1), sptr/dptr = the two screen
// rows, hp/rptr = the two colour rows.
fire_draw:
    lda fslice
    asl
    asl
    sta frow
    lda #$04
    sta fcnt
fd_row:
    ldx frow
    lda heat_lo,x
    clc
    adc #$01
    sta hn
    lda heat_hi,x
    adc #$00
    sta hn+1
    txa
    asl
    tax                         // screen row 2 * heat row
    lda scr_lo,x
    sta sptr
    sta hp
    lda scr_hi,x
    sta sptr+1
    clc
    adc #$d4
    sta hp+1
    lda scr_lo+1,x
    sta dptr
    sta rptr
    lda scr_hi+1,x
    sta dptr+1
    clc
    adc #$d4
    sta rptr+1
    lda #$00
    sta tmp2                    // heat column 0..19
fd_cell:
    ldy tmp2
    lda (hn),y
    tax                         // X = heat 0..15
    tya
    asl
    tay                         // Y = 2 * column
    lda chT,x
    sta (sptr),y
    iny
    sta (sptr),y
    lda chB,x
    sta (dptr),y
    dey
    sta (dptr),y
    lda coT,x
    sta (hp),y
    iny
    sta (hp),y
    lda coB,x
    sta (rptr),y
    dey
    sta (rptr),y
    inc tmp2
    lda tmp2
    cmp #20
    bne fd_cell
    inc frow
    dec fcnt
    bne fd_row
    rts

//==================================================================
// PART 3 - PLASMA
// colour = pal[ xs[c] + rowv[r] ]; xs and rowv are each half the sum of
// two sines that drift at different speeds. Character: the checkerboard
// $66 everywhere (dither). Built every frame (~2.5K cycles), drawn on
// alternating row parity like part 1.
//==================================================================
init_plasma:
    lda #$66
    jsr fill_screen
    lda #<pal_plasma
    sta sptr
    lda #>pal_plasma
    sta sptr+1
    jsr copy_pal
    lda #$00
    sta t1
    sta t2
    sta t3
    sta t4
    rts

plasma_frame:
    // xs[c] = (sin(6c + t1) + sin(3c + t2)) / 2
    lda t1
    sta a1
    lda t2
    sta a2
    ldx #$00
!:  ldy a1
    lda sin128,y
    ldy a2
    clc
    adc sin128,y
    lsr
    sta xs,x
    lda a1
    clc
    adc #$06
    sta a1
    lda a2
    clc
    adc #$03
    sta a2
    inx
    cpx #40
    bne !-
    // rowv[r] = (sin(7r + t3) + sin(4r + t4)) / 2
    lda t3
    sta a1
    lda t4
    sta a2
    ldx #$00
!:  ldy a1
    lda sin128,y
    ldy a2
    clc
    adc sin128,y
    lsr
    sta rowv,x
    lda a1
    clc
    adc #$07
    sta a1
    lda a2
    clc
    adc #$04
    sta a2
    inx
    cpx #24
    bne !-
    lda t1
    clc
    adc #$03
    sta t1
    lda t2
    sec
    sbc #$02
    sta t2
    inc t3
    lda t4
    clc
    adc #$02
    sta t4
    jmp cf_dispatch

//==================================================================
// PART 4 - RAIN + SCROLLER
// Per column: a head row (negative = waiting above the screen), a speed
// divider and a counter. When the counter hits 0 the head steps one row:
// new random character in white at the head, then the cells behind it
// are recoloured light green (-1), green (-3), dark grey (-6) and erased
// (-9). Row 24 is a hard scroller one character every 3rd frame with a
// colour ring rolling along it.
//==================================================================
init_rain:
    lda #$20
    jsr fill_screen
    lda #$00
    jsr fill_color
    ldx #39
!:  jsr rand
    and #$1f
    eor #$ff                    // -32..-1
    sta rhead,x
    jsr rand
    and #$03
    clc
    adc #$01                    // speed divider 1..4
    sta rspd,x
    jsr rand                    // random starting phase 1..4: columns must not
    and #$03                    // all step on the same frame (every 12th frame
    clc                         // would cost ~19K cycles and overrun NTSC's 17K)
    adc #$01
    sta rcnt,x
    dex
    bpl !-
    lda #$00
    sta spos
    sta scnt
    sta cyc
    ldy #39                     // bottom line starts blank
    lda #$20
!:  sta SCREEN+24*40,y
    dey
    bpl !-
    rts

rain_frame:
    ldx #39
rf_col:
    stx rcol
    dec rcnt,x
    bne rf_next
    lda rspd,x
    sta rcnt,x
    inc rhead,x
    lda rhead,x
    sta rh
    bmi rf_next                 // still waiting above the screen
    cmp #34                     // trail fully gone: wait above the screen
    bcc rf_draw
    jsr rand
    and #$0f
    eor #$ff
    ldx rcol
    sta rhead,x
    jmp rf_next
rf_draw:
    jsr rand                    // head: random character, white
    and #$3f
    sta rch
    lda rh
    jsr rp_addr
    bcs !+
    ldy #$00
    lda rch
    sta (rptr),y
    lda #$01
    jsr rp_col
!:  lda rh                      // -1: light green
    sec
    sbc #$01
    jsr rp_addr
    bcs !+
    lda #$0d
    jsr rp_col
!:  lda rh                      // -3: green
    sec
    sbc #$03
    jsr rp_addr
    bcs !+
    lda #$05
    jsr rp_col
!:  lda rh                      // -6: dark grey
    sec
    sbc #$06
    jsr rp_addr
    bcs !+
    lda #$0b
    jsr rp_col
!:  lda rh                      // -9: erase
    sec
    sbc #$09
    jsr rp_addr
    bcs !+
    ldy #$00
    lda #$20
    sta (rptr),y
!:
rf_next:
    ldx rcol
    dex
    bmi rf_cols_done
    jmp rf_col
rf_cols_done:

    // scroller on row 24
    inc scnt
    lda scnt
    cmp #$03
    bcc rf_color
    lda #$00
    sta scnt
    ldx #$00
!:  lda SCREEN+24*40+1,x
    sta SCREEN+24*40,x
    inx
    cpx #39
    bne !-
    ldx spos
    lda scrolltext,x
    cmp #$ff
    bne !+
    ldx #$00
    stx spos
    lda scrolltext
!:  sta SCREEN+24*40+39
    inc spos
rf_color:
    inc cyc
    ldx #39
!:  txa
    clc
    adc cyc
    and #$0f
    tay
    lda ring16,y
    sta COLOR+24*40,x
    dex
    bpl !-
    rts

// rp_addr - A = row; C set if off the field, else rptr = screen cell
rp_addr:
    cmp #24
    bcs rpa_out
    tax
    lda scr_lo,x
    clc
    adc rcol
    sta rptr
    lda scr_hi,x
    adc #$00
    sta rptr+1
    clc
rpa_out:
    rts

// rp_col - A = colour for the cell rptr addresses (moves rptr to colour RAM)
rp_col:
    sta rtmp
    lda rptr+1
    clc
    adc #$d4
    sta rptr+1
    ldy #$00
    lda rtmp
    sta (rptr),y
    rts


//------------------------------------------------------------------
// data
//------------------------------------------------------------------
rowmul3: .fill 24, i*3
heat_lo: .fill 13, <(heat + i*24)
heat_hi: .fill 13, >(heat + i*24)

// Sine table 0..127, 256 steps
sin128: .fill 256, round(63.5 + 63.5*sin(toRadians(i*360/256)))

// Colour ring (16 entries) used by the intro wash and the scroller
.var ringl = List().add($06,$0e,$03,$01,$0d,$07,$01,$07,$0a,$02,$04,$06,$0b,$0c,$0f,$0e)
ring16: .fill 16, ringl.get(i)

// Plasma palette: 16-colour ring, 8 sum-units per colour, two laps
.var pring = List().add($0b,$06,$0e,$03,$0d,$07,$01,$07,$0a,$08,$02,$04,$06,$0e,$03,$0e)
pal_plasma: .fill 256, pring.get(floor(i/8) - 16*floor(i/128))

// Diagonal palette: the 13-colour gradient from demo_ascii.asm
.var grad = List().add($01,$07,$0f,$0a,$0c,$04,$0b,$06,$06,$04,$0c,$0a,$03)
pal_diag: .fill 256, grad.get(floor(i/4) - 13*floor(floor(i/4)/13))

// Fire: sum (0..60) -> new heat; 15 levels of ramp
// Cooling tables, one page each so only the high byte differs: the top
// rows cool hard (flame tips), the bottom ones barely at all.
.align 256
ftab_cool: .fill 64, floor(i*0.20)
.align 256
ftab_mid:  .fill 64, floor(i*0.235)
.align 256
ftab_hot:  .fill 64, floor(i*0.25 + 0.08)
ft_hi: .fill 12, (i < 4 ? >ftab_cool : (i < 8 ? >ftab_mid : >ftab_hot))
.var chramp = List().add($20,$2e,$2c,$3a,$3b,$2b,$3d,$2a,$25,$23,$26,$24,$66,$66,$a0,$a0)
.var coramp = List().add($00,$00,$09,$09,$02,$02,$02,$08,$08,$08,$07,$07,$07,$07,$01,$01)
chT: .fill 16, chramp.get(i)
chB: .fill 16, chramp.get(max(i-1, 0))
coT: .fill 16, coramp.get(i)
coB: .fill 16, coramp.get(max(i-1, 0))

// Diagonal weave screen: mirrored '\' '/' strokes, 24 rows + blank row
.var dscr = List()
.for (var r = 0; r < 25; r++) {
    .for (var c = 0; c < 40; c++) {
        .var m = c
        .if (c >= 20) .eval m = 39 - c
        .var v = floor((m + r) / 3)
        .eval dscr.add(r == 24 ? $20 : (v - 2*floor(v/2) == 0 ? $4d : $4e))
    }
}
diag_screen:
    .fill 1000, dscr.get(i)
    .fill 24, $20


// Scroll text for the rain demo, $ff terminated
scrolltext:
    .text "                                        "
    .text "ASCII HYBRID BY RETRODUBTRVA ... NINE TEXT MODE DEMOS AND TWENTY "
    .text "SID TUNES ON ONE DISK ... N / P STEP THE DEMOS, T CHANGES THE TUNE, "
    .text "A CYCLES EVERYTHING, RUN/STOP GOES BACK TO THE MENU ... "
    .text "GREETINGS TO EVERYONE WHO STILL MAKES ART FROM 256 CHARACTERS ...   "
    .byte $ff
