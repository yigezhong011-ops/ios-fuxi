#!/bin/bash
# Local read-only probe, round 46 (Claude 2026-12-10 night): libIOABP IOABPControlClass::start — how it finds and opens
# AppleBasebandPCIControl (matching dict, properties, IOServiceOpen type) and who calls pci::event::Listener::init/create.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>/dev/null | sed -E 's/^ *//' | cut -c1-210; }
echo "##### IOABPControlClass symbols"
ipsw dsc symaddr "$DSC" --image libIOABP.dylib 2>/dev/null | grep -E 'IOABPControlClass' | grep -vE 'block_invoke|cold|helper' | cut -c1-170 | head -40
for s in __ZN17IOABPControlClass5startEv __ZN17IOABPControlClass5startEP16dispatch_queue_s; do
  a=$(ipsw dsc symaddr "$DSC" "$s" --image libIOABP.dylib 2>/dev/null | grep -oE '0x[0-9a-f]{9}' | head -1)
  echo "===== $s @ $a"
  [ -n "$a" ] && d "$a" 260 | grep -E '; "|bl\s|cmp|mov\s+w[0-9]+, #|b\.|cb|ret' | head -110
done
echo "##### strings in libIOABP"
ipsw dsc str "$DSC" --image libIOABP.dylib 2>/dev/null | cut -c1-160 | head -120
echo "##### callers of Listener::create / init"
for s in __ZN3pci5event8Listener4initEv; do
  ipsw dsc xref "$DSC" 0x2c0925008 --all 2>/dev/null | grep -vE 'Loading|Searching' | head -20
done
echo done
