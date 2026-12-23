#!/usr/bin/env python3
"""mgcam.py：列出 iOS 17.7 libMobileGestalt 从 /product/camera、/product/haptics 读的所有字段哈希，并用候选名还原。只读。"""
import base64, hashlib, itertools
src = open('/mnt/e/DSH-Fuxi/dump/wsl/mgnode.py').read().split("print('样例'")[0]; exec(compile(src, 'm', 'exec'))
a0, z0 = 0x1a1e85000, 0x1a1ef0000; W = struct.unpack(f'<{(z0-a0)//4}I', rd(a0, z0 - a0)); P = {}; last = {}; out = {}
h = lambda n: base64.b64encode(hashlib.md5(('MGCopyAnswer' + n).encode()).digest()).decode()[:22]
for i, w in enumerate(W):
    pc = a0 + 4 * i
    if w & 0x9f000000 == 0x90000000:
        im = ((w >> 5) & 0x7ffff) << 2 | (w >> 29) & 3; im -= (im >> 20) << 21; P[w & 31] = ((pc >> 12) + im << 12, i)
    elif w & 0xffc00000 == 0x91000000:
        q = P.get((w >> 5) & 31)
        if q and i - q[1] < 6: last[w & 31] = (q[0] + ((w >> 10) & 0xfff), i)
    elif w & 0xffffffe0 & 0xffe0001f == 0x52800002: last['c'] = ((w >> 5) & 0xffff, i)
    elif w >> 26 in (5, 37):
        if 0 in last and 1 in last and i - last[0][1] < 9 and i - last[1][1] < 9:
            s = st(last[0][0])
            if s.startswith('IODeviceTree:/product/cam') or s.startswith('IODeviceTree:/product/hap'):
                k = st(ptr(last[1][0] + 16)); c = chr(last['c'][0] & 127) if 'c' in last and i - last['c'][1] < 9 else '?'
                out[(s[21:], k, c)] = pc
A = 'flash torch rear front camera cam led true-tone supports has support capability level levels max min flashlight strobe mode modes type rear-flash still video dimming adjustable retina front-flash modules cool warm slow sync version 2 3 off on ui hdr'.split()
names = {'-'.join(x) for r in (1, 2, 3) for x in itertools.product(A, repeat=r)}
H = {h(n): n for n in names}
extra = 'auto-focus camera-ui-version front-max-video-fps-720p front-max-video-fps-1080p rear-max-video-fps-720p rear-max-video-fps-1080p rear-max-video-frame_rate video-cap video-stills front-auto-focus live-photo-capture panorama flash rear-burst front-burst rear-burst-image-duration front-burst-image-duration front-hdr rear-hdr front-hdr-on rear-hdr-on pano-cap rear-slowmo front-slowmo rear-auto-hdr rear-cam-telephoto-capability rear-facing-camera front-facing-camera'.split()
H.update({h(n): n for n in extra})
print('camera-flash 哈希', h('camera-flash'))
for (s, k, c), pc in sorted(out.items(), key=lambda x: x[0][2]): print(s, k, c, hex(pc), H.get(k, ''))
