# 隔脊 · 一晚与四种庇护所

[GAME] **[1.4.1-ridge · Android 已发布](https://test.bobbik.org/winter/download/)**　[签名与回归](../playtests/ridge/fire-watch/apk-checks.txt) · [公网校验](../playtests/ridge/fire-watch/public.txt) · [查看桌面渲染对照](../playtests/ridge/night-valley/index.html) · [回放记录](../playtests/ridge/night-valley/checks.txt)。火弱时一次添一份柴，醒来看火可比较添柴与继续睡的冷醒预报。教学后自由进入森林会生成新地形。打开全谷图，点一处无名雪坡，检查路线再出发。入睡后横拖观察四周、竖拖调远近，点「看铺位」查看营地内部。想检验不同决策就选「同图再试」，想重新探路就选「换张地图」。

[GAME] [四种过夜实拍](../playtests/ridge/140/README.md)。睡前点「热量路径」或左上体感看身体得失热，金色指向身体，紫色从背下流失，蓝色提示风、湿衣和冷层。查看时暂停快进。雪沟可额外垒高雪床。比较抬床和加铺各自的冷醒预报，点一次执行一次，再决定下一步。高床洞门火只暖门外的人。遇到堵口要先疏通。

[GAME] 1.2.0 可以看树梢读风。树根固定，转风后树冠会慢慢回弹，坡后和岩堆背风处的树摆得更轻。全屏地图可点地名估算行程。施工时太阳和树影跟着时间移动，中途能加速、停工或续建。暂停菜单显示当前版本。

[GAME] 1.1.0 加入动态雪面。沿同一路线往返会踩出雪道，采集、伐木、营火都会留痕。雪沟和雪洞按探测结果下挖，洞口先开浅槽再挖到最终深度。降雪会逐渐掩埋旧迹。留守次夜沿用同一片雪面，同图重试重新开始。

**1.0.0 的第一关**会带你在林边住一晚。点金圈走到目标旁，跟着下方提示探雪、转入口、收集材料。睡前看看加铺能否推迟冷醒。晨报点「进入森林」开始独立挑战。开场可以跳过，练习中暂停也能直接进入森林。老存档从森林开始，刚开局时点暂停里的「练习第一关」即可重玩；自由森林开局未耗时前，也可在暂停菜单切换三类气象模板（暴风降雪夜 / 晴冷静夜 / 半夜转向风）或随机风向与种子，生还后可在晨报选择「留守次夜」承接旧营地与已伐枯树后果迎战次夜暴风雪。

走到背风处停下，点「修建」试摆。雪够深，可以就地挖雪沟，或在积雪坡上挖高床洞。雪浅时，找一棵合适的树搭单坡棚，或借横干搭倒木棚。天黑前省下的时间，可以多铺一层草、烘干湿衣服，或在木棚火堆外立一面反射墙。

[0.7.0 七局试玩与反射墙对照](../playtests/ridge/070/README.md)记录了各构型的完工时间、夜里醒来的原因和门火能维持多久。

[雪林与营地视觉版的 18 组对照与复现方法](../playtests/ridge/visual.md)涵盖两处营址从选址到黎明的画面。下图保留最初版本的探雪界面。

![走过两面旗后留下的探雪读数](../playtests/ridge/scout_both.png)

## 浅谷和深谷

[0.6.0 四次过夜和施工截图](../playtests/ridge/decisions/README.md)涵盖同图加铺对比、雪洞通风和西岭返营。

先在浅谷试住。左上角的水滴表示衣湿，闪电表示体力，点开能看随身手记。点右上折页打开[全屏地图](../playtests/ridge/wind-map/valley_open.png)，可在「看全谷」和「看林间」间切换。选地名比较出发和回程时间，点空白清除路线，点「出发」开始行走。蓝圈是你，尖头指向镜头朝向，金线是要走的路。回营同样会消耗时间，途中可以停下或手动改道。近处材料够用，想一次多带些柴，可以去西岭或西岬。西岬有倒木、白桦和草。带齐两份干柴和一份桦皮，停下点「野外生火」，再点「烤火」。临时火只暖身，门火能否照到铺位取决于开口。

生还后从晨报点「深入山谷」。深谷从南坡出发，先找白桦，留意背包空位。按「同图再试」会保留挑战难度。已解锁后，重新开局未耗时前也能在暂停页切换。

## 开始试玩

每次生成 Android ARM64 APK 后，按[项目交付规则](../AGENTS.md)更新并验证[下载页](https://test.bobbik.org/winter/download/)。在页面选择《隔脊》，版本与校验记录见[当前进度](../CURRENT_STAGE.md)。包名为 `org.bobbik.wintershelter.ridge`，可与原版 0.9.4 共存。升级时沿用正式签名并递增 versionCode。记录教学偏好、正式局数、深谷解锁与各构型最佳最低保暖值，中途退出无法续局。

桌面窗口用于开发、截图和回归。除非明确需要 Windows 试玩，日常迭代不生成便携包。已有 Windows 包可完整解压后双击 `Play.cmd` 启动。

1. 点地面行走，横拖环绕，竖拖或滚轮缩放。触屏可在左下角滑动控制方向。键盘支持 WASD 移动、Q/E 环绕、空格执行主动作、P 探雪、F 生火、Esc 返回或暂停。
2. 停步点「修建」。蓝图从脚下开始，点地或拖动选址，点「回到脚下」复位。左侧换构型，转动入口时相机不转。雪沟与高床洞先探雪，先看挖深和火位再确认。林边和坡脚只在地图上作为地标，找好背风处就能试摆。单坡棚移到树旁可省木料，倒木棚要移到完整横倒木上。两种木棚完工后可另立反射墙。强风中留意降温双箭头，返营前看地图的极冷提示。
3. 缺一点柴就捡落枝，想多备些就劈倒木或伐枯树。倒下的树可继续劈，但也可能失去挡风。草穗做床，白桦取皮。背包满就回营地卸料。点一次「施工」连续做五步，进度条会报预计完工或停工时间。可点「加速 ×2」缩短等待，点「停工」或按空格保留进度。缺料、日落或进入极冷时自动停工，可自行决定下一步。背包和营地是两份库存。
4. 选址后就能在工地生火。入夜可继续施工、守火或返回完工的铺位休息。观察左上角的体感、衣湿和体力。站着看菜单时不推进游戏时间。冷时点「烤火」，衣湿时点「烘衣」，有材料时可加铺或挡风。门火照得到身体时，薄垫和湿衣仍可能让人继续失热。睡前检查可比较现在入睡与花 14 分钟加铺后的冷醒预测，通风口堵塞仍会叫醒你，点「入睡」开始快进。睡眠时可以主动点「起身照料」回到营地取柴、添柴和加铺。回到门口查看铺位，再次点「入睡」。

5. 不睡也能守火到天亮，代价是柴和体力。如果有过入睡，次日可在晨报查看首次冷醒的原因，点「全程回顾」拖动查看从出发到结束的保暖和衣湿。点「事件记录」里的一项能回到对应的时刻。未入睡也能查看。选「同图再试」保留上局对比，地图、风雪和物资回到初态。先试试只改床垫，观察第一次冷醒时刻。

## 从源码运行

从仓库根目录执行。需要 Python 3 和 Godot，本次在 Windows x64、Godot 4.7.2 stable、Compatibility 下验证。用单独的空目录作为输出，避免将两套工程放在同一资源树中。

```powershell
$game = Join-Path $env:TEMP 'shelter-ridge/game'
python -X utf8 rebuild/prepare.py $game
godot --headless --path $game --import
godot --path $game
```

[组装脚本](prepare.py)会复制候选源码和所需的旧版美术、角色表现、音频与字体。编辑仓库内的源文件后重新执行组装和导入。Android 构建用 `python -X utf8 rebuild/prepare.py --android <仓库外目录>` 先组装图标和 ETC2/ASTC 设置，再配置 Android 导出预设和正式签名流程。切换版本时用新的空目录，脚本不会删除已有文件。仓库根目录的 `project.godot` 仍启动旧游戏。

```powershell
godot --headless --path $game -s res://tests/run_all.gd
godot --path $game --resolution 844x390 -s res://tests/lesson_touch.gd
godot --path $game --resolution 844x390 -s res://tests/touch.gd
godot --path $game --resolution 844x390 -s res://tests/free_camp.gd
godot --path $game --resolution 844x390 -s res://tests/work_clock.gd
godot --path $game --resolution 844x390 -s res://tests/wind_map.gd
godot --path $game --resolution 844x390 -s res://tests/overnight.gd
```

overnight.gd 用独立的 user://ridge-overnight.cfg 回放林边、坡脚、无名雪坡三条路线，另测随机换图和自由选路。除首条逻辑测试外，其余命令需在可渲染窗口中依次运行，截图写到组装目录的上一级。`work_clock.gd` 验证自动停工、续建和日轨连续性，使用 `user://ridge-sun-test.cfg`。`wind_map.gd` 验证两谷选路、树根位置、地形遮挡与转风回弹，使用 `user://ridge-wind-map-test.cfg`。对照 [1.2.0 本地检查](../playtests/ridge/120/windows.txt)及[签名包解包回归](../playtests/ridge/120/apk-checks.txt)。

教学、普通和自由选址测试分别使用 `user://ridge-lesson-test.cfg`、`user://ridge-test.cfg` 和 `user://ridge-siting-test.cfg`，试玩使用 `user://ridge.cfg`，Windows 下位于 `%APPDATA%/WinterShelterRidgePlaytest`。旧版记录保持独立。

[实测记录和截图](../playtests/ridge/README.md) · [设计与试玩观察卡](../雪中庇护所_完整游戏策划案.md) · [工程边界](../ARCHITECTURE_GODOT.md)
