#!/bin/bash
# Start ~/ci/03-build.sh detached; prints the pid and log name. Claude 2026-12-10.
n=$(ls ~/ci/logs/build-*.log 2>/dev/null | wc -l | tr -d ' '); n=$((n + 1))
nohup ~/ci/03-build.sh "$@" > ~/ci/logs/build-$n.log 2>&1 < /dev/null &
echo "started $! build-$n.log"
