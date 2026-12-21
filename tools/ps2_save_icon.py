# The PS2's save icon (b856, the user's own idea): a smiling boy in swim trunks, hands on his waist, standing on the sand - turning
# and swaying in the console's memory card browser. Makes Player/src/ps2_save_icon.c (the .ico and the icon.sys as bytes) and, with
# a name after it, preview pictures.   python tools/ps2_save_icon.py [preview.png]
# The format: "PS2 Icon Format v0.5" (Martin Akesson, 2003) and ico2gltf's ps2ico.ksy. All of it made here: no picture or model used.
import math, struct, sys, os

SHAPES = 4
# ---- the texture: 128 x 128, A1B5G5R5. Flat squares of colour, and the face.
SKIN, HAIR, TRUNK, STRIPE, WHITE, SAND, LIP, DARK = range(8)
COL = {SKIN: (246, 190, 142), HAIR: (120, 70, 28), TRUNK: (28, 96, 214), STRIPE: (255, 214, 48), WHITE: (255, 255, 255), SAND: (238, 208, 138), LIP: (196, 60, 60), DARK: (48, 32, 24)}
tex = [[COL[SKIN]] * 128 for _ in range(128)]
for k in range(8):  # the top strip: 8 squares of 16
    for y in range(16):
        for x in range(16): tex[y][k * 16 + x] = COL[k]
FX, FY, FW, FH = 0, 32, 96, 96  # the face: the whole front of the head
def dot(cx, cy, rx, ry, c, f=lambda dx, dy: True):
    for y in range(max(0, int(cy - ry) - 1), min(FH, int(cy + ry) + 2)):
        for x in range(max(0, int(cx - rx) - 1), min(FW, int(cx + rx) + 2)):
            dx, dy = (x + .5 - cx) / rx, (y + .5 - cy) / ry
            if dx * dx + dy * dy <= 1 and f(dx, dy): tex[FY + y][FX + x] = c
for s in (-1, 1):
    dot(48 + s * 17, 45, 8, 10, COL[WHITE]); dot(48 + s * 16, 47, 5, 7, (44, 110, 60)); dot(48 + s * 16, 47, 3, 4.5, COL[DARK]); dot(48 + s * 16 - 2, 44, 1.6, 1.8, COL[WHITE])
    dot(48 + s * 17, 33, 10, 5, COL[HAIR], lambda dx, dy: dy < 0 and dx * dx + (dy + .0) ** 2 > .42)      # eyebrows
    dot(48 + s * 28, 60, 7, 5, (250, 158, 124))                                                          # rosy cheeks
dot(48, 56, 4, 3, (226, 158, 112))                                                                        # the nose
dot(48, 62, 19, 16, COL[LIP], lambda dx, dy: dy > .05)                                                    # the big smile...
dot(48, 62, 16, 8, COL[WHITE], lambda dx, dy: dy > .12)                                                   # ...its teeth
def uv(k): return ((k * 16 + 8) / 128, 8 / 128)

# ---- the body: triangles, each corner with its place in every shape (the sway), its normal, its colour's place in the texture
tris = []
def sway(p, part):  # x right, y up, z towards the viewer; 4 shapes: still, left, still (a breath taller), right
    out = []
    for s in range(SHAPES):
        x, y, z = p
        side = (0, 1, 0, -1)[s]; breath = (0, .03, .06, .03)[s]
        bend = side * .10 * max(0.0, y - 1.6)               # from the waist up he leans
        if y > 1.6: y += breath * (y - 1.6) / 2.4
        if part == 'head':
            a = side * .16; cx, cy = 0, 3.15; X, Y = x - cx, y - cy   # and tips his head the other way
            x, y = cx + X * math.cos(a) + Y * math.sin(a), cy - X * math.sin(a) + Y * math.cos(a)
        out.append((x + bend, y, z))
    return out
