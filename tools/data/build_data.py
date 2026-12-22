#!/usr/bin/env python3
"""Balance tables -> Godot resources.

This file is the authoring source for data/*.tres and data/strings.json. Edit the
tables, run it, commit both. `--check` fails when the generated files are stale
(CI runs it). Mods can still override the .tres files directly.
"""
import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data"

# --- items --------------------------------------------------------------------
# id: (tier, colour, zh, en). Every raw material owns a hue and its products keep it.
ITEMS = {
    "iron_ore": (0, "8FA6BF", "铁矿", "Iron ore"),
    "copper_ore": (0, "E8874A", "铜矿", "Copper ore"),
    "silica": (0, "A78BFA", "硅石", "Silica"),
    "titanium": (0, "4FC3A8", "钛矿", "Titanium"),
    "ice": (0, "7FD8F5", "冰", "Ice"),
    "hydrogen": (0, "F49AC1", "氢", "Hydrogen"),
    "plate": (1, "B9CBDD", "铁板", "Plate"),
    "wire": (1, "F2A15F", "铜线", "Wire"),
    "glass": (1, "C6B3FF", "玻璃", "Glass"),
    "alloy": (1, "63D9BD", "合金", "Alloy"),
    "fuel": (1, "5EC8F0", "燃料", "Fuel"),
    "motor": (2, "D9A066", "电机", "Motor"),
    "circuit": (2, "8CCB5E", "电路", "Circuit"),
    "core": (3, "FF7FB0", "核心", "Core"),
    "frame": (3, "4DB6A6", "框架", "Frame"),
    "sail": (3, "FFD66B", "星帆", "Sail"),
    "cell": (3, "FF9ED2", "聚变芯", "Fusion cell"),
    "red_pack": (4, "F0604D", "红色科研包", "Red science"),
    "green_pack": (4, "6CC36A", "绿色科研包", "Green science"),
    "blue_pack": (4, "4E9BF0", "蓝色科研包", "Blue science"),
    "violet_pack": (4, "A86BE8", "紫色科研包", "Violet science"),
    "gold_pack": (4, "F5C04A", "金色科研包", "Gold science"),
}

# --- recipes ------------------------------------------------------------------
# id: (building, seconds, inputs, outputs, unlocked at start)
RECIPES = {
    "mine": ("miner", 2.0, {}, {}, True),  # output comes from the deposit
    "plate": ("smelter", 2.0, {"iron_ore": 2}, {"plate": 1}, True),
    "wire": ("smelter", 2.0, {"copper_ore": 1}, {"wire": 1}, True),
    "glass": ("smelter", 2.0, {"silica": 2}, {"glass": 1}, False),
    "alloy": ("smelter", 3.0, {"plate": 2, "titanium": 1}, {"alloy": 1}, False),
    "fuel": ("smelter", 2.0, {"ice": 2}, {"fuel": 1}, False),
    "motor": ("assembler", 3.0, {"plate": 2, "wire": 1}, {"motor": 1}, False),
    "circuit": ("assembler", 3.0, {"wire": 2, "glass": 1}, {"circuit": 1}, False),
    "core": ("assembler", 5.0, {"circuit": 3, "glass": 2}, {"core": 1}, False),
    "frame": ("assembler", 5.0, {"alloy": 2, "motor": 1}, {"frame": 1}, False),
    "sail": ("assembler", 4.0, {"glass": 3, "alloy": 1}, {"sail": 1}, False),
    "cell": ("assembler", 5.0, {"hydrogen": 4, "fuel": 1}, {"cell": 1}, False),
    "red_pack": ("assembler", 4.0, {"plate": 1, "wire": 1}, {"red_pack": 1}, True),
    "green_pack": ("assembler", 5.0, {"motor": 1, "circuit": 1}, {"green_pack": 1}, False),
    "blue_pack": ("assembler", 6.0, {"alloy": 1, "circuit": 1}, {"blue_pack": 1}, False),
    "violet_pack": ("assembler", 8.0, {"core": 1, "frame": 1}, {"violet_pack": 1}, False),
    "gold_pack": ("assembler", 8.0, {"cell": 1, "sail": 1}, {"gold_pack": 1}, False),
    "research": ("lab", 4.0, {}, {}, True),  # inputs come from the active technology
    "burn": ("reactor", 4.0, {"hydrogen": 1}, {}, True),
    "launch": ("launcher", 6.0, {"sail": 3, "frame": 1}, {}, True),  # output: dyson parts
}

