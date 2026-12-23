#!/usr/bin/env python3
"""
asm45 - Sandcastle RPG Maker's own 45GS02 assembler for the MEGA65 Ultima 6 player: the C64 player's asm6502 (the NMOS 6502's
documented instructions, the same syntax and directives) plus the 65CE02 / 45GS02 instructions, from the MEGA65 project's own
opcode tables (mega65-user-guide instruction_sets/4510.opc and 45GS02.opc).

Added:
  Z register   ldz #n / abs / abs,x   taz tza inz dez phz plz   cpz #n / zp / abs
  stz          stores ZERO (as the 65C02): zp, zp,x, abs, abs,x
  others       tab tba tsy tys cle see map eom   neg asr (a, zp, zp,x)   inw zp  dew zp   asw abs  row abs
               phw #n16 / abs   rtn #n   bsr label (16-bit)   bra label (8-bit)
  long branch  lbpl lbmi lbvc lbvs lbcc lbcs lbne lbeq lbra label (16-bit offsets from the instruction's last byte)
  (zp),z       ora and eor adc sta lda cmp sbc  (replaces the 6502's (zp))
  [zp],z       32-bit flat address at zp..zp+3 (prefix $EA): the same eight
  (d,sp),y     lda sta
  Q (32-bit)   ldq stq adcq sbcq andq orq eorq cmpq bitq aslq lsrq rolq rorq inq deq asrq: prefix $42 $42 + the A form
               (zp, abs, (zp),z, [zp],z - [zp],z of ldq/stq...: $42 $42 $EA ...)
Usage: asm45.py main.s -o game.prg [--raw] [-s symbols.txt]
"""
import os, re, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'c64'))
import asm6502 as base
from asm6502 import OPS, SIZE, AsmError, add

add('ldz', imm=0xA3, abs=0xAB, absx=0xBB)
add('stz', zp=0x64, zpx=0x74, abs=0x9C, absx=0x9E)
add('cpz', imm=0xC2, zp=0xD4, abs=0xDC)
for mn, op in {'taz': 0x4B, 'tza': 0x6B, 'inz': 0x1B, 'dez': 0x3B, 'phz': 0xDB, 'plz': 0xFB, 'phx': 0xDA, 'plx': 0xFA, 'phy': 0x5A, 'ply': 0x7A, 'tab': 0x5B, 'tba': 0x7B,
               'tsy': 0x0B, 'tys': 0x2B, 'cle': 0x02, 'see': 0x03, 'map': 0x5C, 'eom': 0xEA}.items(): add(mn, imp=op)
add('neg', acc=0x42); add('asr', acc=0x43, zp=0x44, zpx=0x54)
add('inw', zp=0xE3); add('dew', zp=0xC3); add('asw', abs=0xCB); add('row', abs=0xEB)
add('phw', imm16=0xF4, abs=0xFC); add('rtn', imm=0x62)
add('bra', rel=0x80)
for mn, op in {'lbpl': 0x13, 'lbmi': 0x33, 'lbvc': 0x53, 'lbvs': 0x73, 'lbcc': 0x93, 'lbcs': 0xB3, 'lbne': 0xD3, 'lbeq': 0xF3,
               'lbra': 0x83, 'bsr': 0x63}.items(): add(mn, rel16=op)
for mn, op in {'ora': 0x12, 'and': 0x32, 'eor': 0x52, 'adc': 0x72, 'sta': 0x92, 'lda': 0xB2, 'cmp': 0xD2, 'sbc': 0xF2}.items():
    add(mn, indz=op)
add('lda', spy=0xE2); add('sta', spy=0x82)
QBASE = {'ldq': 'lda', 'stq': 'sta', 'adcq': 'adc', 'sbcq': 'sbc', 'andq': 'and', 'orq': 'ora', 'eorq': 'eor', 'cmpq': 'cmp',
         'bitq': 'bit', 'aslq': 'asl', 'lsrq': 'lsr', 'rolq': 'rol', 'rorq': 'ror', 'inq': 'inc', 'deq': 'dec', 'asrq': 'asr'}
for q in QBASE: OPS.setdefault(q, {})
SIZE.update({'imm16': 3, 'rel16': 3, 'indz': 2, 'spy': 2})

class Asm45(base.Asm):
    def instruction(self, path, no, mn, op):
        o = op.strip()
        if mn in QBASE: # the Q forms: $42 $42, then the A form
            b = QBASE[mn]
            if o == '' or o.lower() == 'q': return self.emit([0x42, 0x42, OPS[b]['acc']]) if 'acc' in OPS[b] else self.bad(mn, op)
            start = len(self.out)
            self.emit([0x42, 0x42])
            return self.instruction(path, no, b, op)
        modes = OPS[mn]
        if 'rel16' in modes and o and not o.startswith('#'):
            target = self.value(o, self.final)
            off = target - (self.pc + 2)   # from the instruction's last byte
            return self.emit([modes['rel16'], off & 0xFF, (off >> 8) & 0xFF])
        if o.startswith('#') and 'imm16' in modes:
            v = self.value(o[1:], self.final); return self.emit([modes['imm16'], v & 0xFF, (v >> 8) & 0xFF])
        m = re.match(r'^\((.+)\),\s*[zZ]$', o)
        if m: return self.emit([modes['indz'], self.value(m.group(1), self.final) & 0xFF]) if 'indz' in modes else self.bad(mn, o)
        m = re.match(r'^\[(.+)\],\s*[zZ]$', o)
        if m: return self.emit([0xEA, modes['indz'], self.value(m.group(1), self.final) & 0xFF]) if 'indz' in modes else self.bad(mn, o)
        m = re.match(r'^\((.+),\s*[sS][pP]\),\s*[yY]$', o)
        if m: return self.emit([modes['spy'], self.value(m.group(1), self.final) & 0xFF]) if 'spy' in modes else self.bad(mn, o)
        return super().instruction(path, no, mn, op)

def main():
    base.Asm = Asm45
    sys.argv[0] = 'asm45'
    base.main()

if __name__ == '__main__':
    main()
