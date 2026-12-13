import re, sys
label, path = sys.argv[1:3]
rows = []
for l in open(path):
    m = re.search(r'out="(x*)" idle=(\w+) err=(.*?) (?:last-gap-ms=(-?\d+) max-gap-ms=(-?\d+)|no-line)', l)
    rows.append((len(m[1]), m[2] == 'true', m[3], m[4] and int(m[4]), m[5] and int(m[5])))
bad = [r for r in rows if r[0] != 5]
good = [r for r in rows if r[0] == 5]
print(f'PROBE-SUMMARY {label}: runs={len(rows)} short={len(bad)} full={len(good)}')
print('  short: idle=true', sum(r[1] for r in bad), 'err non-nil', sum(r[2] != '<nil>' for r in bad),
      'by length', {n: sum(r[0] == n for r in bad) for n in range(5)})
g = sorted(r[3] for r in bad if r[3] is not None)
print('  short: ms from the last handled line to the next write: min', g[:5], 'max', g[-3:], 'under 200:', sum(x < 200 for x in g))
g = sorted(r[4] for r in good)
print('  full: largest such gap: max', g[-5:], 'at or over 200:', sum(x >= 200 for x in g), '; full but idle=true', sum(r[1] for r in good))
