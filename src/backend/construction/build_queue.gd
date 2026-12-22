class_name BuildQueue
extends RefCounted
## Ordered blueprints. Earlier ones are fed first. Machines on the home world
## leave them most of any material they wait for, but never stand still for them.

## Share of a wanted material that machines may not touch in one tick. Over one
## settlement this gives blueprints about 70% of what comes in.
const HELD := 0.9

var sim: Sim
var entries: Array[Blueprint] = []
var _next_id: int = 1


func _init(p_sim: Sim) -> void:
	sim = p_sim


func limit() -> int:
	return sim.db.balance.blueprint_limit + int(sim.mods.add("blueprints"))


func is_full() -> bool:
	return entries.size() >= limit()


func at_slot(world: int, slot: int) -> Blueprint:
	for entry in entries:
		if entry.world == world and entry.slot == slot and entry.kind <= Blueprint.Kind.UPGRADE:
			return entry
	return null


func for_colony(world: int) -> Blueprint:
	for entry in entries:
		if entry.kind == Blueprint.Kind.COLONY and entry.world == world:
			return entry
	return null


func pending_ships() -> int:
	var total := 0
	for entry in entries:
		if entry.kind == Blueprint.Kind.SHIP:
			total += 1
	return total


## True when the home stockpile can pay for this right now, after older blueprints.
func affordable(cost: Dictionary) -> bool:
	for item in cost:
		var free := sim.economy.home_stock(item)
		for entry in entries:
			free -= entry.missing(item)
		if free < cost[item]:
			return false
	return true


## Pays at once when possible, otherwise leaves a blueprint. Null if refused.
func submit(entry: Blueprint) -> Blueprint:
	if is_full() and not affordable(entry.cost):
		sim.queue_refused.emit()
		return null
	entry.id = _next_id
	_next_id += 1
	entries.append(entry)
	sim.blueprint_added.emit(entry)
	feed()
	return entry


func cancel(id: int) -> bool:
	for entry in entries:
		if entry.id == id:
			entries.erase(entry)
			for item in entry.paid:
				sim.economy.add(Sim.HOME, item, entry.paid[item])
			update_held()
			sim.blueprint_removed.emit(entry, false)
			return true
	return false


func promote(id: int) -> void:
	for entry in entries:
		if entry.id == id:
			entries.erase(entry)
			entries.push_front(entry)
			return


func feed() -> void:
	if entries.is_empty():
		return
	var finished: Array[Blueprint] = []
	for entry in entries:
		for item in entry.cost:
			var need := entry.missing(item)
			if need > 0.0:
				entry.paid[item] = entry.paid.get(item, 0.0) + sim.economy.take(Sim.HOME, item, need)
		if entry.is_paid():
			finished.append(entry)
	for entry in finished:
		entries.erase(entry)
	update_held()
	for entry in finished:
		sim.complete_blueprint(entry)
		sim.blueprint_removed.emit(entry, true)


func update_held() -> void:
	var held := PackedFloat64Array()
	held.resize(sim.economy.dyson_cell + 1)
	for entry in entries:
		for item in entry.cost:
			if entry.missing(item) > 0.0:
				held[sim.economy.cell(Sim.HOME, item)] = HELD
	sim.economy.native.set_held(held)
