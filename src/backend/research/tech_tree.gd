class_name TechTree
extends RefCounted


class TechnologyDefinition extends Resource:
	@export var id: StringName = &""
	@export var display_name: String = ""
	@export var description: String = ""
	@export var era: int = 1
	@export var pack_cost: Dictionary = {}
	@export var cycles: int = 1
	@export var cycle_time: float = 30.0
	@export var prerequisites: Array[StringName] = []
	@export var effects: Array[Dictionary] = []


var _technologies: Dictionary = {}
var _completed: Dictionary = {}


func register_technology(tech: TechnologyDefinition) -> void:
	_technologies[tech.id] = tech


func get_technology(tech_id: StringName) -> TechnologyDefinition:
	return _technologies.get(tech_id)


func is_available(tech_id: StringName) -> bool:
	if _completed.has(tech_id):
		return false
	var tech: TechnologyDefinition = _technologies.get(tech_id)
	if tech == null:
		return false
	for prereq in tech.prerequisites:
		if not _completed.has(prereq):
			return false
	return true


func is_completed(tech_id: StringName) -> bool:
	return _completed.has(tech_id)


func complete_technology(tech_id: StringName) -> Array[Dictionary]:
	_completed[tech_id] = true
	var tech: TechnologyDefinition = _technologies.get(tech_id)
	if tech == null:
		return []
	return tech.effects


func get_available_technologies() -> Array[StringName]:
	var result: Array[StringName] = []
	for tech_id in _technologies:
		if is_available(tech_id):
			result.append(tech_id)
	return result


func get_completed_technologies() -> Array[StringName]:
	var result: Array[StringName] = []
	for tech_id in _completed:
		result.append(tech_id)
	return result


func validate_tree() -> Array[String]:
	var errors: Array[String] = []
	for tech_id in _technologies:
		var tech: TechnologyDefinition = _technologies[tech_id]
		for prereq in tech.prerequisites:
			if not _technologies.has(prereq):
				errors.append("Technology '%s' requires unknown prerequisite '%s'" % [tech_id, prereq])

	if _has_cycles():
		errors.append("Technology tree contains cycles")

	return errors


func _has_cycles() -> bool:
	var visited: Dictionary = {}
	var in_stack: Dictionary = {}

	for tech_id in _technologies:
		if not visited.has(tech_id):
			if _dfs_cycle(tech_id, visited, in_stack):
				return true
	return false


func _dfs_cycle(tech_id: StringName, visited: Dictionary, in_stack: Dictionary) -> bool:
	visited[tech_id] = true
	in_stack[tech_id] = true

	var tech: TechnologyDefinition = _technologies.get(tech_id)
	if tech:
		for prereq in tech.prerequisites:
			if not visited.has(prereq):
				if _dfs_cycle(prereq, visited, in_stack):
					return true
			elif in_stack.has(prereq):
				return true

	in_stack.erase(tech_id)
	return false


func get_technology_count() -> int:
	return _technologies.size()


func serialize_completed() -> Array[StringName]:
	return get_completed_technologies()


func deserialize_completed(completed_ids: Array) -> void:
	_completed.clear()
	for id in completed_ids:
		_completed[id] = true
