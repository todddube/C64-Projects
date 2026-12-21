#!/usr/bin/env python3
"""Generate swinth.asm (KickAssembler) from "light fantastic.prg".

The .prg is a BASIC stub + machine code + a 15.7 KB overlay that the program
copies to $9000 at start-up.  The file therefore holds three regions:

    file $0801-$1357   main program, runs where it is loaded
    file $1358-$1377   32-byte stub, copied to $02DA   (bank-switch trampoline)
    file $1378-$50B7   sound engine + songs, copied to $9000

Code/data split = recursive descent from known entry points (m6502.py), checked
by running the program in VICE.  Names live in NAMES below: edit them, rerun,
and `cmp` the rebuilt prg against the original.

usage: gen_source.py > swinth.asm
"""
import os, sys, re
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import m6502 as m

SRC = os.path.join(HERE, "..", "light fantastic.prg")
d = open(SRC, "rb").read()
LOAD = d[0] | d[1] << 8
body = d[2:]
END = LOAD + len(body)                    # $50B8

# ---- regions: (file_lo, file_hi_excl, runtime_lo, name) -------------------
REGIONS = [(0x0801, 0x1358, 0x0801, "main"),
           (0x1358, 0x1378, 0x02da, "stub"),
           (0x1378, END,    0x9000, "engine")]

mem = bytearray(65536)                    # runtime image
for flo, fhi, rlo, _ in REGIONS:
    mem[rlo:rlo + fhi - flo] = body[flo - LOAD:fhi - LOAD]
def rt_hi(i): r = REGIONS[i]; return r[2] + r[1] - r[0]

def region_of(a):
    for i, (flo, fhi, rlo, nm) in enumerate(REGIONS):
        if rlo <= a < rlo + fhi - flo: return i
    return None

