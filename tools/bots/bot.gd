class_name Bot
extends RefCounted
## Plays through the public orders of Sim. Three temperaments:
##   novice   acts every few seconds, half at random, ignores layout and shortages;
##            when lost for a while, does what the pointing hand shows
##   normal   follows goals and the visible bottleneck, reacts slowly, no fine tuning
##   expert   the same without delay or doubt: best gain per cost, every surge and comet

var sim: Sim
var plan: BotPlanner
var style: String
var rng := RandomNumberGenerator.new()
var picks: Array
var actions: int = 0
var last_action: float = 0.0
var _next_think: float = 0.0
var _advisor: Advisor
var _missing: float = INF
var _moving_at: float = 0.0
var _science: float = 0.2
## Slot key -> time of its last conversion, so layouts get a chance to settle.
var _converted: Dictionary = {}
var _last_conversion: float = -100.0
const SETTLE_SLOT := 150.0
const SETTLE_ANY := 12.0
## The hand appears after 45 seconds of standing still at the latest.
const LOST := 45.0


func _init(p_sim: Sim, p_style: String, p_seed: int, p_picks: Array = []) -> void:
	sim = p_sim
	style = p_style
	rng.seed = p_seed
	picks = p_picks
	plan = BotPlanner.new(sim, rng)
	_advisor = Advisor.new(sim)


func pace() -> float:
	match style:
		"novice":
			return rng.randf_range(2.5, 7.0)
		"normal":
			return rng.randf_range(2.0, 5.0)
	return 1.0


func think() -> void:
	_tap()
	if sim.time() < _next_think:
		return
	_next_think = sim.time() + pace()
	_catch_events()
	_pick_doctrine()
	var acted := false
	if _is_stuck():
		acted = _follow_goal(true) or _give_up_a_blueprint()
	elif style == "novice" and sim.time() - last_action > LOST:
		acted = _follow_goal(true)
	elif style == "novice" and rng.randf() < 0.5:
		acted = _act_randomly()
	elif style != "novice" and rng.randf() < 0.5 and _follow_goal():
		acted = true
	else:
		acted = _research() or _links() or _colonies() or _power() or _produce()
	if acted:
		actions += 1
		last_action = sim.time()


## All blueprints wait, and for a good while nothing has come in for them.
func _is_stuck() -> bool:
	var missing := 0.0
	for entry in sim.queue.entries:
		for item: int in entry.cost:
			missing += entry.missing(item)
	if not sim.queue.is_full() or missing < _missing - 1.0:
		_missing = missing if sim.queue.is_full() else INF
		_moving_at = sim.time()
	return sim.time() - _moving_at > 90.0


func _give_up_a_blueprint() -> bool:
	_moving_at = sim.time()
	return sim.cancel_blueprint(sim.queue.entries[0].id)


## People look at the goal in the corner and do what it asks for.
func _follow_goal(even_while_building: bool = false) -> bool:
	if sim.goals.active() == null or not (even_while_building or sim.queue.entries.is_empty()):
		return false
	var advice := _advisor.advise()
	match advice.get("do", ""):
		"tap":
			return sim.tap(advice["world"], advice["slot"]) >= 0
		"build":
			return sim.build(advice["world"], advice["slot"], advice["building"], advice["recipe"]) != null
		"upgrade":
			return sim.upgrade(advice["world"], advice["slot"]) != null
		"recipe":
			return sim.set_recipe(advice["world"], advice["slot"], advice["recipe"])
		"move":
			return sim.move(advice["world"], advice["from"], advice["to"])
		"research":
			return sim.research.enqueue(advice["tech"])
		"colonize":
			return sim.colonize(advice["world"]) != null
		"lane":
			return sim.connect_worlds(advice["from"], advice["to"]) >= 0
		"ship":
			return sim.add_ship(advice["link"])
		"clear":
			return sim.demolish(advice["world"], advice["slot"])
		"cancel":
			return sim.cancel_blueprint(sim.queue.at_slot(advice["world"], advice["slot"]).id)
	return false


func _tap() -> void:
	# A person clicks ore while nothing else is affordable at the very start.
	if sim.time() > 240.0:
		return
	for i in sim.worlds[Sim.HOME].slots.size():
		var slot := sim.slot_at(Sim.HOME, i)
		if slot.deposit >= 0 and slot.is_empty() and sim.queue.at_slot(Sim.HOME, i) == null:
			var wanted := "iron_ore" if sim.economy.home_stock(0) <= sim.economy.home_stock(1) * 2.0 + 10.0 else "copper_ore"
			if db_item(slot.deposit) == wanted:
				for n in (1 if style == "novice" else 2):
					sim.tap(Sim.HOME, i)
				return


