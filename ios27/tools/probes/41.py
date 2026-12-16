#!/usr/bin/env python3
# Local read-only probe, round 41 (Claude 2026-12-10 evening): libPCITransport pci::transport::kernel::probeVariant.
# 1) decode the 3 {char *service, variant} pairs at 0x2d180adc8 (map initializer_list, 16 B each)
# 2) disassemble isServicePresent (callee of 0x2c091b024) and probeVariant itself (incl. what .cold.1 is for)
# Text only.
import re, subprocess, os, struct
DSC = os.path.expanduser('~/ci/dsc/dyld_shared_cache_arm64e')
def run(*a): return subprocess.run(['ipsw', 'dsc', *a], capture_output=True, text=True).stdout
def dump(addr, size):
    b = bytearray()
    for l in run('dump', DSC, hex(addr), '--size', hex(size)).splitlines():
        m = re.match(r'^[0-9a-f]+:\s+((?:[0-9a-f]{2}\s+)+)', l)
        if m: b += bytes(int(x, 16) for x in m.group(1).split())
    return bytes(b[:size])
def fix(p):
    q = p & 0x7ffffffff
    return q + 0x180000000 if q < 0x180000000 else q
def cstr(a):
    return dump(a, 64).split(b'\0')[0].decode('ascii', 'replace')
raw = dump(0x2d180adc8, 48)
print('raw', raw.hex())
for i in range(3):
    p, v = struct.unpack('<QQ', raw[i*16:i*16+16])
    a = fix(p)
    print(f'pair {i}: ptr {p:#x} -> {a:#x} {cstr(a)!r} variant {v & 0xffffffff}')
def dis(addr, n):
    return run('disass', DSC, '--vaddr', hex(addr), '--count', str(n), '--demangle')
print('##### bl target at 0x2c091b024')
print(dis(0x2c091b024, 1))
m = re.search(r'bl\s+(?:0x)?([0-9a-f]+)', dis(0x2c091b024, 1))
# isServicePresent sits right before the block_invoke: 0x2c091b024 + 4*(-0x3c) = 0x2c091af14
print('##### isServicePresent region 0x2c091aeb0..')
for l in dis(0x2c091aeb0, 50).splitlines():
    print(l.strip()[:190])
print('##### probeVariant 0x2c091af84')
for l in dis(0x2c091af84, 14).splitlines():
    print(l.strip()[:190])
print('##### probeVariant.cold.1 0x2c092e3d4 (first lines)')
for l in dis(0x2c092e3c0, 12).splitlines():
    print(l.strip()[:190])
print('##### callers of probeVariant')
print(subprocess.run(['bash', '-c', f'ipsw dsc xref "{DSC}" 0x2c091af84 --image libPCITransport.dylib 2>&1 | head -30'], capture_output=True, text=True).stdout)
