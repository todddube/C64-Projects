//==================================================================
// fx_life.asm - GAME OF LIFE (imported by ascii_hybrid.asm)
// by RetroDubTRVA
//
// Conway's Life on the 40 x 24 text screen, wrapping at the edges (a
// torus), '#' for a live cell. Two 26 x 42 buffers (LIFEA / LIFEB) hold the
// generation with one padding row above and below and one padding column
// either side. Each pass of life_wrap copies the opposite edge into that
// padding, so the neighbour sums need no edge tests.
//
// One generation = 8 slices of 3 rows (one slice per frame) + 1 frame for
// the buffer swap and edge copy: 9 frames, 6-7 generations a second on
// NTSC. A slice is 120 cells x ~90 cycles = ~11K cycles. Each cell reads
// its 8 neighbours with (zp),y loads, doubles the sum, ORs in its own state
// and looks the answer up in lrule[n*2+cell]; that one byte is written to
// the next buffer AND turned into the screen character.
// Reseeds with a ~25 % random soup whenever the demo timer ends.
//==================================================================
init_life:
    lda #<LIFEA                 // clear both buffers (9 pages cover 2184 bytes)
    sta sptr
    lda #>LIFEA
    sta sptr+1
    ldx #$09
    lda #$00
il_pg:
    ldy #$00
!:  sta (sptr),y
    iny
    bne !-
    inc sptr+1
    dex
    bne il_pg
    sta lbuf
    sta lslice
    sta lgen
    // seed rows 0..23 of buffer A (stored at row+1), draw them, colour them
    ldx #$00
il_row:
    stx lrow
    lda lrl+1,x                 // buffer A row r+1; (ldst),y with y = column+1
    sta ldst
    lda lrh+1,x
    sta ldst+1
    lda scr_lo,x                // screen row - 1
    sec
    sbc #$01
    sta lsc
    lda scr_hi,x
    sbc #$00
    sta lsc+1
    ldy #$01
il_cell:
    jsr rand
    and #$03
    bne il_dead
    lda #$01
    sta (ldst),y
    lda #$23                    // '#'
    sta (lsc),y
    jmp il_nx
il_dead:
    lda #$20
    sta (lsc),y
il_nx:
    iny
    cpy #41
    bne il_cell
    ldx lrow
    inx
    cpx #24
    bne il_row
    // colour: diagonal bands through the ring
    lda #$00
    sta lrow
il_col:
    ldx lrow
    lda scr_lo,x
    sta lsc
    lda scr_hi,x
    clc
    adc #$d4
    sta lsc+1
    lda lrow_x3,x
    sta tmp
    ldy #39
!:  tya
    clc
    adc tmp
    and #$0f
    tax
    lda ring16,x
    sta (lsc),y
    dey
    bpl !-
    inc lrow
    lda lrow
    cmp #24
    bne il_col
    jmp life_wrap_cur           // pad the seeded buffer

life_frame:
    lda lslice
    cmp #$08
    bcs lf_swap
    sta tmp                     // rows 3*slice .. +2
    asl
    clc
    adc tmp
    sta lrow
    lda #$03
    sta lcnt
lf_rows:
    ldx lrow
    jsr life_row
    inc lrow
    dec lcnt
    bne lf_rows
    inc lslice
    rts
lf_swap:
    lda lbuf
    eor #$01
    sta lbuf
    inc lgen
    lda #$00
    sta lslice
life_wrap_cur:                  // copy the wrap-around edges of the current buffer
    lda lbuf
    beq !+
    lda #26
!:  sta tmp                     // offset of the current buffer in lrl/lrh
    ldx #$01
lw_row:
    txa
    clc
    adc tmp
    tay
    lda lrl,y
    sta lpm
    lda lrh,y
    sta lpm+1
    ldy #40                     // column 39 -> left padding
    lda (lpm),y
    ldy #$00
    sta (lpm),y
    ldy #$01                    // column 0 -> right padding
    lda (lpm),y
    ldy #41
    sta (lpm),y
    inx
    cpx #25
    bne lw_row
    ldx tmp                     // row 24 -> row 0, row 1 -> row 25
    lda lrl+24,x
    sta lpu
    lda lrh+24,x
    sta lpu+1
    lda lrl,x
    sta lpm
    lda lrh,x
    sta lpm+1
    ldy #41
!:  lda (lpu),y
    sta (lpm),y
    dey
    bpl !-
    lda lrl+1,x
    sta lpu
    lda lrh+1,x
    sta lpu+1
    lda lrl+25,x
    sta lpm
    lda lrh+25,x
    sta lpm+1
    ldy #41
!:  lda (lpu),y
    sta (lpm),y
    dey
    bpl !-
    rts

// life_row: X = row 0..23. Computes the next generation of that row.
life_row:
    lda lbuf
    beq lr_a
    lda #26                     // current = B, next = A
    sta tmp
    lda #$00
    sta tmp2
    beq lr_go
lr_a:
    lda #$00                    // current = A, next = B
    sta tmp
    lda #26
    sta tmp2
lr_go:
    txa
    clc
    adc tmp
    tay                         // Y = current-buffer row index of the row above
    lda lrl,y
    sta lpu
    lda lrh,y
    sta lpu+1
    lda lrl+1,y
    sta lpm
    lda lrh+1,y
    sta lpm+1
    lda lrl+2,y
    sta lpd
    lda lrh+2,y
    sta lpd+1
    txa
    clc
    adc tmp2
    tay
    lda lrl+1,y                 // next buffer, this row
    sta ldst
    lda lrh+1,y
    sta ldst+1
    lda scr_lo,x                // screen row - 1: (lsc),y with y = column + 1
    sec
    sbc #$01
    sta lsc
    lda scr_hi,x
    sbc #$00
    sta lsc+1
    ldy #$00
lc_cell:
    lda (lpu),y                 // up-left
    clc
    adc (lpm),y                 // left
    adc (lpd),y                 // down-left
    iny
    adc (lpu),y                 // up
    adc (lpd),y                 // down
    iny
    adc (lpu),y                 // up-right
    adc (lpm),y                 // right
    adc (lpd),y                 // down-right
    asl                         // n * 2
    dey
    ora (lpm),y                 // | own state
    tax
    lda lrule,x
    sta (ldst),y
    tax
    lda lchar,x
    sta (lsc),y
    cpy #40
    bne lc_cell
    rts

// buffer row addresses: A rows 0..25 then B rows 0..25
lrl: .fill 26, <(LIFEA + i*42)
     .fill 26, <(LIFEB + i*42)
lrh: .fill 26, >(LIFEA + i*42)
     .fill 26, >(LIFEB + i*42)
.function lifeRule(i) {
    .var n = floor(i / 2)
    .var c = i - 2*n
    .return ((c == 1 && (n == 2 || n == 3)) || (c == 0 && n == 3)) ? 1 : 0
}
lrule:  .fill 18, lifeRule(i)
lchar:  .byte $20, $23
lrow_x3: .fill 24, i*3
