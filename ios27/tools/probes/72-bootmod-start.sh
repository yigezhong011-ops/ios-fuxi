#!/bin/bash
# Read-only (Claude 12-11): BootModule start-stage functions and the strings/immediates they use. Text only.
echo "--- BootModule function headers"
grep -n -E '^BootModule::[A-Za-z_~]+\(' /tmp/bm.txt | cut -c1-160 | head -40
echo "--- strings inside BootModule functions"
awk '/^BootModule::/{f=1; print "## " $0; next} /^[A-Za-z_].*\(.*\):$/{f=0} f && /; "/{print}' /tmp/bm.txt | cut -c1-170 | head -120
