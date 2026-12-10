#!/bin/bash
# Apple ID 会话：只读查看本地 CI 工作区里 Apple ID 栈的现状（Claude 2026-12-10）
cd ~/ci/work/UniXNU-fuxi || exit 1
echo "== HEAD"; git log --oneline -3
echo "== busy?"; pgrep -fl '03-build|package.sh|xcodebuild|clang' | head -5
echo "== series"; grep -n -i 'appleid\|vmm' patches/xnu/series
echo "== files"; ls -la package/ | grep -i -E 'appleid|fpengine|absinthe'; ls scripts | grep -i -E 'appleid|fpengine|fp-engines|absinthe'
echo "== refs in scripts/workflows"; grep -rn -i -E 'appleid|fpengine|absinthe|fp.engines' scripts .github/workflows board.toml configs 2>/dev/null | grep -v '^Binary' | cut -c1-220 | head -40
echo "== vmm-hide default list"; grep -rn -E 'vmm-hide|vmm_hide' patches/xnu/*.patch | cut -c1-200 | head -12
grep -rhn -E '"[A-Za-z]+(,[A-Za-z0-9_.-]+)+,?"' patches/xnu/fuxi-vmm-present-proc-filter.patch 2>/dev/null | head -5
echo "== inject patch targets"; grep -n -E 'akd|accountsd|Preferences|DYLD_INSERT|no-appleid' patches/xnu/fuxi-appleid-compat-inject.patch | head -20
echo "== upstream clones"; ls ~/ci/work; ls ~/ci/secrets
