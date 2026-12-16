set -e
cd ~/nm; du -sh NativeMetal out | cat
grep -n "NM_BUNDLE" ~/ci/*.sh ~/ci/work/UniXNU-fuxi/scripts/*.py | cut -c1-200 | head || true
tail -1 ~/ci/logs/build-184.log | cut -c1-150
cat > emk.patch
[ -d NativeMetal-k ] || cp -Rc NativeMetal NativeMetal-k
cd NativeMetal-k; git apply --check ../emk.patch; git apply ../emk.patch; git diff --stat | cat
cd ..; [ -d out-k ] || cp -Rc out out-k
sed -e 's#R=$NM/NativeMetal;#R=$NM/NativeMetal-k;#' -e 's#O=$NM/out;#O=$NM/out-k;#' build-bundle.sh > build-bundle-k.sh
grep -n "R=" build-bundle-k.sh | head -2
nice bash build-bundle-k.sh > bundle-k.log 2>&1; tail -5 bundle-k.log
ls -la out/NativeAdrenoMetal.bundle out-k/NativeAdrenoMetal.bundle; grep -n "Adreno740-bundle\|NativeAdrenoMetal" ~/ci/logs/build-184.log | tail -3 | cut -c1-200
