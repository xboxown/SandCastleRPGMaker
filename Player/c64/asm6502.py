#!/usr/bin/env python3
"""
asm6502 - Sandcastle RPG Maker's own 6502 assembler for the Ultima 5 Commodore 64 player (and the code it puts into the 1581
drive). The NMOS 6502's documented instructions only. Written for this project so the C64 player builds with nothing but Python
(as asm816 does for the Apple IIgs).

Source syntax:
  label:              a label (a name starting with '.' is local to the last label without one)
  NAME = expr         a constant
  * = expr  / .org e  where the code that follows goes (the first one is the PRG's load address; a later one fills the gap with 0)
  .logical expr       the code that follows is assembled to RUN at expr (code copied elsewhere: the 1581's RAM) but is
  .endlogical         stored right here - .endlogical goes back to the real address
  .byte / .db e,...   bytes ("strings" too: ASCII as typed)
  .word / .dw e,...   16-bit little-endian words
  .text "t"           text as typed;  .petscii "t" text in PETSCII (letters upper case)
  .scr "t"            screen codes (what POKE 1024 shows: A = 1)
  .fill n[,v]         n bytes of v (0)
  .include "file"     another source file
  .binary "file"      a file's bytes
Operands: #imm  zp  zp,x  zp,y  abs  abs,x  abs,y  (abs)  (zp,x)  (zp),y  A (or nothing) for the accumulator
  (an address below $100 known in the first pass is zero page; '!' before it forces absolute)
Expressions: $hex %bin decimal 'c' labels * (here) + - * / & | ^ << >> ( );  <e low byte  >e high byte;  lo(e) hi(e)
Usage: asm6502.py main.s -o game.prg [--raw] [-l listing.txt] [-s symbols.txt]
"""
import os, re, sys

# ---- the instruction set: mnemonic -> {mode: opcode} ----
OPS = {}
def add(mn, **modes): OPS.setdefault(mn, {}).update(modes)
for mn, (imm, zp, zpx, ab, abx, aby, inx, iny) in {
    'adc': (0x69, 0x65, 0x75, 0x6D, 0x7D, 0x79, 0x61, 0x71), 'and': (0x29, 0x25, 0x35, 0x2D, 0x3D, 0x39, 0x21, 0x31),
    'cmp': (0xC9, 0xC5, 0xD5, 0xCD, 0xDD, 0xD9, 0xC1, 0xD1), 'eor': (0x49, 0x45, 0x55, 0x4D, 0x5D, 0x59, 0x41, 0x51),
    'lda': (0xA9, 0xA5, 0xB5, 0xAD, 0xBD, 0xB9, 0xA1, 0xB1), 'ora': (0x09, 0x05, 0x15, 0x0D, 0x1D, 0x19, 0x01, 0x11),
    'sbc': (0xE9, 0xE5, 0xF5, 0xED, 0xFD, 0xF9, 0xE1, 0xF1), 'sta': (None, 0x85, 0x95, 0x8D, 0x9D, 0x99, 0x81, 0x91)}.items():
    add(mn, **{m: c for m, c in zip(('imm', 'zp', 'zpx', 'abs', 'absx', 'absy', 'indx', 'indy'), (imm, zp, zpx, ab, abx, aby, inx, iny)) if c is not None})
for mn, (acc, zp, zpx, ab, abx) in {'asl': (0x0A, 0x06, 0x16, 0x0E, 0x1E), 'lsr': (0x4A, 0x46, 0x56, 0x4E, 0x5E),
                                    'rol': (0x2A, 0x26, 0x36, 0x2E, 0x3E), 'ror': (0x6A, 0x66, 0x76, 0x6E, 0x7E)}.items():
    add(mn, acc=acc, zp=zp, zpx=zpx, abs=ab, absx=abx)
