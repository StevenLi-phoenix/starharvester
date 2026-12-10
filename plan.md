# 群星收割者 — Game Design & Technical Plan v3

Godot 4.6.2 · GDScript + C++ GDExtension · 2D 太空增量放置 · 纯设计文档, 不含代码

---

## 1. 第三方库

全部已验证 Godot 4.6.2 兼容。

**GdUnit4** (godot-gdunit-labs/gdUnit4, MIT, Asset Library 2025-10) — TDD 框架。内嵌测试 Inspector, fluent assertion, mock/spy, scene runner。CLI 模式输出 JUnit XML + HTML 覆盖率报告, 有官方 GitHub Action (`gdunit4-action`) 做 PR 门禁。选它而非 GUT 的原因: mock 支持更完整, CI 集成开箱即用, 支持 flaky test 重跑。

**GodotSteam GDExtension** (v4.18.1, Steamworks SDK 1.64, MIT, Codeberg) — 成就/云存档/创意工坊/Overlay。2026-04 刚更新, 4.6.2 验证通过。GDExtension 版不需要重编引擎, drop-in 即可。注意: GitHub 仓库已归档, 主仓库迁移到 Codeberg。

**Godot-SQLite** (2shady4u/godot-sqlite, MIT, 2026-01) — SQLite3 GDExtension 封装。用于 Ship 日志持久化和结构化查询。支持 read-only 打包进 PCK, 也支持 user:// 读写。选 SQLite 而非纯 JSON 的原因: ship 日志会累积到数万条, 需要按时间/类型/船只筛选, JSON 线性扫描不可接受。

**Godot ECS** (godothub/godot-ecs, MIT, Asset Library 2026-01) — 纯 GDScript ECS。支持 Direct Mode (单线程, UI/流程) 和 Scheduled Mode (WorkerThreadPool 多线程, DAG 自动依赖分析)。内置序列化/存档 + 版本迁移。选它作为后端架构骨架: 飞船/建筑/无人机/天体统一为 Entity, 经济/物流/磨损等为 System, 天然前后端解耦。

**Resource Based Signal Bus** (camperotactico, Apache-2.0, 2025-09) — 每个 signal 是独立 Resource 文件, 无单例/全局引用。前端订阅后端事件 (科技完成, 飞船故障, 扰动警告) 全靠它, 实现前后端零耦合。

**GDCelestial** (ivanoovii/GDCelestial, MIT) — Godot 4 的 Kepler 方程求解器实现。不直接依赖, 但作为参考代码和高倍速 fallback 的基础。已有 2D 实现, Newton-Raphson 求偏近点角。

**Godot Doctor** (Asset Library) — 场景/资源静态检查插件。导出前自动扫描悬空引用、类型错误、missing export。加入 CI 流水线作为 lint 步骤。

**自研 C++ GDExtension (两个)**:

NBodySolver — N-body 热循环 O(N²), GDScript 单次 step 在 50+ 天体时帧时间不可接受。C++ Velocity Verlet + SIMD, test particle 分离优化 (中转站/飞船不贡献引力但受引力)。实测 GDScript→C++ 同逻辑加速 50-100x。

BulkEconomySolver — 经济 tick 在建筑数 > 200 时逐帧遍历浪费。C++ 实现稳态检测 + 瓶颈二分 + 批量资源更新, 支持任意 Δt 步长。

---

## 2. 架构: 前后端分离

**后端**: 纯逻辑, 不依赖 Node2D / Sprite / UI。所有游戏状态存 ECS World, 可 headless 运行 (用于测试和离线结算)。后端对外暴露只读状态查询 + Signal Bus 事件广播, 不接受前端直接写入。

**前端**: 渲染层 + 输入层。从后端 ECS World 读取 Entity 位置/状态来绘制。玩家操作 (放置建筑, 设置航线) 通过 Command 对象提交给后端处理, 前端不直接修改状态。

**通信模式**: 前端 → 后端: Command queue (放置建筑, 派遣飞船, 开始研究)。后端 → 前端: Signal Bus 广播 (资源变化, 事件触发, 飞船状态变更) + 前端主动 poll 后端只读状态。

**为什么这样分**: 经济 bulk calculation 需要在 headless 模式下跑 (离线结算, 测试)。如果逻辑和渲染混在一起, bulk tick 会触发大量无意义的渲染调用。分离后, 测试可以直接实例化后端模块, 不需要启动 Godot 编辑器, CI 跑得快。

---

## 3. 后端模块划分

每个模块独立目录, 通过 ECS query 和 Signal Bus 交互, 无直接 import 其他模块的内部类。

### orbital

