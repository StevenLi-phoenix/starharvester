class_name Sim
extends RefCounted
## The whole game without a single pixel. The front end calls the methods in the
## "orders" section and listens to signals; nothing else may change state.
##
## Time is an integer tick of 0.1 s. Everything except ships settles on multiples
## of SETTLE ticks, so advance(100 s) in one call and 1000 calls of 0.1 s end in
## exactly the same state. Offline progress and the balance bots rely on it.

const STEP := 0.1
const SETTLE := 5
const HOME := 0

signal building_changed(world: int, slot: int, what: String)
signal blueprint_added(entry: Blueprint)
signal blueprint_removed(entry: Blueprint, finished: bool)
signal queue_refused
signal world_changed(world: int)
signal colony_launched(world: int)
signal colony_landed(world: int)
signal ship_added(ship: Ship)
signal links_changed
signal cargo_delivered(world: int, cargo: Dictionary)
signal research_changed
signal tech_completed(id: String)
signal doctrine_chosen(id: String)
signal surge_ready(charges: int)
signal surge_used(world: int)
signal alignment_changed(worlds: PackedInt32Array)
signal comet_appeared
signal comet_probed
signal comet_gone(loot: Dictionary)
signal meteors_appeared(world: int)
signal meteor_popped(world: int, index: int, loot: Dictionary)
signal meteor_hit(world: int, slot: int)
signal flare_changed(active: bool)
signal goal_completed(goal: GoalDef, reward: Dictionary)
signal dyson_panel_closed(panels: int)
signal ring_closed(rings: int)
signal sphere_completed
## The how-many-th seed ship just left.
signal seed_launched(number: int)

var db: GameDB
var tick: int = 0
var worlds: Array[WorldState] = []
var orrery: Orrery
var mods: Modifiers = Modifiers.new()
var economy: Economy
var queue: BuildQueue
var fleet: Fleet
var research: Research
var dyson: Dyson
var surge: Surge
var events: SkyEvents
var goals: Goals
var voyages: Voyages
## tier -> doctrine id
var doctrines: Dictionary = {}
var unlocked: Dictionary = {"building": {}, "recipe": {}, "world": {}}
var stats: Dictionary = {}
var won_tick: int = -1
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _dirty: bool = false


func _init(p_db: GameDB = null, p_seed: int = 20260) -> void:
	db = p_db if p_db != null else GameDB.shared()
	rng.seed = p_seed
	orrery = Orrery.new(db)
	for def in db.worlds:
		worlds.append(WorldState.new(def, db))
	research = Research.new(self)
	dyson = Dyson.new(self)
	surge = Surge.new(self)
	events = SkyEvents.new(self)
	queue = BuildQueue.new(self)
	economy = Economy.new(self)
	fleet = Fleet.new(self)
	goals = Goals.new(self)
	voyages = Voyages.new(self)
	worlds[HOME].colonized = true
	refresh_unlocks()
	rebuild()


## Breaks the reference cycles with the modules. Call when done with a Sim.
func dispose() -> void:
	# A listener that mentions this Sim would keep it alive as well.
	for signal_info in get_signal_list():
		for connection in get_signal_connection_list(signal_info["name"]):
			(connection["signal"] as Signal).disconnect(connection["callable"])
	for module: RefCounted in [research, dyson, surge, events, queue, economy, fleet, goals, voyages]:
		module.set("sim", null)


func time() -> float:
	return tick * STEP


func mark_dirty() -> void:
	_dirty = true


## Does now what the next tick would begin with, so a save holds settled routes.
func settle_changes() -> void:
	if _dirty:
		rebuild()


## `restoring` keeps the routes a saved game had instead of looking at stock again.
func rebuild(restoring: bool = false) -> void:
	_dirty = false
	economy.rebuild()
	fleet.rebuild(restoring)


# --- time ---------------------------------------------------------------------

func advance(seconds: float) -> void:
	advance_ticks(roundi(seconds / STEP))


func advance_ticks(count: int) -> void:
	var remaining := count
	while remaining > 0:
		if _dirty:
			rebuild()
		var batch := mini(remaining, SETTLE - tick % SETTLE)
		batch = clampi(fleet.next_event_tick() - tick, 1, batch)
		economy.native.advance(batch)
		tick += batch
		remaining -= batch
		fleet.process()
		if tick % SETTLE == 0:
			_settle(SETTLE * STEP)


