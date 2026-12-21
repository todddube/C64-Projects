"""Coverage by breakpoints: break on exec in every byte range not yet known as code,
seed recursive descent from each stop. usage: cov_loop.py prg image.prg seeds.txt --entry 3d00 --lo 146f --hi cd67 --wall 20 --emu 120"""
import sys, os, re, time, argparse, socket, subprocess
sys.path.insert(0, os.path.expanduser("~/.claude/skills/c64-toolchain/scripts"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c64, m6502
ap = argparse.ArgumentParser()
ap.add_argument("prg"); ap.add_argument("unpacked"); ap.add_argument("seeds")
ap.add_argument("--entry", default="c000"); ap.add_argument("--lo", type=lambda s:int(s,16), default=0x801)
ap.add_argument("--hi", type=lambda s:int(s,16), default=0xede6)
ap.add_argument("--wall", type=float, default=40, help="give up after this many wall s without a stop")
ap.add_argument("--emu", type=float, default=300, help="stop after this many emulated s past entry")
ap.add_argument("--keys", default=None, help="monitor keybuf command to inject at entry")
a = ap.parse_args()
d = open(a.unpacked,'rb').read(); mem = bytearray(65536); base = d[0]|d[1]<<8; mem[base:base+len(d)-2] = d[2:]
seeds = set([int(a.entry,16)])
if os.path.exists(a.seeds):
    seeds |= {int(l.split()[0],16) for l in open(a.seeds) if l.strip()}
port = c64.free_port()
proc = subprocess.Popen([c64.locate("x64sc"), "-ntsc", "-warp", "-remotemonitor", "-remotemonitoraddress",
                         f"ip4://127.0.0.1:{port}", "-autostart", os.path.abspath(a.prg)],
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
mon = c64.Monitor(port)
def emu_s():
    """Emulated seconds since entry; the monitor reply can be lost while the machine runs."""
    for _ in range(5):
        try: return (mon.clock()-t_entry)/c64.HZ['ntsc']
        except AttributeError: mon.drain()
    return 0.0
def ranges(code):
    covered = bytearray(65536)
    for p, n in code.items():
        for i in range(n): covered[p+i] = 1
    out = []; s = None
    for i in range(a.lo, a.hi + 2):
        # $a000-$bfff is under BASIC ROM while the BASIC program runs: a break there
        # stops on the interpreter, not on code in the image
        u = (i <= a.hi) and not covered[i] and not 0xa000 <= i <= 0xbfff
        if u and s is None: s = i
        if not u and s is not None: out.append((s, i-1)); s = None
    return out
try:
    mon.ask(f"break exec ${a.entry}", b"BREAK"); mon.drain(); mon.send("x")
    mon.sock.settimeout(120); buf = b""
    while b"Stop on" not in buf:
        dd = mon.sock.recv(65536)
        if not dd: sys.exit("closed"); 
        buf += dd
    mon.ask("del", b""); 
    t_entry = mon.clock()
    if a.keys: print(mon.ask(a.keys, b""))
    stops = 0; last_new = time.time()
    while True:
        code = m6502.discover(mem, seeds, a.lo, a.hi)
        rs = ranges(code)
        mon.ask("del", b"")
        for s, e in rs:
            mon.ask(f"break exec ${s:04x} ${e:04x}", b"BREAK")
        print(f"[{stops} stops] {len(code)} instr, {sum(code.values())} code bytes, {len(rs)} unknown ranges, emu {emu_s():.1f}s", flush=True)
        mon.drain(); mon.send("x")
        mon.sock.settimeout(0.5); buf = b""; t0 = time.time(); hit = None
        while time.time() - t0 < a.wall:
            try: dd = mon.sock.recv(65536)
            except socket.timeout: dd = b""
            buf += dd
            m = re.search(rb"Stop on\s+exec ([0-9a-f]{4})", buf)
            if m: hit = int(m.group(1),16); break
        mon.sock.settimeout(30)
        if hit is None:
            emu = emu_s()
            print(f"no new code for {a.wall}s wall; emulated {emu:.0f}s since entry")
            if emu >= a.emu: break
            continue
        stops += 1; seeds.add(hit)
        with open(a.seeds, "a") as f: f.write("%04x\n" % hit)
        if emu_s() >= a.emu: break
finally:
    c64.kill_tree(proc)
code = m6502.discover(mem, seeds, a.lo, a.hi)
print(f"done: {len(seeds)} seeds, {len(code)} instructions, {sum(code.values())} code bytes")
