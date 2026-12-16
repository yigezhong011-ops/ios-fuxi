#!/bin/bash
# Read-only (Claude 12-11): file offset of capabilities::abs::shouldBoot in libTelephonyCapabilities (24A446 DSC) and its first 8 instructions,
# plus how text_fixups resolve their offset in the applier source. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
S=__ZN12capabilities3abs10shouldBootEv
echo "--- symaddr"; ipsw dsc symaddr "$DSC" $S --image libTelephonyCapabilities.dylib 2>/dev/null | head -3
echo "--- macho segments"; ipsw dsc macho "$DSC" libTelephonyCapabilities.dylib 2>/dev/null | grep -iE 'segname|vmaddr|fileoff|__TEXT' | head -12
echo "--- disasm"; a=$(ipsw dsc symaddr "$DSC" $S --image libTelephonyCapabilities.dylib 2>/dev/null | grep -oE '0x[0-9a-f]{9}' | head -1); [ -n "$a" ] && ipsw dsc disass "$DSC" --vaddr "$a" --count 8 2>/dev/null | sed -E 's/^ *//' | head -10
echo "--- applier"; cd ~/ci/work/UniXNU-fuxi 2>/dev/null && git grep -n -E 'text_fixups|fileoff|file_offset|fixup' -- ':!board.toml' 2>/dev/null | grep -i -E 'fixup' | head -15 | cut -c1-200