def corner(p, n, t, part): return (sway(p, part), n, t)
def mesh(pt, nu, nv, colour, part, wrap=True):
    g = [[pt(i / nu, j / nv) for i in range(nu + 1)] for j in range(nv + 1)]
    for j in range(nv):
        for i in range(nu):
            q = [g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]]
            for a, b, c in ((0, 1, 2), (0, 2, 3)):
                P = [q[a], q[b], q[c]]
                u = [P[1][0][k] - P[0][0][k] for k in range(3)]; v = [P[2][0][k] - P[0][0][k] for k in range(3)]
                area = math.sqrt((u[1] * v[2] - u[2] * v[1]) ** 2 + (u[2] * v[0] - u[0] * v[2]) ** 2 + (u[0] * v[1] - u[1] * v[0]) ** 2)
                if area > 1e-5: tris.append([corner(p, n, colour(p, n, uu, vv) if callable(colour) else uv(colour), part) for p, n, uu, vv in P])
def unit(n): l = math.sqrt(sum(k * k for k in n)) or 1; return tuple(k / l for k in n)
def ball(c, r, colour, part='', nu=8, nv=6, v0=0.0, v1=1.0):
    def pt(u, v):
        th, ph = 2 * math.pi * u, math.pi * (v0 + (v1 - v0) * v)
        d = (math.sin(ph) * math.sin(th), math.cos(ph), math.sin(ph) * math.cos(th))
        return (tuple(c[k] + r[k] * d[k] for k in range(3)), unit(tuple(d[k] / r[k] for k in range(3))), u, v)
    mesh(pt, nu, nv, colour, part)
def limb(a, b, ra, rb, colour, part='', nu=6, nv=1, flat=1.0):  # a tapered tube from a to b
    d = unit(tuple(b[k] - a[k] for k in range(3))); s = unit((d[1], -d[0], 0)) if abs(d[2]) < .9 else (1, 0, 0)
    t = (d[1] * s[2] - d[2] * s[1], d[2] * s[0] - d[0] * s[2], d[0] * s[1] - d[1] * s[0])
    def pt(u, v):
        an = 2 * math.pi * u; n = tuple(s[k] * math.cos(an) + t[k] * math.sin(an) * flat for k in range(3)); r = ra + (rb - ra) * v
        return (tuple(a[k] + (b[k] - a[k]) * v + n[k] * r for k in range(3)), unit(n), u, v)
    mesh(pt, nu, nv, colour, part)

def face(p, n, u, v):  # the front half of the head wears the face
    x, y = (p[0] / .80 + 1) / 2, (1 - (p[1] - 3.95) / .88) / 2
    if n[2] < -.05: return uv(SKIN)
    return ((FX + 1 + max(0, min(1, x)) * (FW - 2)) / 128, (FY + 1 + max(0, min(1, y)) * (FH - 2)) / 128)
ball((0, .04, 0), (1.55, .16, 1.25), SAND, nu=12, nv=4, v1=.5)                                # the sand he stands on
for s in (-1, 1):
    limb((s * .36, 1.62, 0), (s * .42, .95, .03), .29, .22, SKIN); limb((s * .42, .95, .03), (s * .44, .26, 0), .22, .15, SKIN)
    limb((s * .30, 1.72, 0), (s * .42, 1.02, .02), .40, .37, TRUNK, nu=8)                     # the trunks' legs
    limb((s * .42, 1.10, .02), (s * .425, 1.00, .02), .385, .385, STRIPE, nu=8)               # and their yellow hem
    ball((s * .46, .20, .12), (.19, .13, .32), SKIN, nu=6, nv=4)                              # feet
    # arms: out to the elbow, back in to the waist - hands on his hips
    limb((s * .62, 2.78, 0), (s * 1.22, 2.24, -.06), .17, .145, SKIN); limb((s * 1.22, 2.24, -.06), (s * .66, 1.86, .16), .145, .12, SKIN)
    ball((s * 1.22, 2.24, -.06), (.15, .15, .15), SKIN, nu=6, nv=4); ball((s * .63, 1.86, .18), (.17, .13, .15), SKIN, nu=6, nv=4)
    ball((s * .62, 2.78, 0), (.21, .20, .20), SKIN, nu=6, nv=4)
    ball((s * .80, 3.92, 0), (.12, .20, .13), SKIN, 'head', nu=5, nv=4)                       # ears
def chest(u, v):
    an = 2 * math.pi * u; y = 1.70 + 1.24 * v; w = .56 + .10 * math.sin(v * math.pi * .9); w *= 1 if v < .8 else 1 - (v - .8) * 1.5
    return ((w * math.sin(an), y, w * .66 * math.cos(an)), unit((math.sin(an), .1, math.cos(an) / .66)), u, v)