func db_item(index: int) -> String:
	return sim.db.items[index].id


func _catch_events() -> void:
	var chance := {"novice": 0.25, "normal": 0.6, "expert": 1.0}[style] as float
	if not sim.events.comet.is_empty() and rng.randf() < chance:
		sim.catch_comet()
	if not sim.events.meteors.is_empty():
		for i in sim.events.meteors["rocks"].size():
			if rng.randf() < chance:
				sim.pop_meteor(i)
	if sim.surge.charges > 0 and rng.randf() < chance * 0.5:
		sim.use_surge(_busiest_world())


func _busiest_world() -> int:
	var best := 0
	var most := -1.0
	for world in sim.worlds:
		if world.colonized and world.surge_until <= sim.tick:
			var load := 0.0
			for slot in world.slots:
				load += sim.economy.nominal_rate(world.index, slot) * maxf(1.0, plan.value[sim.economy.product_of(slot)] if sim.economy.product_of(slot) >= 0 else 8.0)
			if load > most:
				most = load
				best = world.index
	return best


func _pick_doctrine() -> void:
	for tier in sim.open_doctrine_tiers():
		var options: Array[String] = []
		for def in sim.db.doctrines:
			if def.tier == tier:
				options.append(def.id)
		# Draw even when the choice is fixed, so that seeds stay comparable.
		var wanted := options[rng.randi() % options.size()]
		for pick: String in picks:
			if options.has(pick):
				wanted = pick
		sim.choose_doctrine(wanted)


func _act_randomly() -> bool:
	var orders := plan.legal_orders(20.0)
	if orders.is_empty():
		return false
	var order: Dictionary = orders[rng.randi() % orders.size()]
	match order["kind"]:
		"build":
			var options := sim.recipes_for(order["building"])
			var recipe := options[rng.randi() % options.size()].id if not options.is_empty() else ""
			return sim.build(order["world"], order["slot"], order["building"], recipe) != null
		"upgrade":
			return sim.upgrade(order["world"], order["slot"]) != null
		"colony":
			return sim.colonize(order["world"]) != null
		"ship":
			return sim.add_ship(rng.randi() % sim.fleet.links.size())
		"tech":
			return sim.research.enqueue(order["tech"])
	return false


# --- the sensible part --------------------------------------------------------

const TECH_ORDER := ["solar", "drill1", "rocketry", "electronics", "surge", "refit1", "cargo1",
	"outer_orbit", "inner_orbit", "smelt1", "metallurgy", "assembly1", "engines1", "scaffold1", "lab1",
	"amplifier", "depot", "belt", "computing", "refit2", "drill2", "solar2", "cargo2", "deep_space",
	"smelt2", "assembly2", "fusion", "engines2", "lab2", "refit3", "surge2", "sails", "launcher",
	"drill3", "swarm2", "beaming", "endless_industry"]


func _research() -> bool:
	if not sim.research.queue.is_empty() and (style != "expert" or sim.research.queue.size() >= 2):
		return false
	if plan.lab_rate() <= 0.0:
		return false
	var options: Array[String] = []
	for id: String in TECH_ORDER:
		var tech := sim.db.tech(id)
		if sim.research.can_queue(id) and _packs_known(id) and (not tech.endless or _advisor.pays_off(tech)):
			options.append(id)
	if options.is_empty():
		return false
	var choice := options[0]
	if style == "normal" and options.size() > 1 and rng.randf() < 0.35:
		choice = options[1]
	return sim.research.enqueue(choice)


func _packs_known(id: String) -> bool:
	for pack in sim.db.tech(id).packs:
		if not sim.is_recipe_unlocked(pack):
			return false
	return true


func _colonies() -> bool:
	for world in sim.worlds:
		if sim.can_colonize(world.index) and plan.wait_for(sim.db.cost(world.def.cost)) < 60.0:
			return sim.colonize(world.index) != null
	return false


func _links() -> bool:
	for world in sim.worlds:
		if world.colonized and world.index != Sim.HOME and sim.fleet.find_link(world.index, _hub(world.index)) < 0:
			return sim.connect_worlds(world.index, _hub(world.index)) >= 0
	if sim.queue.pending_ships() > 0 or sim.fleet.ships.size() >= 60:
		return false
	var worst := -1
	var backlog := 1.2 if style == "expert" else 2.0
	for i in sim.fleet.links.size():
		var link := sim.fleet.links[i]
		if sim.fleet.ships_on(i) == 0 or (link.backlog > backlog and link.fill > 0.6):
			backlog = INF if sim.fleet.ships_on(i) == 0 else link.backlog
			worst = i
			if backlog == INF:
				break
	if worst >= 0 and style != "novice" and _relocate_ship(worst):
		return true
	if worst < 0 or plan.wait_for(sim.fleet.next_ship_cost()) > 45.0:
		return false
	return sim.add_ship(worst)


