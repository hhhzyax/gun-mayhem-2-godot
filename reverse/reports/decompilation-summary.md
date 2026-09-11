# 反编译摘要

## 身份与格式

- 游戏：Gun Mayhem 2: More Mayhem（混乱大枪战 2 中文版）
- SWF：版本 9，未压缩 FWS
- ActionScript：AS1/2，没有 AS3 DoABC
- 舞台：900×600
- 帧率：35 FPS
- 顶层帧：10
- 源文件 SHA-256：2b81cea0cd08d34bdce51b2e63900118ec18f1e870cce86d479ff3a1046de3b3

## 导出结果

| 类别 | 数量 |
| --- | ---: |
| ActionScript 源码 | 786 |
| ActionScript P-code | 786 |
| 独立素材文件 | 1,590 |
| 根时间轴帧 | 10 |
| 影片剪辑动画帧 | 5,331 |
| XFL 文件 | 1,109 |

主要 SWF 标签包括 563 个 DefineSprite、62 个 DefineSound，以及 786 个递归动作脚本块。TypeScript 清单器已经逐项哈希，并验证高级脚本与 P-code 数量都和 SWF 动作块数量一致。

## 已识别系统

- 最多四名本地玩家或 AI
- 战役进度数组 16 项
- 挑战模式 7 项
- 自定义对战与队伍模式
- 玩家外观、武器和 perk 配置
- 86 个武器编号及多类枪声映射
- 箱子、强化道具、手雷、弹匣、弹壳和命中特效
- 本地保存、音效/音乐开关、画质和自定义按键
- 主菜单、挑战、战役、设置、自定义对战、制作人员、武器库、角色配置和战斗场景

## 反编译风险

FFDec 在少数大型脚本中报告 Invalid property index: PopItem。因此高级 ActionScript 仅用于提高可读性，出现异常表达式时必须回查对应 P-code。原始导出、P-code 与 XFL 均已保留，不能通过删除异常语句或填入猜测逻辑来掩盖迁移缺口。

已使用 FFDec 的 AS1/2 自动去混淆重新导出核心脚本：玩家脚本由 369,347 字节的伪控制流结果恢复为 44,542 字节的可读逻辑，并完整解析出连续的 86 个武器编号。原始导出仍保留作交叉验证。

地图时间轴已经定位到 DefineSprite 1940：第 1–21 帧对应 21 张可选地图，第 22 帧是随机选择项。TypeScript 管线仅复制前 21 帧并对数量进行硬校验。

## 权威产物

- reverse/raw/scripts-as：可读 ActionScript
- reverse/raw/scripts-pcode：语义兜底的低级指令
- reverse/raw/assets：图像、SVG、字体、文本与声音
- reverse/raw/sprites：563 个影片剪辑的 PNG 帧
- reverse/raw/xfl：库符号与时间轴 XML
- reverse/reports/inventory.json：全部导出文件的稳定 ID、字节数和 SHA-256
