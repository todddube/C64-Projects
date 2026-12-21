"""Tiny 6502 opcode table + recursive-descent code discovery."""
# addressing modes: imp, acc, imm, zp, zpx, zpy, abs, abx, aby, ind, izx, izy, rel
OPS = {}
def _add(mn, pairs):
    for op, mode in pairs: OPS[op] = (mn, mode)
_add("adc", [(0x69,"imm"),(0x65,"zp"),(0x75,"zpx"),(0x6d,"abs"),(0x7d,"abx"),(0x79,"aby"),(0x61,"izx"),(0x71,"izy")])
_add("and", [(0x29,"imm"),(0x25,"zp"),(0x35,"zpx"),(0x2d,"abs"),(0x3d,"abx"),(0x39,"aby"),(0x21,"izx"),(0x31,"izy")])
_add("asl", [(0x0a,"acc"),(0x06,"zp"),(0x16,"zpx"),(0x0e,"abs"),(0x1e,"abx")])
_add("bcc", [(0x90,"rel")]); _add("bcs", [(0xb0,"rel")]); _add("beq", [(0xf0,"rel")]); _add("bne", [(0xd0,"rel")])
_add("bmi", [(0x30,"rel")]); _add("bpl", [(0x10,"rel")]); _add("bvc", [(0x50,"rel")]); _add("bvs", [(0x70,"rel")])
_add("bit", [(0x24,"zp"),(0x2c,"abs")])
_add("brk", [(0x00,"imp")])
_add("clc", [(0x18,"imp")]); _add("cld", [(0xd8,"imp")]); _add("cli", [(0x58,"imp")]); _add("clv", [(0xb8,"imp")])
_add("cmp", [(0xc9,"imm"),(0xc5,"zp"),(0xd5,"zpx"),(0xcd,"abs"),(0xdd,"abx"),(0xd9,"aby"),(0xc1,"izx"),(0xd1,"izy")])
_add("cpx", [(0xe0,"imm"),(0xe4,"zp"),(0xec,"abs")]); _add("cpy", [(0xc0,"imm"),(0xc4,"zp"),(0xcc,"abs")])
_add("dec", [(0xc6,"zp"),(0xd6,"zpx"),(0xce,"abs"),(0xde,"abx")]); _add("dex", [(0xca,"imp")]); _add("dey", [(0x88,"imp")])
_add("eor", [(0x49,"imm"),(0x45,"zp"),(0x55,"zpx"),(0x4d,"abs"),(0x5d,"abx"),(0x59,"aby"),(0x41,"izx"),(0x51,"izy")])
_add("inc", [(0xe6,"zp"),(0xf6,"zpx"),(0xee,"abs"),(0xfe,"abx")]); _add("inx", [(0xe8,"imp")]); _add("iny", [(0xc8,"imp")])
_add("jmp", [(0x4c,"abs"),(0x6c,"ind")]); _add("jsr", [(0x20,"abs")])
_add("lda", [(0xa9,"imm"),(0xa5,"zp"),(0xb5,"zpx"),(0xad,"abs"),(0xbd,"abx"),(0xb9,"aby"),(0xa1,"izx"),(0xb1,"izy")])
_add("ldx", [(0xa2,"imm"),(0xa6,"zp"),(0xb6,"zpy"),(0xae,"abs"),(0xbe,"aby")])
_add("ldy", [(0xa0,"imm"),(0xa4,"zp"),(0xb4,"zpx"),(0xac,"abs"),(0xbc,"abx")])
_add("lsr", [(0x4a,"acc"),(0x46,"zp"),(0x56,"zpx"),(0x4e,"abs"),(0x5e,"abx")])
_add("nop", [(0xea,"imp")])
_add("ora", [(0x09,"imm"),(0x05,"zp"),(0x15,"zpx"),(0x0d,"abs"),(0x1d,"abx"),(0x19,"aby"),(0x01,"izx"),(0x11,"izy")])
_add("pha", [(0x48,"imp")]); _add("php", [(0x08,"imp")]); _add("pla", [(0x68,"imp")]); _add("plp", [(0x28,"imp")])
_add("rol", [(0x2a,"acc"),(0x26,"zp"),(0x36,"zpx"),(0x2e,"abs"),(0x3e,"abx")])
_add("ror", [(0x6a,"acc"),(0x66,"zp"),(0x76,"zpx"),(0x6e,"abs"),(0x7e,"abx")])
_add("rti", [(0x40,"imp")]); _add("rts", [(0x60,"imp")])
_add("sbc", [(0xe9,"imm"),(0xe5,"zp"),(0xf5,"zpx"),(0xed,"abs"),(0xfd,"abx"),(0xf9,"aby"),(0xe1,"izx"),(0xf1,"izy")])
_add("sec", [(0x38,"imp")]); _add("sed", [(0xf8,"imp")]); _add("sei", [(0x78,"imp")])
_add("sta", [(0x85,"zp"),(0x95,"zpx"),(0x8d,"abs"),(0x9d,"abx"),(0x99,"aby"),(0x81,"izx"),(0x91,"izy")])
_add("stx", [(0x86,"zp"),(0x96,"zpy"),(0x8e,"abs")]); _add("sty", [(0x84,"zp"),(0x94,"zpx"),(0x8c,"abs")])
_add("tax", [(0xaa,"imp")]); _add("tay", [(0xa8,"imp")]); _add("tsx", [(0xba,"imp")]); _add("txa", [(0x8a,"imp")])
_add("txs", [(0x9a,"imp")]); _add("tya", [(0x98,"imp")])
LEGAL = set(OPS)
# common NMOS illegal opcodes (KickAssembler mnemonics)
_add("slo", [(0x07,"zp"),(0x17,"zpx"),(0x0f,"abs"),(0x1f,"abx"),(0x1b,"aby"),(0x03,"izx"),(0x13,"izy")])
_add("rla", [(0x27,"zp"),(0x37,"zpx"),(0x2f,"abs"),(0x3f,"abx"),(0x3b,"aby"),(0x23,"izx"),(0x33,"izy")])
_add("sre", [(0x47,"zp"),(0x57,"zpx"),(0x4f,"abs"),(0x5f,"abx"),(0x5b,"aby"),(0x43,"izx"),(0x53,"izy")])
_add("rra", [(0x67,"zp"),(0x77,"zpx"),(0x6f,"abs"),(0x7f,"abx"),(0x7b,"aby"),(0x63,"izx"),(0x73,"izy")])
_add("sax", [(0x87,"zp"),(0x97,"zpy"),(0x8f,"abs"),(0x83,"izx")])
_add("lax", [(0xa7,"zp"),(0xb7,"zpy"),(0xaf,"abs"),(0xbf,"aby"),(0xa3,"izx"),(0xb3,"izy")])
_add("dcp", [(0xc7,"zp"),(0xd7,"zpx"),(0xcf,"abs"),(0xdf,"abx"),(0xdb,"aby"),(0xc3,"izx"),(0xd3,"izy")])
_add("isc", [(0xe7,"zp"),(0xf7,"zpx"),(0xef,"abs"),(0xff,"abx"),(0xfb,"aby"),(0xe3,"izx"),(0xf3,"izy")])
_add("anc", [(0x0b,"imm"),(0x2b,"imm")]); _add("alr", [(0x4b,"imm")]); _add("arr", [(0x6b,"imm")])
_add("sbx", [(0xcb,"imm")]); _add("sbc", [(0xeb,"imm")]) ; 
_add("nop", [(0x1a,"imp"),(0x3a,"imp"),(0x5a,"imp"),(0x7a,"imp"),(0xda,"imp"),(0xfa,"imp"),
             (0x80,"imm"),(0x82,"imm"),(0x89,"imm"),(0xc2,"imm"),(0xe2,"imm"),
             (0x04,"zp"),(0x44,"zp"),(0x64,"zp"),(0x14,"zpx"),(0x34,"zpx"),(0x54,"zpx"),(0x74,"zpx"),(0xd4,"zpx"),(0xf4,"zpx"),
             (0x0c,"abs"),(0x1c,"abx"),(0x3c,"abx"),(0x5c,"abx"),(0x7c,"abx"),(0xdc,"abx"),(0xfc,"abx")])
