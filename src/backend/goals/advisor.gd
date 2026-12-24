class_name Advisor
extends RefCounted
## Answers "what now?": follows the current goal back through whatever holds it
## up, to one order the player can give. The pointing hand shows the result.
##
## An intention is a Dictionary with "do" and what it needs:
##   tap{world,slot}  build{world,building,recipe,item}  upgrade{world,slot}
##   recipe{world,slot,recipe}  clear{world,slot}  move{world,from,to}
##   research{tech}  colonize{world}  lane{from,to}  ship{link}  recall{link}
##   doctrine{}  launch{}  cancel{id}
## Empty means: nothing to do but watch.

const LIMIT_INPUT := 1
const LIMIT_OUTPUT := 2
const LIMIT_POWER := 3
## Seconds of research nobody needs to shorten.
const WORTH_WAITING := 40.0
const RUNNING_WELL := 0.85
## Seconds after which a blueprint only stands in the way.
const HOPELESS := 480.0
## Nor is anything worth starting that takes longer than this to pay for.
const TOO_DEAR := 180.0
## After this many technologies idle labs are a waste; before, goals name each one.
const SCHOOL := 4
## What one more round of an endless technology adds to the output.
const ENDLESS_GAIN := 0.1

var sim: Sim
var _limits: PackedInt32Array = []
var _limit_cells: PackedInt32Array = []
var _utilization: PackedFloat64Array = []
## Items already looked into: supply chains can bite their own tail.
var _asked: Dictionary = {}
## How many items had been looked into when solar power was last asked for.
var _asked_for_solar: int = -1


func _init(p_sim: Sim) -> void:
	sim = p_sim


func advise() -> Dictionary:
	_asked.clear()
	_asked_for_solar = -1
	_limits = sim.economy.native.get_limits()
	_limit_cells = sim.economy.native.get_limit_cells()
	_utilization = sim.economy.native.get_utilization()
	if not sim.queue.entries.is_empty():
		var hopeless := _hopeless_blueprint() if sim.queue.is_full() and sim.research.completed.size() > SCHOOL else {}
		if not hopeless.is_empty():
			return hopeless
		var found := _for_blueprints()
		if sim.queue.is_full():
			return {} if _needs_place(found) else found
		if not found.is_empty() or _is_trickling():
			return found
	var goal := sim.goals.active()
	if goal == null:
		return {}
	if sim.research.queue.is_empty() and sim.research.completed.size() > SCHOOL and _count("lab") > 0:
		var next := _next_tech()
		if next != "":
			return {"do": "research", "tech": next}
	var condition := goal.condition
	match condition["type"]:
		"tech":
			return _for_tech(condition["tech"])
		"building":
			return _for_unlock("building", condition["building"])
		"recipe":
			return _for_unlock("recipe", condition["recipe"])
		"mine":
			return _need(sim.db.item(condition["item"]).index, Sim.HOME, true)
		"colony":
			return _for_world(sim.db.world(condition["world"]).index)
		"colonies":
			return _for_any_world()
		"lanes":
			return _for_lane()
		"ships":
			return _for_ships()
		"doctrine":
			return {"do": "doctrine"} if not sim.open_doctrine_tiers().is_empty() else {}
		"pipes":
			return _for_pipes()
		"level":
			return _for_level(condition["level"])
		"dyson":
			return _for_sphere()
		"voyage":
			if sim.voyages.is_ready():
				return {"do": "launch"}
			var lacking := sim.voyages.scarcest()
			var found := _need(lacking, Sim.HOME) if lacking >= 0 and sim.economy.home_stock(lacking) < sim.voyages.cargo[lacking] * 0.1 else {}
			return found if not found.is_empty() else _for_sphere()
	return {}


