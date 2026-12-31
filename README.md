# 雪中庇护所 · Snow Shelter Challenge

在天黑之前，选一片有把握过夜的雪地。林边的柴近，脊后的雪深。你愿意多走一趟，换一张高出洞口的床吗？

[原版 Web 0.9.4](https://test.bobbik.org/winter/) · [Android 下载](https://test.bobbik.org/winter/download/) · [0.9.4 版本归档](https://github.com/bobbik1984/winter-shelter/releases/tag/v0.9.4) · [English](README_EN.md)

## 从这里接手

**《隔脊》1.4.1-ridge 已发布到 [Android 下载页](https://test.bobbik.org/winter/download/)。** [ARM64 正式包](https://test.bobbik.org/winter/download/winter-shelter-ridge-31ed555.apk) · [发布核验](playtests/ridge/fire-watch/public.txt) · [四种庇护所试玩](playtests/ridge/140/README.md)。火弱时一次添一份柴，醒来看火可比较添柴与继续睡的冷醒预报。夜里点体感或「热量路径」暂停查看火焰辐射和散热。雪沟可以垒高雪床，睡前能比较抬床和加铺的代价与冷醒预报。

开发《隔脊》请从 [rebuild 的组装与测试说明](rebuild/README.md) 开始。直接打开仓库根工程会启动原版。[发布记录](CURRENT_STAGE.md) · [冬林与岩堆对照](playtests/ridge/grove/README.md) · [施工中途](playtests/ridge/work-clock/solar_progress.png) · [全谷选路](playtests/ridge/wind-map/deep_chart.png)

**0.9.4 是重构前的可玩基线。** Web 和正式签名 APK 都来自 `0f1c587`。旧版有五章、八种常规庇护所及独立帐篷套装。下一轮的五晚方案仍处于设计阶段。

| 想了解什么 | 阅读入口 |
|---|---|
| 旧版做到了什么，哪些体验还存疑 | [归档总结、同图案例与复现方法](HANDOVER_CODEX.md) |
| 从空工程开始，第一晚做什么 | [完整游戏策划案](雪中庇护所_完整游戏策划案.md) 第三、五、十节 |
| 为什么玩，选址与过夜如何判定 | [愿景](VISION.md) · [核心规则](CORE_GAMEPLAY.md) |
| 画面与输入怎样服务判断 | [视觉规范](VISUAL_LANGUAGE.md) · [八类实拍](playtests/shelter_space/) |
| 如何拆分工程、验证和安排先后 | [技术架构](ARCHITECTURE_GODOT.md) · [生产计划](PRODUCTION_PLAN.md) · [当前阶段](CURRENT_STAGE.md) |
| 历史验收、进度与协作 | [初版 MVP](MVP_SNOW_SHELTER.md) · [进度](progress.yaml) · [需求池](todo.md) · [协作规则](AGENTS.md) |

| 刚搭好的枝棚 | 受雪后的屋顶 | 躺下时的空间 |
|---|---|---|
| ![新棚](playtests/shelter_space/LeanTo_fresh.webp) | ![积雪](playtests/shelter_space/LeanTo_loaded.webp) | ![剖面](playtests/shelter_space/LeanTo_cut.webp) |

## 运行归档版

Godot 4.3 stable，Compatibility 渲染器。获取原游戏源码用 `v0.9.4`，持续开发与设计文档在 `master`。

**常用命令**（工程根目录）：

```bash
godot --headless --path . --import                       # 新增 class_name 后必须先跑
tools/ci.sh [--quick]                                     # 一键回归：逻辑测试 + 输入冒烟 + 机器人平衡 + 模糊测试（自动备份 / 恢复 user:// 存档）
godot --headless --path . -s res://tests/run_all.gd      # 全部逻辑测试，非 0 退出即失败
godot --path . -s res://tools/capture_snapshot.gd -- --out=snapshots/<name>.png   # 实机截图（需窗口 / 显示）
tools/build.sh [linux|windows|all]                      # 导出独立版本到 build/（需先安装 4.3.stable 导出模板）
godot --path . -s res://tools/input_smoke_test.gd          # 真实输入冒烟测试（15 项，开始 → 报告）
godot --path . -s res://tools/fuzz_test.gd -- --seconds=90 --seed=1   # 随机输入模糊测试（不崩溃 / 状态机合法）
godot --path . -s res://tools/playtest_bot.gd -- --s=deep --valley=13  # 策略机器人（good/deep/quick/twovent/wind/late/trench/leanto_short/leanto_full/none）
```

运行时按键：**←/→** 选章 · **↑/↓** 选阶 · **N**（简报）换图 · **Enter** 开始（报告页 = 下一关）· WASD 移动 · 按住 Space 探针 · 按住 **E** 采集 / 建造 / 喝热水 · **B** 建造模式（Tab 换类型、R 转入口、T 顶厚、2 通风管、E 放置）· **F** 生火 / 添柴 · **N** 睡觉 · **H** 野外手册 · **L** English / 中文 · **Esc** 暂停 · **V** 移轴 / 正交 · 滚轮 推拉 · **F10** 画质 · **F11** 全屏 · **M** 静音 · **-** / **=** 界面大小 · **F3** 雪深热力图（开发）· **F9** 按住辅助（轻点即可探雪 / 干活 / 生火）。

存档：画质与语言 `user://settings.cfg`，每种庇护所的最好一夜 `user://records.cfg`（Linux：`~/.local/share/godot/app_userdata/Snow Shelter Challenge/`）。

**手柄**：左摇杆移动 · A 交互 / 放置 · X 探针 · Y 建造 · B 生火（建造中 = 取消）· Start 开始 / 暂停 / 重开 · Back 手册 · LB / RB 旋转入口 / 换类型 · 十字键 ↑ 顶厚 ↓ 通风管 → 睡觉 ← 语言。

**章节与进度**　首章三关主线及七个可选挑战，其余四章各十阶。SAFE 或 COLD 可推进。首章第三关开放下一章，后四章第五阶开放下一章或自由模式。报告页按 **R** 同图重试。新玩家会雪沟，常规屋型用它过夜生还后可跨章使用。

**第一局**　从简报确认天气与工具。看风和积雪，扎探针，再比较柴源、铺床材料和工时。完工后到床边查湿衣与火能否暖到床。夜里醒来可花费时间或材料补救。晨报结合实际经历解释六项条件。

开发参数放在 `--` 之后，例如 `--level=1 --stage=2 --seed=686950 --unlock-all`。详细复现见[交接文档](HANDOVER_CODEX.md)。

## 工程目录结构

```text
wild/
├── project.godot                 # Godot 4 主工程配置
├── icon.svg                      # 项目图标
├── README.md                     # 项目入口索引
├── AGENTS.md                     # Agent 工作规则与 subagent 协议
├── CURRENT_STAGE.md              # 当前施工合同（任务依赖、任务卡、闸门）
├── PRODUCTION_PLAN.md            # M0–M4 路线、任务 ID 与决策记录
├── todo.md                       # 需求池与需要人来做的事
├── progress.yaml                 # 机器可读进度投影
├── VISION.md                     # 愿景、设计边界与非目标
├── CORE_GAMEPLAY.md              # 9 步核心循环与 6 维可解释规则
├── MVP_SNOW_SHELTER.md           # MVP 01 范围与 12 项检查清单
├── VISUAL_LANGUAGE.md            # 相机 / 太阳 / 色彩 / 资产规则与 4 阶递进模型
├── ARCHITECTURE_GODOT.md         # Godot 4 架构与节点设计
├── design_assets/                # 概念设计与视觉参考
├── snapshots/                    # 各里程碑视觉快照归档
├── resources/                    # 资源实例文件 (.tres)
│   ├── tuning.tres               # 唯一调参源（SSOT）
│   └── default_wind.tres         # 默认西风数据（direction = 风的来向）
├── shaders/                      # snow_terrain / snow_cover / sky_backdrop / cutaway_sdf
├── tests/                        # headless 逻辑测试（run_all.gd 入口）
├── tools/                        # capture_snapshot.gd 截图工具
├── scenes/                       # Godot 场景 (.tscn)
│   ├── main.tscn                 # 主关卡场景
│   ├── world/                    # 地形与植被
│   ├── player/                   # 玩家与探针
│   ├── camera/                   # 相机云台（移轴 / 正交）
│   └── ui/                       # HUD 与微标签
└── scripts/                      # GDScript 核心逻辑 (.gd)
    ├── main.gd                   # 场景总控
    ├── player/                   # 相机相对移动、体温、拼装角色
    ├── camera/                   # 相机云台
    ├── world/                    # 地形、雪深、植被散布、远景、程序化网格、剖面
    ├── systems/                  # SunModel、天气 / 时钟、ShelterBuilder、NightSimulator
    ├── ui/                       # HUD、罗盘、世界标签、剖面面板
    └── resources/                # Tuning、WindData、ShelterPreset
```
