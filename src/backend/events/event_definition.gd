class_name EventDefinition
extends Resource

enum TriggerType {
	RANDOM,
	THRESHOLD,
	PERIODIC,
}

enum EffectType {
	DAMAGE_BUILDINGS_IN_ZONE,
	DAMAGE_SHIPS_IN_ZONE,
	BOOST_RESOURCE_PRODUCTION,
	DISABLE_DRONES,
	SPAWN_TEMPORARY_RESOURCE,
	REDUCE_RESEARCH_COST,
	REDUCE_BUILDING_EFFICIENCY,
	PERTURBATION_IMPULSE,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var trigger_type: TriggerType = TriggerType.RANDOM
@export var trigger_params: Dictionary = {}
@export var cooldown: float = 300.0
@export var effects: Array[Dictionary] = []
@export var duration: float = 0.0
@export var warning_time: float = 0.0
