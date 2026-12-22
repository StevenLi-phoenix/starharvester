class_name SaveCodec
extends RefCounted
## Sim <-> plain dictionary. Everything is keyed by id, never by index, so
## definitions can be added or reordered without breaking old saves.

const VERSION := 1


static func encode(sim: Sim) -> Dictionary:
	var worlds := {}
	var native: RefCounted = sim.economy.native
	for world in sim.worlds:
		var slots := []
		for slot in world.slots:
			slots.append({} if slot.is_empty() else {
				"building": slot.building,
				"level": slot.level,
				"recipe": slot.recipe,
				"invested": _by_id(sim.db, slot.invested),
				"stunned": slot.stunned_until,
			})
		var stock := {}
		for item in sim.db.items:
			var amount := sim.economy.stock(world.index, item.index)
			if amount > 0.0:
				stock[item.id] = amount
		worlds[world.def.id] = {
			"colonized": world.colonized,
			"launch": world.launch_tick,
			"landing": world.landing_tick,
			"surge": world.surge_until,
			"slots": slots,
			"stock": stock,
		}

	var ships := []
	for ship in sim.fleet.ships:
		ships.append({
			"id": ship.id,
			"link": ship.link,
			"state": ship.state,
			"from": sim.db.worlds[ship.from].id,
			"to": sim.db.worlds[ship.to].id,
			"depart": ship.depart_tick,
			"event": ship.event_tick,
			"start": [ship.start.x, ship.start.y],
			"end": [ship.end.x, ship.end.y],
			"cargo": _by_id(sim.db, ship.cargo),
			"boosted": ship.boosted,
			"waited": ship.waited,
		})
	var links := []
	for link in sim.fleet.links:
		links.append({
			"a": sim.db.worlds[link.a].id,
			"b": sim.db.worlds[link.b].id,
			"fill": link.fill,
			"backlog": link.backlog,
		})
	var blueprints := []
	for entry in sim.queue.entries:
		blueprints.append({
			"id": entry.id,
			"kind": entry.kind,
			"world": sim.db.worlds[entry.world].id if entry.world >= 0 else "",
			"slot": entry.slot,
			"building": entry.building,
			"recipe": entry.recipe,
			"link": entry.link,
			"cost": _by_id(sim.db, entry.cost),
			"paid": _by_id(sim.db, entry.paid),
		})
	var doctrines := {}
	for tier: int in sim.doctrines:
		doctrines[str(tier)] = sim.doctrines[tier]

	return {
		"version": VERSION,
		"tick": sim.tick,
		"rng": [str(sim.rng.seed), str(sim.rng.state)],
		"worlds": worlds,
		"ships": ships,
		"links": links,
		"blueprints": blueprints,
		"next_ids": [sim.fleet._next_id, sim.queue._next_id],
		"research": {
			"completed": sim.research.completed.duplicate(),
			"queue": Array(sim.research.queue),
			"partial": sim.research.partial.duplicate(),
			"cycles": sim.research.cycles_done(),
		},
		"doctrines": doctrines,
		"dyson": {"panels": sim.dyson.panels, "parts": sim.dyson.parts_done()},
		"surge": {"charges": sim.surge.charges, "progress": sim.surge.charge_progress},
		"events": sim.events.to_dict(),
		"goal": sim.goals.active().id if sim.goals.active() != null else "",
		"stats": sim.stats.duplicate(),
		"won": sim.won_tick,
		"flows": {
			"made": Array(sim.economy.made),
			"used": Array(sim.economy.used),
			"utilization": Array(native.get_utilization()),
			"availability": Array(native.get_availability()),
			"interval": [Array(native.get_interval_produced()), Array(native.get_interval_consumed())] if sim.tick % Sim.SETTLE != 0 else [],
		},
	}


