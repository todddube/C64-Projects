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

// Hardware registers (same names as C64-Standards/include/c64_constants.asm)
    .label VIC_CTRL1        = $d011
    .label VIC_RASTER       = $d012
    .label VIC_CTRL2        = $d016
    .label VIC_MEMSETUP     = $d018
    .label VIC_IRQ_STATUS   = $d019
    .label VIC_IRQ_ENABLE   = $d01a
    .label VIC_BORDER       = $d020
    .label VIC_BACKGROUND   = $d021
    .label SID_V1_FREQ_LO   = $d400
    .label SID_V1_FREQ_HI   = $d401
    .label SID_V1_PW_LO     = $d402
    .label SID_V1_PW_HI     = $d403
    .label SID_V1_CTRL      = $d404
    .label SID_V1_AD        = $d405
    .label SID_V1_SR        = $d406
    .label SID_V3_FREQ_LO   = $d40e
    .label SID_V3_FREQ_HI   = $d40f
    .label SID_V3_CTRL      = $d412
    .label SID_FILTER_LO    = $d415
    .label SID_FILTER_HI    = $d416
    .label SID_FILTER_CTRL  = $d417
    .label SID_VOLUME       = $d418
    .label SID_OSC3         = $d41b
    .label COLOUR_RAM       = $d800
    .label COLRAM_ROW9      = $d968
    .label COLRAM_ROW9_COL38 = $d98e
    .label COLRAM_ROW24     = $dbc0
    .label CIA1_ICR         = $dc0d
    .label CIA2_PRA         = $dd00
    .label CIA2_ICR         = $dd0d
    .label IRQ_VECTOR_LO    = $fffe
    .label IRQ_VECTOR_HI    = $ffff

// Zero-page variables
    .label cpu_port           = $01   // 
    .label cr_idx_up          = $03   // colour-RAM cycling index for the credits row (up)
    .label cr_idx_down        = $04   // colour-RAM cycling index for the credits row (down)
    .label music_skip         = $05   // frame counter 0..5: the tune call is skipped every 6th frame on NTSC (patched out on PAL)
    .label bars_a_idx         = $06   // index into bars_a_lookup for bar set A
    .label scroll_step        = $07   // scroll step per frame (1)
    .label text_col           = $0b   // column of the next story character in the band row
    .label text_timer         = $0c   // frames until the next story character ($3c NTSC / $32 PAL per char)
    .label text_pause         = $0d   // pause at the end of a story line ($b4 NTSC / $96 PAL frames)
    .label seq_timer          = $0e   // sequencer countdown (frames)
    .label seq_ticks          = $12   // sequencer ticks (seconds) in the current state
    .label seq_state          = $14   // sequencer state: $f1 wait, $f2 intro bars, $f3 story end, 1..8: odd = set up a bar style, even = run it
    .label seq_second         = $15   // frames per sequencer tick: $3c NTSC / $32 PAL = one second
    .label fade_count         = $16   // fade-out counter (non-zero while fading)
    .label bar_param_idx      = $17   // index into bar_params
    .label bar_anim_timer     = $18   // frames until the bar tables are swapped
    .label bar_anim_reload    = $19   // reload for bar_anim_timer: $25 NTSC / $20 PAL
    .label bars_d_idx_up      = $20   // bars_d lookup index, counting up
    .label bars_d_idx_down    = $21   // bars_d lookup index, counting down
    .label bars_b_idx         = $2a   // index into bars_b lookups
    .label tmp_colour2        = $42   // second $d020/$d021 colour of the current bar line
    .label tmp_bank2          = $82   // second $dd00 (VIC bank) value of the current bar line
    .label tmp_colour         = $fb   // $d020/$d021 colour of the current bar line
    .label tmp_bank           = $fc   // $dd00 (VIC bank) value of the current bar line
    .label bar_spread         = $fd   // bar spread (from bar_params / bar_spread_tab)
    .label bar_step           = $fe   // bar step: table index advance per raster line

// Self-modified operands and other addresses inside instructions or data lines
    .label text_ptr                 = $c23d   // operand of the lda at text_next_char: next story character
    .label text_ptr_hi              = $c23e
    .label band_delay1              = $c2bc   // delay operands, 2 less on PAL
    .label band_delay2              = $c2ea
    .label band_delay3              = $c2f7
    .label band_delay4              = $c34f
    .label band_delay5              = $c368   // 4 less on PAL
    .label band_delay6              = $c375
    .label bars_half_step           = $c81d   // operand of the adc after bars_mul_loop: bar_step/2
    .label bars_bank_tab_a          = $c85d   // operand: $dd00 table of the bar loop (4 copies)
    .label bars_bank_tab_a_hi       = $c85e
    .label bars_colour_tab_a        = $c862   // operand: colour table of the bar loop (4 copies)
    .label bars_colour_tab_a_hi     = $c863
    .label bars_bank_tab_b          = $c86c
    .label bars_bank_tab_b_hi       = $c86d
    .label bars_colour_tab_b        = $c871
    .label bars_colour_tab_b_hi     = $c872
    .label bars_bank_tab_c          = $c89d
    .label bars_bank_tab_c_hi       = $c89e
    .label bars_colour_tab_c        = $c8a2
    .label bars_colour_tab_c_hi     = $c8a3
    .label bars_jmp_lo              = $c8c1   // low byte of the jmp at the end of bars_line2, fed from bars_dispatch_tab
    .label bars_bank_tab_d          = $c8c9
    .label bars_bank_tab_d_hi       = $c8ca
    .label bars_colour_tab_d        = $c8ce
    .label bars_colour_tab_d_hi     = $c8cf
    .label bars_end_delay           = $c8ee   // delay before frame_end: $0c PAL, $0e NTSC
    .label credits_delay1           = $c91c   // delay operands, 2 less on PAL
    .label credits_delay2           = $c92e
    .label credits_delay3           = $c93b
    .label credits_delay4           = $c993
    .label credits_delay5           = $c9a0
    .label scroll_ptr               = $c9d3   // operand of scroll_fetch: next credits character
    .label scroll_ptr_hi            = $c9d4
    .label stable_vector_lo         = $cb01   // operand: where the second IRQ of stable_irq lands (stable_irq2, or stable_delay on PAL)
    .label stable_vector_hi         = $cb06
    .label stable_target1           = $cb2f   // operand of the jmp at the end of stable_irq
    .label stable_target1_hi        = $cb30
    .label stable_target2           = $cb41   // operand of the jmp at the end of stable_irq2
    .label stable_target2_hi        = $cb42
    .label memcopy_src              = $cb58   // memcopy source (operand)
    .label memcopy_src_hi           = $cb59
    .label memcopy_dst              = $cb5b   // memcopy destination (operand)
    .label memcopy_dst_hi           = $cb5c
    .label memand_src1              = $cb76
    .label memand_src1_hi           = $cb77
    .label memand_src2              = $cb79
    .label memand_src2_hi           = $cb7a
    .label memand_dst               = $cb7c
    .label memand_dst_hi            = $cb7d
    .label memfill_value            = $cb9d
    .label memfill_dst              = $cb9f
    .label memfill_dst_hi           = $cba0
    .label bar_update_target        = $cc01   // operand of the jmp at bar_update_hook
    .label bar_update_target_hi     = $cc02
    .label frame_handler            = $cd08   // operand of the jmp at irq_frame: frame_bars or frame_text
    .label frame_handler_hi         = $cd09
    .label music_skip_inc2          = $cd27
    .label credits_hook_jmp2        = $cd7c
    .label credits_hook_jmp3        = $cd7d
    .label bar_step_ptr             = $cf4a   // operand: next entry of bar_step_tab
    .label bar_step_ptr_hi          = $cf4b
    .label bar_spread_ptr           = $cf6b   // operand: next entry of bar_spread_tab
    .label bar_spread_ptr_hi        = $cf6c

