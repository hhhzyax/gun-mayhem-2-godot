# Gun Mayhem 2: More Mayhem 重构

这是从用户提供的 SWF 静态反编译并迁移到 Godot 4 的工作区。游戏运行逻辑使用 GDScript，TypeScript 负责反编译产物的整理、哈希和覆盖校验。

## 当前工具

- FFDec 26.2.1：tools/ffdec
- Eclipse Temurin JRE 21.0.12.1：tools/java
- Godot 4.7.2 stable：tools/godot
- PowerShell 7.6.5
- Node.js 24

原始 SWF 已随仓库提供；这些大型工具运行时、安装包和可重建的反编译导出物不会纳入 Git，需要按「本地环境与素材准备」在本机放置。安装包及运行时都位于项目目录，不依赖系统级安装。

## 本地环境与素材准备

克隆仓库后，除了已入库的源码与生成资源，还需要在本机补齐被 `.gitignore` 排除的第三方工具和反编译中间产物。

### 原始素材

- 游戏：Gun Mayhem 2: More Mayhem（混乱大枪战 2 中文版）；SWF v9、ActionScript 1/2、900×600、35 FPS
- 文件：`2b81cea0cd08d34bdce51b2e63900118ec18f1e870cce86d479ff3a1046de3b3.swf`（约 10 MB），位于仓库根目录，文件名即文件的 SHA-256
- 校验（输出应与文件名一致）：

    certutil -hashfile .\2b81cea0cd08d34bdce51b2e63900118ec18f1e870cce86d479ff3a1046de3b3.swf SHA256

### 第三方工具（不入库）

| 工具 | 版本 | 位置 | 获取方式 |
| --- | --- | --- | --- |
| FFDec | 26.2.1 | `tools/ffdec/` | JPEXS FFDec 官方 Releases 的 `ffdec_26.2.1.zip`，解压后应包含 `ffdec-cli.exe` |
| Eclipse Temurin JRE | 21.0.12.1+1 | `tools/java/` | Adoptium 的 `temurin-jre21-windows-x64.zip`，解压得到 `jdk-21.0.12.1+1-jre/` |
| Godot | 4.7.2-stable | `tools/godot/` | Godot 官方 Releases 的 `Godot_v4.7.2-stable_win64.exe.zip`，需同时保留 `Godot_v4.7.2-stable_win64.exe` 与 `Godot_v4.7.2-stable_win64_console.exe` |
| Node.js | 24.x | 系统安装 | nodejs.org |
| PowerShell | 7.6.5+ | 系统安装 | GitHub PowerShell Releases |

`tools/`、根目录下的 `*.zip` 以及 `Godot_4.7.2_SHA512-SUMS.txt` 都在 `.gitignore` 中，不会被提交。下载安装包后可用官方 SHA-512 校验和核对。

### 反编译中间产物（不入库，可重建）

`reverse/raw/` 约 900 MB，是 FFDec 从上述 SWF 导出的原始结果，TypeScript 管线直接读取它。全新克隆后需要先用 FFDec 重新导出一次：

| 目录 | 内容 |
| --- | --- |
| `reverse/raw/scripts-as/` | 786 份可读 ActionScript（含 AS1/2 自动去混淆结果） |
| `reverse/raw/scripts-pcode/` | 786 份 P-code，语义兜底与交叉验证 |
| `reverse/raw/assets/` | 图像、SVG、字体、文本与声音 |
| `reverse/raw/frames/` | 根时间轴 10 帧 |
| `reverse/raw/sprites/` | 563 个影片剪辑的 5331 张 PNG 帧 |
| `reverse/raw/xfl/` | 库符号与时间轴 XML，共 1109 个文件 |

FFDec 每次导出的命令行输出已保存在 `reverse/logs/` 的 `dump-*.txt` 与 `export-*.txt` 中，导出项与参数约定见这些日志和 `docs/superpowers/specs/2026-09-11-swf-godot-reconstruction-design.md`。导出完成后，`reverse/raw/` 的文件清单、字节数与哈希应与 `reverse/reports/inventory.json` 一致；`reverse/reports/decompilation-summary.md` 记录了 SWF 标签、脚本与素材数量的核对口径。