mesh(chest, 10, 5, SKIN, '')
limb((0, 1.46, 0), (0, 1.88, 0), .60, .60, TRUNK, nu=10, flat=.70); limb((0, 1.84, 0), (0, 1.92, 0), .615, .615, WHITE, nu=10, flat=.70)  # the trunks, their white band
ball((0, 2.94, 0), (.40, .16, .30), SKIN, nu=8, nv=4)
limb((0, 2.95, 0), (0, 3.25, 0), .20, .20, SKIN, nu=6)                                        # the neck
ball((0, 3.95, 0), (.80, .88, .76), face, 'head', nu=14, nv=10)
ball((0, 4.10, -.10), (.88, .86, .80), HAIR, 'head', nu=12, nv=4, v1=.42)                     # his hair, and a tuft
for x, z, h in ((-.30, .52, .30), (0, .60, .34), (.30, .52, .28)): limb((x, 4.66, z * .75), (x * 1.25 + .06, 4.66 - h * .55, z * 1.28), .20, .03, HAIR, 'head', nu=4)
limb((.05, 4.86, -.1), (.22, 5.20, -.05), .14, .02, HAIR, 'head', nu=4)

# ---- the files
def f16(v): return max(-32768, min(32767, int(round(v * 4096))))
SCALE = .92
def icon():
    out = bytearray(struct.pack('<IIIII', 0x00010000, SHAPES, 0x0F, 0x3F800000, len(tris) * 3))
    for t in tris:
        for places, n, (u, v) in t:
            for x, y, z in places: out += struct.pack('<hhhH', f16(x * SCALE), f16(-y * SCALE), f16(-z * SCALE), 1024)   # (the console: y down, z away)
            out += struct.pack('<hhhH', f16(n[0]), f16(-n[1]), f16(-n[2]), 1024) + struct.pack('<hhBBBB', f16(u), f16(v), 128, 128, 128, 128)
    L = 120.0; q = L / 4
    keys = [[(0, 1), (q, 0), (3 * q, 0), (L, 1)], [(0, 0), (q, 1), (2 * q, 0), (L, 0)], [(0, 0), (q, 0), (2 * q, 1), (3 * q, 0), (L, 0)], [(0, 0), (2 * q, 0), (3 * q, 1), (L, 0)]]
    out += struct.pack('<IIfII', 1, int(L), 1.0, 0, SHAPES)
    for s, ks in enumerate(keys):
        out += struct.pack('<II', s, len(ks))
        for k in ks: out += struct.pack('<ff', *k)
    px = [(r >> 3) | (g >> 3) << 5 | (b >> 3) << 10 | 0x8000 for row in tex for r, g, b in row]
    rle, i = [], 0
    while i < len(px):
        n = 1
        while i + n < len(px) and px[i + n] == px[i] and n < 0xFE00: n += 1
        if n >= 3: rle += [n, px[i]]; i += n; continue
        j = i
        while j < len(px) and j - i < 200 and not (j + 2 < len(px) and px[j] == px[j + 1] == px[j + 2]): j += 1
        rle += [0x10000 - (j - i)] + px[i:j]; i = j
    out += struct.pack('<I', len(rle) * 2) + struct.pack('<%dH' % len(rle), *rle)
    return bytes(out)
