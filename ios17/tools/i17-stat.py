#!/usr/bin/env python3
"""i17-stat.py LOG...: what one iOS 17 serial log says: frames per 30 s window (gpu swapstat, cumulative counters), slow swaps, GPU faults,
process crashes, modem reopenings, data plane. The active windows are those with at least 150 finished frames."""
import re, sys
R = re.compile(r'(\d{9,}) gpu swapstat ok (\d+).*?unvalidated (\d+) direct (\d+) fence (\d+) present (\d+).*?done (\d+) slow (\d+) max (\d+) total (\d+)')
for f in sys.argv[1:]:
    t = open(f, errors='replace').read(); rows = [tuple(map(int, m.groups())) for m in R.finditer(t)]
    print('==', f.replace('\\', '/').split('/')[-1], len(t) >> 10, 'KiB', len(rows), 'swapstat rows')
    act = []
    for a, b in zip(rows, rows[1:]):
        s = (b[0] - a[0]) / 19.2e6; n = b[6] - a[6]
        if s <= 0 or n < 0: print('   counter restart'); continue
        if n >= 150: act.append((n / s, (b[9] - a[9]) / n, b[7] - a[7], b[3] - a[3], n))
        print(f'   +{s:5.1f} s {n:5d} frames {n/s:6.1f}/s  mean {(b[9]-a[9])/n if n else 0:7.0f} us slow {b[7]-a[7]} direct {b[3]-a[3]} fence {b[4]-a[4]}')
    for name, pat in (('GPU fault/hang', r'(?i)gpu (?:fault|hang|recover)|smmu fault|cp error'), ('panic', r'panic\(cpu|Debugger message: panic'), ('watchdog stall', r'stall watch: |no progress|stall for'),
                      ('process crash', r'(?i)corpse|EXC_(?:CRASH|BAD|GUARD)|exited due to (?:SIG|exc)'), ('NM-V2 lines', r'\[NM-V2'), ('modem fatal', r'fatal raised|fatal=1|fatal 1\b'),
                      ('ipa-data lines', r'ipa-data'), ('text-fixup CommCenter', r'text-fixup: CommCenter')):
        m = re.findall(pat, t); print(f'   {name}: {len(m)}')
    o = [int(x) for x in re.findall(r'qmux1: opens (\d+)', t)]; print('   modem channel opens:', o[-1] if o else 'none', '| registered lines', len(re.findall(r'the modem is registered', t)))