## With nothing to order: what the game is busy with, so that a question never
## goes unanswered. "for" is blueprint{id}, research, world{world}, sphere, hold
## or goal.
func waiting_for() -> Dictionary:
	var soonest: Blueprint = null
	for entry in sim.queue.entries:
		if soonest == null or _wait_to_finish(entry) < _wait_to_finish(soonest):
			soonest = entry
	if soonest != null:
		return {"for": "blueprint", "id": soonest.id}
	for world in sim.worlds:
		if world.landing_tick >= 0:
			return {"for": "world", "world": world.index}
	var goal := sim.goals.active()
	var type: String = goal.condition["type"] if goal != null else ""
	if type == "dyson":
		return {"for": "sphere"}
	if type == "voyage":
		return {"for": "hold"}
	return {"for": "research"} if sim.research.is_running() else {"for": "goal"}


# --- goals --------------------------------------------------------------------

func _for_blueprints() -> Dictionary:
	for entry in sim.queue.entries:
		for item: int in entry.cost:
			# Digging by hand only helps while machines are slow.
			if entry.missing(item) > 0.5 and _made_everywhere(item) < 1.0:
				var vein := _bare_vein(Sim.HOME, item)
				if vein >= 0:
					return {"do": "tap", "world": Sim.HOME, "slot": vein}
	for entry in sim.queue.entries:
		for item: int in entry.cost:
			# Material that trickles in fast enough needs no help.
			if entry.missing(item) > 60.0 * _made_everywhere(item):
				var found := _need(item, Sim.HOME)
				if not found.is_empty():
					return found
	return {}


## All places taken and one of them for ages: its materials would do more elsewhere.
## New worlds are given up only when nothing else can ever make room.
func _hopeless_blueprint() -> Dictionary:
	var worst: Blueprint = null
	var longest := HOPELESS
	var only_colonies := sim.queue.entries.all(func(entry: Blueprint) -> bool:
		return entry.kind == Blueprint.Kind.COLONY and _wait_to_finish(entry) > HOPELESS)
	for entry in sim.queue.entries:
		if entry.kind == Blueprint.Kind.COLONY and not only_colonies:
			continue
		var wait := _wait_to_finish(entry)
		if wait > longest:
			longest = wait
			worst = entry
	return {"do": "cancel", "id": worst.id} if worst != null else {}


func _wait_to_finish(entry: Blueprint) -> float:
	var longest := 0.0
	for item: int in entry.cost:
		longest = maxf(longest, entry.missing(item) / maxf(_made_everywhere(item), 0.001))
	return longest


## An order that would only wait for its materials finds no room in a full tray.
func _needs_place(advice: Dictionary) -> bool:
	match advice.get("do", ""):
		"build":
			return not sim.queue.affordable(sim.build_cost(advice["building"]))
		"upgrade":
			return not sim.queue.affordable(sim.upgrade_cost(advice["world"], advice["slot"]))
		"colonize":
			return not sim.queue.affordable(sim.db.cost(sim.db.worlds[advice["world"]].cost))
		"ship":
			return sim.fleet.idle_ships() == 0 and not sim.queue.affordable(sim.fleet.next_ship_cost())
	return false


## One more ship; first whatever it takes to build one.
func _for_ships() -> Dictionary:
	if sim.fleet.links.is_empty():
		return _for_lane()
	var found := _order_ship(_busiest_lane())
	if not found.is_empty():
		return found
	var cost := sim.fleet.next_ship_cost()
	for item: int in cost:
		if cost[item] - sim.economy.home_stock(item) > TOO_DEAR * _made_everywhere(item):
			found = _need(item, Sim.HOME)
			if not found.is_empty():
				return found
	return {}


## A ship for this lane, if one lies idle or can be paid for soon. Without that a
## lane that has none gets one from where there are several: ships may need the
## very goods that wait there.
func _order_ship(link: int) -> Dictionary:
	var fleet := sim.fleet
	if fleet.idle_ships() > 0 or _wait_for(fleet.next_ship_cost()) <= TOO_DEAR:
		return {"do": "ship", "link": link}
	if fleet.ships_on(link) > 0 or sim.queue.entries.any(func(entry: Blueprint) -> bool: return entry.kind == Blueprint.Kind.SHIP and entry.link == link):
		return {}
	var spare := -1
	for i in fleet.links.size():
		if fleet.ships_on(i) >= 2 and (spare < 0 or fleet.links[i].fill < fleet.links[spare].fill):
			spare = i
	return {"do": "recall", "link": spare} if spare >= 0 else {}