# --- buildings ----------------------------------------------------------------
# id: (first cost, upgrade weight, power per level, supply per level, at start, zh, en)
BUILDINGS = {
    "miner": ({"iron_ore": 10}, 1.0, 1.0, 0.0, True, "矿机", "Miner"),
    "smelter": ({"iron_ore": 25}, 1.2, 2.0, 0.0, True, "冶炼炉", "Smelter"),
    "assembler": ({"plate": 12, "wire": 8}, 1.6, 3.0, 0.0, True, "组装厂", "Assembler"),
    "lab": ({"plate": 15, "wire": 12}, 2.0, 4.0, 0.0, True, "实验室", "Lab"),
    "solar": ({"plate": 10, "wire": 10}, 0.8, 0.0, 10.0, False, "太阳能阵列", "Solar array"),
    "depot": ({"plate": 40, "motor": 5}, 1.0, 0.5, 0.0, False, "货栈", "Depot"),
    "amplifier": ({"plate": 30, "motor": 10, "circuit": 15}, 1.8, 6.0, 0.0, False, "增幅器", "Amplifier"),
    "reactor": ({"alloy": 60, "motor": 30, "core": 10}, 2.4, 0.0, 80.0, False, "聚变堆", "Fusion reactor"),
    "launcher": ({"alloy": 120, "motor": 60, "core": 20}, 3.0, 12.0, 0.0, False, "发射架", "Launcher"),
}
MAX_LEVEL = 15
LEVEL_CAPS = [3, 5, 8, 12]


def upgrade_cost(building: str, level: int) -> dict:
    """Cost of going to `level`. Each band adds the materials of its era."""
    k = BUILDINGS[building][1]
    if level <= 3:
        g = 1.9 ** (level - 2)
        cost = {"plate": 12 * k * g, "wire": 8 * k * g}
    elif level <= 5:
        g = 1.8 ** (level - 4)
        cost = {"plate": 40 * k * g, "motor": 6 * k * g, "circuit": 6 * k * g}
    elif level <= 8:
        g = 1.7 ** (level - 6)
        cost = {"alloy": 40 * k * g, "motor": 24 * k * g, "circuit": 30 * k * g}
    else:
        g = 1.6 ** (level - 9)
        cost = {"alloy": 180 * k * g, "core": 30 * k * g, "frame": 20 * k * g}
    return {item: nice(v) for item, v in cost.items()}


def nice(value: float) -> int:
    """Round to a number people can read at a glance."""
    if value < 20:
        return max(1, round(value))
    if value < 100:
        return int(round(value / 5.0) * 5)
    if value < 1000:
        return int(round(value / 10.0) * 10)
    return int(round(value / 100.0) * 100)


# --- worlds -------------------------------------------------------------------
_ = ""
FE, CU, SI, TI, IC, HY = "iron_ore", "copper_ore", "silica", "titanium", "ice", "hydrogen"
WORLDS = {
    "haven": dict(zh="蓝星", en="Haven", orbit=1000, phase=0.0, radius=104, solar=1.0, power=20,
                  slots=[FE, _, FE, _, _, _, CU, _, CU, _, _, _], richness=1.0,
                  traits={}, cost={}, start=True, kind="ocean"),
    "pebble": dict(zh="白卵", en="Pebble", parent="haven", orbit=265, period=150, phase=0.9, radius=56, solar=1.0, power=8,
                   slots=[SI, _, SI, _, _, _], richness=1.0,
                   traits={}, cost={"plate": 40, "wire": 30}, kind="moon"),
    "cinder": dict(zh="烈焰", en="Cinder", orbit=600, phase=2.4, radius=66, solar=4.0, power=10,
                   slots=[CU, _, _, _, _, _, _], richness=1.0,
                   traits={"smelter": 1.5, "launcher": 2.0}, cost={"plate": 150, "motor": 15, "circuit": 15}, kind="lava"),
    "rust": dict(zh="赤岩", en="Rust", orbit=1520, phase=0.7, radius=78, solar=0.6, power=20,
                 slots=[TI, _, TI, _, FE, _, _, _], richness=1.0,
                 traits={"assembler": 1.5}, cost={"plate": 180, "motor": 20, "circuit": 20}, kind="desert"),
    "anvil": dict(zh="铁砧", en="Anvil", orbit=1950, phase=0.2, radius=44, solar=0.35, power=15,
                  slots=[FE, _, CU, _], richness=3.0,
                  traits={}, cost={"alloy": 60, "motor": 40, "circuit": 40}, kind="asteroid"),
    "prism": dict(zh="棱晶", en="Prism", orbit=1950, phase=2.3, radius=44, solar=0.35, power=15,
                  slots=[SI, _, TI, _], richness=3.0,
                  traits={}, cost={"alloy": 60, "motor": 40, "circuit": 40}, kind="crystal"),
    "goliath": dict(zh="巨灵", en="Goliath", orbit=2450, phase=1.3, radius=165, solar=0.1, power=40,
                    slots=[HY, _, HY, _, HY, _, _, _], richness=2.0,
                    traits={"reactor": 1.5}, cost={"alloy": 200, "motor": 80, "core": 20}, kind="gas"),
    "frost": dict(zh="霜", en="Frost", parent="goliath", orbit=350, period=260, phase=3.6, radius=58, solar=0.1, power=20,
                  slots=[IC, _, IC, _, _, _], richness=2.0,
                  traits={}, cost={"alloy": 150, "motor": 60, "circuit": 80}, kind="ice"),
}

