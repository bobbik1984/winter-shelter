# CURRENT_STAGE.md — 当前施工合同

## 《隔脊》1.4.1-ridge · 2026-12-31 · R141 守火

[GAME] 以已发布的 1.4.0-ridge 为基线。一次只添一份，火旺时锁定续柴。小火时按冷醒预测、辐射路径与备柴决定是否醒来看火，和冷醒分开记录。规则及调参见 [CORE_GAMEPLAY](CORE_GAMEPLAY.md)，外景表现见 [VISUAL_LANGUAGE](VISUAL_LANGUAGE.md)。本地 master 源码 31ed555，仅替换《隔脊》Android 下载入口，保留原版 0.9.4 与 Web。

- [GAME] [下载页](https://test.bobbik.org/winter/download/) · [ARM64 正式包](https://test.bobbik.org/winter/download/winter-shelter-ridge-31ed555.apk) · [签名与回放](playtests/ridge/fire-watch/apk-checks.txt) · [公网校验](playtests/ridge/fire-watch/public.txt)。包名 org.bobbik.wintershelter.ridge，versionCode 16，v2/v3 签名证书与 1.4.0 一致。X1T Godot 4.3 校验了 64 个源文件与资源并通过 1,469 项逻辑检查。服务器验包后切换按钮，公网按实际链接匿名完整回下载，30,126,676 字节，SHA-256 91a14a4b0b5db5c8b268b827d7c98f42b51f5c78aa012a33c80dfd286e739490。未验证真机覆盖安装及帧率。
- [GAME] Godot 4.7.2 · tests/run_all.gd 逻辑 1469 项、tests/touch.gd 全谷 2978 项、tests/lesson_touch.gd 教学 352 项、tests/fire_stir.gd 专项 188 项、tests/free_camp.gd 自由选址 1056 项均为零失败。点火和添柴仅按站在火边回暖，西岬点火后保暖 97.76，烤火后 100。临近天亮时回放只选剩余时间允许的操作。
- [GAME] 无额外备柴的自由选址回放均未叫醒看火。林间单坡棚冷醒两次、倒木与垒高雪床各一次，起身活动后均到 07:00。全谷回放的高床洞遇到堵口，未触发守火。
- [GAME] 专项固定日落雪沟、薄垫、衣湿 25%，随后用触控事件操作。20:27 [门火转小](playtests/ridge/fire-watch/watch_weak.png)，维持原状预计 03:15 冷醒。[添一份柴](playtests/ridge/fire-watch/watch_again.png) 后 20:32 回铺。22:46 拒绝再添，23:26 [只余炭火](playtests/ridge/fire-watch/watch_embers.png)，00:26 熄灭，05:24 首次冷醒，和添柴前的对照预测一致。
- [GAME] Windows 桌面 844×390 隐藏窗口自动回放。上述三帧依次为 3 / 6 / 10 FPS，RenderingServer 实测 GPU 12.75 / 12.06 / 13.52 ms。含快进和截图开销，未测 Android 真机。

## 《隔脊》1.4.0-ridge · 2026-12-31 · R140

[GAME] 基线 5b9b630。正式源码 a8630ea。仅更新《隔脊》Android 入口，保留原版 0.9.4 与 Web。回滚锚点为上一版下载页和 bb8c3f6 签名包。

- [GAME] R140-Heat / R140-Bed / R140-Fire / R140-View。睡前对比加铺、垒床和实际冷醒，分开核对空气、受风、辐射、地面和衣湿。热量视图暂停快进并恢复视角。雪洞堵口必须干预。详见[现行规则](CORE_GAMEPLAY.md)、[四种构型的操作对照](playtests/ridge/140/README.md)。
- [GAME] [Windows Godot 4.7.2](playtests/ridge/140/windows.txt) 逻辑和六组桌面渲染回放共 9,258 项检查，零失败。两组测试并发，844 × 390 夜间外景 60 帧采样 36.0–49.4 FPS，GPU 12.43–14.39 ms。Android 真机覆盖安装、操控、持续帧率与温升、真人读图仍待验证。
- [GAME] R140-APK / R140-GET。[签名与包内回放](playtests/ridge/140/apk-checks.txt) · [公网核验](playtests/ridge/140/public.txt) · [下载页](https://test.bobbik.org/winter/download/) · [ARM64 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-a8630ea.apk)。包名 org.bobbik.wintershelter.ridge，versionCode 15。v2/v3 正式签名与上一版证书一致。X1T Godot 4.3 的 1,429 项逻辑检查通过，签名包解出资源后复测。先核对服务器暂存包，再更新下载卡片。匿名打开页面解析按钮并完整下载，30,122,580 字节，SHA-256 ff2eb8b0d75d28ff26e09a37e220d04648ab4a7d31a72b1fc53dad854ec14d22。

## 《隔脊》1.3.0-ridge · 2026-12-28 · Android 发布

[下载页](https://test.bobbik.org/winter/download/) · [ARM64 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-bb8c3f6.apk) · [桌面回归](playtests/ridge/130/windows.txt) · [包内检查](playtests/ridge/130/apk-checks.txt) · [公网回下载](playtests/ridge/130/public.txt)

- [GAME] 开发提交 `b6a65fc`，正式包源码 `bb8c3f6`。随机山谷、自由落点、实地过夜和视距调整沿用下方开发记录。原版 0.9.4 下载卡片与 Web 保持原样。
- [GAME] 包名 `org.bobbik.wintershelter.ridge`，versionCode 14，ARM64，v2/v3 签名通过，证书与 1.2.0 一致。签名包 30,110,149 字节，SHA-256 `b8dfae2259b3c4b267d543ce635c5a1f78728f6dc20df25a58c714c6688166c0`。先核对服务器安装包，再替换下载卡片。已从公开页面解析实际按钮并完整回下载，字节数和 SHA-256 一致。
- [GAME] Windows Godot 4.7.2 正式版组装后运行七组共 9,009 项断言，零失败。X1T 的 Godot 4.3 运行 1,378 项逻辑检查后导出。从签名 APK 解出的资源在 Xvfb 下运行风动地图与教学的三维回放，另在关闭三维绘制的副本中复测过夜、施工和触控。断言数量会随随机路线和行走步数变化。Android 真机覆盖安装、操作、帧率与温升及真人独立读图尚未核验。

## 《隔脊》1.3.0-ridge-dev · 2026-12-28 · 本地开发验证（发布前记录）

[桌面触控回放与版本对照](playtests/ridge/night-valley/index.html) · [测试摘录](playtests/ridge/night-valley/checks.txt) · [组装和复验](rebuild/README.md)

- [GAME] 教学固定，自由进林按种子改变坡形、林缘、雪窝和物资。全谷图能点无名地块选路，行程沿用实际行走的分钟余数。晨报可在同图重试、换图和生还后留守之间选择。
- [TUNE] 野外默认视距从 23.5 到 25.8，最远 33。浅谷、深谷分别扩大到 208 × 144 米、272 × 188 米。近图和教学范围保留。林缘树干在寻路、风影和选址中共用位置。
- [GAME] 入睡后在实际营地观察，切换铺位时局部打开雪层，门火、脚印、树石和地基保持现场关系。夜间横拖环顾、竖拖远近，起身后恢复野外镜头。
- Godot 4.7.2 桌面，844 × 390 下逻辑与六组操作回放共 9,027 项断言，失败 0。另查森林、剖面与雪面渲染。林边雪沟加铺后睡到 07:00。坡脚洞与无名雪坡洞在 02:10 清理堵口后继续到天亮。无名雪坡空手出发，预计与实际均 12:57 抵达。单坡棚和倒木棚都出现了冷醒。回放使用注入的触控事件和加速时钟。
- 三处夜景各取 60 帧，桌面 Intel Iris Xe 约 59.9 FPS，GPU 8.99 至 9.70 ms。另以 1280 × 720 复跑地图与过夜，两组均无失败，夜景约 59.8 至 59.9 FPS，GPU 9.52 至 11.77 ms。结果仅用于相同窗口下的回归比较。此处记录打包前的测试，正式交付见上方 1.3.0 发布记录。下方 1.2.0 的交付记录保持独立。

## 进度核对 · 2026-12-27

[验收依据与限制](playtests/progress-audit-20261227.md) · [看板数据](progress.yaml)

- 《隔脊》1.2.0 的 7 项技术与发布检查有证据。11 项验收中还有 4 项需要真机或真人。分母只覆盖本次交付与观察，不代表整个游戏路线。
- 原版 0.9.4 归档计划由 20/76 更新为 30/76。保留全部历史任务，另有 4 项替代或取消。原版剩余工作与新作分开统计。

## 《隔脊》1.2.0-ridge · 2026-12-27 · Android 发布

[GAME] 源码 `5a5d879`，包含 `b04bba3` 的树木风动和全屏地图、连续施工、冬林与岩堆。暂停菜单从项目设置读取版本。原版 0.9.4 的入口和说明保持不变。

[TUNE] [本地回归](playtests/ridge/120/windows.txt) · [包内回归与签名](playtests/ridge/120/apk-checks.txt)。Windows Godot 4.7.2 与 X1T Godot 4.3 各通过 777 项逻辑检查。X1T 从已签名 APK 解出游戏资源，加载独立测试脚本，在 844×390 下完整绘制风动与地图、教学场景。UI 专测关闭 3D 绘制，使用独立存档。未在 Android 真机测试覆盖安装、帧率或温升。

[GAME] [下载页](https://test.bobbik.org/winter/download/) · [正式 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-5a5d879.apk) · [公网回下载记录](playtests/ridge/120/public.txt)。包名 `org.bobbik.wintershelter.ridge`，versionCode 13，ARM64，v2/v3 与 1.1.0 同证书。先核对服务器包的字节数与哈希，再替换《隔脊》卡片。匿名访问公开页面，从实际按钮完整下载 30,101,756 字节，SHA-256 `49e43a6c6da904295d8fe753e6a139d02870dfdba87dcd8174af5c76b5a59461` 与签名包一致。

[TUNE] **待验 · Android 真机。** 从 1.1.0 覆盖安装，确认暂停菜单版本和既有教学、解锁记录。对比开阔处与坡后树冠，检查全屏地图边缘选点、日落停工和续建，在设备上记录帧率与温升。真人能否读懂环境线索另按[策划案观察](雪中庇护所_完整游戏策划案.md)记录。

## 《隔脊》风中的树与全屏地图 · 1.2.0 开发验证

[GAME] 地图覆盖横屏，比例尺在两个方向上相同。进入地图隐藏野外画面，点地名显示行程，点空白清除路线。外围营地只在全谷显示。树根固定，树干弯曲带动枝叶、挂雪与树影，风向转变后缓慢回弹。山坡和岩堆共用原有挡风采样，不改变角色热量、行走和建造规则。已随 1.2.0 发布。

[TUNE] 844×390 的浅谷选路从[旧窗口](playtests/ridge/wind-map/before.png)改为[全屏](playtests/ridge/wind-map/valley_route.png)，活动范围约从 405×284 增至 534×374 像素。[未选点](playtests/ridge/wind-map/valley_open.png) · [全谷](playtests/ridge/wind-map/deep_full.png) · [16:9](playtests/ridge/wind-map/wide-deep_full.png) · [返程预估](playtests/ridge/wind-map/deep_chart.png)。

[TUNE] [Windows 日志摘录](playtests/ridge/wind-map/windows.txt)。Godot 4.7.2，逻辑、教学、自由选址、常规触控和连续施工分别通过 777、340、813、2,887、99 项检查。`tests/wind_map.gd` 在 844×390 与 1280×720 各通过 2,190 项检查，含两谷选点、图外营地、阵风、转风及树木遮挡分组。首轮远营测试直接指定完工但未赋挖深，引发零高雪堆警告，改用实际探雪和确认营址后日志无警告或错误。Iris Xe 的 1120×510 五个机位为 58.1–59.1 FPS，GPU 6.68–13.74 ms。未测手机。

[TUNE] 同机位 1280×720，30 FPS，两个 5 秒片段。画面右侧 x=720–895、y=0–312 区域每四帧一次，以首帧角点的光流估算横向位移中位数的变化范围。下段 y>225 约从 6.69 降至 0.08 像素，上段 y<75 从 9.38 降至 3.65 像素。该结果只描述此镜头的局部影像。当前阵风场景测到最背风树组的弯曲系数约为开阔组的 41%，系数是视觉调参值。

## 《隔脊》连续施工 · 2026-12-27 · 本地验证

[GAME] 一次点击自动衔接有材料的工序。玩家可加速、停工或继续，日落、缺料或刚进入极冷时停工。日轨与暮色在每帧更新，模拟逐分钟结算。保留五步施工成果，成品保暖和营地完工记录推迟到最后一步真正做完。已随 1.2.0 发布。

[TUNE] [Windows 测试摘录](playtests/ridge/work-clock/windows.txt)。Godot 4.7.2，逻辑 777、教程 340、自由选址 813、常规触控 2,887、施工专测 99 项检查均通过。844×390 触控脚本含截图和加速推进，帧数据仅作排查。实景见[教学](playtests/ridge/work-clock/lesson_step2.png)、[雪沟缺料](playtests/ridge/work-clock/near_shortage.png)、[高床洞预报](playtests/ridge/work-clock/far_step1.png)、[单坡棚](playtests/ridge/work-clock/pine_step1.png)与[倒木棚](playtests/ridge/work-clock/trunk_step1.png)。

[TUNE] 用 `tests/work_clock.gd` 在预置材料的日落前营地录制 1120×510、固定 30 FPS 的施工片段。15:47 开工，[挖到一半](playtests/ridge/work-clock/solar_dig.png)停手，恢复后[加速](playtests/ridge/work-clock/solar_progress.png)，[16:30 日落停工](playtests/ridge/work-clock/solar_sunset.png)，续建后[16:49 完工](playtests/ridge/work-clock/solar_built.png)。太阳方向相邻帧最大变化约 0.109°。与同起点逐步结算对照，完工时刻、材料、体感、衣湿和体力一致。固定帧率为录制设置，未测 Android 真机。

## 《隔脊》冬林与岩堆 · 2026-12-27 · 本地视觉版

[GAME] 云杉按枝叶积雪，林外树木随玩家接近补上细枝。白桦有分叉和断续树皮纹。岩堆沿同一方向分层，主岩根据模型顶面生成积雪边缘，周围放置半埋碎石。原有资源、营址、挡风、移动和体温规则不变。已随 1.2.0 发布。

[TUNE] [五个机位前后对照](playtests/ridge/grove/compare.html) · [测试方法与数据](playtests/ridge/grove/README.md) · [日志摘录](playtests/ridge/grove/windows.txt)。Windows Godot 4.7.2 逻辑 723、教学 321、自由选址 762、常规触控 2,837 项检查通过。1120×510 固定机位约 59 FPS，Iris Xe 平均 GPU 时间由 9.12 ms 增至 10.41 ms。Android 真机性能尚未测试。

## 《隔脊》1.1.0-ridge · 2026-12-27 · 动态雪面与 Android 发布

[GAME] 源码 `6176264`。反复踩踏形成雪道，搬柴加深痕迹，采集和伐倒枯树会压雪。门火和野外火按燃烧时长融雪，停火后留灰痕。新雪先覆盖浅脚印，旧雪道渐淡，晴冷天气不回填。留守次夜保留痕迹，同图重试重置。雪沟在首道工序逐渐下挖，高床洞先开入口再挖冷气槽，雪面和人物随探测深度下降，两侧堆放弃雪。地表压实与火痕只影响画面，保暖与移动参数保持原值。

[TUNE] [多路线试玩与截图](playtests/ridge/110/README.md) · [Windows 测试摘录](playtests/ridge/110/windows.txt) · [包内回归与签名](playtests/ridge/110/apk-checks.txt)。Windows Godot 4.7.2 和 X1T Godot 4.3 各通过 723 项逻辑检查。Windows 844×390 和 1280×576 均完整渲染，教学、常规、自由选址触控检查分别 321、2,837、762 项通过。X1T 从签名 APK 解包后用独立存档复跑完整 3D 教学和三套 UI 触控检查，后者关闭 3D 绘制并等待音频清理。首次并行测试共用测试存档导致一次断言失败，退出时有资源释放提示，隔离后复测通过。Iris Xe 844×390 测试 90 帧静止 / 行走 59.4 / 60.0 FPS，GPU 9.29 / 9.32 ms。Android 真机覆盖安装、长时间帧率和温升未验收。

[GAME] [公开下载页](https://test.bobbik.org/winter/download/) · [正式 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-6176264.apk) · [公网验包记录](playtests/ridge/110/public.txt)。包名 `org.bobbik.wintershelter.ridge`，versionCode 12，ARM64，v2/v3 正式签名与上版同证书。先传包核验，再仅替换《隔脊》卡片，保留原版 0.9.4。从公开页面解析实际按钮，匿名回下载 30,139,124 字节，SHA-256 `95ce71a6e6974428cc0eb35a8281682c1e15f58bee9b8ddccec8eb1f5c90f493`，与构建产物一致。

## 《隔脊》1.0.0-ridge · 2026-12-25 · 已发布并核验公网下载

[GAME] 源码 `39739fe`，完整落地 2026-12-25 获批的 `0.9.0 → 1.0.0` 四阶段升级（M1+M3 `88f13bb`、M2 `fa162c6`、M4 `39739fe`）：
- **M1 英雄地物换血**：便携 Blender 4.2.9 程序化低模替换近景积雪云杉（`spruce_near_A/B/C.glb`，478 tris）、风化折面岩体（`rock_outcrop_A/B/C.glb` + `crag.gdshader`，124 tris，3 次 MultiMesh 批绘覆盖全谷）、横倒木与根盘（`fallen_log_A/B.glb` 364 tris + `FallenLog.glb` 雪帽根盘）及高床雪洞暗腔门檐与通风管帽（`RaisedCave.glb`）。[森林开局](playtests/ridge/100/lesson_forest.png) · [高床洞完工](playtests/ridge/100/far_built.png)。
- **M3 界面防误读与防误触**：衣湿改「衣物+水滴」组合矢量图标并在 `≥15%` 时浮现 `衣湿 XX%` 标签；营地完工右下动作区隔离右拇指主按钮（`挡风`/`反射墙`/`守火` 移至主按钮左侧，绝不叠压 `查看铺位`）；极冷/快速失温改暖红高亮边框与屏边微霜脉动；教学与自由模式主按钮共享右拇指区域。[烘衣提示](playtests/ridge/100/lesson_dry.png) · [单坡棚动作区](playtests/ridge/100/pine_fire.png) · [极冷告警](playtests/ridge/100/weather_exposed.png)。
- **M2 光影、剖面地层、火焰与劳作手感**：`powder.gdshader` 接入随真实风向旋转的风蚀雪纹、低角度斜阳暖金边缘与强化冷蓝接触 AO；剖面底边替换为平滑压实冰雪地层切面；篝火升级为多高度有机火舌 + `flame.gdshader` 摇曳 + 发光炭床（火星 ≤24、烟雾 ≤14）；新增探雪/铲雪/点火/烤火 4 组拟音与可复用轻粒子（≤14 粒）。[单坡棚剖面](playtests/ridge/100/pine_bed.png)。
- **M4 气象变数、转向风、随机种子、留守次夜与规律印记**：开局暂停页支持切换三类气象模板（暴风降雪夜 / 晴冷静夜 -26°C 无堵口 / 02:00 转向 90° 风）与随机风向种子（同图再试保留当前条件）；生还晨报新增「留守次夜」完整承接旧营地、残余库存与已伐挡风枯树后果迎战升级转向暴风雪；随身手记记录 6 项野外规律印记（零数值成长）。[气象与种子](playtests/ridge/100/weather_pause_m4.png) · [随身手记印记](playtests/ridge/100/weather_notes_m4.png) · [晨报留守入口](playtests/ridge/100/bank_report.png)。

[GAME] [下载页](https://test.bobbik.org/winter/download/) · [Android ARM64 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-39739fe.apk)。包名 `org.bobbik.wintershelter.ridge`，versionCode 11。[签名与全量验收](playtests/ridge/100/apk-checks.txt)通过（正式证书 `dafb9fbdc736f2c70864a7005cb199b70ab5816a6833e8ec3e5ba743fee338f5`，v2/v3 验签通过）。先直传 APK 至 VPS1 核对服务端哈希，再仅替换《隔脊》卡片保留原版 `0.9.4`。本机无登录解析公网真实按钮并[完整回下载](playtests/ridge/100/public.txt)，共 30,134,887 字节（28.74 MB），SHA-256 `88c0f3fc84f86a5f36efea5e90cfa6a1ed55428fce50282f194115096f7cc631`，与签名包逐字节一致。

[TUNE] Windows Godot 4.7.2 与 X1T Godot 4.3 均通过 **705 项逻辑测试**（含三气象、02:00 转向风睡前预测一致性、种子复现与次日修营状态继承）。Windows 844×390 与 1280×576 及 X1T 从最终签名 APK 解包资源在 Godot 4.3 复跑的教学、常规、自由选址/次日修营触控检查（含全帧按钮防重叠/防裁切断言）各通过 **321、2,837、762 项**（0 失败）。Windows Iris Xe 844×390 连续 90 帧稳态基准：教学 **60.0 FPS / GPU 8.96 ms**，自由森林 **60.0 FPS / GPU 10.63 ms**（较 0.8.0 基线 16.31 / 16.50 ms 下降 36%–45%）。X1T 软件渲染只作功能复测，**Android 真机覆盖安装、触感、音质与持续帧率待用户实机验收**。

## 《隔脊》0.8.0-ridge · 2026-12-17 · 已发布并核验公网下载

[GAME] 源码 `1a4a668`，包含下方 R-FIRST-NIGHT 和 R-JOURNAL。首次开局有可跳过的教学，已有正式局数的存档进入自由森林。开局未耗时前可从暂停菜单重练。未扎营时地图不预选路线，晨报可拖动回顾全程保暖和衣湿。保留原版 0.9.4 的入口。

[GAME] [下载页](https://test.bobbik.org/winter/download/) · [Android ARM64 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-1a4a668.apk) · [发布页预览](playtests/ridge/080/download.png)。包名 `org.bobbik.wintershelter.ridge`，versionCode 10。[v2/v3 签名与原正式证书核对](playtests/ridge/080/apk-checks.txt)通过。先上传签名包并检查服务器哈希，再更新下载页。匿名解析真实按钮，分段[回下载完整文件](playtests/ridge/080/public.txt)，共 29,969,450 字节，与本地文件逐字节一致。SHA-256 `023f97ea98292353d2245dc56d1ae0c19a78a33314ba8c2f8bdaef5cd6c2ffe3`。

[TUNE] Godot [4.7.2](playtests/ridge/080/local-run_all.txt) 和 X1T [4.3](playtests/ridge/080/logic43.txt) 各 604 项逻辑通过。本地[教学](playtests/ridge/080/local-lesson_touch.txt)、[常规](playtests/ridge/080/local-touch.txt)、[自由选址](playtests/ridge/080/local-free_camp.txt)和从最终 APK 提取资源后在 4.3 复跑的[教学](playtests/ridge/080/apk-lesson.txt)、[常规](playtests/ridge/080/apk-touch.txt)、[自由选址](playtests/ridge/080/apk-free.txt)分别通过 85、561、118 项检查。教学 14:42 入睡，07:00 安稳过夜。X1T 软件渲染只作功能检查，尚未在 Android 真机上验收覆盖安装、触感及帧率。

## 《隔脊》R-FIRST-NIGHT · 2026-12-17 · 本地候选

[GAME] 在全程回顾之上加可跳过的第一关。新档从[林边教学](playtests/ridge/first-night/start.png)开始，沿金圈探雪、[转入口](playtests/ridge/first-night/turn.png)、[取材](playtests/ridge/first-night/find1.png)、[搭雪沟](playtests/ridge/first-night/stage2.png)，点门火并烘衣。[睡前](playtests/ridge/first-night/bed.png)预报 02:57 冷醒，[加铺](playtests/ridge/first-night/pad.png)后预报无需因寒冷起身。按这条路线 13:58 完工，14:42 入睡，19:35 余烬熄灭，07:00 [安稳过夜](playtests/ridge/first-night/dawn.png)。教学后[进入森林](playtests/ridge/first-night/forest.png)，[地图不预选目的地](playtests/ridge/first-night/map.png)。教学和森林使用相同的浅谷地形，教学不带入正式成绩。规则见[核心玩法](CORE_GAMEPLAY.md)，入口与重练见[试玩说明](rebuild/README.md)。

[TUNE] 本机 Windows Godot 4.7.2 [604 项逻辑](playtests/ridge/first-night/run_all.txt)。844×390 的[教学](playtests/ridge/first-night/lesson_touch.txt)、[常规](playtests/ridge/first-night/touch.txt)、[自由选址](playtests/ridge/first-night/free_camp.txt)与 1280×576 的[教学](playtests/ridge/first-night/wide-lesson_touch.txt)、[常规](playtests/ridge/first-night/wide-touch.txt)、[自由选址](playtests/ridge/first-night/wide-free_camp.txt)各通过 85、561、118 项检查。含取消、重练、跳过、完成后重启与旧记录保留。另用[采样脚本](playtests/ridge/first-night/lesson_perf.gd.txt)在 844×390 各预热 45 帧并[连续渲染 90 帧](playtests/ridge/first-night/lesson_perf.txt)，教学开局 52.4 FPS / GPU 16.31 ms，自由开局 53.0 FPS / GPU 16.50 ms。自动触控回放含快进和截屏，性能单独采样。未做新玩家或 Android 真机验收。本轮未构建或部署 APK，线上仍为 0.7.0。

## 《隔脊》R-JOURNAL · 2026-12-17 · 本地候选

[GAME] 以 0.7.0 为基线。[野外开局](playtests/ridge/journal/_start.png)移除预设营址标记与圆圈，林边和坡脚仅在[地图](playtests/ridge/journal/_map.png)标地名，保留点选寻路、探雪插旗和已建营地指引。取消试摆不丢失探点。见[核心玩法](CORE_GAMEPLAY.md)和[视觉约定](VISUAL_LANGUAGE.md)。

[GAME] 晨报进入[全程回顾](playtests/ridge/journal/near_curve.png)，可拖动或从[事件记录](playtests/ridge/journal/near_events.png)跳转。按分钟查看保暖与衣湿，未新增舒适度评分。林边路线 00:49 冷醒，01:03 保暖最低，01:37 [开始烘衣](playtests/ridge/journal/near_later.png)，02:02 衣干回铺。另检验[睡前已烘干的高床洞](playtests/ridge/journal/far_curve.png)与[未入睡提前结束](playtests/ridge/journal/scout_awake_curve.png)。全程记录随重试清空。

[TUNE] 本机 Windows Godot 4.7.2 [逻辑](playtests/ridge/journal/run_all.txt) 574 项。844×390 [触控](playtests/ridge/journal/touch.txt)与[自由选址](playtests/ridge/journal/free_camp.txt)、1280×576 [触控](playtests/ridge/journal/wide-touch.txt)与[自由选址](playtests/ridge/journal/wide-free_camp.txt)各 561 + 118 项通过，覆盖跨帧拖动、同分钟事件、翻页和同图重试。初次控制台启动窗口测试超时，后用同版 Godot 图形程序跑通。844×390 林边曲线采样 25 FPS，GPU 16.60 ms。[宽屏对照](playtests/ridge/journal/wide-near_curve.png)。未做手机真机测试，未打包或部署，下载页仍为下方 0.7.0。

## 《隔脊》0.7.0-ridge · 2026-12-16 · 已发布并核验公网下载

[GAME] 游戏源码 `612770b`。浅谷和深谷停步点「修建」，默认在脚下试摆。点击或拖动换位置，入口单独转向。探雪决定可挖深度，施工时切开雪面，床位和冷气槽随开挖下沉。林间单坡棚可借树省料，倒木棚需靠近地图上的整根横干。木棚可立反射墙，门火燃烧时增加铺位得热。阵风影响风声和失热，快速掉温显示双下箭头。下方选址候选及 0.6.0 均为历史记录。当前规则见[核心玩法](CORE_GAMEPLAY.md)。

[TUNE] 本次采用 30° 俯角、4 米试摆半径和 6 处横倒木。雪沟最多下挖 1.12 米，高床洞冷气槽最多 1.62 米。反射墙用 1 份柴、14 分钟。[七次过夜和八组反射墙对照](playtests/ridge/070/README.md)记录了睡前状态、首次冷醒与实拍。Windows 844×390 单坡棚、倒木棚、岩后深沟完工画面分别为 23、33、39 FPS，GPU 为 11.57、9.70、11.77 ms。以上为桌面脚本操作和单帧采样，Android 真机安装、手感、音效及持续帧率未验收。

[GAME] Godot [4.7.2](playtests/ridge/070/logic.txt) 与 [4.3](playtests/ridge/070/logic43.txt) 各通过 567 项逻辑检查。本地 844×390 与 1280×576 各通过 522 + 118 项触控检查。首次 Android 导出未通过，补齐 ETC2/ASTC 和启动图标后重新组装，后续入口为 `rebuild/prepare.py --android`。X1T 使用 Godot 4.3 读取最终 APK 解出的资源，[原路线](playtests/ridge/070/apk-touch.txt) 522 项与[自由选址](playtests/ridge/070/apk-free.txt) 118 项全部通过。软件渲染仅作功能复测。

[GAME] [下载页](https://test.bobbik.org/winter/download/) · [Android ARM64 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-612770b.apk)。包名 `org.bobbik.wintershelter.ridge`，versionCode 9。[v2/v3 验签与证书比对](playtests/ridge/070/apk-checks.txt)通过。服务器校验后替换《隔脊》卡片，保留原版 0.9.4。[独立外网](playtests/ridge/070/public-secondary.txt)无登录解析实际按钮并一次取回 29,957,031 字节。本机[分段完整回下载](playtests/ridge/070/public.txt)，与本地签名文件逐字节一致。SHA-256 `e7c1ec30ef135824458b561c80ac1cd8fe6f03f2b5f0e86f8bb8f281b15981a2`。

## 《隔脊》野外视角和选址复核 · 2026-12-16 · 本地验证

[TUNE] R-CAM 行走与试摆俯角 [33°](playtests/ridge/terrain/angle33.png) → [30°](playtests/ridge/terrain/angle30.png)，偏航 45°、距离 23.5 和睡眠侧视不变。844×390 开局，屏幕中央到上沿的射线在同一水平面上的交点间距从 [30.87](playtests/ridge/terrain/field33.txt) 增至 [38.89](playtests/ridge/terrain/field30.txt) 个场景单位。林木和坡体仍会遮挡。未打包，下载页保留 0.6.0。

[TUNE] Windows Godot 4.7.2 通过 [534 项逻辑](playtests/ridge/terrain/logic.txt)。[844×390](playtests/ridge/terrain/844x390.txt) 和 [1280×720](playtests/ridge/terrain/1280x720.txt) 各 522 项触控通过。1280×576 [首跑](playtests/ridge/terrain/1280x576-first.txt) 开局偏航断言失败一次，原因未明，相同代码[复跑一](playtests/ridge/terrain/1280x576-repeat.txt)、[复跑二](playtests/ridge/terrain/1280x576-repeat2.txt) 均 522 项通过。844×390 林边和坡脚预览采样分别为 24 FPS / GPU 11.84 ms、20 FPS / GPU 15.31 ms。未做 Android 真机验证。

[GAME] R-SITE [选址与风寒设计候选](雪中庇护所_完整游戏策划案.md)依赖营址位置和构型解耦。[采样脚本](playtests/ridge/terrain/grid.gd.txt)复现[探点偏移和岩后拒建](playtests/ridge/terrain/survey.txt)。[独立试摆样稿生成器](playtests/ridge/terrain/siting.py)使用开局地形采样。下一步先验脚下确认、圆内自由移动、占地冲突、探点读数与返营一致，再验浅雪垒墙和深雪下挖。未改变正式选址、挖掘、构型或气象规则。

## 《隔脊》0.6.0-ridge · 2026-12-16 · 已发布并核验公网下载

[GAME] 游戏改动 `ec838b1`，版本提交 `962a25b`。合入两处营址提示、保留行走视角的朝向选择、竖拖缩放和随地形分步施工。地图可预估采集一次后直接返营的时刻，睡前可对比加铺前后的冷醒预测，晨报显示首次冷醒归因及整夜保暖曲线。[四局与施工实拍](playtests/ridge/decisions/README.md)。

[TUNE] X1T 使用 Godot 4.3 导出 ARM64。包名 `org.bobbik.wintershelter.ridge`，versionCode 8。[正式证书和 v2/v3 签名](playtests/ridge/060/apk-checks.txt)通过。534 项逻辑和 522 项[包内资源触控检查](playtests/ridge/060/apk-touch.txt)通过。本机 Godot 4.7.2 通过[源码逻辑](playtests/ridge/060/logic.txt)和[触控检查](playtests/ridge/060/touch.txt)，无法直接加载 4.3 的二进制脚本。包内复测依据同版本 4.3 的虚拟显示器结果，未做 Android 真机覆盖安装。

[下载页](https://test.bobbik.org/winter/download/)保留原版 0.9.4。[新版 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-962a25b.apk) 共 27,625,396 字节，SHA-256 `959db84cf2f575c167a5b02bf689e988b9794447af4fd892b2731b469febec21`。原子替换后清理已移走的临时文件报错，复核服务端与匿名页面哈希一致。本机从公开页面解析实际按钮后，HTTPS 单连接完整取回，逐字节比对通过。[公网校验记录](playtests/ridge/060/public.txt)。

## 《隔脊》RIDGE-DECISIONS · 2026-12-16 · 本地回归，未打包

[GAME] 预览沿用行走视角，转入口时保留地形参照，竖拖可调远近。两座营址按现场地形生成雪堤和踏道，五步施工逐次露出沟槽、床、顶梁或通风孔。地图估算取一次物资再直返的时间。睡前比较立即睡与加铺后的冷醒预测，晨报按首次冷醒的散热项和入睡库存给建议。完整记录包含保暖曲线。[施工过程和四次过夜](playtests/ridge/decisions/README.md) · [睡前](playtests/ridge/decisions/near_bed.png) · [同图加铺](playtests/ridge/decisions/repeat_padded.png) · [首次冷醒](playtests/ridge/decisions/near_report.png)。

[TUNE] Godot 4.7.2 外置临时工程，534 项逻辑检查通过。844×390、1280×576、1280×720 各 522 项窗口触控检查通过。1280×576 点火近景采样，林边 20 FPS / GPU 5.15 ms，坡脚 21 FPS / GPU 8.32 ms。脚本加速推进的窗口采样无法反映手机持续帧率。新玩家读图、真机触感待验证。未生成 APK，下载页未改动。

## 《隔脊》RIDGE-SITES · 2026-12-14 · 本地验证，未生成 APK

[GAME] 修正手机横屏开局文字溢出。[两处营址](playtests/ridge/sites/start.png)从开局即可识别，[全谷图](playtests/ridge/sites/wide.png)允许分别选中。[探雪后](playtests/ridge/sites/scout_both.png)采集与预览可以同时出现。仍限两处固定营址。预览镜头后移，以人物为比例参照，未改动模型、睡台、施工或物资平衡。检查两类庇护所各四个入口方向，修正[朝南](playtests/ridge/sites/far_face0.png)与[朝北](playtests/ridge/sites/far_face2.png)时树干遮住人物的问题。

[TUNE] 在外置目录用 Godot 4.7.2 运行 `tests/run_all.gd` 和 `tests/touch.gd`。[逻辑 511 项](playtests/ridge/sites/logic-1280x576.txt)通过，林边雪深约 0.80 米，坡脚雪深约 2.34 米、坡度约 15.4°。[1280×576](playtests/ridge/sites/touch-1280x576.txt)、[844×390](playtests/ridge/sites/touch-844x390.txt)、[1280×720](playtests/ridge/sites/touch-1280x720.txt)各 334 项检查通过。重叠区域通过指定模拟位置后触屏点选验证。1280×576 下[雪沟](playtests/ridge/sites/near_preview.png)与[高床雪洞](playtests/ridge/sites/far_preview.png)预览采样分别为 15 FPS / GPU 13.94 ms、17 FPS / GPU 13.92 ms。仅为桌面自动回归采样，未做手机安装和性能实测。线上仍为下方 0.5.0。

## 《隔脊》0.5.0-ridge · 2026-12-14 · 已发布并核验公网下载

[GAME] [开局](playtests/ridge/050/start.png)点右上角折页图标，点「看全谷」进入[浅谷远行图](playtests/ridge/050/wide.png)。主要营址仍是林边与坡脚。触控回归从浅谷开局到西岬取柴、取桦皮并[生火烤火](playtests/ridge/050/pit.png)。林边与坡脚分别过夜生还。[深谷全图](playtests/ridge/050/deep_wide.png)可选南坡草甸与[风折林](playtests/ridge/050/deep_edge.png)。另一轮在西岭取材回林边，过夜生还。另测 [18:20 前后采集](playtests/ridge/050/scout_dusk.png)，仍在原地可操作。

[TUNE] 浅谷扩大到 160 × 112 米，深谷 208 × 144 米，各为原面积的 16 倍。新增六处共享远行地标，外围路段单独计时。西岬预估 39 分钟，触控测试核对实际到达与预估误差不超过 1 分钟。路线绕开固定树干、远处生成的林带、岩堆核心及营地，手动行走仍可穿过装饰物。

游戏提交 `5e16385`，X1T 构建 ARM64，包名 `org.bobbik.wintershelter.ridge`，versionCode 7。[签名与包内回归](playtests/ridge/050/apk-checks.txt)通过，v2/v3 与正式证书一致。解出包内资源经虚拟显示器运行 301 项触控断言。27,609,012 字节，SHA-256 `9c39d51f104d651bba87da9af4e82466aae607c874bdc3cc864b8ce02f9247d4`。[下载页](https://test.bobbik.org/winter/download/)已更新，保留原版 0.9.4 入口。已从匿名页面解析实际[下载按钮](https://test.bobbik.org/winter/download/winter-shelter-ridge-5e16385.apk)并分段取回全部字节，与签名包的长度、SHA-256 和内容逐一核对一致。

本地 Godot 4.7.2 [逻辑 491 项](playtests/ridge/050/logic.txt)，[844×390](playtests/ridge/050/touch.txt)和[1280×720](playtests/ridge/050/wide.txt)各 301 项触控检查通过。Iris Xe 在 844×390 下浅谷全图采样 22 FPS、GPU 13.03 ms，深谷全图 34 FPS、GPU 5.23 ms，风折林 15 FPS、GPU 13.25 ms。采样不代表持续帧率。未做 Android 真机安装、帧率及风声听感验收。

## 《隔脊》0.4.0-ridge · 2026-12-14 · 已发布并核验公网下载

游戏提交 `cdc8a34`。X1T Godot 4.3 构建 ARM64，包名 `org.bobbik.wintershelter.ridge`，versionCode 6。首个内部构建 `3219549` 没有通过静音检查，已改用游戏总线并重新打包。修正版[验签和包内回归](playtests/ridge/040/apk-checks.txt)通过，v2/v3 与正式证书一致，包内资源在虚拟显示器通过 283 项触控断言。取回 27,600,820 字节，SHA-256 `36221513bd7ade2e1fcbbef47a4ad8f1cbaac67e5ea48afb07fba0e856612890`。已更新[下载页](https://test.bobbik.org/winter/download/)的[《隔脊》APK 按钮](https://test.bobbik.org/winter/download/winter-shelter-ridge-cdc8a34.apk)，保留原版 0.9.4 入口。从公开页面解析按钮并分段取回完整文件，字节数、SHA-256 和文件内容均与本地签名包一致。后续 APK 按[项目交付规则](AGENTS.md)在同一轮完成上架和公网核验。

[GAME] [浅谷开局](playtests/ridge/040/start.png)与[山谷图](playtests/ridge/040/map.png)。野外点左上打开[随身手记](playtests/ridge/040/deep_notes.png)。浅谷生还后晨报可进深谷。新挑战换起点、外围和库存，营址仍为林边和坡脚。选路和返营会实际行走，可中断。点地和摇杆保留自由模式，路线只绕主要岩堆、固定林缘树和已选工地，不做每棵装饰树的碰撞。

[TUNE] 浅谷 40 × 28 米，深谷 52 × 36 米。浅谷林边 13:52 完工，[冷醒后获救](playtests/ridge/040/near_report.png)。坡脚 14:58 完工，[清理堵口后生还](playtests/ridge/040/far_report.png)。[深谷西岭](playtests/ridge/040/deep_chart.png)取柴和桦皮后回林边，行程 53.35 米，14:17 完工，[两次冷醒并生还](playtests/ridge/040/deep_report.png)。另一次重试走至[风折林](playtests/ridge/040/deep_edge.png)。脚本覆盖所有外围地名，验证选路时停表、中途停下、开局切换、同图重试及按朝向返营。

本地 Godot 4.7.2 Iris Xe [逻辑 278 项](playtests/ridge/040/logic.txt)，[844×390](playtests/ridge/040/touch.txt)和[1280×720](playtests/ridge/040/wide.txt)各通过 283 项触控断言。844×390 开局采样 7 FPS、GPU 10.93 ms，浅谷地图 46 FPS、GPU 12.94 ms，深谷地图采样 27 FPS、GPU 7.83 ms。以上为单点采样，含加载期，无法推断稳态帧率。短音效仅自动检查生成、静音与恢复，听感、图标初读和 Android 真机安装及帧率待验证。

## 《隔脊》0.3.0-ridge · 2026-12-13 · 本地签名候选

游戏提交 `f421e52`。ARM64，包名 `org.bobbik.wintershelter.ridge`，versionCode 5。在 X1T 用 Godot 4.3 构建，APK 的 v2、v3 验证通过，证书和前版相同。取回文件 27,575,978 字节，SHA-256 `24c86bb7df3f6622e6786f4e8cec7bc4d3b832421326d579b45ac8b8feb22fa9`。本轮未切换公网下载页。Android 真机覆盖安装、帧率与首次玩家理解度待验证。

[GAME] 两处候选地名可点击，探雪后才插旗。取柴分捡落枝、劈倒木、伐枯树。地形和林木参与挡风，入口与火堆分别计算。选址后可立即生火，入夜可继续行动或守火，主动入睡才切换到睡眠。见[玩法规则](CORE_GAMEPLAY.md)和[试玩方式](rebuild/README.md)。

[TUNE] 同图林边挡风 36%，伐掉西侧枯树后 22%。完工首火朝东 277 分、朝西 262 分。[逻辑 138 项](playtests/ridge/030/logic.txt)、[844×390 触控 182 项](playtests/ridge/030/touch.txt)与[签名和包内资源回归](playtests/ridge/030/apk-checks.txt)通过。桌面 Godot 4.7.2 Iris Xe 开局采样 30 FPS、GPU 10.28 ms。X1T 在虚拟显示器上重放 APK 资源，不能代表手机性能。

- [两地探雪](playtests/ridge/030/scout_both.png)和[林边预览](playtests/ridge/030/near_preview.png)。[伐倒枯树](playtests/ridge/030/far_felled.png)后可继续劈柴。
- 在 18:19 设置测试时钟，触摸捡枝后[18:21 仍在原地](playtests/ridge/030/scout_dusk.png)，随后[工地守火](playtests/ridge/030/scout_watch.png)再施工。另用逻辑测试验证未建成守火过夜。
- [林边雪沟](playtests/ridge/030/near_report.png)13:52 完工，00:45 冷醒取柴，最低 49.1。[坡脚高床洞](playtests/ridge/030/far_report.png)14:58 完工，02:10 堵口清理，最低 88.7。两局均到 07:00，铺垫和烘衣时机不同，结果不能单独归因于营址。

## 《隔脊》0.2.1-ridge · 2026-12-13

[下载页](https://test.bobbik.org/winter/download/)已切换至[新视角 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-3ac0b3c.apk)。游戏提交 `3ac0b3c`，ARM64，versionCode 4，包名不变，v2、v3 验签及证书比对通过。沿公网按钮取回的 27,563,690 字节与签名产物完全一致，SHA-256 为 `ff7a7805fe443f1b7930ea61e1836008043ac99891b922f85b221bb5499c9bea`。

[GAME] 开局与同图重试均恢复 45° 水平偏航、33° 俯角。建造预览和夜间剖面镜头不变。逻辑 118 项通过，844×390 源工程和 X1T 解出的包内资源均通过 151 项触控检查，覆盖两面旗标、两处营地和重试复位。另在 1280×720 窗口验证横拖环绕与复位。Windows Iris Xe 开局采样 37 FPS，GPU 9.96 毫秒。Android 真机帧率和安装升级未测。

## 《隔脊》0.2.0-ridge · 2026-12-13

[下载页](https://test.bobbik.org/winter/download/)已切换到[体感与营火 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-d0e4c30.apk)。游戏提交 `d0e4c30`，ARM64，包名 `org.bobbik.wintershelter.ridge`，versionCode 3。X1T 上 Godot 4.3 stable 构建，v2、v3 验签通过，证书与 0.1.1 一致。公网按钮指向的 27,563,690 字节文件与签名产物逐字节一致，SHA-256 为 `58ac89985ddd97a6b34a60fc5c913f21c5e85b19649c6237c2181d821c2b5782`。原版 0.9.4 保留独立下载入口。

[玩法](CORE_GAMEPLAY.md)与[试玩](rebuild/README.md)已更新。逻辑 118 项通过。Windows Godot 4.7.2 源工程与 X1T 上由签名包提取的资源均在 844×390 窗口完成 85 次触控点按、136 项检查，失败 0。两局均先主动起身再回铺，随后按事件照料营地并同图重试。

| 营地 | 夜间事件和操作 | 次晨 |
|---|---|---|
| 林边雪沟 | 01:46 冷醒，出门取柴、复燃、烤火、加铺、烘衣，03:01 回铺 | 07:00 寒冷生还，最低 49.6 |
| 坡脚高床洞 | 02:10 堵口，起身疏通、复燃、烤火，02:38 回铺 | 07:00 安稳过夜，最低 90.0 |

[TUNE] 固定背风条件，稳燃时添柴的前五个游戏分钟，雪沟模拟铺位约升 0.75°C，高床洞约升 0.29°C。两种结构均检查余温衰减、复燃及极冷时添柴烤火。Windows Iris Xe 加速脚本中铺位与冷醒采样 22–26 FPS，GPU 约 4.6–10.5 毫秒。X1T 为软件渲染。仍待 Android 实机检查升级安装、帧耗与长时间游玩温升。带烟囱的帐篷炉属于后续内容。

## 《隔脊》Android 试玩 · 2026-12-13

用户确定[日常交付优先 Android APK](rebuild/README.md#开始试玩)。视觉版游戏提交 `c43bfe6` 已在 X1T 用 Godot 4.3 stable 构建 ARM64 包，61 项逻辑检查通过。包名 `org.bobbik.wintershelter.ridge`，版本 `0.1.1-ridge`（versionCode 2）。v2、v3 验签通过，证书与 0.1.0 一致。文件 `winter-shelter-ridge-c43bfe6.apk` 共 27,551,402 字节，SHA-256 为 `339e041eea334d428baaab0f6734464e75c9cc6bad0eb23b99ccab55510cd3fe`。

取回的完整文件通过 SHA-256 与 ZIP 完整性检查。X1T 上用 Godot 4.3 载入包内资源，844×390 窗口注入 65 次点按，覆盖两个营址和同图再试，103 项检查通过。[公开下载页](https://test.bobbik.org/winter/download/)已更新到 0.1.1-ridge，保留原版 0.9.4 入口。沿页面按钮链接取回的[完整 APK](https://test.bobbik.org/winter/download/winter-shelter-ridge-c43bfe6.apk)与签名产物逐字节一致。Android 真机的覆盖安装、小屏读图与剖面性能待验。

## 《隔脊》雪林与营地视觉回归 · 2026-12-13

[本地视觉版](playtests/ridge/visual.md)以 `8aac713` 为对照，更新雪面、林线、日照、火光与两处庇护所内外景。Windows 窗口完成 18 组同机位对照、61 项逻辑检查和 103 项触控检查，便携包解压后能启动。此次未替换线上包。下一步在 Android 实机检查夜间剖面的帧耗和小屏读图，保留新玩家观察任务。

## 《隔脊》本地候选 · 2026-12-12

R1–R4 的一晚流程已有[可运行工程](rebuild/README.md)。[窗口记录与截图](playtests/ridge/README.md)覆盖双探针、两营址施工、过夜和同图重试。逻辑 61 项与触控 103 项均通过，Windows 便携包已从解压目录验证启动。正式发布仍为 0.9.4，旧存档隔离。

下一项为 R1–R4 新玩家观察。按[策划案第十节](雪中庇护所_完整游戏策划案.md)记录首次指认、选址理由、睡前操作、次晨解释和第二次主动改变的决定。只向玩家交代“找地方过一夜”。无法独立找到另一处时先调地标，无法解释掉温时检查铺位与晨报。暂不展开 R5、五晚、新版发布和存档迁移。回退试玩可直接启动根工程或使用旧版在线入口。

## 0.9.4 归档与重构准备 · 2026-12-12

本轮交付为[版本总结与复现入口](HANDOVER_CODEX.md)、[重构策划案](雪中庇护所_完整游戏策划案.md)和[工程边界](ARCHITECTURE_GODOT.md)。旧版标签锁定游戏提交，后续文档沿 master 维护。当时提出的 R1 用于验证玩家能否自行发现林边和隔脊两个营址，验收读[生产计划](PRODUCTION_PLAN.md)。五晚编排、第二天加固和存档迁移处于提案阶段。下方各日期的任务状态保留当时口径。

> **当前开发基线（2026-12-11）** 0.9.4 游戏提交 `0f1c587` 已推送至 master。线上 Web 已从该提交构建，公网浏览器进入游玩场景且游戏包 SHA-256 与构建产物一致。X1T 已使用与 0.9.3 相同的正式证书签署 Android 0.9.4（versionCode 13），v2、v3 均验签通过。已从[公网下载页](https://test.bobbik.org/winter/download/)完整取回 35,111,488 字节，SHA-256 为 `784bac20181986a0465d4f649b983c9e85ced220ede93c9f9e8de6b0a2137f84`，与签名产物一致。包名为 `org.bobbik.wintershelter`，构建标记为 `0f1c587-android`。Android 真机覆盖安装和试玩待验证。[Web 构建记录](https://github.com/bobbik1984/winter-shelter/actions/runs/48601875857) · [Android 导出记录](https://github.com/bobbik1984/winter-shelter/actions/runs/48603302751)
> **2026-12-09 本地视觉升级 [GAME]** 八类庇护所的剖面、床铺、入睡姿势与图鉴已更新，未修改工期、保温或关卡。Windows Godot 4.7.2 兼容渲染下，18 套逻辑测试共 5,208 条断言通过，390 宽触屏流程通过，更新松枝分叉与堆叠、枝墙、雪洞入口碎雪和雪沟砖缝后，姿势与结构检查 229 项通过。[17 组入睡实拍](playtests/shelter_space/index.html) · [逐场性能](playtests/shelter_space/results.txt)。启动时系统证书读取失败，退出有资源释放告警。尚未进行 Android 真机验证或更新线上版本。
> **0.9.4 视觉更新（2026-12-11）** 完工后的受雪时间驱动屋顶雪盖，外景与剖面共享状态。更新枝材阴影、树井低枝、岩檐补顶、洞口碎雪和横梁绑扎。[同机位预览](playtests/shelter_space/index.html)。本地 259 项场景检查及 5,208 条逻辑断言通过。
> **上游**：任务定义与闸门见 [`PRODUCTION_PLAN.md`](PRODUCTION_PLAN.md) §4.U（D18）；规则归并见 [`CORE_GAMEPLAY.md`](CORE_GAMEPLAY.md) §14；视觉红线见 [`VISUAL_LANGUAGE.md`](VISUAL_LANGUAGE.md) §3.1；提案原稿归档于 `references/historical-plans/2026-11-20_rethink_proposal.md`；协作与诚实验证规则见 [`AGENTS.md`](AGENTS.md) §5–§7；状态投影见 [`progress.yaml`](progress.yaml)。
> 本文件只回答"**现在做什么、谁来做、按什么顺序、做到什么算完**"。

---

## 历史任务：0.7 体验聚焦 — U 轨道（D18，2026-11-21 更新）

用户批准归并《开发文档_重新思考》提案至权威文档，率先完成 **U1（HUD 减法与三意图触屏重构）** 并授权编译正式签名 **0.7 Android APK（versionCode 7）** 供原手机同屏实测阴影与新触屏界面。在 U5 真人试玩闸门通过之前，暂停新增章节与庇护所种类。

| 顺序 | 任务 | 状态 | 执行者 | 说明 |
| :--- | :--- | :--- | :--- | :--- |
| 0 | **U0** 原 Android 手机 0.6/0.7 阴影与触屏实测 | `blocked`（待人工实机） | 用户 | 安装 0.7 APK 在原手机同地图边走边看，一并核验长阴影硬边、新 HUD 视野、防误睡与真机帧率 |
| 1 | **U1** HUD 减法 + 三意图触屏 + 防误睡 + 铺位硬事实 + 单焦点世界标签 | `done`（技术验收通过，待真机体验） | Agent | X1T Godot 4.3.stable 验证通过：18 suites / **4362 assertions PASS**（含 `loc` 2955 项、`build_session` 93 项、`game_rules` 72 项）、`touch_smoke_test.gd`（`--touch --touch-css=390`）PASS、`camp_detail_review.gd` PASS（近景绘制 506 / 三角形 207,725，xvfb 软光栅，非真机帧率）；对比截图 `snapshots/u1_hud_camp_close.png`、`snapshots/u1_hud_camp_play.png` 已审阅并微调右上菜单与天气卡间距 |
| 2 | **U2** 首章“两根探针”双候选营址构图 | `written-unverified`（已接入，待首次玩家读图） | Agent + 测试者 | 第二关从林边浅雪与隔脊深雪中选址。技术和真人验收分别记录在下方 |
| 2 | **U3** 踩实雪与岩脚接触面合入雪面 Shader + 近景岩体单变量对照 | `todo` | Agent | 等待原设备反馈 |
| 3 | **U4** 夜间冷醒停表代价透明 + 三时刻故事化晨报 | 首章第二关晨报与同图重试 `done`，冷醒停表代价 `todo` | Agent | 两处营址均通过过夜、晨报与同图重试检查。[验证记录](playtests/ui_morning_guide/README.md) |
| 4 | **U5** 首章第 2 关 A/B 真人试玩闸门 | `todo` | 用户 + 测试者 | 同存档对照旧版与 0.7 精简界面，回答三问（为什么睡这 / 哪次往返最值 / 明天改什么） |

### 第二至五章营址与工期（2026-12-04）

状态 `done`（桌面技术验收）。第二至五章的首屏按阶段提示认地物、比较营址、自主选择。第三章同一倒木，横干撑顶比根盘倒棚早 27 分钟完工。第四章首阶同图雪堆屋从 17:39 提前到 14:49 完工，采取夜间行动时冷醒次数从 9 降至 0。第五章岩檐在真实风影中避开树干。Windows Godot 4.7.2 通过 18 组、5,208 项逻辑断言、整局触屏与键鼠/手柄回归及 54 项实景选址检查。[实测对照与截图](playtests/campaign_design_review.md)

2026-12-06，Android **0.9.3**（versionCode 12，构建 `06db898`）已上架[游戏下载页](https://test.bobbik.org/winter/download/)。X1T 使用 Godot 4.3 通过 18 组逻辑测试（5,208 项断言）和整局触屏模拟，并从安装包中核对了第三章倒木提示、第四章开局与后段天光、第五章营址提示。包名与签名证书均与 0.9.2 一致。

已通过下载页按钮完整取回[正式签名 APK](https://test.bobbik.org/winter/download/winter-shelter-06db898.apk)，共 31,965,634 字节，SHA-256 与签名产物一致，为 `5debc288436354d3b45e88579e49cbf87f2682be813b110be17df90a2350fc95`。安卓真机覆盖安装和试玩待验证。

同日，[网页版](https://test.bobbik.org/winter/)更新到 **0.9.3**。X1T 使用与 APK 相同的 Godot 4.3 和提交 `06db898` 导出。两端成品中 12 项资源的 689 个配置值均与源码相符。桌面 Chrome 从公网首页加载了 `index-d3aff452e6.pck`，文件校验值与导出产物一致；在中文简报按下回车后，成功进入首章第一关的探索画面。APK 下载按钮返回 0.9.3 安装包。

### 铺床、工期与过夜反馈（2026-12-01）

首章第二关的雪沟和高床洞，以及第二章第一关无铲的树井，均已在 X1T 从采料跑到次晨。三局施工分别为 55、105、40 分钟。睡前能读到当下的保暖值损耗和门火作用，晨报能对应到实际冷醒或天亮；首章两条路线的同图重试通过。八种剖面分别检验平地与坡地的躺姿，另验天然根窝和帐篷入口。草穗与低枝的触屏采集均通过。可复现实拍、测试条件与真机验收边界见[试玩记录](playtests/balance_dec/README.md)。

### 自由探索时的触屏操作（Android 0.9.2）

走动时收起触屏操作键，摇杆回中或松手后再浮现。停步后即使缺料也能看到「生火」；点击灰色按钮会列出干柴、桦皮的当前数量和所需数量。材料齐备后可以长按点火，按到一半开始走动会取消。

首章第二关的 844×390 触屏模拟已验证移动时清空点击区域、摇杆回中、缺柴、缺桦皮、齐料后开始点火、走动中断。X1T 窗口采样：行走 57.6 FPS（GPU 7.76 ms），停步查看缺料 60 FPS（GPU 7.11 ms）。整局触屏回归及 18 组逻辑测试通过（4,656 项断言）。[行走画面](playtests/field_ui/field_phone_zh_walking.png) · [停步后查看生火材料](playtests/field_ui/field_phone_zh_fire_materials.png)

2026-11-30，Android 0.9.2（versionCode 11，构建 `3df0f19`）已上架[游戏下载页](https://test.bobbik.org/winter/download/)。包名和正式签名证书与 0.9.1 一致。发布构建通过 4,656 项逻辑断言、首章第二关触屏检查和 APK 资源检查。[正式签名 APK](https://test.bobbik.org/winter/download/winter-shelter-3df0f19.apk)

已从下载页按钮完整回拉 31,932,866 字节，SHA-256 与签名产物一致，为 `54a6d4bb8423bded8bce6a66d68b7df3a61d8ab9eae8c9e053c847ae02a22a5c`。Android 真机覆盖安装及手感待实测。

### 开局与探索界面（Android 0.9.1）

开局时，左下卡片给出当前关卡、第一步、天气与剩余天光。玩家可以直接出发，也可以展开选项查看课程说明、选择关卡、换地图或调整装备。首章第二关的第一步是到低脊两侧各探一针。

探索时默认显示当前行动、体温、时间和风。点击行动条或按 F1 可以查看清单、背包和详细目标。衣物潮湿、体温危险、日落将近会直接提示。施工预览保留工期与选址不合适的原因，缺垫料时走近可采集物仍会出现提示。

X1T Godot 4.3 已跑通桌面键盘和整局触摸操作，18 组逻辑测试共通过 4,651 项断言。另在 1280×720 桌面窗口与 844×390 横屏触摸窗口检查了展开、收起、改变地图、开局和施工预览。真机手感与帧率仍待 Android 设备试玩。[横屏开局](playtests/field_ui/field_phone_zh_briefing.png) · [横屏探索](playtests/field_ui/field_phone_zh_exploration.png) · [展开详情](playtests/field_ui/field_phone_zh_details.png) · [验证入口](tools/field_ui_review.gd)

X1T 单窗口英文横屏采样，每个状态连续测 24 帧。开局 18.5 FPS（GPU 49.09 ms），刚进入探索 32.6 FPS（19.25 ms），展开详情 59.9 FPS（6.55 ms），施工预览 60.0 FPS（6.31 ms）。开局画面的帧率仍低于游玩中段。

2026-11-30，Android 0.9.1（versionCode 10，构建 `1420564`）已上架[游戏下载页](https://test.bobbik.org/winter/download/)。包含庇护所图鉴、首章第二关晨报与同图重试、精简开局简报与探索界面。该包为 arm64，签名证书与官网 0.9 相同。构建通过 18 组逻辑测试（4,651 项断言）、整局触屏测试与导出包资源检查。APK 共 31,928,770 字节，SHA-256 为 `bd9126881e848041f70b645d9e0e314842a35b2cd36c6921018f1c8400517bf4`。

已沿下载页按钮从公网完整回拉，文件大小与 SHA-256 均与签名产物一致。Android 真机安装与游玩仍待验证。

### 施工节奏与日落前的准备（本地开发版）

玩家反馈搭完庇护所经常就天黑了。第三章第一阶的旧目标路线即使直接去取料，三趟搬运后仍在日落后约 28 分钟才完工。现在第一阶从 14:20 开始；树根倒棚、倒木斜棚、基础雪洞、高床雪洞的基础施工分别为 40、30、80、105 个游戏分钟 `[TUNE]`。第三章最后一阶仍从 15:30 开始。

| 相同路线（地图 0） | 调整前完工 | 调整后完工 | 调整后距日落 |
|---|---:|---:|---:|
| 第一章第三阶，高床雪洞 | 15:45 | 15:15 | 63 分钟 |
| 第一章第三阶，基础雪洞 | 14:58 | 14:43 | 94 分钟 |
| 第三章第一阶，树根倒棚 | 16:46 | 15:51 | 27 分钟 |
| 第三章第一阶，倒木斜棚 | 16:14 | 15:24 | 54 分钟 |
| 第二章第一阶，树井（对照） | 15:26 | 15:26 | 52 分钟 |
| 第三章第十阶，树根倒棚 | 17:24 | 17:04 | 日落后 46 分钟 |

X1T Godot 4.3 使用同图、同装备和同一套采集决策。走路按路程折算，数值取游戏时钟，玩家摸索和读图会再用掉一些时间。初阶倒棚在地图编号 0–7 全部于日落前建成，完工后尚余 26.6–31.5 分钟。默认图的 27 分钟足够挑一项准备；脚本把整套睡前事务都做完还需要 52 分钟。选址时的估时按备齐材料计算，实测表另计往返采集。[六条路线的逐项用时与复测参数](playtests/build_pacing.json)

18 组逻辑测试、4,440 项断言与项目标准整局触屏测试通过。844×390 渲染窗口另用中、英文各走高床洞与雪堆屋，四组共 18 个状态检查通过，覆盖换薄顶、确认施工、阶段推进与凝结减时。实拍使用 X1T 的 Xvfb / llvmpipe 软件渲染，截图帧 5–8 FPS，GPU 计时 121.6–196.8 ms。Android 实机手感待测；引擎退出时仍有资源释放提示。[选址实拍](snapshots/pace_build_preview.png) · [施工实拍](snapshots/pace_build_focus.png) · [界面检查工具](tools/pace_ui_review.gd)

### 首章双营址与第三章读图试玩（0.8 后的本地候选）

从正常选关进入第一章第二关，两处营址会随山谷一起旋转。林边的浅雪可以挖雪沟，立枯木与垫料就在旁边。越过低脊，背风坡脚能挖高床洞，玩家需要走回林边取料。两处都能沿用正常的探测、放置、施工与过夜流程。用其他已会屋型成功过夜时，晨报先确认过夜结果，再给出本关课题与同图重试的提示。[关卡资源](resources/levels/level_01.tres) · [双路线验证工具](tools/u2_review.gd)

第三章第一阶首张图用真实根盘拍摄天然和完工两种状态。两次拍摄保持相同的时间、地点、镜头和人物位置。玩家先看天然状态的短动画，选择风从哪边来，并在画面上指出卧位和可照顾到卧位的室外火位。锁定选择后再看施工后的同一地点。判断依据来自两种状态各自的现场点火校验及火与床的距离。[玩家观察页](playtests/c3_blind.html) · [主持与判分说明](playtests/c3_protocol.md)

X1T Godot 4.3 在首章第二关默认种子 686950 用角色输入实走两针与取料往返。在相同装备下另用按路程计时的施工脚本走两条路线，并将现场状态交给夜间模拟。下表记录调节施工工时前（4ed8d5d）的同图结果。

| 指标 | 近柴林边 | 隔脊坡脚 |
|---|---:|---:|
| 中心雪深 | 0.95 m | 2.45 m |
| 距最近可采干柴 | 2.92 m | 12.59 m |
| 所建营地 | 雪沟 | 高床洞 |
| 游戏内完工时刻 | 11:17 | 12:42 |
| 夜间最低保暖（0–100） | 51.1 | 90.7 |
| 冷醒次数、晨报结局 | 1，SAFE | 0，SAFE |

调节工时后，在开发版 `d74529c` 上以相同种子重新走完两条路线。近处雪沟仍在 11:17 完工，11:59 就寝，最低保暖 51.1，冷醒一次；远处高床洞在 12:12 完工，12:55 就寝，最低保暖 90.6，整夜未冷醒。两条路线都成功过夜。

双营址版本通过 18 组、4,406 项逻辑断言、触屏流程与章节简报检查。在 4 种风向与 4 种山谷组合中，两营址均在默认镜头内，近址到出生点、到可采干柴的距离均较短。Intel UHD 620 渲染测得桌面首屏 39.8 FPS、GPU 13.81 ms，844×390 模拟触屏窗口 61.1 FPS、GPU 9.06 ms，各取 36 个渲染帧。Android 实机数据仍待采集。[同种子路线记录](playtests/u2_routes.json) · [桌面首屏](snapshots/u2_campsites_opening.jpg) · [模拟触屏首屏](snapshots/u2_campsites_touch.jpg)

第三章的两次独立 AI 读图都识别了来风和卧位。小图首选火位在天然根窝旁被风吹灭，完工后同点成功。根据这个差异，长按生火的进度提示现在会反映火绒处的贴地风或枝头落雪；失败耗材直接读取点火判定，中文与英文一致。X1T 在真实输入与 UI 上逐点复核了两处选点、两种施工状态。最终逻辑回归 18 组、4,420 项断言通过。部分 Godot 检查退出时仍会报告资源释放警告。[独立审图与复点结果](playtests/c3_protocol.md) · [四次实际点火记录](playtests/c3_fire_replay.json)

第三章观察页已随当前开场更新到 14:20。重拍同一处倒木后，两状态的风投影、床位边界和火位采样与 15:00 旧场次一致；对同一选点的实际点火仍是天然时被风吹灭，施工后能点燃并惠及卧位。当前场次首次玩家答卷为 0。[当前玩家页](playtests/c3_blind.html) · [主持核验](playtests/c3_protocol.md)

首章 U2 的三人读风与两针理由、第三章五人独立盲测和 Android 真机操作各自记录。盲测回收后按每位玩家的首次指点、理由和实际操作复核。技术数据与真人通过人数分别保留。

### 林缘地标与采集物（本地候选）

林间营址岩和坡上露岩改为断裂的岩脊与低岩肩。白桦、立枯木、树桩、湿倒木和干草重做了远看可辨的轮廓；每处可采干草的三簇叶穗合为一个网格。采集位置、次数与挡风登记沿用原数据。

同种子、同一时刻、同一机位的[环境实拍对照](snapshots/environment_landmarks_comparison.jpg)和[树桩、湿倒木近景](snapshots/environment_wood_comparison.jpg)可由 `tools/environment_landmarks_review.gd` 复拍。Godot 4.3 逻辑回归 18 组、4,400 项断言通过；另核对 12 处林间岩的可见高度与雪沿接地。X1T（Intel UHD 620）1280×720、移动低画质配置，正常跟随镜头绘制调用 224 → 164，GPU 时间 7.15 → 7.50 ms，两版约 30 FPS。Android 真机帧率和耗电待测。

### 环绕观察与七类庇护所（本地候选）

- 户外、选址与建造特写均支持水平环绕。手机右侧空白横拖、桌面右键横拖、手柄右摇杆均以当前角色或营址为中心。树井建造剖切随镜头更新。进入庇护所时使用原有侧剖面阅读标注。操作说明已加入中英文帮助。
- 雪沟的横木与分段盖板、独立雪堆屋的洞口与偏心丘顶、老云杉树井的开口和雪肩按不同建造阶段呈现。倒棚、岩檐和普通倒木斜棚的枝顶共用连续积雪分布，三者分别显露立柱、悬岩和带根横干。帐篷帘间保留真实开口，能从门外看到睡袋与炉管。
- 验收采用 Godot 4.3 的七类营址双角度复拍、六类 GLB 逐阶段与剖面检查、帐篷门洞射线断言、18 组逻辑测试（4,385 项断言通过）及触控流程（含模拟手柄与镜头遮挡）。移动设备温度与帧率待真机复核。
- 重拍入口为 `tools/shelter_orbit_review.gd`。画面测试使用固定时刻和视距，对比各结构与接地形态。见[七种同机位对照](snapshots/shelter_orbit_comparison.jpg)与[帐篷近景](snapshots/shelter_orbit_detail.jpg)。六种外观 GLB 的各阶段几何合计由 32,972 减至 25,288 个三角形。X1T 的 UHD 620 在 1280×720 审图窗口的雪沟入口/侧面各采样 16 帧，两处均约 31 FPS、GPU 耗时约 20.5 ms。取样避开了写截图的停顿。

### 坡面雪洞与倒木根窝（本地实现）

基础雪洞和高床雪洞沿施工点周围的地形生成外壳与入口，底层地形碰撞仍沿用原网格。倒木营址在带根盘的横干下对齐入口和卧位；未施工时在根下休息有少量避风收益，施工沿用现有倒木营址流程。

游戏内画面对照：[坡面雪洞](snapshots/slope_cave_play.jpg)、[天然根窝](snapshots/windthrow_natural_play.jpg)、[完成施工的根窝](snapshots/windthrow_furnished_play.jpg)。当前依据 Godot 本地运行画面评审，Android 真机表现待验。

### U1 任务卡与验收回执（`done` — 技术验收通过，0.7 APK 已准备供真机测试）

```text
Task:       U1 HUD 减法与三意图触屏重构（D18）
Read first: CORE_GAMEPLAY.md §14, VISUAL_LANGUAGE.md §3.1, PRODUCTION_PLAN.md §4.U, AGENTS.md §5
Files:      scripts/systems/touch_mode.gd, scripts/ui/touch_controls.gd, scripts/ui/game_ui.gd,
            scripts/ui/hud_warmth.gd, scripts/ui/world_callouts.gd, scripts/systems/game_rules.gd,
            scripts/systems/game_director.gd, localization/messages.csv,
            tests/test_build_session.gd, tests/test_game_rules.gd
Depends:    0.6 (99476e4)
Status:     done（X1T Godot 4.3.stable 技术验收通过；原 Android 手机真机体验随 0.7 APK 同步开展）
Evidence:
  - tests/run_all.gd：18 suites / 4362 assertions PASS，0 failures（含 loc 2955 项、build_session 93 项、game_rules 72 项）
  - tools/touch_smoke_test.gd -- --touch --touch-css=390：RESULT PASS
  - tools/camp_detail_review.gd -- --low --touch --touch-css=390：CAMP REVIEW PASS（draw_calls 506 / triangles 207725，xvfb 软光栅非真机 FPS）
  - 前后对照截图：snapshots/camp_detail_20261119_after.png vs snapshots/u1_hud_camp_close.png、snapshots/u1_hud_camp_play.png
  - 审图微调：中文天气卡自动加宽后与右上菜单键接近，已将 top 槽位再左移 36 px 留足边距
```

**0.7 Android 测试版交付核验（2026-11-21）**：构建 `d05e35d`（`versionCode 7`，与 0.6 同正式签名 `O=bobbik, OU=Android, CN=bobbik`），已通过 18 suites / 4362 assertions、`touch_smoke_test.gd`、`APK CONTENT PASS` 并上传至 `https://test.bobbik.org/winter/download/`（`winter-shelter-d05e35d.apk`，31,514,543 bytes，本地与公网回拉 SHA-256 一致：`2a57f7ba083570b45f4f925f7edd81795465c925905cea2dda57a4f9d1918d9b`）。等待原手机实机试玩反馈（一并核验 0.6 长阴影与 U1 新 HUD / 防误睡）。

---

## 雪洞雪色修正与 0.4 发布（2026-11-19）

用户确认雪屋应与相邻雪地呈现相同雪色，并授权打包上线。雪洞外壳、雪裙和弃雪共用地面雪色着色，色调取工地周围的雪深和倾角，外形仍按自身法线受光。洞内材质保留深度指示。雪裙和施工覆雪贴合地形三角面，压雪从中心向边缘减弱。没有增加绘制层，物理、雪深与保暖规则保持原状。固定机位截图 `snapshots/snow_match_v04.png`，X1T 手机低档白天、夜晚窗口和触屏流程通过。

0.4（code 4）已以 `014d907` 发布到 Web、APK 下载页和 GitHub Release。核验见 `playtests/v04_20261119_delivery.json`。

### 0.4 画面诊断

默认关卡固定机位、中档、下午、拉远镜头检查。关闭冰湖和太阳阴影后，远处树林中的白带仍在；隐藏 FarTerrainMesh 后白带消失。远景网格在地图四边中段沿边缺少采样，单边跨度达 100 米，而远树按连续高度函数落点。优先让远景内缘与可玩地形共边、近远雪材质过渡，并让树根贴合实际三角面。Compatibility 下实测景深关闭；人物前方的清晰度横线尚未可靠复现，需在对应视角移动镜头区分地形边界和级联阴影。

本地预览已沿地图内缘逐米对齐高度，并让远树按绘制三角面落点。相同机位、14:20、中档实机渲染对照见 [林坡局部对比](snapshots/far_terrain_preview_comparison.jpg) 和 [调整后全景](snapshots/far_terrain_preview_full.jpg)。林间直边在此机位消失，远雪材质仍较平。人物前方横线与 Android 帧时间待验。

0.5（code 5，构建 `481a5ad`）已发布至 Web、APK 下载页及 GitHub Release。APK 与 0.4 同签名，公网下载哈希与本机构建一致。[交付核验](playtests/v05_20261119_delivery.json)。

### 0.5 实机反馈：近处雪面的阴影硬边

实机截图将位置标在角色与枯木之间。固定太阳与机位后，禁用方向光阴影使本地相似硬边消失；只关闭地形投影仍有树影硬边。手机兼容渲染试用单张方向光阴影图和低档软阴影过滤，沿用各档距离与原有分辨率。已检查三档设置及[同机位局部对照](snapshots/mobile_snow_shadow_comparison.jpg)。树影变柔，部分林冠轮廓仍呈折线。待原设备同地点验证。

已发布 [GitHub Release v0.6](https://github.com/bobbik1984/winter-shelter/releases/tag/v0.6)，Android 构建 `514ef9b`，versionCode 6，与 0.5 同签名。GitHub APK 与本地 SHA-256 一致，4281 项逻辑断言、触屏流程与 APK 内容校验通过。原手机的阴影效果待复测。

## 历史任务：CAMP-DETAIL（2026-11-19）

用户认可将视觉投入转向岩脚积雪、营地生活痕迹和雪面层次，不再比较细微树形。实施一块真实世界内庇护所样板并接入已有施工刷新：连贯旧树回归；静态入口踩实雪与侧边弃雪；真实材料堆的网格与批绘；岩面覆雪融合与抑制均匀雪晶噪点。材料显示必须来自 SitePile，装饰不成为虚假可采资源，不改变雪深、地形、碰撞、火、保暖或太阳方位。树丛重排与新增灌木延后，避免改变可读路线。

验收：同固定机位前后近景 / 正常距离 / 岩石 / 夜景截图，手机低档原生窗口短测；封闭入口不得被弃雪堵住；阶段 0 无施工痕迹、阶段 1 保留既有开挖外观、入口整理从阶段 2 开始、后续阶段不重复累积节点、空材料堆无假柴；贴合旋转 / 斜坡雪面、冰面过滤、几何预算与有限法线测试；逻辑及触屏回归。截图中的已完工与材料库存为明确测试布景，不冒充完整人工通关。仅源码实施及本机验证，不自动打包部署。待视觉审阅。

验收进展：代码接入并完成本机技术验证，整体视觉待用户审阅。18 suites / 4281 assertions PASS，其中营地 31 项；原生窗口验证施工阶段切换不重复留节点、雪裙朝上、空库存无材料、12 柴 / 4 垫层的重复刷新只有两组批绘、地物锚点和库存均不变。触屏整局已通过建造、进洞、睡眠、起床、重试；材料摆位补充为避让真实树冠 / 岩体，仍沿用以工地为中心的耗料和卸货规则。设置位于 EnvironmentDetailSettings；全局更新近树与岩面 / 雪晶，工地细节则随工地阶段出现，不需要单独开启测试场景。

X1T UHD620，1920×1080 / 手机低档 480 3D 高度，固定机位前后：近景绘制 592→541、三角形 254087→220545；正常距离 594→543 / 254602→221060；岩石 362→354 / 132662→130580；夜景 347→324 / 121829→107819。均约 30 FPS，受限帧约束。组合调整包含旧树回归和批绘，不能把减少量全部归于新增营地细节；不是 Android 真机持续帧率 / 温度验证，GPU 计时 0 不可用。Godot 原有渲染后端限制与退出资源清理提示仍在，逻辑日志中的备份失败由旧存档异常测试主动构造。

证据 `playtests/camp_detail_20261119_results.json`，截图 `snapshots/camp_detail_20261119_{before,after,clean,rock_before,rock_after,stock,night}.png`；原始图与日志在 `~/work/local/stage/winter-shelter/camp-detail-20261119/`。无 UI 图仅供美术观察，性能统计使用有 UI 的原生窗口。窗口中高床雪洞与库存为声明的布景，触屏整局另行回归。此轮属于组合与基础表现改进，尚未达到参考图的雕刻岩面、细致雪材质和庇护所资产丰富度，不把技术通过当作用户美术接受。未打包、部署或推送 GitHub，线上 / APK 仍为 0.3。aligner reviewed-patch dry-run 仍因注册路径 `common/wild/todo.md` 缺失而失败，未直接改写 todo/progress。

### 后续画面评估（方案建议，待实施）

对照 `references/frost_punk_ref.png` 和本轮营地、岩石截图，优先优化**雪面与物体的接触过渡**，其次才是主要岩体轮廓和雪洞入口材质。当前岩脚仍有浅色多边形外边，入口踩实雪有独立贴片感。营地与岩脚装饰取连续高度函数，地形实际由 1 m 网格三角面绘制并生成碰撞。Godot 4.3 headless 在默认种子 7 的营地附近（x=17–25，z=1–9，0.1 m 步长）采样 6561 点，连续高度与三角面插值最大差约 3.2 cm，超过入口 1.4 cm 抬高与岩脚 1.8 cm 下沉量；截图边缘还受独立材质色差影响。现有三种岩体 GLB 各 124–128 三角形，可用于轮廓对照。

建议先在同一营地做两次单变量对照。第一步把踩实雪和岩脚浅色过渡合入原有雪面着色，局部掩码优先复用地形数据，真正隆起的弃雪保留少量几何并按实际三角面贴合。第二步用现有岩体网格测试替换一组近景圆石，复用原实例、碰撞与材质槽，比较岩面形状与覆雪关系；仅当普通游玩距离效果不足时再制作新资产。第一步和第二步分别在固定机位的白天、阴天和低档 480 高度验证，记录相同视角的绘制量与未限帧帧时间；Android 持续性能与温升单独实测。上述为分析建议，并未实现或发布。

## TREE-SAMPLES（2026-11-18，已结束比较，转 CAMP-DETAIL）

用户批准按 TREE-LOOK 结论推进样树测试。范围：三种资源化候选（饱满、略疏、下垂枝），保留原版基线；同机位 / 光照 / 材质 / 风向 / 缩放的单树对照，手机低档临时成林截图与绘制/帧率采样。以连贯锥形树冠、搭接枝层、贴附积雪为目标，允许局部不规则轮廓。原地物坐标、雪深、可采资源、碰撞与玩法不变。

验收：候选网格有限、正面方向正确、固定种子可复现，零风与参数边界有回退，原版 / 远景网格不变。每种树在正常游玩距离和近景均可辨识；实际窗口比较低分辨率成林，给出候选建议与性能代价。先交付候选预览供用户审阅，暂不永久替换整个森林，不打包或部署。

验收进展（2026-11-19）：三种候选与对照工具已实现，技术验证完成，等待用户视觉选择。0 为原版（542 三角形）；A 为饱满型（664）、B 为略疏型（576）、C 为下垂枝型（608）。最终方案基于旧版连贯枝层做资源化变体，单不透明表面，无新增纹理、面片或每树处理；平滑雪锥 / 环状枝层与简化针叶裁切面片的试验未达画面要求，未纳入最终代码。研究试验存放项目外，不把某次试验失败推广为该技术不可用。

最终逻辑 17 suites / 4250 assertions PASS，其中候选 54 项：封闭体、面朝向一致、有限单位法线、固定种子、风向偏冠、树冠高度无空白带、异常参数回退、原版 / 远景保持及候选未暗中替换生产路径。真实窗口同时交付近景和正常距离单树对照，以及每种候选临时成林图；树干 / 资源 / 岩体登记坐标逐项不变，所有运行参数与网格只在测试进程内改变和恢复。

X1T UHD 620 / 1920×1080：手机低档（480 3D 高度，UI 原分辨率）0/A/B/C 短时采样为 30.01/29.98/30.01/30.00 FPS，绘制均 643；三角形 232467/254671/238655/244479（A +9.55%、B +2.66%、C +5.17%）。中档为 24.03/23.93/25.24/24.46 FPS，绘制 942/943/942/943。不是手机真机持续帧率 / 发热验证；限帧轮 GPU 计时 0 不可用；原有退出清理警告仍存在。对照统一使用针叶色增益 1.5、固定风向并冻结枝摆，避免时间差干扰形态比较；此调色不写回生产材质。

补充取消限帧采样：临时将内存中的游玩预算设为 0 并逐项断言 `Engine.max_fps == 0`，结束恢复；0/A/B/C 为 63.14/49.50/54.69/48.54 FPS。此为一次顺序短测，含 UI / 预热 / 温度波动，不能将差值归因于树模型或视为长时性能余量保证。启用 GPU 测量后末帧为 20.47/17.86/10.34/13.98 ms，非均值，不用于候选排序。结果和限制均存入同一证据 JSON。

回执：`playtests/tree_samples_20261119_results.json`；`snapshots/tree_samples_20261119_{gallery,mobile_gallery,forest_A,forest_B,forest_C}.png`；原始桌面 / 手机图和日志在 `~/work/local/stage/winter-shelter/tree-candidates-20261118/`。当时建议 A 作主树候选，B/C 少量混入；用户随后认为四版差异不足以继续比较，已转 CAMP-DETAIL 并采用连贯旧树。此段保留样树轮次的历史事实；线上 / APK 仍为 0.3。公共进度投影仍须通过 aligner 的注册路径修复后对齐。

## 历史任务：TREE-LOOK（2026-11-18，用户视觉退回）

用户明确反馈 ENV-DETAIL 新树冠过于零散，效果不如修改前，要求研究合理表现。该反馈覆盖上一轮树形候选的正向评价；工程测试 PASS 不能作为树木美术通过的依据。此次只研究和对照，未修改游戏树模型或发布。

评估完成：源码将原来连续枝层改成 6 层、每层 6 组薄菱形枝片，层间约 0.92 m，枝片高度仅为枝长的 0.11；枝片缺乏搭接，整体树冠被挖空，白雪 / 暗叶对比又强化孤立形状。在手机低分辨率下，细木枝连接丢失，雪片成为碎点。实测近景面数旧版 542 / 新版 596；本次稀疏不是性能预算所迫。

真实窗口同机位、同一套现有补光 / 材质 / 画质 / 地物位置，只在临时进程中替换旧树网格，对照完成：`~/work/local/stage/winter-shelter/tree-look-research-20261118/{current_fragmented,legacy_coherent_same_light}.png`；日志同目录 `winter-tree-research.log`。结论：旧版整体轮廓更连贯，当前分离枝片形态不接受。正式来源仍为 0.3；本地游戏源码仍停留在 c6b19ec，未把临时对照替换写回。

下一候选建议（研究建议，尚未实现或获视觉确认）：以饱满、连续、略不规则的锥形树冠为主；枝层重叠、枝梢下垂，局部露干；积雪贴附枝叶上侧，保持灰绿叶层的连续体积。优先试不透明叶团 + 少量轮廓细节，局部裁切面片为候选增强；先做 2–3 棵样树，在正常机位、建造近景和手机低档对比，通过视觉审阅后再替换整片森林。研究来源与细则见 VISUAL_LANGUAGE §2.3b。

## 历史任务：ENV-DETAIL（2026-11-18）

用户要求参照 `references/frost_punk_ref.png` 增加当前环境细节，并兼顾手机持续性能。范围：近景云杉的分枝与积雪轮廓、岩脚贴地积雪与碎石组合、脚印压痕及施工区细节，校准日夜环境补光以保留阴影细节；复用不透明材质、单 surface 和分块批绘，不增加实时灯光/全屏效果。树干、岩体位置及碰撞、可采资源、雪深、风向、夜间规则保持现有契约；远景仍用简化树。

验收：同场景同机位前后截图及帧率/绘制量对照；云杉变体保留迎风短枝，不再是完整层叠锥面；新装饰服从雪面、坡度与冰面，且不成为虚假资源；脚印有脚掌/边缘层次并受固定实例预算约束。覆盖网格有效性、固定种子、低细节远景和正常/异常配置；逻辑与场景回归。仅实施和验证，不在本轮自动构建或部署；正式发布仍为 0.3。

验收结果：源码实现及本机技术验证完成；本轮用户视觉审阅明确退回树形（见 TREE-LOOK），其余环境细节不因此自动获得用户认可。未构建或部署，线上 / APK 仍为 0.3。最终逻辑 16 suites / 4196 assertions PASS（环境细节 36 项，含固定种子、面数预算、网格朝向、异常配置、冰面过滤和不修改地形/地物）；触屏整局、键盘整局、地物回归 PASS。固定机位真实窗口覆盖日间 / 阴天 / 夜间、洞口暖光代理隐藏与灯强度约束，桌面和手机配置均 RESULT PASS。树干、可采枯木、岩体登记位置逐项与改前一致。

本机 X1T UHD 620，1920×1080 窗口：中档三个视角绘制 940→944 / 524→528 / 968→972，三角形增加约 1.04%–4.38%；帧率由 24.2/26.6/22.9 到 23.5/26.4/25.7，属于同一量级波动，不宣称提速。低档手机配置模拟三个视角 29.99/30.00/30.01 FPS（480 高度渲染、UI 原分辨率）；不是 Android 真机温度或性能实测。新增装饰生成通过一次性采样缓存由约 977 ms 降至 459–488 ms，不做逐帧生成。GPU 计时返回 0，不可用；原有退出资源 / 纹理清理提示仍存在。

近景审查发现新增面的绕序使鞋印与部分表面朝下，已按 Godot 顺时针正面规则修正，并补上鞋底 / 雪沿向上、树皮向外的测试；最终截图已确认可见。洞口旧 GLB 自发光矩形隐藏，既有灯内移并降低强度，没有新灯或加温规则。证据 `playtests/env_detail_20261118_results.json`、`snapshots/env_detail_20261118_{before,after,entrance,night}.png`；原始日志与完整桌面/手机截图在 `~/work/local/stage/winter-shelter/env-detail-20261118/`。已通过公共 aligner 对本轮 todo 投影执行 reviewed-patch dry-run，仍因注册相对路径 `wild/todo.md` 不存在而终止；未直接改写进度投影。

## 历史任务：C1-COMPACT / RELEASE-03（2026-11-17）

用户已同意第一章精简为三个主线课题，并明确授权更新线上与 APK。范围：第一章三个资源化教学配置、第三关开放第二章、旧 4–10 关转可选挑战、存档兼容、双语 UI、回归与 0.3/code 3 发布；包含已提交但未发布的 MENU-DEFERRED / NIGHT-RECOVERY 修复。其他章节的十关结构保持当前设计。

验收：首屏第一章只显示三个主线关；每关有不同课题，第二关以相同天气比较高床结构，第三关练过夜准备。主线第三关通过后默认进入第二章，可选挑战独立标识且不阻挡主线。旧进度、地图计数和最佳成绩保留，迁移前备份；正常/边界/旧存档测试及触屏回归通过。正式签名 APK 可覆盖旧包；GitHub、下载页和 Web 来源一致并核对公开下载哈希。构建暂存放项目外，保留旧包，不安装新依赖。

验收进展：15 suites / 4160 assertions PASS，触屏整局、输入整局、地物回归均 PASS。真实窗口专项验证第一章三按钮、第二关课题中英切换、第三关 13:00、通关默认去第二章、七个可选挑战及返回主线，RESULT PASS；截图 `snapshots/compact_chapter_*.png`，末帧 21 FPS（并发测试期间，GPU 计时不可用）。规划机器人按真实资源与步行耗时完成默认地图三条准备路线，实际返回铺位后评估：BasicCave SAFE/最低 63、高床 SAFE/90、第三关高床 SAFE/84；这是路线模拟，不代替手机人工试玩。旧机器人卸货点在门外，已修正为过夜评估前走入实际铺位；未放宽保暖规则。逻辑测试退出时仍有既有 ObjectDB/Resource 清理警告。

发布完成：0.3 / versionCode 3，发布代码 `9547f4ea8803dd1696636fd67ce7f05df060c24d` 已推送 master，GitHub Release `v0.3` 已附正式签名 APK 与校验清单。Web 标记 `9547f4e`，PCK `index-4c02213836.pck`；595 项导出资源属性与源码一致。APK 31,475,824 bytes，SHA-256 `e7c9b1c3efa05fe36098cf5f07bf5b584af818075756f28d03102bf00c8fc6b9`；版本、arm64 架构、与旧版相同的正式签名及包内三关/翻译/手机配置检查 PASS。下载页已切换 0.3；从公网重新下载 APK 与 PCK 后全文件哈希均与本地产物一致，GitHub 资产 digest 同样一致。旧 APK 保留。证据 `playtests/v03_20261117_delivery.json`；入口见 HANDOVER_CODEX §6。未连接 Android 真机，安装及手机温度实测仍待用户验证。`project_aligner.py` 的公共注册相对路径仍指向不存在的 `wild`，因此不直接改 `progress.yaml` / `todo.md`；待公共映射修正后对齐。

## 历史任务：MENU-DEFERRED / NIGHT-RECOVERY（2026-11-16）

来源：用户实机反馈选章/选关延迟、天黑强制睡眠形成死循环、夜间添柴位置与外出操作不清楚。

- 范围：简报选择/开始加载、睡眠与自由行动切换、实际睡点判定、火源说明、中英文案和对应回归；规则并入 CORE_GAMEPLAY，结构并入 ARCHITECTURE_GODOT。
- 验收：箭头与换图不重载场景；开始后才按所选配置重建一次，并显示加载反馈。天黑继续自由行动；夜里可主动醒来、起床移动、采集和添柴；重复起床/入睡不重置日出截止、燃料、最低保暖值或已发生的夜间记录。远离工地睡觉按实际露天状态计算。封闭雪洞/开放棚屋/帐篷炉分别说明火的位置和供热范围。
- 验证：纯逻辑正常/异常路径、真实输入关卡切换与夜间往返、触屏及双语覆盖；截图附帧率与不可测项目。既有图、存档和玩家设置保留。
- 权限：当前获准实施和测试；本轮未获新的打包/部署指令，不构建或发布安装包。回滚锚点 cb4afa7；不安装依赖、不迁移项目目录。

验收结果（2026-11-17）：源代码修复已通过验证。逻辑 15 suites / 4105 assertions PASS；触屏整局、键盘整局、场景回归 PASS；真实窗口专项覆盖选关控件同步、开始前加载提示、天黑保留移动、露天不借用远处庇护、真正进入洞内睡觉后起床退出室内相机、室外添柴/采木、各火堆独立燃料、再睡不刷新时间/最低保暖值、醒着到日出结算及报告保留实际铺位，全部 PASS。截图为 `snapshots/night_recovery_20261116_*.png`，最终实测日志 `playtests/night_recovery_20261117_{logic,touch,input,wildlife,window}.log`；专项窗口末帧 59 FPS，GPU 计时返回 0（不可用），不等同手机帧率。原有渲染后端/退出资源泄漏提示仍存在。旧触屏布景曾站在门外却要求按洞内预测，现改为回到实际铺位，并在测试回拨时钟时重置该独立布景的夜间历史，保持原预测断言。

发布状态：未重新构建 APK 或上传网页版；后续获准打包时需升版本并增加 versionCode，不覆盖 0.2。进度投影未直接改写：已调用公共 `project_aligner.py` reviewed-patch dry-run，但登记相对路径 `wild` 在公共根目录下不存在，验证阶段终止；公共路径映射修正后再对齐 `progress.yaml` / `todo.md`。

## 2026-11-15 Android 0.2 与 i18n

690 条译文已迁入 `localization/messages.csv`，由 Godot TranslationServer 加载，CSV 为唯一编辑源；保留 `Loc.t()` 调用、触屏改写与用户语言设置，首次启动跟随系统，支持区域归一化与英文回退。语言检查增至 2821 项，全量 15 suites / 4061 assertions PASS。

手机采用 Tuning 的 30 FPS 游玩 / 15 FPS 菜单预算、1024 阴影图集，三档 3D 高度 480/600/720；后台冻结场景树、停渲染静音，恢复原暂停/静音状态；触屏失焦释放按键。报告停止绘制主世界，入睡剖面只请求单帧。真实窗口同场景：未限帧 world/pause/report 57.8/56.7/55.9 FPS，启用手机配置 30/15/15 FPS；进程 CPU 时钟占用分别从 94.3/75.4/77.1 降为 51.0/33.5/23.0 ticks/s（Linux USER_HZ=100，单个逻辑核百分比量级）；报告 draw calls 676→203。该结果来自 X1T UHD620，不能当作手机温度或续航的实测结果；GPU 计时不可用。后台/恢复与物理 60 Hz 检查 PASS。证据：`tools/mobile_perf_review.gd`、`snapshots/power_20261115_*.png`、`playtests/v02_20261115_*`。

发布记录：`28fbf8c` 已推送 GitHub master，Release v0.2 含 APK 与校验清单；线上 Web build `28fbf8c` / `index-78a1006059.pck`，APK 下载页已指向同一版本，保留旧包。服务器 APK SHA-256 与本地一致：`c7ccbbdb0f4c86a5026fdc87461b0476b27b89d5f141e6ea37bf82c617b76c87`。

Android 版本升为 0.2/code 2，使用原正式签名。导出前清理已导出资源缓存，导出错误中止构建。实际手机安装、发热和续航仍需真机验收；本机没有可用的已连接 Android 设备。

## 2026-11-14 真人截图回归（机制/UI 已验证，美术继续打磨）

追加入口与语言复核：现有冷气隔离按预设及阶段计算，不是气流模拟；说明现已明确睡台应高于入口低位通道，基础雪洞 5/5 不包含高台。中英文报告共用判断分支；校对保暖值、干草垫层、通气孔、固结及湿衣/火源相关表达；补齐动态阶段标题。690 条词表的非空、格式参数类型/顺序、动态预设标题和十类庇护所归因检查共 1436 项通过；全量 15 suites / 2676 assertions PASS。修复结算页 L 切换语言，并避免切换时重复记录成绩。实际窗口输入路线不传送、不补料：10:00 开局→采集 2 木柴、4 垫层→选址→12:07 基础雪洞 5/5→湿衣入睡→失温结算；此路线验证操作链路，不代表安全过夜或通用平衡。日志和截图为 `playtests/language_20261114_*`、`snapshots/walkthrough_20261114_*`。修复原测试的科学计数格式错误；渲染后端提示与退出泄漏仍存在。

修复入睡残留工地卡、洞内重复目标/背包、卡片重叠；封闭雪洞禁无效添柴/隔墙烘袜；统一白天夜晚柴耗、帐篷火炉参数；活动文案显示铺位内活动与净回温；示意剖面雪层和描边减重。证据在 `snapshots/review_20261114_*.png`，验收脚本 `tools/review_shelter_smoke.gd`。验证：15 suites / 1827 assertions PASS；touch smoke PASS；1280×720 真实窗口（触屏 CSS 390）截图回归 PASS，末帧约 53 FPS，Compatibility 后端 GPU 计时返回 0（不可用）。日志 `playtests/review_20261114_{logic,touch,visual}.log`。基线已有格式化错误、渲染与退出泄漏提示仍存在。完整美术保真度仍需持续提升，不能将此次局部调整当作达到参考图。


## 0‴. 现阶段优先级（2026-11-01，用户定调）

> "**机制与正确的表现更重要**，现阶段专注这里。"——先保证规则按设计工作、画面 / 文案 / 报告如实反映本图真实状态（数字取实测），再谈打磨。审每个改动时先问：玩家看到的和规则算的是不是同一件事？

## 0⁵. D14 可玩的夜晚（2026-11-01，现在做）

旧夜晚是一次性公式结算，硬阈值让平衡没有容错（我在"窒息"与"冻死"之间来回调就是这个原因）。D14 把夜晚变成快进可玩的一段：体温曲线、黑暗、冷醒事件与夜间行动、**冻死前必醒一次**、结局按整夜最低体温。规则 `CORE_GAMEPLAY.md` §10，任务 `PRODUCTION_PLAN.md` §4.N。

**顺序**：N1 纯逻辑模型（先测试）→ N3 事件与行动 ‖ N2 播放与黑暗 → N4 报告 → N5 机器人与平衡 → 再回到 S5 其余庇护所（雪堆屋、岩檐、倒木斜棚）与 S7。


## 0⁶. B — 建造特写与材料往返（D16，2026-11-02 用户方向；B1–B4 已实现，等真人试玩）

用户方向：确认地点开始搭建时镜头拉近，专注施工；材料不足时在阶段边界暂停、镜头回远景，采集后回到半成品继续。

- **规则**：`CORE_GAMEPLAY.md` §12；**镜头**：`VISUAL_LANGUAGE.md` §1「建造特写」；**架构**：`ARCHITECTURE_GODOT.md` §3.10；**任务卡**：`PRODUCTION_PLAN.md` §4.B（B1–B4）。
- **硬规则**：特写内玩家、背包、雪铲与手部动作不得遮住工地入口或当前施工面；必要时侧移机位，或仅对角色模型淡出/隐藏，不改碰撞、位置与控制。
- **现状**：B1–B4 已实现（见 `progress.yaml`）。用户定：携带上限 + 工地共用材料堆；火按柴堆、风和天气决定（`CORE_GAMEPLAY.md` §10.2b）；所有关卡同一套规则。
- **顺序**：B1 特写相机 → B2 角色不遮工地 → B3 暂停/恢复/工地卡 → B4 材料经济与 720p 回归。
- **D14（N1–N5）已完成**（2026-11-02）；真人试玩未做。


## 0⁗. D13 章节 / 庇护所 / 地形（2026-11-01，用户方向）

用户方向：5 章 × 10 阶；庇护所熬过一夜即学会、可回旧章节重玩；地形多样（起伏、树密度、湖岸、悬崖）；同章内难度 1–10；所有关卡有雪。规则 `CORE_GAMEPLAY.md` §9，任务 `PRODUCTION_PLAN.md` §4.S。

**用户已定（2026-11-01）**：①每阶默认固定一张图，玩家按 [N] 才换新图 ②第 5 阶通过即开下一章 ③新存档只会雪沟（现实中最容易的应急雪庇护所）④先做地形配方（S1）。
**仍待确认**：章节草案（§9.5）、新庇护所顺序（树井 → 雪堆屋 → 岩檐 → 倒木斜棚）。

**顺序**：S1 地形配方 → S2 地物规则摆放 → S6 装备 ‖ S4 庇护所学习 → S3 章 × 阶 → S5 新庇护所（逐个）→ S7 平衡 → S8 试玩。

## 0″. D12 关卡阶梯（2026-11-01，用户拍板，覆盖 §0′ 第 3 行的"不加系统"）

用户决定：单局结构改为 **5 关逐级提高难度 + 关内随机 + 通关后自由模式**（`PRODUCTION_PLAN.md` D12，规则 `CORE_GAMEPLAY.md` §8，任务 §4.L）。L 轨道可以在 PT01/PT02 之前施工；试玩直接试关卡版。

| 顺序 | 任务 | 执行者 | 说明 |
| :--- | :--- | :--- | :--- |
| 1 | L1 关卡数据 + 种子 | godot-dev | 先写测试 |
| 2 | L2 环境旋钮 ‖ L4 关卡选择与解锁 | godot-dev ×2 | L2 改 world 脚本，L4 改 UI / records，不冲突；`game_director.gd` 两边都改 → 主控合并 |
| 3 | L3 风向 = 整图旋转 | godot-dev | 风险最大；有 ±30° 抖动退路 |
| 4 | L5 课题文案 | godot-dev | EN + ZH |
| 5 | L6 关卡平衡 + CI | godot-dev → verifier | 每关 4 山谷 × 3 种子 |
| 6 | L7 试玩（关卡版 PT01/PT02） | 你 + 测试者 | 替代 §0′ 第 1–2 行的试玩内容 |

```text
Task:       L1 关卡数据
Read first: CORE_GAMEPLAY.md §8, ARCHITECTURE_GODOT.md §3.9
Files:      scripts/resources/level_def.gd (new), resources/levels/*.tres (new), scripts/systems/level_state.gd (new),
            tests/test_levels.gd (new), tests/run_all.gd
Depends:    —
Done when:  5 关 + 自由模式 .tres（数值按 §8.2，标 [GAME]/[TUNE]）；同种子抽取可复现；抽取落在本关范围；
            --level / --seed 解析；run_all 全绿
Do NOT:     改任何 world / UI 脚本（L2 / L4 的事）；手写 uid
Needs Godot: 是（headless 测试）
```

```text
Task:       L3 风向 = 整图旋转
Read first: CORE_GAMEPLAY.md §8.3, ARCHITECTURE_GODOT.md §3.9, AGENTS.md §4.1（相机红线）
Files:      terrain_height.gd, snow_field.gd, forest_scatter.gd, scenery_builder.gd, drift_scatter.gd, resource_spawner.gd,
            far_terrain_builder.gd（如需）, tests/test_terrain.gd
Depends:    L1, L2
Done when:  旋转在一处坐标转换完成；0/90/180/270° 截图各一张（树冠偏向、雪枕、背风深雪一致，罗盘风向正确，太阳不动）；
            旋转 0° 时所有现有测试与机器人结果不变；回执附 FPS
Do NOT:     改相机偏航（D8）；改太阳（D9）；改评分
Needs Godot: 是（截图需窗口）
```

---

## 0′. 最新进展（2026-11-01 晚，覆盖下方 §0 的顺序）

**已完成（scripted 打通三条路线，194 assertions 全绿；均为 written-unverified，待人工 F5）**：
T1.4 移动阻尼 · T1.6 探针 + 标记（D4 采纳默认）· T1.5 暴露度 + 风声 · T2.1–T2.11（除 PT02）· V2 画质档位 · V3 影子时钟提示 · V4 Blender 角色 · V5 边缘光 · V6 冰湖 · V8 脚印 · V9 相机入 Tuning · T3.1 树摆 / 降雪 · T3.7 报告 UI · T3.8 程序化音频 · T3.9 平衡（策略机器人）· 目标行 · 失温倒下 · 暂停菜单 · 头灯 · MVP #9 顶厚 / 通风选项 · 野外手册 [H] · 罗盘太阳 · 雪洞入夜小场景 · 最好记录。

**QA 工具**（改动后跑 `tools/ci.sh`，约 6 分钟；`--quick` 约 2 分钟）：`tests/run_all.gd`（453 断言）· `tools/input_smoke_test.gd`（真实输入 + 手柄 + 重开）· `tools/playtest_bot.gd`（平衡）· `tools/fuzz_test.gd`（随机输入，多种子）。已知：偶发引擎原生崩溃约 2%（见 todo.md），已用启动守卫从约 8% 降下来。

**夜雪堵通风**：入睡时降雪 ≥ 0.5 且只有一根通风管、没插木棍 → 空气分封顶 55（COLD 级，不致命）；完工后目标行提示插木棍（1 木）。

**平衡基线**（`godot --path . -s res://tools/playtest_bot.gd -- --s=<策略>`，2026-11-01 R1 后）：深雪高床洞 + 树根盘背风处生火烘干 + 通风木棍（deep_stick）/ 两根通风管（twovent）= SAFE；good / deep / quick（降雪堵通风）= COLD（最弱 Air）；雪沟（烘干）/ 倒棚 = COLD；入口迎风 / 开工太晚 / 露天 = DANGEROUS。挖雪庇护所后不烘干就睡 = 湿衣，Heat −35%。改 Tuning 后重跑。

**现在做什么**

| 顺序 | 任务 | 执行者 | 说明 |
| :--- | :--- | :--- | :--- |
| 1 | **F5 试玩一整局**（V1 + T0.3）并合并分支 | 你 | 按 README 的按键说明；记录卡住 / 不明白的地方 |
| 2 | PT01 + PT02 合并试玩（3 人，各一局） | 你 + 测试者 | 闸门：能完整打完、能说出风向与"为什么是这个结果"、愿意再玩 |
| 3 | 按试玩结果只调 Tuning 与文案（不加系统） | Agent | M2 闸门规则 |
| 4 | M3：已无 Agent 可独立完成的剩余项（天气多样性已做：晴 / 阴 / 暴风雪将至，测试用 `-- --weather=<kind>`） | — | — |
| 5 | T4.5 标题画面打磨；T4.4 世界内雪洞内饰；导出构建（需下载导出模板，需你授权） | Agent + 你 | M4 |

---

## 0. 现在做什么（2026-11-01）

```mermaid
flowchart TD
    V1["V1 人工 F5 验证 + 合并 claude/visual-pass-1（你）"]
    V2["V2 画质档位"]
    V3["V3 影子时钟教学文案"]
    V4["V4 Blender 角色 + 动画"]
    V9["V9 相机参数入 Tuning"]
    T14["T1.4 移动阻尼"]
    T16["T1.6 探针手感 + 地面标记（改读 SnowField）"]
    T15["T1.5 避风传感器 + 风声"]
    T18["T1.8 PT01 试玩（人工）"]
    G1{"M1 闸门：读出风向和时间"}
    M2["M2：T2.1 交互框架 → T2.2 背包 → T2.4–T2.8 建造 / 过夜循环"]
    V1 --> V2 & V3 & T14
    V1 --> V4
    T14 --> T16
    V3 --> V9
    V3 --> T18
    V9 --> T18
    T15 --> T18
    T16 --> T18
    T18 --> G1 --> M2
```

| 顺序 | 任务 | 执行者 | 可并行 | 说明 |
| :--- | :--- | :--- | :--- | :--- |
| 1 | **V1** F5 验证 + 合并分支 | 你（Agent 可协助推送 / 开 PR） | — | 视觉三轮都是 written-unverified，必须先过人工 |
| 2 | V2 ‖ V3 ‖ T1.4，V9 排在 V3 之后 | godot-dev ×3 | ⚠️ V3 与 V9 都改 `tuning.gd` → 串行；V2 独占 `project.godot` | |
| 3 | T1.6（在 T1.4 之后，同改 `player_controller.gd`）‖ T1.5 | godot-dev | ⚠️ T1.6 与 T1.4 串行 | |
| 3 | V4 角色 | Blender + godot-dev | ✅ 独占 `player.tscn` / `hiker_visual.gd` | 用户已授权使用 Blender |
| 4 | 主控合并 + verifier 截图 + FPS | 主控 → verifier | ❌ | 截图：`snapshots/visual_pass4_*.png`，附 FPS |
| 5 | T1.8 PT01 | 你 + 3 人 | — | 闸门第②问含"能否说出大致时间" |
| 之后 | M2（T2.1 起） | — | — | 过 M1 闸门后再细化任务卡 |

**暂缓**：V5–V8（可读性、冰湖、AtmosphereState、脚印）在 M2 循环跑通前只在空档插做。

### 本阶段任务卡

```text
Task:       V2 画质档位
Read first: PRODUCTION_PLAN.md D11 / §4.V, ARCHITECTURE_GODOT.md §3.6
Files:      scripts/systems/graphics_settings.gd (new), project.godot, scripts/world/atmosphere_setup.gd, scripts/world/far_terrain_builder.gd
Depends:    V1
Done when:  低 / 中 / 高 三档（渲染缩放、SSAO、DOF、泛光、阴影距离、远景林密度）；F 键或设置菜单切换并持久化；
            回执附三档在本机 1080p 的 FPS（用 RenderingServer 测 GPU ms），"低"档 ≥ 30 fps
Do NOT:     删除视觉特性；改相机构图
Needs Godot: 是
```

```text
Task:       V3 影子时钟教学
Read first: PRODUCTION_PLAN.md §2 第 5 条 / D9, VISUAL_LANGUAGE.md §2.2, scripts/systems/sun_model.gd
Files:      scripts/ui/tips.gd (new), scripts/ui/hud_controller.gd, scripts/systems/night_simulator.gd（仅归因文案）,
            scripts/resources/tuning.gd, resources/tuning.tres（新增 Tips 组）, tests/test_tips.gd (new)
Depends:    V1
Done when:  环境卡提示行按太阳高度 / 剩余日照切换 ≥ 3 句（例："Shadows are lengthening — about 1 h of light left."）；
            文案阈值来自 Tuning（[GAME]）；报告"开工太晚"归因提到影长；tests 覆盖阈值选择
Do NOT:     加新 UI 面板；在画面上画影子刻度
Needs Godot: 逻辑测试不需要；截图需要
```

```text
Task:       V4 角色（Blender）
Read first: ARCHITECTURE_GODOT.md §4.1（char_survivor 规格）, VISUAL_LANGUAGE.md §2.3, snapshots/snapshot_00_visual_north_star.png
Files:      assets/models/char_survivor.glb (new), assets/source/char_survivor.blend (new), scenes/player/player.tscn, scripts/player/hiker_visual.gd
Depends:    V1
Done when:  约 2k 三角面；红背包 + 黄防潮垫 + 黑白刻度探针；idle / walk / probe / dig 4 段动画，walk 与 move_speed 匹配；
            默认机位截图里角色轮廓可读；导入零警告
Do NOT:     改碰撞体尺寸；改 player_controller 移动逻辑
Needs Godot: 是（+ Blender）
```

```text
Task:       V9 相机参数定稿入 Tuning（替代 T1.3）
Read first: VISUAL_LANGUAGE.md §1, scripts/camera/isometric_camera_rig.gd
Files:      scripts/resources/tuning.gd, resources/tuning.tres, scripts/camera/isometric_camera_rig.gd
Depends:    V1, V3（同改 tuning.gd）
Done when:  fov / lens_shift / distance / player_screen_y / zoom 范围 / 偏航 迁入 Tuning `Camera` 组（[TUNE]）；
            开发热键 F6/F7 循环 2–3 组候选并在截图中对比；选定值入档
Do NOT:     改投影方案；改正交备用模式默认值
Needs Godot: 是
```

T1.4 / T1.5 / T1.6 / T1.8 任务卡见下方 §4 Wave 2（原文仍有效；T1.6 的探针改读 `SnowField`）。

---

## 1. 现实基线（2026-11-01）

| 事实 | 影响 |
| :--- | :--- |
| Godot 4.3 stable 已安装（`/home/bobbik/.local/bin/godot`），Vulkan Forward+ 可实机截图 | 代码任务可以真正验证；但"人工 F5 试玩"仍未做 → 状态上限多为 written-unverified |
| 6 套 headless 测试 164 assertions 全绿（night_sim / terrain / snow_field / warmth / shelter_builder / sun_model） | 新逻辑继续走测试先行 |
| 视觉三轮在分支 `claude/visual-pass-1`，**未合并 master、未推送** | V1 |
| 默认相机已改为移轴透视（D8），太阳走真实日轨（D9） | 文档已同步；T1.3 → V9；T3.3 作废 |
| 探针仍读碰撞体 meta `snow_depth`，不是深度场 | T1.6 |
| 本机 UHD 620 @1080p 约 13 FPS | V2 / D11 |
| 交互、背包、建造按键、过夜报告 UI 都未接 | M2 主体工作 |
| D4 / D6 / D7 / D10 / D11 待你拍板 | 不阻塞 V / M1 |

> 以下 §2–§6 是 2026-10-05 制定的 M0 / M1 施工合同，保留作历史与 M1 剩余任务卡来源；与 §0 冲突时以 §0 为准。

---

## 2. 任务依赖图（2026-10-05 版，历史）

```mermaid
flowchart TD
    subgraph W0["Wave 0 · 现在即可（无需 Godot，产出 written-unverified）"]
        T02["T0.2 修相机"]
        T05["T0.5 Tuning 唯一调参源"]
        T06["T0.6 NightSim 移植 + headless 测试"]
        T03p["T0.3-prep 测试/截图工具"]
        T05 --> T06
    end
    subgraph H["人工"]
        T01["T0.1 安装 Godot 4.3+"]
        T04["T0.4 拍板 D4/D6/D7"]
        T07["T0.7 Web 原型试玩"]
    end
    subgraph W1["Wave 1 · 验证（需 Godot）"]
        V0["verifier: 导入 + 测试 + 截图"]
        T03["T0.3 F5 冒烟测试"]
        G0{"M0 闸门"}
    end
    T01 --> V0
    T02 --> V0
    T06 --> V0
    T03p --> V0
    V0 --> T03 --> G0
    T04 --> G0
    subgraph W2["Wave 2 · M1 Blockout（需 Godot）"]
        T11a["T1.1a 高度函数"]
        T11b["T1.1b 地形网格+碰撞"]
        T12["T1.2 SnowField 雪深场"]
        T13["T1.3 相机调参热键"]
        T14["T1.4 移动阻尼"]
        T15["T1.5 最小风粒子"]
        T16["T1.6 探针手感+标记"]
        T17["T1.7 三种灰模树"]
        INT["主控: 接入 main.tscn"]
        T18["T1.8 试玩 PT01（人工）"]
        G1{"M1 闸门"}
        T11a --> T11b
        T11a --> T12
        T12 --> T14
        T12 --> T16
        T11b --> T17
        T11b --> INT
        T13 --> INT
        T14 --> INT
        T15 --> INT
        T16 --> INT
        T17 --> INT
        INT --> T18 --> G1
    end
    G0 --> T11a
    G0 --> T13
    G0 --> T15
```

**提前量上限**：Godot 未就绪时，只允许写 Wave 0 和 M1 中的**纯逻辑**（T1.1a、T1.2 的 `.gd` + 测试），不写任何新 `.tscn`。未验证代码堆得越多，第一次打开工程时排错越难。

---

## 3. 派发顺序与并行规则

| 波次 | 任务 | 执行者 | 可并行 | 前置 |
| :--- | :--- | :--- | :--- | :--- |
| 0 | T0.2 | godot-dev | ✅ 与 T0.5、T0.3-prep 并行（文件不相交） | — |
| 0 | T0.5 → T0.6 | godot-dev（同一个，串行） | ❌ T0.6 依赖 `tuning.gd` | — |
| 0 | T0.3-prep | godot-dev | ✅ | — |
| 0 | 回执审核 | 主控 | — | 以上 |
| 人工 | T0.1 / T0.4 / T0.7 | 你 | ✅ | — |
| 1 | 导入、语法检查、跑测试、截图 | verifier | ❌ 串行 | T0.1 + Wave 0 |
| 1 | T0.3 冒烟测试 | verifier + 你看截图 | — | 上一步 |
| 2a | T1.1a | godot-dev | — | M0 闸门 |
| 2b | T1.1b ‖ T1.2 ‖ T1.3 ‖ T1.5 | 最多 3 个 godot-dev | ✅ 文件不相交 | T1.1a（T1.3、T1.5 只需 M0） |
| 2c | T1.4 ‖ T1.6 ‖ T1.7 | godot-dev | ⚠️ T1.4 与 T1.6 都改 `player_controller.gd` → **串行** | T1.2 / T1.1b |
| 2d | 接入 `main.tscn` + 整体截图 | 主控 → verifier | ❌ | 2b–2c |
| 2e | T1.8 PT01 | 你 + 3 名测试者 | — | 2d |

**并行判据**：两张任务卡的 `Files` 无交集才可并行；`scenes/main.tscn`、`project.godot`（输入映射）只由主控修改。

---

## 4. 任务卡

> 格式固定。subagent 只能写 `Files` 列出的文件；需要改别的文件时在回执 `Deviations` 中说明，由主控决定。

### Wave 0

```text
Task:       T0.2 修相机
Read first: AGENTS.md §4.1, VISUAL_LANGUAGE.md 相机章节, scripts/camera/isometric_camera_rig.gd
Files:      scenes/camera/camera_rig.tscn, scripts/camera/isometric_camera_rig.gd
Depends:    —
Done when:  Camera3D 在 rig 内本地 +Z 偏移 40 m（偏移量与 size 改为 rig 脚本 @export，后续由 T0.5 接入 tuning）；
            near/far 保证 [0.05, 200+] 覆盖角色与 100 m 地图；rig 偏航 45°、俯仰 35.264° 保持不变；
            用三角函数手算说明角色位于画面中心（写进回执）
Do NOT:     改投影方式 / 加热键（属 T1.3）/ 改 main.tscn
Needs Godot: 验证需要；编写不需要 → 状态上限 written-unverified
```

```text
Task:       T0.5 唯一调参源
Read first: AGENTS.md §3.2–3.3, references/20260919_fable5_mvp/src/game/tune.ts, scripts/resources/wind_data.gd,
            CORE_GAMEPLAY.md（参数标签）, research/SNOW_SHELTER_RESEARCH.md
Files:      scripts/resources/tuning.gd (new, class_name Tuning extends Resource), resources/tuning.tres (new)
Depends:    —
Done when:  tune.ts 中与 MVP 相关的参数全部迁为 @export 并按组 (@export_group) 分类；
            每个字段注释带 [REAL]/[GAME]/[TUNE]；雪深门槛按 D5（0.3 / 0.9 / 1.0 / 1.5 / 2.0 m，顶厚 0.3 / 0.45 m）；
            风速单位统一 km/h；回执附"tune.ts 字段 → tuning.gd 字段"对照表及被丢弃字段与理由
Do NOT:     改其他脚本去引用它（T0.6 和后续任务负责接入）；照搬 Web 原型 0.72 / 0.95 m 门槛或篝火整夜加温
Needs Godot: 验证需要 → written-unverified
```

```text
Task:       T0.6 NightSimulator 移植 + 测试
Read first: CORE_GAMEPLAY.md §5–§6（6 维与倒棚表）, PRODUCTION_PLAN.md D2/D3/D5,
            references/20260919_fable5_mvp/src/game/nightSim.ts, scripts/systems/night_simulator.gd, scripts/resources/tuning.gd
Files:      scripts/systems/night_simulator.gd, tests/run_all.gd (new), tests/test_night_sim.gd (new)
Depends:    T0.5
Done when:  所有阈值/权重从 Tuning 读取（evaluate 接收 Tuning 参数或注入）；
            4 种预设 + None：RaisedCave / BasicCave / SnowTrench（含砌墙变体）/ LeanTo（反射火 + 备柴量 → 熄火时刻）；
            雪庇护所不接受"洞内火"输入，睡前篝火只修正入夜状态；
            输出 {scores: 6 项, notes: 每项一句归因, outcome: SAFE/COLD/DANGEROUS}；
            测试覆盖 ≥ 7 例：完美高床洞 / 无通风 / 入口迎风 / 无垫层 / 未完工 / 倒棚备柴足 / 倒棚备柴不足；
            run_all.gd 失败时 quit(1)
Do NOT:     做真实热力学；新增第 5 种预设；改 UI
Needs Godot: 跑测试需要 → written-unverified
```

```text
Task:       T0.3-prep 测试与截图工具
Read first: AGENTS.md §4「Godot 命令」
Files:      tools/capture_snapshot.gd (new)
Depends:    —
Done when:  extends SceneTree；加载 res://scenes/main.tscn，等待若干帧后保存
            get_root().get_viewport().get_texture().get_image() 到 --out 参数指定路径并退出；
            无 --out 时默认 snapshots/capture_<时间>.png
Do NOT:     依赖编辑器插件；在 headless 模式下声称能截图
Needs Godot: 验证需要 → written-unverified
```

### Wave 1（Godot 安装后）

```text
Task:       M0 验证（verifier）
Read first: AGENTS.md §4–§5, 本文件 §4 Wave 0 全部回执
Files:      AGENTS.md「Godot 命令」节（校准实际可用命令）, 回执
Steps:      1) godot --version 写进 README  2) --import，记录全部错误  3) --check-only 每个 .gd
            4) run_all.gd  5) capture_snapshot 截一张默认画面
Done when:  导入零错误；测试全绿；截图中角色居中、无裁切（主控 view 截图确认）
On failure: 回执列出错误原文与定位，不自行大改；单个文件的小修（≤ 10 行）可直接做并注明
```

```text
Task:       T0.3 F5 冒烟测试
Files:      回执；必要时 scenes/world/blockout_terrain.tscn
Done when:  WASD 移动方向与屏幕方向一致；探针坡上 ≈2.15 m、平地 ≈0.65 m；Output 零错误
Needs:      交互部分由你实际按 F5 确认（Agent 无法操作窗口），verifier 负责截图与日志
```

### Wave 2（M1，通过 M0 闸门后才派发）

| Task | Files（可写范围） | Done when（摘要，完整见 PRODUCTION_PLAN §4 M1） |
| :--- | :--- | :--- |
| T1.1a 高度函数 | `scripts/world/terrain_height.gd`, `tests/test_terrain.gd` | 纯函数 `height_at(x,z)`；布局：西迎风坡→脊线→东背风坡→平台→沟谷；测试断言脊线最高、东坡比西坡缓 |
| T1.1b 地形网格 | `scripts/world/terrain_builder.gd`, `scenes/world/terrain.tscn` | 由 T1.1a 生成 `ArrayMesh` + `HeightMapShape3D`；100 m 可走遍 |
| T1.2 雪深场 | `scripts/world/snow_field.gd`, `tests/test_snow_field.gd` | `snow_at/slope_at/lee_factor`；同一斜坡读数连续；背风区读数落在 D5 雪洞区间；分布满足"深雪处少木材" |
| T1.3 相机热键 | `isometric_camera_rig.gd`, `resources/tuning.tres` | size 14/18/24、pitch 35/38/42 切换；你选定后写入 tuning |
| T1.4 移动阻尼 | `player_controller.gd` | 上坡、深雪减速，系数来自 tuning |
| T1.5 最小风与避风感官 | `scenes/world/wind_particles.tscn`, `scripts/player/wind_exposure_sensor.gd`, `shaders/snow_terrain.gdshader` | 静帧可读风向；躲在树根/岩石背风侧风声低通滤波变闷、停止寒颤；雪面呈现冷暖色彩对比 |
| T1.6 探针手感 | `player.tscn`, `player_controller.gd`, `scripts/world/probe_marker.gd` | 按住 ≈0.85 s；查询 `SnowField`；地面持久标记 |
| T1.7 灰模树与树根掩体 | `scenes/world/tree_{spruce,standing_dead,fallen}.tscn` | 灰度截图可区分；翻倒树根（Root Ball）带避风碰撞体 |

---

## 5. 闸门、停止条件与回滚

| 闸门 | 通过条件 | 证据 |
| :--- | :--- | :--- |
| **M0** | Godot 导入零错误；`run_all.gd` 全绿；默认画面截图角色居中；D4/D6/D7 已拍板 | 测试输出、`snapshots/` 截图、PRODUCTION_PLAN §3 更新 |
| **M1** | PT01：≥ 2/3 测试者 30 秒内说出风向；首针落背风区；无人抱怨移动 | `snapshots/snapshot_01_blockout.png`、`playtests/PT01.md`、tag `m1-blockout` |

**停止条件**（subagent 立即停下并回报）：需要改 `Files` 以外的文件超过 10 行；需要新增资源类型、预设或系统；发现设计文档之间矛盾；同一错误修两次仍失败。
**回滚**：每个任务单独提交；验证失败时 `git revert` 该提交，不在失败基础上叠加修补。
**M1 没过**：只改相机、风、地形，不进 M2（PRODUCTION_PLAN §4）。

---

## 6. 下一次更新本文件的时机

- Wave 0 回执审完 → 更新 §1 基线；
- M0 闸门通过 → 删除 Wave 0/1 卡片，Wave 2 展开为完整任务卡；
- M1 闸门通过 → 本文件切换到 M2，并按 PT01 结论调整任务。

## 0⁸. D17 帐篷套装（2026-11-12 用户同意 1/2/3）

- 用户确认：帐篷局禁止建雪洞；支起帐篷后可带柴；帐篷局可过夜并解锁关卡。
- 已实现：`LevelState.tent_kit`、简报 `[T]` / 触屏 Tent、背帐篷 max_wood=0 / 速度 ×0.72、第 2 阶后恢复；`Tent` 预制体 5 阶（草甸 / 支帐篷 / 火盆烟囱 / 睡袋 / 压边）、`ShelterSite._tent_visual`、火盆用 `Campfire`、帐篷内 `SitePile`；`NightSimulator` Tent 分支、报告文案、`tests/test_tent.gd`。
- 待真人试玩：真机触屏手感、帐篷外观在密林中的可读性、火盆热量与柴耗。
