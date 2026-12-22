class_name BuildingDef
extends Resource

@export var id: String = ""
## levels[n] is the cost of reaching level n + 1.
@export var levels: Array = []
@export var power_draw: float = 0.0
@export var power_supply: float = 0.0
@export var at_start: bool = false


func max_level() -> int:
	return levels.size()