add('inc', zp=0xE6, zpx=0xF6, abs=0xEE, absx=0xFE); add('dec', zp=0xC6, zpx=0xD6, abs=0xCE, absx=0xDE)
add('bit', zp=0x24, abs=0x2C)
add('cpx', imm=0xE0, zp=0xE4, abs=0xEC); add('cpy', imm=0xC0, zp=0xC4, abs=0xCC)
add('ldx', imm=0xA2, zp=0xA6, zpy=0xB6, abs=0xAE, absy=0xBE); add('ldy', imm=0xA0, zp=0xA4, zpx=0xB4, abs=0xAC, absx=0xBC)
add('stx', zp=0x86, zpy=0x96, abs=0x8E); add('sty', zp=0x84, zpx=0x94, abs=0x8C)
add('jmp', abs=0x4C, ind=0x6C); add('jsr', abs=0x20)
for mn, op in {'bpl': 0x10, 'bmi': 0x30, 'bvc': 0x50, 'bvs': 0x70, 'bcc': 0x90, 'bcs': 0xB0, 'bne': 0xD0, 'beq': 0xF0}.items(): add(mn, rel=op)
for mn, op in {'brk': 0x00, 'clc': 0x18, 'cld': 0xD8, 'cli': 0x58, 'clv': 0xB8, 'dex': 0xCA, 'dey': 0x88, 'inx': 0xE8, 'iny': 0xC8,
               'nop': 0xEA, 'pha': 0x48, 'php': 0x08, 'pla': 0x68, 'plp': 0x28, 'rti': 0x40, 'rts': 0x60, 'sec': 0x38, 'sed': 0xF8,
               'sei': 0x78, 'tax': 0xAA, 'tay': 0xA8, 'tsx': 0xBA, 'txa': 0x8A, 'txs': 0x9A, 'tya': 0x98}.items(): add(mn, imp=op)
SIZE = {'imp': 1, 'acc': 1, 'imm': 2, 'zp': 2, 'zpx': 2, 'zpy': 2, 'indx': 2, 'indy': 2, 'rel': 2, 'abs': 3, 'absx': 3, 'absy': 3, 'ind': 3}

class AsmError(Exception): pass

def petscii(ch):
    o = ord(ch)
    if 'a' <= ch <= 'z': return o - 32          # lower case typed -> PETSCII upper case (unshifted)
    if 'A' <= ch <= 'Z': return o
    return o & 0xFF

def screencode(ch):
    o = ord(ch.upper()) if ch.isalpha() else ord(ch)
    if 0x40 <= o <= 0x5F: return o - 0x40
    if 0x20 <= o <= 0x3F: return o
    return o & 0x7F