N-body 模拟调度, OrbitCache 环形缓冲 + Hermite 插值, Kepler fallback (高倍速降级)。对外暴露: 给定 body_id 和 game_time 返回 position/velocity。中转站和飞船作为 test particle 注册进 solver (质量=0, 受力但不产生力)。

### economy

ResourceManager (stockpile/production/consumption/capacity), Recipe 配方系统, 瓶颈检测。核心是 bulk_tick(Δt): 正常 Δt=1s, 高倍速时 Δt 放大, 离线时 Δt=elapsed。稳态时直接乘法, 瓶颈时二分找临界点分段算。MovingAverageTracker 维护 300s 窗口采样, 离线收益 = MA × elapsed × 0.9。

### logistics

Dijkstra 路由 (边权=当前真实距离/飞船速度), 每 10s 重算。中转站作为图节点。飞船任务队列: 出发→途中→到达→装卸→返回。燃料消耗在这里计算 (调用 ships 模块的 Δv 接口)。

### ships

飞船 Entity 的状态机: IDLE / EN_ROUTE / LOADING / UNLOADING / DOCKING_REPAIR / DRIFTING / RESCUED。磨损模型: wear 随航行距离和变轨次数累积。故障率 = base × (1 + wear/100)², 每 5s 检测一次。燃料模型: fuel_cost = mass × Δv / exhaust_velocity, Δv 通过 vis-viva 方程近似 (Hohmann 转移)。燃料耗尽 → DRIFTING → 自动发救援信号。

### research

6 色科研包系统 (维持 v2 设计)。ResearchLab 每 cycle 检查所有需要的包是否有库存, 有则扣除并推进进度, 缺任何一种则停工。科技 Resource 定义 pack_cost (每 cycle 扣多少包) + cycles (总 cycle 数) + cycle_time。

### construction

建筑建造 (消耗资源 + 时间) / 升级 / 拆除 / 维修。建筑有 hull_integrity, 受事件伤害会下降。hull = 0 → 损毁, 需要重建。维修消耗合金 + 电路板, 恢复 hull。

### events

事件调度器, 每 30s 检测一次触发条件。事件定义为 .tres Resource (可 Mod)。小行星带扰动是最重要的事件, 单独说明见第 5 节。

### persistence

存档/读档: ECS World 序列化 (利用 Godot ECS 内置 packer)。SQLite ship log 读写。Steam 云存档同步。版本迁移: 存档带 schema_version, 旧版字段自动补全。自动存档每 60s。

---

## 4. 经济: 无 Prestige, 真实消耗驱动

**核心哲学**: Factorio 没有 prestige。玩家的进度感来自**工厂吞吐量的真实增长**, 不是数字重置后的乘数。本游戏同理。

**没有重置循环**。戴森球建成后不是终点, 而是解锁新生产层级 (反物质研究, 跨星系殖民船)。"新星系"不是 prestige — 保留全部科技和蓝图, 在新地方扩建。类似 Factorio 的"你完全可以在同一个存档里一直玩"。

**后期内容递进**:

中期 (4 色科研包在线) → 空间站, AI 计算阵列, 聚变推进, 维修站网络。

晚期 (戴森云建成) → 戴森球建造, 星际包, 反物质研究, 大型空间站。

终局 (戴森球完成) → 跨星系殖民船 (保留科技/蓝图, 新星系从零建设基础设施, 旧星系继续运行并可贸易)。

无尽 → 多星系物流网, 超大规模优化挑战, Steam 排行榜 (按吞吐量/效率指标)。

**Bulk Calculation 与真实消耗的兼容**: bulk_tick 不是"简化模拟", 而是"加速精确模拟"。对于稳态 (无瓶颈) 就是乘法。有瓶颈时二分找到资源耗尽的精确时间点, 分段处理。保证: 对任意 Δt, bulk_tick(Δt) 与 N × tick(Δt/N) 偏差 < 0.1%。这是核心回归测试用例。

---

## 5. 小行星带采矿 & 扰动事件

**小行星带建模**: 不是单天体, 是一个区域, 内含数百个小天体 (N-body test particles)。每个小行星有独立轨道、资源类型 (铁矿为主, 低概率稀土/钛)、体积等级。采矿站部署在具体某颗小行星上, 同一带可部署多个。

**小行星带扰动事件**:

触发条件 — 随机 + 与大行星轨道共振相关。共振带 (行星周期比接近简单整数比的区域) 扰动更频繁。科技"小行星预警系统"可提前 N 秒预警。

