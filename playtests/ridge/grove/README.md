# 《隔脊》冬林实景对照

[拖动查看五组截图](compare.html) · [Godot 测试摘录](windows.txt)

[GAME] 开局观察林缘空隙与材料辨识，林下看枝条垂落和透光，近看岩层、岩顶积雪和白桦树皮，坡脚检查暮光下的轮廓，外圈检查近身树木。谷外林缘机位的角色与倒木重叠，保留原构图供前后比对，此图只检查树石。飘雪粒子位置会变。

[TUNE] 基线为 `6e39a96` 的游戏代码。使用同一固定机位脚本采图，基线跳过新版才有的模型检查。先用 `python -X utf8 rebuild/prepare.py <临时工程>` 在仓库外组装，运行 Godot 4.7.2 的 `--headless --import`，再用 `--resolution 1120x510 -s res://tests/forest_review.gd` 从工程目录有窗口运行。截图写入工程的上一级目录。脚本在每个位置预热 20 帧、采样 60 帧，GPU 时间取自 RenderingServer。外圈树木靠近至 10 m 内补细枝，退到 12 m 外恢复简模，三个变体都检查了往返两种方向。

| 固定机位 | 原版 | 本地新版 | GPU 毫秒，原版 → 新版 |
|---|---|---|---|
| 开局空地 | [原图](before-start.png) | [新图](after-start.png) | 10.84 → 11.12 |
| 岩层与白桦 | [原图](before-stone.png) | [新图](after-stone.png) | 4.97 → 10.51 |
| 林下枝雪 | [原图](before-spruce.png) | [新图](after-spruce.png) | 8.54 → 9.48 |
| 坡脚暮光 | [原图](before-slope.png) | [新图](after-slope.png) | 10.96 → 10.31 |
| 谷外林缘 | [原图](before-ridge.png) | [新图](after-ridge.png) | 10.28 → 10.62 |

[TUNE] Windows Iris Xe，五个静态视角等权均值从 9.12 ms 到 10.41 ms，平均帧率都约 59 FPS。岩石近景的单轮差异最大，需要优先在 Android 检查连续转动时的耗时。单轮桌面采样有波动，无法分离频率变化、着色和几何的各自影响。自动触控使用 844×390，包含存图和加速推进，不用于计帧。
