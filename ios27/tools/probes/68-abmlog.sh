#!/bin/bash
D=~/ci/dsc/dyld_shared_cache_arm64e
out=/tmp/bm-str.txt
if [ ! -s $out ]; then
  if command -v ipsw >/dev/null; then ipsw dsc str "$D" --image libBasebandManager.dylib > $out 2>/dev/null; fi
fi
wc -l $out 2>/dev/null
grep -E '^.{0,40}(com\.apple\.(telephony|abm|Baseband|CommCenter|commcenter)[A-Za-z0-9._-]*)' -o $out 2>/dev/null | sort -u | head -30
echo "--- logger keys"
grep -i -E 'LogLevel|logging|EnableLog|os_log|log\.level|Logger|kLog|syslog|LogToConsole|ConsoleLog|stdout' $out 2>/dev/null | sort -u | head -30 | cut -c1-160
echo "--- boot strings"
grep -E 'boot state changing|Faking bootup|Fake Boot|Listening for PCI' $out | head | cut -c1-160
