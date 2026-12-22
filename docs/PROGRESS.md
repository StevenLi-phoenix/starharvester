# 进度

## 当前阶段

整局能从第一下点击玩到戴森球结局，第一轮独立评审进行中（一位从零试玩，一位逐屏看美术）。

最新可玩包：[0.2.0-alpha.2](https://github.com/StevenLi-phoenix/starharvester/releases/tag/v0.2.0-alpha.2)（macOS）。0.2.0-alpha.1 是坏包：点矿脉不弹建造菜单，造不出第一台矿机；截图脚本当时绕过了真实点击，所以没发现。现在测试和 CI 都只用真实鼠标事件走一遍开局。

## 下一步

1. 修第一轮评审挑出的问题，再请新的评审，直到连续一轮没有严重问题。
2. 复查流派之间的通关时长差和里程碑空档。
3. 录像检查动效；做 Windows、Linux 包。

## 已知问题

- 音效和音乐只核对过波形数据（循环接缝没有跳变），没有人耳听过。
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
godot --headless --fixed-fps 20 res://tools/capture/capture.tscn -- --scenario=hand --minutes=40 --out=目录   # 只跟着手指提示、用真实点击玩
godot --fixed-fps 30 res://tools/capture/capture.tscn -- --scenario=remote --out=目录   # 没有屏幕的人也能玩：往 orders.txt 里追加操作
python3 tools/data/build_data.py                       # 改完数值表后重新生成 data/
python3 tools/art/build_art.py                         # 重新生成图
```
