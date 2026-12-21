"""Names and comments for swinth.asm (consumed by gen_source.py).

NAMES_EXTRA  runtime address -> (label, short comment)      (overrides gen_source.NAMES)
BLOCK        runtime address -> comment lines printed before the label
INLINE       runtime address -> comment appended to that instruction
EXTERN       address outside the image (ROM, zero page, hardware) -> (name, width)

Things marked "(inferred)" were deduced from reading the code, not from documentation.
Everything else was read directly from the code or measured in VICE.
"""

# ---------------------------------------------------------------------------
# Addresses outside the image
# ---------------------------------------------------------------------------
EXTERN = {
    # zero page / BASIC work area
    0x0073: ("CHRGET", 1), 0x0079: ("CHRGOT", 1),
    0x0001: ("CPU_PORT", 1),
    0x002d: ("VARTAB", 1), 0x002e: ("VARTAB_HI", 1),
    0x00fb: ("ZP_FB", 1), 0x00fc: ("ZP_FC", 1), 0x00fd: ("ZP_FD", 1), 0x00fe: ("ZP_FE", 1),
    0x00c3: ("gfx_ptr", 1), 0x00c4: ("gfx_ptr_hi", 1),
    0x0061: ("ln_dx_lo", 1), 0x0062: ("FAC1_MANT1", 1), 0x0063: ("ln_dy", 1),
    0x0064: ("ln_err_lo", 1), 0x0065: ("ln_err_hi", 1), 0x0066: ("ln_flags", 1),
    0x0069: ("ln_xbit", 1), 0x006a: ("ln_ybit", 1), 0x006b: ("ln_cnt_lo", 1), 0x006c: ("ln_cnt_hi", 1),
    0x00a2: ("JIFFY_LO", 1),
    0x008c: ("RNDX", 1), 0x008d: ("RNDX2", 1), 0x008e: ("RNDX3", 1), 0x008f: ("RNDX4", 1),
    0x0070: ("FAC1_ROUND", 1),
    0x009e: ("eng_ptr", 1), 0x009f: ("eng_ptr_hi", 1),
    0x00b0: ("zp_b0", 1), 0x00b1: ("zp_b1", 1),
    0x0009: ("zp_09", 1), 0x000a: ("zp_0a", 1),
    # RAM vectors
    0x0300: ("VEC_ERROR", 2), 0x0301: ("VEC_ERROR_HI", 2),
    0x0308: ("VEC_EXEC", 2), 0x0309: ("VEC_EXEC_HI", 2),
    0x0310: ("USR_JMP", 2), 0x0311: ("USR_VEC", 2), 0x0312: ("USR_VEC_HI", 2),
    0x0314: ("VEC_IRQ", 2), 0x0315: ("VEC_IRQ_HI", 2),
    # ROM
    0xffd2: ("CHROUT", 2), 0xffe4: ("GETIN", 2),
    0xea31: ("KERNAL_IRQ", 2),
    0xa7e7: ("BASIC_EXEC_NEXT", 2), 0xb79e: ("BASIC_GETBYTE", 2), 0xb79b: ("BASIC_COMMA_GETBYTE", 2),
    0xaeff: ("BASIC_CHKCHR", 2), 0xad8a: ("BASIC_FRMNUM", 2), 0xb7f7: ("BASIC_GETADR", 2),
    0xb248: ("BASIC_ILLEGAL_QUANTITY", 2), 0xb8d7: ("BASIC_NORMALIZE_FAC", 2),
    # SWINTH ring buffers: the last 81 segments (indices 0..$50) of the two moving points
    0x1800: ("ring_x1", 2), 0x1850: ("ring_y1", 2), 0x18a0: ("ring_x2", 2), 0x18f0: ("ring_y2", 2),
    # VIC-II
    0xd011: ("VIC_CTRL1", 2), 0xd016: ("VIC_CTRL2", 2), 0xd018: ("VIC_MEMPTR", 2),
    0xd020: ("VIC_BORDER", 2), 0xd021: ("VIC_BG0", 2),
    # SID
    0xd400: ("SID_V1_FREQ_LO", 2), 0xd401: ("SID_V1_FREQ_HI", 2),
    0xd402: ("SID_V1_PW_LO", 2), 0xd403: ("SID_V1_PW_HI", 2),
    0xd404: ("SID_V1_CTRL", 2), 0xd405: ("SID_V1_AD", 2), 0xd406: ("SID_V1_SR", 2),
    0xd416: ("SID_FILTER_HI", 2), 0xd417: ("SID_FILTER_RES", 2), 0xd418: ("SID_MODE_VOL", 2),
    0xfffa: ("NMI_VEC", 2), 0xffff: ("IRQ_VEC_HI", 2),
}

