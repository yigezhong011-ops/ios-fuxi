P=/mnt/e/DSH-Fuxi/dump/wsl
python3 -I $P/cc17-xref.py $P/cc-compat/out/CommCenter.unsigned "eset baseband" "resetting baseband" "Resetting" "aseband reset" "esetBaseband" "requestReset" "resetModem" "needs reset" "reset reason" "PRI" 2>/dev/null | grep -vE "NSt3|ZN" | grep -iE "reset" | cut -c1-230 | head -60