#import "data_text.asm"
#import "music.asm"
#import "data_bitmaps.asm"
#import "data_tables.asm"
#import "music_alt.asm"

// ---------------------------------------------------------------------------
// Code. The routine at $0b30 and the SID detection at $ed92 live between data.
// ---------------------------------------------------------------------------

* = $0b30
update_bars_d:
    ldx bars_d_idx_up            // --- style D: two 24-cell runners along bars_d_lookup, writing bank/colour tables ---
    lda bars_d_lookup,x
    tax
    ldy #$18
L_0b38:
    lda #$00
    sta bars_d_colours,x
    lda #$03
    sta bars_d_banks,x
    inx
    dey
    bne L_0b38
    ldx bars_d_idx_down
    lda bars_d_lookup,x
    tax
    ldy #$18
L_0b4e:
    lda #$00
    sta bars_d_colours,x
    lda #$03
    sta bars_d_banks,x
    inx
    dey
    bne L_0b4e
    ldx bars_d_idx_up
    inx
    stx bars_d_idx_up
    lda bars_d_lookup,x
    tax
    ldy #$00
L_0b67:
    lda bars_d_pattern_colour,y
    sta bars_d_colours,x
    lda bars_d_pattern_bank,y
    sta bars_d_banks,x
    inx
    iny
    cpy #$18
    bne L_0b67
    ldx bars_d_idx_down
    dex
    stx bars_d_idx_down
    lda bars_d_lookup,x
    tax
    ldy #$00
L_0b84:
    lda bars_d_pattern_colour,y
    sta bars_d_colours,x
    lda bars_d_pattern_bank,y
    sta bars_d_banks,x
    inx
    iny
    cpy #$18
    bne L_0b84
    jmp hook_rts

* = $c000
start:
    sei                          // --- entry (SYS 49152) ---
    ldy #$7f
    sty CIA1_ICR                 // mask both CIAs' interrupts
    sty CIA2_ICR
    lda CIA1_ICR                 // and acknowledge any pending
    lda CIA2_ICR
    lda #$35                     // BASIC and KERNAL out, I/O in; no KERNAL IRQ from here on
    sta cpu_port
    jsr sid_detect               // SID model detection; may swap in the other tune and patch the credits
    lda #$00                     // memfill value 0
    sta memfill_value
    lda #$00
    sta memfill_dst
    lda #$e0
    sta memfill_dst_hi           // destination $e000
    ldx #$1f
    ldy #$40
    jsr memfill                  // wipe $e000-$ff3f: bank 3's bitmap is blank, so it shows $d021 only
    lda #$00
    sta CIA2_PRA                 // VIC bank 3 ($c000-$ffff)
    lda #$18
    sta VIC_CTRL2                // multicolour, 40 columns
    lda #$18
    sta VIC_MEMSETUP             // screen $c400, bitmap $e000 (within the bank)
    lda #$3b
    sta VIC_CTRL1                // bitmap mode, 25 rows, y-scroll 3
    lda #$00
    sta memand_src1
    lda #$20
    sta memand_src1_hi           // memand: bitmap2 = bitmap0 AND bitmap2 (masked copy of the picture)
    lda #$00
    sta memand_src2
    sta memand_dst
    lda #$a0
    sta memand_src2_hi
    sta memand_dst_hi
    ldx #$1f
    ldy #$40
    jsr memand                   // $a000-$bf3f &= $2000-$3f3f
    lda #$00
    sta memcopy_src
    lda #$90
    sta memcopy_src_hi           // copy picture_screen ($9000) -> screen3 ($c400), 1000 bytes
    lda #$00
    sta memcopy_dst
    lda #$c4
    sta memcopy_dst_hi
    ldx #$03
    ldy #$e8
    jsr memcopy
    lda #$00
    sta memcopy_src
    lda #$90
    sta memcopy_src_hi
    lda #$00
    sta memcopy_dst
    lda #$84
    sta memcopy_dst_hi           // ... -> screen2 ($8400)
    ldx #$03
    ldy #$e8
    jsr memcopy
    lda #$00
    sta memcopy_src
    lda #$90
    sta memcopy_src_hi
    lda #$00
    sta memcopy_dst
    lda #$04
    sta memcopy_dst_hi           // ... -> $0400 (bank-0 screen for bitmap0 whenever $d018 = $18)
    ldx #$03
    ldy #$e8
    jsr memcopy
    lda #$00
    sta memcopy_src
    lda #$90
    sta memcopy_src_hi
    lda #$00
    sta memcopy_dst
    lda #$44
    sta memcopy_dst_hi           // ... -> screen1 ($4400), 620 bytes
    ldx #$02
    ldy #$6c
    jsr memcopy
    lda #$e8
    sta memcopy_src
    lda #$93
    sta memcopy_src_hi
    lda #$00
    sta memcopy_dst
    lda #$d8
    sta memcopy_dst_hi           // picture_colram ($93e8) -> colour RAM $d800, 1000 bytes
    ldx #$03
    ldy #$e8
    jsr memcopy
    jsr music_init               // tune 0
    jsr init_screen0             // clear screen0, write the credits row, clear its colour RAM
    lda #$3c                     // $3c frames per story character (NTSC)
    sta text_timer
    lda #$b4                     // $b4 frame pause after a story line (NTSC)
    sta text_pause
    lda #$f1                     // sequencer state: waiting
    sta seq_state
    lda bar_anim_reload          // bar_anim_timer = $19, which is still BASIC's leftover (0 after a cold start); detect_video sets the real reload
    sta bar_anim_timer
    lda #$5f
    sta bars_d_idx_up
    lda #$bf
    sta bars_d_idx_down
    lda #$00
    sta $08
    sta $09
    sta text_col
    sta fade_count
    sta bar_param_idx
    sta music_skip
    jsr detect_video             // NTSC or PAL: patch timing (sets seq_second / bar_anim_reload)
    jsr seq_reset_timer          // seq_timer = one second
    jsr init_credits_scroll      // credits scroller indices
    jsr sequencer                // run the sequencer once
    sei
    lda #$01
    sta VIC_IRQ_ENABLE           // raster IRQ only
    lda VIC_CTRL1                // clear raster bit 8
    and #$7f
    sta VIC_CTRL1
    lda #$5c                     // first IRQ: to_credits_band at line $ec
    sta IRQ_VECTOR_LO
    lda #$cd
    sta IRQ_VECTOR_HI
    lda #$ec
    sta VIC_RASTER
    cli
