# 甩手掌柜

**M3 当铺夜行 · 0.4.0-dev · Windows x64 · Godot 4.8 标准版 · GDScript**

标题首项「进入当铺」。点击兵器架切换抽取算盘或白板算盘，点击右侧选择普通或轻松。按 E 开门。挑门走过七站，清完整间房才升级、选词条。通关或倒下后可寄存一条通用词条，回当铺准备下局。M3 和五波原型的进度分别保存。

[M3 游玩说明](docs/M3-PLAY.txt) · [流程、存档和验证](docs/M3.md) · [场景入口](m3/Run.tscn)

## M2 五波原型

![第五波中的算珠、引路幡与近战敌人](docs/m2-fight.png)

从「五波开铺」开始，免费抽一把算盘。**默认全程手动射击。** 开局或选赏时装入「自作主张」后，松开左键会自动攻击，优先远程敌人。按住左键可以接管，换下词条就恢复手动。

五波原型用每波升级和选赏测试成长流程。M3 已按房间结算。

选「财可通神」向两翼扇射，或选「生死账簿」追击同一目标。最多装备六条词条，试着点亮万家灯火、金钟罩或生生不息。第三次清场后还可典当双腿或阳寿，也可拒签。练习入口保留「三波实战」和「木桩练习」。

## 如何运行

1. 用 [Godot 4.8 标准版](https://godotengine.org/download/archive/4.8-stable/) 导入仓库根目录的 `project.godot`，等待资源完成导入。无需安装插件或 .NET。
2. 按 **F5** 进入标题。直接测试 M2 时打开 `m2/Night.tscn` 按 **F6**。若使用已解压的 Windows 试玩包，直接双击 `ShuaiShouZhangGui.exe`。
3. 使用 Windows 默认中文字体，建议从 1280 × 720 或 1920 × 1080 开始。设置保存在 `user://settings.cfg`，首次打开音量为 70%，使用窗口模式。

| 操作 | 效果 |
| --- | --- |
| WASD | 八向移动，斜向等速 |
| 鼠标移动、按住左键 | 瞄准连发，初始间隔 0.5 秒。仅装备「自作主张」时松开可自动开火 |
| 右键 | 提前召回在场主珠 |
| 空格 | 沿移动方向闪避 96 像素，无方向时朝瞄准方向闪避 |
| R | 五波模式重试当前波，三波模式从头重开，练习模式重置木桩 |
| Esc 或「暂停」 | 暂停、继续、重开、设置或返回标题 |

本版优先键鼠。保留既有手柄输入框架，适配延后。设置里可切换精简打击特效。

未完成的五波进度保存在 `user://m2-night.cfg`。回到标题后选「继续五波」，选择页面保留原有候选，战斗从本波起点恢复。五波当票只在同一次程序运行内结转。M3 使用独立的 `user://m3/` 跨局存档。

![清场后的两种进化](docs/m2-evolve.png)

## 复现检查

在项目根目录运行 PowerShell。把命令中的路径换成 Godot 4.8 控制台程序的位置。使用默认的相邻 `Godot_4.8` 目录时可以省略 `-Godot` 参数。

```powershell
.\tests\run_checks.ps1 -Godot 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
.\tests\run_checks.ps1 -Graphics -StressAudit -Export
```

第一条命令执行 146 项旧版功能检查、396 项 M2 检查、150 项 M3 检查及独立进程设置验证。第二条附加图形回归、弹幕伤害审计和 Windows 导出。导出需要同版 Windows x64 模板。截图写入 `reports/`，游戏、说明和引擎许可写入 `build/`。分发时请保留 `GODOT-NOTICES.txt`。

[M2 游玩说明](docs/M2-PLAY.txt) · [开发与测试记录](docs/M2.md) · [性能报告](docs/M2-PERFORMANCE.md)

[M1 开发记录](docs/M1.md) · [M1 性能报告](docs/M1-PERFORMANCE.md) · [A 组数据](docs/m1-a.csv) · [B、C 组数据](docs/m1-benchmark.csv)

[M0 开发记录](docs/DEVELOPMENT.md) · [M0 性能基线](docs/PERFORMANCE.md)
