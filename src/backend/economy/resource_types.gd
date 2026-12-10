class_name ResourceType
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var icon_path: String = ""
@export var tier: int = 0
@export var max_stack: float = 1000.0

# Tier 0 (raw)
const IRON_ORE := &"iron_ore"
const COPPER_ORE := &"copper_ore"
const SILICON := &"silicon"
const ICE := &"ice"
const RARE_EARTH := &"rare_earth"
const TITANIUM_ORE := &"titanium_ore"
const ORGANIC_MATTER := &"organic_matter"
const HYDROGEN := &"hydrogen"

# Tier 1 (processed)
const IRON_PLATE := &"iron_plate"
const COPPER_WIRE := &"copper_wire"
const SILICON_WAFER := &"silicon_wafer"
const WATER := &"water"
const ALLOY := &"alloy"
const CIRCUIT_BOARD := &"circuit_board"
const FUEL := &"fuel"

# Tier 2 (advanced)
const MOTOR := &"motor"
const COMPUTER := &"computer"
const SOLAR_PANEL := &"solar_panel"
const STRUCTURAL_FRAME := &"structural_frame"
const FUSION_CELL := &"fusion_cell"

# Energy (virtual)
const ENERGY := &"energy"

# Science packs
const RED_PACK := &"red_pack"
const GREEN_PACK := &"green_pack"
const BLUE_PACK := &"blue_pack"
const PURPLE_PACK := &"purple_pack"
const YELLOW_PACK := &"yellow_pack"
const WHITE_PACK := &"white_pack"
