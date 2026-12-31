# ARCHITECTURE_GODOT.md — Godot 4 技术架构与实现图景

[GAME] 《隔脊》1.1.0 每局独立持有 [雪面记录](rebuild/game/snow_memory.gd)。模拟时钟累积降雪量，落脚、采集和火焰在稀疏图块上写入压实、鞋印、火痕和接触时累计降雪量。仅上传近身九块到共享 RGBA8 纹理，按差值在着色器中消退。临时预测不共享写入，留守保留图块，重试重新创建。挖掘按已测地基与工序进度改变地形和人物高度。踩踏和融雪为局部视觉变化，不反向改写探雪读数和热量模拟。

## 《隔脊》独立工程

[组装入口](rebuild/prepare.py)将新工程与指定的旧版人物表现脚本、模型、风声、字体及许可复制到独立目录。根工程由 `rebuild/.gdignore` 隔离。暂停菜单读取[工程配置](rebuild/game/project.godot)的 `application/config/version`。安卓交付时核对 APK 清单里的版本名和递增的 versionCode，记录在[发布验收](CURRENT_STAGE.md)。新入口 [camp.gd](rebuild/game/camp.gd) 处理输入、计时和一次性记分。[episode.gd](rebuild/game/episode.gd) 决定采集、工序、日夜与事件，读取 [balance.tres](rebuild/game/balance.tres) 及[资源默认值](rebuild/game/balance.gd)。[valley.gd](rebuild/game/valley.gd) 和 [hud.gd](rebuild/game/hud.gd) 消费本局状态。Episode 在真实时钟推进时把保暖与衣湿写入 journey，并以 event_minutes 关联事件。预测副本不追加曲线，图表光标和翻页只属于本局界面。[第一关引导](rebuild/game/lesson.gd)从当前 Episode 计算下一步，材料点引用 Balance 中的 lesson_supplies。Camp 负责切换模式、执行动作和保存 lesson_seen。HUD 只绘制本步说明和目标。触屏回放用独立的 ridge-lesson-test.cfg。《隔脊》不加载旧版主场景、关卡导演、夜间评分与玩家记录。触控测试和试玩记录使用不同文件。

[GAME] [选址检查](rebuild/game/siting.gd)处理定向占地、林木支撑、倒木与火位。Episode.site 是构型索引，center() 是本局建设坐标，region_data.camps 提供地图地标、邻近位置的构型建议和原始雪坡参考点。锁定时按采样确定 footing，地面着色器、施工几何和坡道落脚共享标高。外景和夜间切面共用世界、门火位置与地基变换，气象与回热由 Episode 计算。

[GAME] [Basin](rebuild/game/basin.gd) 按种子生成本局地理数据。Episode.region_data 供模拟、地图和渲染共同读取，预测复用地理数据，库存和雪痕独立。标准局直接读默认配置。stands() 生成林缘与远林树干，nearby_stands() 按网格查询风影、支撑和占地所需的邻近树木。换种子重建世界并清空地图纹理，同图重开复用网格。

[GAME] Valley.rest() 将人物和寝具放在施工标高，night_view() 只改变机位和可见部分。powder.gdshader 在剖面打开时临时裁去近侧雪层，岩石与覆雪在视线通道内避让。退回外景或起身后恢复遮挡。野外和夜间共用门火节点与雪面记录。

[GAME] 《隔脊》施工时间由 `Episode.work_minute` 结算。实机 `Camp.construct` 将帧时间累积为游戏分钟，单步模拟 `Episode.build` 也走同一结算路径。`work_span` 和 `work_done` 保留当前工序的工时，`work_part` 保存不足一分钟的进度。`Valley` 用同一份进度驱动日轨与挖掘，`work_plan` 为教学和普通 HUD 预报可达的下一次停工或完工时间。

浅谷与深谷共享地形采样、营址和资源索引。`Episode` 按所选范围初始化库存，`path_to` 以 AStarGrid2D 绕开岩堆核心、指定林缘树干和营地占地。只对地图选路与回营规划路线，直接点地和摇杆保持自由控制。摄像机、探雪、雪面网格和等高线图共用 `elevation`。远景网格仅在活动区之外拉伸。外围林带由固定种子的 `stands()` 生成，渲染、寻路与风影共用坐标。路线估时与移动结算共用 `travel()`，通过线段裁剪计算营地内外里程。野外火以坐标和熄灭时间保存在 `trail_fires`，只影响室外失热。门火使用独立的 `fire_end`。

[GAME] R140 的 `Episode.losses` 返回空气、接触、受风、冷层四项，`net` 加入湿衣并扣除 `target_heat`。实睡、预报和加铺、垒床试算共用这条路径。静态遮挡只在火位、地基、朝向、挡板、抬床或伐树变化时重算，火势与风仍逐分钟更新。HUD 读取 `facts` 和当前相机投影画出热流，观察暂停睡眠推进，关闭后恢复先前视角。堵口由独立事件处理。

[随身手记与山谷图](rebuild/game/trail_hud.gd)是 HUD 的绘制基类，按地图范围缓存双通道高度纹理，`contours.gdshader` 在屏幕空间绘制等高线，地图显示时隐藏 3D 山谷。云杉与白桦共用 `boughs.gdshader`。`WinterLand.stir` 在首次加载及风向改变时调用与角色共用的 `Episode.terrain_cover`，按雪坡与岩堆遮挡分配共享材质。每帧只为各组更新风矢量与具有阻尼的弯曲幅度。顶点以树根为原点变形，不修改挡风坐标。场景控制器处理暂停、切换挑战、路线取消与解锁写入。[声音脚本](rebuild/game/foley.gd)按固定种子合成短 PCM，使用独立的脚步与交互声道。

野外与睡眠共用天亮时刻，首次入睡仅用于睡眠统计与照料。野外过入夜时刻不切场景。`shelter_at` 使用与 [地貌生成器](rebuild/game/winter_land.gd) 共用的林缘、岩堆、枯树和坡面坐标，缓存最近的采样点，伐树时清空。远景树不参与。事件和主动离床保留同一份地图、火势和库存。重试才创建新局并保留摘要。[episode.gd](rebuild/game/episode.gd) 的 `power` 给出火势，`target_heat` 负责热源到铺位的传热，`next_heat` 供实际时钟与睡前预测复用。后续烟囱炉需要独立的设备与室内热源规则。当前仅实现两种门外营火场景。独立运行及测试方法见[试玩说明](rebuild/README.md)。

[GAME] `Episode.entrance_axis()` 同时驱动入口受风、门火和返营点。预览复用行走机位，HUD 用摄像机投影入口与风向。地图用 `path_cost` 累积两段未取整的步行时间，`excursion` 复用采集耗时和背包上限。`pad_trial` 在独立状态上执行加铺和散热推演，`sleep` 保存第一次入睡的比较数据，`tick_clock` 按分钟记录保暖。

[GAME] `winter_camp.gd` 依营址、朝向、进度和加固状态缓存施工雪堤。每条断面取样实际世界高度并沿外缘收低，`powder.gdshader` 在入口局部压低地表，`drift.gdshader` 延展完工洞顶。施工开挖是局部渲染效果，探测与导航仍使用原始坡面和既有占地。睡前使用独立侧剖场景。

## 0.9.4 运行路径与重构边界

归档工程使用 Godot 4.3 Compatibility。以下文件是定位运行行为的入口。后文早期节点草图与命名如有差异，沿实际调用查证。