# --- technologies -------------------------------------------------------------
R, G, B, V, Y = "red_pack", "green_pack", "blue_pack", "violet_pack", "gold_pack"
E1, E2, E3, E4, E5 = [R], [R, G], [R, G, B], [R, G, B, V], [R, G, B, V, Y]


def unlock(kind, target):
    return {"op": "unlock", "kind": kind, "id": target}


def mul(key, value):
    return {"op": "mul", "key": key, "value": value}


def add(key, value):
    return {"op": "add", "key": key, "value": value}


# id: (packs, cycles, prerequisites, effects, chart row and column, zh, en)
# Whatever makes a pack possible is implied for every technology that costs it.
TECHS = {
    "solar": (E1, 6, [], [unlock("building", "solar")], (4, 0), "太阳能", "Solar power"),
    "drill1": (E1, 12, ["solar"], [mul("rate.miner", 1.5)], (2, 1), "硬质钻头", "Hard drills"),
    "rocketry": (E1, 18, ["solar"], [unlock("world", "pebble"), unlock("recipe", "glass")], (5, 1), "火箭", "Rocketry"),
    "refit1": (E1, 25, ["drill1"], [add("level_cap", 2)], (0, 2), "翻新 I", "Refit I"),
    "surge": (E1, 20, ["drill1"], [add("surge.max", 2)], (1, 2), "脉冲", "Surge"),
    "electronics": (E1, 25, ["rocketry"], [unlock("recipe", "motor"), unlock("recipe", "circuit"), unlock("recipe", "green_pack")], (5, 2), "电子学", "Electronics"),
    "cargo1": (E1, 25, ["rocketry"], [mul("ship.capacity", 1.5)], (7, 2), "货舱 I", "Cargo bays I"),

    "inner_orbit": (E2, 20, ["electronics"], [unlock("world", "cinder")], (4, 3), "内侧轨道", "Inner orbit"),
    "outer_orbit": (E2, 25, ["electronics"], [unlock("world", "rust")], (5, 3), "外侧轨道", "Outer orbit"),
    "smelt1": (E2, 30, ["inner_orbit"], [mul("rate.smelter", 1.5)], (4, 4), "高温炉膛", "Hot crucible"),
    "amplifier": (E2, 35, ["inner_orbit"], [unlock("building", "amplifier")], (3, 4), "增幅器", "Amplifier"),
    "engines1": (E2, 30, ["cargo1"], [mul("ship.speed", 1.5)], (8, 4), "离子引擎", "Ion engines"),
    "depot": (E2, 25, ["electronics"], [unlock("building", "depot"), mul("storage", 1.5)], (6, 3), "货栈", "Depot"),
    "scaffold1": (E2, 50, ["refit1"], [add("extra_slots", 1)], (0, 4), "脚手架", "Scaffold"),
    "assembly1": (E2, 40, ["depot"], [mul("rate.assembler", 1.5)], (6, 4), "流水线", "Assembly line"),
    "lab1": (E2, 40, ["amplifier"], [mul("rate.lab", 1.5)], (3, 5), "精密仪器", "Fine instruments"),
    "metallurgy": (E2, 45, ["outer_orbit"], [unlock("recipe", "alloy"), unlock("recipe", "blue_pack")], (5, 5), "冶金", "Metallurgy"),

    "refit2": (E3, 50, ["scaffold1"], [add("level_cap", 3)], (0, 7), "翻新 II", "Refit II"),
    "belt": (E3, 40, ["cargo1"], [unlock("world", "anvil"), unlock("world", "prism")], (7, 6), "碎带", "The belt"),
    "drill2": (E3, 50, ["drill1"], [mul("rate.miner", 1.6)], (2, 7), "激光钻头", "Laser drills"),
    "solar2": (E3, 50, ["surge"], [mul("solar", 2.0)], (1, 6), "聚光镜", "Concentrators"),
    "computing": (E3, 60, ["metallurgy"], [unlock("recipe", "core"), unlock("recipe", "frame"), unlock("recipe", "violet_pack")], (5, 8), "计算阵列", "Computing"),
    "cargo2": (E3, 60, ["belt"], [mul("ship.capacity", 1.6)], (7, 7), "货舱 II", "Cargo bays II"),
    "surge2": (E3, 50, ["solar2"], [add("surge.max", 1), mul("surge.recharge", 1.5)], (1, 7), "谐振腔", "Resonance"),

    "deep_space": (E4, 35, ["computing"], [unlock("world", "goliath"), unlock("world", "frost"), unlock("recipe", "fuel")], (5, 9), "深空", "Deep space"),
    "smelt2": (E4, 70, ["smelt1"], [mul("rate.smelter", 1.6)], (4, 10), "真空精炼", "Vacuum refining"),
    "assembly2": (E4, 70, ["assembly1"], [mul("rate.assembler", 1.6)], (6, 10), "自组装", "Self-assembly"),
    "lab2": (E4, 70, ["lab1"], [mul("rate.lab", 1.6)], (3, 10), "理论突破", "Breakthrough"),
    "engines2": (E4, 60, ["engines1"], [mul("ship.speed", 1.5)], (8, 10), "等离子引擎", "Plasma engines"),
    "refit3": (E4, 80, ["refit2"], [add("level_cap", 4)], (0, 10), "翻新 III", "Refit III"),
    "fusion": (E4, 70, ["deep_space"], [unlock("building", "reactor"), unlock("recipe", "cell")], (5, 10), "聚变", "Fusion"),
    "sails": (E4, 60, ["fusion"], [unlock("recipe", "sail"), unlock("recipe", "gold_pack")], (5, 11), "星帆", "Star sails"),

    "launcher": (E5, 40, ["sails"], [unlock("building", "launcher")], (5, 12), "发射架", "Launcher"),
    "drill3": (E5, 80, ["drill2"], [mul("rate.miner", 1.8)], (2, 12), "行星锚", "Planet anchors"),
    "swarm2": (E5, 100, ["launcher"], [mul("rate.launcher", 1.6)], (4, 13), "连发", "Rapid launch"),
    "beaming": (E5, 100, ["launcher"], [mul("dyson.power", 1.5)], (6, 13), "能量束", "Power beaming"),
}

