# Winter Shelter 与《隔脊》验收复核 · 2026-12-27

## 计数范围

一个仓库保留两条产品线。按 [生产计划](../PRODUCTION_PLAN.md) 与 [当前合同](../CURRENT_STAGE.md) 核对。每个验收目标计一次，多台机器、分辨率、断言数和重复下载均不额外计分。仅 done 进入分子，取消与替代不进分母。

## 《隔脊》1.2.0 · 5a5d879

[进度表](../progress.yaml) 的 phases 是本次整理出的 11 项等权检查。它衡量当前版本验收范围，不估算工时或完整产品的开发比例。1.0.0、1.1.0 的历史交付见 [1.0 验包](ridge/100/apk-checks.txt) 与 [1.1 雪面验证](ridge/110/README.md)，不重新累计。旧路线未逐项复核的素材性能预算等也不因发包自动结案。

| 已验证 | 证据 |
|---|---|
| 冬林与岩堆 | [同机位对照](ridge/grove/README.md) 与 [回归记录](ridge/grove/windows.txt) |
| 风动与遮挡 | [树冠分区、开阔与背风位置对照](ridge/120/windows.txt) |
| 全屏地图 | [全谷截图](ridge/wind-map/deep_full.png) 与 [风动和地图联合测试](ridge/wind-map/windows.txt)，联合测试共 2190 项检查 |
| 连续施工 | [日轨与工时](ridge/work-clock/windows.txt)，99 项检查，另有[日落截图](ridge/work-clock/solar_sunset.png) |
| 教学、自由营地及触控 | [Windows](ridge/120/windows.txt) 分别 340、813、2887 项检查，均无失败 |
| 构建与包内回归 | [签名与检查](ridge/120/apk-checks.txt)，双端逻辑各 777 项，包内教学和风动有 3D 绘制，UI 专测关闭 3D |
| 公网交付 | [下载核验](ridge/120/public.txt)，两端从页面入口下载，30,101,756 字节且摘要相同 |

余下四项分别需要真机覆盖安装与存档、真机操作、持续帧率和温升、真人读图与重试观察。保留各自记录后单独结案。自动输入不证明玩家理解，桌面帧率不外推到手机。

## 原版 0.9.4 · 0f1c587

原版 legacy_phases 保留 80 个历史条目。以下 10 项由 written-unverified 改为 done，其他 70 项不变。原始 note 描述当时记录，新增 verified 为本轮结论。

| 原任务 | 技术验收范围和证据 |
|---|---|
| SKEL | 独立导入成功，重导无错误，场景可启动。另见当前合同 0.9.4 归档记录与[开局截图](field_ui/field_desktop_zh_briefing.png) |
| T1.2 | [同坡连续性、厚度和边界](../tests/test_snow_field.gd) 8 项通过，[雪深热图](../snapshots/dev_snow_depth_heatmap.png) |
| T2.8 | [三营址整局回执](balance_dec/README.md) 中首章两局实际展开六项评分、同图重开并核对状态，[晨报](balance_dec/u2_686950_morning_near.png) |
| T2.9 | 当前合同 Android 0.9.1 开局回执，桌面和触控均进入场景，[横屏简报](field_ui/field_phone_zh_briefing.png) |
| V0.6 | [太阳高度、方位和影长](../tests/test_sun_model.gd) 9 项通过，[日轨对照](../snapshots/visual_pass3_sun_cycle.png) |
| V0.8 | [风向接口](../scripts/resources/wind_data.gd) 八方向复核。仅验证方向语义，不代表玩家能识风 |
| V9 | [机位参数](../scripts/resources/tuning.gd) 已入档。施工近景中偏航、正交切换、个人缩放保持断言通过，见[近景](../snapshots/b1_focus_BasicCave.png)。不涵盖所有镜头穿插问题 |
| B2 | 按现行侧移规则，角色距工地 3.8 m，不遮挡，实际位置和碰撞不变，退出复位。见[角色截图](../snapshots/b2_figure_beside_BasicCave.png) |
| B4 | 材料不足不扣除、携带上限、材料堆转移、第四和第五阶段准确扣料有独立断言。[材料堆](../snapshots/b4_site_pile.png)与[远景卡](../snapshots/b3_far_site_card.png) |
| S5 | [S7 路线](S7_20261103.txt) 中 TreeWell、Quinzhee、RockOverhang、FallenLog 都有 COLD 或 SAFE 且有 why 归因。见[树井](../snapshots/s5_tree_well.png)、[雪堆屋](../snapshots/s5_done_Quinzhee.png)、[岩檐](../snapshots/s5_done_RockOverhang.png)、[倒木](../snapshots/s5_done_FallenLog.png)。真人理解仍待 S8 |

### 本轮复测摘录与限制

X1T，Godot 4.3 stable，归档提交独立导出、独立存档。复导后以 SceneTree 逐个调用 tests/test_*.gd 的 run()，七组返回失败数均为零，进程退出码 0。另将 WindData.direction 从 Vector2.RIGHT 每次旋转 45 度，共八次，检查吹向为单位向量且与来向互为相反数。

```text
terrain 6 failures 0
snow_field 8 failures 0
sun_model 9 failures 0
build_session 93 failures 0
game_rules 78 failures 0
night_curve 298 failures 0
warmth 32 failures 0
wind PASS 8
```

[键盘脚本](../tools/input_smoke_test.gd) 已输出的独立检查摘录如下。仅与仓库截图、既有回执和专项结果交叉使用。

```text
PASS the close-up keeps the D8 yaw
PASS the close-up also works in the orthographic view (10.2)
PASS the player's own zoom setting is left alone
PASS the figure does not cover the site, even if the player stood in front of it
PASS this changes looks only: real position and collision stay
PASS the figure is back at the player
PASS short of materials: no progress and nothing spent
PASS what you carried went onto the pile, and the stage used it
PASS stage 4 spends exactly its cost from the pile
PASS stage 5 spends exactly its cost from the pile
```

首次导入缺生成翻译资源，重导无错误。全量回归与键盘测试未取得完整成功结论。迁移测试含故意制造备份失败的场景。指定 390 CSS 的触控测试返回 RESULT PASS，但键盘与触控日志均出现无窗口 dummy 渲染器的空网格错误。本轮不据此认定渲染、性能或整套回归通过。旧版 Android 覆盖安装、U5 新玩家观察、人工 F5、画质门槛及参考图对齐等仍需各自证据。

## 2026-12-27 · 自动复验 6c56d3e3

1.2.0 六组桌面检查复测通过。首次地图查看断言失败，新存档原脚本 2887 项通过，原因待查。公网 APK 摘要匹配。覆盖安装、操作、帧率温升和真人读图待验。

Godot 4.7.2 独立副本。玩法 777、教学 340、自由营地 813、施工 99、风动地图 2190 项通过。常规触控首轮在 no cost to inspect 失败。仅加观测的复跑显示 730/730，随后全新用户目录原脚本通过 235 次点击。保留偶发问题和部分脚本退出时的 ObjectDB 及资源占用警告，不推断持续泄漏。首次公网下载超时，另一路下载 30101756 字节与签名包 SHA-256 一致。以上未增加真机或真人通过数。