| 边界 | 现有实现 | 从零实现时建议先固定的输入与输出 |
|---|---|---|
| 本局和世界 | [Main](scripts/main.gd)、[LevelState](scripts/systems/level_state.gd)、[TerrainHeight](scripts/world/terrain_height.gd) | 章、阶、地图编号、种子、装备、规则版本 → 地形、风向、天气、起始时间。重试复用初态 |
| 营址 | [BuildMode](scripts/systems/build_mode.gd)、[ShelterPreset](scripts/resources/shelter_preset.gd) | 地形采样与地物 → 最终锚点、床位、朝向、允许条件和拒绝原因。预览、放置与结算共享落点 |
| 营建 | [GameDirector](scripts/systems/game_director.gd)、[GameRules](scripts/systems/game_rules.gd) | 工序、工具、时刻、体力与库存 → 耗时、扣料、完成部分、等待截止时刻。取消、缺料和重入都要可重放 |
| 过夜 | [NightCurve](scripts/systems/night_curve.gd)、[NightSimulator](scripts/systems/night_simulator.gd) | 铺位快照、天气、燃料及行动序列 → 逐时状态、等待输入的事件、结局、诊断。预览读取同一计算结果 |
| 复盘与存档 | [NightReportText](scripts/ui/night_report_text.gd)、[Records](scripts/systems/records.gd) | 事件时刻、当时库存与铺位事实 → 晨报、一次性记分、下一局初态 |
| 表现与交互 | [TouchControls](scripts/ui/touch_controls.gd)、[营地](scripts/world/shelter_site.gd)、[剖面](scripts/world/shelter_interior.gd) | 操作意图进入游戏逻辑。相机、音效、模型和文字订阅同一状态 |

### 候选实现顺序

旧版 GameDirector 同时管理放置、时间推进、睡眠切换、报告和重开。首轮建议从一张固定世界快照和一串有时间戳的操作开始，先在没有场景树时跑通两条路线。保留一份输入，分别用自动回放和触屏走完，比较每次扣料、时间、最低保暖与解锁结果。界面负责展示、确认及取消。场景只根据已有状态画出工程进度。

- **本局数据**包括世界、已探点、玩家、背包、工地、已装材料、火、当前时钟、夜间事件和待回应动作。等待输入时停止推进。起身再睡延续整夜最低值与消耗，同图重试从初始快照重建。
- **长期数据**包括设置、各章开放进度、地图次数、已学屋型、最好成绩与上次选择。旧版入口为 `user://settings.cfg` 和 `user://records.cfg`。原型用独立存储。若沿用旧档，先只读导入副本，以旧章阶标识映射新场景，保留未映射成绩。失败可退回旧版，重复导入不重复奖励。
- **跨版本复现**同时保存生成器版本与关键地形采样，尤其是种子 686950 两个落点。换引擎或随机算法后先比坡度、雪深、风与步行距离，种子相同也可能生成不同地形。
- **旧营开局**建议在基本重试通过后增加预置初态，显式记录已有结构、破损位置、库存归属与天气转折。避免把第二天的初态写成一串隐式首夜奖励。

脚本对照见 [tests](tests/) 与 [tools](tools/)。重构方案仍待试验，归档版规则、数值与回放口径见[核心玩法](CORE_GAMEPLAY.md)。

> **引擎版本定位**：Godot 4.x（2026-11-04 起桌面和网页都默认 Compatibility，用户决定：弱集显上比 Forward+ 流畅约 50%，也让各平台画面一致）  
> **核心渲染模型**：移轴透视 3D（默认，D8；正交等距为 V 键备用）+ 2D CanvasLayer HUD · Godot **4.3 stable** · Forward+（Vulkan）
> **修订**：2026-11-01（§1–§4 按实际代码更新；标 *规划* 的条目尚未实现）  
> **参数标注规范**：`[REAL]` 现实规律 | `[GAME]` 机制抽象 | `[TUNE]` 调参基准

---

## 手机网页版（2026-11-03）

`TouchMode`（`scripts/systems/touch_mode.gd`，纯逻辑）判定触屏、改写键盘提示、按情境给按钮表和布局；`TouchControls`（`scripts/ui/touch_controls.gd`）跟踪手指、绘制、把动作和按键交给现有输入（`Input.action_press`、`Viewport.push_input`），不新增玩法入口。发布：`tools/deploy_web.sh`。测试：`tools/touch_smoke_test.gd`（CI）、`tools/web_phone_test.js`（真实浏览器）。

## 1. 工程文件目录规范 (Project Structure)

```text
wild/
├── project.godot                     # 主工程配置（FSR 0.67 渲染缩放、阴影 4096、输入映射）
├── scenes/
│   ├── main.tscn                     # 顶层集成场景（只由主控 Agent 修改）
│   ├── world/blockout_terrain.tscn   # 地形 + Scenery + Forest + FarTerrain
│   ├── player/player.tscn            # CharacterBody3D + 拼装角色 + 探针射线
│   ├── camera/camera_rig.tscn        # 相机云台（移轴 / 正交）
│   └── ui/                           # hud.tscn、hud_warmth.tscn、shelter_cutaway_panel.tscn
├── scripts/                          # 见 §4.4
├── shaders/                          # 见 §4.2
├── resources/                        # tuning.tres（SSOT）、default_wind.tres
├── tests/                            # headless 逻辑测试，入口 run_all.gd
├── tools/capture_snapshot.gd         # 窗口模式实机截图
└── snapshots/                        # 里程碑与过程快照
```

---

## 2. 场景与节点架构 (Node Tree Hierarchy)

### `res://scenes/main.tscn` 顶层节点结构（现状）：

```text
Main (Node3D) [main.gd]
├── WorldEnvironment [atmosphere_setup.gd]   # Sky shader、ACES、泛光、SSAO、雾；组 sun_receivers / lens_receivers
├── SunLight (DirectionalLight3D)            # 方向 / 颜色 / 强度由 WeatherController 按 SunModel 驱动
├── WindParticles [wind_particles.gd]        # 方向读 WindData.get_blow_direction_3d()
├── BlockoutTerrain [blockout_terrain.tscn]
│   ├── (TerrainMesh + TerrainBody)  [terrain_builder.gd]     # 100×100 m 高度场，组 sun_receivers
│   ├── Scenery   [scenery_builder.gd]       # 8 个生态小岛、交互枯木圈、脚印链；组 occlusion_fade
│   ├── Forest    [forest_scatter.gd]        # 密林 / 枯立木 / 岩石 MultiMesh（25 m 分块）；组 occlusion_fade
│   └── FarTerrain [far_terrain_builder.gd]  # 地图外远景谷 / 远山 / 远景林（110 m 分块），无碰撞
├── ShelterCutaway (隐藏) / CampfirePot      # 世界内雪洞位置占位、篝火锅
├── Player [player.tscn] + WarmthController
├── CameraRig [camera_rig.tscn]              # 跟随玩家；每帧推送 lens / occlusion focus
├── WeatherController                        # 时钟、太阳（SunModel）、天气信号
└── HUD [hud.tscn]                           # 环境卡、体温卡、罗盘、世界标签、雪洞剖面面板（独立 SubViewport）
```

**跨节点通信约定**：
- 时间与大气 = **`AtmosphereState`**（V7，`scripts/systems/atmosphere_state.gd`）：`WeatherController` 唯一写入（组 `weather`），天空 / 环境光 / 雾、雪面、罗盘、降雪、头灯订阅 `changed` 或每帧读取（`AtmosphereState.of(tree)`）。
- 其余视觉推送用节点组：`lens_receivers.set_lens(...)`（天空镜头修正）、`occlusion_fade.set_focus(pos)`（遮挡镂空）、`occlusion_fade.set_section(on, point, normal, radius)`（剖面切开：进入庇护所、树井特写，由 `GameDirector._update_section` 推送）。

---

## 手机网页版（2026-11-03）

`TouchMode`（纯逻辑：是否启用、提示改写、按情境的按钮表、布局）+ `TouchControls`（手指、绘制、竖屏）。按钮只发现有的动作和按键，和手柄 `GameInput` 同一思路，玩法规则不知道输入来自触屏。网页版固定用兼容渲染器，3D 按固定高度缩放（`GraphicsSettings.COMPAT_3D_HEIGHT`）。`web/phone_head.html` 由 `tools/deploy_web.sh` 注入页面；游戏数据按内容哈希命名，避免手机缓存旧版。

## 3. 核心子系统技术设计 (System Specifications)

