#!/usr/bin/env python3
"""sidscan - vet PSID files for the ASCII hybrid's music player.

Reads each .sid (untrusted data, parsed defensively), emulates init + N play
calls on a bare 6502 (py65) and reports: load range, init/play, clock/model
flags, zero-page bytes written, worst-case cycles per play call, and anything
disqualifying (RSID, CIA-timed, play==0, outside the load window, runaway code).

Usage (isolated interpreter):  python3 -I tools/sidscan.py DIR [--json out.json]
"""
import json, struct, sys, os

LOAD_MIN, LOAD_MAX = 0x1000, 0x3FFF      # the demo's code starts at $4000
FRAMES = 200
CYCLE_CAP = 400_000

def parse(path):
    d = open(path, 'rb').read()
    if len(d) < 0x7c or d[:4] not in (b'PSID', b'RSID'):
        raise ValueError('not a PSID/RSID')
    magic = d[:4].decode()
    ver, off, load, init, play, songs, start, speed = struct.unpack('>HHHHHHHI', d[4:0x16])
    cs = lambda b: b.split(b'\0')[0].decode('latin-1').strip()
    name, author, rel = cs(d[0x16:0x36]), cs(d[0x36:0x56]), cs(d[0x56:0x76])
    flags = struct.unpack('>H', d[0x76:0x78])[0] if ver >= 2 else 0
    data = d[off:]
    if load == 0:
        load = data[0] | data[1] << 8
        data = data[2:]
    return dict(magic=magic, ver=ver, load=load, init=init, play=play, songs=songs,
                start=start or 1, speed=speed, name=name, author=author, released=rel,
                flags=flags, data=data)

def scan(t):
    from py65.devices.mpu6502 import MPU          # lazy: parse() needs no emulator
    from py65.memory import ObservableMemory
    mem = ObservableMemory()
    zp_w, zp_r = set(), set()
    def wcb(addr, v):
        if addr < 0x100: zp_w.add(addr)
        return v
    mem.subscribe_to_write(range(0x00, 0x100), wcb)
    ras = [0]
    def rr(addr):
        ras[0] = (ras[0] + 7) & 0xFF
        return ras[0]
    mem.subscribe_to_read([0xD012], rr)
    mem.subscribe_to_read([0xD011], lambda a: 0x1B)
    mpu = MPU(memory=mem)
    for i, b in enumerate(t['data']):
        mem._subject[t['load'] + i] = b if t['load'] + i < 0x10000 else 0
    stub = 0xFF00
    def call(addr, a):
        mem._subject[stub:stub+4] = [0x20, addr & 0xFF, addr >> 8, 0x00]   # jsr addr ; brk
        mpu.pc, mpu.a, mpu.x, mpu.y, mpu.sp = stub, a, 0, 0, 0xFF
        c0 = mpu.processorCycles
        while mpu.pc != stub + 3:
            mpu.step()
            if mpu.processorCycles - c0 > CYCLE_CAP:
                raise RuntimeError('runaway (> %d cycles)' % CYCLE_CAP)
        return mpu.processorCycles - c0
    song = t['start'] - 1
    ci = call(t['init'], song)
    worst = 0
    for _ in range(FRAMES):
        worst = max(worst, call(t['play'], 0))
    return dict(init_cycles=ci, play_worst=worst, zp=sorted(zp_w))

def main():
    d = sys.argv[1]
    out = []
    for fn in sorted(os.listdir(d)):
        if not fn.lower().endswith('.sid'): continue
        r = dict(file=fn)
        try:
            t = parse(os.path.join(d, fn))
            end = t['load'] + len(t['data']) - 1
            r.update({k: t[k] for k in ('name', 'author', 'released', 'load', 'init', 'play', 'songs', 'start', 'speed', 'flags')})
            r['end'] = end
            clock = (t['flags'] >> 2) & 3
            r['clock'] = {0: 'any', 1: 'PAL', 2: 'NTSC', 3: 'both'}[clock]
            bad = []
            if t['magic'] != 'PSID': bad.append('RSID')
            if t['play'] == 0: bad.append('play=0')
            if (t['speed'] >> min(t['start'] - 1, 31)) & 1: bad.append('CIA-timed')
            if clock == 2: bad.append('NTSC-only')
            if t['load'] < LOAD_MIN or end > LOAD_MAX: bad.append('outside $%04x-$%04x' % (LOAD_MIN, LOAD_MAX))
            if not bad:
                r.update(scan(t))
                if r['play_worst'] > 9000: bad.append('heavy play %d' % r['play_worst'])
            r['reject'] = bad
        except Exception as e:
            r['reject'] = ['error: %s' % e]
        out.append(r)
    for r in out:
        zp = ' '.join('%02x' % z for z in r.get('zp', []))
        print('%-40s %-26.26s %-22.22s $%04x-$%04x %s %s' % (
            r['file'][:40], r.get('name', ''), r.get('author', ''), r.get('load', 0), r.get('end', 0),
            'OK  play<=%d zp[%s]' % (r.get('play_worst', 0), zp) if not r['reject'] else 'REJECT ' + ','.join(r['reject']), ''))
    if '--json' in sys.argv:
        json.dump(out, open(sys.argv[sys.argv.index('--json') + 1], 'w'), indent=1)

if __name__ == '__main__':
    main()
