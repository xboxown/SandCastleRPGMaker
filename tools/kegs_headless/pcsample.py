# PC samples (the driver's "regs N": one line a frame) -> which game routine each was in (Player/iigs/main.lst: bank $0B the
# first code segment, $0D the second), counted. python pcsample.py LOG [code bank hex] [code2 bank hex]
import sys, re, bisect, collections
log = sys.argv[1]
cb = int(sys.argv[2], 16) if len(sys.argv) > 2 else 0x0B
c2 = int(sys.argv[3], 16) if len(sys.argv) > 3 else 0x0D
labs = {'R': [], 'S': []}
for line in open('/mnt/h/SandcastleRpgMaker/Player/iigs/main.lst'):
    p = line.split()
    if len(p) == 3 and p[1] in labs and '.' not in p[2]: labs[p[1]].append((int(p[0], 16), p[2]))
for k in labs: labs[k].sort()
keys = {k: [a for a, _ in v] for k, v in labs.items()}
c = collections.Counter(); n = 0
for line in open(log):
    m = re.match(r'pc ([0-9a-f]{2})([0-9a-f]{4})', line)
    if not m: continue
    n += 1
    bank, off = int(m.group(1), 16), int(m.group(2), 16)
    k = 'R' if bank == cb else 'S' if bank == c2 else None
    if k is None: c['ROM/tools %02x' % bank] += 1; continue
    i = bisect.bisect_right(keys[k], off) - 1
    c[labs[k][i][1] if i >= 0 else '?'] += 1
print(n, 'samples')
for name, k in c.most_common(25): print(f'{k:5} {100*k/n:5.1f}% {name}')