### 3.1 相机云台（移轴透视为默认，D8）
- **TILT_SHIFT**：`PROJECTION_FRUSTUM`。rig 俯仰 0°、偏航 135°；`size = 2·near·tan(fov/2)`，`frustum_offset.y = lens_shift·near·tan(fov/2)`（负值 = 镜头下移）。
  相机在 rig 局部 `(0, d·sinθ, d·cosθ)`，θ 由"玩家在画面 58 % 高度"反算，所以玩家位于光轴下方而竖线不汇聚。景深用 `CameraAttributesPractical`。
- **ORTHO**（V 键）：`PROJECTION_ORTHOGONAL`、俯仰 -38°、沿 rig 本地 +Z 后移 40 m、far 200。
- **滚轮**：只在移轴模式下推拉距离（0.45–2.6 倍）。
- **输入映射**：`player_controller.gd` 用当前相机前向的偏航角旋转输入向量（**不再写死 45°**）；罗盘同理。
- **每帧推送**：`_push_lens()` → 天空镜头修正；`occlusion_fade.set_focus(玩家位置)` → 遮挡镂空。

### 3.2 探针测深系统 (Snowpack Probing System)
- **采样方案**：
  - 地形网格区域赋予 `metadata["snow_depth"]`：
    - 深雪坡设置 `metadata["snow_depth"] = 2.15`；
    - 浅雪平原设置 `metadata["snow_depth"] = 0.65`；
  - 探针向落点发射射线采样，命中后触发信号 `probe_activated(world_pos, depth)`；
  - `MainLevel` 调度器通过 `camera.unproject_position(world_pos)` 将 3D 碰撞点实时映射到 2D 屏幕坐标，由 HUD 弹出微标签。

### 3.3 时间、太阳与连续暮光（`SunModel` + `WeatherController`）
- **`SunModel`**（`scripts/systems/sun_model.gd`，纯函数，`tests/test_sun_model.gd` 覆盖）：由纬度、赤纬、正午分钟算太阳高度角 / 方位角 / 世界方向、日出日落时刻、单位高度影长。参数在 Tuning `Sun` 组（`[REAL]`）。
- **`WeatherController`**：时钟从 `Tuning.start_minutes` 起按 `time_scale` 推进；每帧用 `SunModel` 设置 `SunLight` 的朝向（`Basis.looking_at(-to_sun)`）、颜色（低角度暖橙 → 高角度白金）、强度（日落后归零、关阴影），并向 `sun_receivers` 推送太阳方向。日落时刻由模型算出，HUD 不再写死。
- **`[GAME]` 连续衰减**：日落后不触发硬惩罚；能见度、温度、风寒持续恶化，玩家在"摸黑赶工"与"提前钻洞"之间权衡（玩法效率衰减仍待接入）。

### 3.3b 大气与天空（现状 + V7 规划）
- **现状**：`atmosphere_setup.gd` 建 `Environment`（Sky shader、ACES、泛光、SSAO、雾）；`set_sun_dir` 随太阳高度调环境光与雾；`set_lens` 把移轴镜头参数传给天空 shader。
- **已实现（V7）**：`AtmosphereState` 是时间与天气的唯一数据源（时刻、太阳方向 / 高度 / 方位、昼夜系数、傍晚降雪强度）。后续云量 / 暴风雪只在这里加字段。
- **约束**：远景雾色接近天空地平线色；不得为构图把太阳挪到假方位（D9）。

### 3.4 6 维可解释夜间模拟 (Night Review System)
纯逻辑无状态评估器 `NightSimulator.gd`，输入庇护所几何与施工指标，产出 6 项 0-100 分及自然语言归因复盘。
> 待办（T2.7b）：增加倒棚 + 反射火分支（备柴能否烧到天亮、反射墙、棚背朝向），见 `CORE_GAMEPLAY.md` §6。顶厚阈值已按调研改为 0.3 / 0.45 m。

```gdscript
class_name NightSimulator

static func evaluate_shelter(
    shelter_type: String,         # "RaisedCave", "BasicCave", "SnowTrench", "None"
    wind_angle_diff: float,       # 入口朝向与迎风方向夹角 (0度迎风, 180度背风)
    has_cold_pit: bool,           # 是否挖出沉降冷气槽
    has_vent: bool,               # 是否插设可伸缩通风管 (Telescopic Vent)
    vent_snow_clogged: bool,      # 夜间降雪是否部分遮蔽通气管
    bedding_quality: float,       # 地面垫层质量 (0.0=无垫层, 1.0=厚松针干草)
    roof_thickness_meters: float, # 顶部雪层厚度 (m)
    completion_ratio: float       # 施工完成度 (0.0 - 1.0)
) -> Dictionary:
    # 返回：
    # {
    #   "outcome": "SAFE" / "COLD" / "DANGEROUS",
    #   "outcome_title": "SURVIVED COZY" / "SURVIVED HYPOTHERMIC" / "PERISHED IN FROST" / "SUFFOCATED",
    #   "scores": { thermal_protection, ventilation, wind_protection, ground_insulation, structural_safety, completion },
    #   "notes": [ "西风 32 km/h，入口偏向西北造成风冷侵入...", "高床与冷空气槽改善了睡眠区热环境...", ... ]
    # }
```

### 3.5 核心体温管理 (0–100 Body Warmth)、微地形避风与生火回暖系统 (Tactile Survival Systems)

1. **实时核心体温控制器 (`WarmthController` — `0.0 .. 100.0`)**
   - **唯一生存数值**：`body_warmth: float = 100.0`（`100` 为状态最佳，`0` 为冻僵失温）。
   - **每帧更新公式**：
     $$\Delta W = \left( R_{\text{fire}} + R_{\text{shelter}} - R_{\text{cold\_env}} \times (1.0 - \text{windbreak\_factor}) \times (1.0 - \text{clothing\_mitigation}) \right) \times \Delta t$$
     - **寒冷下降 (`R_cold_env`)**：随时间接近黄昏/入夜及风速升高而加剧（迎风暴露区约 `-1.2/s`）；
     - **微地形避风减免 (`windbreak_factor`)**：躲在倒木树根凹窝、巨石背风面或初挖雪坑内可减免 `65%–75%` 风寒流失（降至约 `-0.35/s`）；
     - **额外衣物减缓 (`clothing_mitigation`)**：穿戴备用防风保暖层或在篝火旁烘干内衬后，额外减缓 `25%–50%` 下降速率；
     - **庇护所保温/自发热回升 (`R_shelter`)**：进入已成形的雪庇护所内部时，阻断外界风寒，依庇护所完备度（雪沟/基础雪洞/高床+松针垫层+冷气槽）实现**体温保持（`0.0/s`）或缓慢回升（`+0.3 ~ +0.6/s`）**；
     - **火源与热饮回升 (`R_fire`)**：处于燃烧的篝火暖光半径内时体温快速回升（`+2.5/s`）；用 `CampPot` 融雪烧水饮用立即恢复 `+15.0` 体温并赋予短时抗寒 Buff。
   - **区间联动**：
     - `70..100`：作业效率 `1.0`；
     - `35..69`：轻度受寒，作业效率 `0.75`，呼吸白气加密；
     - `1..34`：失温警告，作业效率 `0.5`，角色发抖、屏幕边缘结霜；
     - `0`：触发白天失温结算；入夜时的 `body_warmth` 直接作为 `NightSimulator` 过夜模拟的初始体温起点。
2. **微地形避风采样与声学滤波 (`WindExposureSensor` + `AudioBus` LowPass)**
   - **空间采样**：`SnowField.lee_factor(pos)` 结合角色朝向风源方向的短距离射线 `WindBlockRay`（检测巨石、翻倒树根 `RootBall`、雪墙或雪洞腔体碰撞盒），实时计算角色当前暴露度 `exposure ∈ [0.0, 1.0]`（即 `windbreak_factor = 1.0 - exposure`）。
   - **总线联动**：
     - `AudioServer` 的 `WindBus` 挂载 `AudioEffectLowPassFilter`，截止频率 `cutoff_hz` 由 `exposure` 驱动（暴露时 `8000 Hz` 呼啸尖锐 $\rightarrow$ 树根后/进洞后平滑降至 `450–800 Hz` 沉闷包裹感）。
     - 角色控制器与动画状态机读取 `exposure` 与 `body_warmth`：暴露或低体温时触发缩肩发抖 Blend、急促呼吸白气粒子；避风或回暖时切换为放松姿态。