# Repeatable: something for the labs once the chart is done, and a rival for the
# sails the sphere wants. The cost grows by `endless_growth` each time.
ENDLESS = {
    "endless_industry": (E5, 100, ["launcher"], [mul("rate.all", 1.1)], (5, 14), "无尽工业", "Endless industry"),
    "endless_fleet": (E5, 100, ["engines2"], [mul("ship.capacity", 1.15)], (8, 14), "无尽舰队", "Endless fleet"),
    "endless_light": (E5, 100, ["beaming"], [mul("dyson.power", 1.15)], (6.5, 14), "无尽星光", "Endless light"),
}

# --- doctrines: six picks, one of three each ----------------------------------
# id: (tier, unlocked by, effects, zh, en, zh hint, en hint)
# A number instead of a technology means that many panels of the sphere.
DOCTRINES = {
    "tight_weld": (0, "electronics", [mul("adjacency", 2.0)], "紧邻", "Tight weld", "管道加成 ×2", "Pipe bonus ×2"),
    "swift_fleet": (0, "electronics", [mul("ship.speed", 1.6), mul("ship.cost", 0.6)], "快船", "Swift fleet", "飞船快 60%，便宜 40%", "Ships 60% faster, 40% cheaper"),
    "deep_bore": (0, "electronics", [mul("rate.miner", 1.6)], "深钻", "Deep bore", "矿机 +60%", "Miners +60%"),

    "specialist": (1, "metallurgy", [add("specialist", 0.10)], "专精", "Specialist", "同星同类建筑互相 +10%", "Same-type neighbours on a world: +10% each"),
    "all_trades": (1, "metallurgy", [add("all_trades", 0.08)], "百工", "All trades", "同星每种建筑 +8%", "+8% per building type on a world"),
    "hot_grid": (1, "metallurgy", [mul("solar", 1.8), mul("power.draw", 0.65)], "热网", "Hot grid", "日照 +80%，耗电 −35%", "Solar +80%, power draw −35%"),

    "syzygy_cult": (2, "deep_space", [add("syzygy.width", 8.0), add("syzygy.power", 1.0)], "观星者", "Stargazers", "连珠更宽、更强", "Alignments last longer and hit harder"),
    "stormcallers": (2, "deep_space", [add("surge.max", 2), mul("surge.recharge", 2.0)], "唤雷者", "Stormcallers", "脉冲 +2 格，充能 ×2", "+2 surge charges, recharge ×2"),
    "trawlers": (2, "deep_space", [mul("comet.yield", 3.0), add("auto_catch", 1)], "拖网船", "Trawlers", "彗星陨石收获 ×3，自动捕获", "Comets and meteors ×3, caught automatically"),

    "sunbathers": (3, "launcher", [add("dyson.rate", 0.015)], "沐光", "Sunbathers", "每面戴森板：全产能 +1.5%", "All output +1.5% per panel"),
    "sail_makers": (3, "launcher", [mul("dyson.parts", 0.75)], "织帆", "Sail makers", "每面戴森板省 25%", "Panels cost 25% less"),
    "wide_ring": (3, "launcher", [add("extra_slots", 1)], "广厦", "Wide ring", "每颗星球再多一格", "One more slot on every world"),

    "overdrive": (4, 4, [mul("rate.all", 1.35), mul("power.draw", 2.0)], "超频", "Overdrive", "全产能 +35%，耗电 ×2", "All output +35%, power draw ×2"),
    "masterwork": (4, 4, [add("level_cap", 3), mul("upgrade.cost", 0.6)], "精工", "Masterwork", "等级上限 +3，升级省 40%", "Level cap +3, upgrades 40% cheaper"),
    "convoy": (4, 4, [mul("ship.capacity", 2.0), mul("ship.speed", 1.3)], "大船队", "Convoy", "货舱 ×2，航速 +30%", "Cargo ×2, ships 30% faster"),

    "hearths": (5, 12, [mul("rate.miner", 1.6), mul("rate.smelter", 1.6)], "千炉", "Hearths", "采矿与冶炼 +60%", "Mining and smelting +60%"),
    "workshops": (5, 12, [mul("rate.assembler", 1.6), mul("rate.launcher", 1.6)], "百工坊", "Workshops", "组装与发射 +60%", "Assembly and launching +60%"),
    "long_storm": (5, 12, [mul("surge.duration", 2.0), add("surge.max", 1)], "长雷", "Long storm", "脉冲时长 ×2，+1 格", "Surges last twice as long, +1 charge"),
}

