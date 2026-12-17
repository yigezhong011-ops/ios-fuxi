P=/mnt/e/DSH-Fuxi/dump/wsl
python3 -I $P/cc17-xref.py $P/cc-compat/out/CommCenter.unsigned "not even online" "iRatChangeEvent" "iRatChanged" "transport manager override" "kDataNotSupported" "handleiRat" "checkActivateConnection" "InternetInterfaceActivate" "ostponement" > /root/x2.txt
grep -vE "NSt3|' ?ZN|'ZN" /root/x2.txt | cut -c1-260 | head -50