## The cheapest thing the labs could be busy with.
func _next_tech() -> String:
	var best := ""
	var least := INF
	for tech in sim.db.techs:
		if tech.endless and not pays_off(tech):
			continue
		if sim.research.is_available(tech.id):
			var price := sim.research.total_cycles(tech.id) * tech.packs.size()
			if price < least:
				least = price
				best = tech.id
	return best


## A round of packs takes about as much as one part of the sphere: before that is
## done, endless research only pays while much of it is left.
func pays_off(tech: TechDef) -> bool:
	if sim.dyson.is_complete():
		return true
	if tech.id != "endless_industry":
		return false
	return sim.dyson.parts_left() * ENDLESS_GAIN > sim.research.total_cycles(tech.id)


## Everything the blueprints still lack arrives by itself soon enough.
func _is_trickling() -> bool:
	for entry in sim.queue.entries:
		for item: int in entry.cost:
			if entry.missing(item) > 60.0 * _made_everywhere(item):
				return false
	return true


func _for_tech(id: String) -> Dictionary:
	var research := sim.research
	if research.is_done(id):
		return {}
	if _count("lab") == 0:
		return _build("lab")
	# With no room left in the queue, what helps is finishing what is in it.
	if not research.queue.has(id) and research.queue.size() < sim.db.balance.research_queue:
		var wanted := id
		while not research.can_queue(wanted):
			var before := wanted
			for needed in sim.db.tech(wanted).needs:
				if not research.is_done(needed) and not research.queue.has(needed):
					wanted = needed
					break
			if wanted == before:
				return {}
		return {"do": "research", "tech": wanted}
	return _for_labs()


## Research is running: whichever pack the labs wait for.
func _for_labs() -> Dictionary:
	for world in sim.worlds:
		for slot in world.slots:
			if slot.building == "lab" and slot.machine >= 0:
				var found := _unblock(world.index, slot)
				if not found.is_empty():
					return found
	return _more_labs()


## The labs have all they want and still need long: they are the bottleneck.
func _more_labs() -> Dictionary:
	var speed := 0.0
	var weakest := {}
	var lowest := 99
	for world in sim.worlds:
		for i in world.slots.size():
			var slot := world.slots[i]
			if slot.building != "lab" or slot.machine < 0:
				continue
			speed += sim.economy.static_rate(slot)
			if slot.level < lowest and not sim.upgrade_cost(world.index, i).is_empty():
				lowest = slot.level
				weakest = {"do": "upgrade", "world": world.index, "slot": i}
	if speed <= 0.0 or (sim.research.cycles_needed() - sim.research.cycles_done()) / speed < WORTH_WAITING:
		return {}
	return weakest if not weakest.is_empty() else _build("lab")


func _for_unlock(kind: String, id: String) -> Dictionary:
	if sim.unlocked[kind].has(id):
		return _build(id) if kind == "building" else _build(sim.db.recipe(id).building, id)
	return _for_tech(tech_unlocking(kind, id))


func _for_world(world: int) -> Dictionary:
	if sim.can_colonize(world):
		return {"do": "colonize", "world": world}
	if sim.worlds[world].landing_tick >= 0:
		return {}
	return _for_tech(tech_unlocking("world", sim.db.worlds[world].id))


func _for_any_world() -> Dictionary:
	for world in sim.worlds:
		if world.landing_tick >= 0:
			return {}
	for world in sim.worlds:
		if sim.can_colonize(world.index):
			return {"do": "colonize", "world": world.index}
	for tech in sim.db.techs:
		if not sim.research.is_done(tech.id) and tech.effects.any(func(effect: Dictionary) -> bool: return effect["op"] == "unlock" and effect["kind"] == "world"):
			return _for_tech(tech.id)
	return {}


