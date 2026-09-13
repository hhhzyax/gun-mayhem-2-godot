# Gun Mayhem 2: More Mayhem 重构

这是从用户提供的 SWF 静态反编译并迁移到 Godot 4 的工作区。游戏运行逻辑使用 GDScript，TypeScript 负责反编译产物的整理、哈希和覆盖校验。

## 当前工具

- FFDec 26.2.1：tools/ffdec
- Eclipse Temurin JRE 21.0.12.1：tools/java
- Godot 4.7.2 stable：tools/godot
- PowerShell 7.6.5
- Node.js 24

这些大型工具和原始导出物不会纳入 Git。安装包及运行时都位于项目目录，不依赖系统级安装。

## 验证 TypeScript 管线

    npm --prefix .\pipeline install
    npm --prefix .\pipeline test
    npm --prefix .\pipeline run inventory
    npm --prefix .\pipeline run extract:gameplay
    npm --prefix .\pipeline run extract:content

完整清单写入 reverse/reports/inventory.json，Godot 使用的精简清单写入 godot/data/generated/reconstruction_manifest.json。
去混淆后的武器与物理参数写入 godot/data/generated/gameplay_config.json；提取器要求 86 个武器编号连续且核心字段完整。
战役、挑战、自定义模式、21 张地图的平台碰撞与武器箱掉落范围写入 godot/data/generated/content_config.json；提取器要求 16 个战役、7 个挑战和原菜单实际显示的 7 个模式入口完整。

当前 Godot 运行时已经支持 1–4 名战士、AI 队伍、16 关战役配置、允许关卡中的 P1/P2 本地合作、从 XFL 时间轴恢复的 7 个挑战目标波次，以及 ActionScript 中完整的 70 波生存敌人表。进入战役或挑战画面后用左右方向键选择，按 Enter 开始；自定义画面用左右选择模式、上下选择地图。数字键 9 启动双人快速对战。

普通 AI 每 40 帧重新比较敌人和场上拾取物的距离，并按原脚本优先追逐生命与喷气燃料，再主动接近并开启武器箱；生存僵尸和强化产生的克隆不会错误继承普通 AI 的拾取策略。

已接入原菜单显示的 7 种自定义规则：个人自由战、最后的组队战、生存、单挑/一击必杀、枪械游戏、反向枪械游戏和喷气背包战；可设置生命数、武器箱与强化开关。P2 射击/特殊键已按原版修正为 T/Y。

战斗运行时也已接入副手手雷、原版 13 种 perk 的核心效果、每 350 帧投放的随机武器箱，以及每 550 帧投放的生命、护盾、喷气燃料、克隆、加速和缩小强化。鸭子炸弹使用原版 80 帧引信、独立弹道和增强爆风；自身爆炸不消耗副手次数，会立即影响半径内角色并让使用者丢失一条命。重生会按原版恢复默认装备、副手与临时状态。战役关卡可分别控制箱子与强化道具是否启用。

隐身与护盾已经按原逻辑拆分：隐身在 200 帧内渐隐但不提供防御，护盾在 300 帧内阻挡子弹和去物质秒杀并把爆炸推力降到五分之一；重生保护也显示护盾。战役第 6 关隐形敌人中弹后会按原版显形 30 帧再重新消失。

六键战斗输入现已恢复向下穿过非底层平台、按下方向键开启武器箱、默认二段跳和 perk 三段跳；喷气背包拾取在普通模式也可使用，喷气战按原版逐帧消耗并自动恢复燃料。普通手雷按住蓄力、松键投出，力度范围与原作 1–14 帧值一致。

TypeScript 会从原版 `gunsound(wepnum)` 自动恢复 86 把武器的开火声音，并把 62 个有效 MP3 建成 Godot 资源索引；运行时已连接开火、命中、手雷投掷/爆炸、拾取、淘汰、菜单与循环背景音乐。

弹体按原版分为普通弹、7 发霰弹、9 号去物质秒杀弹和 55 号 Minigun 弹迹；专用贴图、速度、随机火力浮动和去物质枪直接扣命规则均由武器配置分派。

基础手枪使用各自 XFL 时间轴恢复的 50–76 帧换弹时长和弹匣重置值；编号 9 以上的拾取武器弹尽后按原模式丢弃并切回默认枪，枪械游戏则保留空枪直到击杀升级。无限弹药的 9999 哨兵值不会递减。

存档写入 Godot 的 `user://savegame.json`，记录音乐/音效开关、战役解锁进度、7 个挑战的最佳时间/星级、上次自定义对战参数，以及四名玩家的名称、颜色、27 件上衣、48 顶帽子、12 组眼睛、默认武器和 perk。玩家设置可编辑全部资料，武器库可浏览全部 86 把武器并装备给当前玩家；无头测试不会写入用户存档。

角色不再使用带姓名和枪械的整张播放器截图，而是按原 XFL 矩阵组合头、身体、双脚、手、上衣、帽子和眼睛图层；移动转向时身体与独立武器层会同步翻转。

双脚的 18/19 帧原始影片剪辑已完整导入，行走时按 35 FPS 时间轴循环，上升和下落时依据原脚本分别插值到 80° 与 -10° 姿态。

21 张地图不再共用临时平台：构建管线会把原 XFL 中每张地图的 5–14 个矩形平台从 twip 坐标无损转换为 Godot 碰撞体，并在切换地图时同步重建。

地图时间轴的 `duration` 会被展开后再解析 21 张正式地图（第 22 帧测试图会排除）；武器箱使用逐地图 `cratearea`，角色初生和每次重生使用逐地图 `spawnarea` 的随机 X，并从原版 Y=-500 落入场地。

## 无界面验证 Godot

    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --editor --path .\godot --quit
    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path .\godot --quit-after 2
    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path .\godot res://tests/smoke_test.tscn

自动调试默认使用 --headless，不会弹出游戏或编辑器窗口。

当前可在数字键 9 进入可玩竞技场。P1 使用方向键和 Z/X，P2 使用 WASD 和 T/Y。
竞技场按原作 35 FPS 物理节拍运行，武器数值来自去混淆后的 ActionScript。
默认对手由 AI 控制；Q/E 可轮换 21 张原作地图层，方括号可轮换全部 86 种武器。

所有主要画面都有右侧鼠标按钮导航；键盘数字键、方向键和 Enter 仍作为快捷操作保留。战役、挑战、自定义选择、选项切换和返回主菜单均不再依赖记忆快捷键。

普通与战役对局可按 Esc 或空格打开暂停菜单，战斗物理、弹体、掉落和计时会真正冻结；可用同一按键或“继续”恢复，也可退出并返回对应的战役/自定义页面。挑战模式按 Esc 会依照原版直接返回挑战页面。

战斗镜头会按所有存活角色的左右与上下边界计算中心，并以原脚本每帧八分之一的比例平滑跟随；镜头参与计算的坐标钳制范围以及角色跌出地图后的淘汰边界也已恢复为 ActionScript 中的原值。

自定义游戏可选择 1–4 名本地玩家及 2–4 名总参战角色，其余位置由 AI 补齐。P3/P4 键位从原 SWF 的 `controlarray` 自动提取：P3 为小键盘 `/、7、8、9、*、-`，P4 为小键盘 `5、1、2、3、0、.`。

## 已确认的原作结构

详见 reverse/reports/decompilation-summary.md 和设计文档 docs/superpowers/specs/2026-09-11-swf-godot-reconstruction-design.md。