# ---- names (runtime address -> (label, comment)) --------------------------
NAMES = {
 # BASIC graphics-package jump table
 0x0953: ("gfx_text_mode",   "back to text mode, restore BASIC vectors, clear screen"),
 0x0956: ("gfx_hires_on",    "clear the bitmap, switch to hires (carry-trick entry)"),
 0x095f: ("gfx_plot",        "plot a point: X/Y = column, A = row"),
 0x0962: ("gfx_plot_mc",     "same, other pixel-mask table"),
 0x0965: ("gfx_line",        "line from last point to X/Y/A"),
 0x0968: ("gfx_colors",      "set the colour byte of the whole screen"),
 0x096b: ("gfx_set_ink",     "pick the drawing mode from table at gfx_ink_tab"),
 0x096e: ("gfx_fill_colour", ""),
 0x096f: ("gfx_border_colour2", ""),
 0x0970: ("gfx_border_colour", ""),
 0x0971: ("gfx_ink",         "current pixel pattern byte"),
 0x0972: ("gfx_x_lo",        ""), 0x0973: ("gfx_x_hi", ""), 0x0974: ("gfx_y", ""),
 0x0975: ("gfx_ptr_lo",      "address of the last pixel byte"), 0x0976: ("gfx_ptr_hi", ""),
 0x0977: ("gfx_flag_a",      ""), 0x0978: ("gfx_flag_multi", "bit7 = multicolour"), 0x0979: ("gfx_flag_b", ""),
 0x099c: ("hook_install",    "set USR / BASIC vectors"),
 0x09bb: ("hook_error",      ""),
 0x09c1: ("gfx_text_impl",   ""),
 0x09fc: ("hook_exec",       ""),
 0x0a74: ("gfx_colors_impl", ""),
 0x0b06: ("gfx_set_ink_impl",""),
 0x0b0d: ("gfx_hires_impl",  ""),
 0x0b0f: ("gfx_hires_alt",   "entry with carry clear (overlaps the bcc at $0b0e)"),
 0x0b29: ("gfx_clear",       ""),
 0x0b38: ("gfx_fill_screen", ""),
 0x0b8a: ("gfx_plot_mc_impl",""),
 0x0b8c: ("gfx_plot_impl",   ""),
 0x0c00: ("gfx_line_impl",   "Bresenham line"),
 0x0d2b: ("gfx_load_masks",  ""),
 0x0d41: ("gfx_mask_tab",    "pixel masks, hires / multicolour"),
 0x0d49: ("gfx_row_lo",      "bitmap address of each character row (low)"),
 0x0d62: ("gfx_row_hi",      "... (high)"),
 0x0d7b: ("gfx_mask_work",   ""),
 0x0d83: ("gfx_ink_tab",     ""),
 0x0d87: ("gfx_tab_87",      ""),
 0x0d8a: ("gfx_var_8a",      ""),
 0x0d8f: ("usr_random",      "USR(): multiply the RND seed ($8C-$8F) by 5 and add - 32-bit LCG, result in FAC"),
 0x0de8: ("start",           "SYS 3560"),
 # SWINTH program
 0x0deb: ("opt_colour1",     "F1: colour #1 (0-15)"),
 0x0dec: ("opt_colour2",     "F3: colour #2"),
 0x0ded: ("opt_colour3",     "F5: colour #3"),
 0x0dee: ("opt_tail",        "tail length: digit*8+7  (0-9 keys)"),
 0x0def: ("opt_max_incr",    "I: step mask 31/15/7/3"),
 0x0df0: ("opt_min_incr",    "E: minimum step 1 or 2"),
 0x0df1: ("init_x1",         "start values of the four ring buffers"),
 0x0df2: ("init_y1", ""), 0x0df3: ("init_x2", ""), 0x0df4: ("init_y2", ""),
 0x0df5: ("opt_hsym",        "bit7 = horizontal symmetry (H)"),
 0x0df6: ("opt_vsym",        "bit7 = vertical symmetry (V)"),
 0x0df7: ("tmp_vsym",        ""),
 0x0df8: ("head",            "ring-buffer head index"),
 0x0df9: ("prev",            "previous head index"),
 0x0dfa: ("vel_x1", ""), 0x0dfb: ("vel_y1", ""), 0x0dfc: ("vel_x2", ""), 0x0dfd: ("vel_y2", ""),
 0x0dfe: ("cur_x1", ""), 0x0dff: ("cur_y1", ""), 0x0e00: ("cur_x2", ""), 0x0e01: ("cur_y2", ""),
 0x0e02: ("colour_slot",     "which of the 3 colours is cycled next"),
 0x0e03: ("opt_random_col",  "bit7 = random colours (F7)"),
 0x0e04: ("erase_flag",      "bit7 set while drawing (clear = erasing the tail)"),
 0x0e05: ("song_no",         "next song to play ($91 wraps to 2 .. 9 -> $91)"),
 0x0e06: ("main",            "first run: JSR install_overlay is NOPed out here"),
 0x0e3c: ("wait_key",        "title screen: SPACE starts, STOP quits"),
 0x0e91: ("main_loop",       ""),
 0x0ebc: ("read_key",        ""),
 0x0f5e: ("draw_step",       "advance both points one step and draw/erase"),
 0x1038: ("draw_symm",       "draw one segment with the symmetry options"),
 0x10c4: ("apply_colours",   "set the three colours from opt_colour1-3"),
 0x10dd: ("pick_colour",     "random or cycling colour change"),
 0x1108: ("rnd_step_pos",    ""),
 0x1117: ("rnd_step_neg",    ""),
 0x1128: ("reset_tail",      ""),
 0x1136: ("plot_dispatch",   ""),
 0x1141: ("title_text",      "screen text, zero terminated"),
 0x1301: ("install_overlay", "copy stub -> $02DA and engine -> $9000, relative to the end of BASIC ($2D)"),
 # stub at $02DA
 0x02da: ("music_call",      "X = song, banks KERNAL out ($01 AND $FD), enters the engine"),
 0x02ea: ("music_ret1",      ""),
 0x02ee: ("music_ret2",      "restore $01, back to the engine caller"),
 0x02f3: ("music_irq_ret",   "restore $01, continue in the KERNAL IRQ ($EA31)"),
 0x02f7: ("music_save_lo",   ""), 0x02f8: ("music_save_hi", ""),
 # engine
 0x9000: ("engine_entry",    "X-1 = song number ($2F: stop, $FF: continue); sets up the IRQ"),
 0x9b7f: ("eng_song",        ""),
}
for _a in (0x9b9c, 0x9bb1, 0x9bc6): NAMES.pop(_a, None)
NAMES.pop(0xd400, None)
import annotations as A
NAMES.update(A.NAMES_EXTRA)
BLOCK, INLINE, EXTERN = A.BLOCK, A.INLINE, A.EXTERN

