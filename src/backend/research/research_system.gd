class_name ResearchSystem
extends RefCounted

var _tech_tree: TechTree = TechTree.new()
var _active_research: Dictionary = {}

signal research_cycle_completed(tech_id: StringName, cycles_done: int, cycles_total: int)
signal research_completed(tech_id: StringName, effects: Array)
signal research_stalled(tech_id: StringName, missing_packs: Array)


func get_tech_tree() -> TechTree:
	return _tech_tree


func start_research(tech_id: StringName) -> bool:
	if not _tech_tree.is_available(tech_id):
		return false
	var tech := _tech_tree.get_technology(tech_id)
	if tech == null:
		return false

	_active_research[tech_id] = {
		"cycle_progress": 0.0,
		"cycles_completed": 0,
		"is_active": true,
	}
	return true


func cancel_research(tech_id: StringName) -> void:
	_active_research.erase(tech_id)


func tick(delta: float, resource_manager: ResourceManager) -> void:
	for tech_id in _active_research:
		var state: Dictionary = _active_research[tech_id]
		if not state["is_active"]:
			# Re-check availability each tick
			var tech := _tech_tree.get_technology(tech_id)
			if tech and resource_manager.can_afford(tech.pack_cost):
				state["is_active"] = true
			continue

		var tech := _tech_tree.get_technology(tech_id)
		if tech == null:
			continue

		state["cycle_progress"] += delta / tech.cycle_time

		if state["cycle_progress"] >= 1.0:
			state["cycle_progress"] -= 1.0

			if resource_manager.can_afford(tech.pack_cost):
				resource_manager.deduct(tech.pack_cost)
				state["cycles_completed"] += 1
				research_cycle_completed.emit(tech_id, state["cycles_completed"], tech.cycles)

				if state["cycles_completed"] >= tech.cycles:
					var effects := _tech_tree.complete_technology(tech_id)
					_active_research.erase(tech_id)
					research_completed.emit(tech_id, effects)
					return
			else:
				state["cycle_progress"] = 0.0
				state["is_active"] = false
				var missing := _find_missing_packs(tech.pack_cost, resource_manager)
				research_stalled.emit(tech_id, missing)


func _find_missing_packs(pack_cost: Dictionary, rm: ResourceManager) -> Array:
	var missing: Array = []
	for pack_id in pack_cost:
		if rm.get_stockpile(pack_id) < pack_cost[pack_id]:
			missing.append(pack_id)
	return missing


func get_active_research() -> Dictionary:
	return _active_research.duplicate()


func is_researching(tech_id: StringName) -> bool:
	return _active_research.has(tech_id)
