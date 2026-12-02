# A headless-KEGS screen dump (bank $E1 $2000-$9FFF) as a PNG: each line by its SCB (palette, 320 / 640 mode). shot2png.py in.raw out.png
import sys
from PIL import Image
b = open(sys.argv[1], 'rb').read()
im = Image.new('RGB', (640, 400))
px = im.load()
for y in range(200):
    scb = b[0x7D00 + y]; pal = (scb & 15) * 32 + 0x7E00
    cols = []
    for i in range(16):
        c = b[pal + i * 2] | b[pal + i * 2 + 1] << 8
        cols.append(((c >> 8 & 15) * 17, (c >> 4 & 15) * 17, (c & 15) * 17))
    for xb in range(160):
        v = b[y * 160 + xb]
        if scb & 0x80:   # 640 mode: 4 pixels a byte, palette parts 8-11, 12-15, 0-3, 4-7
            for k in range(4):
                p = (v >> (6 - 2 * k)) & 3
                c = cols[[8, 12, 0, 4][k] + p]
                x = xb * 4 + k
                px[x, y * 2] = px[x, y * 2 + 1] = c
        else:
            for k, p in enumerate((v >> 4, v & 15)):
                x = (xb * 2 + k) * 2
                for dx in (0, 1):
                    px[x + dx, y * 2] = px[x + dx, y * 2 + 1] = cols[p]
im.save(sys.argv[2])
print('SCBs used', sorted(set(b[0x7D00:0x7DC8])))
