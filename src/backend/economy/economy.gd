class_name Economy
extends RefCounted
## Turns the buildings of every world into the flat arrays of the native solver
## and keeps the per-world stockpiles.

const FLOW_BLEND := 0.12

var sim: Sim
var db: GameDB
var item_count: int
var world_count: int
## Extra cells after the stockpiles: research cycles done and dyson parts laid.
var research_cell: int
var dyson_cell: int

var native: RefCounted
## Machines in solver order.
var machine_slots: Array[SlotState] = []
var machine_worlds: PackedInt32Array = []

var power_supply: PackedFloat64Array = []
var power_demand: PackedFloat64Array = []
## Smoothed production per item over all worlds, items per second.
var flow: PackedFloat64Array = []
## Smoothed production / consumption per cell, items per second.
var made: PackedFloat64Array = []
var used: PackedFloat64Array = []

var _static_rates: PackedFloat64Array = []
var _draw: PackedFloat64Array = []
var _capacity: PackedFloat64Array = []
## Per world, what spare beamed power adds to every machine (0.4 = +40%).
var _beam: PackedFloat64Array = []


func _init(p_sim: Sim) -> void:
	sim = p_sim
	db = sim.db
	item_count = db.items.size()
	world_count = db.worlds.size()
	research_cell = item_count * world_count
	dyson_cell = research_cell + 1
	native = ClassDB.instantiate(&"BulkEconomySolver")
	assert(native != null, "bulk_economy extension is missing: build gdextension/ first")
	_capacity.resize(dyson_cell + 1)
	_beam.resize(world_count)
	made.resize(dyson_cell + 1)
	used.resize(dyson_cell + 1)
	flow.resize(item_count)
	power_supply.resize(world_count)
	power_demand.resize(world_count)
	var stock := PackedFloat64Array()
	stock.resize(dyson_cell + 1)
	set_stocks(stock)


func cell(world: int, item: int) -> int:
	return world * item_count + item


func set_stocks(stock: PackedFloat64Array) -> void:
	_update_capacity()
	native.set_cells(stock, _capacity)


func stock(world: int, item: int) -> float:
	return native.get_stock(cell(world, item))


func home_stock(item: int) -> float:
	return native.get_stock(cell(Sim.HOME, item))


func add(world: int, item: int, amount: float) -> float:
	return native.add_stock(cell(world, item), amount)


## Gives back what was paid, or hands over what was promised, even if the store
## is full: it simply stays over the brim until used.
func refund(item: int, amount: float) -> void:
	native.refund_stock(cell(Sim.HOME, item), amount)


func take(world: int, item: int, amount: float) -> float:
	return native.take_stock(cell(world, item), amount)


func capacity(world: int) -> float:
	return _capacity[cell(world, 0)]


func _update_capacity() -> void:
	var base := db.balance.base_storage * sim.mods.mul("storage")
	for w in world_count:
		var depots := 0
		for slot in sim.worlds[w].slots:
			if slot.building == "depot":
				depots += slot.level
		var cap := base * (1.0 + depots * db.balance.depot_storage)
		for i in item_count:
			_capacity[cell(w, i)] = cap
	_capacity[research_cell] = sim.research.cycles_needed()
	_capacity[dyson_cell] = sim.dyson.parts_needed()


## Rebuilds machines after any structural change (build, move, recipe, tech...).
func rebuild() -> void:
	var previous := PackedFloat64Array()
	var previous_flow := PackedFloat64Array()
	if not machine_slots.is_empty():
		previous = native.get_utilization()
		previous_flow = native.get_availability()

	_update_capacity()
	native.set_capacity(_capacity)

	var worlds := PackedInt32Array()
	var in_ptr := PackedInt32Array([0])
	var in_cell := PackedInt32Array()
	var in_qty := PackedFloat64Array()
	var out_ptr := PackedInt32Array([0])
	var out_cell := PackedInt32Array()
	var out_qty := PackedFloat64Array()
	var carried := PackedFloat64Array()
	var carried_flow := PackedFloat64Array()
	var slots: Array[SlotState] = []
	_static_rates = PackedFloat64Array()
	_draw = PackedFloat64Array()

	for world in sim.worlds:
		_update_boosts(world)
		_beam[world.index] = _spare_beam(world)
		var world_bonus := _world_bonus(world)
		for slot in world.slots:
			var old_machine := slot.machine
			slot.machine = -1
			if slot.building == "" or slot.building == "solar":
				continue
			var def := db.building(slot.building)
			var inputs := inputs_of(slot)
			var outputs := outputs_of(world, slot)
			for item in inputs:
				in_cell.append(cell(world.index, item))
				in_qty.append(inputs[item])
			for target in outputs:
				out_cell.append(target)
				out_qty.append(outputs[target])
			in_ptr.append(in_cell.size())
			out_ptr.append(out_cell.size())
			worlds.append(world.index)
			_static_rates.append(_rate_of(world, slot, world_bonus))
			_draw.append(def.power_draw * slot.level * sim.mods.mul("power.draw"))
			slot.machine = slots.size()
			slots.append(slot)
			var known := old_machine >= 0 and old_machine < previous.size()
			carried.append(previous[old_machine] if known else 0.0)
			carried_flow.append(previous_flow[old_machine] if known else 0.0)

	machine_slots = slots
	machine_worlds = worlds
	native.set_machines(worlds, in_ptr, in_cell, in_qty, out_ptr, out_cell, out_qty)
	native.set_power_supply(power_supply)
	native.set_utilization(carried)
	native.set_availability(carried_flow)
	refresh_rates()
	refresh_power()


