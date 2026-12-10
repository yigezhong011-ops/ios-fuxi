#!/bin/bash
cd ~/ci/work/UniXNU-fuxi
sed -n '31p' patches/xnu/fuxi-vmm-present-proc-filter.patch | cut -c1-600
sed -n '86,100p' patches/xnu/fuxi-vmm-present-proc-filter.patch | cut -c1-160
