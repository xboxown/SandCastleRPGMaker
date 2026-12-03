# Where the time went in a KEGS PC log (logon / logsave): each instruction's time (the next line's dcycles - its own),
# added up by the game's routine (Player/iigs/main.lst: bank $0B code, $0D second code), or "ROM/tools <bank>" - toolbox time is
# also added to the game routine that called it (the last game routine before it). Each redraw (DrawView to the view copied,
# DrawView.nb) on its own: how long, and its routines.
# python3 timeprof.py ~/kegshl/run/logpc_out [code bank hex, default 0b] [code2 bank, default 0d]
import sys, re, bisect, collections
log = sys.argv[1]
cb = int(sys.argv[2], 16) if len(sys.argv) > 2 else 0x0B
c2 = int(sys.argv[3], 16) if len(sys.argv) > 3 else 0x0D
labs = {'R': [], 'S': []}
local = {}
for line in open('/mnt/h/SandcastleRpgMaker/Player/iigs/main.lst'):
    p = line.split()
    if len(p) == 3 and p[1] in labs:
        if '.' not in p[2]: labs[p[1]].append((int(p[0], 16), p[2]))
        else: local[p[2]] = int(p[0], 16)
for k in labs: labs[k].sort()
keys = {k: [a for a, _ in v] for k, v in labs.items()}
def name(bank, off):
    k = 'R' if bank == cb else 'S' if bank == c2 else None
    if k is None: return None
    i = bisect.bisect_right(keys[k], off) - 1
    return labs[k][i][1] if i >= 0 else '?'
pat = re.compile(r'\] .* (\d+\.\d+) ([0-9a-f]{2})/([0-9a-f]{4}):')
own = collections.Counter(); incl = collections.Counter(); prev = None; last_game = 'start'
dv = [r for r in labs['R'] if r[1] == 'DrawView'][0][0]
done = local.get('DrawView.nb')
views = []; cur = None
tm = local.get('TryMove.free'); steps = []
total = 0.0
for line in open(log, errors='replace'):
    m = pat.search(line)
    if not m: continue
    t = float(m.group(1)); bank = int(m.group(2), 16); off = int(m.group(3), 16)
    if prev is not None:
        dt = t - prev[0]
        if 0 <= dt < 5000:
            own[prev[1]] += dt; incl[prev[2]] += dt; total += dt
            if cur is not None: cur[1][prev[1]] += dt
    n = name(bank, off)
    if n: last_game = n
    if bank == cb and off == dv: cur = [t, collections.Counter()]
    if bank == cb and off == tm: steps.append(t)
    if bank == cb and off == done and cur is not None:
        views.append((t - cur[0], cur[1])); cur = None
    prev = (t, n or 'ROM/tools %02X' % bank, last_game)
print('total %.0f dcycles (%.1f ms)' % (total, total / 1023))
print('steps (TryMove.free: moved) ms apart:', [round((b - a) / 1023, 1) for a, b in zip(steps, steps[1:])])
for d, c in views:
    print('redraw %.1f ms:' % (d / 1023), ', '.join('%s %.1f' % (n, v / 1023) for n, v in c.most_common(int(__import__('os').environ.get('TOPN','9')))))
print('--- own time')
for n, v in own.most_common(25): print('%9.0f %5.1f%% %s' % (v, 100 * v / total, n))