3. **三步生火与树冠落雪判定 (`CampfireController`)**
   - **状态机**：`UNLIT` $\rightarrow$ `TINDER_SPARK`（打火石刮擦，检测当前 `exposure` 是否超标）$\rightarrow$ `KINDLING_GUARD`（火苗初起，若遇 `WeatherController.is_gusting` 需按住交互键挡风，否则火苗值衰减归零）$\rightarrow$ `BURNING`（投入干柴，点亮 `OmniLight3D` 2700K 暖光与火焰粒子，为范围内玩家提供 `+2.5/s` 体温回升与衣物烘干）$\rightarrow$ `BOILING_WATER`（架上 `CampPot` 融雪烧水，完成后立即 `+15.0` 体温并置 `pre_warmed = true`）。
   - **树冠落雪危险（Tree-Snow Hazard）**：篝火点燃进入 `BURNING` 时，向上发射垂直检测射线；若命中挂雪低矮针叶树冠（`has_meta("canopy_snow")`），升温数秒后触发树冠落雪粒子，强制将火势压回微弱或扑灭，并弹出归因提示。
4. **45° 雪洞剖面视图与 5 阶状态显隐 (`ShelterCutawayRig`)**
   - 不使用高风险的实时 CSG 布尔网格挖孔，而是采用**“模块化分阶段网格 + 朝向相机的剖切 Shader（`cutaway.gdshader`）”**：
   - 雪洞预制件内含 5 个子网格组：`Stage1_Cavity`（主腔体与入口隧道，进入即锁住体温不降）、`Stage2_ColdPit`（下沉冷气坑 + 冷流线 Decal/Mesh）、`Stage3_Bedding`（松针垫层 + 睡袋，开启洞内体温缓慢回升）、`Stage4_Vent`（穿顶伸缩管 + 排气粒子）、`Stage5_Lantern`（2700K 暖光烛灯 + 洞壁次表面散射材质参数激活）。施工进度每完成一阶，立即激活对应子节点与音效。

---

### 3.6 程序化植被与渲染性能约定
- 植被 / 岩石用 `MultiMeshInstance3D`，并通过 `ForestScatter.add_chunked()` **按空间分块**（地图内 25 m、远景 110 m）——整图一块的 MultiMesh 永远无法被视锥 / 阴影级联剔除。
- 远景林使用低面数变体（`SpruceMesh.build(..., spikes = 6)`），不投影。
- `project.godot`：FSR 渲染缩放 0.67、软阴影质量 1；阳光阴影距离 90 m；雪洞剖面 SubViewport 每 4 帧重绘一次。
- 基线（Intel UHD 620，1080p）：约 13 FPS。**新增视觉特性需在回执中报告 FPS 变化**；画质档位见 V2、底线见 D11。

### 3.7 已知 Godot 4.3 引擎坑（已规避）
| 现象 | 规避 |
| :--- | :--- |
| 天空背景按对称视锥重建 `EYEDIR`，忽略 `Camera3D.frustum_offset` → 太阳 / 地平线画错高度 | 相机 rig 推送真实镜头参数，`sky_backdrop.gdshader` 在非 cubemap pass 按屏幕 UV 重建视线 |
| 天空 shader 读 `LIGHT0_DIRECTION` 拿不到值 | 太阳方向作为普通 uniform 经 `sun_receivers` 组推送 |
| `project.godot` 的 `[shader_globals]` 在 `-s` 脚本模式（截图 / 测试）下不生效 | 不用 global uniform，改用节点组推送 |
| 新增 `class_name` 脚本后，其它脚本报 "Identifier not declared" | 先跑一次 `godot --headless --path . --import` 刷新全局类缓存 |
| unshaded 材质的 `ALBEDO` 是线性空间（0.2 显示约为 sRGB 0.48） | 在线性空间选色（见 `cutaway_sdf.gdshader` 注释） |
| `discard` 同时作用于阴影 pass | 用 `PROJECTION_MATRIX[3][3] > 0.5`（正交 = 平行光阴影）跳过 |

---

### 3.8 游戏循环层（M2，2026-11-01）
- **`GameDirector`**（`main.gd` 运行时创建）：状态机 BRIEFING → PLAYING ⇄ PAUSED → NIGHT_FADE → REPORT；输入（B / F / N / Esc / F10 / Enter / R）；每帧把暴露度、庇护等级、火源写入 `WarmthController`（`auto_update = false`）与 `AmbientAudio`；动作通过 `_skip(minutes)` 跳进游戏时间并按劳作系数结算体温；入夜时组装 `NightSimulator` 输入并用 `NightReportText` 生成英文报告。
- **规则**：`GameRules`（纯函数，`tests/test_game_rules.gd`）——移动阻尼、探针分类、入口风向夹角、暴露度（背风坡 + 树根 + 林木）、生火判定、提示文案、作业效率。
- **交互**：`Interactable`（组 `interactables`，handler / prompt_fn）+ `InteractionController`（最近目标、按住进度、淡橙圈）。
- **世界对象**：`ResourceSpawner`（资源与树根挡风物，并给森林 / 场景里全部立枯木挂采集点）、`ShelterSite`（持有 `ShelterBuilder`，5 阶外观 + 每阶材料）、`BuildMode`（预览与校验）、`Campfire`、`Footprints`、`Snowfall`、玩家头灯。
- **UI**：`GameUI`（代码构建：提示、背包、消息、建造面板、简报、暂停、黑屏、报告）；`WorldCallouts` 动态引线标签 API（优先级 + 屏幕空间避让 + 标记保护区；`set_marker` 只画环不放卡）；庇护所状态在 `GameUI.set_shelter_card`，简报之外的细节在 `[I]` 情报面板（`GameUI.set_intel`，含野外手册）。
- **简报与地图加载**：章/阶/换图只更新 LevelState、天气/装备元数据和简报控件；背景是已有世界，不是新地图实测预览。开始时进入 `LOADING`，先绘制反馈再重建一次场景；一次性 `LevelState.start_on_load/full_day_on_load` 让新场景直接按选项开始并清空标记。不能在箭头回调重新生成森林、地形或碰撞体；简报缓存必须同步更新标题、选中态与地图编号。
- **夜间自由行动**：`PLAYING` 表示可移动的世界状态，包含夜晚；`NIGHT` 仅表示睡眠快进。日落不夺取控制权。`GameDirector` 保存离床段的 NightCurve 与世界时间/最低保暖值；`NightCurve.resume()` 接续同一夜的时间、曲线、统计及各庇护所隐患，环境和燃料取新睡点。世界已结算的暴露和烧火不得在恢复时重复扣除。睡点附近的实际火堆由 `_night_fire` 关联，其他火独立燃烧；起床结清该段备柴消耗。天亮或失温倒下进入报告并关闭世界控制。
- **设置**：`GraphicsSettings`（F10，`user://settings.cfg`）。
- **角色**：`HikerVisual` 加载 `assets/models/char_survivor.glb`（`tools/blender/build_hiker.py` 生成；Godot 导入会去掉 `-loop` 后缀，循环在代码里设置），`PlayerController.set_motion` 驱动 Idle / Walk / Probe / Dig。2026-11-07 第二版：放样 + 倒角 + 平滑着色（约 6.6k 面），毛领兜帽、护目镜、脖套、胸袋拉链、雪套、皮靴、带顶包 / 前袋 / 压缩带 / 雪铲 / 防潮垫的红背包；骨骼名和动作名不变。颜色偏亮：游戏镜头朝午后太阳，角色总是逆光。
- **庇护所模型**：`tools/blender/build_shelters.py` 为八种预设各生成两个文件到 `assets/models/shelters/`：`<Preset>.glb`（外观，每个部件一个节点，名字 `s<a>_<b>__<部件>` = 第 a..b 阶段显示；材质按名字换成游戏的雪 / 木 / 枝条材质，`ShelterSite._model_visual`）和 `<Preset>_section.glb`（完工后沿入口轴线切开的那一半，切面单独材质，光照烘进顶点色，`ShelterInterior` 不受光直接画）。坐标全部按 Godot 工地局部坐标建模（+Z = 入口），`ENTRANCE_DIST`、`MODEL_VIEW`（人躺的位置、剖面相机）与模型尺寸对应。没有模型文件时退回旧的程序化外观。重新生成：`blender --background --python tools/blender/build_shelters.py -- assets/models/shelters`；看效果：`godot --path . --resolution 1280x720 -s res://tools/shelter_gallery.gd -- --out=<目录>`。
- **帐篷网格**由 `tent_canvas.gd` 在搭建阶段生成。布面、门襟、杆件、拉绳与地钉合用一个网格表面，落点采样营址地面。卧具和火盆由 `ShelterSite` 随施工进度放置。外观回归入口为 `tools/shelter_orbit_review.gd`，可按相同视距对照入口与背侧。
- **本地化**：`localization/messages.csv` 是唯一译文源（keys/en/zh），Godot 导入为 Translation 资源并由 `TranslationServer` 管理；`Loc.t("…%d…") % n` 是显示入口，触屏提示在翻译后改写。保留英文源串作键；新增语言加列并登记资源与支持列表。`[L]` 切换并存 `user://settings.cfg`，首次跟随系统语言，未知语言/消息回退英文。`tests/test_loc.gd` 检查重复键、空译文、导入等价、占位符类型与顺序、调用覆盖和动态标题；`tools/translation_audit.gd` 可单独运行。CSV 导入不压缩以便审核工具枚举同一份引擎资源，禁止编辑生成的 `.translation`。
- **移动端功耗**：`GraphicsSettings` 使用 `Tuning.Mobile Power` 的帧率、分辨率与阴影预算；手机默认游玩 30 FPS、简报/暂停/报告 15 FPS。后台冻结场景树、停止渲染并静音，返回恢复原状态；物理保持 60 Hz。报告停止绘制被覆盖的主世界；入睡剖面只抓一帧，不遗留 `UPDATE_ALWAYS`。桌面可用 `--mobile-profile` 验证同一路径；这不等同真机温度验收。
- **输入**：键盘为主；`GameInput.ensure_joypad()` 把手柄摇杆 / A / X 写进 InputMap，其余手柄键经 `GameInput.joy_to_key()` 转成等价键盘键。最好记录在 `Records`（`user://records.cfg`）。
- **山谷轮换**：`TerrainHeight.SEED` 是静态变量（默认 7 = 测试基准）；`GameDirector._restart()` 在重载场景前切到 `VALLEY_SEEDS` 的下一个。只改噪声起伏与雪深分布，不改迎风坡—脊线—背风坡结构；所有建造器在 `_ready` 时读取，所以必须在重载前设置。
- **启动守卫**：窗口在载入后会重建一次 swapchain；`GraphicsSettings` 与粒子（组 `deferred_particles`）都在第 30 帧后才应用 / 发射，避开引擎原生崩溃（见 todo.md）。
- **致谢与许可**：暂停菜单 [C]，Godot MIT 文本来自 `Engine.get_license_text()`；随包字体许可在 `assets/fonts/`。
- **QA**：`tools/playtest_bot.gd` 用 GameDirector API 跑 8 种策略，打印结局与 6 维分数（平衡回归）。

