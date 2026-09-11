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

完整清单写入 reverse/reports/inventory.json，Godot 使用的精简清单写入 godot/data/generated/reconstruction_manifest.json。

## 无界面验证 Godot

    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --editor --path .\godot --quit
    .\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path .\godot --quit-after 2

自动调试默认使用 --headless，不会弹出游戏或编辑器窗口。

## 已确认的原作结构

详见 reverse/reports/decompilation-summary.md 和设计文档 docs/superpowers/specs/2026-09-11-swf-godot-reconstruction-design.md。
