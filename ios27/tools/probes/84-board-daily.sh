#!/bin/bash
# Read-only (Claude 12-11): which board file the daily build reads and where its text_fixups block is. Text only.
cd ~/ci/work/UniXNU || exit 0
grep -n -E '^\[|text_fixups' board.toml 2>/dev/null | head -30 | cut -c1-160
echo "--- daily build board"
grep -n -E 'board|ios27-daily' ~/ci/04-start-build.sh ~/ci/03-build.sh 2>/dev/null | head -10 | cut -c1-200
