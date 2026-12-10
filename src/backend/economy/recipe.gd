class_name Recipe
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var inputs: Dictionary = {}
@export var outputs: Dictionary = {}
@export var cycle_time: float = 1.0
@export var building_type: StringName = &""
@export var tier: int = 0
@export var unlocked_by: StringName = &""


func get_input_rate(resource_id: StringName) -> float:
	if inputs.has(resource_id):
		return float(inputs[resource_id]) / cycle_time
	return 0.0


func get_output_rate(resource_id: StringName) -> float:
	if outputs.has(resource_id):
		return float(outputs[resource_id]) / cycle_time
	return 0.0


func get_all_input_rates() -> Dictionary:
	var rates := {}
	for res_id in inputs:
		rates[res_id] = float(inputs[res_id]) / cycle_time
	return rates


func get_all_output_rates() -> Dictionary:
	var rates := {}
	for res_id in outputs:
		rates[res_id] = float(outputs[res_id]) / cycle_time
	return rates
