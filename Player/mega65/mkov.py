#!/usr/bin/env python3
# Sandcastle RPG Maker - the MEGA65 player's overlays (b920): each ovN.s assembled at $A000 with the core's symbols (u6.sym),
# at most 8 KB, padded and put one after another into overlays.bin (the editor puts it in the attic at $8020000).
import os, re, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)); out = sys.argv[1]
syms = {}
for ln in open(os.path.join(here, 'u6.sym')):
    a, n = ln.split()
    if '.' not in n: syms[n] = int(a, 16)
n = 0; blob = b''
while os.path.exists(os.path.join(here, f'ov{n}.s')):
    def src_of(name, seen):
        if name in seen: return ''
        seen.add(name)
        t = open(os.path.join(here, name), encoding='utf8').read()
        return t + ''.join(src_of(inc, seen) for inc in re.findall(r'^\s*\.include\s+"([^"]+)"', t, re.M))
    own = set(re.findall(r'^([A-Za-z_][A-Za-z0-9_]*)\s*[:=]', src_of(f'ov{n}.s', set()), re.M))
    with open(os.path.join(here, f'_ov{n}.s'), 'w', encoding='utf8') as f:
        org = re.search(r'^;@org (\$[0-9a-fA-F]+)', open(os.path.join(here, f'ov{n}.s'), encoding='utf8').read())
        f.write(f'* = {org.group(1) if org else "$a000"}\n')  # (b1070: overlay 58 is the music driver - it runs at $2400)
        for k, v in syms.items():
            if k not in own: f.write(f'{k} = ${v:X}\n')
        f.write(f'        .include "ov{n}.s"\n')
    binf = os.path.join(here, f'_ov{n}.bin')
    r = subprocess.run([sys.executable, os.path.join(here, 'farfix.py'), f'_ov{n}.s', '--raw', '-o', binf, '-s', f'_ov{n}.sym'], cwd=here)
    if r.returncode: sys.exit(1)
    b = open(binf, 'rb').read()
    if len(b) > 0x2000: sys.exit(f'ov{n}.s is {len(b)} bytes: more than 8 KB')
    blob += b + bytes(0x2000 - len(b)); n += 1
open(out, 'wb').write(blob)
print(f'overlays: {n} ({len(blob)} bytes)')
