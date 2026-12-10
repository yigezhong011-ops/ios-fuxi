#!/bin/bash
# PATH shim for the conda env: every tool in ~/ci/env/bin except the cctools/ld64 ones (ld, ar, lipo, nm, strip, otool, ...),
# so Apple's linker and binutils stay in charge as on GitHub (Homebrew llvm only adds clang / lld / llvm-*). Claude 2026-12-10.
set -euo pipefail
CI=$HOME/ci; SH=$CI/shim; rm -rf "$SH"; mkdir -p "$SH"
excl=$(mktemp)
python3 - "$CI/env/conda-meta" > "$excl" <<'PY'
import json, glob, os, sys
for f in glob.glob(os.path.join(sys.argv[1], '*.json')):
    name = os.path.basename(f)
    if name.startswith(('cctools', 'ld64', 'cctools_impl', 'ld64_impl', 'tapi')):
        for p in json.load(open(f)).get('files', []):
            if p.startswith('bin/'): print(os.path.basename(p))
PY
n=0
for t in "$CI/env/bin/"*; do
  b=$(basename "$t")
  grep -qx "$b" "$excl" && continue
  case "$b" in clang|clang++|clang-[0-9]*|clang-cl|clang-cpp|cc|c++) continue;; esac   # BaseTools builds with Xcode clang (clang 23 trips -Werror); UEFI gets clang 23 via CLANG_BIN
  ln -s "$t" "$SH/$b"; n=$((n + 1))
done
echo "shim: $n tools, excluded $(wc -l < "$excl" | tr -d ' ')"
rm -f "$excl"
cat > "$CI/env.sh" <<EOF
export PATH="$HOME/.cargo/bin:$CI/bin:$CI/shim:\$PATH"
export MAMBA_ROOT_PREFIX=$CI/mamba
export BREW_PREFIX=$CI/env
EOF
. "$CI/env.sh"
for t in clang ld ar lipo nm strip otool python3 cmake lld-link llvm-lib llvm-rc; do printf '%-10s %s\n' "$t" "$(command -v $t)"; done