### 3.9 关卡阶梯（D12 / D13：L1–L5、S1–S4、S6 已实现）

- **`LevelDef`**（`scripts/resources/level_def.gd`，`Resource`）：`id`、课题文案键、`start_minutes`、天气池（权重）、`wind_speed_offset_kmh`、`snow_depth_scale` / `snow_contrast`、`snag_density_scale`、`wind_rotation_choices`（或抖动范围）、`target_presets`（只给机器人与报告文案用，不限制玩家）。实例在 `resources/levels/level_01.tres … level_05.tres`；自由模式 = `level_free.tres`（全部为现有默认值）。
- **`LevelState`**（静态，同 `TerrainHeight.SEED` 的生命周期）：当前 `LevelDef` + 本局种子 + 抽取结果（山谷、风向旋转、天气、第 5 关雪深档位）。**必须在重载 `main.tscn` 之前设置**，因为地形、雪深场、森林、雪枕、资源都在 `_ready` 时构建。
- **读取方**：`TerrainHeight.snow_depth_at`（静态 `SNOW_SCALE` / `SNOW_PATCHINESS`，`SnowField` 与所有调用者自动跟随；值为 1 / 0 时原样返回）、`TerrainHeight` 与所有散布器（布局旋转：统一在"地图坐标 ↔ 世界坐标"处转换，不在各脚本里各自旋转）、`WeatherController`（天气池、开局时间、风速）、`ResourceSpawner`（枯木密度）、`GameDirector`（解锁、记录、简报 / 报告文案）。
- **入口**：`MainLevel._init` 读 `--level=N [--seed=S]` 调 `LevelState.begin`，再 `LevelState.apply_world()`；未进入关卡时一切保持旧行为（山谷按重开轮换、天气按 Tuning 抽取）。关卡模式下 R 重开 = 同一关新种子。`WeatherController.day_start_minutes` 是本局开局时刻（报告时间线读它）；`wind_offset_kmh` 叠加在风速上。
- **进度与选择（L4）**：`Records`（`static var path`，默认 `user://records.cfg`）存 `[progress] highest_unlocked / last_level` 与每关最好记录；`Records.default_level()` 决定开局关。`LevelState.auto_begin`（默认 true）让真实游戏总在关卡模式；**测试工具（playtest_bot / input_smoke_test / capture_snapshot）设为 false 保留固定基准，且把 `Records.path` 改到测试文件**——任何新工具 / 测试都不得写玩家的 `records.cfg`。fuzz_test 走关卡模式（关卡与种子来自 `--seed`）。选择关卡仅更新 `LevelState` 与简报；确认开始后才 `reload_current_scene`（见简报与地图加载）。
- **地图坐标 vs 世界坐标（L3）**：`TerrainHeight.ROTATION_DEG`（90° 倍数）。`height_at` / `snow_depth_at` / `lee_factor_at` 先 `to_map()` 再算，所以地形网格、探针、散布、雪枕、远景边缘自动跟随；`gradient_at` / `normal_at` / `slope_at` 由 `height_at` 差分得到，也自动正确。**脚本里写死的坐标一律是地图坐标**，使用时 `TerrainHeight.to_world()` / `to_world3()`：出生点、固定枯木、树根、场景群落、脚印链、`KEEP_OUT`、剖面雪洞原点。视野走廊起点随出生点旋转，方向（相机前方 / 落日）不转。新加写死坐标时必须遵守，否则旋转后会落在错误的坡上。
- **本图事实（L5）**：`SnowField.map_facts(tuning)` 2 m 网格采样可玩区，返回最深雪与各 D5 区间面积，按（山谷, 倍率, 斑驳度, 旋转）缓存。报告文案、教训只引用它，不写死数字。`LevelState.target_presets()` 给出本局目标路线（第 5 关随雪深档位）。
- **第一章教学配置（0.3）**：`LevelDef.main_stages` 持有 `ChapterStage`（课题、引入/目标庇护所、开局分钟、难度）；空数组沿用原十阶。调用 `main_stage_count/chapter_gate/stage_profile/lesson/introduced_presets/is_optional`，不要把 `STAGES=10` 当作主线长度，它只是历史 ID 上限。第一章前三个资源为主线，旧 4–10 为可选挑战，`unlocks_after` 在第三关开放下一章及挑战。UI 复用上下箭头和阶段行，报告继续优先去下一章。
- **0.3 存档迁移**：`Records.CAMPAIGN_VERSION=2`；成功写入 `.pre-v03` 后才保存迁移标记。保留老阶段键、地图计数、成绩与选择，旧进度证明通过第三阶者开放第二章和全部挑战；备份失败不覆盖源存档。
- **构建暂存**：APK 默认输出 `~/work/local/stage/winter-shelter/android`（`APK_OUTPUT_DIR` 可覆盖），Web 导出为同级独立临时目录（`WINTER_STAGE_ROOT` 可覆盖）；网页与 APK 导出串行执行，均校验错误日志，保留已发布 APK 供回滚。
- **章节 × 阶（S3）**：`LevelState.begin(章, 种子 = -1, 阶 = 1, 第 k 张图 = 0)`；种子 < 0 时 = `stage_seed(章, 阶, k)`（固定图）。`roll_for(def, seed, 难度)` 额外给出 `recipe`（TerrainRecipe）、`night_temp_offset_c`、`rootball_bonus`、`difficulty`；`apply_world` 写入 `TerrainHeight.RECIPE` 与 `MapLayout.DIFFICULTY / ROOTBALL_BONUS`。解锁是纯函数 `LevelState.unlocks_after(章, 阶, 结局)`，进度在 `Records.chapter_progress / record_stage_result / map_index / next_map / default_selection`。`LevelState.target_presets()` 对 storm_mix 按 `SnowField.map_facts` 实测选。报告要点 `NightReportText.level_takeaway(theme, …, ctx)`。
- **可玩的夜晚模型（D14 / N1）**：`NightCurve`（`scripts/systems/night_curve.gd`，纯逻辑）。`NightCurve.new(night_input, tuning)` → 反复 `step()`（返回事件 id，游戏暂停）→ `available_actions()` / `act()` → `result()`（结局、最低 / 结束体温、醒来次数、睡眠质量、曲线、时间线、靴子冻没冻）。保护度 = `NightSimulator` 6 维（不含空气）在"无火、无暖身、干衣"下的加权平均；所以 NightSimulator 仍是"为什么失温"的事实来源。`NightCurve.run(input, t, "sleep"|"smart")` 给测试 / 机器人用。N2–N4 接入游戏前，游戏仍用旧的一次性结算。
- **地形配方（S1）**：`TerrainRecipe`（`scripts/world/terrain_recipe.gd`）：`shape`（ridge_valley / basin / lakeshore / cliff_band）、`roughness`、`tree_density`、`feature_i`（脊 / 岸 / 崖在规范帧网格中的位置）、`feature_h`。`TerrainHeight.RECIPE` 静态持有，`_height_from_grid` 按形态分派，`_lee_band` 给出形态的背风积雪带；`is_lake_at()` 湖面判定（地形网格顶点色 G 通道 = 湖面遮罩，shader 画冰）。默认配方与 S1 之前的地图逐位一致（`tests/test_terrain_recipe.gd` 的参考值）。开发参数 `--shape= --rough= --trees=`（`MainLevel._init`）。`SnowField.map_facts` 缓存键含配方。S3 前关卡都用默认配方。
- **地物布局（S2）**：`MapLayout.get_layout()`（`scripts/world/map_layout.gd`）返回本图的出生点、交互枯木、树根盘、生态小岛、脚印链、剖面原点、避让圆（世界坐标），按（山谷, 配方, 旋转, 雪深旋钮）缓存。默认配方返回旧坐标（经 `to_world`），其它配方按规则在真实地形上挑选。`MainLevel`、`ResourceSpawner`、`ForestScatter`（避让圆 / 视野走廊起点）、`SceneryBuilder`、`ShelterCutawayRig` 都从这里读。**新增任何"放在某处"的东西都必须走 MapLayout，不得写死坐标。**
- **风向旋转**：`WindData` 的来向 = 基础来向 + 旋转角；所有用 `get_blow_direction_3d()` 的地方自动跟随。太阳（`SunModel`）不旋转。
- **测试**：`tests/test_levels.gd`（种子可复现、抽取在范围内、解锁规则）；`tools/playtest_bot.gd -- --level=N --seed=S`。


