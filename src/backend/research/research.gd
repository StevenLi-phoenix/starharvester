class_name Research
extends RefCounted

var sim: Sim
var db: GameDB
## tech id -> times completed (above one only for endless technologies).
var completed: Dictionary = {}
var queue: Array[String] = []
## Cycles already done on technologies that were set aside.
var partial: Dictionary = {}


func _init(p_sim: Sim) -> void:
	sim = p_sim
	db = sim.db


func is_done(id: String) -> bool:
	return completed.has(id) and not db.tech(id).endless


func is_running() -> bool:
	return not queue.is_empty()


func current() -> TechDef:
	return db.tech(queue[0]) if not queue.is_empty() else null


func is_available(id: String) -> bool:
	var tech := db.tech(id)
	if tech == null or is_done(id):
		return false
	for id_before in tech.needs:
		if not completed.has(id_before):
			return false
	return true


## Available once everything already queued is finished.
func can_queue(id: String) -> bool:
	var tech := db.tech(id)
	if tech == null or is_done(id) or queue.has(id):
		return false
	for id_before in tech.needs:
		if not completed.has(id_before) and not queue.has(id_before):
			return false
	return true


## Nothing is queued and only the endless technologies are left: whether to go
## on is a choice, so nobody should stock up for it.
func is_exhausted() -> bool:
	return queue.is_empty() and db.techs.all(func(tech: TechDef) -> bool: return tech.endless or completed.has(tech.id))


func total_cycles(id: String) -> float:
	var tech := db.tech(id)
	return ceilf(tech.cycles * pow(db.balance.endless_growth, completed.get(id, 0))) if tech.endless else float(tech.cycles)


func cycles_needed() -> float:
	return total_cycles(queue[0]) if not queue.is_empty() else 0.0


func cycles_done() -> float:
	return sim.economy.native.get_stock(sim.economy.research_cell) if is_running() else 0.0


func progress() -> float:
	return cycles_done() / cycles_needed() if is_running() else 0.0


func progress_of(id: String) -> float:
	if not queue.is_empty() and queue[0] == id:
		return progress()
	return partial.get(id, 0.0) / total_cycles(id)


func lab_inputs() -> Dictionary:
	var inputs := {}
	if is_running():
		for item in current().pack_items:
			inputs[item] = 1.0
	return inputs


## Packs whose recipe is unlocked: what labs will want next.
func known_packs() -> Dictionary:
	var packs := {}
	for item in db.items:
		if item.tier == 4 and sim.is_recipe_unlocked(item.id):
			packs[item.index] = 1.0
	return packs


func enqueue(id: String) -> bool:
	if not can_queue(id) or queue.size() >= db.balance.research_queue:
		return false
	queue.append(id)
	if queue.size() == 1:
		_load_front()
	sim.research_changed.emit()
	return true


## Puts a technology at the front, keeping progress of the one it replaces.
func prioritise(id: String) -> bool:
	if not is_available(id) or (not queue.is_empty() and queue[0] == id):
		return false
	_store_front()
	queue.erase(id)
	queue.push_front(id)
	while queue.size() > db.balance.research_queue:
		queue.pop_back()
	_load_front()
	sim.research_changed.emit()
	return true


func remove(id: String) -> bool:
	if not queue.has(id):
		return false
	var was_front := queue[0] == id
	if was_front:
		_store_front()
	queue.erase(id)
	# Anything that depended on it can no longer stay queued.
	var kept: Array[String] = []
	var wanted := queue.duplicate()
	queue.clear()
	for other: String in wanted:
		if can_queue(other):
			queue.append(other)
			kept.append(other)
	if was_front:
		_load_front()
	sim.research_changed.emit()
	return true


func process() -> void:
	if queue.is_empty() or cycles_done() < cycles_needed() - 1e-6:
		return
	var id := queue[0]
	queue.pop_front()
	completed[id] = completed.get(id, 0) + 1
	partial.erase(id)
	_load_front()
	sim.on_tech_completed(id)


func _store_front() -> void:
	if not queue.is_empty():
		partial[queue[0]] = cycles_done()


func _load_front() -> void:
	var native: RefCounted = sim.economy.native
	var cell := sim.economy.research_cell
	native.take_stock(cell, native.get_stock(cell))
	sim.economy.rebuild()
	if not queue.is_empty():
		native.add_stock(cell, partial.get(queue[0], 0.0))
		partial.erase(queue[0])
	sim.mark_dirty()
