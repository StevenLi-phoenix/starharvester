class_name ConstructionComponents
extends RefCounted


class BuildingDefinition extends Resource:
	@export var id: StringName = &""
	@export var display_name: String = ""
	@export var description: String = ""
	@export var construction_cost: Dictionary = {}
	@export var construction_time: float = 10.0
	@export var recipes: Array[StringName] = []
	@export var default_recipe: StringName = &""
	@export var max_hull: float = 100.0
	@export var power_consumption: float = 0.0
	@export var placement_rules: Dictionary = {}
	@export var upgrade_path: StringName = &""
	@export var visual_scene: String = ""
	@export var protection_factor: float = 0.0


enum BuildingState {
	CONSTRUCTING,
	ACTIVE,
	DAMAGED,
	DESTROYED,
}


class BuildingData extends RefCounted:
	var definition_id: StringName = &""
	var state: BuildingState = BuildingState.CONSTRUCTING
	var hull_integrity: float = 100.0
	var max_hull: float = 100.0
	var construction_progress: float = 0.0
	var attached_body_id: int = -1
	var active_recipe: StringName = &""
	var efficiency: float = 1.0
	var operating_time: float = 0.0

	func apply_damage(amount: float) -> void:
		hull_integrity = maxf(hull_integrity - amount, 0.0)
		if hull_integrity <= 0.0:
			state = BuildingState.DESTROYED
			efficiency = 0.0
		elif hull_integrity < max_hull * 0.5:
			state = BuildingState.DAMAGED
			efficiency = hull_integrity / max_hull

	func repair(amount: float) -> void:
		hull_integrity = minf(hull_integrity + amount, max_hull)
		if hull_integrity >= max_hull * 0.5 and state == BuildingState.DAMAGED:
			state = BuildingState.ACTIVE
			efficiency = 1.0

	func is_operational() -> bool:
		return state == BuildingState.ACTIVE or state == BuildingState.DAMAGED
