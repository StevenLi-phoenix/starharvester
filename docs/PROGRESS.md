# 进度

## 当前阶段

整局能从第一下点击玩到戴森球结局，之后造种子船点亮别的恒星、发射架继续铺光环。做过四轮独立评审（每轮一位从零试玩、一位逐屏看美术，第二轮另加一位只玩后期）：第四轮两位都没有提出严重问题（美术 7.8 分；试玩好玩 8 分、结局后 5.5 分，从零 36 分 29 秒通关）。之后按次要问题改了十几处，结局之后的目标整个换掉，正在做只看结局和结局之后的第五轮。

## 实测（自动玩家，第三轮评审的问题修完之后）

| 玩家 | 局数 | 通关 | 中位时长 |
| --- | --- | --- | --- |
| 普通 | 30 | 30 | 89 分（68–152 分） |
| 精打细算 | 30 | 30 | 119 分（81–178 分） |
| 新手乱点 | 50 | 50 | 170 分（最长 402 分） |
| 只照手指提示 | 20 | 20 | 104 分（75–194 分） |

流派（每个固定选它、其余随机，各 30 局，共 540 局，全部通关）按层的中位时长（分）：

| 层 | 三个选项 | 最大差 |
| --- | --- | --- |
| 1 | 紧邻 90 · 快船 99 · 深钻 95 | 10% |
| 2 | 专精 94 · 百工 88 · 热网 98 | 11% |
| 3 | 观星者 89 · 唤雷者 96 · 拖网船 99 | 11% |
| 4 | 沐光 97 · 织帆 92 · 广厦 88 | 10% |
| 5 | 超频 93 · 精工 95 · 大船队 86 | 10% |
| 6 | 千炉 89 · 百工坊 92 · 长雷 90 | 3% |

精打细算比普通慢，原因是下单太勤：它每秒下一次单，把间隔放慢到和普通一样（2–5 秒），同样 15 个种子的中位从 113 分降到 92 分；只改排研究或估缺口的参数没有这个效果（都是 108 分）。

离线时间不计。人玩得更专注：评审从零试玩 36–45 分钟通关。之后的改动只涉及结局之后和界面，用 10 个种子重跑过，通关时间逐局相同。

## 下一步

1. 第五轮评审（结局之后的新内容）。
2. 发 0.2.0-alpha.3（macOS、Windows、Linux）。

## 已知问题

- 音效和音乐只核对过波形数据（循环接缝没有跳变），没有人耳听过。
- Windows、Linux 包由 CI 构建，只验证过能启动，没有在真机上看过画面。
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