## Returns null when the data cannot be understood.
static func decode(data: Dictionary, db: GameDB = null) -> Sim:
	data = SaveMigrator.migrate(data)
	if data.is_empty():
		return null
	var sim := Sim.new(db)
	db = sim.db
	sim.tick = int(data["tick"])
	sim.rng.seed = int(data["rng"][0])
	sim.rng.state = int(data["rng"][1])

	var research: Dictionary = data["research"]
	for id: String in research["completed"]:
		if db.tech(id) != null:
			sim.research.completed[id] = int(research["completed"][id])
	for id: String in research["partial"]:
		if db.tech(id) != null:
			sim.research.partial[id] = float(research["partial"][id])
	for tier: String in data["doctrines"]:
		if db.doctrine(data["doctrines"][tier]) != null:
			sim.doctrines[int(tier)] = data["doctrines"][tier]
	sim.dyson.panels = int(data["dyson"]["panels"])
	sim.won_tick = int(data["won"])
	sim.refresh_unlocks()

	var stock := PackedFloat64Array()
	stock.resize(sim.economy.dyson_cell + 1)
	for id: String in data["worlds"]:
		var def := db.world(id)
		if def == null:
			continue
		var saved: Dictionary = data["worlds"][id]
		var world := sim.worlds[def.index]
		world.colonized = saved["colonized"]
		world.launch_tick = int(saved["launch"])
		world.landing_tick = int(saved["landing"])
		world.surge_until = int(saved["surge"])
		for item_id: String in saved["stock"]:
			if db.item(item_id) != null:
				stock[sim.economy.cell(def.index, db.item(item_id).index)] = float(saved["stock"][item_id])
		for i in mini(world.slots.size(), saved["slots"].size()):
			var entry: Dictionary = saved["slots"][i]
			if entry.is_empty() or db.building(entry["building"]) == null:
				continue
			var slot := world.slots[i]
			slot.building = entry["building"]
			slot.level = int(entry["level"])
			slot.recipe = entry["recipe"] if db.recipe(entry["recipe"]) != null else ""
			slot.invested = _by_index(db, entry["invested"])
			slot.stunned_until = int(entry["stunned"])
	for id: String in research["queue"]:
		if sim.research.can_queue(id):
			sim.research.queue.append(id)
	stock[sim.economy.research_cell] = float(research["cycles"]) if sim.research.is_running() else 0.0
	stock[sim.economy.dyson_cell] = float(data["dyson"]["parts"])

	for entry: Dictionary in data["links"]:
		var a := db.world(entry["a"])
		var b := db.world(entry["b"])
		if a == null or b == null:
			continue
		var link := FleetLink.new()
		link.a = a.index
		link.b = b.index
		link.fill = float(entry["fill"])
		link.backlog = float(entry["backlog"])
		sim.fleet.links.append(link)
	for entry: Dictionary in data["ships"]:
		_decode_ship(sim, entry)
	for entry: Dictionary in data["blueprints"]:
		_decode_blueprint(sim, entry)
	sim.fleet._next_id = int(data["next_ids"][0])
	sim.queue._next_id = int(data["next_ids"][1])

	sim.surge.charges = int(data["surge"]["charges"])
	sim.surge.charge_progress = float(data["surge"]["progress"])
	sim.events.from_dict(data["events"])
	sim.goals.current = _goal_index(db, data["goal"])
	for key: String in data["stats"]:
		sim.stats[key] = int(data["stats"][key])

	sim.economy.set_stocks(stock)
	_restore_flows(sim, data["flows"])
	sim.rebuild()
	var utilization: Array = data["flows"]["utilization"]
	if utilization.size() == sim.economy.machine_slots.size():
		sim.economy.native.set_utilization(PackedFloat64Array(utilization))
		sim.economy.native.set_availability(PackedFloat64Array(data["flows"].get("availability", utilization)))
	var interval: Array = data["flows"].get("interval", [])
	if interval.size() == 2 and interval[0].size() == sim.economy.dyson_cell + 1:
		sim.economy.native.set_interval(PackedFloat64Array(interval[0]), PackedFloat64Array(interval[1]))
	sim.economy.refresh_power()
	sim.queue.update_reserve()
	return sim


static func _restore_flows(sim: Sim, flows: Dictionary) -> void:
	var made: Array = flows["made"]
	var used: Array = flows["used"]
	if made.size() != sim.economy.made.size():
		return
	sim.economy.made = PackedFloat64Array(made)
	sim.economy.used = PackedFloat64Array(used)
	sim.economy.flow.fill(0.0)
	for c in sim.economy.research_cell:
		sim.economy.flow[c % sim.economy.item_count] += sim.economy.made[c]


static func _decode_ship(sim: Sim, entry: Dictionary) -> void:
	var from := sim.db.world(entry["from"])
	var to := sim.db.world(entry["to"])
	if from == null or to == null:
		return
	var ship := Ship.new()
	ship.id = int(entry["id"])
	ship.link = int(entry["link"]) if int(entry["link"]) < sim.fleet.links.size() else -1
	ship.state = int(entry["state"]) as Ship.State
	ship.from = from.index
	ship.to = to.index
	ship.depart_tick = int(entry["depart"])
	ship.event_tick = int(entry["event"])
	ship.start = Vector2(entry["start"][0], entry["start"][1])
	ship.end = Vector2(entry["end"][0], entry["end"][1])
	ship.cargo = _by_index(sim.db, entry["cargo"])
	ship.boosted = entry["boosted"]
	ship.waited = float(entry["waited"])
	sim.fleet.ships.append(ship)
	for item in ship.cargo:
		sim.fleet._in_transit[ship.to * sim.db.items.size() + item] += ship.cargo[item]


static func _decode_blueprint(sim: Sim, entry: Dictionary) -> void:
	var blueprint := Blueprint.new()
	blueprint.id = int(entry["id"])
	blueprint.kind = int(entry["kind"]) as Blueprint.Kind
	blueprint.world = sim.db.world(entry["world"]).index if sim.db.world(entry["world"]) != null else -1
	blueprint.slot = int(entry["slot"])
	blueprint.building = entry["building"]
	blueprint.recipe = entry["recipe"]
	blueprint.link = int(entry["link"])
	blueprint.cost = _by_index(sim.db, entry["cost"])
	blueprint.paid = _by_index(sim.db, entry["paid"])
	sim.queue.entries.append(blueprint)


static func _goal_index(db: GameDB, id: String) -> int:
	for i in db.goals.size():
		if db.goals[i].id == id:
			return i
	return db.goals.size()


static func _by_id(db: GameDB, amounts: Dictionary) -> Dictionary:
	var result := {}
	for item: int in amounts:
		result[db.items[item].id] = amounts[item]
	return result


static func _by_index(db: GameDB, amounts: Dictionary) -> Dictionary:
	var result := {}
	for id: String in amounts:
		if db.item(id) != null:
			result[db.item(id).index] = float(amounts[id])
	return result


## JSON turns every number into a float; put the listed fields back to int.
static func ints(data: Dictionary, keys: Array) -> Dictionary:
	var result := data.duplicate(true)
	for key: String in keys:
		if result.has(key):
			result[key] = int(result[key])
	return result
