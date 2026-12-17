P=/mnt/e/DSH-Fuxi/dump/wsl; C=$P/cc-compat/out/CommCenter.unsigned
python3 -I $P/cc17-xref.py $C "atchdog" "FSSync" "RFS" "Remote FS" "HardReset" "bootstrap" "imed out" "imeout" 2>/dev/null | grep -vE "NSt3|ZN|N3ctu" | cut -c1-200 | head -70
