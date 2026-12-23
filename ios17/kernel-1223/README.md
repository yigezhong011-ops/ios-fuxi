# 内核改动（12-23）

| 文件 | 内容 | 状态 |
| --- | --- | --- |
| `fuxi-amp-v1.patch` | 大小核分两组；设备树要配 `cluster-type`，参数 `armcpu-edge=1` | 用户确认流畅 |
| `amp10.py`、`amp11.py` | 震动、手电筒驱动（参考 Mrioosts/UniXNU-fuxi） | 硬件就绪，系统里还没效果 |
| `amp12.patch` | 传感器和合并 | 有读数，横屏不行 |
| `amp13.patch`、`amp14.patch` | 自动亮度、靠近熄屏 | 编好，没启动过 |
| `amp15.patch`、`shotfix2.diff` | USB 截图 | 编好，没启动过 |
| `fastcpu-v4.*` | 快核优先 | 已被大小核分组取代 |
