#!/bin/bash
# 虚拟机基础检查
for u in https://github.com https://conda.anaconda.org/conda-forge/ https://micro.mamba.pm https://static.rust-lang.org; do
  printf '%s %s\n' "$(curl -sS -o /dev/null -w '%{http_code}' --max-time 20 "$u")" "$u"
done
df -h ~ | tail -1
sysctl -n hw.ncpu hw.memsize
ls ~