### 快速开始

    # 1. 安装管线依赖并自检（部分测试会读取 reverse/raw 与已入库生成物）
    npm --prefix .\pipeline install
    npm --prefix .\pipeline test

    # 2. 重新生成 Godot 使用的配置、UI 与地图资源（需要 reverse/raw）
    npm --prefix .\pipeline run extract

    # 3. 无头启动 Godot 验证工程
    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path .\godot --quit-after 2

## 验证 TypeScript 管线

    npm --prefix .\pipeline install
    npm --prefix .\pipeline test
    npm --prefix .\pipeline run inventory
    npm --prefix .\pipeline run extract:gameplay
    npm --prefix .\pipeline run extract:content
    npm --prefix .\pipeline run extract:ui
    npm --prefix .\pipeline run extract:maps

完整清单写入 reverse/reports/inventory.json，Godot 使用的精简清单写入 godot/data/generated/reconstruction_manifest.json。
去混淆后的武器与物理参数写入 godot/data/generated/gameplay_config.json；提取器要求 86 个武器编号连续且核心字段完整。
战役、挑战、自定义模式、21 张地图的平台碰撞与武器箱掉落范围写入 godot/data/generated/content_config.json；提取器要求 16 个战役、7 个挑战和原菜单实际显示的 7 个模式入口完整。
自定义模式的“模式选择→地图选择→人物建立”三页及战役的“16 关选择→任务详情”两页由 TypeScript 从原影片剪辑无损裁剪为 900×600 PNG，坐标、源文件哈希和输出哈希记录在 godot/data/generated/ui_assets.json。

当前 Godot 运行时已经支持 1–4 名战士、AI 队伍、16 关战役配置、允许关卡中的 P1/P2 本地合作、从 XFL 时间轴恢复的 7 个挑战目标波次，以及 ActionScript 中完整的 70 波生存敌人表。进入战役或挑战画面后用左右方向键选择，按 Enter 开始；自定义模式按原版依次经过模式、地图和四人资料页，鼠标点击原画按钮或用方向键与 Enter 均可操作。

普通 AI 每 40 帧重新比较敌人和场上拾取物的距离，并按原脚本优先追逐生命与喷气燃料，再主动接近并开启武器箱；生存僵尸和强化产生的克隆不会错误继承普通 AI 的拾取策略。

已接入原菜单显示的 7 种自定义规则：个人自由战、最后的组队战、生存、单挑/一击必杀、枪械游戏、反向枪械游戏和喷气背包战；可设置生命数、武器箱与强化开关。P2 射击/特殊键已按原版修正为 T/Y。

战斗运行时也已接入副手手雷、原版 13 种 perk 的核心效果、每 350 帧投放的随机武器箱，以及每 550 帧投放的生命、护盾、喷气燃料、克隆、加速和缩小强化。普通手雷与鸭子炸弹分别在原脚本的第 51/81 帧条件满足时引爆，并使用各自的重力；鸭子还保留逐帧向水平巡航速度缓动、落地只衰减垂直速度的独立弹道。自身爆炸不消耗副手次数，会立即影响半径内角色并让使用者丢失一条命。重生会按原版恢复默认装备、副手与临时状态。战役关卡可分别控制箱子与强化道具是否启用。

隐身与护盾已经按原逻辑拆分：隐身在 200 帧内渐隐但不提供防御；护盾在 300 帧内阻止去物质秒杀，将普通子弹与 Minigun 的水平推力分别降至 33% 与 30%，并把爆炸推力降到五分之一，但命中和击杀归属仍会记录；重生保护直接复用原版 `shieldtime`，挑战模式不会获得额外的隐藏无敌状态。战役第 6 关隐形敌人中弹后会按原版显形 30 帧再重新消失。

普通、霰弹和 Minigun 命中已恢复为原版纯水平击退，按 ActionScript 每帧速度换算为 `firepower × 35` 的 Godot 每秒速度；不会再附加重构早期臆造的向上冲量。去物质弹即使被护盾拦下也保留原版水平推力。

