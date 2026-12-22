class_name Goals
extends RefCounted
## One visible objective at a time. The chain doubles as the tutorial. Behind its
## end lie records: make more of something per minute than ever before.

## A record asks for this much more than what flows now or ever did.
const RECORD_STEP := 1.5
const RECORD_AGAIN := 1.1
const RECORD_FLOOR := 30.0
## Seconds of the item's flow paid out for a record.
const RECORD_REWARD := 60.0

var sim: Sim
var current: int = 0
## Item id -> most ever made per minute, and the record to break next.
var records: Dictionary = {}
var record: GoalDef = null
var _chain: Array[int] = []


func _init(p_sim: Sim) -> void:
	sim = p_sim


func active() -> GoalDef:
	return sim.db.goals[current] if current < sim.db.goals.size() else record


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
	_process_record()


func _process_record() -> void:
	if record == null:
		_next_record(-1)
	elif not _is_wanted(sim.db.item(record.condition["item"]).index):
		_next_record(-1)
	elif is_met(record.condition):
		var beaten := record
		var item := sim.db.item(beaten.condition["item"]).index
		var reward := {item: roundf(sim.economy.flow[item] * RECORD_REWARD)}
		sim.economy.refund(item, reward[item])
		sim.surge.grant(1)
		records[beaten.condition["item"]] = beaten.condition["count"]
		_next_record(item)
		sim.goal_completed.emit(beaten, reward)


## The records go round everything that is made for its own sake.
func _next_record(after: int) -> void:
	record = null
	var count := sim.db.items.size()
	for i in range(1, count + 1):
		var item := sim.db.items[posmod(after + i, count)]
		if item.tier in [2, 3] and sim.economy.flow[item.index] > 0.01 and _is_wanted(item.index):
			var most := maxf(sim.economy.flow[item.index] * 60.0 * RECORD_STEP, float(records.get(item.id, 0)) * RECORD_AGAIN)
			set_record(item.id, _round_up(maxf(RECORD_FLOOR, most)))
			return


## Things nobody uses fill the stores and stop flowing: no record in them.
func _is_wanted(item: int) -> bool:
	return sim.research.is_running() or _launch_chain().has(item)


## Everything a launch is made of, down to the ore.
func _launch_chain() -> Array[int]:
	if _chain.is_empty():
		_chain.assign(sim.db.recipe("launch").input_items.keys())
		var next := 0
		while next < _chain.size():
			for recipe in sim.db.recipes:
				if recipe.main_output() == _chain[next]:
					for input: int in recipe.input_items:
						if not _chain.has(input):
							_chain.append(input)
			next += 1
	return _chain


func set_record(item: String, per_minute: int) -> void:
	record = GoalDef.new()
	record.id = "record"
	record.condition = {"type": "flow", "item": item, "count": per_minute}


## Up to two leading digits, so that the number is easy to keep in mind.
static func _round_up(value: float) -> int:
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
		"flow":
			done = sim.economy.flow[sim.db.item(condition["item"]).index] * 60.0
	return Vector2(minf(done, needed), needed)


func _count(predicate: Callable) -> float:
	var total := 0
	for world in sim.worlds:
		if world.colonized:
			for slot in world.slots:
				if predicate.call(slot):
					total += 1
	return total