# --- goals --------------------------------------------------------------------
# (id, condition, reward). Shown one at a time as an icon; the order is the tutorial.
GOALS = [
    ("first_miner", {"type": "building", "building": "miner", "count": 1}, {}),
    ("second_miner", {"type": "building", "building": "miner", "count": 2}, {"iron_ore": 10}),
    ("copper", {"type": "mine", "item": "copper_ore", "count": 1}, {"iron_ore": 15}),
    ("first_plate", {"type": "recipe", "recipe": "plate", "count": 1}, {"iron_ore": 25}),
    ("first_wire", {"type": "recipe", "recipe": "wire", "count": 1}, {"plate": 5}),
    ("first_pack", {"type": "recipe", "recipe": "red_pack", "count": 1}, {"plate": 10, "wire": 5}),
    ("first_lab", {"type": "building", "building": "lab", "count": 1}, {"red_pack": 3}),
    ("tech_solar", {"type": "tech", "tech": "solar"}, {"plate": 10, "wire": 10}),
    ("first_solar", {"type": "building", "building": "solar", "count": 1}, {"plate": 15}),
    ("pipes", {"type": "pipes", "count": 3}, {"red_pack": 5}),
    ("upgrade", {"type": "level", "level": 2, "count": 3}, {"plate": 20, "wire": 15}),
    ("tech_rocketry", {"type": "tech", "tech": "rocketry"}, {"plate": 20, "wire": 20}),
    ("land_pebble", {"type": "colony", "world": "pebble"}, {"iron_ore": 60}),
    ("first_lane", {"type": "lanes", "count": 1}, {"plate": 20}),
    ("mine_silica", {"type": "mine", "item": "silica", "count": 1}, {"plate": 20}),
    ("first_glass", {"type": "recipe", "recipe": "glass", "count": 1}, {"wire": 30}),
    ("tech_electronics", {"type": "tech", "tech": "electronics"}, {"plate": 30, "wire": 30}),
    ("motor", {"type": "recipe", "recipe": "motor", "count": 1}, {"plate": 20}),
    ("circuit", {"type": "recipe", "recipe": "circuit", "count": 1}, {"glass": 15}),
    ("green", {"type": "recipe", "recipe": "green_pack", "count": 1}, {"motor": 5, "circuit": 5}),
    ("doctrine1", {"type": "doctrine", "count": 1}, {"green_pack": 5}),
    ("level3", {"type": "level", "level": 3, "count": 3}, {"plate": 40, "wire": 30}),
    ("three_ships", {"type": "ships", "count": 3}, {"plate": 60}),
    ("new_world", {"type": "colonies", "count": 3}, {"motor": 10, "circuit": 10}),
    ("tech_metallurgy", {"type": "tech", "tech": "metallurgy"}, {"motor": 15, "circuit": 15}),
    ("four_worlds", {"type": "colonies", "count": 4}, {"motor": 20, "circuit": 20}),
    ("alloy", {"type": "recipe", "recipe": "alloy", "count": 1}, {"plate": 200}),
    ("blue", {"type": "recipe", "recipe": "blue_pack", "count": 1}, {"alloy": 20}),
    ("level4", {"type": "level", "level": 4, "count": 2}, {"motor": 20, "circuit": 20}),
    ("six_ships", {"type": "ships", "count": 6}, {"plate": 100, "motor": 10}),
    ("amplifier", {"type": "building", "building": "amplifier", "count": 1}, {"glass": 60}),
    ("tech_belt", {"type": "tech", "tech": "belt"}, {"alloy": 20}),
    ("belt", {"type": "colonies", "count": 5}, {"alloy": 40}),
    ("tech_computing", {"type": "tech", "tech": "computing"}, {"circuit": 60}),
    ("violet", {"type": "recipe", "recipe": "violet_pack", "count": 1}, {"core": 10, "frame": 5}),
    ("six_worlds", {"type": "colonies", "count": 6}, {"alloy": 60}),
    ("level5", {"type": "level", "level": 5, "count": 6}, {"alloy": 60, "core": 10}),
    ("fifteen_ships", {"type": "ships", "count": 15}, {"motor": 40, "alloy": 40}),
    ("tech_deep", {"type": "tech", "tech": "deep_space"}, {"alloy": 100}),
    ("goliath", {"type": "colony", "world": "goliath"}, {"core": 20}),
    ("fuel", {"type": "recipe", "recipe": "fuel", "count": 1}, {"alloy": 60}),
    ("frost", {"type": "colony", "world": "frost"}, {"core": 30}),
    ("tech_fusion", {"type": "tech", "tech": "fusion"}, {"frame": 20}),
    ("reactor", {"type": "building", "building": "reactor", "count": 1}, {"alloy": 200}),
    ("gold", {"type": "recipe", "recipe": "gold_pack", "count": 1}, {"cell": 10, "sail": 20}),
    ("launcher", {"type": "building", "building": "launcher", "count": 1}, {"sail": 60, "frame": 20}),
    ("panel1", {"type": "dyson", "count": 1}, {"core": 60}),
    ("panel4", {"type": "dyson", "count": 4}, {"frame": 60}),
    ("doctrine5", {"type": "doctrine", "count": 5}, {"sail": 60}),
    ("panel8", {"type": "dyson", "count": 8}, {"sail": 120, "core": 60}),
    ("panel12", {"type": "dyson", "count": 12}, {"sail": 200}),
    ("doctrine6", {"type": "doctrine", "count": 6}, {"core": 100}),
    ("panel17", {"type": "dyson", "count": 17}, {"frame": 200}),
    ("panel22", {"type": "dyson", "count": 22}, {"sail": 400, "frame": 100}),
    ("panel27", {"type": "dyson", "count": 27}, {"sail": 500}),
    ("sphere", {"type": "dyson", "count": 32}, {}),
]