wait_first_irq:
    jmp wait_first_irq           // spin; everything else runs from the raster IRQ chain
detect_video:
    lda VIC_CTRL1                // --- video standard detection: does raster line $120 exist? (PAL: 312 lines, NTSC: 263) ---
    bmi detect_video             // wait for bit 8 clear ...
L_c146:
    lda VIC_CTRL1
    bpl L_c146                   // ... then set (line 256+)
L_c14b:
    lda VIC_RASTER
    cmp #$20                     // line $120 seen -> PAL
    beq L_c158
    lda VIC_CTRL1                // still in the 256+ lines?
    bmi L_c14b
    clc                          // bit 8 dropped first: NTSC
L_c158:
    bcs patch_pal                // (carry set only via the beq above)
patch_ntsc:
    lda #$ea                     // --- NTSC: 65-cycle lines, 60 Hz ---
    sta bars_pad1                // turn the 2-byte pads in bars_line into nop/nop: 2 cycles MORE per raster line (65 vs 63)
    sta bars_pad2
    sta bars_pad3
    sta bars_pad6
    sta bars_pad4
    inc bars_end_delay           // end-of-bars delay $0c -> $0e
    inc bars_end_delay
    lda #$3c                     // one second = 60 frames
    sta seq_second
    lda #$25                     // bar animation every $25 frames
    sta bar_anim_reload
    rts
patch_pal:
    lda #$20                     // --- PAL: 63-cycle lines, 50 Hz ---
    sta bar_anim_reload          // bar animation every $20 frames
    lda #$ea
    sta music_skip_inc           // disable the every-6th-frame music skip (inc music_skip -> nop nop)
    sta music_skip_inc2
    lda #$1d
    sta stable_vector_lo         // second IRQ of stable_irq enters at the ldx #$08 before stable_delay instead of stable_irq2 (ldx #$09): 2 cycles less for 63-cycle lines
    lda #$cb
    sta stable_vector_hi
    dec credits_delay1           // shorten the band/credits delays by 2 (or 4) for 63-cycle lines
    dec credits_delay1
    dec credits_delay2
    dec credits_delay2
    dec credits_delay3
    dec credits_delay3
    dec credits_delay4
    dec credits_delay4
    dec credits_delay5
    dec credits_delay5
    dec band_delay1
    dec band_delay1
    dec band_delay2
    dec band_delay2
    dec band_delay3
    dec band_delay3
    dec band_delay4
    dec band_delay4
    dec band_delay5
    dec band_delay5
    dec band_delay5
    dec band_delay5
    dec band_delay6
    dec band_delay6
    lda #$32
    sta text_timer               // $32 frames per story character, $96 pause
    lda #$96
    sta text_pause
    lda #$32
    sta seq_second               // one second = 50 frames
    lda #$a7
    sta memcopy_src              // copy txt_pal (' PAL') over 'NTSC' in the credits text ($1dca)
    lda #$09
    sta memcopy_src_hi
    lda #$ca
    sta memcopy_dst
    lda #$1d
    sta memcopy_dst_hi
    ldx #$00
    ldy #$04
    jsr memcopy
    rts
frame_text:
    lda #$3b                     // --- frame handler while the story band is shown (via irq_frame at line $2a) ---
    sta VIC_CTRL1                // bitmap mode, y-scroll 3
    lda #$02
    sta CIA2_PRA                 // VIC bank 1 ($4000): bitmap1 / screen1
    lda #$18
    sta VIC_CTRL2
    lda #$18
    sta VIC_MEMSETUP
    lda text_timer               // text_timer 0: next character
    cmp #$00
    bne text_check_clear
    jmp text_next_char
text_check_clear:
    cmp #$01                     // text_timer 1: hide the band row (colour RAM row 9 = brown)
    bne text_tick
    lda #$09
    sta memfill_value            // fill value 9 (brown) ...
    lda #$68
    sta memfill_dst
    lda #$d9
    sta memfill_dst_hi           // ... into colour RAM $d968 (row 9), 40 bytes
    ldx #$00
    ldy #$28
    jsr memfill
text_tick:
    dec text_timer
    jmp text_set_band_irq
text_next_char:
    lda story_text               // next story character (self-modified operand)
    cmp #$00                     // 0 terminates the story
    bne text_put_char
    jmp story_finished
text_put_char:
    ldx text_col                 // character into band_row (screen0 row 9) at text_col
    sta band_row,x
    inx
    lda #$79                     // cursor block after it
    sta band_row,x
    lda #$01
    sta COLRAM_ROW9,x            // colour RAM: char white, cursor white, two columns back yellow
    dex
    lda #$01
    sta COLRAM_ROW9,x
    dex
    dex
    lda #$07
    sta COLRAM_ROW9,x
    inx
    inx
    inx
    cpx #$28                     // end of the 40-column row?
    bne text_advance
    ldy text_pause               // pause, then clear the row (text_timer counts 1 -> 0)
    sty text_timer
    lda #$07
    sta COLRAM_ROW9_COL38        // column 38 yellow
    ldx #$00
