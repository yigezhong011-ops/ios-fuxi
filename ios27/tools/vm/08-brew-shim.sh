#!/bin/bash
# Homebrew dropped Intel; the UniXNU scripts only ask `brew --prefix [formula]` (llvm, lld, dtc, ...). Answer with the conda env,
# which holds the same tools, and refuse everything else loudly. Claude 2026-12-10.
set -euo pipefail
cat > ~/ci/bin/brew <<'EOF'
#!/bin/bash
if [ "${1:-}" = --prefix ]; then echo "$HOME/ci/env"; exit 0; fi
echo "brew shim: only --prefix is supported (asked: $*)" >&2; exit 1
EOF
chmod +x ~/ci/bin/brew
. ~/ci/env.sh
echo "llvm -> $(brew --prefix llvm)"; ls "$(brew --prefix llvm)/bin/clang" "$(brew --prefix lld)/bin/ld.lld"
# every brew call in the trees, to be sure none needs more than --prefix
grep -rhoE "brew['\", ]+[-a-z]+" ~/ci/work/UniXNU-fuxi/scripts ~/ci/work/UniXNU/scripts 2>/dev/null | sort | uniq -c
