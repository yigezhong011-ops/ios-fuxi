#!/bin/bash
# Local read-only probe, round 47 (Claude 2026-12-10 night): which BootModule function logs "Listening for PCI events"
# (0x2bf738b40, libBasebandManager), what it checks before that, and who calls it. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>/dev/null | sed -E 's/^ *//' | cut -c1-220; }
echo "##### a2s"
ipsw dsc a2s "$DSC" 0x2bf738b40 2>&1 | grep -vE 'Loading|Searching' | head -5
F=$(ipsw dsc a2s "$DSC" 0x2bf738b40 2>/dev/null | grep -oE '0x[0-9a-f]{9}' | head -1)
echo "func start: $F"
# walk back: disassemble from 0x2bf738b40 - 0x600 and show from the last pacibsp before the string
d 0x2bf738540 420 > /tmp/lp.txt
awk '/pacibsp/{buf=""} {buf=buf"\n"$0} /0x2bf738b40:/{print buf; exit}' /tmp/lp.txt | grep -E '^$|^[A-Za-z_].*$|; "|bl\s|cmp|mov\s+w[0-9]+, #|b\.|cb|tb|ret|pacibsp' | head -120
echo "##### after"
d 0x2bf738b40 90 | grep -E '; "|bl\s|cmp|b\.|cb|tb|ret' | head -50
echo "##### callers"
S=$(ipsw dsc a2s "$DSC" 0x2bf738b40 2>/dev/null | grep -oE '__Z[A-Za-z0-9_]+' | head -1)
echo "sym $S"
[ -n "$F" ] && ipsw dsc xref "$DSC" "$F" --image libBasebandManager.dylib 2>/dev/null | grep -vE 'Loading|Searching' | head -20
echo done