## A lane that flies half empty can spare a ship.
func _relocate_ship(busy: int) -> bool:
	for i in sim.fleet.links.size():
		if i != busy and sim.fleet.ships_on(i) >= 3 and sim.fleet.links[i].fill < 0.3:
			return sim.remove_ship(i) and sim.add_ship(busy)
	return false


func _hub(world: int) -> int:
	var parent := sim.orrery.parent(world)
	return parent if parent >= 0 and sim.worlds[parent].colonized else Sim.HOME


func _power() -> bool:
	for world in sim.worlds:
		if not world.colonized:
			continue
		var supply := sim.economy.power_supply[world.index]
		if sim.economy.power_demand[world.index] <= supply * 0.97:
			continue
		var options: Array[Dictionary] = []
		for i in world.slots.size():
			var slot := world.slots[i]
			if sim.queue.at_slot(world.index, i) != null:
				if slot.building == "solar" or sim.queue.at_slot(world.index, i).building in ["solar", "reactor"]:
					options.clear()
					break
				continue
			for building in ["solar", "reactor"]:
				var gain := sim.db.building(building).power_supply
				gain *= world.def.solar * sim.mods.mul("solar") if building == "solar" else 1.0
				if slot.building == building:
					var cost := sim.upgrade_cost(world.index, i)
					if not cost.is_empty():
						options.append({"kind": "upgrade", "world": world.index, "slot": i, "cost": cost, "gain": gain})
				elif slot.is_empty() and slot.deposit < 0 and sim.is_building_unlocked(building):
					options.append({"kind": "build", "world": world.index, "slot": i, "building": building, "cost": sim.build_cost(building), "gain": gain})
		if _take_best(options):
			return true
	return false


func _produce() -> bool:
	if sim.queue.is_full():
		return false
	var home := sim.worlds[Sim.HOME]
	# The first lab opens the game; nothing is worth more once packs exist.
	if plan.lab_rate() <= 0.0 and sim.economy.made[sim.economy.cell(Sim.HOME, sim.db.item("red_pack").index)] > 0.0:
		return _more_of("lab") or (home.free_slot() < 0 and _free_a_slot(plan.capacities(), plan.needs(_science, 60.0)))
	var capacity := plan.capacities()
	var labs := plan.lab_rate()
	var need := plan.needs(_science, 30.0 if style == "expert" else 45.0)
	var ranking: Array = []
	for item in need.size():
		if need[item] > 0.0:
			ranking.append([capacity[item] / need[item], item])
	ranking.sort()
	var tightest: float = ranking[0][0] if not ranking.is_empty() else 1.0
	# Raise the science target only when the present one is covered.
	if tightest >= 1.0 and labs >= _science:
		_science *= 1.3
	if plan.science_left() and labs < _science and tightest >= 0.6 and _more_of("lab"):
		return true
	if sim.is_building_unlocked("launcher") and not sim.dyson.is_complete() and _launch_rate() < plan.panel_rate():
		if _more_of("launcher") or (_launch_rate() <= 0.0 and not _is_pending("launcher") and _free_a_slot(capacity, need)):
			return true
	for entry: Array in ranking:
		if entry[0] >= 1.0:
			break
		var ways := plan.ways_to_make(entry[1])
		if _take_best(ways):
			return true
		if style == "novice" and rng.randf() > 0.12:
			break
		if entry[0] < 0.7 and _make_room(entry[1], capacity, need):
			return true
	return _amplify() if style != "novice" else false


func _launch_rate() -> float:
	var rate := 0.0
	for world in sim.worlds:
		for slot in world.slots:
			if slot.building == "launcher":
				rate += sim.economy.nominal_rate(world.index, slot)
	return rate


func _is_pending(building: String) -> bool:
	for entry in sim.queue.entries:
		if entry.building == building:
			return true
	return false