# ---------------------------------------------------------------------------
# Names
# ---------------------------------------------------------------------------
NAMES_EXTRA = {
    # ---- BASIC wedge ("graphics package") ---------------------------------
    0x0950: ("gfx_install",     "SYS 2384: hook the BASIC wedge (jmp hook_install)"),
    0x0953: ("gfx_end",         "text mode + restore vectors + clear screen   (= the wedge's  \u00a3E)"),
    0x0956: ("gfx_multi",       "multicolour bitmap on, bitmap cleared        (= \u00a3G)"),
    0x0959: ("gfx_hires",       "hires bitmap on, bitmap cleared              (= \u00a3H)"),
    0x095c: ("gfx_text",        "text mode, keep vectors, clear screen        (= \u00a3T)"),
    0x095f: ("gfx_plot",        "plot a pixel   X=x low  Y=x high  A=y"),
    0x0962: ("gfx_plot_xor",    "same, but XOR the pixel instead of replacing it"),
    0x0965: ("gfx_line",        "line from the last plotted point   A=x low  X=x high  Y=y"),
    0x0968: ("gfx_colours",     "set screen/colour RAM + background without clearing the bitmap"),
    0x096b: ("gfx_set_ink",     "X = 0..3: pick the pixel colour (pattern gfx_ink_tab[X])"),
    0x096e: ("gfx_scr_fill",    "byte poured into screen RAM ($0400-$07FF): colours #1/#2"),
    0x096f: ("gfx_col_fill",    "byte poured into colour RAM ($D800-): colour #3"),
    0x0970: ("gfx_border",      "border colour"),
    0x0971: ("gfx_ink",         "pixel pattern used by plot/line: $00 / $55 / $AA / $FF"),
    0x0972: ("gfx_x_lo",        "last x (low); in multicolour x/2"), 0x0973: ("gfx_x_hi", "last x (high)"),
    0x0974: ("gfx_y",           "last y, already flipped: row = 199 - y"),
    0x0975: ("gfx_last_ptr",    "bitmap cell (8-byte column) address of the last plot, low; the byte is + (gfx_y & 7)"),
    0x0976: ("gfx_last_ptr_hi", "... (high)"),
    0x0977: ("gfx_mode",        "bit7 = XOR plot"),
    0x0978: ("gfx_multi_flag",  "bit7 = multicolour mode"),
    0x0979: ("gfx_xor_mask",    "scratch for the plot routine"),
    0x097a: ("gfx_arg1",        "\u00a3C argument 1"), 0x097b: ("gfx_arg2", "\u00a3C argument 2"),
    0x097c: ("gfx_arg3",        "\u00a3C argument 3"),
    0x099c: ("hook_install",    "point USR, the error vector and the execute vector at this package"),
    0x09bb: ("hook_error",      "error vector: leave graphics mode first, then run the normal handler"),
    0x09c1: ("wedge_end",       "\u00a3E: restore the execute + USR vectors, then fall into \u00a3T"),
    0x09d5: ("wedge_text",      "\u00a3T: back to text mode"),
    0x09fc: ("hook_exec",       "execute vector: is this statement a  \u00a3  command?"),
    0x0a08: ("wedge_cmd",       "it is: fetch the letter and look it up in wedge_letters"),
    0x0a19: ("wedge_dispatch",  "push the handler address (RTS-style) and return into it"),
    0x0a2d: ("wedge_letters",   "command letters; index = index into wedge_vectors"),
    0x0a35: ("wedge_vectors",   "handler address - 1, one word per letter"),
    0x0a45: ("wedge_colours",   "\u00a3C a[,b[,c]]: parse the arguments, then set the colours"),
    0x0a74: ("gfx_colours_impl",""),
    0x0aab: ("wedge_x",         "\u00a3X: (carry-trick entry, see wedge_p)"),
    0x0aad: ("wedge_p",         "\u00a3P x,y [TO x,y ...]: plot a point and draw lines (TO token = $A4)"),
    0x0aff: ("wedge_m",         "\u00a3M n: set the pixel pattern (n = 0..3)"),
    0x0b06: ("gfx_set_ink_impl",""),
    0x0b0d: ("gfx_multi_impl",  "carry SET: multicolour (160x200, 4 colours)"),
    0x0b0f: ("gfx_hires_impl",  "carry CLEAR: hires (320x200). Entered in the middle of the bcc at $0b0e"),
    0x0b29: ("gfx_clear",       "zero the bitmap $2000-$3FFF"),
    0x0b38: ("gfx_fill_screen", "fill screen RAM with gfx_scr_fill; in multicolour also colour RAM with gfx_col_fill"),
    0x0b8a: ("gfx_plot_xor_impl","carry SET: XOR plot"),
    0x0b8c: ("gfx_plot_impl",   "carry CLEAR: replace plot"),
    0x0c00: ("gfx_line_impl",   "Bresenham line, drawn in both multicolour and hires"),
    0x0d2b: ("gfx_load_masks",  "copy the 4 pixel masks for the current mode into gfx_mask_work"),
    0x0d41: ("gfx_mask_src",    "hires masks $80 $40 $20 $10, multicolour masks $C0 $30 $0C $03"),
    0x0d49: ("gfx_row_lo",      "address of each character row in the bitmap, low bytes (25 rows)"),
    0x0d62: ("gfx_row_hi",      "... high bytes ($2000, $2140, ...: 320 bytes per row)"),
    0x0d7b: ("gfx_mask_work",   "8 pixel masks: first four copied by gfx_load_masks, last four fixed"),
    0x0d83: ("gfx_ink_tab",     "pixel patterns for ink 0..3"),
    0x0d87: ("gfx_next_col",    "next pixel column inside a byte (wraps; the line code then moves 8 bytes)"),
    0x0d8a: ("gfx_col_mask",    "$04 = hires, $00 = multicolour; also entry [3] of gfx_next_col (the 4 bytes after it are entries 4..7)"),
    0x0d8f: ("usr_random",      "USR(0): returns a random number 0..1 in FAC1"),
    # ---- SWINTH --------------------------------------------------------
    0x0deb: ("opt_colour1",     "F1: colour #1 (screen RAM, high nibble)"),
    0x0dec: ("opt_colour2",     "F3: colour #2 (screen RAM, low nibble)"),
    0x0ded: ("opt_colour3",     "F5: colour #3 (colour RAM)"),
    0x0dee: ("opt_tail",        "tail length: digit*8+7 (0-9 keys) = highest ring-buffer index"),
    0x0def: ("opt_max_incr",    "I: random step mask $1F/$0F/$07/$03"),
    0x0df0: ("opt_min_incr",    "E: smallest step, 1 or 2"),
    0x0df1: ("init_x1",         "start x of point 1 (ring slot 0)"),
    0x0df2: ("init_y1",         "start y of point 1"),
    0x0df3: ("init_x2",         "start x of point 2"),
    0x0df4: ("init_y2",         "start y of point 2"),
    0x0df5: ("opt_hsym",        "H: bit7 = mirror left/right"),
    0x0df6: ("opt_vsym",        "V: bit7 = mirror up/down"),
    0x0df7: ("vsym_pass",       "scratch: bit7 = still has to draw the vertically mirrored copy"),
    0x0df8: ("head",            "ring-buffer slot being overwritten now (counts down)"),
    0x0df9: ("prev",            "slot written last frame"),
    0x0dfa: ("vel_x1", "x velocity of point 1 (signed)"), 0x0dfb: ("vel_y1", "y velocity of point 1"),
    0x0dfc: ("vel_x2", "x velocity of point 2"),          0x0dfd: ("vel_y2", "y velocity of point 2"),
    0x0dfe: ("seg_x1", "segment being drawn: x1"), 0x0dff: ("seg_y1", "... y1"),
    0x0e00: ("seg_x2", "... x2"),                  0x0e01: ("seg_y2", "... y2"),
    0x0e02: ("colour_slot",     "ink (1..3) used for the line being drawn"),
    0x0e03: ("opt_random_col",  "F7: bit7 set = cycle the ink 1,2,3 and give that ink a random colour (jiffy & 15); clear = pick a random ink 1..3"),
    0x0e04: ("erase_pass",      "bit7 clear: drawing the old segment in ink 0 (erase); set: drawing the new one"),
    0x0e05: ("song_no",         "next song for the music engine ($91, then 2..9, then $91 again)"),
    0x0e06: ("main",            "program entry (via start)"),
    0x0e2d: ("print_title",     "print the zero-terminated text at title_text"),
    0x0e3c: ("wait_key",        "title screen: STOP quits to BASIC, SPACE starts"),
    0x0e48: ("run_start",       "SPACE pressed: reset the patterns and begin"),
    0x0e91: ("main_loop",       "song bookkeeping, keys, one animation step (no frame sync)"),
    0x0ebc: ("read_key",        "poll the keyboard (GETIN)"),
    0x0f5e: ("draw_step",       "erase the oldest segment, make a new one, draw it"),
    0x1038: ("draw_segment",    "draw ring slot [head] (and its mirrored copies)"),
    0x10c4: ("apply_colours",   "gfx_colours with the three option colours"),
    0x10dd: ("new_ink",         "choose the ink for the next line (random or cycling)"),
    0x1108: ("rnd_velocity",    "new velocity; carry clear = positive, carry set = negative"),
    0x110a: ("rnd_velocity_pos","positive velocity: (random & opt_max_incr) + opt_min_incr"),
    0x1117: ("rnd_velocity_neg","negative velocity: (random & opt_max_incr) - opt_max_incr - opt_min_incr"),
    0x1128: ("reset_pattern",   "empty the tail and restart the picture"),
    0x1136: ("plot_or_xor",     "plot with replace (erase pass) or XOR (draw pass)"),
    0x1141: ("title_text",      "title/help screen, PETSCII, zero terminated"),
    0x1301: ("install_overlay", "copy the stub to $02DA and the engine to $9000 (relative to VARTAB $2D/$2E)"),
    # ---- stub -----------------------------------------------------------
    0x02da: ("music_call",      "X = song+1: start a song. X = 0: stop.  Operand at +1 ($02DB) is set by the caller; the engine zeroes it when the song ends."),
    0x02dd: ("music_enter",     "save $01, bank the KERNAL (and BASIC) out, jump into the engine"),
    0x02e7: ("music_irq",       "the IRQ vector points here: one engine tick per interrupt"),
    0x02ea: ("music_tick",      "X := $30  ->  the engine sees X-1 = $2F = 'play one tick'"),
    0x02ee: ("music_ret2",      "engine returns here after a start/stop call: restore $01, CLI, RTS"),
    0x02f3: ("music_irq_ret",   "engine returns here after a tick: restore $01, jump to the previous IRQ vector (normally $EA31)"),
    0x02f6: ("music_chain",     "JMP operand ($02F7/8) is overwritten with the original IRQ vector"),
    # ---- engine entry points -------------------------------------------
    0x9000: ("engine_entry",    "X-1 = $2F: play a tick; $FF: stop; anything else: start that song"),
    0x9009: ("eng_not_tick",    ""),
    0x9010: ("eng_start_song",  "X-1 = song number"),
    0x9029: ("eng_load_voice",  "voice pointers = song table entry + $A000 (3 words per entry)"),
    0x90af: ("eng_hook_irq",    "install the IRQ hook (once)"),
    0x90e0: ("eng_done",        ""),
    0x90e3: ("eng_init_voice",  "A = 0 normal, 1 = follower; X = voice*7"),
    0x915e: ("eng_init_rts",    ""),
    0x9161: ("eng_stop",        "X=0: put the original IRQ vector back and clear every voice"),
    0x9198: ("eng_tick",        "called once per IRQ with X = 0"),
    0x919d: ("eng_voice",       "per voice: run the state machine, then the effects"),
    0x91a5: ("eng_next_voice",  ""),
    0x91b3: ("eng_scan_idle",   "second pass: look for voices still in state 4"),
    0x91d0: ("eng_state_chk",   ""),
    0x9205: ("eng_pitch_sweep", "pitch sweep (v_sweep_state: 0 off, 1 rising, 2 falling)"),
    0x92be: ("eng_pw_sweep",    "pulse-width sweep (v_pw_state: 0 off, 1 rising, 2 falling)"),
    0x9379: ("eng_fx_volume",   "volume sweep, vibrato, filter sweep"),
    0x9389: ("eng_fx_filter",   ""),
    0x93fa: ("eng_write_sid",   "write frequency, pulse width, filter and volume to the SID"),
    0x944a: ("eng_start_length","gate is off: start the length counter (default length + extra)"),
    0x946e: ("eng_note_end",    "note finished"),
    0x948e: ("eng_cmd_done",    "command done: remember its length, state := fetch next"),
    0x949f: ("eng_fetch",       "advance to the next command and decode it"),
    0x9523: ("eng_decode",      ""),
    0x9547: ("eng_note",        "plain note (type 0 / 1)"),
    0x9562: ("eng_note_dur",    "read the duration byte"),
    0x957e: ("eng_cmd02",       "cmd $02 n: gate-off length appended to every note/rest (the note itself lasts v_dur)"),
    0x958a: ("eng_cmd03",       "cmd $03: attack/decay + sustain/release"),
    0x959c: ("eng_cmd04",       "cmd $04: waveform / control register"),
    0x95b2: ("eng_cmd05",       "cmd $05: note with a pitch sweep oscillating between its start and top frequencies"),
    0x962a: ("eng_note_fx",     "common note start: filter / volume / vibrato / pulse width, then key on"),
    0x96e7: ("eng_cmd06",       "cmd $06: filter setup + cutoff sweep"),
    0x976e: ("eng_cmd07",       "cmd $07: pulse width + pulse-width sweep"),
    0x980b: ("eng_cmd08",       "cmd $08 off.lo off.hi N c1 c2 c3: jump back N times (body plays N+1 times); c1..c3 are per-voice counters written INTO the song data"),
    0x9860: ("eng_cmd09",       "cmd $09: master volume + volume sweep"),
    0x98d8: ("eng_cmd0a",       "cmd $0A: call a subroutine inside the voice stream"),
    0x9920: ("eng_cmd0b",       "cmd $0B: gate off"),
    0x9931: ("eng_cmd0c",       "cmd $0C: return from subroutine / end of voice"),
    0x9983: ("eng_cmd0d",       "cmd $0D: glide speed"),
    0x9995: ("eng_cmd0e",       "cmd $0E: vibrato"),
    0x99ca: ("eng_cmd0f",       "cmd $0F n: call (gosub) this voice's stream of song n-1; n = 0: the next song after the current position; $0C returns"),
    0x9a43: ("eng_cmd10",       "cmd $10: silence the voice (TEST bit, frequency 0)"),
    0x9963: ("eng_voice_end",   "this voice is finished"),
    0x9a61: ("eng_sync_followers",""),
    0x9b8d: ("eng_glide_note",  "note with glide (cmd $0D enabled): work out the glide rate"),
    0x9c8e: ("eng_vol_sweep",   ""),
    0x9cfb: ("eng_vibrato",     ""),
    0x9d6b: ("eng_negate_vib",  ""),
    # ---- engine variables (interleaved: voice0 at +0, voice1 at +7, voice2 at +14) ----
    0x9a9c: ("v_ptr_lo",   "pointer to the current command in the voice's song stream"),
    0x9a9d: ("v_ptr_hi",   ""),
    0x9a9e: ("v_state",    "0 idle, 1 length counter, 2 rest, 3 gate counter, 4 fetch next command"),
    0x9a9f: ("v_cmd_len",  "length-1 of the last command: added to v_ptr to reach the next one"),
    0x9aa0: ("v_len_ctr",  "state 1 down-counter"),
    0x9aa1: ("v_len_def",  "gate-off (release) length appended to every note and rest (cmd $02)"),
    0x9aa2: ("v_gate_ctr", "state 2/3 down-counter: note duration / rest"),
    0x9ab1: ("v_dur",      "duration of the current note"),
    0x9ab2: ("v_ctrl",     "SID control register shadow (waveform bits, gate = bit0)"),
    0x9ab3: ("v_sweep_top_lo", "pitch sweep: upper limit"),
    0x9ab4: ("v_sweep_top_hi", ""),
    0x9ab5: ("v_sweep_up_lo",  "pitch sweep: rate up; if hi bit7: lo = live down-counter, reloaded from hi&$7F, step 1 per expiry"),
    0x9ab6: ("v_sweep_up_hi",  ""),
    0x9ab7: ("v_sweep_state",  "0 off, 1 rising, 2 falling"),
    0x9ac6: ("v_sweep_dn_lo",  "pitch sweep: rate down"),
    0x9ac7: ("v_sweep_dn_hi",  ""),
    0x9ac8: ("v_freq_lo",  "current frequency"),
    0x9ac9: ("v_freq_hi",  ""),
    0x9aca: ("v_vib_state","vibrato: 0 off, 1/2 running"),
    0x9acb: ("v_vol_state","master volume sweep (voice owns the sweep): 0 off, 1 up, 2 down"),
    0x9acc: ("v_flt_state","filter cutoff sweep: 0 off, 1 up, 2 down"),
    0x9adb: ("v_vib_rate_lo",  "vibrato speed (slow mode as for the pitch sweep: hi bit7 = lo is a countdown, period hi&$7F)"),
    0x9adc: ("v_vib_rate_hi",  ""),
    0x9add: ("v_vib_depth_lo", "vibrato depth"),
    0x9ade: ("v_vib_depth_hi", ""),
    0x9adf: ("v_pw_lo",    "current pulse width"),
    0x9ae0: ("v_pw_hi",    ""),
    0x9ae1: ("v_pw_state", "pulse width sweep: 0 off, 1 up, 2 down"),
    0x9af0: ("v_pw_top_lo","pulse width sweep: upper limit"),
    0x9af1: ("v_pw_top_hi",""),
    0x9af2: ("v_pw_up_lo", "pulse width sweep: rate up"),
    0x9af3: ("v_pw_up_hi", ""),
    0x9af4: ("v_pw_dn_lo", "pulse width sweep: rate down"),
    0x9af5: ("v_pw_dn_hi", ""),
    0x9af6: ("v_flt_set",  "direction (1 up / 2 down) that restarts the cmd $06 sweep at every note; 0 = free-running (last cmd byte non-zero) or no sweep"),
    0x9b05: ("v_pw_bot_lo","pulse width sweep: lower limit (the smaller of the two values given to cmd $07; the initial width if it is the smaller)"),
    0x9b06: ("v_pw_bot_hi",""),
    0x9b07: ("v_sweep_bot_lo", "pitch sweep: lower limit"),
    0x9b08: ("v_sweep_bot_hi", ""),
    0x9b09: ("v_stack",    "subroutine stack depth in bytes (0..14, 7 return addresses)"),
    0x9b0a: ("v_vib_off_lo","vibrato offset added to the frequency"),
    0x9b0b: ("v_vib_off_hi",""),
    0x9b1a: ("v_pw_set",   "direction (1/2) that restarts the cmd $07 sweep at every note; 0 = free-running or none"),
    0x9b1b: ("v_vol_set",  "direction (1/2) that restarts the cmd $09 sweep at every note; 0 = free-running or none"),
    0x9b2f: ("v_follow",   "non-zero: voice shares a score with another voice (set from the song-number flags)"),
    0x9b30: ("v_loop_idx", "number of cmd $08 repeats in progress (inc on entry, dec on exit; 0 = zero the data counter first)"),
    0x9b31: ("v_start_lo", "start of the voice's stream (song table + $A000)"),
    0x9b32: ("v_start_hi", ""),
    0x9b33: ("v_extra_len","extra gate-off length for the current note (added once to v_len_def, then cleared)"),
    0x9b34: ("v_glide_lo", "glide speed G (15 bits, cmd $0D): each tick moves G/65536 of the starting distance"),
    0x9b35: ("v_glide_hi", "bit7 = glide on (bits 0-6 = high bits of G)"),
    0x9b44: ("vol_max",    "volume sweep: upper limit"),
    0x9b45: ("vol_min",    "volume sweep: lower limit (the smaller of the two values given to cmd $09)"),
    0x9b46: ("vol_up",     "volume sweep: rate up (bit7 = slow mode)"),
    0x9b47: ("vol_up_ctr", ""),
    0x9b48: ("vol_dn",     "volume sweep: rate down"),
    0x9b49: ("vol_dn_ctr", ""),
    0x9b4a: ("vol_cur",    "current master volume 0..15"),
    0x9b4b: ("flt_cur",    "current filter cutoff (SID $D416)"),
    0x9b4c: ("flt_max",    "filter sweep: upper limit"),
    0x9b4d: ("flt_min",    "filter sweep: lower limit (the smaller of the two values given to cmd $06)"),
    0x9b4e: ("flt_up",     "filter sweep: rate up (bit7 = slow mode as for the pitch sweep; the *_ctr byte is the countdown)"),
    0x9b4f: ("flt_up_ctr", ""),
    0x9b50: ("flt_dn",     "filter sweep: rate down"),
    0x9b51: ("flt_dn_ctr", ""),
    0x9b52: ("v_ret_stack","return addresses: 14 bytes per voice (3 x 14 = $2A)"),
    0x9b7c: ("flt_mode",   "filter mode bits, ORed into the volume register ($D418)"),
    0x9b7d: ("eng_keep",   "non-zero: do not clear the voice effects at song start (never set)"),
    0x9b7e: ("eng_tmp",    "scratch"),
    0x9b7f: ("eng_song",   "song number at start; during a tick: current voice X (restored in eng_note) and cmd $08 scratch"),
    0x9b80: ("eng_leader", "flagged voice (x*7) that last ended a note (drives the followers); 0 at song start"),
    0x9b81: ("eng_leader2","source voice (x*7) chosen by song flag bits 4-5"),
    0x9b82: ("eng_done_mask","voice X sets the bits of (X+2): voice 1 $02, voice 2 $09, voice 3 $10; $1B = all finished"),
    0x9b83: ("eng_mul_a",  "32-bit multiply work (glide rate)"),
    0x9b8b: ("song_base_lo","song data base address ($A000)"),
    0x9b8c: ("song_base_hi",""),
    0x9d82: ("eng_free",   "unused, zero-filled up to the song table"),
    0xa000: ("song_table", "11 entries of 8 bytes: 3 voice pointers (relative to song_base) + 2 unused bytes"),
}