func _for_lane() -> Dictionary:
	for world in sim.worlds:
		if world.colonized and world.index != Sim.HOME and sim.fleet.find_link(Sim.HOME, world.index) < 0:
			return {"do": "lane", "from": Sim.HOME, "to": world.index}
	return {}


## The swap that joins most neighbours; an empty place counts as well.
func _for_pipes() -> Dictionary:
	var best := {}
	var most := 0
	for world in sim.worlds:
		if not world.colonized:
			continue
		var before := _pipes_of(world, -1, -1)
		for from in world.slots.size():
			if world.slots[from].is_empty() or world.slots[from].deposit >= 0:
				continue
			for to in world.slots.size():
				if sim.can_move(world.index, from, to):
					var gain := _pipes_of(world, from, to) - before
					if gain > most:
						most = gain
						best = {"do": "move", "world": world.index, "from": from, "to": to}
	return best


## Pipes between neighbours if two slots changed places.
func _pipes_of(world: WorldState, a: int, b: int) -> int:
	var total := 0
	for i in world.slots.size():
		var n := world.right_of(i)
		var left := world.slots[b if i == a else a if i == b else i]
		var right := world.slots[b if n == a else a if n == b else n]
		if not left.is_empty() and not right.is_empty() and sim.economy.pipe_item(left, right) >= 0:
			total += 1
	return total


func _for_level(level: int) -> Dictionary:
	for world in sim.worlds:
		if world.colonized:
			for i in world.slots.size():
				if not world.slots[i].is_empty() and world.slots[i].level < level and not sim.upgrade_cost(world.index, i).is_empty():
					return {"do": "upgrade", "world": world.index, "slot": i}
	if level > sim.level_cap():
		for tech in sim.db.techs:
			if not sim.research.is_done(tech.id) and tech.effects.any(func(effect: Dictionary) -> bool: return effect.get("key", "") == "level_cap"):
				return _for_tech(tech.id)
	return {}


func _for_sphere() -> Dictionary:
	if _count("launcher") == 0:
		return _for_unlock("building", "launcher")
	var weakest := {}
	var lowest := 99
	for world in sim.worlds:
		for i in world.slots.size():
			var slot := world.slots[i]
			if slot.building == "launcher" and slot.machine >= 0:
				var found := _unblock(world.index, slot)
				if not found.is_empty():
					return found
				if slot.level < lowest and _utilization[slot.machine] > RUNNING_WELL and not sim.upgrade_cost(world.index, i).is_empty():
					lowest = slot.level
					weakest = {"do": "upgrade", "world": world.index, "slot": i}
	# Launchers that never pause are what the sphere waits for.
	return weakest if sim.dyson.seconds_left() > WORTH_WAITING else {}


# --- bottlenecks --------------------------------------------------------------

## What keeps this machine from running, or {} when it runs well enough.
func _unblock(world: int, slot: SlotState) -> Dictionary:
	if slot.machine < 0 or slot.machine >= _limits.size() or _utilization[slot.machine] > RUNNING_WELL:
		return {}
	match _limits[slot.machine]:
		LIMIT_INPUT:
			return _need(_limit_cells[slot.machine] % sim.economy.item_count, world)
		LIMIT_POWER:
			return _power(world)
	return {}


