import sys,subprocess
d=bytearray(open('img_0200.bin','rb').read())
orig=bytes(d)
saved=[]
def P(a,b):
    saved.append((a,orig[a-0x200:a-0x200+len(b)]))
    for i,v in enumerate(b): d[a-0x200+i]=v
# 1. probe delay routine -> NTSC version in extension
for a in (0x65a2,0x65af,0x65bc): P(a+1,[0x00,0x6c])
# 2. CIA timer latches: 63-1 -> 65-1 (timer B, one line); 2*63-1 -> 2*65-1 (timer A, two lines)
P(0x65cd,[0x81]); P(0x65d2,[0x81])
# 3. NMI tail: JMP to ext tail (label at fixed offset; see ext.asm)
P(0x65ed,[0x4c,0x10,0x6c])
# 4. jitter stubs: counter page p needs p+5 cycles to reach $0005. p1 was a border-flash placeholder
P(0x6689,[0x85,0x30,0x4c,0x05,0x00,0x00])                 # p1: STA $30 ; JMP $0005  (3+3)
for pg in range(13,16):                                   # counters 13..15 (spare headroom): filler p-3 cycles, JMP $0002
    fill=pg-3; stub=[]
    if fill%2: stub+=[0x24,0x00]; fill-=3
    stub+=[0xea]*(fill//2)+[0x4c,0x02,0x00]
    P(pg*0x100+2,stub)
P(0x6a14,[0x40,0x6d])    # JSR $6500 -> JSR init_ntsc (which ends with JMP $6500)
# 5. end of the line-$F8 IRQ ($6991: LDA #$FF / STA $676F, 5 bytes) -> JMP irq_hook
P(0x6612+49,[0x6c])       # ZP code $0033: JMP $DD0C -> JMP $6C0C (pass-through, see ext.asm)
P(0x67fd,[0x4c,0x70,0x6c])  # LDA $0390 -> JMP skip6
P(0x6991,[0x4c,0x40,0x6c,0xea,0xea])
rows=[]
for a,o in saved:
    if a>=0x6c00 or a<0x1000 or (0x6689<=a<0x6700) or a==0x6a14: continue
    rows.append((a,o))
open('pal_tab.asm','w').write('\n'.join('.byte $%02x,$%02x,%d, '%(a&255,a>>8,len(o))+','.join('$%02x'%b for b in o) for a,o in rows)+'\n.byte 0\n')
subprocess.check_call(['java','-jar','/Applications/KickAssembler/KickAss.jar','ext.asm','-binfile','-o','ext.bin','-log','/dev/null'],stdout=subprocess.DEVNULL)
ext=open('ext.bin','rb').read()
assert len(ext)==0x300,len(ext)
open('img_ntsc.bin','wb').write(bytes(d)+ext)
