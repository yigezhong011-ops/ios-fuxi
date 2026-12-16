#!/bin/bash
# Read-only (Claude 12-11): which unified-log subsystem/category libBasebandManager uses, and any logging switch keys. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
[ -s /tmp/bm.txt ] || ipsw dsc disass "$DSC" --image libBasebandManager.dylib --demangle 2>/dev/null | sed -E 's/^ *//' > /tmp/bm.txt
wc -l /tmp/bm.txt
echo "--- com.apple strings referenced"
grep -o -E '; "com\.apple\.[A-Za-z0-9._-]+"' /tmp/bm.txt | sort | uniq -c | sort -rn | head -25
echo "--- logging keys"
grep -o -E '; "[^"]*([Ll]og[Ll]evel|[Ll]ogging|EnableLog|ConsoleLog|LogTo|Verbose|DebugLog|[Tt]race[A-Za-z]*)[^"]*"' /tmp/bm.txt | sort | uniq -c | sort -rn | head -30 | cut -c1-160
echo "--- os_log_create / logger ctor callsites (context)"
grep -n -E 'bl\s+(_os_log_create|ctu::LogServer|ctu::OsLogLogger|abm::.*[Ll]ogger)' /tmp/bm.txt | head -8 | cut -c1-160
grep -n -B4 'bl\s\+_os_log_create' /tmp/bm.txt | grep -E '; "' | head -20 | cut -c1-160
