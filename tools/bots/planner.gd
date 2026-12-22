class_name BotPlanner
extends RefCounted
## Shared know-how of the balance bots: what is short, and which orders fix it.

var sim: Sim
var db: GameDB
var rng: RandomNumberGenerator
## Raw-material worth of one unit of each item.
var value: PackedFloat64Array = []
var producer: Dictionary = {}


func _init(p_sim: Sim, p_rng: RandomNumberGenerator) -> void:
	sim = p_sim
	db = sim.db
	rng = p_rng
	value.resize(db.items.size())
	for recipe in db.recipes:
		if recipe.main_output() >= 0:
			producer[recipe.main_output()] = recipe
	for item in db.items:
		value[item.index] = _value(item.index)


func _value(item: int) -> float:
	if not producer.has(item):
		return 1.0
	var total := 0.5
	var recipe: RecipeDef = producer[item]
	for input in recipe.input_items:
		total += recipe.input_items[input] * _value(input)
	return total / recipe.output_items[item]


func worth(cost: Dictionary) -> float:
	var total := 0.0
	for item in cost:
		total += cost[item] * value[item]
	return maxf(total, 1.0)


## Seconds until the home stockpile could pay, at current net production.
func wait_for(cost: Dictionary) -> float:
	var longest := 0.0
	for item in cost:
		var lacking: float = cost[item] - sim.economy.home_stock(item)
		for entry in sim.queue.entries:
			lacking += entry.missing(item)
		if lacking > 0.0:
			var rate := sim.economy.made[sim.economy.cell(Sim.HOME, item)] + _arriving(item)
			# Machines that rest because the store is full will start again.
			if sim.economy.home_stock(item) > sim.economy.capacity(Sim.HOME) * 0.9:
				rate = maxf(rate, potential(item))
			longest = maxf(longest, lacking / maxf(rate, 0.001))
	return longest


func potential(item: int) -> float:
	var total := 0.0
	for world in sim.worlds:
		for slot in world.slots:
			if sim.economy.product_of(slot) == item:
				total += sim.economy.nominal_rate(world.index, slot) * (1.0 if slot.building == "miner" else float(db.recipe(slot.recipe).output_items[item]))
	return total * 0.5


func _arriving(item: int) -> float:
	var total := 0.0
	for w in db.worlds.size():
		if w != Sim.HOME and sim.worlds[w].colonized:
			total += maxf(0.0, sim.economy.made[sim.economy.cell(w, item)] - sim.economy.used[sim.economy.cell(w, item)])
	return total


## Output per second each item could reach. Machines that starve count for what
## they really deliver, so a factory far from its ingredients fools nobody.
func capacities() -> PackedFloat64Array:
	var usage: PackedFloat64Array = sim.economy.native.get_utilization()
	var limits: PackedInt32Array = sim.economy.native.get_limits()
	var result := PackedFloat64Array()
	result.resize(db.items.size())
	for world in sim.worlds:
		for slot in world.slots:
			var item := sim.economy.product_of(slot)
			if item >= 0:
				var out := 1.0 if slot.building == "miner" else float(db.recipe(slot.recipe).output_items[item])
				var share := 1.0
				if slot.machine >= 0 and slot.machine < limits.size() and limits[slot.machine] == 1:
					share = clampf(usage[slot.machine] * 1.2, 0.1, 1.0)
				result[item] += sim.economy.nominal_rate(world.index, slot) * out * share
	return result


func lab_rate() -> float:
	var total := 0.0
	for world in sim.worlds:
		for slot in world.slots:
			if slot.building == "lab":
				total += slot.level * slot.boost / db.recipe("research").seconds * sim.mods.mul("rate.lab")
	return total


## Items per second wanted for science, for construction and for the sphere.
## `build_period` is how often the player would like to afford an average upgrade.
func needs(science: float, build_period: float) -> PackedFloat64Array:
	var need := PackedFloat64Array()
	need.resize(db.items.size())
	if science_left():
		for pack in sim.research.known_packs():
			_demand(need, pack, science)
	var basket := construction_basket()
	for item: int in basket:
		_demand(need, item, basket[item] / build_period)
	if sim.is_building_unlocked("launcher") and not sim.dyson.is_complete():
		var rate := panel_rate()
		for item: int in db.recipe("launch").input_items:
			_demand(need, item, rate * db.recipe("launch").input_items[item])
	return need


func science_left() -> bool:
	if not sim.research.queue.is_empty():
		return true
	for tech in db.techs:
		if sim.research.can_queue(tech.id) and not tech.endless:
			return true
	return false


## Parts per second that would close the open panel in about a minute.
func panel_rate() -> float:
	return sim.dyson.parts_needed() / 60.0


