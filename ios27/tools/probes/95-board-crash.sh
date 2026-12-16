#!/bin/bash
# Claude 12-11: add ONE text_fixups entry on the branch board: skip Baseband Crash Recovery registration (BootModule::boot_sync block, subcache .71 offset 0x735868c, cbz x8 -> b). Copy only.
cd ~/ci/work/UniXNU-fuxi || exit 1
git fetch -q origin ios27-daily-1210 2>/dev/null
git show FETCH_HEAD:board.toml > ~/ci/probe/board-daily-orig3.toml || exit 1
python3 - <<'PY'
src = open('/Users/user/ci/probe/board-daily-orig3.toml').read()
if 'dyld_shared_cache_arm64e.71,735868c' in src: raise SystemExit('already present')
entry = ('  # Claude 12-11 (test only): BootModule::boot_sync block registers "Baseband Crash Recovery" detection only when [x21+0x28] is set\n'
         '  # (cbz x8 at VA 0x2bf75868c, subcache .71 file offset 0x735868c). Making it an unconditional b +0x13c skips the registration, so\n'
         '  # a crash-recovery HardReset cannot fire right after Booted (cc7: "** baseband crash detected" 4 ms after Booted).\n'
         '  "dyld_shared_cache_arm64e.71,735868c,e80900b4,4f000014",\n')
i = src.find('text_fixups = ['); j = src.find('\n]', i)
if i < 0 or j < 0: raise SystemExit('no text_fixups block')
out = src[:j+1] + entry + src[j+1:]
open('/Users/user/ci/probe/board-daily-new3.toml','w').write(out)
print('entries:', out[i:out.find('\n]', i)].count('\n  "'))
PY
diff ~/ci/probe/board-daily-orig3.toml ~/ci/probe/board-daily-new3.toml
