#!/bin/bash
# Claude 12-11: build the daily board.toml with ONE new text_fixups entry (shouldBoot -> 0 in libTelephonyCapabilities, subcache .19). Writes a copy; no commit here.
cd ~/ci/work/UniXNU-fuxi || exit 1
git fetch -q origin ios27-daily-1210 2>/dev/null
git show FETCH_HEAD:board.toml > ~/ci/probe/board-daily-orig.toml 2>/dev/null || { echo "no board.toml on branch"; exit 1; }
python3 - <<'PY'
import re
src = open('/Users/user/ci/probe/board-daily-orig.toml').read()
entry = ('  # Claude 12-11 (route A, hakios-m0 doc 1.4): capabilities::abs::shouldBoot() in libTelephonyCapabilities (24A446 VA 0x1cd3b23f0,\n'
         '  # file offset 0x4fb23f0 in subcache .19) returns 0 (mov w0,#0; ret), so BootModule::boot_sync takes Apple\'s "Faking bootup" path.\n'
         '  "dyld_shared_cache_arm64e.19,4fb23f0,28f60cf008211f91,00008052c0035fd6",\n')
i = src.find('text_fixups = [')
if i < 0: raise SystemExit('no text_fixups block')
j = src.find('\n]', i)
if j < 0: raise SystemExit('no closing bracket')
out = src[:j+1] + entry + src[j+1:]
open('/Users/user/ci/probe/board-daily-new.toml', 'w').write(out)
print('entries before:', src[i:j].count('\n  "'), ' after:', out[i:out.find('\n]', i)].count('\n  "'))
PY
diff ~/ci/probe/board-daily-orig.toml ~/ci/probe/board-daily-new.toml