## The machine whose loss hurts least: {world, slot}. What remains of its product
## must still be covered better than `floor_ratio`. Empty if everything matters.
func _least_useful(capacity: PackedFloat64Array, need: PackedFloat64Array, floor_ratio: float) -> Dictionary:
	var best := {}
	var most := floor_ratio
	if sim.time() - _last_conversion < SETTLE_ANY:
		return best
	for world in sim.worlds:
		if not world.colonized:
			continue
		for i in world.slots.size():
			var slot := world.slots[i]
			if slot.is_empty() or slot.deposit >= 0 or sim.queue.at_slot(world.index, i) != null:
				continue
			if sim.time() - float(_converted.get(world.index * 100 + i, -1000.0)) < SETTLE_SLOT:
				continue
			var left := 0.0
			if slot.building == "lab":
				var share := sim.economy.nominal_rate(world.index, slot)
				left = 50.0 if not plan.science_left() else (plan.lab_rate() - share) / maxf(_science, 0.01)
			elif slot.building in ["smelter", "assembler"]:
				var product := sim.economy.product_of(slot)
				if product < 0:
					left = 100.0
				else:
					var share := sim.economy.nominal_rate(world.index, slot) * float(sim.db.recipe(slot.recipe).output_items[product])
					left = 40.0 if need[product] <= 0.0 else minf(40.0, (capacity[product] - share) / need[product])
			# Cheap machines go first when it is otherwise a tie.
			left /= 1.0 + 0.05 * slot.level
			if left > most:
				most = left
				best = {"world": world.index, "slot": i}
	return best


func _free_a_slot(capacity: PackedFloat64Array, need: PackedFloat64Array) -> bool:
	var victim := _least_useful(capacity, need, 0.05)
	return _convert(victim, "") if not victim.is_empty() else false


func _convert(victim: Dictionary, recipe: String) -> bool:
	_last_conversion = sim.time()
	_converted[victim["world"] * 100 + victim["slot"]] = sim.time()
	if recipe != "":
		return sim.set_recipe(victim["world"], victim["slot"], recipe)
	return sim.demolish(victim["world"], victim["slot"])


## Turns a machine nobody needs into one that makes `item`.
func _make_room(item: int, capacity: PackedFloat64Array, need: PackedFloat64Array) -> bool:
	if not plan.producer.has(item):
		return false
	var recipe: RecipeDef = plan.producer[item]
	if not sim.is_recipe_unlocked(recipe.id):
		return false
	for entry in sim.queue.entries:
		if entry.recipe == recipe.id:
			return false
	# Something nobody makes at all is worth any other machine.
	var victim := _least_useful(capacity, need, capacity[item] / maxf(need[item], 0.001) * 1.6 + 0.08 if capacity[item] > 0.0 else -1.0)
	if victim.is_empty():
		return false
	if sim.slot_at(victim["world"], victim["slot"]).building == recipe.building:
		return _convert(victim, recipe.id)
	return _convert(victim, "")


func _more_of(building: String) -> bool:
	var options: Array[Dictionary] = []
	for world in sim.worlds:
		if not world.colonized:
			continue
		for i in world.slots.size():
			if sim.queue.at_slot(world.index, i) != null:
				if sim.queue.at_slot(world.index, i).building == building:
					return false
				continue
			var slot := world.slots[i]
			var bonus := float(world.def.traits.get(building, 1.0)) * (1.5 if world.index == Sim.HOME else 0.5)
			if slot.building == building:
				var cost := sim.upgrade_cost(world.index, i)
				if not cost.is_empty():
					options.append({"kind": "upgrade", "world": world.index, "slot": i, "cost": cost, "gain": bonus * slot.boost})
			elif slot.is_empty() and slot.deposit < 0:
				options.append({"kind": "build", "world": world.index, "slot": i, "building": building, "cost": sim.build_cost(building), "gain": bonus})
	return _take_best(options)


func _amplify() -> bool:
	if not sim.is_building_unlocked("amplifier"):
		return false
	var options: Array[Dictionary] = []
	for world in sim.worlds:
		if not world.colonized or sim.economy.power_demand[world.index] > sim.economy.power_supply[world.index] * 0.85:
			continue
		for i in world.slots.size():
			var slot := world.slots[i]
			if slot.is_empty() and slot.deposit < 0 and sim.queue.at_slot(world.index, i) == null \
					and not world.slots[world.left_of(i)].is_empty() and not world.slots[world.right_of(i)].is_empty():
				options.append({"kind": "build", "world": world.index, "slot": i, "building": "amplifier", "cost": sim.build_cost("amplifier"), "gain": 1.0})
	return _take_best(options)


func _take_best(options: Array[Dictionary]) -> bool:
	if options.is_empty() or sim.queue.is_full():
		return false
	var patience := {"novice": 40.0, "normal": 60.0, "expert": 90.0}[style] as float
	var best: Dictionary = {}
	var best_score := 0.0
	for option in options:
		var wait := plan.wait_for(option["cost"])
		if wait > patience:
			continue
		var score: float = option["gain"] / (plan.worth(option["cost"]) * (1.0 + wait / 30.0))
		if style != "expert":
			score *= rng.randf_range(0.5, 1.5)
		if score > best_score:
			best_score = score
			best = option
	return plan.execute(best) if not best.is_empty() else false


## Breaks the reference cycle with the simulation.
func release() -> void:
	plan.sim = null
	_advisor.sim = null
