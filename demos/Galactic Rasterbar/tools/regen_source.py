#!/usr/bin/env python3
"""Regenerate the KickAssembler source of Galactic Rasterbar Power from the
unpacked memory image.

    python3 tools/regen_source.py "orig/Galactic Rasterbar Power.unpacked.prg" tools/code_entries.txt .

Writes main.asm plus the data files it #imports (see REGIONS). The image is the
RAM the original's decruncher produced ($0801-$ede6), dumped from VICE at the
first instruction of $c000; tools/code_entries.txt lists every address the
program was seen to execute from that is not reachable by following jumps
(IRQ handlers, patched jump targets), found with tools/cov_loop.py. Everything
reachable from those entries is emitted as instructions, the rest as .byte, so
the build is byte-identical to the image.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m6502

LO, HI, ENTRY = 0x0801, 0xede6, 0xc000

# (first, last, file) - every byte of the image belongs to exactly one region.
# file None = main.asm. Order is address order; main.asm sets * for its own parts.
REGIONS = [
    (0x0801, 0x0b2f, "data_text.asm"),
    (0x0b30, 0x0b98, None),
    (0x0b99, 0x0fff, "data_text.asm"),
    (0x1000, 0x1fff, "music.asm"),
    (0x2000, 0x3fff, "data_bitmaps.asm"),
    (0x4000, 0x43ff, "data_tables.asm"),
    (0x4400, 0x7fff, "data_bitmaps.asm"),
    (0x8000, 0x9fff, "data_tables.asm"),
    (0xa000, 0xbfff, "data_bitmaps.asm"),
    (0xc000, 0xcfff, None),
    (0xe000, 0xed91, "music_alt.asm"),
    (0xed92, 0xede6, None),
]

ZP = {
    0x01: "cpu_port", 0x03: "cr_idx_up", 0x04: "cr_idx_down", 0x05: "music_skip", 0x06: "bars_a_idx",
    0x07: "scroll_step", 0x0b: "text_col", 0x0c: "text_timer", 0x0d: "text_pause",
    0x0e: "seq_timer", 0x12: "seq_ticks", 0x14: "seq_state", 0x15: "seq_second",
    0x16: "fade_count", 0x17: "bar_param_idx", 0x18: "bar_anim_timer", 0x19: "bar_anim_reload",
    0x20: "bars_d_idx_up", 0x21: "bars_d_idx_down", 0x2a: "bars_b_idx",
    0x42: "tmp_colour2", 0x82: "tmp_bank2", 0xfb: "tmp_colour", 0xfc: "tmp_bank",
    0xfd: "bar_spread", 0xfe: "bar_step",
}
ZP_COMMENTS = {
    0x03: "colour-RAM cycling index for the credits row (up)",
    0x04: "colour-RAM cycling index for the credits row (down)",
    0x05: "frame counter 0..5: the tune call is skipped every 6th frame on NTSC (patched out on PAL)",
    0x06: "index into bars_a_lookup for bar set A",
    0x07: "scroll step per frame (1)",
    0x0b: "column of the next story character in the band row",
    0x0c: "frames until the next story character ($3c NTSC / $32 PAL per char)",
    0x0d: "pause at the end of a story line ($b4 NTSC / $96 PAL frames)",
    0x0e: "sequencer countdown (frames)",
    0x12: "sequencer ticks (seconds) in the current state",
    0x14: "sequencer state: $f1 wait, $f2 intro bars, $f3 story end, 1..8: odd = set up a bar style, even = run it",
    0x15: "frames per sequencer tick: $3c NTSC / $32 PAL = one second",
    0x16: "fade-out counter (non-zero while fading)",
    0x17: "index into bar_params",
    0x18: "frames until the bar tables are swapped",
    0x19: "reload for bar_anim_timer: $25 NTSC / $20 PAL",
    0x20: "bars_d lookup index, counting up",
    0x21: "bars_d lookup index, counting down",
    0x2a: "index into bars_b lookups",
    0x42: "second $d020/$d021 colour of the current bar line",
    0x82: "second $dd00 (VIC bank) value of the current bar line",
    0xfb: "$d020/$d021 colour of the current bar line",
    0xfc: "$dd00 (VIC bank) value of the current bar line",
    0xfd: "bar spread (from bar_params / bar_spread_tab)",
    0xfe: "bar step: table index advance per raster line",
}

HW = {
    0xd011: "VIC_CTRL1", 0xd012: "VIC_RASTER", 0xd016: "VIC_CTRL2", 0xd018: "VIC_MEMSETUP",
    0xd019: "VIC_IRQ_STATUS", 0xd01a: "VIC_IRQ_ENABLE", 0xd020: "VIC_BORDER", 0xd021: "VIC_BACKGROUND",
    0xd400: "SID_V1_FREQ_LO", 0xd401: "SID_V1_FREQ_HI", 0xd402: "SID_V1_PW_LO", 0xd403: "SID_V1_PW_HI",
    0xd404: "SID_V1_CTRL", 0xd405: "SID_V1_AD", 0xd406: "SID_V1_SR",
    0xd40e: "SID_V3_FREQ_LO", 0xd40f: "SID_V3_FREQ_HI", 0xd412: "SID_V3_CTRL",
    0xd415: "SID_FILTER_LO", 0xd416: "SID_FILTER_HI", 0xd417: "SID_FILTER_CTRL", 0xd418: "SID_VOLUME",
    0xd41b: "SID_OSC3",
    0xd800: "COLOUR_RAM", 0xd968: "COLRAM_ROW9", 0xd98e: "COLRAM_ROW9_COL38", 0xdbc0: "COLRAM_ROW24",
    0xdc0d: "CIA1_ICR", 0xdd00: "CIA2_PRA", 0xdd0d: "CIA2_ICR",
    0xfffe: "IRQ_VECTOR_LO", 0xffff: "IRQ_VECTOR_HI",
}

NAMES = {
    # code
    0x0b30: "update_bars_d",
    0x1000: "music_init", 0x1003: "music_play", 0x1007: "music_init_body", 0x104e: "music_play_body",
    0xc000: "start", 0xc13e: "wait_first_irq",
    0xc141: "detect_video", 0xc15a: "patch_ntsc", 0xc17a: "patch_pal",
    0xc200: "frame_text", 0xc21d: "text_check_clear", 0xc237: "text_tick", 0xc23c: "text_next_char",
    0xc246: "text_put_char", 0xc275: "text_advance", 0xc27f: "text_set_band_irq",
    0xc2a0: "irq_band_top", 0xc2b6: "band_top_stable", 0xc2cd: "band_top_show",
    0xc333: "irq_band_bottom", 0xc349: "band_bottom_stable",
    0xc3b6: "irq_text_end", 0xc3c3: "next_bar_spread",
    0xc800: "frame_bars", 0xc809: "bars_centre", 0xc815: "bars_mul_loop", 0xc81f: "bars_set_irq",
    0xc83d: "bars_wait", 0xc840: "irq_bars", 0xc856: "bars_stable", 0xc85c: "bars_line",
    0xc897: "bars_line2", 0xc8c3: "bars_line3", 0xc8ed: "bars_end",
    0xc900: "irq_credits_band", 0xc916: "credits_band_stable",
    0xc977: "irq_credits_end", 0xc98d: "credits_end_stable",
    0xc9a8: "init_credits_scroll", 0xc9b8: "scroll_credits", 0xc9c7: "scroll_shift",
    0xc9d2: "scroll_fetch", 0xc9e6: "scroll_put", 0xc9f1: "scroll_colours",
    0xca1a: "init_screen0", 0xca1e: "clear_screen0", 0xca4e: "clear_credits_colram",
    0xcb00: "stable_irq", 0xcb1f: "stable_delay", 0xcb31: "stable_irq2", 0xcb33: "stable_delay2",
    0xcb43: "delay_loop", 0xcb45: "delay", 0xcb56: "memcopy", 0xcb57: "memcopy_loop",
    0xcb74: "memand", 0xcb75: "memand_loop", 0xcb9b: "memfill", 0xcb9c: "memfill_loop",
    0xcbb0: "set_bar_colour_table", 0xcbc9: "set_bar_bank_table",
    0xcc00: "bar_update_hook", 0xcc03: "hook_rts", 0xcc04: "update_bars_a", 0xcc5a: "update_bars_b",
    0xcc62: "bars_b_fill32", 0xcc78: "bars_b_fill16", 0xcc91: "bars_b_copy16", 0xccab: "bars_b_copy32",
    0xccc0: "bars_a_put", 0xccd4: "update_bars_c", 0xcce6: "bars_c_swap", 0xccec: "bars_c_swap_pair",
    0xcd02: "irq_frame", 0xcd0a: "frame_end", 0xcd35: "frame_play_music", 0xcd38: "frame_sequencer",
    0xcd59: "frame_wait", 0xcd5c: "to_credits_band", 0xcd5f: "credits_band_end", 0xcd7e: "credits_scroll_hook",
    0xcd81: "credits_update", 0xcda2: "main_loop",
    0xce00: "sequencer", 0xce0a: "seq_check_fade", 0xce11: "seq_dispatch",
    0xce16: "seq_wait", 0xce32: "seq_intro_bars", 0xce4e: "seq_story_end",
    0xce5e: "seq_style1", 0xce88: "seq_style2", 0xce96: "seq_style3", 0xcebb: "seq_style4",
    0xcecc: "seq_style5", 0xcef0: "seq_style6", 0xcefe: "seq_style7", 0xcf23: "seq_style8",
    0xcf30: "seq_next_style", 0xcf40: "seq_reset_timer", 0xcf49: "advance_bar_pos",
    0xcf8c: "fade_step", 0xcfa5: "story_finished",
    0xed92: "sid_detect", 0xed95: "sid_wait_raster", 0xede6: "sid_detect_done",
    # data
    0x0801: "basic_stub", 0x0816: "story_text", 0x09a7: "txt_pal", 0x09ab: "txt_6581",
    0x0a00: "bars_d_banks", 0x0b00: "bars_d_pattern_colour", 0x0b18: "bars_d_pattern_bank",
    0x0c00: "screen0", 0x0d68: "band_row", 0x0fc0: "credits_row", 0x0fe7: "credits_row_end",
    0x1006: "music_tune", 0x1d80: "credits_initial", 0x1da7: "credits_text", 0x1dd1: "credits_sid_model",
    0x2000: "bitmap0", 0x4000: "bars_b_pattern32_colour", 0x4020: "bars_b_pattern32_bank",
    0x4040: "bars_b_pattern16_colour", 0x4050: "bars_b_pattern16_bank",
    0x4060: "fade_colour_tab", 0x4080: "fade_bank_tab",
    0x4100: "bars_b_lookup32", 0x4200: "bars_b_lookup16", 0x4300: "bars_d_lookup",
    0x4400: "screen1", 0x6000: "bitmap1",
    0x8000: "bars_dispatch_tab", 0x8100: "credits_colram_cols", 0x8200: "bars_colour_tab0", 0x8300: "bars_bank_tab0",
    0x821e: "bars_colour_tab0_swap_a", 0x829e: "bars_colour_tab0_swap_b",
    0x8400: "screen2", 0x8820: "bars_a_colour_1", 0x88a0: "bars_a_colour_2",
    0x8920: "bars_a_bank_1", 0x89a0: "bars_a_bank_2", 0x8a00: "bars_a_lookup",
    0x8b00: "bars_colour_tab1", 0x8c00: "bars_bank_tab1", 0x8d00: "bars_colour_tab2", 0x8e00: "bars_bank_tab2",
    0x8800: "bars_colour_tab3", 0x8900: "bars_bank_tab3",
    0x8f00: "bar_params", 0x9000: "picture_screen", 0x93e8: "picture_colram",
    0x97d0: "bar_spread_tab", 0x9b50: "bar_step_tab", 0x9ed0: "bar_tabs_end", 0x9f00: "bars_d_colours",
    0xa000: "bitmap2", 0xc400: "screen3", 0xe000: "music_alt",
}

# self-modified operands: name = address of the byte(s) inside an instruction
SMC = {
    0xc23d: ("text_ptr", "operand of the lda at text_next_char: next story character"),
    0xc81d: ("bars_half_step", "operand of the adc after bars_mul_loop: bar_step/2"),
    0xc85d: ("bars_bank_tab_a", "operand: $dd00 table of the bar loop (4 copies)"),
    0xc862: ("bars_colour_tab_a", "operand: colour table of the bar loop (4 copies)"),
    0xc86c: ("bars_bank_tab_b", ""), 0xc871: ("bars_colour_tab_b", ""),
    0xc875: ("bars_pad1", "2-byte pad: and #$ea, or nop/nop on NTSC"),
    0xc886: ("bars_pad2", "2-byte pad: and #$ea, or nop/nop on NTSC"),
    0xc89d: ("bars_bank_tab_c", ""), 0xc8a2: ("bars_colour_tab_c", ""),
    0xc8a6: ("bars_pad3", "2-byte pad: and $ea, or nop/nop on NTSC"),
    0xc8ae: ("bars_pad4", "2-byte pad: bit $ea, or nop/nop on NTSC"),
    0xc8c1: ("bars_jmp_lo", "low byte of the jmp at the end of bars_line2, fed from bars_dispatch_tab"),
    0xc8c9: ("bars_bank_tab_d", ""), 0xc8ce: ("bars_colour_tab_d", ""),
    0xc8d8: ("bars_pad6", "2-byte pad: and #$ea, or nop/nop on NTSC"),
    0xc8ee: ("bars_end_delay", "delay before frame_end: $0c PAL, $0e NTSC"),
    0xc91c: ("credits_delay1", "delay operands, 2 less on PAL"), 0xc92e: ("credits_delay2", ""),
    0xc93b: ("credits_delay3", ""), 0xc993: ("credits_delay4", ""), 0xc9a0: ("credits_delay5", ""),
    0xc2bc: ("band_delay1", "delay operands, 2 less on PAL"), 0xc2ea: ("band_delay2", ""),
    0xc2f7: ("band_delay3", ""), 0xc34f: ("band_delay4", ""), 0xc368: ("band_delay5", "4 less on PAL"),
    0xc375: ("band_delay6", ""),
    0xc9a7: ("scroll_fine", "fine x-scroll of the credits row (0..7)"),
    0xc9d3: ("scroll_ptr", "operand of scroll_fetch: next credits character"),
    0xcb01: ("stable_vector_lo", "operand: where the second IRQ of stable_irq lands (stable_irq2, or stable_delay on PAL)"),
    0xcb06: ("stable_vector_hi", ""),
    0xcb2f: ("stable_target1", "operand of the jmp at the end of stable_irq"),
    0xcb41: ("stable_target2", "operand of the jmp at the end of stable_irq2"),
    0xcb58: ("memcopy_src", "memcopy source (operand)"), 0xcb5b: ("memcopy_dst", "memcopy destination (operand)"),
    0xcb76: ("memand_src1", ""), 0xcb79: ("memand_src2", ""), 0xcb7c: ("memand_dst", ""),
    0xcb9d: ("memfill_value", ""), 0xcb9f: ("memfill_dst", ""),
    0xcc01: ("bar_update_target", "operand of the jmp at bar_update_hook"),
    0xcd08: ("frame_handler", "operand of the jmp at irq_frame: frame_bars or frame_text"),
    0xcd26: ("music_skip_inc", "inc music_skip (2 bytes), nop/nop on PAL"),
    0xcd7b: ("credits_hook_jmp", "jmp credits_update, or nop x3 (fall into credits_scroll_hook) once the story is over"),
    0xcf4a: ("bar_step_ptr", "operand: next entry of bar_step_tab"),
    0xcf6b: ("bar_spread_ptr", "operand: next entry of bar_spread_tab"),
    0xc23e: ("text_ptr_hi", ""), 0xc9d4: ("scroll_ptr_hi", ""), 0xcb30: ("stable_target1_hi", ""),
    0xcb42: ("stable_target2_hi", ""), 0xcb59: ("memcopy_src_hi", ""), 0xcb5c: ("memcopy_dst_hi", ""),
    0xcb77: ("memand_src1_hi", ""), 0xcb7a: ("memand_src2_hi", ""), 0xcb7d: ("memand_dst_hi", ""),
    0xcba0: ("memfill_dst_hi", ""), 0xcc02: ("bar_update_target_hi", ""), 0xcd09: ("frame_handler_hi", ""),
    0xcd27: ("music_skip_inc2", ""), 0xcd7c: ("credits_hook_jmp2", ""), 0xcd7d: ("credits_hook_jmp3", ""),
    0xcf4b: ("bar_step_ptr_hi", ""), 0xcf6c: ("bar_spread_ptr_hi", ""),
}

# comments on instruction addresses (shown after the instruction)
C = {
    0xc000: "--- entry (SYS 49152) ---",
    0xc003: "mask both CIAs' interrupts",
    0xc009: "and acknowledge any pending",
    0xc00f: "BASIC and KERNAL out, I/O in; no KERNAL IRQ from here on",
    0xc013: "SID model detection; may swap in the other tune and patch the credits",
    0xc016: "memfill value 0",
    0xc022: "destination $e000",
    0xc029: "wipe $e000-$ff3f: bank 3's bitmap is blank, so it shows $d021 only",
    0xc02e: "VIC bank 3 ($c000-$ffff)",
    0xc033: "multicolour, 40 columns",
    0xc038: "screen $c400, bitmap $e000 (within the bank)",
    0xc03d: "bitmap mode, 25 rows, y-scroll 3",
    0xc047: "memand: bitmap2 = bitmap0 AND bitmap2 (masked copy of the picture)",
    0xc05e: "$a000-$bf3f &= $2000-$3f3f",
    0xc068: "copy picture_screen ($9000) -> screen3 ($c400), 1000 bytes",
    0xc08d: "... -> screen2 ($8400)",
    0xc0a8: "... -> $0400 (bank-0 screen for bitmap0 whenever $d018 = $18)",
    0xc0c3: "... -> screen1 ($4400), 620 bytes",
    0xc0de: "picture_colram ($93e8) -> colour RAM $d800, 1000 bytes",
    0xc0e8: "tune 0",
    0xc0eb: "clear screen0, write the credits row, clear its colour RAM",
    0xc0ee: "$3c frames per story character (NTSC)",
    0xc0f2: "$b4 frame pause after a story line (NTSC)",
    0xc0f6: "sequencer state: waiting",
    0xc0fa: "bar_anim_timer = $19, which is still BASIC's leftover (0 after a cold start); detect_video sets the real reload",
    0xc114: "NTSC or PAL: patch timing (sets seq_second / bar_anim_reload)",
    0xc117: "seq_timer = one second",
    0xc11a: "credits scroller indices",
    0xc11d: "run the sequencer once",
    0xc123: "raster IRQ only",
    0xc126: "clear raster bit 8",
    0xc12e: "first IRQ: to_credits_band at line $ec",
    0xc13e: "spin; everything else runs from the raster IRQ chain",
    0xc141: "--- video standard detection: does raster line $120 exist? (PAL: 312 lines, NTSC: 263) ---",
    0xc144: "wait for bit 8 clear ...",
    0xc149: "... then set (line 256+)",
    0xc14e: "line $120 seen -> PAL",
    0xc152: "still in the 256+ lines?",
    0xc157: "bit 8 dropped first: NTSC",
    0xc158: "(carry set only via the beq above)",
    0xc15a: "--- NTSC: 65-cycle lines, 60 Hz ---",
    0xc15c: "turn the 2-byte pads in bars_line into nop/nop: 2 cycles MORE per raster line (65 vs 63)",
    0xc16b: "end-of-bars delay $0c -> $0e",
    0xc171: "one second = 60 frames",
    0xc175: "bar animation every $25 frames",
    0xc17a: "--- PAL: 63-cycle lines, 50 Hz ---",
    0xc17c: "bar animation every $20 frames",
    0xc180: "disable the every-6th-frame music skip (inc music_skip -> nop nop)",
    0xc188: "second IRQ of stable_irq enters at the ldx #$08 before stable_delay instead of stable_irq2 (ldx #$09): 2 cycles less for 63-cycle lines",
    0xc190: "shorten the band/credits delays by 2 (or 4) for 63-cycle lines",
    0xc1da: "$32 frames per story character, $96 pause",
    0xc1e2: "one second = 50 frames",
    0xc1e6: "copy txt_pal (' PAL') over 'NTSC' in the credits text ($1dca)",
    0xc200: "--- frame handler while the story band is shown (via irq_frame at line $2a) ---",
    0xc202: "bitmap mode, y-scroll 3",
    0xc207: "VIC bank 1 ($4000): bitmap1 / screen1",
    0xc214: "text_timer 0: next character",
    0xc21d: "text_timer 1: hide the band row (colour RAM row 9 = brown)",
    0xc223: "fill value 9 (brown) ...",
    0xc22d: "... into colour RAM $d968 (row 9), 40 bytes",
    0xc23c: "next story character (self-modified operand)",
    0xc23f: "0 terminates the story",
    0xc246: "character into band_row (screen0 row 9) at text_col",
    0xc24c: "cursor block after it",
    0xc253: "colour RAM: char white, cursor white, two columns back yellow",
    0xc266: "end of the 40-column row?",
    0xc26a: "pause, then clear the row (text_timer counts 1 -> 0)",
    0xc270: "column 38 yellow",
    0xc277: "advance the text pointer",
    0xc28d: "next IRQ: irq_band_top at line $74",
    0xc2a0: "--- raster line $74: top of the story band (needs a stable raster) ---",
    0xc2b0: "double-IRQ raster sync, then jump to band_top_stable",
    0xc2b3: "(unused jmp, part of the original binary)",
    0xc2b6: "--- cycle-exact: top edge of the story band ---",
    0xc2bb: "short calibrated delay",
    0xc2cf: "bank 3: blank bitmap -> flat $d021 colour",
    0xc2e1: "band colour 7 (yellow)",
    0xc2eb: "delay (operand patched on PAL)",
    0xc2ee: "band colour 9 (brown)",
    0xc2fd: "bank 0 ($0000): bitmap0 / screen0, but ...",
    0xc300: "... text mode, 38 columns, hires, with the credits' fine x-scroll (shared with the band)",
    0xc30a: "screen $0c00 (screen0), charset $1800 = character ROM, lower case (VIC sees ROM there in bank 0)",
    0xc30f: "text mode: shows band_row (screen0 row 9) through the band",
    0xc320: "next IRQ: irq_band_bottom at line $80",
    0xc333: "--- raster line $80: bottom of the story band ---",
    0xc349: "--- cycle-exact: bottom edge of the story band ---",
    0xc355: "bank 3 (blank) ...",
    0xc364: "... back to bitmap mode",
    0xc36c: "yellow stripe",
    0xc37b: "black",
    0xc388: "bank 1: bitmap1 / screen1 below the band",
    0xc3a3: "next IRQ: irq_text_end at line $bb",
    0xc3b6: "--- raster line $bb: end of the picture rows in story mode ---",
    0xc3c0: "common end of frame (music, sequencer, credits band)",
    0xc3c3: "--- next value from bar_params into bar_spread ---",
    0xc800: "--- frame handler while the raster bars run (via irq_frame at line $2a) ---",
    0xc802: "bar_step 0: Y = bar_spread",
    0xc809: "bars_half_step = bar_step / 2",
    0xc80d: "Y = ((bar_step-1) | bar_spread) - 70*(bar_step+1) + bar_step/2 (mod 256): start index into the tables",
    0xc81f: "next IRQ: irq_bars at line $38, Y preserved as table index",
    0xc840: "--- raster line $38: start of the bars (needs a stable raster) ---",
    0xc856: "--- cycle-exact bar loop: one table entry per raster line ---",
    0xc85c: "table operands are patched by set_bar_bank_table / set_bar_colour_table",
    0xc85f: "$dd00 value for this line",
    0xc864: "$d020/$d021 colour for this line",
    0xc866: "Y += bar_step: next entry",
    0xc875: "2-byte pad (nop nop on NTSC)",
    0xc877: "3-cycle pad",
    0xc883: "switch VIC bank mid-line: another copy of the picture (or blank bank 3)",
    0xc8a8: "per-line dispatch: bars_dispatch_tab patches the jmp below to bars_line2 ($97), bars_line3 ($c3) or bars_end ($ed); 0 entries are skipped by the inx",
    0xc8ba: "4-cycle read of tmp_bank (absolute on purpose: timing)",
    0xc8c3: "--- reached through the dispatch table; the pattern repeats every 8 lines with the badlines ---",
    0xc8ed: "--- after the bars: delay then the common end of frame ---",
    0xc900: "--- raster line $ec: credits band at the bottom (stable raster) ---",
    0xc916: "--- cycle-exact: top of the credits band ---",
    0xc925: "light blue stripe ...",
    0xc932: "... blue band",
    0xc941: "bank 0, text mode, 38 columns, with the credits' fine x-scroll",
    0xc964: "next IRQ: irq_credits_end at line $fa",
    0xc977: "--- raster line $fa: end of the credits band ---",
    0xc98d: "--- cycle-exact: bottom of the credits band ---",
    0xc9a4: "back to bitmap mode and arm irq_frame",
    0xc9a8: "--- credits scroller: fine scroll 0, colour indices, step 1 ---",
    0xc9b8: "--- scroll the credits row one pixel; every 8th pixel shift the row and fetch a character ---",
    0xc9c3: "no wrap: just the colours",
    0xc9c7: "shift credits_row left by one character",
    0xc9d2: "next character (self-modified operand); 0 wraps to the start",
    0xc9f1: "colour RAM of row 24: two light-blue runners from credits_colram_cols ...",
    0xca09: "... each with a white head",
    0xca1a: "--- clear screen0 to spaces, copy credits_initial into the last row, clear its colour RAM ---",
    0xca31: "memcopy credits_initial ($1d80) -> credits_row ($0fc0), 40 bytes",
    0xcb00: "--- stable raster: double IRQ. First IRQ (jitter 0-2 cycles, it interrupts a jmp spin) arms a second one on the next line ---",
    0xcb0a: "next line",
    0xcb0f: "ack",
    0xcb12: "the second IRQ hits during these nops: jitter is now 0 or 1 cycle",
    0xcb2e: "operand patched: the cycle-exact handler. Normal exit on PAL (second IRQ enters at the ldx #$08); on NTSC only if the second IRQ was late",
    0xcb31: "--- second IRQ: remove the last cycle of jitter ---",
    0xcb38: "lda/cmp $d012 straddle a line boundary; beq +0 absorbs the odd cycle",
    0xcb40: "operand patched: the cycle-exact handler for this line",
    0xcb45: "--- delay about A cycles (7 per loop) ---",
    0xcb56: "--- copy X*256+Y bytes from memcopy_src to memcopy_dst (X=0: just Y bytes) ---",
    0xcb74: "--- memand_dst = memand_src1 AND memand_src2, X*256+Y bytes ---",
    0xcb9b: "--- fill X*256+Y bytes at memfill_dst with memfill_value ---",
    0xcbb0: "--- X/Y = lo/hi of the $d020/$d021 table used by bars_line ---",
    0xcbc9: "--- X/Y = lo/hi of the $dd00 table used by bars_line ---",
    0xcc00: "--- per-frame bar-table update, target patched by the sequencer (hook_rts = none) ---",
    0xcc04: "--- style A: 10 colour cells per frame along bars_a_lookup ---",
    0xcc5a: "--- style B: 32- and 16-entry patterns written along bars_b_lookup32/16 ---",
    0xccd4: "--- style C: every bar_anim_reload frames swap 8-byte halves of bars_colour_tab0 ---",
    0xcd02: "--- raster line $2a: start of frame; ack and jump to the current frame handler ---",
    0xcd07: "operand patched: frame_bars or frame_text",
    0xcd0a: "--- end of frame: colours black, bank 0, bitmap mode, music, sequencer ---",
    0xcd26: "NTSC: skip the tune every 6th frame (60 -> 50 calls/s); nop nop on PAL",
    0xcd35: "tune play call",
    0xcd49: "next IRQ: irq_credits_band at line $ec",
    0xcd5f: "--- after the credits band: restore and arm irq_frame at line $2a ---",
    0xcd7b: "patched to nop nop nop when the story ends, so the credits scroll runs",
    0xcd7e: "--- credits scroll + bar update, then irq_frame at line $2a ---",
    0xcd92: "next IRQ: irq_frame at line $2a",
    0xcda2: "spin (the actual main loop address)",
    0xce00: "--- sequencer, once per frame from frame_end ---",
    0xce04: "one more second",
    0xce0a: "fading? then only fade_step",
    0xce11: "state 0: nothing",
    0xce16: "$f1: initial wait -> bar tables 2, first spread, state $f2",
    0xce32: "$f2: bars grow until bar_param_idx hits $7f, then switch to the story (frame_text), state 0",
    0xce4e: "$f3: story over, wait for bar_param_idx to wrap, state 1",
    0xce5e: "state 1: set up style B (tables 1, update_bars_b, step 1, spread $8c)",
    0xce88: "state 2: run style B, after 18 s fade to the next",
    0xce96: "state 3: set up style C (tables 0, update_bars_c, animated positions)",
    0xcebb: "state 4: run style C (animate), after 20 s next",
    0xcecc: "state 5: set up style D (colour $9f00 / bank $0a00, update_bars_d)",
    0xcefe: "state 7: set up style A (tables 3, update_bars_a)",
    0xcf30: "--- next style 1..8 (wraps to 1) and start a $20-frame fade ---",
    0xcf40: "--- restart the one-second timer ---",
    0xcf49: "--- bar_spread / bar_step from the two cyclic 896-byte tables ---",
    0xcf8c: "--- fade: shrink the bars with the $4060/$4080 tables ---",
    0xcfa5: "--- story finished: state $f3, enable the credits scroll. (The row-9 colour restore below is dead: the memfill right after paints it brown again) ---",
    0xcfa7: "restore colour RAM row 9 from picture_colram ($9550 = row 9)",
    0xcfdc: "credits_hook_jmp -> nop nop nop",
    0xcfe7: "frame handler back to frame_bars",
    0xed92: "--- SID model detection (test bit + oscillator 3 read-back) ---",
    0xed95: "wait for raster line 255",
    0xeda5: "sawtooth after the test bit",
    0xedaa: "OSC3 bit 0 tells the model apart (codebase64 detection: reads 3 on a 6581, 2 on an 8580)",
    0xedae: "bit clear: keep the tune at $1000 and 'NTSC / 8580' in the credits",
    0xedb7: "copy music_alt ($e000, $0d72 bytes) -> $1000: the 6581 version of the tune",
    0xedcd: "copy txt_6581 over '8580' in the credits text",
    0x0b30: "--- style D: two 24-cell runners along bars_d_lookup, writing bank/colour tables ---",
    0x1000: "--- tune: a stand-alone player with init/play jumps (Obliterator918/STRATE) ---",
}


def load_image(path):
    d = open(path, 'rb').read()
    base = d[0] | d[1] << 8
    mem = bytearray(65536)
    mem[base:base + len(d) - 2] = d[2:]
    return mem, base, base + len(d) - 3


def main():
    unp, seedf, outdir = sys.argv[1:4]
    mem, base, end = load_image(unp)
    assert (base, end) == (LO, HI), "unexpected image bounds"
    seeds = {int(l.split()[0], 16) for l in open(seedf) if l.strip() and not l.startswith('#')}
    seeds.add(ENTRY)
    code = m6502.discover(mem, seeds, LO, HI)

    # labels: control-flow targets and absolute operands inside the image
    refs = set()
    for pc in code:
        mn, mode, _, arg = m6502.decode(mem, pc)
        t = m6502.target(pc, mn, mode, arg)
        if t is not None:
            refs.add(t)
        elif mode in ("abs", "abx", "aby", "ind") and LO <= arg <= HI:
            refs.add(arg)
    labels = {}
    for a in refs:
        if 0xd000 <= a <= 0xdfff: continue          # I/O: named in HW, no bytes emitted there
        if a in NAMES: labels[a] = NAMES[a]
        elif a in SMC: labels[a] = SMC[a][0]
        elif a - 1 in SMC: labels[a] = SMC[a - 1][0] + "_hi"
        else: labels[a] = ("L_%04x" if a in code else "D_%04x") % a
    for a, n in NAMES.items():
        labels.setdefault(a, n)

    def L(a, w):
        if w == 1: return ZP.get(a, "$%02x" % a)
        if a in labels: return labels[a]
        if a in HW: return HW[a]
        return "$%04x" % a

    # which addresses are at an emit boundary (instruction start or data-run start)?
    region_of = {}
    for s, e, f in REGIONS:
        for a in range(s, e + 1): region_of[a] = f

    files = {}
    def out(f, line): files.setdefault(f, []).append(line)

    emitted = set()
    for (s, e, f) in REGIONS:
        fname = f or "main.asm"
        out(fname, "")
        out(fname, "* = $%04x" % s)
        pc = s
        while pc <= e:
            if pc in labels:
                out(fname, "%s:" % labels[pc]); emitted.add(pc)
            if pc in code:
                n = code[pc]
                ins = m6502.fmt(mem, pc, L)
                c = C.get(pc)
                out(fname, "    %-28s // %s" % (ins, c) if c else "    " + ins)
                pc += n
                continue
            # data run
            d0 = pc
            while pc <= e and pc not in code and (pc == d0 or pc not in labels):
                pc += 1
            i = d0
            while i < pc:
                z = i
                while z < pc and mem[z] == 0: z += 1
                if z - i >= 32:
                    out(fname, "    .fill %d, 0" % (z - i)); i = z; continue
                n = min(16, pc - i)
                out(fname, "    .byte " + ",".join("$%02x" % b for b in mem[i:i + n]))
                i += n

    # labels that fall inside an instruction or a data line: define them explicitly
    inside = sorted(a for a in labels if a not in emitted)
    smc_lines = ["", "// Self-modified operands and other addresses inside instructions or data lines"]
    for a in inside:
        c = SMC.get(a, ("", ""))[1]
        smc_lines.append("    .label %-24s = $%04x%s" % (labels[a], a, ("   // " + c) if c else ""))

    zp_lines = ["", "// Zero-page variables"]
    for a in sorted(ZP):
        zp_lines.append("    .label %-18s = $%02x   // %s" % (ZP[a], a, ZP_COMMENTS.get(a, "")))

    hw_lines = ["", "// Hardware registers (same names as C64-Standards/include/c64_constants.asm)"]
    for a in sorted(HW):
        hw_lines.append("    .label %-16s = $%04x" % (HW[a], a))

    header = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "header.asm")).read().rstrip("\n").split("\n")
    main_lines = header + hw_lines + zp_lines + smc_lines
    main_lines += ["", "#import \"data_text.asm\"", "#import \"music.asm\"", "#import \"data_bitmaps.asm\"",
                   "#import \"data_tables.asm\"", "#import \"music_alt.asm\"", "",
                   "// ---------------------------------------------------------------------------",
                   "// Code. The routine at $0b30 and the SID detection at $ed92 live between data.",
                   "// ---------------------------------------------------------------------------"]
    main_lines += files.pop("main.asm")
    open(os.path.join(outdir, "main.asm"), "w").write("\n".join(main_lines) + "\n")
    heads = {
        "data_text.asm": "// $0801-$0b2f and $0b99-$0fff: BASIC stub (10 SYS (49152)), the story text in screen\n// codes (0-terminated, read by frame_text), the ' PAL' / '6581' patch strings, bar style\n// D patterns, and screen0 ($0c00: bank-0 screen, cleared at start-up; row 9 is the story\n// band, row 24 the credits scroller).",
        "music.asm": "// $1000-$1fff: the tune (init $1000, play $1003) with its data, credits_initial (the first\n// credits row) and credits_text, the 0-terminated scroll text that start-up patches with\n// the detected SID model and video standard. Player code is listed as found; not annotated.",
        "data_bitmaps.asm": "// $2000-$3fff bitmap0 (the galaxy, VIC bank 0), $4400-$47ff screen1, $6000-$7fff\n// bitmap1 (bank 1), $a000-$bfff bitmap2 (bank 2; start-up ANDs bitmap0 into it).\n// The bars switch $dd00 per raster line between these banks.",
        "data_tables.asm": "// $4000-$43ff and $8000-$9fff: raster-bar tables. Per-line $dd00 (bank) and\n// $d020/$d021 (colour) tables in pairs, lookups and patterns for the four bar styles,\n// bars_delay_tab, bar_params and the two cyclic position tables, picture_screen and\n// picture_colram (copied to the VIC banks and colour RAM at start-up), screen2 ($8400).",
        "music_alt.asm": "// $e000-$ed91: the 6581 version of the tune, copied to $1000 by sid_detect when the\n// oscillator-3 read-back says 6581 (the $1000 copy is the 8580 version). Afterwards\n// $e000-$ff3f is wiped: it is VIC bank 3's blank bitmap during the demo.",
    }
    for f, lines in files.items():
        open(os.path.join(outdir, f), "w").write(heads[f] + "\n" + "\n".join(lines) + "\n")
    print("code bytes:", sum(code.values()), "labels:", len(labels), "files:", ", ".join(["main.asm"] + sorted(files)))


if __name__ == "__main__":
    main()
