# shot2png.py without Pillow (pure zlib PNG): shot2png_nopil.py in.raw out.png [more in.raw out.png ...]
import sys, zlib, struct

def convert(src, dst):
    b = open(src, 'rb').read()
    rows = []
    for y in range(200):
        scb = b[0x7D00 + y]; pal = (scb & 15) * 32 + 0x7E00
        cols = []
        for i in range(16):
            c = b[pal + i * 2] | b[pal + i * 2 + 1] << 8
            cols.append(bytes(((c >> 8 & 15) * 17, (c >> 4 & 15) * 17, (c & 15) * 17)))
        line = bytearray()
        for xb in range(160):
            v = b[y * 160 + xb]
            if scb & 0x80:
                for k in range(4):
                    line += cols[[8, 12, 0, 4][k] + ((v >> (6 - 2 * k)) & 3)]
            else:
                for p in (v >> 4, v & 15):
                    line += cols[p] * 2
        rows.append(bytes(line)); rows.append(bytes(line))
    raw = b''.join(b'\x00' + r for r in rows)
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xFFFFFFFF)
    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 640, 400, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 6)) + chunk(b'IEND', b'')
    open(dst, 'wb').write(png)

a = sys.argv[1:]
for i in range(0, len(a), 2): convert(a[i], a[i + 1])
