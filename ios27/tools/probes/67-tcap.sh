#!/bin/bash
D=~/ci/dsc/dyld_shared_cache_arm64e
if command -v ipsw >/dev/null; then ipsw dyld info -l "$D" 2>/dev/null | grep -i -E 'TelephonyCapabilities|TelephonyUtil' | head; fi
strings -a "$D" 2>/dev/null | grep -E '^/.*libTelephonyCapabilities\.dylib$|^/.*TelephonyCapabilities\.framework/TelephonyCapabilities$' | sort -u | head
grep -n -i "TelephonyCapabilities" ~/ci/probe/*.log 2>/dev/null | head -5 | cut -c1-200