# ---- entry points ---------------------------------------------------------
SEEDS = {0: [0x0950, 0x0959, 0x095c, 0x09d5, 0x0a45, 0x0aab, 0x0aad, 0x0aff, 0x0de8, 0x0953, 0x0956, 0x095f, 0x0962, 0x0965, 0x0968, 0x096b,
             0x099c, 0x09bb, 0x09c1, 0x09fc, 0x0a74, 0x0b06, 0x0b0d, 0x0b0f, 0x0d8f, 0x0e06],
         1: [0x02da, 0x02e7, 0x02ea, 0x02ee, 0x02f3],
         2: [0x9000]}
EXCLUDE = {0x0b28}                         # bogus target of the never-taken bcc at $0b0e
# data ranges forced by hand (runtime addresses, inclusive-exclusive)
TEXT = [(0x0801, 0x0950, "basic"), (0x097d, 0x099c, "text"), (0x0a2d, 0x0a35, "text"), (0x1141, 0x12e7, "text"), (0x12e7, 0x1301, "text")]

code = {}
for i, (flo, fhi, rlo, nm) in enumerate(REGIONS):
    hi = rlo + fhi - flo - 1
    code.update(m.discover(mem, SEEDS[i], rlo, hi))
for e in EXCLUDE: code.pop(e, None)
# drop instructions that overlap a forced-text range
for lo, hi, _ in TEXT:
    for a in [a for a in code if lo <= a < hi]: del code[a]

# ---- overlaps: an instruction whose operand contains another start --------
starts = sorted(code)
overlap = {}                               # start -> bytes to emit raw
for a, nxt in zip(starts, starts[1:]):
    if a + code[a] > nxt: overlap[a] = nxt - a

# ---- referenced addresses -> labels ---------------------------------------
mem_code_bytes = set()
for a_ in starts:
    for k_ in range(1, code[a_]): mem_code_bytes.add(a_ + k_)
import bisect
refs = set(NAMES)
for a in starts:
    if a in overlap: continue
    mn, mode, n, arg = m.decode(mem, a)
    if arg is None: continue
    t = m.target(a, mn, mode, arg)
    if (mode == "rel" or t is not None) and not (region_of(t) == 2 and region_of(a) != 2 and t not in NAMES): refs.add(t)
    elif mode in ("abs", "abx", "aby", "ind") and region_of(arg) is not None and not (region_of(arg) == 2 and region_of(a) != 2 and arg not in NAMES):
        if arg in mem_code_bytes: refs.add(starts[bisect.bisect_right(starts, arg) - 1])
        else: refs.add(arg)
    elif mode == "imm": pass

splits = None
def lab(a):
    if a in NAMES: return NAMES[a][0]
    return ("l_%04x" if (0x0801 <= a) else "l_%04x") % a

splits = refs | set(BLOCK)
CUR_REGION = [0]
USED_EXTERN = set()
def operand_label(a, w):
    reg = CUR_REGION[0]
    ra = region_of(a)
    # engine addresses are only reachable from the engine (or by explicit name);
    # otherwise $A000-$CD3F operands in main code are BASIC ROM calls
    if ra == 2 and reg != 2 and a not in NAMES: ra = None
    if ra is None:
        if a in EXTERN: USED_EXTERN.add(a); return EXTERN[a][0]
        return ("$%02x" % a) if w == 1 else ("$%04x" % a)
    if a in refs and (a in code or a not in mem_code_bytes): return lab(a)
    if a in mem_code_bytes:
        s = starts[bisect.bisect_right(starts, a) - 1]
        return "%s+%d" % (lab(s), a - s)
    return ("$%02x" % a) if w == 1 else ("$%04x" % a)

