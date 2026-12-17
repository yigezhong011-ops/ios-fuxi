#!/bin/bash
cd /root/fuxi/ios17; C=dsc/dyld_shared_cache_arm64e; mkdir -p cd
for f in Metal IOGPU QuartzCore; do timeout 150 ipsw class-dump $C $f > cd/$f.txt 2> cd/$f.err; wc -l cd/$f.txt; tail -2 cd/$f.err; done
grep -cE '^@interface' cd/*.txt; ls -la cd