text_advance:
    stx text_col
    inc text_ptr                 // advance the text pointer
    bne text_set_band_irq
    inc text_ptr_hi
text_set_band_irq:
    sei
    lda #$01
    sta VIC_IRQ_ENABLE
    lda VIC_CTRL1
    and #$7f
    sta VIC_CTRL1
    lda #$a0                     // next IRQ: irq_band_top at line $74
    sta IRQ_VECTOR_LO
    lda #$c2
    sta IRQ_VECTOR_HI
    lda #$74
    sta VIC_RASTER
    cli
L_c29d:
    jmp L_c29d
irq_band_top:
    lda #$b6                     // --- raster line $74: top of the story band (needs a stable raster) ---
    sta stable_target1
    sta stable_target2
    lda #$c2
    sta stable_target1_hi
    sta stable_target2_hi
    jmp stable_irq               // double-IRQ raster sync, then jump to band_top_stable
    .byte $4c,$b3,$c2
band_top_stable:
    lda #$ff                     // --- cycle-exact: top edge of the story band ---
    sta VIC_IRQ_STATUS
    lda #$06                     // short calibrated delay
    sec
L_c2be:
    sbc #$05
    bcs L_c2be
    lsr
    bcc L_c2c5
L_c2c5:
    sbc #$7e
    bcc band_top_show
    beq band_top_show
    bne band_top_show
band_top_show:
    lda #$00
    sta CIA2_PRA                 // bank 3: blank bitmap -> flat $d021 colour
    lda #$18
    sta VIC_CTRL2
    lda #$18
    sta VIC_MEMSETUP
    lda #$3b
    sta VIC_CTRL1
    lda #$07                     // band colour 7 (yellow)
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda #$1c
    jsr delay                    // delay (operand patched on PAL)
    lda #$09                     // band colour 9 (brown)
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda #$8e
    jsr delay
    lda #$03
    sta CIA2_PRA                 // bank 0 ($0000): bitmap0 / screen0, but ...
    lda #$c0                     // ... text mode, 38 columns, hires, with the credits' fine x-scroll (shared with the band)
    ora scroll_fine
    sta VIC_CTRL2
    lda #$36
    sta VIC_MEMSETUP             // screen $0c00 (screen0), charset $1800 = character ROM, lower case (VIC sees ROM there in bank 0)
    lda #$1b
    sta VIC_CTRL1                // text mode: shows band_row (screen0 row 9) through the band
    sei
    lda #$01
    sta VIC_IRQ_ENABLE
    lda VIC_CTRL1
    and #$7f
    sta VIC_CTRL1
    lda #$33                     // next IRQ: irq_band_bottom at line $80
    sta IRQ_VECTOR_LO
    lda #$c3
    sta IRQ_VECTOR_HI
    lda #$80
    sta VIC_RASTER
    cli
L_c330:
    jmp L_c330
irq_band_bottom:
    lda #$49                     // --- raster line $80: bottom of the story band ---
    sta stable_target1
    sta stable_target2
    lda #$c3
    sta stable_target1_hi
    sta stable_target2_hi
    jmp stable_irq
    .byte $4c,$46,$c3
band_bottom_stable:
    lda #$ff                     // --- cycle-exact: bottom edge of the story band ---
    sta VIC_IRQ_STATUS
    lda #$0f
    jsr delay
    lda #$00
    sta CIA2_PRA                 // bank 3 (blank) ...
    lda #$18
    sta VIC_CTRL2
    lda #$18
    sta VIC_MEMSETUP
    lda #$3b
    sta VIC_CTRL1                // ... back to bitmap mode
    lda #$29
    jsr delay
    lda #$07                     // yellow stripe
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda #$1c
    jsr delay
    lda #$00
    sta VIC_BORDER               // black
    sta VIC_BACKGROUND
    lda #$3b
    sta VIC_CTRL1
    lda #$02
    sta CIA2_PRA                 // bank 1: bitmap1 / screen1 below the band
    lda #$18
    sta VIC_CTRL2
    lda #$18
    sta VIC_MEMSETUP
    sei
    lda #$01
    sta VIC_IRQ_ENABLE
    lda VIC_CTRL1
    and #$7f
    sta VIC_CTRL1
    lda #$b6                     // next IRQ: irq_text_end at line $bb
    sta IRQ_VECTOR_LO
    lda #$c3
    sta IRQ_VECTOR_HI
    lda #$bb
    sta VIC_RASTER
    cli
L_c3b3:
    jmp L_c3b3
irq_text_end:
    lda #$ff                     // --- raster line $bb: end of the picture rows in story mode ---
    sta VIC_IRQ_STATUS
    lda #$0f
    jsr delay
    jmp frame_end                // common end of frame (music, sequencer, credits band)
next_bar_spread:
    ldx bar_param_idx            // --- next value from bar_params into bar_spread ---
    lda bar_params,x
    sta bar_spread
    inc bar_param_idx
    rts
    .fill 51, 0
screen3:
    .fill 1024, 0
frame_bars:
    lda bar_step                 // --- frame handler while the raster bars run (via irq_frame at line $2a) ---
    bne bars_centre              // bar_step 0: Y = bar_spread
    ldy bar_spread
    jmp bars_set_irq
bars_centre:
    lsr                          // bars_half_step = bar_step / 2
    sta bars_half_step
    ldx bar_step                 // Y = ((bar_step-1) | bar_spread) - 70*(bar_step+1) + bar_step/2 (mod 256): start index into the tables
    dex
    txa
    ora bar_spread
    ldx #$46
bars_mul_loop:
    clc
    sbc bar_step
    dex
    bne bars_mul_loop
    clc
    adc #$00
    tay
bars_set_irq:
    sei                          // next IRQ: irq_bars at line $38, Y preserved as table index
    lda #$01
    sta VIC_IRQ_ENABLE
    lda VIC_CTRL1
    and #$7f
    sta VIC_CTRL1
    lda #$40
    sta IRQ_VECTOR_LO
    lda #$c8
    sta IRQ_VECTOR_HI
    lda #$38
    sta VIC_RASTER
    cli
bars_wait:
    jmp bars_wait
irq_bars:
    lda #$56                     // --- raster line $38: start of the bars (needs a stable raster) ---
    sta stable_target1
    sta stable_target2
    lda #$c8
    sta stable_target1_hi
    sta stable_target2_hi
    jmp stable_irq
    .byte $4c,$53,$c8
