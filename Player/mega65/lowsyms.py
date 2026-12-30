#!/usr/bin/env python3
# b1108: the addresses of what lives at $1200 (overlay 58: m65talk.s, m65expr.s) for the core - from _ov58.sym, else $1200.
# Prints "changed" when lowsyms.s is new (the build goes round again).
import os, re, sys
here = os.path.dirname(os.path.abspath(__file__))
names = []; consts = []
for f in ('m65talk.s', 'm65expr.s'):
    t = open(os.path.join(here, f), encoding='utf8').read()
    names += re.findall(r'^([A-Za-z_][A-Za-z0-9_]*)\s*:', t, re.M)
    consts += [ln.split(';')[0].rstrip() for ln in re.findall(r'^[A-Za-z_][A-Za-z0-9_]*\s*=.*$', t, re.M)]
syms = {}
p = os.path.join(here, '_ov58.sym')
if os.path.exists(p) and '--fresh' not in sys.argv:
    for ln in open(p):
        a, n = ln.split()
        syms[n] = int(a, 16)
text = ''.join(c + '\n' for c in consts) + ''.join(f'{n} = ${syms.get(n, 0x1200):X}\n' for n in names)
out = os.path.join(here, 'lowsyms.s')
old = open(out).read() if os.path.exists(out) else ''
if old != text:
    open(out, 'w').write(text); print('changed')