### 3.10 建造特写与工地会话（D16，B1–B3 已实现，B4 未做）

> 与下文的差异：不躲树——`view_clear` 只查地形，镜头与工地之间的树由 `set_focus_fade`（放大 `occlusion_radius`、`occlusion_strength` → 1）完全镂空；`ResourceSpawner` 的立枯木以前没收到焦点，现在加入 `occlusion_fade` 组。阶段成本还在 `ShelterSite.STAGE_COSTS`，迁移属于 B4。

- **BuildSession 状态**：`PLACING → FOCUSED ⇄ PAUSED → COMPLETE`。`PLACING` 由现有 `BuildMode` 负责；工地创建后进入 `FOCUSED`；`PAUSED` 只表示“退回远景、工地保留”，不是取消；`COMPLETE` 后短暂停留并回到玩家跟随。同一时间只允许一个未完成 `ShelterSite`。
- **相机**：`IsometricCameraRig` 增加 `focus_target`、`focus_offset`、`focus_zoom`、`focus_blend` 与 `set_focus()/clear_focus()`。特写只覆盖 target 与距离，保留 D8 的 yaw / pitch / 移轴参数与 `_zoom`；退出后恢复玩家 target 与用户缩放。正交模式用 `camera_size × focus_zoom`，移轴模式用 `tilt_shift_distance × focus_zoom`。
- **角色遮挡（硬规则）**：特写时计算工地 / 入口的屏幕包围盒；若 `HikerVisual`（含背包）与它相交，优先用镜头侧向偏移把角色移到画面边缘；仍相交时对角色模型做淡出 / 抖动 / 暂时隐藏。**只改外观，不改碰撞、玩家位置、输入或 `PlayerController` 状态**；退出特写、材料暂停、完成时恢复。`occlusion_fade` 的 focus 在特写时设为工地。
- **相机避让**：树井 / 密林 / 雪沟需要相机与树冠、树干、地形的最小距离或推近避让；不能用穿过树冠的机位。
- **材料暂停**：在 `_on_build_stage()` 的阶段边界检查 `inventory.has_all(cost)`；不足时不扣料、不推进、显示缺口与 `Step back & gather`，由玩家按 `B` / `Esc` 退出特写。工地进度与 `ShelterSite` 实例保留；回来后按 `E` 继续。不做半阶段材料进度。
- **UI**：`GameUI` 增加 Build Focus 面板与未完工 Site Card；`WorldCallouts` 只保留工地环 / 箭头标记，特写时隐藏探索标签。已完工继续用现有 `set_shelter_card`。
- **数据**：阶段材料从 `ShelterSite.STAGE_COSTS` 迁到 `ShelterPreset` / `Tuning` 的 `[GAME]/[TUNE]` 字段；目标是一次携带只够 2–3 个阶段，完整庇护所约 2–3 趟，具体值由平衡测试定。
- **测试**：headless 覆盖阶段成本、材料不足不扣料、暂停 / 恢复、第二工地禁止、完成；1280×720 特写截图覆盖四类庇护所，并断言角色 / 背包不与工地屏幕包围盒相交。

## 4. 全量开发资源清单 (Complete Asset & Resource Manifest)

> 本清单直接对齐参考图 *North Star v0.1* 的全部视觉、听觉与程序要素，作为建模、美术、Shader、音效与代码的真实生产指导单。

### 4.1 3D 模型资源清单 (`assets/models/`)

所有模型遵循 **Stylized Low-Poly + 柔和倒角法线** 风格；树木与岩石可通过旋转/镜像复用。

> **现状（D10）**：云杉、枯立木、岩石、远景已由程序化网格（`SpruceMesh` / `PropMeshes`）+ `snow_cover.gdshader` 实现，下表中这些条目降为"需要时再替换"。**Blender 优先做角色 `char_survivor.glb` 及动画（V4）**，其次是终版雪洞内饰与工具。导入的 `.glb` 一律套 `snow_cover` 自动积雪；云杉的偏冠方向必须与 `WindData` 下风方向一致。