func _settle(seconds: float) -> void:
	economy.sample(seconds)
	economy.refresh_power()
	queue.feed()
	research.process()
	dyson.process()
	surge.process(seconds)
	events.process()
	var rates_changed := false
	for world in worlds:
		if world.surge_until > 0 and tick >= world.surge_until:
			world.surge_until = 0
			rates_changed = true
			world_changed.emit(world.index)
		if world.landing_tick >= 0 and tick >= world.landing_tick:
			_land(world)
		for slot in world.slots:
			if slot.stunned_until > 0 and tick >= slot.stunned_until:
				slot.stunned_until = 0
				rates_changed = true
	if rates_changed and not _dirty:
		economy.refresh_rates()
	goals.process()
	voyages.process(seconds)


# --- queries ------------------------------------------------------------------

func colony_count() -> int:
	var total := 0
	for world in worlds:
		if world.colonized:
			total += 1
	return total


func is_building_unlocked(id: String) -> bool:
	return unlocked["building"].has(id)


func is_recipe_unlocked(id: String) -> bool:
	return unlocked["recipe"].has(id)


func is_world_unlocked(id: String) -> bool:
	return unlocked["world"].has(id)


func level_cap() -> int:
	return db.balance.base_level_cap + int(mods.add("level_cap"))


func slot_at(world: int, slot: int) -> SlotState:
	return worlds[world].slots[slot]


## Buildings that may stand on this slot, unlocked ones only.
func buildable(world: int, slot: int) -> Array[BuildingDef]:
	var result: Array[BuildingDef] = []
	var is_deposit := slot_at(world, slot).deposit >= 0
	for def in db.buildings:
		if is_building_unlocked(def.id) and (def.id == "miner") == is_deposit:
			result.append(def)
	return result


func recipes_for(building: String) -> Array[RecipeDef]:
	var result: Array[RecipeDef] = []
	if building != "smelter" and building != "assembler":
		return result
	for recipe: RecipeDef in db.recipes_of(building):
		if is_recipe_unlocked(recipe.id):
			result.append(recipe)
	return result


func build_cost(building: String) -> Dictionary:
	return db.cost(db.building(building).levels[0])


func upgrade_cost(world: int, slot: int) -> Dictionary:
	var state := slot_at(world, slot)
	var def := db.building(state.building)
	if def == null or state.level >= mini(level_cap(), def.max_level()):
		return {}
	var cost := db.cost(def.levels[state.level])
	var factor := mods.mul("upgrade.cost")
	if factor != 1.0:
		for item: int in cost:
			cost[item] = maxf(1.0, roundf(cost[item] * factor))
	return cost


func can_colonize(world: int) -> bool:
	var state := worlds[world]
	return not state.colonized and state.landing_tick < 0 and is_world_unlocked(state.def.id) and queue.for_colony(world) == null


# --- orders -------------------------------------------------------------------

## Digging by hand: only bare deposits respond, so it fades out on its own.
func tap(world: int, slot: int) -> int:
	var state := slot_at(world, slot)
	if not worlds[world].colonized or state.deposit < 0 or not state.is_empty():
		return -1
	economy.add(world, state.deposit, db.balance.tap_yield * worlds[world].def.richness)
	stats["taps"] = stats.get("taps", 0) + 1
	queue.feed()
	return state.deposit


func build(world: int, slot: int, building: String, recipe: String = "") -> Blueprint:
	var state := slot_at(world, slot)
	if not worlds[world].colonized or not state.is_empty() or queue.at_slot(world, slot) != null:
		return null
	if not is_building_unlocked(building) or (building == "miner") != (state.deposit >= 0):
		return null
	var entry := Blueprint.new()
	entry.kind = Blueprint.Kind.BUILD
	entry.world = world
	entry.slot = slot
	entry.building = building
	entry.recipe = _default_recipe(building, recipe)
	entry.cost = build_cost(building)
	return queue.submit(entry)


