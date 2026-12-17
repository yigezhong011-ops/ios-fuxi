P=/mnt/e/DSH-Fuxi/dump/wsl; C=$P/cc-compat/out/CommCenter.unsigned
python3 -I $P/cc17-dis.py $C 10075c400:60 10062b54c:60 | cut -c1-110
python3 -I $P/cc17-xref.py $C "bundle change" "needs to be pushed" "need to push" "push is needed" "PRI" "GRI" "cached config" "BasebandSettings" 2>/dev/null | grep -vE "NSt3|ZN" | cut -c1-210 | head -60