## More of `item` on `world`. With `new_machine` an existing producer does not count.
func _need(item: int, world: int, new_machine: bool = false) -> Dictionary:
	if _asked.has(item):
		return {}
	_asked[item] = true
	var best: SlotState = null
	var best_world := -1
	var fastest := -1.0
	for candidate in sim.worlds:
		if not candidate.colonized:
			continue
		for slot in candidate.slots:
			if slot.machine >= 0 and slot.machine < _limits.size() and sim.economy.product_of(slot) == item:
				var rate := sim.economy.static_rate(slot)
				if rate > fastest:
					fastest = rate
					best = slot
					best_world = candidate.index
	if best == null or new_machine:
		return _start_making(item)
	if best_world != world and not _connected(best_world, world):
		return {"do": "lane", "from": best_world, "to": world}
	var cheap := _best_upgrade(item, world)
	if not cheap.is_empty():
		return cheap
	match _limits[best.machine]:
		LIMIT_INPUT, LIMIT_POWER:
			var deeper := _unblock(best_world, best)
			if not deeper.is_empty():
				return deeper
			# Another one next to it would starve as well.
			if _utilization[best.machine] <= RUNNING_WELL:
				return _where_plenty(item)
		LIMIT_OUTPUT:
			# Plenty there, too little here: the way between them is too thin.
			return _more_ships(best_world, world) if best_world != world else {}
	var position := sim.worlds[best_world].slots.find(best)
	var cost := sim.upgrade_cost(best_world, position)
	var upgrade := {"do": "upgrade", "world": best_world, "slot": position} if not cost.is_empty() else {}
	if not upgrade.is_empty() and _wait_for(cost) <= TOO_DEAR:
		return upgrade
	var another := _start_making(item)
	return another if not another.is_empty() else upgrade


## The maker of `item` that runs at full speed and gains most for what it costs.
func _best_upgrade(item: int, world: int) -> Dictionary:
	var best := {}
	var most := 0.0
	for candidate in sim.worlds:
		if not candidate.colonized or (candidate.index != world and not _connected(candidate.index, world)):
			continue
		for i in candidate.slots.size():
			var slot := candidate.slots[i]
			if slot.machine < 0 or slot.machine >= _limits.size() or sim.economy.product_of(slot) != item or _utilization[slot.machine] <= RUNNING_WELL or not _free(candidate.index, i):
				continue
			var cost := sim.upgrade_cost(candidate.index, i)
			if cost.is_empty() or _wait_for(cost) > TOO_DEAR:
				continue
			var gain := sim.economy.static_rate(slot) / slot.level / _price(cost)
			if gain > most:
				most = gain
				best = {"do": "upgrade", "world": candidate.index, "slot": i}
	return best


## Seconds until the home store could pay for it.
func _wait_for(cost: Dictionary) -> float:
	var longest := 0.0
	for item: int in cost:
		longest = maxf(longest, (cost[item] - sim.economy.home_stock(item)) / maxf(_made_everywhere(item), 0.001))
	return longest


## Seconds of the whole system's work in it.
func _price(cost: Dictionary) -> float:
	var total := 0.0
	for item: int in cost:
		total += cost[item] / maxf(_made_everywhere(item), 0.05)
	return maxf(total, 0.01)


## A ship for the thinnest lane between two worlds; one that idles elsewhere is
## cheaper than a new one.
func _more_ships(from: int, to: int) -> Dictionary:
	var busiest := -1
	var laziest := -1
	var fleet := sim.fleet
	for i in fleet.route(from, to):
		if fleet.ships_on(i) == 0 and fleet.has_freight(i):
			return _order_ship(i)
		if busiest < 0 or fleet.links[i].backlog / fleet.ships_on(i) > fleet.links[busiest].backlog / fleet.ships_on(busiest):
			busiest = i
	for i in fleet.links.size():
		if fleet.ships_on(i) >= 3 and fleet.links[i].fill < 0.3 and (laziest < 0 or fleet.links[i].fill < fleet.links[laziest].fill):
			laziest = i
	if busiest < 0 or fleet.links[busiest].backlog < 1.0:
		return {}
	if laziest >= 0 and laziest != busiest and fleet.idle_ships() == 0:
		return {"do": "recall", "link": laziest}
	# Every ship costs more than the last; at some point they are not the way.
	return _order_ship(busiest)