普通手雷、自爆和鸭子炸弹也恢复了原脚本的 200px 半径与距离衰减：以角色脚点上方 30px 计算取整距离，普通爆风水平/垂直分别除以 5/10，鸭子炸弹除以 4/8，护盾或抗爆 perk 再缩减到五分之一。鸭子炸弹按原版不覆盖既有击杀归属。

六键战斗输入现已恢复向下穿过非底层平台、按下方向键开启武器箱、默认二段跳和 perk 三段跳；第三跳会按原版根据当前上升速度选择追加 20% 冲量或重置为 55% 跳力。水平移动逐帧累加地面/空中加速度并始终乘 0.93 摩擦，加速强化使用原版 2 倍倍率；垂直速度限制为 ±30px/帧，重力只在低于 24px/帧时继续累加。喷气背包拾取在普通模式也可使用，喷气战按原版逐帧消耗并自动恢复燃料。普通手雷按住蓄力、松键投出，力度范围与原作 1–14 帧值一致。

TypeScript 会从原版 `gunsound(wepnum)` 自动恢复 86 把武器的开火声音，并把 62 个有效 MP3 建成 Godot 资源索引；运行时已连接开火、命中、手雷投掷/爆炸、拾取、淘汰、菜单与循环背景音乐。

弹体按原版分为普通弹、7 发霰弹、9 号去物质秒杀弹和 55 号 Minigun 弹迹；专用贴图、速度、随机火力浮动和去物质枪直接扣命规则均由武器配置分派。

霰弹现按原 `bullet2` 脚本使用 `-pelletCount/1.9 + i×2` 的七发角度、22–27px/帧随机弹速，并按火力在第 10 或 12 帧移除；不会再像普通子弹一样横跨整张地图。同一目标 40 帧受击连段内只有第一颗霰弹增加命中统计并播放命中音效。普通弹与去物质弹生成高度随机 ±3px，Minigun 为 ±7px。

直线弹的枪口按原版位于角色前方 23px：普通弹、霰弹与去物质弹高 38px，Minigun 高 25px，缩小状态统一乘 0.6。普通弹、去物质弹和 Minigun 不使用虚构的时间寿命，仅在横坐标离开原版 `-600..1500` 边界时清理。

缩小道具恢复为原版 400 帧阶段曲线：前段将枪口/效果倍率逐帧收敛到 0.6、角色视觉尺寸从正常值平滑收缩至 0.625 倍，中段锁定，最后 40 帧平滑恢复。战役第 11 关的敌方永久缩小沿用同一曲线，重生后也会继续生效。

基础手枪使用各自 XFL 时间轴恢复的 50–76 帧换弹时长和弹匣重置值；编号 9 以上的拾取武器弹尽后按原模式丢弃并切回默认枪，枪械游戏则保留空枪直到击杀升级。无限弹药的 9999 哨兵值不会递减。

装备武器后的首发等待也按原 `adjustrof()` 恢复：基础手枪和两种 Gun Game 等待 `rof + 10` 帧，普通拾取枪等待 2 帧；连续射击仍使用武器自身 `rof`。弹匣先应用 perk 7 的 33% 与生存模式翻倍，最后再应用 perk 11 或挑战重武器的 9999 无限弹药覆盖，避免破坏哨兵值。

存档写入 Godot 的 `user://savegame.json`，记录音乐/音效开关、战役解锁进度、7 个挑战的最佳时间/星级、上次自定义对战参数，以及四名玩家的名称、颜色、27 件上衣、48 顶帽子、12 组眼睛、默认武器和 perk。玩家设置可编辑全部资料，武器库可浏览全部 86 把武器并装备给当前玩家；无头测试不会写入用户存档。

角色不再使用带姓名和枪械的整张播放器截图，而是按原 XFL 矩阵组合头、身体、双脚、手、上衣、帽子和眼睛图层；移动转向时身体与独立武器层会同步翻转。

对战底部现使用原 `Symbol 1975` 玩家状态卡，姓名、生命、弹药和武器名由实时状态更新；普通对局不再显示开发阶段的文字调试 HUD。克隆强化道具生成角色时会延后到物理查询结束后，避免碰撞回调中直接修改物理世界。

双脚的 18/19 帧原始影片剪辑已完整导入，行走时按 35 FPS 时间轴循环，上升和下落时依据原脚本分别插值到 80° 与 -10° 姿态。

