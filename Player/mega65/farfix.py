# Turns every "branch too far" in a source into its 16-bit form (lbne...), assembling again until none is left.
import re, subprocess, sys
src = sys.argv[1]; args = sys.argv[2:]
for _ in range(200):
    r = subprocess.run([sys.executable, 'asm45.py', src] + args, capture_output=True, text=True)
    m = re.search(r'(\S+?):(\d+): branch too far', r.stdout + r.stderr)
    if not m: print((r.stdout + r.stderr).strip()); sys.exit(r.returncode)
    f, n = m.group(1), int(m.group(2))
    lines = open(f, encoding='utf8').read().split('\n')
    lines[n - 1] = re.sub(r'\b(b(pl|mi|vc|vs|cc|cs|ne|eq|ra))\b', r'l\1', lines[n - 1], count=1)
    open(f, 'w', encoding='utf8').write('\n'.join(lines))
print('farfix: still too far after 200 passes'); sys.exit(1)
