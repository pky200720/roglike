# 甩手掌柜

**M1 三波实战 · Windows x64 · Godot 4.8 标准版 · GDScript**

![第三波实战中的飞符预警](docs/m1-mixed.png)

掌柜夜半开铺，拿一把算盘迎战三波敌人。橙色脚夫近身蓄力，紫色引路幡锁定后发射飞符。躲开红圈和直线，手动击破全部 12 名敌人。

想先熟悉射程，可选择「木桩练习」。四级自动攻击、词条和典当安排在后续阶段。

## 如何运行

1. 用 [Godot 4.8 标准版](https://godotengine.org/download/archive/4.8-stable/) 导入仓库根目录的 `project.godot`，等待资源完成导入。无需安装插件或 .NET。
2. 按 **F5**，选择「三波实战」或「木桩练习」。直接测试时打开 `rooms/Battle.tscn` 或 `dev/TestRoom.tscn` 按 **F6**。
3. 使用 Windows 默认中文字体，建议从 1280 × 720 或 1920 × 1080 开始。设置保存在 `user://settings.cfg`，首次打开音量为 70%，使用窗口模式。

| 操作 | 效果 |
| --- | --- |
| WASD | 八向移动，斜向等速 |
| 鼠标移动、按住左键 | 瞄准、每 0.5 秒发射一颗算珠 |
| 右键 | 提前召回所有在场算珠 |
| 空格 | 沿移动方向闪避 96 像素，无方向时朝瞄准方向闪避 |
| R | 从第一波重开，练习模式下重置木桩 |
| Esc 或「暂停」 | 暂停、继续、重开、设置或返回标题 |

手柄按 Xbox 布局标注。左摇杆移动，右摇杆瞄准并射击，B 闪避，RB 归珠，Y 重开，Start 暂停，A 确认。设置里可通过「打击特效」切换为精简显示。

![算珠命中的实机画面](docs/m1-hit.png)

## 复现检查

在项目根目录运行 PowerShell。把命令中的路径换成 Godot 4.8 控制台程序的位置。使用默认的相邻 `Godot_4.8` 目录时可以省略 `-Godot` 参数。

```powershell
.\tests\run_checks.ps1 -Godot 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
.\tests\run_checks.ps1 -Graphics -StressAudit -Export
```

第一条命令执行 55 项练习房与菜单检查、90 项 M1 战斗和输入检查，并用独立进程写入与重读配置。第二条附加图形回归、两组弹幕伤害与队列检查、Windows 导出。导出需要同版 Windows x64 模板。截图写入 `reports/`，可执行文件和引擎许可写入 `build/`。分发时需保留 `GODOT-NOTICES.txt`。

[M1 开发记录](docs/M1.md) · [M1 性能报告](docs/M1-PERFORMANCE.md) · [A 组数据](docs/m1-a.csv) · [B、C 组数据](docs/m1-benchmark.csv)

[M0 开发记录](docs/DEVELOPMENT.md) · [M0 性能基线](docs/PERFORMANCE.md)