func _default_recipe(building: String, wanted: String) -> String:
	match building:
		"miner", "lab", "solar", "depot", "amplifier":
			return ""
		"reactor":
			return "burn"
		"launcher":
			return "launch"
	var options := recipes_for(building)
	for option in options:
		if option.id == wanted:
			return wanted
	return options[0].id if not options.is_empty() else ""


func upgrade(world: int, slot: int) -> Blueprint:
	if queue.at_slot(world, slot) != null:
		return null
	var cost := upgrade_cost(world, slot)
	if cost.is_empty():
		return null
	var entry := Blueprint.new()
	entry.kind = Blueprint.Kind.UPGRADE
	entry.world = world
	entry.slot = slot
	entry.building = slot_at(world, slot).building
	entry.cost = cost
	return queue.submit(entry)


func set_recipe(world: int, slot: int, recipe: String) -> bool:
	var state := slot_at(world, slot)
	var def := db.recipe(recipe)
	if def == null or def.building != state.building or state.recipe == recipe or not is_recipe_unlocked(recipe):
		return false
	state.recipe = recipe
	mark_dirty()
	building_changed.emit(world, slot, "recipe")
	return true


## Everything spent comes back, so trying another layout never hurts.
func demolish(world: int, slot: int) -> bool:
	var state := slot_at(world, slot)
	if state.is_empty():
		return false
	var pending := queue.at_slot(world, slot)
	if pending != null:
		queue.cancel(pending.id)
	for item in state.invested:
		economy.refund(item, state.invested[item])
	state.clear()
	mark_dirty()
	building_changed.emit(world, slot, "removed")
	return true


func can_move(world: int, from: int, to: int) -> bool:
	if from == to:
		return false
	var a := slot_at(world, from)
	var b := slot_at(world, to)
	return not a.is_empty() and (a.deposit >= 0) == (b.deposit >= 0) \
			and queue.at_slot(world, from) == null and queue.at_slot(world, to) == null


## Swaps two slots of the same world, free of charge.
func move(world: int, from: int, to: int) -> bool:
	if not can_move(world, from, to):
		return false
	var slots := worlds[world].slots
	var moved := slots[from]
	var displaced := slots[to]
	var deposit := moved.deposit
	moved.deposit = displaced.deposit
	displaced.deposit = deposit
	slots[to] = moved
	slots[from] = displaced
	mark_dirty()
	building_changed.emit(world, to, "moved")
	building_changed.emit(world, from, "moved")
	return true


func colonize(world: int) -> Blueprint:
	if not can_colonize(world):
		return null
	var entry := Blueprint.new()
	entry.kind = Blueprint.Kind.COLONY
	entry.world = world
	entry.cost = db.cost(worlds[world].def.cost)
	return queue.submit(entry)


func connect_worlds(a: int, b: int) -> int:
	if a == b or not worlds[a].colonized or not worlds[b].colonized or fleet.find_link(a, b) >= 0:
		return -1
	var link := fleet.add_link(a, b)
	fleet.assign_idle(link)
	links_changed.emit()
	return link


func disconnect_worlds(link: int) -> void:
	for entry in queue.entries.duplicate():
		if entry.kind == Blueprint.Kind.SHIP:
			if entry.link == link:
				entry.link = -1
			elif entry.link > link:
				entry.link -= 1
	fleet.remove_link(link)
	links_changed.emit()


## Uses an idle ship when there is one, otherwise buys a new one.
func add_ship(link: int) -> bool:
	if fleet.assign_idle(link):
		links_changed.emit()
		return true
	var entry := Blueprint.new()
	entry.kind = Blueprint.Kind.SHIP
	entry.link = link
	entry.cost = fleet.next_ship_cost()
	return queue.submit(entry) != null


func remove_ship(link: int) -> bool:
	if not fleet.release(link):
		return false
	links_changed.emit()
	return true


func cancel_blueprint(id: int) -> bool:
	return queue.cancel(id)


func choose_doctrine(id: String) -> bool:
	var def := db.doctrine(id)
	if def == null or not is_doctrine_offered(def) or doctrines.has(def.tier):
		return false
	doctrines[def.tier] = id
	refresh_unlocks()
	mark_dirty()
	doctrine_chosen.emit(id)
	return true


