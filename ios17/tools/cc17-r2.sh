P=/mnt/e/DSH-Fuxi/dump/wsl
python3 -I $P/cc17-dis.py $P/cc-compat/out/CommCenter.unsigned 10062f610:70 10075c228:30 100631b70:20 | grep -E "==|bl |adr|add x[0-9]+, x[0-9]+, #|tb|cb|b\.|cmp|ldrb|mov w" | head -90
python3 -I $P/cc17-xref.py $P/cc-compat/out/CommCenter.unsigned "AttachAPN" "ailed to push" "ailure to Push" "push files" "pushing files" "MM reset" "Push to baseband" | grep -vE "NSt3|ZN" | cut -c1-220 | head -50