class Asm:
    def __init__(self):
        self.syms = {}
        self.sizes = {}          # (file, line no) -> mode decided in pass 1 (sizes never change between passes)
        self.out = bytearray()
        self.start = None
        self.listing = []

    # ---- expressions ----
    def value(self, text, final):
        text = text.strip()
        tokens = re.findall(r"\$[0-9A-Fa-f]+|%[01]+|\d+|'.'|[A-Za-z_.][A-Za-z_0-9.]*|<<|>>|[-+*/&|^()<>~]", text)
        if ''.join(tokens).replace(' ', '') != text.replace(' ', ''): raise AsmError(f"bad expression: {text}")
        pos = [0]
        def peek(): return tokens[pos[0]] if pos[0] < len(tokens) else None
        def take(): pos[0] += 1; return tokens[pos[0] - 1]
        def atom():
            t = take()
            if t == '(':
                v = expr();
                if take() != ')': raise AsmError(f"missing ) in {text}")
                return v
            if t == '-': return -atom()
            if t == '~': return ~atom() & 0xFFFF
            if t == '<': return atom() & 0xFF
            if t == '>': return (atom() >> 8) & 0xFF
            if t == '*': return self.pc
            if t.startswith('$'): return int(t[1:], 16)
            if t.startswith('%'): return int(t[1:], 2)
            if t.startswith("'"): return ord(t[1])
            if t.isdigit(): return int(t)
            if t in ('lo', 'hi') and peek() == '(':
                take(); v = expr(); take()
                return v & 0xFF if t == 'lo' else (v >> 8) & 0xFF
            name = self.local(t)
            if name in self.syms: return self.syms[name]
            if final: raise AsmError(f"unknown name: {t}")
            self.unknown = True
            return 0
        def term():
            v = atom()
            while peek() in ('*', '/'):
                op = take(); r = atom()
                v = v * r if op == '*' else (v // r if r else 0)
            return v
        def sum_():
            v = term()
            while peek() in ('+', '-'):
                op = take(); r = term(); v = v + r if op == '+' else v - r
            return v
        def shift():
            v = sum_()
            while peek() in ('<<', '>>'):
                op = take(); r = sum_(); v = v << r if op == '<<' else v >> r
            return v
        def expr():
            v = shift()
            while peek() in ('&', '|', '^'):
                op = take(); r = shift(); v = v & r if op == '&' else v | r if op == '|' else v ^ r
            return v
        v = expr()
        if pos[0] != len(tokens): raise AsmError(f"bad expression: {text}")
        return v

    def local(self, name):
        return self.scope + name if name.startswith('.') else name

    # ---- passes ----
    def run(self, path):
        for final in (False, True):
            self.final = final
            self.out = bytearray(); self.start = None; self.pc = 0; self.base = 0; self.logical = None
            self.scope = ''; self.listing = []
            self.file(path)
        return self.out

    def emit(self, data):
        if self.start is None: raise AsmError("no * = address before the first byte")
        self.out += bytes(data)
        self.pc += len(data)

    def file(self, path):
        with open(path, encoding='utf8') as f: lines = f.read().split('\n')
        for no, raw in enumerate(lines, 1):
            try: self.line(path, no, raw)
            except AsmError as e: raise AsmError(f"{os.path.basename(path)}:{no}: {e}\n    {raw.strip()}")

    def strip_comment(self, s):
        out, q = '', None
        for ch in s:
            if q: out += ch; q = None if ch == q else q; continue
            if ch in '"\'': q = ch; out += ch; continue
            if ch == ';': break
            out += ch
        return out.strip()

    def args(self, s):
        parts, cur, q, depth = [], '', None, 0
        for ch in s:
            if q: cur += ch; q = None if ch == q else q; continue
            if ch == '"': q = ch; cur += ch; continue
            if ch == '(': depth += 1
            if ch == ')': depth -= 1
            if ch == ',' and depth == 0: parts.append(cur.strip()); cur = ''; continue
            cur += ch
        if cur.strip(): parts.append(cur.strip())
        return parts

    def line(self, path, no, raw):
        s = self.strip_comment(raw)
        if not s: return
        m = re.match(r'^([A-Za-z_.][A-Za-z_0-9.]*):\s*(.*)$', s)
        if m:
            name = m.group(1)
            if not name.startswith('.'): self.scope = name
            name = self.local(name)
            if self.final and self.syms.get(name) != self.pc: raise AsmError(f"{name} moved between passes")
            if not self.final and name in self.syms: raise AsmError(f"{name} twice")
            self.syms[name] = self.pc
            s = m.group(2).strip()
            if not s: return
        m = re.match(r'^\*\s*=\s*(.+)$', s) or re.match(r'^\.org\s+(.+)$', s, re.I)
        if m:
            addr = self.value(m.group(1), True)
            if self.start is None: self.start = addr; self.pc = addr
            elif self.logical is not None: raise AsmError("* = inside .logical")
            elif addr < self.pc: raise AsmError(f"* = ${addr:04X} is behind ${self.pc:04X}")
            else: self.emit([0] * (addr - self.pc))
            return
        m = re.match(r'^([A-Za-z_][A-Za-z_0-9]*)\s*=\s*(.+)$', s)
        if m:
            self.unknown = False
            v = self.value(m.group(2), self.final)
            self.syms[m.group(1)] = v
            return
        word, _, rest = s.partition(' ')
        word = word.lower(); rest = rest.strip()
        if word.startswith('.'): return self.directive(path, word, rest)
        if word not in OPS: raise AsmError(f"unknown instruction: {word}")
        self.instruction(path, no, word, rest)

    def directive(self, path, word, rest):
        if word in ('.byte', '.db'):
            data = []
            for a in self.args(rest):
                if a.startswith('"'): data += [ord(c) for c in a[1:-1]]
                else: data.append(self.value(a, self.final) & 0xFF)
            return self.emit(data)
        if word in ('.word', '.dw'):
            data = []
            for a in self.args(rest): v = self.value(a, self.final) & 0xFFFF; data += [v & 0xFF, v >> 8]
            return self.emit(data)
        if word in ('.text', '.petscii', '.scr'):
            t = rest.strip()
            if not (t.startswith('"') and t.endswith('"')): raise AsmError(f"{word} wants \"text\"")
            t = t[1:-1]
            conv = (lambda c: ord(c)) if word == '.text' else petscii if word == '.petscii' else screencode
            return self.emit([conv(c) for c in t])
        if word in ('.fill', '.ds'):
            a = self.args(rest)
            return self.emit([self.value(a[1], self.final) & 0xFF if len(a) > 1 else 0] * self.value(a[0], True))
        if word == '.include':
            return self.file(os.path.join(os.path.dirname(path), rest.strip().strip('"')))
        if word == '.binary':
            with open(os.path.join(os.path.dirname(path), rest.strip().strip('"')), 'rb') as f: return self.emit(f.read())
        if word == '.logical':
            if self.logical is not None: raise AsmError(".logical inside .logical")
            self.logical = self.pc
            self.pc = self.value(rest, True)
            self.logical_start = self.pc
            return
        if word == '.endlogical':
            if self.logical is None: raise AsmError(".endlogical without .logical")
            self.pc = self.logical + (self.pc - self.logical_start)
            self.logical = None
            return
        raise AsmError(f"unknown directive: {word}")

    def instruction(self, path, no, mn, op):
        modes = OPS[mn]
        key = (path, no, self.pc if not self.final else None)
        o = op.strip()
        force_abs = False
        if o == '' or o.lower() == 'a':
            mode = 'acc' if 'acc' in modes else 'imp'
            if mode not in modes: raise AsmError(f"{mn} needs an operand")
            return self.emit([modes[mode]])
        if 'rel' in modes:
            target = self.value(o, self.final)
            off = target - (self.pc + 2)
            if self.final and not -128 <= off <= 127: raise AsmError(f"branch too far ({off})")
            return self.emit([modes['rel'], off & 0xFF])
        if o.startswith('#'):
            if 'imm' not in modes: raise AsmError(f"{mn} has no #immediate")
            v = self.value(o[1:], self.final)
            if self.final and not -128 <= v <= 255: raise AsmError(f"#{v} isn't a byte")
            return self.emit([modes['imm'], v & 0xFF])
        m = re.match(r'^\((.+),\s*[xX]\)$', o)
        if m: return self.emit([modes['indx'], self.value(m.group(1), self.final) & 0xFF]) if 'indx' in modes else self.bad(mn, o)
        m = re.match(r'^\((.+)\),\s*[yY]$', o)
        if m: return self.emit([modes['indy'], self.value(m.group(1), self.final) & 0xFF]) if 'indy' in modes else self.bad(mn, o)
        m = re.match(r'^\((.+)\)$', o)
        if m and 'ind' in modes:
            v = self.value(m.group(1), self.final); return self.emit([modes['ind'], v & 0xFF, (v >> 8) & 0xFF])
        index = ''
        m = re.match(r'^(.+),\s*([xXyY])$', o)
        if m: o, index = m.group(1).strip(), m.group(2).lower()
        if o.startswith('!'): force_abs = True; o = o[1:]
        self.unknown = False
        v = self.value(o, self.final)
        # zero page if the value is known and small in the first pass (the size is kept for the second)
        slot = (path, no)
        if not self.final:
            zp_mode = 'zp' + index
            self.sizes[slot] = (not force_abs and not self.unknown and 0 <= v < 0x100 and zp_mode in modes)
        use_zp = self.sizes.get(slot, False)
        mode = ('zp' if use_zp else 'abs') + index
        if mode not in modes:
            if use_zp and ('abs' + index) in modes: mode = 'abs' + index
            else: return self.bad(mn, op)
        if mode.startswith('zp'):
            return self.emit([modes[mode], v & 0xFF])
        return self.emit([modes[mode], v & 0xFF, (v >> 8) & 0xFF])

    def bad(self, mn, op): raise AsmError(f"{mn} can't take {op}")

def main():
    a = sys.argv[1:]
    if not a or a[0] in ('-h', '--help'): print(__doc__); return
    src = a[0]; out = None; raw = False; listing = None; symfile = None
    i = 1
    while i < len(a):
        if a[i] == '-o': out = a[i + 1]; i += 2
        elif a[i] == '--raw': raw = True; i += 1
        elif a[i] == '-l': listing = a[i + 1]; i += 2
        elif a[i] == '-s': symfile = a[i + 1]; i += 2
        else: raise SystemExit(f"what is {a[i]}?")
    asm = Asm()
    try: data = asm.run(src)
    except AsmError as e: print("asm6502: " + str(e), file=sys.stderr); sys.exit(1)
    out = out or os.path.splitext(src)[0] + ('.bin' if raw else '.prg')
    with open(out, 'wb') as f:
        if not raw: f.write(bytes([asm.start & 0xFF, asm.start >> 8]))
        f.write(data)
    if symfile:
        with open(symfile, 'w') as f:
            for k, v in sorted(asm.syms.items(), key=lambda kv: kv[1]): f.write(f"{v:04X} {k}\n")
    print(f"asm6502: {out} - ${asm.start:04X}-${asm.start + len(data) - 1:04X} ({len(data)} bytes)")

if __name__ == '__main__':
    main()