机制 — 事件触发时, N-body solver 对带内小行星施加随机速度脉冲。轨道变得混乱, 小行星交叉碰撞概率上升。在带内的所有建筑和飞船受到伤害, 伤害量与距带中心距离负相关、扰动强度正相关、建筑防护等级负相关。

后果 — 建筑 hull 下降 (可能损毁); 采矿站效率临时归零 (碎片干扰); 在带内的飞船磨损骤增; 物流链路中断 (货物可能丢失); ship log 记录受损事件。

应对手段 — 预警后撤回飞船; 建筑安装防护模块 (减伤); 维修站 / 自动维修无人机就近修复; 分散建站降低单点损失。

**其他事件 (均为 .tres Resource, 可 Mod)**:

太阳耀斑 — 太阳能暴增但未防护电子设备损坏。彗星来访 — 临时冰/有机质资源限时采集。设备老化 — 运行时间超阈值的建筑效率缓降。通信中断 — 太阳耀斑导致无人机失联暂停工作。科研突破 — 科研包消耗达阈值时随机科技折扣。

---

## 6. 飞船系统 & Ship 日志

### 飞船类型

穿梭机 Shuttle — 短途, 低载货, 高速。货船 Freighter — 大宗, 高载货, 低速。采矿船 Mining Vessel — 小行星带流动采矿。建造船 Constructor — 部署/建造建筑。救援船 Rescue Tug — 拖回燃料耗尽/故障飞船, 无货舱, 高速。

### 磨损 & 故障

磨损累积: 每次航行 `wear += distance × wear_per_au`, 变轨/制动额外加磨损。wear 范围 0-100%。

故障率: `failure_rate = base × (1 + wear/100)²`。磨损 50% 时故障率是全新时的 2.25 倍, 80% 时是 3.24 倍。非线性, 逼迫玩家定期维修而非一直跑到坏。

故障类型: 引擎故障 (减速 50%) / 导航偏航 / 货舱泄漏 (丢货) / 通信故障 (失联, 无法收到新指令)。

维修: 必须停靠维修站。消耗合金 + 电路板, 时间与 wear 成正比。维修后 wear→0, hull 恢复。科技"自动维修无人机"解锁后, 一定范围内飞船可原地维修, 无需停靠。

### 燃料 & 变轨

Hohmann 转移近似: Δv 由 vis-viva 方程算。内行星→外行星 Δv 显著高于近距离转移, 玩家自然倾向优化航线。

科技"离子推进" → "聚变推进"逐级提升 exhaust_velocity, 同等 Δv 消耗燃料更少。

科技"引力弹弓" (需要 AI 计算阵列) → 利用大行星近距飞越降低 Δv, 但需要等待行星相位窗口。

燃料耗尽 → 飞船进入 DRIFTING, 沿当前轨道惯性运动。自动向最近基地发送救援信号。救援船出发携带燃料, 到达后补给或拖回。如果没有救援船, 飞船持续漂流, 磨损加速 (无维护环境恶化), 最终 hull→0 报废。这是有真实后果的系统, 逼玩家规划燃料余量和维修站覆盖。

### Ship 日志 (SQLite)

每艘飞船的完整历史记录, 存 SQLite。

表结构概念: ship_id / game_time / event_type (DEPART, ARRIVE, LOAD, UNLOAD, REFUEL, BREAKDOWN, REPAIR, DRIFT, RESCUE, DESTROY) / location_id / cargo_delta (JSON) / fuel_delta / wear_delta / notes。

UI 四个视图: 单船时间线 (每个事件节点可展开详情); 全局最近事件 (按类型/位置筛选); 统计仪表盘 (吞吐量/故障率/平均运输时间趋势图); 告警面板 (高磨损 / 低燃料 / 漂流中, 实时更新)。

典型查询: "过去 1000 游戏秒哪艘船故障最多" / "货船 #7 平均单趟铁矿运量" / "所有当前在小行星带内的飞船"。这些查询在 JSON 上是 O(n) 全扫, SQLite 上有索引是 O(log n)。

---

## 7. 科技树 (贴近现实)

取消幻想命名, 全部对标真实/近未来太空工程。

**基础工程**: 自动化采矿 → 远程遥操作 → 全自主采矿 AI。冶炼工艺优化 → 微重力冶金 → 真空精炼。结构材料学 → 碳纤维复合材料 → 纳米复合结构。

**计算与通信**: 嵌入式控制系统 → **太空 AI 计算阵列** (建筑, 建成后全局科研速度+, 无人机 AI 效率+, 解锁引力弹弓计算) → 分布式 AI 网络。近距通信 → 激光通信链路 → 星系级通信网 (扩大物流控制范围)。

