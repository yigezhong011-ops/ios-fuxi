#!/bin/bash
ls -la /tmp/bm.txt 2>/dev/null; command -v ipsw; ls ~/ci/probe/*.py | head -20
f=/tmp/bm.txt; [ -s $f ] || exit 0
grep -o -E '"com\.apple\.[A-Za-z0-9._-]+"' $f | sort | uniq -c | sort -rn | head -25
echo "--- logger"
grep -o -E '"[^"]*([Ll]og[Ll]evel|[Ll]ogging|EnableLog|ConsoleLog|LogTo[A-Za-z]*|[Tt]race[A-Za-z]*Enable[A-Za-z]*)[^"]*"' $f | sort -u | head -25