## Tiers whose choice is open but not made yet.
func open_doctrine_tiers() -> Array[int]:
	var tiers: Array[int] = []
	for def in db.doctrines:
		if is_doctrine_offered(def) and not doctrines.has(def.tier) and not tiers.has(def.tier):
			tiers.append(def.tier)
	return tiers


func is_doctrine_offered(def: DoctrineDef) -> bool:
	return research.completed.has(def.unlocked_by) if def.unlocked_by != "" else dyson.panels >= def.unlocked_panels


func use_surge(world: int) -> bool:
	var state := worlds[world]
	if surge.charges <= 0 or not state.colonized or state.surge_until > tick:
		return false
	surge.charges -= 1
	state.surge_until = tick + roundi(surge.duration() / STEP)
	stats["surges"] = stats.get("surges", 0) + 1
	economy.refresh_rates()
	surge_used.emit(world)
	return true


func launch_seed() -> bool:
	return voyages.launch()


func catch_comet() -> bool:
	return events.catch_comet()


func pop_meteor(index: int) -> bool:
	return events.pop_meteor(index)


# --- consequences -------------------------------------------------------------

func complete_blueprint(entry: Blueprint) -> void:
	match entry.kind:
		Blueprint.Kind.BUILD:
			var slot := slot_at(entry.world, entry.slot)
			slot.building = entry.building
			slot.recipe = entry.recipe
			slot.level = 1
			slot.invested = entry.cost.duplicate()
			stats["built"] = stats.get("built", 0) + 1
			mark_dirty()
			building_changed.emit(entry.world, entry.slot, "built")
		Blueprint.Kind.UPGRADE:
			var slot := slot_at(entry.world, entry.slot)
			slot.level += 1
			for item in entry.cost:
				slot.invested[item] = slot.invested.get(item, 0.0) + entry.cost[item]
			stats["upgraded"] = stats.get("upgraded", 0) + 1
			mark_dirty()
			building_changed.emit(entry.world, entry.slot, "upgraded")
		Blueprint.Kind.COLONY:
			var world := worlds[entry.world]
			var flight := Trajectory.travel_time(orrery, HOME, entry.world, time(), fleet.speed())
			world.launch_tick = tick
			world.landing_tick = tick + maxi(20, roundi(flight / STEP))
			colony_launched.emit(entry.world)
		Blueprint.Kind.SHIP:
			var start := HOME
			if entry.link >= 0 and entry.link < fleet.links.size():
				var link := fleet.links[entry.link]
				start = HOME if link.a == HOME or link.b == HOME else link.a
			else:
				entry.link = -1
			var ship := fleet.add_ship(start, entry.link)
			ship_added.emit(ship)


func _land(world: WorldState) -> void:
	world.landing_tick = -1
	world.launch_tick = -1
	world.colonized = true
	# The colony pod stays in service as a cargo ship.
	ship_added.emit(fleet.add_ship(world.index))
	mark_dirty()
	colony_landed.emit(world.index)


func on_tech_completed(id: String) -> void:
	refresh_unlocks()
	mark_dirty()
	tech_completed.emit(id)
	research_changed.emit()


func refresh_unlocks() -> void:
	mods.clear()
	unlocked = {"building": {}, "recipe": {}, "world": {}}
	for def in db.buildings:
		if def.at_start:
			unlocked["building"][def.id] = true
	for def in db.recipes:
		if def.at_start:
			unlocked["recipe"][def.id] = true
	for def in db.worlds:
		if def.at_start:
			unlocked["world"][def.id] = true
	for id in research.completed:
		_apply_effects(db.tech(id).effects, research.completed[id])
	for tier in doctrines:
		_apply_effects(db.doctrine(doctrines[tier]).effects, 1)
	var extra := int(mods.add("extra_slots"))
	for world in worlds:
		while world.slots.size() < world.def.slots.size() + extra:
			world.add_slot()
			world_changed.emit(world.index)


func _apply_effects(effects: Array, times: int) -> void:
	mods.apply(effects, times)
	for effect: Dictionary in effects:
		if effect["op"] == "unlock":
			unlocked[effect["kind"]][effect["id"]] = true
