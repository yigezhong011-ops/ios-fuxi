#!/bin/bash
# Local read-only probe, round 26 (Claude 2026-12-10): what pci::transport::kernel::probeVariant() looks at.
# Round 25: libPCITransport PDPListener::start picks AppleBasebandPCIPDPManagerBase for variant 1, AppleConvergedIPCPDPManager for 2,
# rejects 3 (daleipc). Text output only; the cache stays in the VM.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
ls "$DSC" >/dev/null || { echo "no DSC"; exit 1; }
sym() { ipsw dsc symaddr "$DSC" --image "$1" 2>/dev/null | grep -E "$2" | grep -v stub | cut -c1-220 | head -${3:-20}; }
dis() { ipsw dsc disass "$DSC" --vaddr "$1" --count "${2:-160}" --demangle 2>&1 | sed -E 's/^ *//' | cut -c1-200; }
echo "##### probeVariant and friends in libPCITransport"
sym libPCITransport.dylib 'probeVariant|kernel[0-9]+variant|Variant|transport6kernel' 40 | tee /tmp/pv.txt
for A in $(grep -E 'probeVariant' /tmp/pv.txt | grep -o -E '^0x[0-9a-f]+' | sort -u | head -3); do
  echo "=== disass probeVariant @ $A"
  dis $A 200 | grep -E '; "|bl\s|blr|cbz|cbnz|tbz|tbnz|b\.(eq|ne|hi|lo)|cmp|mov\s+w0|ret' | head -120
done
echo "##### strings used near probeVariant"
for A in $(grep -E 'probeVariant' /tmp/pv.txt | grep -o -E '^0x[0-9a-f]+' | sort -u | head -1); do dis $A 260 | grep '; "' | head -40; done
echo "##### who else asks the variant (libBasebandManager, libTelephonyBasebandDynamic, CommCenter libs)"
for I in libBasebandManager.dylib libTelephonyBasebandDynamic.dylib libTelephonyCapabilities.dylib; do
  echo "-- $I"; sym $I 'probeVariant|PCIVariant|pciVariant|Variant|ConvergedIPC|isACIPC|ACIPC' 25
done
echo done