| 分类 | 资源名称 | 规格与子部件要求 | 用途与对应里程碑 |
| :--- | :--- | :--- | :--- |
| **角色与挂件** | `char_survivor.glb` | 穿防寒连帽冲锋衣角色（约 1500–2500 面），绑骨含：平地走、深雪跋涉、缩肩发抖、蹲下探雪/护火、挥斧、铲雪、坐姿烤火 | M1 胶囊代理 → M2 低模 → M4 终版 |
| | `prop_backpack_red.glb` | 标志性红色登山包，预留 3 个外挂插槽：`slot_wood`（绑木柴捆）、`slot_bedding`（插干草/松枝束）、`slot_shovel`（挂雪铲） | 采集后直接体现在背上（背负感） |
| | `tool_probe / shovel / hatchet / ferrorod / pot.glb` | 折叠刻度探针（长杆带黑白刻度）、轻量雪铲、小手斧、打火棒、野营小铝锅（含锅盖与水汽挂点） | 手持工具与营地交互 |
| **树木与植被** | `tree_spruce_snow_A/B/C.glb` | 3 个变体的挂雪云杉（枝条略向东偏斜以体现常年西风），带树冠积雪碰撞标记 | 迎风/背风视觉线索、树冠落雪判定 |
| | `tree_standing_dead_A/B.glb` | 直立枯木（灰白剥落树皮、无针叶、形态苍劲），分“完整”与“已砍伐树桩”两态 | 核心干燥燃料来源（Deadwood） |
| | `tree_birch_A/B.glb` | 白桦树（白色树干带黑色斑纹，挂卷曲桦树皮条），分“未剥皮”与“已剥皮”两态 | 核心引火物（Birch Bark）来源 |
| | `tree_fallen_rootball.glb` | 翻倒的巨木连带盘结树根土盘（Root Ball）与半埋湿腐木 | **天然避风屏障**（树根凹窝挡风）+ 湿木反面教材 |
| | `foliage_dry_grass / pine_boughs.glb` | 雪地中露出的枯黄干草丛、可砍取的低矮云杉下枝 | 地面隔热垫层（Bedding）来源 |
| **地形与岩石** | `rock_ridge_A/B/C.glb` | 棱角分明的山脊裸岩（迎风面黑灰裸露，背风侧积雪覆盖） | 山脊线锚点、微地形避风掩体 |
| | `probe_marker_flag.glb` | 插在雪地上的探针读数小标记杆 | 探雪后留下的持久化雪深地图锚点 |
| **庇护所模块** | `shelter_snow_cave_cutaway.glb` | **核心亮点资产**：剖面雪洞（世界内分阶段模型）。HUD 剖面面板已由 `cutaway_sdf.gdshader` 程序化实现，此资产只在需要世界内显示时再做 | 世界内 5 阶建造显示 |
| | `shelter_interior_props.glb` | 洞内陈设组：松针垫层网格、棕橙色睡袋、小烛灯（Lantern）、靠墙雪铲、背包卸下态、伸缩通风管（Telescopic Vent） | 5 阶建造逐步点亮“Cozy Inside” |
| | `shelter_trench_stages.glb` | 雪沟分阶段模型（浅雪砌雪砖墙变体 / 标准深沟 + 树枝雪块封顶） | 快速雪庇护所方案 |
| | `shelter_leanto_stages.glb` | 倒棚分阶段模型（A 字木架 → 云杉枝斜面覆顶 → 松针床 → 前方篝火坑 + 膝高原木反射墙） | 浅雪林区火庇护所方案 |

### 4.2 材质与 Shader 资源清单 (`shaders/`)

| Shader 文件 | 状态 | 核心技术实现 | 解决的视觉问题 |
| :--- | :--- | :--- | :--- |
| `snow_terrain.gdshader` | ✅ | 冷暖受光 / 阴影、风蚀雪纹法线扰动、闪点、朝太阳方向的逆光暖辉；陡坡露岩；太阳方向由 `sun_receivers` 推送 | 摆脱"惨白塑料地面"，复刻参考图冷暖对比 |
| `snow_cover.gdshader` | ✅ | 按世界法线自动积雪（植被 / 岩石 / 外部 .glb 通用）；`occlusion_fade` 抖动镂空挡住玩家的物体 | 统一积雪观感；透视相机下玩家始终可见 |
| `sky_backdrop.gdshader` | ✅ | 渐变天空 + 朝阳暖带 + 太阳圆盘 / 光晕 + 暮色 / 夜色；移轴镜头修正 | 天际线、落日与时间表达 |
| `cutaway_sdf.gdshader` | ✅ | 雪丘 / 洞腔 / 冷气坑 / 隧道 / 睡台 / 通风井 / 陈设的 SDF 光线步进；平滑切口 + poché 描边 + 烛光透壁；写 DEPTH 与真实网格正确遮挡 | 参考图右上角雪洞剖面 |
| `snow_footprints.gdshader` | 规划（V8） | 跟随玩家的俯视轨迹贴图，雪面下陷法线与暗部凹坑 | 角色身后的脚印 |
| `wind_sway.gdshader` | 规划（T3.1） | 顶点动画读 `WindData`（含阵风），树冠与干草统一向下风偏摆 | 动态画面一眼读出风向 |
| `cold_airflow_line.gdshader` | 不需要 | 剖面里的气流箭头已由 2D 叠加层绘制（与 shader 共用相机投影） | — |

### 4.3 粒子与音频资源清单 (`scenes/vfx/` & `assets/audio/`)

- **粒子（`GPUParticles3D`）**：
  1. `vfx_wind_snow_streaks`：高空斜向风雪线（体现宏观风向）；
  2. `vfx_surface_spindrift`：贴着山脊与雪坡表面滑行的吹雪烟雾（体现迎风坡与背风坡）；
  3. `vfx_breath_frost`：角色口鼻呼出的白气（随暴露度改变频率）；
  4. `vfx_campfire_smoke_sparks`：打火石火星、桦树皮青烟、篝火跃动火苗、铝锅沸腾白汽、树冠落雪砸落粒子。
- **音频（配合 `WindBus` 动态低通滤波）**：
  1. **环境风声**：`amb_wind_howl_loop.ogg`（高频呼啸）+ `amb_wind_deep_loop.ogg`（低频基底）——躲进树根后或雪洞内时高频瞬降；
     > ✅ 现状（2026-11-07）：`AmbientAudio` 本地版逐采样合成（`AudioStreamGenerator`，22050 Hz）。网页版单线程，主线程一卡就断音，所以网页版的风改为浏览器播放的两段循环 `assets/audio/wind_open.wav`（截止 2000 Hz）/ `wind_muffled.wav`（150 Hz），`tools/bake_wind_loops.py` 用同一算法离线烤成；按截止频率等功率交叉淡化、按帧调音量和阵风。循环由页面里的 `web/wind_loops.html`（`window.wsWind`，`AudioBufferSourceNode.loop`）在浏览器音频线程里播放，`tools/deploy_web.sh` 把两段 wav 复制到页面旁边（不进 pck）；不用 Godot 4.3 网页版的"采样"播放，因为它是在主线程收到 ended 后重新开始，一卡照样断。本地版加 `-- --wind-loops` 可以试听循环版。脚步、火、一次性音效仍走生成器。
  2. **脚步与工具**：`sfx_step_shallow_snow`、`sfx_step_deep_snow`（深沉咯吱声）、`sfx_probe_thrust`（金属探针扎入雪层摩擦声）、`sfx_shovel_dig`、`sfx_axe_chop_dry`（清脆）vs `sfx_axe_chop_wet`（沉闷）；
  3. **温暖与治愈（ASMR 级）**：`sfx_ferro_scrape`（打火石咔嚓）、`sfx_tinder_catch`（火苗噗地燃起）、`sfx_fire_crackle_loop`（木柴噼啪声）、`sfx_snow_melt_boil`（融雪咕嘟冒泡与喝热饮长舒一口气）。

### 4.4 程序脚本模块全图 (`scripts/`)

> ✅ = 已存在；其余为规划。

