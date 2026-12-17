set -e; cd ~/nm
~/ci/work/UniXNU/.cache/mesa-venv/bin/python3 build-mesa-host.py > mesa-host.log 2>&1 || { tail -20 mesa-host.log; exit 1; }
NM=$HOME/nm; R=$NM/NativeMetal17; MS=$NM/mesa-85fda3b3; MB=$NM/mesa-host; O=$NM/hosttool; mkdir -p $O
T="-target x86_64-apple-macos14.0 -isysroot $(xcrun --sdk macosx --show-sdk-path)"
I="-DHAVE_FUNC_ATTRIBUTE_PACKED=1 -DNM_AIR_HAS_MESA=1 -DNDEBUG -I$R/schema/include -I$R/cpp/air-to-nir/include -isystem $MS/include -isystem $MS/src -isystem $MS/src/compiler -isystem $MS/src/compiler/nir -isystem $MS/src/freedreno -isystem $MS/src/freedreno/common -isystem $MS/src/freedreno/ir3 -isystem $MB/src -isystem $MB/src/compiler -isystem $MB/src/compiler/nir -isystem $MB/src/freedreno/ir3 -isystem $MB/src/freedreno/isa"
for s in src/mtlb_parser src/bitcode_reader src/air_metadata src/air_to_nir src/ir3_pipeline src/air_to_nir_cabi src/air_cache tools/nm_air_precompile; do xcrun clang++ $T -std=c++20 -O2 -w $I -c $R/cpp/air-to-nir/$s.cpp -o $O/$(basename $s).o & done; wait
L=""; for l in src/freedreno/ir3/libfreedreno_ir3.a src/freedreno/isa/libir3encode.a src/freedreno/isa/libir3decode.a src/freedreno/common/libfreedreno_common.a src/compiler/nir/libnir.a src/compiler/isaspec/libisaspec.a src/compiler/libcompiler.a src/util/libmesa_util.a src/c11/impl/libmesa_util_c11.a src/util/libmesa_util_simd.a src/util/blake3/libblake3.a; do L="$L $MB/$l"; done
xcrun clang++ $T -O2 $O/*.o $L -lz -lc++ -framework CoreFoundation -framework Foundation -o $O/nm_air_precompile && echo HOST TOOL OK
