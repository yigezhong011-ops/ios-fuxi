#!/bin/bash
# every import of the new driver must be exported by the iOS 17.7 shared cache
cd /root/fuxi/ios17; C=dsc/dyld_shared_cache_arm64e; mkdir -p exp
ipsw dyld --help 2>&1 | grep -iE "macho|symaddr|export|image" 
[ -s exp/all.txt ] || for i in /usr/lib/libobjc.A.dylib /usr/lib/libc++.1.dylib /usr/lib/libc++abi.dylib /usr/lib/libz.1.dylib /System/Library/Frameworks/Foundation.framework/Foundation /System/Library/Frameworks/Metal.framework/Metal /System/Library/Frameworks/IOSurface.framework/IOSurface /System/Library/Frameworks/CoreFoundation.framework/CoreFoundation /usr/lib/system/libsystem_c.dylib /usr/lib/system/libsystem_kernel.dylib /usr/lib/system/libsystem_platform.dylib /usr/lib/system/libsystem_pthread.dylib /usr/lib/system/libsystem_m.dylib /usr/lib/system/libsystem_malloc.dylib /usr/lib/system/libdispatch.dylib /usr/lib/system/libdyld.dylib /usr/lib/system/libsystem_trace.dylib /usr/lib/system/libsystem_blocks.dylib /usr/lib/system/libunwind.dylib /usr/lib/system/libsystem_notify.dylib /usr/lib/system/libsystem_sandbox.dylib /usr/lib/system/libcache.dylib /usr/lib/system/libsystem_info.dylib /usr/lib/system/libcompiler_rt.dylib /usr/lib/system/libcommonCrypto.dylib /usr/lib/system/libxpc.dylib; do
 ipsw dyld macho $C $i --symbols 2>/dev/null; done > exp/all.txt
wc -l exp/all.txt; sed -n 40,44p exp/all.txt
grep -oE '_[A-Za-z_$][A-Za-z0-9_$.]*' exp/all.txt | sort -u > exp/names.txt; wc -l exp/names.txt
grep -E '^ +0x' /mnt/e/DSH-Fuxi/nm17/imports.txt | awk '{print $2}' | sort -u > exp/want.txt
comm -23 exp/want.txt exp/names.txt > exp/missing.txt; echo "missing: $(wc -l < exp/missing.txt)"
grep -Ff exp/missing.txt /mnt/e/DSH-Fuxi/nm17/imports.txt | head -40