func _busiest_lane() -> int:
	var busiest := 0
	for i in sim.fleet.links.size():
		if sim.fleet.ships_on(i) == 0 and sim.fleet.has_freight(i):
			return i
		if sim.fleet.links[i].backlog > sim.fleet.links[busiest].backlog:
			busiest = i
	return busiest


func _start_making(item: int) -> Dictionary:
	var id := sim.db.items[item].id
	if sim.db.items[item].tier == 0:
		for world in sim.worlds:
			if world.colonized and _bare_vein(world.index, item) >= 0:
				return {"do": "build", "world": world.index, "building": "miner", "recipe": "", "item": item, "slot": _bare_vein(world.index, item)}
		for world in sim.worlds:
			if not world.colonized and world.def.slots.has(id):
				return _for_world(world.index)
		return {}
	for recipe in sim.db.recipes:
		if recipe.main_output() == item:
			return _for_unlock("recipe", recipe.id)
	return {}


## Make `item` on a world that has all it takes lying around.
func _where_plenty(item: int) -> Dictionary:
	for recipe in sim.db.recipes:
		if recipe.main_output() != item or recipe.input_items.is_empty() or not sim.is_recipe_unlocked(recipe.id):
			continue
		for world in sim.worlds:
			if not world.colonized:
				continue
			var enough := sim.economy.capacity(world.index) * 0.4
			if recipe.input_items.keys().all(func(input: int) -> bool: return sim.economy.stock(world.index, input) >= enough):
				var found := _build(recipe.building, recipe.id, world.index)
				if not found.is_empty():
					return found
	return {}


func _power(world: int) -> Dictionary:
	if not sim.is_building_unlocked("solar"):
		# Solar power waits for the labs, and they may wait for power themselves.
		# With nothing new looked into since, asking again leads back here.
		if _asked_for_solar == _asked.size():
			return {}
		_asked_for_solar = _asked.size()
		return _for_tech("solar")
	var slots := sim.worlds[world].slots
	for i in slots.size():
		if slots[i].building in ["solar", "reactor"] and not sim.upgrade_cost(world, i).is_empty():
			return {"do": "upgrade", "world": world, "slot": i}
	return _build("solar", "", world)


# --- where to build -----------------------------------------------------------

func _build(building: String, recipe: String = "", world: int = -1) -> Dictionary:
	var worlds := [sim.worlds[world]] if world >= 0 else sim.worlds
	var place := {}
	for candidate: WorldState in worlds:
		if not candidate.colonized:
			continue
		if building == "miner":
			for i in candidate.slots.size():
				if candidate.slots[i].deposit >= 0 and candidate.slots[i].is_empty() and _free(candidate.index, i):
					return {"do": "build", "world": candidate.index, "slot": i, "building": building, "recipe": "", "item": candidate.slots[i].deposit}
			continue
		for i in candidate.slots.size():
			if candidate.slots[i].deposit >= 0 or not candidate.slots[i].is_empty() or not _free(candidate.index, i):
				continue
			var intention := {"do": "build", "world": candidate.index, "slot": i, "building": building, "recipe": recipe, "item": -1}
			if would_connect(candidate, i, building, recipe):
				return intention
			if place.is_empty():
				place = intention
	if not place.is_empty():
		return place
	return _make_room(building, recipe, world)


## Every slot is taken: retool or clear the machine that will be missed least.
func _make_room(building: String, recipe: String, world: int) -> Dictionary:
	var best := {}
	var least := INF
	for candidate in sim.worlds:
		if not candidate.colonized or (world >= 0 and candidate.index != world):
			continue
		for i in candidate.slots.size():
			var slot := candidate.slots[i]
			if slot.deposit >= 0 or slot.is_empty() or not _free(candidate.index, i) or (slot.recipe == recipe and recipe != ""):
				continue
			var loss := _loss(candidate, slot)
			var retool := slot.building == building and recipe != ""
			if retool:
				loss -= 0.5
			if loss < least:
				least = loss
				best = {"do": "recipe", "world": candidate.index, "slot": i, "recipe": recipe} if retool else {"do": "clear", "world": candidate.index, "slot": i}
	return best