def iconsys():
    line1, line2 = 'Sandcastle RPG', 'Saved games'
    wide = lambda t: ''.join(chr(0xFF01 + ord(c) - 0x21) if '!' <= c <= '~' else '\u3000' for c in t).encode('shift_jis')
    title = wide(line1) + wide(line2); assert len(title) <= 66
    b = b'PS2D' + struct.pack('<HHII', 0, len(wide(line1)), 0, 0x60)
    for c in ((60, 130, 220), (60, 130, 220), (238, 208, 138), (238, 208, 138)): b += struct.pack('<4I', c[0] // 2, c[1] // 2, c[2] // 2, 0)   # sky above, sand below
    for d in ((.5, .5, .5), (0, -.4, -.1), (-.5, -.5, .5)): b += struct.pack('<4f', *d, 0)
    for c in ((.48, .48, .44), (.50, .48, .44), (.20, .20, .24)): b += struct.pack('<4f', *c, 0)
    b += struct.pack('<4f', .50, .50, .50, 0) + title.ljust(68, b'\0')
    for _ in range(3): b += b'boy.ico'.ljust(64, b'\0')
    b = b.ljust(964, b'\0'); assert len(b) == 964
    return b

def preview(path):
    import numpy as np, zlib
    W, H = 300, 380; shots = [(25, 0), (-35, 1), (90, 2), (180, 3)]; im = np.zeros((H, W * len(shots), 3)); T = np.array(tex, float)
    for y in range(H): im[y, :] = np.array((60, 130, 220)) * (1 - y / H) + np.array((238, 208, 138)) * (y / H)
    L = np.array(unit((.4, .6, .8)))
    for si, (deg, sh) in enumerate(shots):
        a = math.radians(deg); R = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]]); Z = np.full((H, W), -1e9)
        for t in tris:
            P = np.array([R @ np.array(c[0][sh]) for c in t]); N = np.array([R @ np.array(c[1]) for c in t]); U = np.array([c[2] for c in t])
            X, Y = P[:, 0] * 64 + W / 2, H - 24 - P[:, 1] * 64
            d = (X[1] - X[0]) * (Y[2] - Y[0]) - (X[2] - X[0]) * (Y[1] - Y[0])
            if abs(d) < 1e-9: continue
            x0, x1, y0, y1 = max(0, int(X.min())), min(W - 1, int(X.max()) + 1), max(0, int(Y.min())), min(H - 1, int(Y.max()) + 1)
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5)
            b = ((gx - X[0]) * (Y[2] - Y[0]) - (X[2] - X[0]) * (gy - Y[0])) / d; c = ((X[1] - X[0]) * (gy - Y[0]) - (gx - X[0]) * (Y[1] - Y[0])) / d; a0 = 1 - b - c
            z = a0 * P[0, 2] + b * P[1, 2] + c * P[2, 2]; ok = (a0 >= 0) & (b >= 0) & (c >= 0) & (z > Z[y0:y1 + 1, x0:x1 + 1])
            if not ok.any(): continue
            Z[y0:y1 + 1, x0:x1 + 1][ok] = z[ok]
            uu = np.clip(((a0 * U[0, 0] + b * U[1, 0] + c * U[2, 0]) * 128).astype(int), 0, 127); vv = np.clip(((a0 * U[0, 1] + b * U[1, 1] + c * U[2, 1]) * 128).astype(int), 0, 127)
            n = a0[..., None] * N[0] + b[..., None] * N[1] + c[..., None] * N[2]; li = .55 + .55 * np.clip(n @ L, 0, 1)
            im[y0:y1 + 1, si * W + x0:si * W + x1 + 1][ok] = np.clip(T[vv, uu] * li[..., None], 0, 255)[ok]
    raw = b''.join(b'\0' + im[y].astype(np.uint8).tobytes() for y in range(H)); ch = lambda t, x: struct.pack('>I', len(x)) + t + x + struct.pack('>I', zlib.crc32(t + x) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', im.shape[1], H, 8, 2, 0, 0, 0)) + ch(b'IDAT', zlib.compress(raw)) + ch(b'IEND', b''))

if __name__ == '__main__':
    ico, sysf = icon(), iconsys()
    print('%d triangles; boy.ico %d bytes, icon.sys %d bytes' % (len(tris), len(ico), len(sysf)))
    if len(sys.argv) > 1: preview(sys.argv[1])
    if len(sys.argv) > 2: open(sys.argv[2], 'wb').write(ico)
    if len(sys.argv) <= 2:
        out = ['/* The save icon in the PS2\'s memory card browser (made by tools/ps2_save_icon.py - change it there): boy.ico, icon.sys */']
        for name, d in (('ps2_icon_boy', ico), ('ps2_icon_sys', sysf)):
            out.append('const unsigned int %s_size = %d;\nconst unsigned char %s[%d] __attribute__((aligned(64))) = {' % (name, len(d), name, len(d)))
            out += [','.join(map(str, d[i:i + 32])) + ',' for i in range(0, len(d), 32)] + ['};']
        if len(sys.argv) == 1: open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Player', 'src', 'ps2_save_icon.c'), 'w', newline='\n').write('\n'.join(out) + '\n')