def fmt(a):
    mn, mode, n, arg = m.decode(mem, a)
    CUR_REGION[0] = region_of(a)
    t = m.fmt(mem, a, label=operand_label)
    if a in INLINE: t = "%-28s // %s" % (t, INLINE[a])
    return t

def pre(a):
    if a in BLOCK:
        P("")
        for ln in BLOCK[a].strip("\n").split("\n"): P(("// " + ln).rstrip())


# ---- emit ------------------------------------------------------------------
out = []
P = out.append
def hexrow(bs): return ".byte " + ",".join("$%02x" % b for b in bs)

def emit_text(lo, hi):
    """BASIC / text: runs of plain PETSCII letters as .text, the rest as .byte."""
    a = lo
    while a < hi:
        # break at labels
        if a in refs and a != lo: pass
        j = a
        run = []
        while j < hi and (j == a or j not in splits):
            run.append(mem[j]); j += 1
            if mem[j-1] in (0, 0x0d): break
        # split run into text / byte pieces
        parts = []; cur = ""; byt = []
        for b in run:
            if 0x20 <= b <= 0x5a and b not in (0x22, 0x5c):
                if byt: parts.append(hexrow(byt)); byt = []
                cur += chr(b)
            else:
                if cur: parts.append('.text "%s"' % cur); cur = ""
                byt.append(b)
        if cur: parts.append('.text "%s"' % cur)
        if byt: parts.append(hexrow(byt))
        pre(a)
        if a in refs: P(f"{lab(a)}:")
        for p in parts: P("        " + p)
        a = j

def emit_basic(lo, hi):
    """Tokenised BASIC: one block per line: link, line number, bytes up to the $00."""
    a = lo
    while a < hi:
        link = mem[a] | mem[a+1] << 8; num = mem[a+2] | mem[a+3] << 8
        if link == 0: break
        e = a + 4
        while mem[e]: e += 1
        P(f"        .word ${link:04x}, {num}     // BASIC line {num}")
        body = mem[a+4:e]
        # keep each source row short: text runs as .text, the rest as .byte
        cur = ""; byt = []; rows = []
        for b in body:
            if 0x20 <= b <= 0x5a and b not in (0x22, 0x5c):
                if byt: rows.append(hexrow(byt)); byt = []
                cur += chr(b)
            else:
                if cur: rows.append('.text "%s"' % cur); cur = ""
                byt.append(b)
        if cur: rows.append('.text "%s"' % cur)
        if byt: rows.append(hexrow(byt))
        for r in rows: P("        " + r)
        P("        .byte $00")
        a = e + 1
    return a

def emit_data(lo, hi):
    a = lo
    while a < hi:
        z = a
        while z < hi and mem[z] == 0 and (z == a or z not in splits): z += 1
        if z - a >= 32:
            pre(a)
            if a in refs:
                nm = NAMES.get(a)
                P(f"{lab(a)}:" + (f"          // {nm[1]}" if nm and nm[1] else ""))
            P(f"        .fill {z - a}, 0"); a = z; continue
        j = a + 1
        while j < hi and j not in splits and (j - a) < 16: j += 1
        pre(a)
        if a in refs:
            nm = NAMES.get(a)
            P(f"{lab(a)}:" + (f"          // {nm[1]}" if nm and nm[1] else ""))
        P("        " + hexrow(mem[a:j])); a = j

