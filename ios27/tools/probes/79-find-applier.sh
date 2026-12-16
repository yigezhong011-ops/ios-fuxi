#!/bin/bash
# Read-only (Claude 12-11): find whatever applies board.toml text_fixups (any file under ~/ci). Text only.
grep -rl --include='*.py' --include='*.sh' --include='*.rs' --include='*.swift' --include='*.go' --include='*.c' --include='*.cpp' --include='*.mm' -E 'text_fixups|text_fixup' ~/ci ~/ci/work 2>/dev/null | grep -v -E '/dsc/|/out/|/logs/' | head -15