## What the sphere sends beyond the needs of a world drives its machines harder.
## Counts what they draw at full load, so that it only changes with the buildings.
func _spare_beam(world: WorldState) -> float:
	var sent := sim.dyson.power_per_world()
	if sent <= 0.0 or not world.colonized:
		return 0.0
	var spare := world.def.base_power + sent
	for slot in world.slots:
		if slot.building == "solar":
			spare += db.building("solar").power_supply * slot.level * world.def.solar * sim.mods.mul("solar") * slot.boost
		elif slot.building == "reactor":
			spare += db.building("reactor").power_supply * slot.level * float(world.def.traits.get("reactor", 1.0))
		elif slot.building != "":
			spare -= db.building(slot.building).power_draw * slot.level * sim.mods.mul("power.draw")
	return db.balance.beam_rate * clampf(spare, 0.0, sent) / 100.0


func beam_bonus(world: int) -> float:
	return _beam[world]


## What rings and lit stars add everywhere.
func glory() -> float:
	return db.balance.ring_rate * sim.dyson.rings + db.balance.star_rate * sim.voyages.launched


## All that the sphere, its rings and the stars add to the machines of a world.
func sphere_bonus(world: int) -> float:
	return (1.0 + _beam[world]) * (1.0 + glory()) - 1.0


## Applies temporary effects (surges, alignments, stuns) on top of static rates.
func refresh_rates() -> void:
	var rates := _static_rates.duplicate()
	var boosts := PackedFloat64Array()
	for world in sim.worlds:
		boosts.append(boost_of(world))
	for m in rates.size():
		rates[m] *= boosts[machine_worlds[m]]
		if machine_slots[m].stunned_until > sim.tick:
			rates[m] = 0.0
	native.set_rates(rates, _draw)


## What a surge and an alignment multiply on this world right now; they stack.
func boost_of(world: WorldState) -> float:
	var boost := 1.0
	# Taken off by the settlement that ends it, not in between: a game loaded just
	# before that has the same rates as the one that was saved.
	if world.surge_until > 0:
		boost *= db.balance.surge_power
	if world.aligned:
		boost *= db.balance.syzygy_power + sim.mods.add("syzygy.power")
	return boost


func refresh_power() -> void:
	var utilization: PackedFloat64Array = native.get_utilization()
	var shared_supply := sim.dyson.power_per_world()
	var solar_def := db.building("solar")
	var reactor_def := db.building("reactor")
	var solar_power := sim.mods.mul("solar") * sim.events.sunlight()
	for world in sim.worlds:
		var supply := 0.0
		if world.colonized:
			supply = world.def.base_power + shared_supply
			var sunlight := world.def.solar * solar_power
			for slot in world.slots:
				if slot.building == "solar":
					supply += solar_def.power_supply * slot.level * sunlight * slot.boost
				elif slot.building == "reactor" and slot.machine >= 0:
					supply += reactor_def.power_supply * slot.level * utilization[slot.machine] * float(world.def.traits.get("reactor", 1.0))
		power_supply[world.index] = supply
	native.set_power_supply(power_supply)


## Called on every settle boundary; keeps smoothed flows for goals, events and UI.
func sample(seconds: float) -> void:
	made = native.blend_rates(made, false, seconds, FLOW_BLEND)
	used = native.blend_rates(used, true, seconds, FLOW_BLEND)
	native.clear_interval()
	flow = native.sum_by_item(made.slice(0, research_cell), item_count)
	power_demand = native.get_power_demand()


