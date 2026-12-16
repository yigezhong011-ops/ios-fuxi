#!/bin/bash
# Read-only (Claude 12-11): code around the "Baseband Crash Recovery" detection registration (addr 0x2bf7586b8), with the conditions that gate it. Text only.
awk '/^0x2bf7586[0-9a-f]{0}|^0x2bf75[89][0-9a-f]{3}:/' /tmp/bm.txt | head -0
L=$(grep -n '0x2bf7586b8:' /tmp/bm.txt | head -1 | cut -d: -f1)
awk -v s=$((L-70)) -v e=$((L+8)) 'NR>=s && NR<=e' /tmp/bm.txt | sed -E 's/^ *//' | cut -c1-170
