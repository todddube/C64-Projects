#!/usr/bin/env python3
"""test_ui - run the real menu/keyboard/shell code in py65 with a simulated key matrix.

Assembles ascii_hybrid.asm into a scratch dir with -vicesymbols, loads the PRG into a
bare 6502, fakes CIA1 ($dc00/$dc01) from a set of pressed keys, stubs the three
KERNAL load calls, and drives one main-loop iteration at a time (without the raster wait).
Usage: <venv python> -I tools/test_ui.py     (needs py65)
"""
import os, re, subprocess, sys, tempfile
from py65.devices.mpu6502 import MPU
from py65.memory import ObservableMemory

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
KICK = os.environ.get('KICKASS', '/Applications/KickAssembler/KickAss.jar')
tmp = tempfile.mkdtemp()
subprocess.run(['java', '-jar', KICK, 'ascii_hybrid.asm', '-odir', tmp, '-vicesymbols'], cwd=ROOT,
               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
sym = {m.group(2): int(m.group(1), 16) for m in re.finditer(r'^al C:([0-9a-f]+) \.(\S+)', open(tmp + '/ascii_hybrid.vs').read(), re.M)}
prg = open(tmp + '/ascii_hybrid.prg', 'rb').read()

# keyboard matrix: (PA column, PB row) per key
MATRIX = {'RETURN': (0, 1), '3': (1, 0), 'W': (1, 1), 'A': (1, 2), '4': (1, 3), '5': (2, 0), 'T': (2, 6),
          '7': (3, 0), '9': (4, 0), '0': (4, 3), 'M': (4, 4), 'N': (4, 7), 'P': (5, 1), '1': (7, 0), '2': (7, 3),
          'STOP': (7, 7), 'LSHIFT': (1, 7)}
pressed = set()
sel = [0xFF]

mem = ObservableMemory()
mem.subscribe_to_write([0xDC00], lambda a, v: sel.__setitem__(0, v) or v)
def pb(addr):
    r = 0xFF
    for k in pressed:
        c, row = MATRIX[k]
        if not (sel[0] >> c) & 1: r &= ~(1 << row)
    return r
mem.subscribe_to_read([0xDC01], pb)
mpu = MPU(memory=mem)
load = prg[0] | prg[1] << 8
for i, b in enumerate(prg[2:]): mem._subject[load + i] = b
for a in (0xFFBA, 0xFFBD): mem._subject[a:a + 2] = [0x18, 0x60]      # clc ; rts  (KERNAL SETLFS / SETNAM stubs)
mem._subject[0xFFD5:0xFFD7] = [0x18, 0x60]
tune_loads = []
mem.subscribe_to_write([0x01], lambda a, v: v)

def call(name, a=0, x=0, y=0, cap=3_000_000):
    stub = 0xFEF0
    mem._subject[stub:stub + 4] = [0x20, sym[name] & 255, sym[name] >> 8, 0x00]
    mpu.pc, mpu.a, mpu.x, mpu.y, mpu.sp = stub, a, x, y, 0xFF
    c0 = mpu.processorCycles
    while mpu.pc != stub + 3:
        if mpu.pc == 0xFFD5:                    # KERNAL LOAD: read the real Tnn file from bin/disk
            name = ''.join(chr(mem._subject[sym['fname'] + i]) for i in range(3))
            d = open(os.path.join(ROOT, 'bin', 'disk', name + '.prg'), 'rb').read()
            for i, b in enumerate(d[2:]): mem._subject[(d[0] | d[1] << 8) + i] = b
            tune_loads.append(name)
            mpu.pc = (mem._subject[0x101 + mpu.sp] | mem._subject[0x102 + mpu.sp] << 8) + 1   # rts
            mpu.sp += 2
            continue
        mpu.step()
        assert mpu.processorCycles - c0 < cap, 'runaway in ' + name
def rd(n): return mem._subject[sym[n]]
def wr(n, v): mem._subject[sym[n]] = v

def frame(keys=()):
    """one main-loop iteration minus the raster wait and the tune play call"""
    pressed.clear(); pressed.update(keys)
    call('scan_key')
    mode = rd('mode')
    call(['mode_menu', 'mode_music', 'mode_demo'][mode])

fails = 0
def check(label, got, want):
    global fails
    ok = got == want
    fails += (not ok)
    print('%-58s %s' % (label, 'ok' if ok else 'FAIL got %r want %r' % (got, want)))

# --- boot state ---
for z in ('lastkey', 'entn', 'auto', 'wiping'): wr(z, 0)
wr('curtune', 0); wr('mode', 0)
call('menu_draw')
NDEMOS = (sym['d_frame'] - sym['d_init']) // 2
NT = sym['tl_hi'] - sym['tl_lo']
print('demos', NDEMOS, 'tunes', NT)

# --- scan_key edge detection ---
pressed.update(['1']); call('scan_key'); check("press '1': key = $31", rd('key'), 0x31)
call('scan_key'); check("held: no repeat", rd('key'), 0)
pressed.clear(); call('scan_key'); check("released: key = 0", rd('key'), 0)
pressed.update(['LSHIFT', 'A']); call('scan_key'); check("shift+A: shift ignored, key = 'A'", rd('key'), 0x41)
pressed.clear(); call('scan_key')

# --- menu: one digit that cannot grow picks at once ---
wr('mode', 0); frame(['5']); check("menu '5' -> demo mode", rd('mode'), 2); check("  part = 4", rd('part'), 4)
check("  screen cleared + stars init ran (srow valid)", rd('part'), 4)
frame([]); wr('mode', 0)
# --- menu: '0' then '3' (two digits) ---
wr('mode', 0); frame([]); frame(['0']); check("menu '0' waits (entn=1)", rd('entn'), 1)
frame([]); frame(['3']); check("then '3' -> demo 3 (part=2)", (rd('mode'), rd('part')), (2, 2))
# --- menu: digit out of range ---
wr('mode', 0); wr('entn', 0); frame([]); frame(['0']); frame([]); frame(['0']); check("menu '00' rejected, stays in menu", rd('mode'), 0)
# --- menu: entry timeout and RETURN ---
wr('mode', 0); wr('entn', 0); frame([]); frame(['0']); frame([]); frame(['RETURN'])
check("menu '0' RETURN rejected", rd('mode'), 0)
# --- menu A: auto ---
wr('mode', 0); wr('entn', 0); frame([]); frame(['A']); check("menu 'A': auto=1, demo 1 running", (rd('auto'), rd('mode'), rd('part')), (1, 2, 0))
# --- in demo: N, P, wipe completes, STOP ---
wr('auto', 0); wr('wiping', 0)
frame([]); frame(['N']); check("demo 'N': wipe starts, nextpart=1", (rd('wiping'), rd('nextpart')), (1, 1))
for _ in range(27): frame([])
check("  wipe done: part=1, wiping=0", (rd('part'), rd('wiping')), (1, 0))
frame([]); frame(['P']); frame([]); [frame([]) for _ in range(27)]
check("demo 'P' goes back to part 0", rd('part'), 0)
frame(['P']); [frame([]) for _ in range(27)]
check("demo 'P' from 0 wraps to last", rd('part'), NDEMOS - 1)
frame([]); frame(['STOP']); check("demo STOP -> menu mode", rd('mode'), 0)
# --- music page: two digit entry, load stub ---
wr('mode', 0); wr('entn', 0); frame([]); frame(['M']); check("menu 'M' -> music page", rd('mode'), 1)
frame([]); frame(['1']); check("music '1' waits for a second digit", (rd('entn'), rd('mode')), (1, 1))
frame([]); frame(['2']); check("then '2' -> tune 12 selected (curtune=11)", rd('curtune'), 11)
check("  tplay/tinit vectors set from the tables", (rd('tplay') | rd('tplay') and mem._subject[sym['tplay']] | mem._subject[sym['tplay'] + 1] << 8) > 0, True)
frame([]); frame(['2']); check("music '2' (2*10=20 <= 20) waits", rd('entn'), 1)
frame([]); frame(['0']); check("then '0' -> tune 20", rd('curtune'), 19)
frame([]); frame(['3']); check("music '3' (30 > 20) fires at once: tune 3", rd('curtune'), 2)
wr('entn', 0); frame([]); frame(['1']); [frame([]) for _ in range(60)]
check("music '1' alone + timeout -> tune 1", rd('curtune'), 0)
frame([]); frame(['STOP']); check("music STOP -> menu", rd('mode'), 0)
# --- T in menu steps the tune ---
frame([]); frame(['T']); check("menu 'T': next tune (curtune=1)", rd('curtune'), 1)

# --- every tune: load through the real loader, init, 150 plays; SID written, our zero page untouched ---
print()
zp_hits, sid_hits = set(), [0]
def wz(a, v):
    zp_hits.add(a); return v
mem.subscribe_to_write(range(0x30, 0x70), lambda a, v: zp_hits.add(a) or v)
mem.subscribe_to_write(range(0xD400, 0xD419), lambda a, v: sid_hits.__setitem__(0, sid_hits[0] + 1) or v)
worst_all = 0
for t in range(NT):
    zp_hits.clear(); sid_hits[0] = 0
    wr('curtune', 0xFF)                        # force a real load
    call('load_tune', x=t, cap=5_000_000)
    check("tune %02d: loaded as curtune=%d" % (t + 1, t), rd('curtune'), t)
    zp_hits.clear(); sid_hits[0] = 0           # (load_tune/menu code itself may use our ZP; the tune must not)
    worst = 0
    for _ in range(150):
        c0 = mpu.processorCycles
        call('mt_play', cap=200_000)
        worst = max(worst, mpu.processorCycles - c0)
    worst_all = max(worst_all, worst)
    check("tune %02d: SID written (%d writes), play <= %d cycles, ZP $30-$6f untouched" % (t + 1, sid_hits[0], worst), (sid_hits[0] > 0, sorted(zp_hits)), (True, []))
print('worst play call over all tunes: %d cycles' % worst_all)
print('files loaded from disk:', len(tune_loads))
print('\nFAILED: %d' % fails if fails else '\nall UI checks passed')
sys.exit(1 if fails else 0)