bars_stable:
    lda #$ff                     // --- cycle-exact bar loop: one table entry per raster line ---
    sta VIC_IRQ_STATUS
    nop
bars_line:
    lda bars_bank_tab0,y         // table operands are patched by set_bar_bank_table / set_bar_colour_table
    sta tmp_bank                 // $dd00 value for this line
    lda bars_colour_tab0,y
    sta tmp_colour               // $d020/$d021 colour for this line
    tya                          // Y += bar_step: next entry
    clc
    adc bar_step
    tay
    lda bars_bank_tab0,y
    sta tmp_bank2
    lda bars_colour_tab0,y
    sta tmp_colour2
bars_pad1:
    and #$ea                     // 2-byte pad (nop nop on NTSC)
    bit cpu_port                 // 3-cycle pad
    lda tmp_colour
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda tmp_bank
    sta CIA2_PRA                 // switch VIC bank mid-line: another copy of the picture (or blank bank 3)
bars_pad2:
    and #$ea
    lda tmp_colour2
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda tmp_bank2
    sta CIA2_PRA
    inx
    inx
bars_line2:
    tya
    clc
    adc bar_step
    tay
    lda bars_bank_tab0,y
    sta tmp_bank
    lda bars_colour_tab0,y
    sta tmp_colour
bars_pad3:
    and $ea
    lda bars_dispatch_tab,x      // per-line dispatch: bars_dispatch_tab patches the jmp below to bars_line2 ($97), bars_line3 ($c3) or bars_end ($ed); 0 entries are skipped by the inx
    sta bars_jmp_lo
bars_pad4:
    bit $ea
    nop
    inx
    lda tmp_colour
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda.abs $00fc                // 4-cycle read of tmp_bank (absolute on purpose: timing)
    sta CIA2_PRA
    jmp bars_line2
bars_line3:
    tya                          // --- reached through the dispatch table; the pattern repeats every 8 lines with the badlines ---
    clc
    adc bar_step
    tay
    lda bars_bank_tab0,y
    sta tmp_bank
    lda bars_colour_tab0,y
    sta tmp_colour
    tya
    clc
    adc bar_step
    tay
    inx
bars_pad6:
    and #$ea
    bit cpu_port
    nop
    lda tmp_colour
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda tmp_bank
    sta CIA2_PRA
    jmp bars_line
bars_end:
    lda #$0c                     // --- after the bars: delay then the common end of frame ---
    jsr delay
    jmp frame_end
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
irq_credits_band:
    lda #$16                     // --- raster line $ec: credits band at the bottom (stable raster) ---
    sta stable_target1
    sta stable_target2
    lda #$c9
    sta stable_target1_hi
    sta stable_target2_hi
    jmp stable_irq
    .byte $4c,$13,$c9
credits_band_stable:
    lda #$ff                     // --- cycle-exact: top of the credits band ---
    sta VIC_IRQ_STATUS
    lda #$0e
    jsr delay
    lda #$00
    sta CIA2_PRA
    lda #$0e                     // light blue stripe ...
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda #$1c
    jsr delay
    lda #$06                     // ... blue band
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda #$8c
    jsr delay
    lda #$03
    sta CIA2_PRA                 // bank 0, text mode, 38 columns, with the credits' fine x-scroll
    lda #$c0
    ora scroll_fine
    sta VIC_CTRL2
    lda #$36
    sta VIC_MEMSETUP
    lda #$1b
    sta VIC_CTRL1
    sei
    lda #$01
    sta VIC_IRQ_ENABLE
    lda VIC_CTRL1
    and #$7f
    sta VIC_CTRL1
    lda #$77                     // next IRQ: irq_credits_end at line $fa
    sta IRQ_VECTOR_LO
    lda #$c9
    sta IRQ_VECTOR_HI
    lda #$fa
    sta VIC_RASTER
    cli
L_c974:
    jmp L_c974
irq_credits_end:
    lda #$8d                     // --- raster line $fa: end of the credits band ---
    sta stable_target1
    sta stable_target2
    lda #$c9
    sta stable_target1_hi
    sta stable_target2_hi
    jmp stable_irq
    .byte $4c,$8a,$c9
credits_end_stable:
    lda #$ff                     // --- cycle-exact: bottom of the credits band ---
    sta VIC_IRQ_STATUS
    lda #$14
    jsr delay
    lda #$0e
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda #$19
    jsr delay
    jmp credits_band_end         // back to bitmap mode and arm irq_frame
scroll_fine:
    .byte $00
init_credits_scroll:
    lda #$00                     // --- credits scroller: fine scroll 0, colour indices, step 1 ---
    sta cr_idx_up
    sta scroll_fine
    lda #$ff
    sta cr_idx_down
    lda #$01
    sta scroll_step
    rts
scroll_credits:
    lda scroll_fine              // --- scroll the credits row one pixel; every 8th pixel shift the row and fetch a character ---
    sec
    sbc scroll_step
    and #$07
    sta scroll_fine
    bcs scroll_colours           // no wrap: just the colours
    ldx #$00
scroll_shift:
    lda D_0fc1,x                 // shift credits_row left by one character
    sta credits_row,x
    inx
    cpx #$28
    bne scroll_shift
scroll_fetch:
    lda credits_text             // next character (self-modified operand); 0 wraps to the start
    cmp #$00
    bne scroll_put
    ldx #$a7
    ldy #$1d
    stx scroll_ptr
    sty scroll_ptr_hi
    jmp scroll_fetch
scroll_put:
    sta credits_row_end
    inc scroll_ptr
    bne scroll_colours
    inc scroll_ptr_hi
scroll_colours:
    lda #$0e                     // colour RAM of row 24: two light-blue runners from credits_colram_cols ...
    ldy cr_idx_up
    ldx credits_colram_cols,y
    sta COLRAM_ROW24,x
    iny
    sty cr_idx_up
    ldy cr_idx_down
    ldx credits_colram_cols,y
    sta COLRAM_ROW24,x
    dey
    sty cr_idx_down
    lda #$01                     // ... each with a white head
    ldx credits_colram_cols,y
    sta COLRAM_ROW24,x
    ldy cr_idx_up
    ldx credits_colram_cols,y
    sta COLRAM_ROW24,x
    rts
init_screen0:
    lda #$20                     // --- clear screen0 to spaces, copy credits_initial into the last row, clear its colour RAM ---
    ldx #$00