# song voice streams ($A000 + table pointer): name them after the table
_SONGS = {
    0: (0xa07f, 0xa137, 0xa3b8), 1: (0xa3ba, 0xa52c, 0xa610), 2: (0xa7de, 0xa8d9, 0xa9d1),
    3: (0xaaab, 0xabb9, 0xad14), 4: (0xaead, 0xafbc, 0xb0cd), 5: (0xb1a4, 0xb4b7, 0xb590),
    6: (0xb7e0, 0xbb7c, 0xbe9d), 7: (0xc0a0, 0xc463, 0xc5bf), 8: (0xc943, 0xcc8f, 0xccc7),
    9: (0xcd2e, 0xcd30, 0xcd32), 10: (0xcd34, 0xcd36, 0xcd38),
}
for _k, _v in _SONGS.items():
    for _i, _a in enumerate(_v):
        NAMES_EXTRA[_a] = ("song%d_voice%d" % (_k, _i + 1), "")
NAMES_EXTRA[0xa058] = ("leftover", "garbage between the song table and song 0 (looks like a BASIC fragment containing 'FREQUENCY OF A-4?')")

# ---------------------------------------------------------------------------
# Block comments
# ---------------------------------------------------------------------------
BLOCK = {
0x0801: """
BASIC stub.  Every line is numbered 0 (so LIST shows them in file order):
  0 X=+(0):SYS3560:"...                     <- SYS 3560 = $0DE8 = start
  0 "...  (four more lines, all still inside the open string)
The text is the credit list: SWISH (Glen E. Bredon), SYNTH SAMPLE (Jim Winings),
combined and modified by Carl A. Meahl Jr.  Quote marks and cursor/colour codes make
LIST show it as a tidy block; typing RUN then runs SYS 3560.""",

0x0950: """
==========================================================================
 BASIC graphics wedge ($0950-$0D8E)
==========================================================================
 A hires/multicolour bitmap package by Glen E. Bredon (1985).  It can be used two ways:
   * from BASIC, after SYS 2384 (= $0950, hook_install): new statements that start with
     the pound sign:  \u00a3E \u00a3T \u00a3C \u00a3G \u00a3H \u00a3M \u00a3X \u00a3P
   * from machine code through the jump table below.  SWINTH uses only the jump table,
     in multicolour mode.
 Pixel colours in multicolour mode: ink 0 = background ($D021), 1 = screen RAM high
 nibble, 2 = screen RAM low nibble, 3 = colour RAM.  The bitmap lives at $2000.
 Y is flipped: y = 0 is the BOTTOM line of the screen.""",

0x096e: """
 Graphics package variables""",

0x097d: """
 (author's copyright string, never printed)""",

0x099c: """
 Install: USR() -> usr_random, error vector -> hook_error, execute vector -> hook_exec""",

0x09bb: """
 hook_error is 6 bytes:  JSR wedge_text / JMP ($0300)""",

0x09c1: """
 wedge_end (\u00a3E): put the original BASIC vectors back ($0308 := $A7E4, USR := $B248),
 then fall through into wedge_text.""",

0x09d5: """
 wedge_text (\u00a3T): restore the error vector ($E38B), clear the multicolour and bitmap
 bits in $D016/$D011, screen back to the ROM character set, clear the screen.""",

0x09fc: """
 The execute vector.  BASIC calls here before running each statement.
 If the next character is the pound sign ($5C) look up the next letter; otherwise carry on with the normal BASIC execution routine.""",

0x0a2d: """
 Statement letters.  The matching word in wedge_vectors is (handler - 1): the code pushes
 it and RTS-es into it (the return address pushed first is $A7AD, so the handler's RTS lands in
 BASIC's NEWSTT at $A7AE).  (Static analysis cannot follow that, which is why the code at
 $0A45-$0B05 was missed at first.)
   E = $09C1  T = $09D5  C = $0A45  G = $0B0D  H = $0B0F  M = $0AFF  X = $0AAB  P = $0AAD""",

0x0a45: """
 \u00a3C a[,b[,c]] : colours.  a = colour3*16 + ink (hires: bit 7 picks ink $FF/$00), b = screen RAM fill, c = bg*16 + border (bg is multicolour only).""",

0x0a74: """
 gfx_colours (jump table $0968).  A = pattern/colour3, X = screen RAM fill, Y = border and background.
 SWINTH: X = colour1*16+colour2, A = colour3*16+3, Y = 0.
 Hires:   A bit7 chooses ink $FF or $00.
 Multi:   A>>4 -> colour RAM fill, Y>>4 -> $D021, A&3 chooses the ink pattern.""",

0x0aab: """
 \u00a3X and \u00a3P.  \u00a3X enters at $0AAB with carry SET, \u00a3P at $0AAD with carry CLEAR.  The bytes are
 SEC, $90 (a BCC whose operand byte is the CLC opcode $18): entered at the SEC the carry is set, the BCC
 is not taken and the CLC is skipped.  The generator shows the BCC as .byte $90.
 \u00a3P x,y plots a point; every following TO x,y draws a line.  \u00a3X is the same with XOR plotting.""",

0x0b06: """
 gfx_set_ink: X = 0..3 -> gfx_ink := gfx_ink_tab[X] ($00,$55,$AA,$FF).""",

0x0b0d: """
 Switch the bitmap on.  Two entries share this code:
   $0B0D (SEC) -> multicolour,   $0B0F (CLC) -> hires.
 The carry is shifted into bit 7 of gfx_multi_flag.  Then: border from gfx_border, clear $2000-$3FFF, fill screen RAM, bitmap + multicolour bits in $D011/$D016,
 $D018 = bitmap at $2000.""",

0x0b38: """
 Fill screen RAM ($0400-$07FF) with gfx_scr_fill, and in multicolour mode colour RAM
 ($D800-$DBFF) with gfx_col_fill.""",

0x0b8a: """
 Plot one pixel.  Entry with carry SET = XOR, carry CLEAR = replace.
   X = x low, Y = x high, A = y (y = 0 is the bottom row).
 The address of the byte is  row_base[(199-y)/8] + (x & $F8) + ((199-y) & 7)  and the
 pixel mask is  gfx_mask_work[x & 7]  (multicolour: mask index = (x & 7) / 2; gfx_x is stored halved).""",

0x0c00: """
 gfx_line: Bresenham from the last plotted point (gfx_x/gfx_y) to  (X:A , Y)
 (A = x low, X = x high, Y = y).  It steps through the bitmap by adding/subtracting
 byte addresses instead of recomputing them for each pixel.""",

0x0d2b: """
 Load the 4 pixel masks for the active mode into gfx_mask_work.""",

0x0d41: """
 Bitmap tables""",

0x0d8f: """
 USR(x): returns a random number 0..1.  A linear congruential step on the
 32-bit BASIC random seed ($8C-$8F): shifts and adds the seed to itself, then
 stores the result in FAC1's mantissa ($62-$65), sets exponent $80 (0.5 .. 1.0), clears the
 sign and normalises.  SWINTH calls it through $0310 (the USR jump) and uses only the
 high mantissa byte ($62).""",

0x0de8: """
==========================================================================
 SWINTH
==========================================================================
 start: SYS 3560 lands here and jumps to main.""",

0x0deb: """
 Options and state (all adjustable from the keyboard while it runs)""",

0x0df1: """
 Start positions copied into ring slot 0 whenever the picture is reset""",

0x0e06: """
 main.
   * The very first instruction is JSR install_overlay.  install_overlay starts by writing $EA
     (NOP) over those three bytes, so on a restart (STOP -> title) it is skipped.
   * $02DB is the operand of the music stub's LDX: writing $0A there and calling $02DA
     starts "song 9": every voice gets one gate-off command and ends.  That is how the
     music is silenced; the engine then stores 0 in $02DB, which main_loop reads as "song over".
   * Then: black screen, print title_text, wait_key.""",

0x0e3c: """
 Title screen: wait for a key.  STOP ($03) returns to BASIC (RTS), SPACE continues.""",

0x0e91: """
 Main loop (free-running, no frame sync).  Each pass:
   1. if the music engine has finished a song ($02DB = 0) start the next one
      (song_no runs $91, 2, 3 ... 9, $91 ...);
   2. read a key:  0-9 tail length   I/E step sizes   H/V symmetry   F1/F3/F5 colours
      F7 random colours   SPACE = skip song   STOP = back to the title;
   3. draw_step: erase the tail's oldest segment, move both points, draw the new one.""",

0x0ebc: """
 Keys are dispatched by number.  F1/F3/F5/F7 are $85/$86/$87/$88 (&$7F -> 5..8):
   F1-F5 decrement their colour (1 wraps to 15; 0 = black is skipped), F7 toggles opt_random_col.""",

0x0f5e: """
 One animation step.
   Ring buffers $1800 (x1), $1850 (y1), $18A0 (x2), $18F0 (y2) hold the last N segments.
   1. erase_pass = 0: draw the segment in slot [head] in ink 0 -> erases the oldest line;
   2. erase_pass = $80: for each of the four coordinates: take the value in slot [prev],
      add its velocity; if it leaves the screen (x >= 160, y >= 200 or < 0) choose a new
      random velocity (carry decides the sign) and call new_ink; store into slot [head];
   3. draw the new segment, XOR-plotted (ink = colour_slot);
   4. head counts down (and wraps to opt_tail).""",

0x1038: """
 Draw ring slot [head]: load the four coordinates, then up to four lines:
   normal;  H-mirror (x := 160-x);  V-mirror (y := 199-y);  both.
 Multicolour x is 0..159, so it is doubled for the plot routines (x*2 -> X:Y or A:X).""",

0x0f6e: """
 The next four blocks do the same for y1, y2, x1, x2 (y: limit 200, x: limit 160):
   new = ring[prev] + velocity
   if it left the screen: pick a new random velocity (carry tells which edge: above the top
   -> negative, below zero -> positive), choose a new ink, and take the unchanged old value;
   ring[head] := new.
 draw_segment draws an x of 0 as 1 (y is not adjusted).""",

0x10c4: """
 gfx_colours( X = c1*16 + c2 , A = c3*16 + 3 , Y = 0 )""",

0x10dd: """
 Next ink for the next line.  bit7 of opt_random_col clear: random ink 1..3 (USR random byte & 3,
 retry on 0).  bit7 set: next ink in the order 1,2,3, and its colour (opt_colour1..3) is replaced by a
 random one (JIFFY_LO & 15, never 0) followed by apply_colours.""",

0x1108: """
 Random velocity: ((random & opt_max_incr) + opt_min_incr), or its negative when called with carry set.""",

0x1141: """
 Title / help text: $0D return, $9A light blue, $8E upper case, $A3 = PETSCII underline blocks.""",

0x1301: """
 install_overlay.  Runs once.
   * Patch main: JSR install_overlay (at $0E06) := three NOPs.
   * VARTAB-$0060 ($1358): 32 bytes -> $02DA  (the music stub)
   * VARTAB-$0040 ($1378): 64 pages -> $9000..$CFFF  (the engine + songs)
 The source addresses are relative to the end of the BASIC program in VARTAB ($2D/$2E)
 so the file only works when loaded as a BASIC program.  The copy is 64 pages even though the
 data is only $3D40 bytes: it reads about $2C0 bytes past the end of the file.""",

0x02da: """
 The trampoline (stored at file $1358, runs at $02DA)
   music_call  : X = song + 1 (0 = stop).  SEI, save $01, clear bit 1 ($01 AND $FD: KERNAL ROM off,
                 and with it BASIC), enter the engine.
   music_irq   : the IRQ vector.  Same thing with X forced to $30 so the engine plays one tick.
   Every entry restores $01 on the way out.""",

0x9000: """
==========================================================================
 Music engine ($9000-$9D81) and songs ($A000-$CD3F)
==========================================================================
 A three-voice SID sequencer driven by the KERNAL's 60 Hz IRQ.  Measured in VICE:
 the tick comes every ~17,050 cycles on NTSC and ~16,410 on PAL, i.e. 60 Hz on both,
 so the tempo does not depend on the video standard.

 Voice index X = 0, 7, 14.  That doubles as the SID register offset of the voice, so
 `sta SID_V1_CTRL,x` addresses the right voice.  Each state variable is a 21-byte array
 with the three voices at +0/+7/+14; the arrays of a group are interleaved at 1-byte steps
 (v_ptr_lo, v_ptr_hi, v_state ... are $9A9C, $9A9D, $9A9E ...).

 Each voice's score is a byte stream of commands (pointer v_ptr):
   byte0 = 0 or 1   a note:   [type] [freq lo] [freq hi] [duration] ([extra length] if type 0)
                              frequency $FFFE = rest
   byte0 = 2..$10   a command with parameters (eng_cmd02 ... eng_cmd10); total lengths:
                    02:2 03:3 04:2 05:11 06:8 07:10 08:7 09:6 0A:3 0B:1 0C:1 0D:3 0E:5 0F:2 10:1
   (the first byte of every stream is skipped; see song_table)
 A note is "gate on for <duration> ticks" followed by "gate off for <default length> ticks".

 Entry: X-1 = $2F tick | $FF stop | n start song n.

 All the sweeps (pitch, pulse width, volume, filter) are LFOs: at a limit they clamp and reverse, so
 they ping-pong between their limits for as long as they are enabled.""",

0x9010: """
 Start song n (n = X-1).  The low nibble is the song table entry (offset n*8).
 Upper bits are flags that make one voice's score play on more than one voice:
   bits 4-5  source voice 1..3 (0 = no sharing); that voice is flagged in v_follow
   bit 7     copy the source voice's score to voice 3 (or to voice 2 if the source is voice 3)
   bit 6     copy it to one more voice (voice 2 if the source is voice 1, otherwise voice 1)
 SWINTH uses X = 2..9 (songs 1..8, no flags), $91 (song 0 with flags $90: voice 1's score
 is also played on voice 3) and $0A (song 9, the "stop" song).""",

0x90af: """
 Hook the IRQ.  With the KERNAL banked out, $FFFA-$FFFF are RAM: the code writes $FF to
 $FFFA (twice; $FFFB is never written, probably a typo in the original) and $40 to $FFFF.
 Then, unless it is already installed, $0314/$0315 := $02E7 (music_irq) and the old vector is
 saved in the operand of the JMP at music_chain.""",

0x90e3: """
 Initialise one voice for a new song.  A = 0 normal, 1 = the voice shares a score (v_follow).
 If byte 1 of its stream is $0C (end) the voice is left untouched and the routine returns
 at once.  Otherwise: pointer := voice start, state 4 (fetch), v_dur := 4, v_cmd_len := 0, clear its
 sweeps/effects unless eng_keep says otherwise, set v_follow := A, clear the voice's bits in
 eng_done_mask.""",

0x9161: """
 X = 0: restore the old IRQ vector and clear the voice state.  No SID register is written, so a
 note whose gate is on keeps sounding.""",

0x9198: """
 One tick, called every IRQ (entered with X = $2F; the routine sets X = 0 for voice 1).
 First pass, for each voice:
   state 0       idle
   state 1       count down v_len_ctr; when 0 -> eng_note_end
   state 2       rest: count down v_gate_ctr; when 0 -> eng_start_length
   state 3       gate on: count down v_gate_ctr; when 0 clear the gate bit, -> eng_start_length
   state 4       fetch and execute the next command (eng_fetch)
 (any other state value also fetches a command), then pitch sweep, pulse-width sweep, volume
 sweep, vibrato and filter sweep, and finally the new values are written to the SID.
 Second pass (eng_scan_idle): after the three voices the code keeps going round looking for a voice
 still in state 4 (e.g. a flagged voice that eng_note_end/eng_cmd_done reset) and runs eng_fetch for
 it, then repeats the effects + SID writes for that voice in the same tick.  It leaves through
 music_irq_ret only when a whole round finds no voice in state 4.""",

0x9205: """
 Pitch sweep: v_freq moves between v_sweep_bot and v_sweep_top by v_sweep_up/_dn per tick;
 at the top it switches to state 2 (falling), at the bottom back to state 1, clamping at the limits.
 Slow mode (bit 7 of the rate's high byte set): the value moves by 1 every (hi AND $7F) ticks;
 the low byte is the running countdown.  Used by cmd $05 and by glides.""",

0x92be: """
 Pulse width sweep (same scheme as the pitch sweep, limits v_pw_bot / v_pw_top, plus a clamp
 when the high byte reaches $10: the SID pulse width is 12 bits).""",

0x9379: """
 Master volume sweep (v_vol_state), vibrato (v_vib_state, per voice) and filter sweep
 (v_flt_state).  The volume and filter sweeps work on global values (vol_*, flt_*) but are owned
 by one voice.  When v_vol_state is non-zero the code runs eng_vol_sweep and comes back here,
 so vibrato and the filter sweep still run.""",

0x93fa: """
 Write to the SID.  Frequency (v_freq + vibrato offset) is written only while a pitch sweep
 or vibrato is running AND v_freq is non-zero; plain notes get their frequency from the note
 code.  Pulse width, filter cutoff and volume only when their sweep state is non-zero.""",

0x944a: """
 Gate is off: load the length counter with v_len_def + v_extra_len and go to state 1.
 With no length at all the note ends immediately.""",

0x946e: """
 Note finished.  If this voice has v_follow set, every flagged voice (itself included) gets state 4
 and eng_leader := this voice, so whichever flagged voice ends a note first becomes the "leader".
 Fetching happens in the second pass of eng_tick.""",

0x949f: """
 Fetch.  Advance v_ptr by the previous command's length + 1 and read byte 0.  (At the start
 v_cmd_len is 0, which is why the first byte of every stream is skipped.)
   0/1 -> note, 2..$10 -> command, else end the voice.
 Voices flagged in v_follow also compare this note with eng_leader's current frequency:
 if they are equal (and the leader's v_pw_set is 0), or the leader is resting ($FFFE), this
 voice steps its pointer back one command and does not play yet - it stays in step with the
 leader instead of running ahead.  (eng_song is reused as scratch for X here.)""",

0x9523: """
 A note with frequency $FFFE is a REST: state 2, counter := duration byte.""",

0x9547: """
 A normal note.  Glide on (v_glide_hi bit7) -> eng_glide_note.  Otherwise: frequency from
 the stream, duration into v_dur and v_gate_ctr; a type-0 note also has an extra length.""",

0x957e: """
 Commands 2..$10.  Each handler reads its parameters from the stream (Y = 1 ...) and ends with
 eng_cmd_done (Y = the number of parameter bytes) so the pointer can move on.""",

0x962a: """
 Common note start (after notes and cmd $05):
   * filter / volume / pulse sweeps are restarted from their start limit if v_flt_set / v_vol_set / v_pw_set is non-zero
     (filter and volume also take ownership from the other voices);
   * vibrato (cmd $0E) is reset;
   * frequency and pulse width go to the SID; the control register is written with the gate
     bit set;
   * state := 3, then followers are synchronised (eng_sync_followers).""",

0x9a61: """
 Leader voices pull the followers to the same position when a note starts.""",

0x9a9c: """
 Engine variables.  Initial contents are leftovers from the program's authoring tool
 (they are overwritten before use) and are kept so the file stays byte-identical.""",

0x9b44: """
 Global (not per-voice) volume and filter sweep state""",

0x9b52: """
 Subroutine return stacks: 7 return addresses per voice""",

0x9b8d: """
 Glide.  The new note's frequency is the target.  rate = (|target - current| * G) >> 16 with G =
 v_glide (15 bits): a 16 x 16 bit shift-and-add multiply, top 16 bits of the 32-bit product, rounded on
 bit 15, minimum 1.  The note then continues in the normal note code with a pitch sweep running, so a
 larger G glides faster (about 65536/G ticks).""",

0x9c8e: """
 Volume sweep step (limits vol_min / vol_max).""",

0x9cfb: """
 Vibrato.  v_vib_off is a triangle wave: it rises by v_vib_rate each tick to +v_vib_depth,
 then is negated (eng_negate_vib) and falls, giving +depth ... -depth.""",

0x9d82: """
 $9D82-$9FFF: zero fill (except the last two bytes $9FFE/$9FFF, which are not zero).""",

0xa000: """
==========================================================================
 Song table and scores
==========================================================================
 Entry n (8 bytes): three 16-bit offsets, one per voice, relative to song_base ($A000), then
 two unused bytes.  Each stream starts with a byte that is skipped (the engine's pointer
 moves on by length+1 before the first fetch).  tools/songdump.py decodes every stream;
 tools/songs_decoded.txt is its output (all 33 streams decode in a straight line and end
 exactly where the next begins, which confirms the command lengths below).
 Songs 0-8 are the music.  Song 9 = "gate off, end" on all three voices, song 10 = "silence,
 end" ($10 sets the SID test bit).  SWINTH uses song 9 (X = $0A) to quiet the music and as
 the "song finished" signal that makes main_loop start the next one.""",

0xa058: """
 Not a song: 38 bytes of left-over data, partly readable PETSCII (a fragment of BASIC)""",
}

