//==================================================================
// fx_copper.asm - COPPER BARS (imported by ascii_hybrid.asm)
// by RetroDubTRVA
//
// The screen is solid blocks ($a0, reverse space) so colour RAM is the whole
// picture. Three seven-row bars (blue, red/yellow, green) ride three sines
// of different speeds; a bar's rows go dark -> bright -> dark through its
// ramp, later bars on top. 24 row colours are built, then each row is
// flood-filled: 24 x 40 stores, about 11K cycles a frame.
//==================================================================
init_copper:
    lda #$a0
    jsr fill_screen
    lda #$00
    sta t1
    sta t2
    sta t3
    rts

copper_frame:
    ldx #23                     // rows start black
    lda #$00
!:  sta rowv,x
    dex
    bpl !-
    lda t1
    clc
    adc #$02
    sta t1
    lda t2
    clc
    adc #$03
    sta t2
    lda t3
    clc
    adc #$01
    sta t3
    // bar 0 (blue), bar 1 (red/yellow), bar 2 (green)
    ldy t1
    ldx bsin,y
    ldy #$00
    jsr put_bar
    lda t2
    clc
    adc #85
    tay
    ldx bsin,y
    ldy #$07
    jsr put_bar
    lda t3
    clc
    adc #170
    tay
    ldx bsin,y
    ldy #$0e
    jsr put_bar
    ldx #23                     // flood-fill the 24 rows
cf_fill:
    lda scr_lo,x
    sta cptr
    lda scr_hi,x
    clc
    adc #$d4
    sta cptr+1
    lda rowv,x
    ldy #39
!:  sta (cptr),y
    dey
    bpl !-
    dex
    bpl cf_fill
    rts

// put_bar: X = top row, Y = offset of the bar's 7 colours in bar_ramp
put_bar:
    lda #$07
    sta rtmp
pb_l:
    lda bar_ramp,y
    sta rowv,x
    inx
    iny
    dec rtmp
    bne pb_l
    rts

bsin:     .fill 256, round(8.5 + 8.5*sin(toRadians(i*360/256)))   // top row 0..17
bar_ramp:
    .byte 6, 14, 3, 1, 3, 14, 6             // blue
    .byte 2, 8, 7, 1, 7, 8, 2               // red-yellow
    .byte 5, 13, 7, 1, 7, 13, 5             // green