## How much a machine would be missed; INF when it must stay.
func _loss(world: WorldState, slot: SlotState) -> float:
	match slot.building:
		"solar":
			var supply := sim.db.building("solar").power_supply * slot.level * world.def.solar * sim.mods.mul("solar") * slot.boost
			var spare := sim.economy.power_supply[world.index] - supply - sim.economy.power_demand[world.index] * 1.2
			return 2.0 + 0.01 * slot.level if spare > 0.0 else INF
		"lab":
			if _count("lab") < 2 or slot.machine >= _limits.size() or slot.machine < 0:
				return INF
			return 1.0 + 0.01 * slot.level if _utilization[slot.machine] < 0.5 else 5.0
		"amplifier":
			return 1.5 + 0.01 * slot.level
		"depot":
			return 2.5 + 0.01 * slot.level
		"smelter", "assembler":
			if slot.machine < 0:
				return 0.0
			if slot.machine >= _limits.size() or not _others_suffice(slot):
				return INF
			var idle := _limits[slot.machine] == LIMIT_OUTPUT and _utilization[slot.machine] < 0.5
			return 0.01 * slot.level if idle else 3.0 + _utilization[slot.machine]
	return INF


## Could the other makers of its product cover what is used, and match this one?
## An idle machine may still be the one everything will lean on in a minute.
func _others_suffice(slot: SlotState) -> bool:
	var product := sim.economy.product_of(slot)
	if product < 0:
		return true
	var others := 0.0
	var used := 0.0
	for world in sim.worlds:
		used += sim.economy.used[sim.economy.cell(world.index, product)]
		for other in world.slots:
			if other != slot and sim.economy.product_of(other) == product:
				others += sim.economy.static_rate(other) * _output_of(other)
	return others >= maxf(used * 1.25, sim.economy.static_rate(slot) * _output_of(slot))


func _output_of(slot: SlotState) -> float:
	return float(sim.db.recipe(slot.recipe).output_items[sim.economy.product_of(slot)]) if slot.recipe != "" else 1.0


## Would this machine share a pipe with a neighbour? `ignoring` is a slot that
## is about to be vacated.
func would_connect(world: WorldState, slot: int, building: String, recipe: String, ignoring: int = -1) -> bool:
	var probe := SlotState.new()
	probe.building = building
	probe.recipe = recipe
	for n: int in [world.left_of(slot), world.right_of(slot)]:
		if n != ignoring and n != slot and not world.slots[n].is_empty() and sim.economy.pipe_item(probe, world.slots[n]) >= 0:
			return true
	return false


# --- small questions ----------------------------------------------------------

func tech_unlocking(kind: String, id: String) -> String:
	for tech in sim.db.techs:
		for effect: Dictionary in tech.effects:
			if effect["op"] == "unlock" and effect["kind"] == kind and effect["id"] == id:
				return tech.id
	return ""


func _count(building: String) -> int:
	var total := 0
	for world in sim.worlds:
		if world.colonized:
			total += world.count(building)
	return total


func _free(world: int, slot: int) -> bool:
	return sim.queue.at_slot(world, slot) == null


func _bare_vein(world: int, item: int) -> int:
	var slots := sim.worlds[world].slots
	for i in slots.size():
		if slots[i].deposit == item and slots[i].is_empty() and _free(world, i):
			return i
	return -1


func _made_everywhere(item: int) -> float:
	return sim.economy.flow[item]


func _connected(from: int, to: int) -> bool:
	var seen := {from: true}
	var frontier := [from]
	while not frontier.is_empty():
		var at: int = frontier.pop_back()
		if at == to:
			return true
		for link in sim.fleet.links:
			if link.a == at or link.b == at:
				var next := link.other(at)
				if not seen.has(next):
					seen[next] = true
					frontier.append(next)
	return false

