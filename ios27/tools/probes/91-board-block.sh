#!/bin/bash
# Claude 12-11: add ONE text_fixups entry on top of the branch board: shouldBlockResets -> 1 (subcache .19 offset 0x4fb2448). Writes a copy only.
cd ~/ci/work/UniXNU-fuxi || exit 1
git fetch -q origin ios27-daily-1210 2>/dev/null
git show FETCH_HEAD:board.toml > ~/ci/probe/board-daily-orig2.toml || exit 1
python3 - <<'PY'
src = open('/Users/user/ci/probe/board-daily-orig2.toml').read()
if 'dyld_shared_cache_arm64e.19,4fb2448' in src: raise SystemExit('already present')
entry = ('  # Claude 12-11 (Gemini 12:05 plan, step 1): capabilities::abs::shouldBlockResets() in libTelephonyCapabilities (24A446 VA 0x1cd3b2448,\n'
         '  # file offset 0x4fb2448 in subcache .19) returns 1 (mov w0,#1; ret), so kCarrierBundleChange and Crash Recovery resets are blocked (test only).\n'
         '  "dyld_shared_cache_arm64e.19,4fb2448,28f60cf008411f91,20008052c0035fd6",\n')
i = src.find('text_fixups = ['); j = src.find('\n]', i)
if i < 0 or j < 0: raise SystemExit('no text_fixups block')
out = src[:j+1] + entry + src[j+1:]
open('/Users/user/ci/probe/board-daily-new2.toml','w').write(out)
print('entries:', out[i:out.find('\n]', i)].count('\n  "'))
PY
diff ~/ci/probe/board-daily-orig2.toml ~/ci/probe/board-daily-new2.toml
