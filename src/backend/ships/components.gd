class_name ShipComponents
extends RefCounted


class ShipDefinition extends Resource:
	@export var id: StringName = &""
	@export var display_name: String = ""
	@export var max_cargo: float = 100.0
	@export var max_fuel: float = 100.0
	@export var dry_mass: float = 10.0
	@export var exhaust_velocity: float = 3000.0
	@export var base_failure_rate: float = 0.001
	@export var wear_per_au: float = 0.5
	@export var max_hull: float = 100.0
	@export var capabilities: Array[StringName] = []


class ShipData extends RefCounted:
	var definition_id: StringName = &""
	var name: String = ""
	var state: ShipStateMachine = ShipStateMachine.new()
	var cargo: Dictionary = {}
	var cargo_total: float = 0.0
	var max_cargo: float = 100.0
	var fuel: float = 100.0
	var max_fuel: float = 100.0
	var wear: float = 0.0
	var hull: float = 100.0
	var max_hull: float = 100.0
	var dry_mass: float = 10.0
	var exhaust_velocity: float = 3000.0
	var base_failure_rate: float = 0.001
	var wear_per_au: float = 0.5
	var origin_id: int = -1
	var destination_id: int = -1
	var route: Array[int] = []
	var current_leg: int = 0
	var progress: float = 0.0

	func get_wet_mass() -> float:
		return dry_mass + cargo_total + fuel

	func get_failure_rate() -> float:
		return base_failure_rate * (1.0 + wear / 100.0) ** 2

	func apply_wear(distance_au: float) -> void:
		wear = minf(wear + distance_au * wear_per_au, 100.0)

	func reset_wear() -> void:
		wear = 0.0
		hull = max_hull