clear_screen0:
    sta screen0,x
    sta D_0cfa,x
    sta D_0df4,x
    sta D_0eee,x
    inx
    cpx #$fa
    bne clear_screen0
    lda #$80
    sta memcopy_src              // memcopy credits_initial ($1d80) -> credits_row ($0fc0), 40 bytes
    lda #$1d
    sta memcopy_src_hi
    lda #$c0
    sta memcopy_dst
    lda #$0f
    sta memcopy_dst_hi
    ldx #$00
    ldy #$28
    jsr memcopy
    lda #$00
    ldx #$28
clear_credits_colram:
    dex
    sta COLRAM_ROW24,x
    bne clear_credits_colram
    rts
    .fill 171, 0
stable_irq:
    lda #$31                     // --- stable raster: double IRQ. First IRQ (jitter 0-2 cycles, it interrupts a jmp spin) arms a second one on the next line ---
    sta IRQ_VECTOR_LO
    lda #$cb
    sta IRQ_VECTOR_HI
    inc VIC_RASTER               // next line
    lda #$01
    sta VIC_IRQ_STATUS           // ack
    cli                          // the second IRQ hits during these nops: jitter is now 0 or 1 cycle
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    ldx #$08
stable_delay:
    dex
    bne stable_delay
    bit $00
    ldx #$00
    lda VIC_RASTER
    cmp VIC_RASTER
    beq L_cb2e
L_cb2e:
    jmp stable_irq               // operand patched: the cycle-exact handler. Normal exit on PAL (second IRQ enters at the ldx #$08); on NTSC only if the second IRQ was late
stable_irq2:
    ldx #$09                     // --- second IRQ: remove the last cycle of jitter ---
stable_delay2:
    dex
    bne stable_delay2
    ldx #$00
    lda VIC_RASTER               // lda/cmp $d012 straddle a line boundary; beq +0 absorbs the odd cycle
    cmp VIC_RASTER
    beq L_cb40
L_cb40:
    jmp stable_irq               // operand patched: the cycle-exact handler for this line
delay_loop:
    sbc #$07
delay:
    cmp #$07                     // --- delay about A cycles (7 per loop) ---
    bcs delay_loop
    lsr
    bcs L_cb4c
L_cb4c:
    beq L_cb53
    lsr
    beq L_cb55
    bcc L_cb55
L_cb53:
    bne L_cb55
L_cb55:
    rts
memcopy:
    inx                          // --- copy X*256+Y bytes from memcopy_src to memcopy_dst (X=0: just Y bytes) ---
memcopy_loop:
    lda IRQ_VECTOR_HI
    sta IRQ_VECTOR_HI
    inc memcopy_src
    bne L_cb65
    inc memcopy_src_hi
L_cb65:
    inc memcopy_dst
    bne L_cb6d
    inc memcopy_dst_hi
L_cb6d:
    dey
    bne memcopy_loop
    dex
    bne memcopy_loop
    rts
memand:
    inx                          // --- memand_dst = memand_src1 AND memand_src2, X*256+Y bytes ---
memand_loop:
    lda IRQ_VECTOR_HI
    and IRQ_VECTOR_HI
    sta IRQ_VECTOR_HI
    inc memand_src1
    bne L_cb86
    inc memand_src1_hi
L_cb86:
    inc memand_src2
    inc memand_dst
    bne L_cb94
    inc memand_src2_hi
    inc memand_dst_hi
L_cb94:
    dey
    bne memand_loop
    dex
    bne memand_loop
    rts
memfill:
    inx                          // --- fill X*256+Y bytes at memfill_dst with memfill_value ---
memfill_loop:
    lda #$00
    sta IRQ_VECTOR_HI
    inc memfill_dst
    bne L_cba9
    inc memfill_dst_hi
L_cba9:
    dey
    bne memfill_loop
    dex
    bne memfill_loop
    rts
set_bar_colour_table:
    stx bars_colour_tab_a        // --- X/Y = lo/hi of the $d020/$d021 table used by bars_line ---
    sty bars_colour_tab_a_hi
    stx bars_colour_tab_b
    sty bars_colour_tab_b_hi
    stx bars_colour_tab_c
    sty bars_colour_tab_c_hi
    stx bars_colour_tab_d
    sty bars_colour_tab_d_hi
    rts
set_bar_bank_table:
    stx bars_bank_tab_a          // --- X/Y = lo/hi of the $dd00 table used by bars_line ---
    sty bars_bank_tab_a_hi
    stx bars_bank_tab_b
    sty bars_bank_tab_b_hi
    stx bars_bank_tab_c
    sty bars_bank_tab_c_hi
    stx bars_bank_tab_d
    sty bars_bank_tab_d_hi
    rts
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
bar_update_hook:
    jmp hook_rts                 // --- per-frame bar-table update, target patched by the sequencer (hook_rts = none) ---
hook_rts:
    rts
update_bars_a:
    ldy bars_a_idx               // --- style A: 10 colour cells per frame along bars_a_lookup ---
    ldx bars_a_lookup,y
    lda #$00
    sta bars_a_colour_1,x
    sta bars_a_colour_2,x
    lda #$03
    sta bars_a_bank_1,x
    sta bars_a_bank_2,x
    iny
    sty bars_a_idx
    lda #$09
    jsr bars_a_put
    iny
    lda #$09
    jsr bars_a_put
    iny
    lda #$02
    jsr bars_a_put
    iny
    lda #$08
    jsr bars_a_put
    iny
    lda #$05
    jsr bars_a_put
    iny
    lda #$05
    jsr bars_a_put
    iny
    lda #$0d
    jsr bars_a_put
    iny
    lda #$07
    jsr bars_a_put
    iny
    lda #$01
    jsr bars_a_put
    iny
    lda #$01
    jsr bars_a_put
    jmp hook_rts
update_bars_b:
    ldx bars_b_idx               // --- style B: 32- and 16-entry patterns written along bars_b_lookup32/16 ---
    lda bars_b_lookup32,x
    tax
    ldy #$20
bars_b_fill32:
    lda #$00
    sta bars_colour_tab1,x
    lda #$02
    sta bars_bank_tab1,x
    inx
    dey
    bne bars_b_fill32
    ldx bars_b_idx
    lda bars_b_lookup16,x
    tax
    ldy #$10
bars_b_fill16:
    lda #$00
    sta bars_colour_tab1,x
    lda #$02
    sta bars_bank_tab1,x
    inx
    dey
    bne bars_b_fill16
    ldx bars_b_idx
    inx
    stx bars_b_idx
    lda bars_b_lookup16,x
    tax
    ldy #$00
