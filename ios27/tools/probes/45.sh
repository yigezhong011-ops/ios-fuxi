#!/bin/bash
# Local read-only probe, round 45 (Claude 2026-12-10 night): libPCITransport event listener. Which IOKit service / interest
# notification BootModule's "transport is ready" comes from, and which message type values it compares. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
L=/usr/lib/libPCITransport.dylib
echo "##### symbols"
ipsw dsc symaddr "$DSC" --image libPCITransport.dylib 2>/dev/null | grep -E 'Listener|generalInterest|registerEventNotification|getMessageType|MessageType|ControlEvent|isReady|Ready|bootStage|BootStage' | cut -c1-200 | head -60
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>/dev/null | sed -E 's/^ *//' | cut -c1-210; }
for s in __ZN3pci5event8Listener4initEv __ZN3pci5event8Listener23generalInterestFunctionEjPv __ZN3pci5event8Listener6notifyENSt3__14pairINS_9transport6kernel7variantEjEEPvS8_; do
  a=$(ipsw dsc symaddr "$DSC" "$s" --image libPCITransport.dylib 2>/dev/null | grep -oE '0x[0-9a-f]{9}' | head -1)
  echo "===== $s @ $a"
  [ -n "$a" ] && d "$a" 400 | grep -E '; "|bl\s|cmp|mov\s+w[0-9]+, #|movk|b\.|ret|IOService|Matching' | head -120
done
echo "##### strings in libPCITransport"
ipsw dsc str "$DSC" --image libPCITransport.dylib 2>/dev/null | grep -iE 'ready|boot|stage|interest|event|PCIControl|message' | cut -c1-160 | head -80
echo done