# ---------------------------------------------------------------------------
# Inline comments
# ---------------------------------------------------------------------------
INLINE = {
    0x099c: "USR vector -> usr_random",
    0x09a6: "error vector -> hook_error",
    0x09b0: "execute vector -> hook_exec",
    0x0a08: "(continues)",
    0x0b0d: "SEC : multicolour",
    0x0b0f: "CLC : hires",
    0x0b12: "carry -> gfx_multi_flag bit7",
    0x0b17: "hires: $04",
    0x0b19: "gfx_col_mask",
    0x0b25: "$20 pages = $2000 bytes",
    0x0b2e: "clear $2000-$3FFF",
    0x0b38: "4 pages = screen RAM $0400",
    0x0b4d: "$D018 bit 3: bitmap at $2000",
    0x0b55: "$D011 bit 5: bitmap mode",
    0x0b6a: "$D800: colour RAM",
    0x0b86: "$D016 bit 4: multicolour",
    0x0b9b: "y := 199 - y (y = 0 is the bottom)",
    0x0ba9: "x & $F8: byte column",
    0x0d36: "multicolour: Y = 7 (masks at $0D48..$0D45), hires: Y = 3 ($0D44..$0D41)",
    0x0de5: "FAC1 exponent $80, normalise",
    0x0e0b: "X = 10 -> song 9 (silent)",
    0x0e0e: "stop the music",
    0x0e11: "song_no := $91",
    0x0e16: "clear screen",
    0x0e23: "FB/FC -> title_text",
    0x0e3f: "STOP?",
    0x0e44: "SPACE?",
    0x0e48: "reset the picture",
    0x0e4b: "colours",
    0x0e94: "$02DB = 0: engine says the song ended",
    0x0eaa: "song_no = 9 -> wrap to $91",
    0x0ec2: "no key",
    0x0ec5: "F1/F3/F5/F7 are $85..$88 (&$7F = 5..8)",
    0x0f47: "back to text mode",
    0x0f4a: "and restart: title screen",
    0x0f4d: "digit key 0-9",
    0x0f56: "digit*8 + 7",
    0x0f5e: "pass 1: erase",
    0x0f63: "ink 0",
    0x0f66: "draw the oldest segment in ink 0",
    0x0f69: "pass 2: draw",
    0x0f7b: "negative velocity: moving down (toward y = 0)?",
    0x0f7d: "positive: moving up, past the top (y >= 200)?",
    0x0f85: "bounced: new velocity",
    0x101e: "prev := head",
    0x1021: "ink := colour_slot",
    0x102a: "head--",
    0x102f: "wrap to opt_tail",
    0x1063: "next line (normal, then mirrored)",
    0x1136: "erase_pass: bit7?",
    0x1303: "NOP out the JSR install_overlay at main ($0E06..$0E08)",
    0x130c: "VARTAB - $60 = $1358",
    0x1321: "32 bytes -> $02DA",
    0x133b: "-> $9000",
    0x134c: "up to $D000 (64 pages)",
    0x02e0: "$01 bit 1 off: KERNAL (and BASIC) ROM out",
    0x9001: "X := X-1",
    0x9002: "$2F = 'tick'",
    0x9009: "$FF = stop",
    0x9014: "song & $0F ...",
    0x9016: "... * 8 = song table offset",
    0x9046: "three voices (0, 7, 14)",
    0x90b1: "RAM under the KERNAL (see above)",
    0x997d: "$02DB := 0: the song is over",
    0x9a5e: "unknown command: end the voice",
}
