#!/bin/bash
cc=$(find ~/ci -path '*CoreTelephony.framework/Support/CommCenter' -type f -size +5M 2>/dev/null | head -1)
[ -z "$cc" ] && cc=$(find / -path '*CoreTelephony.framework/Support/CommCenter' -type f -size +5M 2>/dev/null | grep -v '^/System' | head -1)
echo "found: ${cc/#$HOME/~}"
[ -n "$cc" ] && python3 ~/ci/probe/58-postponement-24a446.py "$cc" 2>&1 | sed "s|$HOME|~|g"
