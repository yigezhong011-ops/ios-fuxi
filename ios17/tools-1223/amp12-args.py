#!/usr/bin/env python3
"""amp12-args.py WS：haptics 的位 2（值 4）= 手电筒，省 8 个字符的启动参数；haptics=2 和 torch=1 的旧写法不变。"""
import pathlib, sys
W = pathlib.Path(sys.argv[1]) / 'device/package'
def ed(f, a, b):
    p = W / f; s = p.read_text(); assert s.count(a) == 1, (f, s.count(a)); p.write_text(s.replace(a, b)); print('改', f)
ed('FuxiHaptics.cpp', '    if (mode <= 0 && gTorchMode <= 0) {', '    if (mode > 0) {if (mode & 4) gTorchMode = 1; mode &= 3;}   /* haptics=6: haptics 2 + torch, the argument string is full */\n    if (mode <= 0 && gTorchMode <= 0) {')
ed('ShengAudioService.cpp', '    if (haptics <= 0) return;', '    if (haptics <= 0 || !(haptics & 3)) return;   // 4 alone is the torch')