bars_b_copy16:
    lda bars_b_pattern16_colour,y
    sta bars_colour_tab1,x
    lda bars_b_pattern16_bank,y
    sta bars_bank_tab1,x
    inx
    iny
    cpy #$10
    bne bars_b_copy16
    ldx bars_b_idx
    lda bars_b_lookup32,x
    tax
    ldy #$00
bars_b_copy32:
    lda bars_b_pattern32_colour,y
    sta bars_colour_tab1,x
    lda bars_b_pattern32_bank,y
    sta bars_bank_tab1,x
    inx
    iny
    cpy #$20
    bne bars_b_copy32
    jmp hook_rts
bars_a_put:
    ldx bars_a_lookup,y
    sta bars_a_colour_1,x
    sta bars_a_colour_2,x
    lda #$01
    sta bars_a_bank_1,x
    lda #$00
    sta bars_a_bank_2,x
    rts
update_bars_c:
    ldx bar_anim_timer           // --- style C: every bar_anim_reload frames swap 8-byte halves of bars_colour_tab0 ---
    bne L_ccda
    ldx bar_anim_reload
L_ccda:
    dex
    stx bar_anim_timer
    cpx #$08
    bmi L_cce4
    jmp hook_rts
L_cce4:
    ldy #$0a
bars_c_swap:
    dey
    bne bars_c_swap_pair
    jmp hook_rts
bars_c_swap_pair:
    lda bars_colour_tab0_swap_a,x
    pha
    lda bars_colour_tab0_swap_b,x
    sta bars_colour_tab0_swap_a,x
    pla
    sta bars_colour_tab0_swap_b,x
    txa
    clc
    adc #$08
    tax
    jmp bars_c_swap
irq_frame:
    lda #$ff                     // --- raster line $2a: start of frame; ack and jump to the current frame handler ---
    sta VIC_IRQ_STATUS
    jmp frame_bars               // operand patched: frame_bars or frame_text
frame_end:
    lda #$00                     // --- end of frame: colours black, bank 0, bitmap mode, music, sequencer ---
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda #$03
    sta CIA2_PRA
    lda #$18
    sta VIC_CTRL2
    lda #$18
    sta VIC_MEMSETUP
    lda #$3b
    sta VIC_CTRL1
music_skip_inc:
    inc music_skip               // NTSC: skip the tune every 6th frame (60 -> 50 calls/s); nop nop on PAL
    lda music_skip
    cmp #$06
    bne frame_play_music
    lda #$00
    sta music_skip
    jmp frame_sequencer
frame_play_music:
    jsr music_play               // tune play call
frame_sequencer:
    jsr sequencer
    sei
    lda #$01
    sta VIC_IRQ_ENABLE
    lda VIC_CTRL1
    and #$7f
    sta VIC_CTRL1
    lda #$00                     // next IRQ: irq_credits_band at line $ec
    sta IRQ_VECTOR_LO
    lda #$c9
    sta IRQ_VECTOR_HI
    lda #$ec
    sta VIC_RASTER
    cli
frame_wait:
    jmp frame_wait
to_credits_band:
    jmp irq_credits_band
credits_band_end:
    lda #$00                     // --- after the credits band: restore and arm irq_frame at line $2a ---
    sta VIC_BORDER
    sta VIC_BACKGROUND
    lda #$03
    sta CIA2_PRA
    lda #$18
    sta VIC_CTRL2
    lda #$18
    sta VIC_MEMSETUP
    lda #$3b
    sta VIC_CTRL1
credits_hook_jmp:
    jmp credits_update           // patched to nop nop nop when the story ends, so the credits scroll runs
credits_scroll_hook:
    jsr scroll_credits           // --- credits scroll + bar update, then irq_frame at line $2a ---
credits_update:
    jsr bar_update_hook
    sei
    lda #$01
    sta VIC_IRQ_ENABLE
    lda VIC_CTRL1
    and #$7f
    sta VIC_CTRL1
    lda #$02                     // next IRQ: irq_frame at line $2a
    sta IRQ_VECTOR_LO
    lda #$cd
    sta IRQ_VECTOR_HI
    lda #$2a
    sta VIC_RASTER
    cli
main_loop:
    jmp main_loop                // spin (the actual main loop address)
    .fill 91, 0
sequencer:
    dec seq_timer                // --- sequencer, once per frame from frame_end ---
    bne seq_check_fade
    inc seq_ticks                // one more second
    lda seq_second
    sta seq_timer
seq_check_fade:
    lda fade_count               // fading? then only fade_step
    beq seq_dispatch
    jmp fade_step
seq_dispatch:
    lda seq_state                // state 0: nothing
    bne seq_wait
    rts
seq_wait:
    cmp #$f1                     // $f1: initial wait -> bar tables 2, first spread, state $f2
    bne seq_intro_bars
    lda #$01
    sta bar_step
    ldx #$00
    ldy #$8d
    jsr set_bar_colour_table
    ldx #$00
    ldy #$8e
    jsr set_bar_bank_table
    jsr next_bar_spread
    inc seq_state
    rts
seq_intro_bars:
    cmp #$f2                     // $f2: bars grow until bar_param_idx hits $7f, then switch to the story (frame_text), state 0
    bne seq_story_end
    jsr next_bar_spread
    lda bar_param_idx
    cmp #$7f
    bne L_ce4d
    ldx #$00
    ldy #$c2
    stx frame_handler
    sty frame_handler_hi
    lda #$00
    sta seq_state
L_ce4d:
    rts
seq_story_end:
    cmp #$f3                     // $f3: story over, wait for bar_param_idx to wrap, state 1
    bne seq_style1
    jsr next_bar_spread
    lda bar_param_idx
    bne L_ce5d
    lda #$01
    sta seq_state
L_ce5d:
    rts
seq_style1:
    cmp #$01                     // state 1: set up style B (tables 1, update_bars_b, step 1, spread $8c)
    bne seq_style2
    inc seq_state
    jsr seq_reset_timer
    ldx #$00
    ldy #$8b
    jsr set_bar_colour_table
    ldx #$00
    ldy #$8c
    jsr set_bar_bank_table
    ldx #$5a
    ldy #$cc
    stx bar_update_target
    sty bar_update_target_hi
L_ce7f:
    lda #$01
    sta bar_step
    lda #$8c
    sta bar_spread
    rts
