# Replace a file in a ProDOS .2mg / .po in place (same blocks: the new file must fit in the blocks the old one has):
# prodos_replace.py disk NAME newfile
import sys
disk, name, src = sys.argv[1], sys.argv[2].upper(), sys.argv[3]
raw = bytearray(open(disk, 'rb').read())
off = 0
if raw[:4] == b'2IMG': off = int.from_bytes(raw[0x18:0x1C], 'little')
new = open(src, 'rb').read()
def blk(n): return raw[off + n * 512: off + (n + 1) * 512]
def put(n, d): raw[off + n * 512: off + n * 512 + len(d)] = d
def blocks(st, key):
    if st == 1: return [key]
    if st == 2:
        ix = blk(key); return [ix[i] | ix[256 + i] << 8 for i in range(256) if ix[i] | ix[256 + i] << 8]
    if st == 3:
        mi = blk(key); out = []
        for j in range(128):
            p = mi[j] | mi[256 + j] << 8
            if p: ix = blk(p); out += [ix[i] | ix[256 + i] << 8 for i in range(256) if ix[i] | ix[256 + i] << 8]
        return out
    raise SystemExit('storage type %d not handled' % st)
n = 2; first = True; done = False
while n and not done:
    bl = blk(n)
    for e in range(13):
        if first and e == 0: continue
        at = 4 + e * 39; ent = bl[at:at + 39]
        st = ent[0] >> 4; nl = ent[0] & 15
        if st == 0 or ent[1:1 + nl].decode('ascii') != name: continue
        key = ent[17] | ent[18] << 8; bs = blocks(st, key)
        if len(new) > len(bs) * 512: raise SystemExit('does not fit: %d > %d' % (len(new), len(bs) * 512))
        for i, b in enumerate(bs): put(b, new[i * 512:(i + 1) * 512].ljust(512, b'\0'))
        eof = len(new)
        raw[off + n * 512 + at + 21: off + n * 512 + at + 24] = bytes([eof & 255, eof >> 8 & 255, eof >> 16])
        done = True; break
    first = False; n = bl[2] | bl[3] << 8
if not done: raise SystemExit('not found')
open(disk, 'wb').write(raw)
print('replaced', name, len(new))
