# 进度

## 当前阶段

整局已经能从第一下点击玩到戴森球结局。正在进入独立评审与打磨。

## 下一步

1. 请没参与实现的评审挑玩法和美术毛病，修到连续一轮没有严重问题。
2. 调平衡：流派之间的通关时长差、里程碑之间超过 4 分钟的空档。
3. 录像检查动效，检查音乐循环接缝。

## 已知问题

- 音效和音乐只核对过波形数据，没有人耳听过。
- Windows、Linux 的导出配置有了，包还没做过。
- macOS 包没有公证，第一次打开要右键 → 打开。

## 怎么运行

见 README。常用命令（Godot 4.6.2，在仓库根目录）：

```bash
godot --headless --import                              # 第一次
godot --headless -s tools/dev/check_scripts.gd         # 所有脚本能编译
godot --headless -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a res://tests
godot --headless -s tools/bots/run_bots.gd -- --style=normal --seeds=3   # 自动玩家，--snapshots=目录 存档
godot --headless -s tools/dev/profile.gd -- 存档.json   # 离线 1 小时要算多久
godot res://tools/capture/capture.tscn -- --scenario=tour --out=目录 --states=存档目录   # 离屏截图
python3 tools/data/build_data.py                       # 改完数值表后重新生成 data/
python3 tools/art/build_art.py                         # 重新生成图
```