def emit_region(i):
    flo, fhi, rlo, nm = REGIONS[i]
    hi = rlo + fhi - flo
    a = rlo
    while a < hi:
        t = next(((lo, h, k) for lo, h, k in TEXT if lo <= a < h), None)
        if t:
            end = min(hi, t[1])
            if t[2] == "basic":
                pre(a)
                e2 = emit_basic(a, end)
                P(f"        .word 0      // end of BASIC") if e2 + 2 <= end else None
                a = e2 + 2 if e2 + 2 <= end else end
                if a < end: emit_data(a, end); a = end
                continue
            emit_text(a, end); a = end; continue
        if a in code:
            pre(a)
            if a in refs:
                nm_ = NAMES.get(a)
                P(f"{lab(a)}:" + (f"          // {nm_[1]}" if nm_ and nm_[1] else ""))
            if a in overlap:
                P("        " + hexrow(mem[a:a + overlap[a]]) + f"     // opcode of an overlapped entry, see {lab(a + overlap[a])}")
                a += overlap[a]; continue
            P("        " + fmt(a)); a += code[a]; continue
        # data until next code start / text start / end
        j = a + 1
        while j < hi and j not in code and j not in BLOCK and not any(lo <= j < h for lo, h, _ in TEXT): j += 1
        emit_data(a, j); a = j

HEADER = f"""// SWINTH  (file name: "light fantastic.prg")
// A music visualiser for the Commodore 64: bouncing line patterns in multicolour bitmap
// mode while a 3-voice SID sequencer plays eight short songs.
//
// Source reconstructed from the PRG by RetroDubTRVA (reverse engineering, names, comments).
// Credits in the original BASIC header, kept as they are:
//   SWISH        written by Glen E. Bredon [CompuServe 72245,636], 2-May-85
//                (the hires/multicolour graphics package, "COPYRIGHT 1985 BY GLEN BREDON")
//   SYNTH SAMPLE up-loaded by Jim Winings [70636,535], 24-Jul-84   (the music)
//   combined and modified by Carl A. Meahl Jr. [74765,276]         (SWINTH = both)
//
// Rebuild and compare:
//   java -jar /Applications/KickAssembler/KickAss.jar swinth.asm -odir bin
//   cmp bin/swinth.prg "light fantastic.prg"          (identical)
// This file is generated by tools/gen_source.py from the PRG plus the names and comments in
// tools/annotations.py.  To change the program, edit THIS file and stop using the generator
// (or add your change to the generator's output step; the build must stay byte-identical until you do).
// See NOTES.md for the memory map and tools/songs_decoded.txt for the decoded music.
//
// ONE FILE, THREE PLACES.  The PRG is {len(body)} bytes loaded at $0801:
//   $0801-$1357  runs where it is loaded: BASIC stub, graphics package, SWINTH, text, loader
//   $1358-$1377  copied to $02DA   the music trampoline (32 bytes)
//   $1378-$50B7  copied to $9000   the music engine ($9000-$9D81) and the songs ($A000-$CD3F)
// install_overlay ($1301) does the copying, relative to VARTAB ($2D/$2E), so the PRG only works
// when loaded as a BASIC program.  It copies 64 pages and therefore reads $2C0 bytes past the
// end of the file (harmless).  Its caller, main, replaces the JSR with NOPs on first run.
//
// MACHINE STATE while it runs
//   $01 = $37 (KERNAL + BASIC on); the music engine switches the KERNAL (and BASIC) out for the
//   few hundred microseconds of each tick.  Bitmap at $2000, screen RAM $0400, colour RAM $D800.
//   Music: KERNAL IRQ (60 Hz on NTSC and PAL) -> $02E7 -> engine tick.

.encoding "petscii_upper"
* = ${LOAD:04x} "main"
"""
P(HEADER)
LABEL_AT = len(out)
emit_region(0)
P('.assert "SYS 3560 in the BASIC line must point at start", start, 3560')
P("")
P("// ---- trampoline, runs at $02DA ----")
P(".pseudopc $02da {")
emit_region(1)
P("}")
P("")
P("// ---- sound engine + songs, runs at $9000 ----")
P(".pseudopc $9000 {")
emit_region(2)
P("}")
lab_lines = ["// ---- addresses outside the program (zero page, ROM, hardware) ----"]
for a in sorted(USED_EXTERN):
    lab_lines.append(".label %-24s = $%04x" % (EXTERN[a][0], a) if a > 255 else ".label %-24s = $%02x" % (EXTERN[a][0], a))
lab_lines.append("")
out[LABEL_AT:LABEL_AT] = lab_lines
print("\n".join(out))
