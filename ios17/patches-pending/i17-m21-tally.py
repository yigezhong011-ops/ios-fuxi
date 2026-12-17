#!/usr/bin/env python3
"""i17-m21-tally.py ROOT... (研究会话 2026-12-17):
Expand native_adreno_method_stats from [20][4] to [22][4] and include Method 21
(SubmitManifestFlex, used by nm17k / NativeMetal v2) in Adreno740 Tally + CpuFreqProbe
frame-floor detection so `gov ... frame` is no longer stuck at 0/0.

Updates all 4 definitions/declarations consistently:
  - NativeAdrenoUserClient.cpp: [22][4], `method >= 22`, and native_adreno_submit_count (if present)
  - CpuFreqProbe.cpp: [22][4], sum [5][0] + [19][0] + [21][0], print m21 in gov row
  - BootLogStubs.c / BootLog.c: [22][4] (keeps weak symbol size consistent)
"""
import sys
from pathlib import Path


def replace_all(p: Path, reps):
    s = p.read_text()
    orig = s
    for old, new in reps:
        if old in s:
            s = s.replace(old, new)
    if s != orig:
        p.write_text(s)
        return True
    return False


def main():
    assert len(sys.argv) >= 2, "usage: i17-m21-tally.py ROOT..."
    seen = set()
    touched = []
    for r in sys.argv[1:]:
        root = Path(r)
        for p in sorted(root.rglob('NativeAdrenoUserClient.cpp')):
            rp = p.resolve()
            if rp in seen:
                continue
            seen.add(rp)
            if replace_all(p, [
                ('native_adreno_method_stats[20][4]', 'native_adreno_method_stats[22][4]'),
                ('if(method>=20)return;', 'if(method>=22)return;'),
                ('if (method >= 20) return;', 'if (method >= 22) return;'),
                (
                    'native_adreno_method_stats[NativeAdrenoMethodSubmit][0]+native_adreno_method_stats[NativeAdrenoMethodSubmitManifest][0];',
                    'native_adreno_method_stats[NativeAdrenoMethodSubmit][0]+native_adreno_method_stats[NativeAdrenoMethodSubmitManifest][0]+native_adreno_method_stats[21][0];',
                ),
            ]):
                touched.append(str(p))

        for p in sorted(root.rglob('CpuFreqProbe.cpp')):
            rp = p.resolve()
            if rp in seen:
                continue
            seen.add(rp)
            if replace_all(p, [
                ('native_adreno_method_stats[20][4]', 'native_adreno_method_stats[22][4]'),
                (
                    'native_adreno_method_stats[5][0] + native_adreno_method_stats[19][0]',
                    'native_adreno_method_stats[5][0] + native_adreno_method_stats[19][0] + native_adreno_method_stats[21][0]',
                ),
                (
                    'm5 %u m19 %u\\n"',
                    'm5 %u m19 %u m21 %u\\n"',
                ),
                (
                    '&native_adreno_method_stats ? native_adreno_method_stats[5][0] : 0, &native_adreno_method_stats ? native_adreno_method_stats[19][0] : 0);',
                    '&native_adreno_method_stats ? native_adreno_method_stats[5][0] : 0, &native_adreno_method_stats ? native_adreno_method_stats[19][0] : 0, &native_adreno_method_stats ? native_adreno_method_stats[21][0] : 0);',
                ),
            ]):
                touched.append(str(p))

        for name in ('BootLogStubs.c', 'BootLog.c'):
            for p in sorted(root.rglob(name)):
                rp = p.resolve()
                if rp in seen:
                    continue
                seen.add(rp)
                if replace_all(p, [
                    ('native_adreno_method_stats[20][4]', 'native_adreno_method_stats[22][4]'),
                ]):
                    touched.append(str(p))

    for t in touched:
        print('i17-m21-tally:', t)


if __name__ == '__main__':
    main()