func inputs_of(slot: SlotState) -> Dictionary:
	if slot.building == "lab":
		return sim.research.lab_inputs()
	if slot.recipe == "":
		return {}
	return db.recipe(slot.recipe).input_items


## {cell: amount} because labs and launchers fill cells that are not stockpiles.
func outputs_of(world: WorldState, slot: SlotState) -> Dictionary:
	match slot.building:
		"miner":
			return {cell(world.index, slot.deposit): 1.0}
		"lab":
			return {research_cell: 1.0}
		"launcher":
			return {dyson_cell: 1.0}
	var result := {}
	if slot.recipe != "":
		var outputs := db.recipe(slot.recipe).output_items
		for item: int in outputs:
			result[cell(world.index, item)] = outputs[item]
	return result


## The item a building hands to its neighbours, or -1.
func product_of(slot: SlotState) -> int:
	if slot.building == "miner":
		return slot.deposit
	return db.recipe(slot.recipe).main_output() if slot.recipe != "" else -1


func accepts(slot: SlotState, item: int) -> bool:
	if item < 0 or slot.building == "":
		return false
	if slot.building == "lab":
		return db.items[item].tier == 4
	return slot.recipe != "" and db.recipe(slot.recipe).input_items.has(item)


## Item flowing through the pipe between two neighbours, or -1 when unrelated.
func pipe_item(a: SlotState, b: SlotState) -> int:
	var from_a := product_of(a)
	if accepts(b, from_a):
		return from_a
	var from_b := product_of(b)
	return from_b if accepts(a, from_b) else -1


func _update_boosts(world: WorldState) -> void:
	var pipe_bonus := db.balance.adjacency_bonus * sim.mods.mul("adjacency")
	for i in world.slots.size():
		var slot := world.slots[i]
		slot.pipes = PackedInt32Array()
		slot.boost = 1.0
		if slot.is_empty():
			continue
		for n in [world.left_of(i), world.right_of(i)]:
			var other := world.slots[n]
			if n == i or other.is_empty():
				continue
			if other.building == "amplifier" and slot.building != "amplifier":
				slot.boost += amplifier_bonus(other.level)
			elif pipe_item(slot, other) >= 0:
				slot.boost += pipe_bonus
				slot.pipes.append(n)


func amplifier_bonus(level: int) -> float:
	return db.balance.amplifier_bonus + db.balance.amplifier_growth * (level - 1)


func _world_bonus(world: WorldState) -> Dictionary:
	var kinds := {}
	for slot in world.slots:
		if slot.building != "":
			kinds[slot.building] = kinds.get(slot.building, 0) + 1
	return {
		"all": (1.0 + sim.mods.add("all_trades") * kinds.size()) * (1.0 + _beam[world.index]),
		"kinds": kinds,
	}


func _rate_of(world: WorldState, slot: SlotState, bonus: Dictionary) -> float:
	var seconds := 1.0
	if slot.building == "lab":
		if not sim.research.is_running():
			return 0.0
		seconds = db.recipe("research").seconds
	elif slot.building == "launcher":
		seconds = db.recipe("launch").seconds
	elif slot.building == "miner":
		seconds = db.recipe("mine").seconds
	elif slot.recipe != "":
		seconds = db.recipe(slot.recipe).seconds
	elif slot.building == "smelter" or slot.building == "assembler":
		return 0.0
	var same: int = bonus["kinds"][slot.building]
	var rate := slot.level / seconds
	rate *= sim.mods.mul("rate." + slot.building) * sim.mods.mul("rate.all")
	rate *= float(world.def.traits.get(slot.building, 1.0))
	rate *= slot.boost
	rate *= bonus["all"]
	rate *= 1.0 + sim.mods.add("specialist") * (same - 1)
	rate *= 1.0 + sim.mods.add("dyson.rate") * sim.dyson.panels
	rate *= 1.0 + glory()
	if slot.building == "miner":
		rate *= world.def.richness
	return rate


## Cycles per second of a slot without surges and alignments.
func static_rate(slot: SlotState) -> float:
	return _static_rates[slot.machine] if slot.machine >= 0 else 0.0


## Nominal cycles per second of a slot, including temporary effects.
func nominal_rate(world: int, slot: SlotState) -> float:
	if slot.machine < 0:
		return 0.0
	return _static_rates[slot.machine] * boost_of(sim.worlds[world])