# --- global constants ---------------------------------------------------------
BALANCE = dict(
    home_period=480.0,          # seconds per year on the home world; other planets follow Kepler
    home_orbit=1000.0,
    base_level_cap=3,
    base_storage=150.0,
    depot_storage=1.0,          # +100% of base storage per depot level
    adjacency_bonus=0.25,
    amplifier_bonus=0.25,       # per amplifier level, both neighbours
    amplifier_growth=0.10,
    tap_yield=1.0,
    ship_speed=90.0,
    ship_capacity=12.0,
    ship_dock_time=1.2,
    ship_cost={"plate": 15, "wire": 10},
    ship_cost_growth=1.13,
    ship_motor_from=4,          # fleet size at which hulls start needing motors
    ship_alloy_from=14,
    fuel_speed=1.6,
    blueprint_limit=3,
    research_queue=5,
    surge_duration=20.0,
    surge_power=3.0,
    surge_recharge=75.0,
    syzygy_width=12.0,          # degrees
    syzygy_power=2.0,
    dyson_panels=32,
    dyson_base_parts=20.0,
    dyson_growth=1.06,
    dyson_power=15.0,           # supply added to every world per panel
    beam_rate=0.10,             # output per 100 of beamed power that nobody uses
    ring_rate=0.03,             # output added by every ring round the closed sphere
    star_rate=0.02,             # output added by every star a seed ship has lit
    endless_growth=1.35,
    offline_limit=43200.0,
)

