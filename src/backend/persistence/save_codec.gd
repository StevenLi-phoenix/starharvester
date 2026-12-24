class_name SaveCodec
extends RefCounted
## Sim <-> plain dictionary. Everything is keyed by id, never by index, so
## definitions can be added or reordered without breaking old saves.

const VERSION := 1


static func encode(sim: Sim) -> Dictionary:
	sim.settle_changes()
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
		var strays := []
		for item in sim.db.items:
			var amount := sim.economy.stock(world.index, item.index)
			if amount > 0.0:
				stock[item.id] = amount
			if sim.fleet.strays.has(world.index * sim.db.items.size() + item.index):
				strays.append(item.id)
		worlds[world.def.id] = {
			"colonized": world.colonized,
			"launch": world.launch_tick,
			"landing": world.landing_tick,
			"surge": world.surge_until,
			"aligned": world.aligned,
			"slots": slots,
			"stock": stock,
			"strays": strays,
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
			"docked": ship.docked_tick,
		})
	var links := []
	for link in sim.fleet.links:
		links.append({
			"a": sim.db.worlds[link.a].id,
			"b": sim.db.worlds[link.b].id,
			"fill": link.fill,
			"backlog": link.backlog,
			"retry": Array(link.retry_tick),
			"offered": Array(link.offered),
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
		"dyson": {"panels": sim.dyson.panels, "rings": sim.dyson.rings, "parts": sim.dyson.parts_done()},
		"surge": {"charges": sim.surge.charges, "progress": sim.surge.charge_progress},
		"events": sim.events.to_dict(),
		"goal": sim.goals.active().id if sim.goals.active() != null else "",
		"voyages": _encode_voyages(sim),
		"stats": sim.stats.duplicate(),
		"won": sim.won_tick,
		"flows": _encode_flows(sim),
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
	sim.dyson.rings = int(data["dyson"].get("rings", 0))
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
		world.aligned = saved.get("aligned", false)
		for item_id: String in saved["stock"]:
			if db.item(item_id) != null:
				stock[sim.economy.cell(def.index, db.item(item_id).index)] = float(saved["stock"][item_id])
		for item_id: String in saved.get("strays", []):
			if db.item(item_id) != null:
				sim.fleet.strays[def.index * db.items.size() + db.item(item_id).index] = true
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
	# Routes are laid out in this order, and the last digits depend on it.
	sim.fleet.strays.sort()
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
		for dock in 2:
			link.retry_tick[dock] = int(entry["retry"][dock])
			link.offered[dock] = float(entry["offered"][dock])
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
	if data["worlds"].values().any(func(saved: Dictionary) -> bool: return saved.has("aligned")):
		sim.events.resume_alignment()
	else:
		sim.events.recall_alignment()
	sim.goals.current = _goal_index(db, data["goal"])
	_decode_voyages(sim, data.get("voyages", {}))
	for key: String in data["stats"]:
		sim.stats[key] = int(data["stats"][key])

	var flows := _decode_flows(sim, data["flows"])
	_restore_loose(sim, flows.get("loose", PackedFloat64Array()))
	for ship in sim.fleet.ships:
		for item: int in ship.cargo:
			sim.economy.native.add_transit(sim.economy.cell(ship.to, item), ship.cargo[item])
	sim.economy.set_stocks(flows["stock"] if _agrees(flows.get("stock", []), stock) else stock)
	_restore_rates(sim, flows)
	sim.rebuild(true)
	_restore_machines(sim, flows)
	_restore_power(sim, flows)
	sim.queue.update_held()
	return sim


## The solver's arrays, bit for bit: numbers written as text lose their last
## digit, and that is enough to make a reloaded game drift from the original.
## The readable parts of the save stay authoritative; these only refine them.
static func _encode_flows(sim: Sim) -> Dictionary:
	var native := sim.economy.native
	var arrays := {
		"stock": native.get_stocks(),
		"made": sim.economy.made,
		"used": sim.economy.used,
		"utilization": native.get_utilization(),
		"availability": native.get_availability(),
		"loose": _loose(sim),
	}
	if sim.tick % Sim.SETTLE != 0:
		arrays["interval_produced"] = native.get_interval_produced()
		arrays["interval_consumed"] = native.get_interval_consumed()
		arrays["power_supply"] = sim.economy.power_supply
	var flows := {"layout": _layout(sim.db)}
	for key: String in arrays:
		if not arrays[key].is_empty():
			flows[key] = Marshalls.raw_to_base64((arrays[key] as PackedFloat64Array).to_byte_array())
	return flows


## Goods that are in no stockpile: in the holds, then paid into blueprints.
static func _loose(sim: Sim) -> PackedFloat64Array:
	var amounts := PackedFloat64Array()
	for pile in _piles(sim):
		for item in sim.db.items.size():
			if pile.has(item):
				amounts.append(pile[item])
	return amounts


static func _restore_loose(sim: Sim, exact: PackedFloat64Array) -> void:
	if not _agrees(exact, _loose(sim)):
		return
	var at := 0
	for pile in _piles(sim):
		for item in sim.db.items.size():
			if pile.has(item):
				pile[item] = exact[at]
				at += 1


static func _piles(sim: Sim) -> Array[Dictionary]:
	var piles: Array[Dictionary] = []
	for ship in sim.fleet.ships:
		piles.append(ship.cargo)
	for entry in sim.queue.entries:
		piles.append(entry.paid)
	return piles


## Which cell means which item on which world; mods may change it.
static func _layout(db: GameDB) -> String:
	var ids := PackedStringArray()
	for item in db.items:
		ids.append(item.id)
	for world in db.worlds:
		ids.append(world.id)
	return ",".join(ids).md5_text()


static func _decode_flows(sim: Sim, saved: Dictionary) -> Dictionary:
	var flows := {}
	if saved.get("layout") != _layout(sim.db):
		return flows
	for key: String in saved:
		if key != "layout":
			flows[key] = Marshalls.base64_to_raw(saved[key]).to_float64_array()
	return flows


static func _encode_voyages(sim: Sim) -> Dictionary:
	var voyages := sim.voyages
	var data := {"launched": voyages.launched, "cargo": {}, "loaded": {}}
	for item: int in voyages.cargo:
		var id := sim.db.items[item].id
		data["cargo"][id] = voyages.cargo[item]
		data["loaded"][id] = voyages.loaded.get(item, 0.0)
	var exact := PackedFloat64Array()
	for table: Dictionary in [voyages.loaded, voyages.best, voyages.steady]:
		for id in Voyages.GOODS:
			exact.append(table.get(sim.db.item(id).index, 0.0))
	data["exact"] = Marshalls.raw_to_base64(exact.to_byte_array())
	return data


static func _decode_voyages(sim: Sim, data: Dictionary) -> void:
	var voyages := sim.voyages
	voyages.launched = int(data.get("launched", 0))
	# In the order of the hold, which the text need not keep.
	for id in Voyages.GOODS:
		if data.get("cargo", {}).has(id) and float(data["cargo"][id]) > 0.0:
			var item := sim.db.item(id).index
			voyages.cargo[item] = float(data["cargo"][id])
			voyages.loaded[item] = float(data["loaded"].get(id, 0.0))
	var exact := Marshalls.base64_to_raw(data.get("exact", "")).to_float64_array()
	if exact.size() != Voyages.GOODS.size() * 3:
		return
	for i in Voyages.GOODS.size():
		var item := sim.db.item(Voyages.GOODS[i]).index
		if voyages.cargo.has(item):
			voyages.loaded[item] = exact[i]
		voyages.best[item] = exact[Voyages.GOODS.size() + i]
		voyages.steady[item] = exact[Voyages.GOODS.size() * 2 + i]


static func _agrees(exact: PackedFloat64Array, readable: PackedFloat64Array) -> bool:
	if exact.size() != readable.size():
		return false
	for i in exact.size():
		if absf(exact[i] - readable[i]) > 1e-6 * maxf(1.0, absf(readable[i])):
			return false
	return true


static func _restore_rates(sim: Sim, flows: Dictionary) -> void:
	var made: PackedFloat64Array = flows.get("made", PackedFloat64Array())
	var used: PackedFloat64Array = flows.get("used", PackedFloat64Array())
	if made.size() != sim.economy.made.size() or used.size() != made.size():
		return
	sim.economy.made = made
	sim.economy.used = used
	sim.economy.flow = sim.economy.native.sum_by_item(made.slice(0, sim.economy.research_cell), sim.economy.item_count)


static func _restore_machines(sim: Sim, flows: Dictionary) -> void:
	var native := sim.economy.native
	var utilization: PackedFloat64Array = flows.get("utilization", PackedFloat64Array())
	var availability: PackedFloat64Array = flows.get("availability", PackedFloat64Array())
	if utilization.size() == sim.economy.machine_slots.size() and availability.size() == utilization.size():
		native.set_utilization(utilization)
		native.set_availability(availability)
	var produced: PackedFloat64Array = flows.get("interval_produced", PackedFloat64Array())
	var consumed: PackedFloat64Array = flows.get("interval_consumed", PackedFloat64Array())
	if produced.size() == sim.economy.dyson_cell + 1 and consumed.size() == produced.size():
		native.set_interval(produced, consumed)


## Reactors run up and down between settlements, but their power is only counted at one.
static func _restore_power(sim: Sim, flows: Dictionary) -> void:
	var supply: PackedFloat64Array = flows.get("power_supply", PackedFloat64Array())
	if supply.size() != sim.economy.power_supply.size():
		sim.economy.refresh_power()
		return
	sim.economy.power_supply = supply
	sim.economy.native.set_power_supply(supply)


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
	ship.docked_tick = int(entry["docked"])
	sim.fleet.ships.append(ship)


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
