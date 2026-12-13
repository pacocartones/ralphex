import collections, re, sys
label, path, lines = sys.argv[1], sys.argv[2], int(sys.argv[3])
rows = [re.search(r'len=(\d+) idle=(\w+) err=(.*?) kind=(\S+) silence-us=(-?\d+)', l).groups() for l in open(path)]
short = [r for r in rows if int(r[0]) != lines]
idle = [r for r in rows if r[1] == 'true']
print(f'PROBE-SUMMARY {label}: runs={len(rows)} short={len(short)} short-and-idle={sum(r[1] == "true" for r in short)} short-with-error={sum(r[2] != "<nil>" for r in short)} full-but-idle={len(idle) - sum(r[1] == "true" for r in short)}')
print('  idle runs by kind:', dict(collections.Counter(r[3] for r in idle)))
s = sorted(int(r[4]) for r in idle)
if s: print(f'  ms since the last reset when the timer expired (upper bound): min={s[0]/1000:.1f} median={s[len(s)//2]/1000:.1f} max={s[-1]/1000:.1f}; EARLY (<200ms, a lost reset): {sum(x < 200000 for x in s)} of {len(s)}')
