# Pull every file off a ProDOS .2mg / .po (read-only) into a folder: prodos_extract.py disk out
import os, sys
disk, out = sys.argv[1], sys.argv[2]
b = open(disk, 'rb').read()
if b[:4] == b'2IMG':
    off = int.from_bytes(b[0x18:0x1C], 'little'); ln = int.from_bytes(b[0x1C:0x20], 'little'); b = b[off:off + ln]
blk = lambda n: b[n * 512:(n + 1) * 512]
def data(st, key, eof):
    if st == 1: d = blk(key)
    elif st == 2:
        ix = blk(key); d = b''.join(blk(ix[i] | ix[256 + i] << 8) for i in range(256))
    elif st == 3:
        mi = blk(key); d = b''
        for j in range(128):
            p = mi[j] | mi[256 + j] << 8
            if p == 0: d += bytes(512 * 256); continue
            ix = blk(p); d += b''.join(blk(ix[i] | ix[256 + i] << 8) if (ix[i] | ix[256 + i] << 8) else bytes(512) for i in range(256))
    else: return None
    return d[:eof]
def walk(key, path):
    n = key; first = True
    while n:
        bl = blk(n)
        for e in range(13):
            if first and e == 0: continue
            ent = bl[4 + e * 39:4 + (e + 1) * 39]
            st = ent[0] >> 4; nl = ent[0] & 15
            if st == 0: continue
            name = ent[1:1 + nl].decode('ascii'); kp = ent[17] | ent[18] << 8; eof = ent[21] | ent[22] << 8 | ent[23] << 16
            full = os.path.join(path, name)
            if st == 0xD: os.makedirs(full, exist_ok=True); walk(kp, full)
            elif st == 5:
                ext = blk(kp); dst = ext[0]; dk = ext[1] | ext[2] << 8; de = ext[5] | ext[6] << 8 | ext[7] << 16
                open(full, 'wb').write(data(dst, dk, de)); print(full, de, '(data fork)')
            else:
                d = data(st, kp, eof)
                if d is not None: open(full, 'wb').write(d); print(full, eof, 'type %02X' % ent[16])
        first = False
        n = bl[2] | bl[3] << 8
os.makedirs(out, exist_ok=True)
walk(2, out)
