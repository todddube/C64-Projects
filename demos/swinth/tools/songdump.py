#!/usr/bin/env python3
"""Decode the SWINTH song scores ($A000-$CD3F) into readable text.

Command lengths come from the engine (eng_cmd02..eng_cmd10 in swinth.asm).  If they are
right, every voice stream decodes in a straight line and ends exactly where the next
stream begins; the script checks that.

usage: songdump.py            (prints the decoded songs)
"""
import os, math
HERE = os.path.dirname(os.path.abspath(__file__))
d = open(os.path.join(HERE, "..", "light fantastic.prg"), "rb").read()
mem = bytearray(65536); ov = d[2 + 0x1378 - 0x801:]; mem[0x9000:0x9000 + len(ov)] = ov
END = 0x9000 + len(ov)
BASE = 0xa000
CLOCK = 1022727.0                      # NTSC; the note names are only approximate

def note_name(f):
    if f in (0, 0xfffe): return "rest" if f else "-"
    hz = f * CLOCK / 16777216.0
    if hz <= 0: return "-"
    n = round(12 * math.log2(hz / 440.0) + 69)
    return "%s%d(%.0fHz)" % (["C","C#","D","D#","E","F","F#","G","G#","A","A#","B"][n % 12], n // 12 - 1, hz)

# total byte length of each command (byte 0 = command number)
LEN = {2: 2, 3: 3, 4: 2, 5: 11, 6: 8, 7: 10, 8: 7, 9: 6, 0xa: 3, 0xb: 1, 0xc: 1, 0xd: 3, 0xe: 5, 0xf: 2, 0x10: 1}
WAVE = {0x10: "tri", 0x20: "saw", 0x40: "pulse", 0x80: "noise"}

def decode(a):
    b = mem[a]
    if b == 1: return 4, "note  %-14s dur %d" % (note_name(mem[a+1] | mem[a+2] << 8), mem[a+3])
    if b == 0: return 5, "note  %-14s dur %d extra %d" % (note_name(mem[a+1] | mem[a+2] << 8), mem[a+3], mem[a+4])
    n = LEN.get(b)
    if n is None: return None, "?? $%02x" % b
    p = mem[a+1:a+n]
    h = " ".join("%02x" % x for x in p)
    if b == 2: t = "default length %d" % p[0]
    elif b == 3: t = "AD=$%02x SR=$%02x" % (p[0], p[1])
    elif b == 4: t = "control $%02x (%s%s)" % (p[0], "+".join(v for k, v in WAVE.items() if p[0] & k) or "-", " gate" if p[0] & 1 else "")
    elif b == 5: t = "sweep note  start %s top %s  [%s]" % (note_name(p[0] | p[1] << 8), note_name(p[2] | p[3] << 8), h)
    elif b == 6: t = "filter  mode/vol $%02x res/route $%02x cutoff %d..%d up %d dn %d" % (p[0], p[1], p[2], p[3], p[4], p[5]) + (" (flag %d)" % p[6])
    elif b == 7: t = "pulse width $%03x ..$%03x  [%s]" % (p[0] | (p[1] << 8), p[2] | (p[3] << 8), h)
    elif b == 8: t = "repeat x%d, back %d bytes" % (p[2], 0x10000 - (p[0] | p[1] << 8) if (p[0] | p[1] << 8) > 0x8000 else -(p[0] | p[1] << 8))
    elif b == 9: t = "volume  start %d limit %d up %d dn %d" % (p[0], p[1], p[2], p[3])
    elif b == 0xa: t = "call  offset %+d" % ((p[0] | p[1] << 8) - (0x10000 if (p[0] | p[1] << 8) > 0x8000 else 0))
    elif b == 0xb: t = "gate off"
    elif b == 0xc: t = "return / end"
    elif b == 0xd: t = "glide time %d%s" % (p[0] | ((p[1] & 0x7f) << 8), " (glide ON)" if p[1] & 0x80 else " (off)")
    elif b == 0xe: t = "vibrato [%s]" % h
    elif b == 0xf: t = "call song %d's stream of this voice (0 = next song after here)" % (p[0] - 1 if p[0] else 0)
    elif b == 0x10: t = "voice silent"
    return n, "cmd $%02x %s" % (b, t)

streams = []
for k in range(11):
    e = mem[BASE + k * 8:BASE + k * 8 + 6]
    for v in range(3):
        streams.append((k, v + 1, BASE + (e[2 * v] | e[2 * v + 1] << 8)))
bounds = sorted(set(a for _, _, a in streams) | {END})
ok = True
for k, v, a in streams:
    nxt = min(x for x in bounds if x > a)
    print("\n== song %d voice %d  $%04x-$%04x   (byte 0 = $%02x, skipped)" % (k, v, a, nxt - 1, mem[a]))
    pc = a + 1; cnt = 0          # the first byte of a stream is skipped by the engine
    while pc < nxt:
        n, t = decode(pc)
        if n is None: print("  %04x  %s   <-- unknown, decoding stopped" % (pc, t)); ok = False; break
        print("  %04x  %-14s %s" % (pc, " ".join("%02x" % x for x in mem[pc:pc + n]), t))
        pc += n; cnt += 1
    if pc != nxt and n is not None: print("  !! overran: stream ended at $%04x, next at $%04x" % (pc, nxt)); ok = False
print("\nALL STREAMS ALIGN" if ok else "\nMISMATCH")
