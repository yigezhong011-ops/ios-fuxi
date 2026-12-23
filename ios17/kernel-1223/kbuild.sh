#!/bin/bash
# kbuild.sh: incremental kernel build in ~/i17/ws with the CI environment (env as run.sh + step 09)
I=$HOME/i17; . "$HOME/ci/env.sh"; export PATH="$I/bin:$PATH"
export GITHUB_WORKSPACE=$I/ws RUNNER_TEMP=$I/tmp GITHUB_ENV=$I/github_env GITHUB_PATH=$I/github_path GIT_CONFIG_GLOBAL=$I/gitconfig
export VROOT_INPUTS=$(base64 < "$I/vroot.tgz" | tr -d '\n') ZERO_AR_DATE=1 CLANG_BIN=$HOME/ci/env/bin
while IFS= read -r l; do [ -n "$l" ] && export "${l%%=*}=${l#*=}"; done < "$GITHUB_ENV"
while IFS= read -r p; do [ -n "$p" ] && PATH="$p:$PATH"; done < "$GITHUB_PATH"; export PATH
export HOMEBREW_NO_AUTO_UPDATE=1 DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer GITHUB_TOKEN=''
export FUXI_RESET_XNU=1 UNIXNU_XNU_ARCH=arm64e UNIXNU_FILESET_KERNEL_FIRST=1 XNU_KERNEL_CHAINED_FIXUPS=1 JOBS="$(sysctl -n hw.ncpu)"
cd "$GITHUB_WORKSPACE/UniXNU" || exit 1
export UNIXNU_OUT="$PWD/out-ios17" UNIXNU_KERNELCACHE="$PWD/out-ios17/ipsw/21H16/kernelcache.decompressed"
./unixnu build kernel -D ../device-ios17 -j 4; echo "KBUILD_EXIT $?"; shasum -a 256 out-ios17/fuxi/kernel/kernel.macho