**空间站**: 轨道居住舱 → **空间站** (提供人员驻扎, 建筑覆盖半径+, 区域科研加速) → 大型空间站 (O'Neill cylinder 概念)。空间站持续消耗水/有机质/能量, 生态循环科技可降低消耗。

**维修**: 基础维修工具 → **维修站** (飞船停靠自动修 hull + 清零 wear, 消耗合金+电路板) → 自动维修无人机 (范围内自动修, 无需停靠)。

**推进**: 化学推进 → 离子推进 (exhaust_velocity ×3, 低推力高效率) → 聚变推进 (exhaust_velocity ×10)。每级直接改变飞船燃料经济性。

**能源**: 太阳能板 → 聚光太阳能 → 聚变反应堆 → 戴森帆 → 戴森云 → 戴森球。戴森球是里程碑, 不是终点。

**生物**: 微生物培养 → 太空农业 → 生态循环 (降低空间站消耗)。

科研包系统维持 v2 设计 (6 色, Factorio 式), 只是科技名称全部更新为以上现实版本。

---

## 8. 性能策略

### 分层更新频率

经济 tick: 1/s (bulk, 不逐帧)。N-body 缓存续算: 按需后台线程。可见天体轨道插值: 每帧。不可见天体: 1/s (仅逻辑)。物流路由: 每 10s。飞船故障检测: 每 5s。事件检测: 每 30s。UI 数字刷新: 每 0.1s。

### N-body

C++ GDExtension Velocity Verlet。test particle 分离: O(N_major² + N_major × N_particle), 50 大天体 + 500 小天体在后台线程 < 1ms。WorkerThreadPool 异步, 主线程只读 OrbitCache。环形缓冲 2048 采样点 + Hermite 插值。>100x 倍速自动降级 Kepler 解析解, UI 显示 `⚡ 近似模式`。

### Bulk Economy

稳态 (全建筑效率 100%): 纯乘法 `stockpile += net_rate × Δt`, 零遍历。有瓶颈: 二分搜索 Δt 内瓶颈临界时间点, 分段计算。离线: 一次 bulk_tick(elapsed × 0.9) 算完, 不逐帧模拟。一致性测试: bulk_tick(100s) vs 100×tick(1s) 偏差 < 0.1%。

### 渲染

小行星带: 远景 shader 程序化噪声, 近景实例化少量代表小行星。无人机群: >5 个用 GPUParticles2D, ≤5 用节点。轨道线: 预计算→Line2D, 缩放变化时才重建。LOD: 全景只画天体点 + 名字, 放大才画建筑/飞船/轨道细节。

---

## 9. TDD & 覆盖率

### 框架: GdUnit4

选择理由: 原生 TDD 支持, mock/spy/scene runner, JUnit XML + HTML 报告, GitHub Action 开箱即用, flaky test 自动重跑。

### 测试分层

Unit (单函数/类, > 90%): Kepler 求解器精度, 配方计算, Δv 计算, 大数格式化, 故障概率分布。

Integration (模块交互, > 80%): 经济 tick + 瓶颈联动, 飞船任务 + 燃料消耗 + 日志写入, 科研包扣除 + 科技解锁链, 事件触发 + 建筑伤害。

System (完整链路, > 70%): 从采矿→冶炼→组装→科研包→研究→科技解锁, 全自动跑通。飞船从出发到故障到救援到维修的完整生命周期。

Regression (每 bug 一测试, 100%): 不解释。

### 关键测试用例

**orbital**: 圆轨道周期精度 < 0.01%。N-body 100 周期后能量漂移 < 0.1%。缓存正常倍速命中率 100%。Hermite 插值偏差 < 0.001 AU。高倍速 Kepler fallback 无崩溃。

**economy**: 封闭系统守恒 (Σ输入 = Σ输出)。bulk_tick vs 逐帧偏差 < 0.1%。瓶颈时效率正确降低。资源不超容量。离线 MA×0.9 结果正确。

**ships**: Hohmann Δv 对照参考值 (地球→火星 ~3.6 km/s 等比例)。磨损累积可逆 (维修后归零)。1000 次模拟故障分布卡方检验通过。燃料=0 → DRIFTING → 救援信号。每个状态转换写入 SQLite 并可查询。

**events**: 扰动伤害与距离负相关。冷却期内不重复触发。防护模块减伤比例正确。

**research**: 每 cycle 精确扣除所有包。缺一种包→全停, 不扣其他。前置链完整性 (不能跳过)。

**persistence**: save→load→save 两次存档 identical。旧版存档升级不崩溃。SQLite 写入后可立即查询。

### CI 门禁

PR → GitHub Actions → GdUnit4 CLI → JUnit XML + HTML → 覆盖率 < 80% 阻止合并。Godot Doctor 静态检查。覆盖率 badge 自动更新 README。

---

## 10. 模块目录结构

```
src/backend/     ← 纯逻辑, 不碰渲染
  orbital/       economy/       logistics/
  ships/         research/      construction/
  events/        persistence/

src/frontend/    ← 纯渲染, 只读后端
  star_view/     hud/           panels/
  placement/     effects/

tests/           ← 镜像 src/ 结构
  backend/       integration/

data/            ← .tres Resources (可 Mod)
  recipes/ technologies/ buildings/ ships/
  events/ science_packs/ celestial_presets/

gdextension/     ← C++
  nbody/         bulk_economy/

addons/          ← 第三方
  gdunit4/ godotsteam/ godot-sqlite/
  godot-ecs/ signal-bus/
```

---

## 11. 成果导向里程碑

不估时间, 只定义可验证交付物和验收标准。

**M1 轨道沙盒**: N-body C++ GDExtension 三平台编译通过。4+ 天体运行, 能量守恒测试过。缓存命中率 100% (正常倍速)。Kepler fallback 高倍速自动切换。Camera 0.1x-100x 流畅。orbital 模块测试覆盖 > 90%。

**M2 经济引擎**: T0/T1/T2 全资源配方 .tres 加载。bulk_tick 一致性 < 0.1%。瓶颈检测正确。MA×0.9 离线结算正确。economy 模块覆盖 > 90%。headless 可运行 (无渲染依赖)。

**M3 建筑 & 小行星带**: 采矿站/冶炼厂/组装厂/科研包工厂建造运行。小行星带多天体独立轨道。带内采矿站可运行。construction 模块覆盖 > 80%。

**M4 飞船 & 物流**: 5 种飞船类型全状态机。Δv 燃料消耗 vs 参考值验证。磨损→故障非线性曲线统计验证。燃料耗尽→漂流→救援完整链路。Ship 日志 SQLite 读写 + 4 种 UI 视图。Dijkstra 路由 + 中转站多跳。ships/logistics 模块覆盖 > 80%。

**M5 科研系统**: 6 色包工厂 + 研究站。全部科技 .tres 加载, 前置链验证。缺包停工行为测试过。科技树 UI (按时代/包颜色分区)。research 模块覆盖 > 90%。

**M6 事件系统**: 小行星带扰动: N-body 脉冲 + 伤害 + 预警 + 防护。至少 5 种事件类型。事件 .tres 可 Mod。冷却期和触发条件全覆盖测试。events 模块覆盖 > 80%。

**M7 维修站 & 空间站**: 维修站建筑: 飞船停靠修复。自动维修无人机: 范围内自动修。空间站: 持续消耗 + 区域加成。设备老化事件。construction 模块扩展覆盖 > 80%。

**M8 Steam 集成**: GodotSteam 接入。成就 (首次开采/全色包/戴森球/漂流救援等)。云存档 + 冲突解决 (取 game_time 更大者)。创意工坊: mod.json manifest, ModLoader 扫描加载, 上传/下载 API, Mod 浏览器 UI。示范 mod 打包发布。

**M9 打磨**: 音效 + 环境音。教程引导。数值平衡 (科研包产率 vs 消耗曲线, 扰动频率 vs 维修成本)。性能 profiling pass。中/英双语。Steam 商店页面素材。

**全局验收门**: 整体测试覆盖率 > 80%, 无 blocker, Steam 商店页面可提交。

---

## 12. Handoff 指引

给 Claude Code 的实现约束:

- Godot 4.6.2, GDScript + C++ GDExtension (仅 NBodySolver + BulkEconomySolver)
- 前后端分离: `src/backend/` 不 import 任何 Node2D/Sprite/Control; `src/frontend/` 不修改 ECS World
- 所有游戏数据 .tres Resource, 不硬编码; Mod 可覆盖
- ECS 架构 (godot-ecs): 飞船/建筑/天体 = Entity, 经济/物流/磨损 = System
- Signal Bus (Resource-based): 后端→前端事件唯一通道
- Ship 日志写 SQLite, 不写 JSON
- 离线公式: `gain[res] = MA_300s[res] × elapsed × 0.9`, 不负, 不超容量
- bulk_tick 一致性: 任意 Δt 与等效逐帧偏差 < 0.1%
- 故障率: `base × (1 + wear/100)²`
- 科研站每完成一个 cycle 才扣包, 不预扣
- 每个 PR 必须附带对应 GdUnit4 测试, 覆盖率不降