#!/bin/bash
# Read-only (Claude 12-11): where "Baseband Crash Recovery" detection and "** baseband crash detected" are raised in libBasebandManager (24A446). Text only.
[ -s /tmp/bm.txt ] || { echo "no /tmp/bm.txt"; exit 0; }
echo "--- strings"; grep -n -E 'Baseband Crash Recovery|baseband crash detected|Crash Recovery|Signalling' /tmp/bm.txt | head -10 | cut -c1-180
n=$(grep -n -E '"Baseband Crash Recovery"' /tmp/bm.txt | head -1 | cut -d: -f1)
echo "--- first ref line: $n"
[ -n "$n" ] && awk -v s=$((n-40)) -v e=$((n+10)) 'NR>=s && NR<=e' /tmp/bm.txt | grep -E '^[^ 0-9]|bl |; "' | cut -c1-170 | head -40
