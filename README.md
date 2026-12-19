# 甩手掌柜

**M0 初试版 · Windows x64 · Godot 4.8 标准版 · GDScript**

![月下当铺标题画面](docs/menu.png)

掌柜夜半开铺，先拿一把算盘进院试武。用鼠标指向右边的圆靶，按住左键，看金色算珠击中木桩、变成青色，再回到掌柜手里。第五次命中后木桩消失，按 R 就能再练一次。

当前版本是一间练习房。敌群、闪避、四级自动攻击、词条和典当系统安排在后续阶段。

## 如何运行

1. 用 [Godot 4.8 标准版](https://godotengine.org/download/archive/4.8-stable/) 导入仓库根目录的 `project.godot`，等待资源完成导入。无需安装插件或 .NET。
2. 按 **F5**，选择「入院练习」。直接测试时打开 `dev/TestRoom.tscn` 按 **F6**。
3. 使用 Windows 默认中文字体，建议从 1280 × 720 或 1920 × 1080 开始。设置保存在 `user://settings.cfg`，首次打开音量为 70%，使用窗口模式。

| 操作 | 效果 |
| --- | --- |
| WASD | 八向移动，斜向等速 |
| 鼠标移动、按住左键 | 瞄准、每 0.5 秒发射一颗算珠 |
| 右键 | 提前召回所有在场算珠 |
| R 或「重置」 | 回到中央，清除旧弹，恢复木桩与计数 |
| Esc 或「暂停」 | 暂停、继续、重开、设置或返回标题 |

![第五次命中后的实机画面](docs/victory.png)

## 复现检查

在项目根目录运行 PowerShell。把命令中的路径换成 Godot 4.8 控制台程序的位置。使用默认的相邻 `Godot_4.8` 目录时可以省略 `-Godot` 参数。

```powershell
.\tests\run_checks.ps1 -Godot 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
.\tests\run_checks.ps1 -Graphics -Export
```

第一条命令导入资源，执行 37 项核心检查、18 项交互检查、一次跨进程配置写入和一次重新读取。第二条附加图形流程和 Windows 发行包导出，需要安装同版 Windows x64 模板。图形测试截图位于 `reports/`，可执行文件和引擎许可位于 `build/`。分发时需保留 `GODOT-NOTICES.txt`。

[开发步骤和逐项验证](docs/DEVELOPMENT.md) · [性能记录与复测方法](docs/PERFORMANCE.md) · [12 轮采样汇总](docs/benchmark.csv)