SIZE = {"imp":1,"acc":1,"imm":2,"zp":2,"zpx":2,"zpy":2,"abs":3,"abx":3,"aby":3,"ind":3,"izx":2,"izy":2,"rel":2}
BRANCH = {"bcc","bcs","beq","bne","bmi","bpl","bvc","bvs"}
STOP = {"jmp","rts","rti"}   # fallthrough ends (brk kept flowing: treated as data usually)

def decode(mem, pc):
    op = mem[pc]
    if op not in OPS: return None
    mn, mode = OPS[op]; n = SIZE[mode]
    if pc + n > 0x10000: return None
    if n == 2: arg = mem[pc+1]
    elif n == 3: arg = mem[pc+1] | mem[pc+2] << 8
    else: arg = None
    return mn, mode, n, arg

def target(pc, mn, mode, arg):
    """Control-flow target for jmp/jsr/branch, else None."""
    if mode == "rel":
        return (pc + 2 + (arg - 256 if arg >= 128 else arg)) & 0xffff
    if mn in ("jmp","jsr") and mode == "abs": return arg
    return None

def discover(mem, seeds, lo, hi, code=None, legal_only=True):
    """Recursive descent from seeds. Returns dict addr->instruction length for
    instruction starts, within [lo,hi]."""
    code = dict(code) if code else {}
    work = list(seeds)
    while work:
        pc = work.pop()
        while lo <= pc <= hi and pc not in code:
            d = decode(mem, pc)
            if d is None: break
            mn, mode, n, arg = d
            if legal_only and mem[pc] not in LEGAL: break
            if mn == "brk": break
            code[pc] = n
            t = target(pc, mn, mode, arg)
            if t is not None and lo <= t <= hi: work.append(t)
            if mn in STOP: break
            pc += n
    return code

def fmt(mem, pc, label=None):
    mn, mode, n, arg = decode(mem, pc)
    L = label or (lambda a, w: ("$%02x" % a) if w == 1 else ("$%04x" % a))
    if mode in ("imp",): return mn
    if mode == "acc": return mn
    if mode == "imm": return f"{mn} #${arg:02x}"
    if mode == "zp": return f"{mn} {L(arg,1)}"
    if mode == "zpx": return f"{mn} {L(arg,1)},x"
    if mode == "zpy": return f"{mn} {L(arg,1)},y"
    sfx = ".abs" if arg < 0x100 else ""   # keep 3-byte form for zero-page operands (cycle padding)
    if mode == "abs": return f"{mn}{sfx} {L(arg,2)}"
    if mode == "abx": return f"{mn}{sfx} {L(arg,2)},x"
    if mode == "aby": return f"{mn}{sfx} {L(arg,2)},y"
    if mode == "ind": return f"{mn} ({L(arg,2)})"
    if mode == "izx": return f"{mn} ({L(arg,1)},x)"
    if mode == "izy": return f"{mn} ({L(arg,1)}),y"
    if mode == "rel": return f"{mn} {L(target(pc,mn,mode,arg),2)}"
