#!/bin/bash
# Local CI toolchain for the Intel macOS VM, no sudo and no Homebrew (Homebrew dropped Intel).
# micromamba + conda-forge replace `brew install dtc llvm lld cmake mtools ninja glslang shaderc spirv-tools bison pkgconf
# openssl@3`; rustup and ipsw come from their own releases. Everything lives under ~/ci. Claude 2026-12-10.
set -euo pipefail
CI=$HOME/ci; mkdir -p "$CI/bin" "$CI/logs"
cd "$CI"
if [ ! -x "$CI/bin/micromamba" ]; then
  curl -fsSL https://micro.mamba.pm/api/micromamba/osx-64/latest | tar -xj -C "$CI" bin/micromamba
fi
export MAMBA_ROOT_PREFIX=$CI/mamba
if [ ! -d "$CI/env/bin" ]; then
  "$CI/bin/micromamba" create -y -p "$CI/env" -c conda-forge \
    dtc llvm-tools lld cmake ninja glslang shaderc spirv-tools bison pkg-config openssl python=3.12
fi
# the system python3 is 3.9 (no tomllib); the UniXNU scripts need 3.11+
# clang matching conda lld/llvm-tools (UEFI CLANGPDB refuses Xcode clang 21 with LLD 23); 03-build.sh sets CLANG_BIN to it
[ -x "$CI/env/bin/clang" ] || "$CI/bin/micromamba" install -y -p "$CI/env" -c conda-forge "clang=$("$CI/env/bin/ld.lld" --version | grep -o '[0-9][0-9]*\.[0-9.]*' | head -1)"
[ -x "$CI/env/bin/python3.12" ] || "$CI/bin/micromamba" install -y -p "$CI/env" -c conda-forge python=3.12
# mtools is not on conda-forge osx-64: build GNU mtools with Xcode clang
if [ ! -x "$CI/bin/mcopy" ]; then
  rm -rf "$CI/src/mtools"; mkdir -p "$CI/src/mtools"
  curl -fsSL https://ftp.gnu.org/gnu/mtools/mtools-4.0.48.tar.gz | tar -xz -C "$CI/src/mtools" --strip-components 1
  (cd "$CI/src/mtools" && ./configure --prefix="$CI/mtools" --disable-floppyd >"$CI/logs/mtools.log" 2>&1 && make -j8 >>"$CI/logs/mtools.log" 2>&1 && make install >>"$CI/logs/mtools.log" 2>&1) \
    || { tail -30 "$CI/logs/mtools.log"; exit 1; }
  for t in "$CI/mtools/bin/"*; do ln -sf "$t" "$CI/bin/"; done
fi
if [ ! -x "$HOME/.cargo/bin/rustup" ]; then
  curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path
fi
"$HOME/.cargo/bin/rustup" toolchain install 1.98.0 --profile minimal --component rust-src
if [ ! -x "$CI/bin/ipsw" ]; then
  url=$(curl -fsSL https://api.github.com/repos/blacktop/ipsw/releases/latest | grep -o '"browser_download_url": *"[^"]*/ipsw_[^"/]*macOS_x86_64\.tar\.gz"' | head -1 | sed 's/.*"\(https[^"]*\)"/\1/')
  echo "ipsw: $url"
  rm -rf "$CI/src/ipsw"; mkdir -p "$CI/src/ipsw"
  curl -fsSL "$url" | tar -xz -C "$CI/src/ipsw"
  cp "$(find "$CI/src/ipsw" -type f -name ipsw | head -1)" "$CI/bin/ipsw"; chmod +x "$CI/bin/ipsw"
fi
cat > "$CI/env.sh" <<EOF
export PATH="$HOME/.cargo/bin:$CI/bin:$CI/shim:\$PATH"   # shim = env/bin minus cctools (06-shim.sh)
export MAMBA_ROOT_PREFIX=$CI/mamba
export BREW_PREFIX=$CI/env
EOF
. "$CI/env.sh"
ok=1
for t in clang xcodebuild make git ninja cmake dtc fdtget fdtput aea compression_tool mformat mcopy ipsw openssl glslangValidator bison cargo \
         lld-link llvm-lib llvm-rc llvm-nm llvm-objcopy llvm-as pkg-config; do
  command -v "$t" >/dev/null || { echo "missing tool: $t"; ok=0; }
done
[ -f "$CI/env/include/openssl/evp.h" ] || { echo "missing openssl headers"; ok=0; }
echo "TOOLS ok=$ok"; du -sh "$CI" 2>/dev/null