seq_style2:
    cmp #$02                     // state 2: run style B, after 18 s fade to the next
    bne seq_style3
    lda seq_ticks
    cmp #$12
    bne L_ce95
    jsr seq_next_style
L_ce95:
    rts
seq_style3:
    cmp #$03                     // state 3: set up style C (tables 0, update_bars_c, animated positions)
    bne seq_style4
    inc seq_state
    jsr seq_reset_timer
    ldx #$00
    ldy #$82
    jsr set_bar_colour_table
    ldx #$00
    ldy #$83
    jsr set_bar_bank_table
    ldx #$d4
    ldy #$cc
    stx bar_update_target
    sty bar_update_target_hi
    jsr advance_bar_pos
    rts
seq_style4:
    cmp #$04                     // state 4: run style C (animate), after 20 s next
    bne seq_style5
    jsr advance_bar_pos
    lda seq_ticks
    cmp #$14
    bne L_cecb
    jsr seq_next_style
L_cecb:
    rts
seq_style5:
    cmp #$05                     // state 5: set up style D (colour $9f00 / bank $0a00, update_bars_d)
    bne seq_style6
    inc seq_state
    jsr seq_reset_timer
    ldx #$00
    ldy #$9f
    jsr set_bar_colour_table
    ldx #$00
    ldy #$0a
    jsr set_bar_bank_table
    ldx #$30
    ldy #$0b
    stx bar_update_target
    sty bar_update_target_hi
    jmp L_ce7f
seq_style6:
    cmp #$06
    bne seq_style7
    lda seq_ticks
    cmp #$14
    bne L_cefd
    jsr seq_next_style
L_cefd:
    rts
seq_style7:
    cmp #$07                     // state 7: set up style A (tables 3, update_bars_a)
    bne seq_style8
    inc seq_state
    jsr seq_reset_timer
    ldx #$00
    ldy #$88
    jsr set_bar_colour_table
    ldx #$00
    ldy #$89
    jsr set_bar_bank_table
    ldx #$04
    ldy #$cc
    stx bar_update_target
    sty bar_update_target_hi
    jsr advance_bar_pos
    rts
seq_style8:
    jsr advance_bar_pos
    lda seq_ticks
    cmp #$14
    bne L_cf2f
    jsr seq_next_style
L_cf2f:
    rts
seq_next_style:
    ldx seq_state                // --- next style 1..8 (wraps to 1) and start a $20-frame fade ---
    inx
    cpx #$09
    bne L_cf39
    ldx #$01
L_cf39:
    stx seq_state
    lda #$20
    sta fade_count
    rts
seq_reset_timer:
    lda seq_second               // --- restart the one-second timer ---
    sta seq_timer
    lda #$00
    sta seq_ticks
    rts
advance_bar_pos:
    lda bar_step_tab             // --- bar_spread / bar_step from the two cyclic 896-byte tables ---
    sta bar_step
    ldx bar_step_ptr
    ldy bar_step_ptr_hi
    inx
    bne L_cf58
    iny
L_cf58:
    cpx #$d0
    bne L_cf64
    cpy #$9e
    bne L_cf64
    ldx #$50
    ldy #$9b
L_cf64:
    stx bar_step_ptr
    sty bar_step_ptr_hi
    lda bar_spread_tab
    sta bar_spread
    ldx bar_spread_ptr
    ldy bar_spread_ptr_hi
    inx
    bne L_cf79
    iny
L_cf79:
    cpx #$50
    bne L_cf85
    cpy #$9b
    bne L_cf85
    ldx #$d0
    ldy #$97
L_cf85:
    stx bar_spread_ptr
    sty bar_spread_ptr_hi
    rts
fade_step:
    dec fade_count               // --- fade: shrink the bars with the $4060/$4080 tables ---
    ldx #$60
    ldy #$40
    jsr set_bar_colour_table
    ldx #$80
    ldy #$40
    jsr set_bar_bank_table
    lda #$00
    sta bar_step
    lda fade_count
    sta bar_spread
    rts
story_finished:
    lda #$50                     // --- story finished: state $f3, enable the credits scroll. (The row-9 colour restore below is dead: the memfill right after paints it brown again) ---
    sta memcopy_src              // restore colour RAM row 9 from picture_colram ($9550 = row 9)
    lda #$95
    sta memcopy_src_hi
    lda #$68
    sta memcopy_dst
    lda #$d9
    sta memcopy_dst_hi
    ldx #$00
    ldy #$28
    jsr memcopy
    lda #$09
    sta memfill_value
    lda #$68
    sta memfill_dst
    lda #$d9
    sta memfill_dst_hi
    ldx #$00
    ldy #$28
    jsr memfill
    lda #$f3
    sta seq_state
    lda #$ea
    sta credits_hook_jmp         // credits_hook_jmp -> nop nop nop
    sta credits_hook_jmp2
    sta credits_hook_jmp3
    ldx #$00
    ldy #$c8                     // frame handler back to frame_bars
    stx frame_handler
    sty frame_handler_hi
    jmp text_set_band_irq
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

* = $ed92
sid_detect:
    sei                          // --- SID model detection (test bit + oscillator 3 read-back) ---
    lda #$ff
sid_wait_raster:
    cmp VIC_RASTER               // wait for raster line 255
    bne sid_wait_raster
    lda #$ff
    sta SID_V3_CTRL
    sta SID_V3_FREQ_LO
    sta SID_V3_FREQ_HI
    lda #$20                     // sawtooth after the test bit
    sta SID_V3_CTRL
    lda SID_OSC3                 // OSC3 bit 0 tells the model apart (codebase64 detection: reads 3 on a 6581, 2 on an 8580)
    lsr
    bcc sid_detect_done          // bit clear: keep the tune at $1000 and 'NTSC / 8580' in the credits
    lda #$00
    sta memcopy_src
    lda #$e0
    sta memcopy_src_hi           // copy music_alt ($e000, $0d72 bytes) -> $1000: the 6581 version of the tune
    lda #$00
    sta memcopy_dst
    lda #$10
    sta memcopy_dst_hi
    ldx #$0d
    ldy #$72
    jsr memcopy
    lda #$ab
    sta memcopy_src              // copy txt_6581 over '8580' in the credits text
    lda #$09
    sta memcopy_src_hi
    lda #$d1
    sta memcopy_dst
    lda #$1d
    sta memcopy_dst_hi
    ldx #$00
    ldy #$04
    jsr memcopy
sid_detect_done:
    rts