21 张地图不再共用临时平台：构建管线会把原 XFL 中每张地图的 5–14 个矩形平台从 twip 坐标无损转换为 Godot 碰撞体，并在切换地图时同步重建。

另外从 `Symbol 1642/1690/1835` 的各 21 帧提取三层完整场景，按原版 0.9/0.5/1.0 视差跟随镜头；第一张地图与原 `mapscene` 导出的像素平均误差为 1.78/255。旧的固定对战截图已停止使用，调试用 Q/E 和方括号换图换枪快捷键也已移除。

地图时间轴的 `duration` 会被展开后再解析 21 张正式地图（第 22 帧测试图会排除）；武器箱使用逐地图 `cratearea`，角色初生和每次重生使用逐地图 `spawnarea` 的随机 X，并从原版 Y=-500 落入场地。

## 无界面验证 Godot

    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --editor --path .\godot --quit
    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path .\godot --quit-after 2
    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path .\godot res://tests/smoke_test.tscn

自动调试默认使用 --headless，不会弹出游戏或编辑器窗口。

从主菜单点击原画中的“自定义模式”，完成模式、地图和人物建立三页后即可进入竞技场。P1 使用方向键和 Z/X，P2 使用 WASD 和 T/Y。
竞技场按原作 35 FPS 物理节拍运行，武器数值来自去混淆后的 ActionScript。
默认对手由 AI 控制。地图由对局设置或关卡决定，武器通过武器库装备或在战斗中拾取。

主菜单、自定义模式三页、战役双页、挑战、武器库、选项和制作人员页使用与原 SWF 对齐的鼠标热区，不再由开发者侧栏遮挡原画；方向键、Enter 和 Esc 作为等价键盘操作保留。武器库的五块原始分类板及 85 个可选武器编号由 XFL 矩阵恢复，“武器测试”会在无箱子、无强化的测试对局中装备所选武器，退出后返回武器库。选项页可设置三档画质、音乐和音效，并逐一重绑四名玩家的六个动作键；设置写入本地存档并立即作用于输入映射。分配按键时空格无效，Esc 可取消。

普通与战役对局可按 Esc 或空格打开暂停菜单，战斗物理、弹体、掉落和计时会真正冻结；可用同一按键或“继续”恢复，也可退出并返回对应的战役/自定义页面。挑战模式按 Esc 会依照原版直接返回挑战页面。

战斗镜头会按所有存活角色的左右与上下边界计算中心，并以原脚本每帧八分之一的比例平滑跟随；镜头参与计算的坐标钳制范围以及角色跌出地图后的淘汰边界也已恢复为 ActionScript 中的原值。

1–4 号角色离开镜头安全范围但尚未淘汰时，屏幕中央会按原 `player_arrow` 逻辑显示对应颜色的方向箭头和整数距离；箭头随镜头中心更新，在角色回到画面、彻底淘汰或对局结束时隐藏。

运行时现会记录原 `pgsdata` 中的击杀、死亡、开火、命中、武器箱、强化拾取和得分统计。普通对局恢复了持续 120 帧并渐入渐出的击杀条，可区分普通击杀、重生后 120 帧内的 `CHEAPSHOT'd`、爆炸击杀和携重武器坠落的 `GREEDYKILLED`；对应裸分依次为 100、200、500、300，Gun Game 升级不计分。自定义模式终局等待原版的 120 帧后显示四人统计表，最终得分按原版使用“裸分 × 四舍五入后的命中率”；生存与挑战按原版不显示击杀条。命中归属会在低速落稳或重生时清空，而不是使用重构时期的任意秒数超时。

自定义游戏可选择 1–4 名本地玩家及 2–4 名总参战角色，其余位置由 AI 补齐。P3/P4 键位从原 SWF 的 `controlarray` 自动提取：P3 为小键盘 `/、7、8、9、*、-`，P4 为小键盘 `5、1、2、3、0、.`。

## 已确认的原作结构

详见 reverse/reports/decompilation-summary.md 和设计文档 docs/superpowers/specs/2026-09-11-swf-godot-reconstruction-design.md。
