#!/bin/bash
# i17-wait-pack.sh RUN LABEL: waits for a CI run, then packs both images (old driver and native driver)
for i in $(seq 1 130); do
  s=$(bash /root/ci17-state.sh | grep "^$1 " | head -1); case "$s" in *" completed "*) break;; esac; sleep 40
done
echo "$s"; case "$s" in *success*) bash /root/fp.sh "$1" "$2";; *) exit 1;; esac
