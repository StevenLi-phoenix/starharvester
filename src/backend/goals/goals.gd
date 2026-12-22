class_name Goals
extends RefCounted
## One visible objective at a time. The chain doubles as the tutorial.

var sim: Sim
var current: int = 0


func _init(p_sim: Sim) -> void:
	sim = p_sim


func active() -> GoalDef:
	return sim.db.goals[current] if current < sim.db.goals.size() else null


func process() -> void:
	while current < sim.db.goals.size():
		var goal := active()
		if not is_met(goal.condition):
			return
		current += 1
		var reward := sim.db.cost(goal.reward)
		for item in reward:
			sim.economy.add(Sim.HOME, item, reward[item])
		sim.goal_completed.emit(goal, reward)


func is_met(condition: Dictionary) -> bool:
	return progress(condition).x >= progress(condition).y


## Vector2(current, needed)
func progress(condition: Dictionary) -> Vector2:
	var needed := float(condition.get("count", 1))
	var done := 0.0
	match condition["type"]:
		"building":
			done = _count(func(slot: SlotState) -> bool: return slot.building == condition["building"])
		"mine":
			var item := sim.db.item(condition["item"]).index
			done = _count(func(slot: SlotState) -> bool: return slot.building == "miner" and slot.deposit == item)
		"recipe":
			done = _count(func(slot: SlotState) -> bool: return slot.recipe == condition["recipe"])
		"level":
			done = _count(func(slot: SlotState) -> bool: return slot.level >= condition["level"])
		"pipes":
			done = _count(func(slot: SlotState) -> bool: return not slot.pipes.is_empty())
		"tech":
			done = 1.0 if sim.research.completed.has(condition["tech"]) else 0.0
		"colony":
			done = 1.0 if sim.worlds[sim.db.world(condition["world"]).index].colonized else 0.0
		"colonies":
			done = sim.colony_count()
		"lanes":
			done = sim.fleet.links.size()
		"ships":
			done = sim.fleet.ships.size()
		"doctrine":
			done = sim.doctrines.size()
		"dyson":
			done = sim.dyson.panels
	return Vector2(minf(done, needed), needed)


func _count(predicate: Callable) -> float:
	var total := 0
	for world in sim.worlds:
		if world.colonized:
			for slot in world.slots:
				if predicate.call(slot):
					total += 1
	return total
