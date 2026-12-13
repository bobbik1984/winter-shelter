# 隔脊 · 一晚与两处营址

在林边挖一条雪沟，还是走到坡脚挖高床洞？天黑前省下的时间，可以多带一捆草、多备几根柴，或在门外把湿衣服烘干。次晨再试一次，看看哪件事最值得做。

[雪林与营地视觉版的 18 组对照与复现方法](../playtests/ridge/visual.md)涵盖两处营址从选址到黎明的画面。下图保留最初版本的探雪界面。

![走过两面旗后留下的探雪读数](../playtests/ridge/scout_both.png)

## 开始试玩

优先交付 Android ARM64 APK。[下载页](https://test.bobbik.org/winter/download/)选择《隔脊》，核对页面版本。包名为 `org.bobbik.wintershelter.ridge`，可与原版 0.9.4 共存。升级时沿用正式签名并递增 versionCode。只记录局数与各营址最佳最低保暖值，中途退出无法续局。

桌面窗口用于开发、截图和回归。除非明确需要 Windows 试玩，日常迭代不生成便携包。已有 Windows 包可完整解压后双击 `Play.cmd` 启动。

1. 点地面行走，横拖环绕，滚轮缩放。触屏可在左下角滑动控制方向。键盘支持 WASD 移动、Q/E 环绕、空格执行主动作、P 探雪、F 生火、Esc 返回或暂停。
2. 点林边和坡脚，靠近探雪才会插旗。右上角显示身边挡风率，旗上显示营址挡风率。先看两处，再回任一处预览。可转动入口或退出预览，确认后本局固定营址。风箭头随视角变，世界里的风从西边来。
3. 缺一点柴就捡落枝，想多备些就劈倒木或伐枯树。倒下的树可继续劈，但也可能失去挡风。草穗做床，白桦取皮。背包满就回营地卸料。按五道工序依次施工，缺料时能去取，已完成的部分会保留。背包和营地是两份库存。
4. 选址后就能在工地生火。入夜可继续施工、守火或返回完工的铺位休息。观察左上角的体感、衣湿、体力和铺位温度。站着看菜单时不推进游戏时间。冷时点「烤火」，衣湿时点「烘衣」，有材料时可加铺或挡风。铺位升温后，身体仍可能因为薄垫和湿衣持续失热。睡前检查可看预测，点「入睡」开始快进。睡眠时可以主动点「起身照料」回到营地取柴、添柴和加铺。回到门口查看铺位，再次点「入睡」。

5. 不睡也能守火到天亮，代价是柴和体力。如果有过入睡，次日可在晨报展开整夜记录。选「同图再试」保留上局对比，地图、风雪和物资回到初态。先试试只改床垫，观察第一次冷醒时刻。

## 从源码运行

从仓库根目录执行。需要 Python 3 和 Godot，本次在 Windows x64、Godot 4.7.2 stable、Compatibility 下验证。用单独的空目录作为输出，避免将两套工程放在同一资源树中。

```powershell
$game = Join-Path $env:TEMP 'shelter-ridge/game'
python -X utf8 rebuild/prepare.py $game
godot --headless --path $game --import
godot --path $game
```

[组装脚本](prepare.py)会复制候选源码和所需的旧版美术、角色表现、音频与字体。编辑仓库内的源文件后重新执行组装和导入。切换版本时用新的空目录，脚本不会删除已有文件。仓库根目录的 `project.godot` 仍启动旧游戏。

```powershell
godot --headless --path $game -s res://tests/run_all.gd
godot --path $game --resolution 844x390 -s res://tests/touch.gd
```

第二条需要可渲染的窗口，截图写到组装目录的上一级。测试存档是 `user://ridge-test.cfg`，试玩使用 `user://ridge.cfg`，Windows 下位于 `%APPDATA%/WinterShelterRidgePlaytest`。旧版记录保持独立。

[实测记录和截图](../playtests/ridge/README.md) · [设计与试玩观察卡](../雪中庇护所_完整游戏策划案.md) · [工程边界](../ARCHITECTURE_GODOT.md)