## Average price of the next upgrades and of a ship.
func construction_basket() -> Dictionary:
	var basket := {}
	var count := 0
	for world in sim.worlds:
		if world.colonized:
			for i in world.slots.size():
				if world.slots[i].is_empty() or world.slots[i].building in ["solar", "lab"]:
					continue
				var cost := sim.upgrade_cost(world.index, i)
				if not cost.is_empty():
					count += 1
					for item: int in cost:
						basket[item] = basket.get(item, 0.0) + cost[item]
	for item: int in basket:
		basket[item] /= count
	if not sim.fleet.links.is_empty() and sim.fleet.ships.size() < 50:
		var ship := sim.fleet.next_ship_cost()
		for item: int in ship:
			basket[item] = basket.get(item, 0.0) + ship[item] * 0.5
	if basket.is_empty() and colonies_left():
		basket = {db.item("plate").index: 20.0, db.item("wire").index: 15.0}
	for world in sim.worlds:
		if sim.can_colonize(world.index):
			var cost := db.cost(world.def.cost)
			for item: int in cost:
				basket[item] = basket.get(item, 0.0) + cost[item] * 0.4
	return basket


func colonies_left() -> bool:
	return sim.colony_count() < db.worlds.size()


func _demand(need: PackedFloat64Array, item: int, rate: float) -> void:
	need[item] += rate
	if producer.has(item):
		var recipe: RecipeDef = producer[item]
		if not sim.is_recipe_unlocked(recipe.id):
			return
		for input in recipe.input_items:
			_demand(need, input, rate * recipe.input_items[input] / recipe.output_items[item])


## Orders that would raise production of an item: [{order, gain, cost}].
func ways_to_make(item: int) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	var is_raw := not producer.has(item)
	var recipe: RecipeDef = null if is_raw else producer[item]
	if not is_raw and not sim.is_recipe_unlocked(recipe.id):
		return options
	var building := "miner" if is_raw else recipe.building
	for world in sim.worlds:
		if not world.colonized:
			continue
		for i in world.slots.size():
			var slot := world.slots[i]
			if sim.queue.at_slot(world.index, i) != null:
				continue
			if sim.economy.product_of(slot) == item:
				var cost := sim.upgrade_cost(world.index, i)
				if not cost.is_empty():
					options.append({"kind": "upgrade", "world": world.index, "slot": i, "cost": cost,
						"gain": sim.economy.nominal_rate(world.index, slot) / slot.level})
			elif slot.is_empty() and (slot.deposit >= 0) == is_raw and (not is_raw or slot.deposit == item):
				options.append({"kind": "build", "world": world.index, "slot": i, "building": building,
					"recipe": "" if is_raw else recipe.id, "cost": sim.build_cost(building),
					"gain": _site_quality(world, i, building, recipe)})
	return options


func _site_quality(world: WorldState, slot: int, building: String, recipe: RecipeDef) -> float:
	var seconds := db.recipe("mine").seconds if recipe == null else recipe.seconds
	var quality := float(world.def.traits.get(building, 1.0)) / seconds
	if recipe == null:
		return quality * world.def.richness
	var probe := SlotState.new()
	probe.building = building
	probe.recipe = recipe.id
	probe.level = 1
	for n in [world.left_of(slot), world.right_of(slot)]:
		if n != slot and sim.economy.pipe_item(probe, world.slots[n]) >= 0:
			quality *= 1.0 + db.balance.adjacency_bonus * sim.mods.mul("adjacency")
	# Prefer places that already have the ingredients.
	for input in recipe.input_items:
		var cell := sim.economy.cell(world.index, input)
		if sim.economy.made[cell] > 0.01:
			quality *= 1.35
		elif world.index != Sim.HOME and sim.economy.native.get_stock(cell) < 1.0:
			quality *= 0.6
	return quality


func execute(option: Dictionary) -> bool:
	match option["kind"]:
		"build":
			return sim.build(option["world"], option["slot"], option["building"], option.get("recipe", "")) != null
		"upgrade":
			return sim.upgrade(option["world"], option["slot"]) != null
	return false


## Every order that is legal right now and payable within `patience` seconds.
func legal_orders(patience: float) -> Array[Dictionary]:
	var orders: Array[Dictionary] = []
	for world in sim.worlds:
		if world.colonized:
			for i in world.slots.size():
				if sim.queue.at_slot(world.index, i) != null:
					continue
				var slot := world.slots[i]
				if slot.is_empty():
					for def in sim.buildable(world.index, i):
						var cost := sim.build_cost(def.id)
						if wait_for(cost) <= patience:
							orders.append({"kind": "build", "world": world.index, "slot": i, "building": def.id, "cost": cost})
				else:
					var cost := sim.upgrade_cost(world.index, i)
					if not cost.is_empty() and wait_for(cost) <= patience:
						orders.append({"kind": "upgrade", "world": world.index, "slot": i, "cost": cost})
		elif sim.can_colonize(world.index):
			var cost := db.cost(world.def.cost)
			if wait_for(cost) <= patience:
				orders.append({"kind": "colony", "world": world.index, "cost": cost})
	if not sim.fleet.links.is_empty() and wait_for(sim.fleet.next_ship_cost()) <= patience:
		orders.append({"kind": "ship", "cost": sim.fleet.next_ship_cost()})
	if sim.research.queue.size() < db.balance.research_queue:
		for tech in db.techs:
			if sim.research.can_queue(tech.id):
				orders.append({"kind": "tech", "tech": tech.id, "cost": {}})
	return orders
