#!/bin/bash
cd /root/fuxi/ios17; C=dsc/dyld_shared_cache_arm64e; mkdir -p cd
ipsw version | head -2
for f in Metal IOGPU QuartzCore MetalPerformanceShaders IOSurface; do [ -s cd/$f.txt ] || timeout 200 ipsw class-dump $C $f --all > cd/$f.txt 2> cd/$f.err; wc -l cd/$f.txt; head -2 cd/$f.err; done
cd nm
echo "== superclasses/interfaces in the driver"
grep -nE "^@interface|^@protocol" objc/NativeAdrenoMetalV2/*.mm objc/NativeAdrenoMetalV2/*.h | sed 's/^[^:]*://' | cut -c1-190 | head -90
echo "== extern SPI"; grep -nE "^extern|IOGPU[A-Za-z]+\(" objc/NativeAdrenoMetalV2/*.mm objc/NativeAdrenoMetalV2/*.h | sed 's/^[^:]*://' | cut -c1-170 | head -50