```text
scripts/
├── main.gd                           ✅ 关卡生命周期、信号总装（HUD 日落时刻由 WeatherController 注入）
├── resources/
│   ├── tuning.gd                     ✅ [SSOT] 唯一调参表（含 Sun 组：纬度 / 赤纬 / 正午）
│   ├── wind_data.gd                  ✅ 风的来向 direction；get_blow_direction_3d() = 下风方向
│   └── shelter_preset.gd             ✅ 庇护所预设
├── camera/
│   └── isometric_camera_rig.gd       ✅ 移轴 / 正交双模式、滚轮推拉、镜头参数与遮挡焦点推送
├── world/
│   ├── terrain_height.gd             ✅ 纯函数高度场
│   ├── terrain_builder.gd            ✅ ArrayMesh + 碰撞；sun_receivers
│   ├── snow_field.gd                 ✅ 雪深场
│   ├── atmosphere_setup.gd           ✅ Environment / Sky；sun_receivers + lens_receivers
│   ├── scenery_builder.gd            ✅ 生态小岛、交互枯木、脚印链
│   ├── forest_scatter.gd             ✅ 密林 / 枯立木 / 岩石散布 + add_chunked() 分块 MultiMesh
│   ├── far_terrain_builder.gd        ✅ 远景谷 / 远山 / 远景林
│   ├── spruce_mesh.gd                ✅ 程序化云杉（风向偏冠）
│   ├── prop_meshes.gd                ✅ 程序化枯立木 / 岩石
│   ├── shelter_cutaway_rig.gd        ✅ SDF 剖面四边形 + 几何镜像函数（改 shader 几何须同步）
│   ├── campfire_pot_rig.gd           ✅ 篝火与锅（视觉）
│   ├── wind_particles.gd             ✅ 风雪粒子
│   ├── resource_spawner.gd           ✅ 资源 / 树根 / 立枯木采集点
│   ├── shelter_site.gd               ✅ 庇护所工地 5 阶外观
│   ├── campfire.gd                   ✅ 营火
│   ├── footprints.gd                 ✅ 脚印
│   └── snowfall.gd                   ✅ 傍晚降雪（探针标记由 GameDirector 生成）
├── player/
│   ├── player_controller.gd          ✅ 相机相对移动、探针（阻尼 T1.4 待做）
│   ├── hiker_visual.gd               ✅ 拼装角色（V4 由 Blender .glb 替换）
│   ├── warmth_controller.gd          ✅ 0–100 核心体温
│   └── interaction_controller.gd     ✅ 交互选择与按住进度（挡风检测并入 GameRules 暴露度）
├── components/
│   └── interactable.gd               ✅ 统一交互组件
├── systems/
│   ├── sun_model.gd                  ✅ 真实日轨（纯函数，有测试）
│   ├── weather_controller.gd         ✅ 时钟、太阳驱动、天气信号
│   ├── shelter_builder.gd            ✅ 选址校验（D5）+ 5 阶推进（逻辑）
│   ├── night_simulator.gd            ✅ 6 维可解释结算
│   ├── atmosphere_state.gd           ✅ 时间与大气唯一数据源（V7）
│   ├── graphics_settings.gd          ✅ 画质档位
│   ├── game_director.gd              ✅ 一局游戏的状态机与编排
│   ├── game_rules.gd                 ✅ 循环纯规则（有测试）
│   ├── build_mode.gd                 ✅ 建造预览与校验
│   ├── ambient_audio.gd              ✅ 程序化音频灰盒
│   ├── inventory.gd                  ✅ 背包
│   └── （生火规则在 GameRules / GameDirector）
└── ui/
    ├── hud_controller.gd             ✅ 环境卡
    ├── hud_warmth.gd                 ✅ 体温卡
    ├── compass_rose.gd               ✅ 随相机旋转的风向罗盘
    ├── world_callouts.gd             ✅ 世界空间引线标签
    ├── shelter_cutaway_panel.gd      ✅ 剖面面板（标注、顶厚尺寸线、气流箭头）
    ├── game_ui.gd                    ✅ 循环 UI（简报 / 提示 / 报告 / 暂停）
    ├── night_report_text.gd          ✅ 英文报告文案（展示层）
    └── （提示文案在 GameRules.tip_for）
```


### 环境细节（ENV-DETAIL）

`EnvironmentDetailSettings` → `resources/environment_detail.tres` 是纯视觉预算源，`EnvironmentDetails.build` 在 `ForestScatter` 完成地物与碰撞登记之后构造贴地细节；只读取已有 `rock_spheres / spruce_points`，不写入 `LandFeatures / OldSpruces / MapLayout`。地形高度/有效性在每次生成内缓存，构造完成即释放；每块一个静态不透明网格，无逐帧更新、阴影或碰撞；独立视距，不加入会被画质档位覆盖视距的 `near_forest` 组。

该近景树形在 2026-11-18 用户视觉审阅中被退回，下面是当前代码事实，非已认可的目标美术；替代候选研究见 VISUAL_LANGUAGE §2.3b / CURRENT_STAGE TREE-LOOK。

`SpruceMesh.build` 的正常近景路径生成分离枝簇（单 surface，树皮/针叶以顶点 R 通道标识）；远景传入 `spikes=6` 时走原来的低面数轮廓。`snow_cover.gdshader.tree_branches` 默认关闭，只有近景树材质启用；岩石的 `surface_kind` 只复用原噪声。`EnvPalette` 为生态小岛、森林和庇护所枝条提供一致的针叶色。

`Footprints.make_mesh` 提供共享脚掌/雪边网格，`surface_basis` 沿真实坡面放置；移动实例保留 `MAX_PRINTS=160`，施工区 `WorksiteFootprints` 仅随阶段刷新，不增加逐帧节点。GLB 的 `glow` 矩形代理隐藏，`ShelterSite` 的既有洞口灯内移并读取日夜低强度值，不产生新火源或加温。`AtmosphereSetup` 读取同一配置的日夜补光并保持 `AtmosphereState` 的真实太阳驱动。测试入口 `tests/test_environment_detail.gd`，固定机位评审工具 `tools/environment_detail_review.gd -- --out=<外置证据目录> [--low] [--mobile-profile]`；工具使用独立存档，不写玩家画质设置。


### 样树测试（TREE-SAMPLES，尚未接入默认森林）

`SpruceCrownProfile` / `resources/tree_candidates/{full,open,drooping}.tres` 仅定义 [TUNE] 艺术比例；`SpruceCrownMesh.build` 生成封闭、搭接的枝层与树干，单不透明表面，不依赖贴图、额外灯光或每树更新。模型参数有限制与异常回退。`SpruceMesh.build_baseline` 提取原来几何作为精确对照，远景仍调用同一旧路径；正常近景 `build` 仍是 c6b19ec 的生产形态，等待样树视觉选择后再接入候选。

`tools/tree_candidate_review.gd` 必须在真实窗口运行，隔离存档且不保存设置；提供 0/A/B/C 单树、正常距离与每种临时成林图，记录短时帧率 / 绘制 / 三角形和固定条件。所有候选使用同一预览针叶色增益与静止枝摆，结束时恢复材质 / 网格。隐藏场景节点的原可见性仅保存一次，避免画廊结束后漏恢复几何。原始地物注册与碰撞不动；工具不构成候选在正式游戏中的接入。验证入口 `tests/test_tree_candidates.gd`；用户视觉审阅是独立步骤。

### 营地地面与材料表现（CAMP-DETAIL）

`CampGroundDress` 接收工地的世界变换、实际入口距离、施工阶段和是否雪庇护所，生成局部坐标的单表面不透明入口 / 弃雪网格；每个顶点采样 SnowField 并反变换，冰面过滤。由 ShelterSite._ground_blend 随阶段重建，不新增过程帧回调、交互节点或玩法状态。旧 GLB 的 spoil 部件在新弃雪启用的阶段隐藏，关闭配置时恢复原模型部件；GroundSkirt 与施工脚印沿用原路径。SitePile 始终是库存真相源，refresh_pile 仅按实际数量生成两类 MultiMesh（木柴与垫层），共享顶点色粗糙材质；候选摆位避让已有树冠和岩石，不改变以工地为中心的卸料 / 耗料范围；显示上限沿用 15 / 6，不改变库存与扣料规则。样板参数与岩面 / 雪面强度统一在 EnvironmentDetailSettings，地形及资源锚点不变。
