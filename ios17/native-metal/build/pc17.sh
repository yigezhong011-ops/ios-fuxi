cd ~/nm; mkdir -p pc17
find ml17 -name "*.metallib" -size -9000k | sort > pc17/list; i=0
while read f; do i=$((i+1)); echo "$i $f"; done < pc17/list > pc17/index
awk '{print $1" "$2}' pc17/index | xargs -P 5 -L 1 sh -c 'perl -e "alarm 900; exec @ARGV" ~/nm/hosttool/nm_air_precompile "$1" --chip a740 > pc17/$0.log 2>&1; echo "$? $1" > pc17/$0.rc'
echo ALL DONE > pc17/done