UI_STRINGS = json.loads((ROOT / "tools/data/ui_strings.json").read_text()) if (ROOT / "tools/data/ui_strings.json").exists() else {}


# --- writers ------------------------------------------------------------------
def lit(value) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, float):
        return repr(value)
    if isinstance(value, int):
        return str(value)
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, dict):
        return "{" + ", ".join(f"{lit(k)}: {lit(v)}" for k, v in value.items()) + "}"
    if isinstance(value, (list, tuple)):
        return "[" + ", ".join(lit(v) for v in value) + "]"
    raise TypeError(type(value))


class Raw(str):
    pass


def field(value) -> str:
    return str(value) if isinstance(value, Raw) else lit(value)


def color(hex_code: str) -> Raw:
    r, g, b = (int(hex_code[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return Raw(f"Color({r:.4f}, {g:.4f}, {b:.4f}, 1)")


def catalog(script: str, rows: list[dict]) -> str:
    lines = [f'[gd_resource type="Resource" load_steps={len(rows) + 3} format=3]', "",
             '[ext_resource type="Script" path="res://src/backend/defs/catalog.gd" id="1"]',
             f'[ext_resource type="Script" path="res://src/backend/defs/{script}" id="2"]', ""]
    for row in rows:
        lines += [f'[sub_resource type="Resource" id="{row["id"]}"]', 'script = ExtResource("2")']
        lines += [f"{key} = {field(value)}" for key, value in row.items()]
        lines.append("")
    refs = ", ".join(f'SubResource("{row["id"]}")' for row in rows)
    lines += ["[resource]", 'script = ExtResource("1")', f"entries = [{refs}]", ""]
    return "\n".join(lines)


def single(script: str, row: dict) -> str:
    lines = ['[gd_resource type="Resource" load_steps=2 format=3]', "",
             f'[ext_resource type="Script" path="res://src/backend/defs/{script}" id="1"]', "",
             "[resource]", 'script = ExtResource("1")']
    lines += [f"{key} = {field(value)}" for key, value in row.items()]
    return "\n".join(lines) + "\n"


def tech_row(tech_id, spec, growth):
    packs, cycles, prereq, effects, pos, _zh, _en = spec
    return dict(id=tech_id, packs=packs, cycles=cycles, prerequisites=prereq, effects=effects,
                chart=Raw(f"Vector2({pos[0]}, {pos[1]})"), endless=growth)


def build() -> dict[str, str]:
    files = {}
    files["items.tres"] = catalog("item_def.gd", [
        dict(id=i, tier=t, color=color(c)) for i, (t, c, _z, _e) in ITEMS.items()])
    files["recipes.tres"] = catalog("recipe_def.gd", [
        dict(id=i, building=b, seconds=s, inputs=inp, outputs=out, at_start=start)
        for i, (b, s, inp, out, start) in RECIPES.items()])
    files["buildings.tres"] = catalog("building_def.gd", [
        dict(id=i, levels=[cost] + [upgrade_cost(i, lv) for lv in range(2, MAX_LEVEL + 1)],
             power_draw=draw, power_supply=supply, at_start=start)
        for i, (cost, _k, draw, supply, start, _z, _e) in BUILDINGS.items()])
    files["worlds.tres"] = catalog("world_def.gd", [
        dict(id=i, parent=w.get("parent", ""), orbit_radius=float(w["orbit"]), period=float(w.get("period", 0)),
             phase=float(w["phase"]), radius=float(w["radius"]), solar=float(w["solar"]), base_power=float(w["power"]),
             slots=w["slots"], richness=float(w["richness"]), traits=w["traits"],
             cost=w["cost"], at_start=w.get("start", False), kind=w["kind"])
        for i, w in WORLDS.items()])
    files["techs.tres"] = catalog("tech_def.gd",
        [tech_row(i, t, False) for i, t in TECHS.items()] + [tech_row(i, t, True) for i, t in ENDLESS.items()])
    files["doctrines.tres"] = catalog("doctrine_def.gd", [
        dict(id=i, tier=t, unlocked_by=u if isinstance(u, str) else "", unlocked_panels=0 if isinstance(u, str) else u, effects=e)
        for i, (t, u, e, *_r) in DOCTRINES.items()])
    files["goals.tres"] = catalog("goal_def.gd", [
        dict(id=i, condition=c, reward=r) for i, c, r in GOALS])
    files["balance.tres"] = single("balance_def.gd", BALANCE)

    strings = {}
    for prefix, table, zh, en in (("ITEM", ITEMS, 2, 3), ("BUILDING", BUILDINGS, 5, 6), ("TECH", TECHS, 5, 6), ("TECH", ENDLESS, 5, 6)):
        for i, spec in table.items():
            strings[f"{prefix}_{i}"] = {"zh": spec[zh], "en": spec[en]}
    for i, w in WORLDS.items():
        strings[f"WORLD_{i}"] = {"zh": w["zh"], "en": w["en"]}
    for i, spec in DOCTRINES.items():
        strings[f"DOCTRINE_{i}"] = {"zh": spec[3], "en": spec[4]}
        strings[f"DOCTRINE_HINT_{i}"] = {"zh": spec[5], "en": spec[6]}
    strings.update(UI_STRINGS)
    files["strings.json"] = json.dumps(strings, ensure_ascii=False, indent="\t") + "\n"
    return files


def validate() -> list[str]:
    errors = []
    def known(items, where):
        errors.extend(f"{where}: unknown item {i}" for i in items if i not in ITEMS)
    for i, (b, _s, inp, out, _st) in RECIPES.items():
        known([*inp, *out], f"recipe {i}")
        if b not in BUILDINGS:
            errors.append(f"recipe {i}: unknown building {b}")
    for i, spec in BUILDINGS.items():
        known(spec[0], f"building {i}")
    for i, w in WORLDS.items():
        known([*w["cost"], *[s for s in w["slots"] if s]], f"world {i}")
    all_techs = {**TECHS, **ENDLESS}
    targets = {"building": BUILDINGS, "recipe": RECIPES, "world": WORLDS}
    unlocked = {"building": set(), "recipe": set(), "world": set()}
    for i, (packs, _c, prereq, effects, _p, _z, _e) in all_techs.items():
        known(packs, f"tech {i}")
        errors.extend(f"tech {i}: unknown prerequisite {p}" for p in prereq if p not in all_techs)
        for e in effects:
            if e["op"] == "unlock":
                if e["id"] not in targets[e["kind"]]:
                    errors.append(f"tech {i}: cannot unlock {e['kind']} {e['id']}")
                unlocked[e["kind"]].add(e["id"])
    errors.extend(f"recipe {i} is never unlocked" for i, r in RECIPES.items() if not r[4] and i not in unlocked["recipe"])
    errors.extend(f"building {i} is never unlocked" for i, b in BUILDINGS.items() if not b[4] and i not in unlocked["building"])
    errors.extend(f"world {i} is never unlocked" for i, w in WORLDS.items() if not w.get("start") and i not in unlocked["world"])
    for i, spec in DOCTRINES.items():
        if isinstance(spec[1], str) and spec[1] not in TECHS:
            errors.append(f"doctrine {i}: unknown tech {spec[1]}")
    for i, _c, reward in GOALS:
        known(reward, f"goal {i}")
    positions = {}
    for i, spec in all_techs.items():
        if spec[4] in positions:
            errors.append(f"tech {i} shares chart position with {positions[spec[4]]}")
        positions[spec[4]] = i
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if data/ is out of date")
    args = parser.parse_args()
    errors = validate()
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    stale = []
    for name, content in build().items():
        path = OUT / name
        if args.check:
            if not path.exists() or path.read_text() != content:
                stale.append(name)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content)
    if stale:
        print("stale generated data: " + ", ".join(stale) + " (run tools/data/build_data.py)", file=sys.stderr)
        return 1
    print("data ok" if args.check else f"wrote {len(build())} files to {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
