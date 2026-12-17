# 写好但没合入的补丁

- `i17-touchlat.py`：触摸到上屏的延迟计时，未上机。
- `i17-m21-tally.py`：**先别合**。它的前提（nm17k 走 Method 21）不成立，真因是假显卡；nm17k4 实测走 Method 19。
- `cpu-hotpath-v1.patch`：CPU 热路径，部分已进 i17-bb9。
