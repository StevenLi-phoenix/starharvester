class_name Goals
extends RefCounted
## One visible objective at a time. The chain doubles as the tutorial. Behind its
## end wait the seed ships, one after another.

var sim: Sim
var current: int = 0
var _voyage: GoalDef


func _init(p_sim: Sim) -> void:
	sim = p_sim
	_voyage = GoalDef.new()
	_voyage.id = "voyage"
	_voyage.condition = {"type": "voyage"}


func active() -> GoalDef:
	if current < sim.db.goals.size():
		return sim.db.goals[current]
	return _voyage if sim.voyages.is_open() else null


func process() -> void:
	while current < sim.db.goals.size():
		var goal := active()
		if not is_met(goal.condition):
			return
		current += 1
		var reward := sim.db.cost(goal.reward)
		for item in reward:
			sim.economy.refund(item, reward[item])
		sim.goal_completed.emit(goal, reward)


## Up to two leading digits, so that the number is easy to keep in mind.
static func round_up(value: float) -> int:
	var unit := pow(10.0, maxf(0.0, floorf(log(value) / log(10.0)) - 1.0))
	return int(ceilf(value / unit) * unit)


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
		"voyage":
			done = sim.voyages.progress()
	return Vector2(minf(done, needed), needed)


func _count(predicate: Callable) -> float:
	var total := 0
	for world in sim.worlds:
		if world.colonized:
			for slot in world.slots:
				if predicate.call(slot):
					total += 1
	return total
