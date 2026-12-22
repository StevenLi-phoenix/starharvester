class_name Fleet
extends RefCounted
## Lanes, ships and the cargo policy. Players only draw lanes and assign ships;
## what to carry is worked out from who produces and who consumes each item.

## Fraction of a full hold that justifies leaving at once.
const GOOD_LOAD := 0.35
const MAX_WAIT := 3.0
const FILL_BLEND := 0.12
## Seconds of consumption a destination tries to keep in stock.
const BUFFER_SECONDS := 90.0
## Materials every home depot should pile up for construction.
const BUILD_WEIGHT := 0.35

var sim: Sim
var db: GameDB
var links: Array[FleetLink] = []
var ships: Array[Ship] = []
var _next_id: int = 1
var _next_event: int = 0

## Per world, wanted stock level of each item (0 = not wanted here).
var _target: PackedFloat64Array = []
## Part of the target that local machines need themselves.
var _own_need: PackedFloat64Array = []
## Cells wanted only as construction stock.
var _is_stockpile_goal: PackedByteArray = []
## "from:to" -> items allowed on that hop.
var _manifest: Dictionary = {}
var _in_transit: PackedFloat64Array = []
var _build_items: PackedInt32Array = []


func _init(p_sim: Sim) -> void:
	sim = p_sim
	db = sim.db
	_build_items = _collect_build_items()
	_in_transit.resize(db.items.size() * db.worlds.size())


func _collect_build_items() -> PackedInt32Array:
	var seen := {}
	for building in db.buildings:
		for cost: Dictionary in building.levels:
			for id in cost:
				seen[id] = true
	for world in db.worlds:
		for id in world.cost:
			seen[id] = true
	var result := PackedInt32Array()
	for item in db.items:
		if seen.has(item.id):
			result.append(item.index)
	return result


# --- fleet size ---------------------------------------------------------------

func capacity() -> float:
	return db.balance.ship_capacity * sim.mods.mul("ship.capacity")


func speed() -> float:
	return db.balance.ship_speed * sim.mods.mul("ship.speed")


func next_ship_cost() -> Dictionary:
	var balance := db.balance
	var owned := ships.size() + sim.queue.pending_ships()
	var factor := pow(balance.ship_cost_growth, owned) * sim.mods.mul("ship.cost")
	var cost := {}
	for id in balance.ship_cost:
		cost[id] = balance.ship_cost[id] * factor
	if owned >= balance.ship_motor_from:
		cost["motor"] = 4.0 * factor
	if owned >= balance.ship_alloy_from:
		cost["alloy"] = 6.0 * factor
	for id in cost:
		cost[id] = maxf(1.0, roundf(cost[id]))
	return db.cost(cost)


func ships_on(link: int) -> int:
	var total := 0
	for ship in ships:
		if ship.link == link:
			total += 1
	return total


func idle_ships() -> int:
	return ships_on(-1)


func add_ship(world: int, link: int = -1) -> Ship:
	var ship := Ship.new()
	ship.id = _next_id
	_next_id += 1
	ship.from = world
	ship.to = world
	ship.link = link
	ship.event_tick = sim.tick + 1
	ships.append(ship)
	_next_event = mini(_next_event, ship.event_tick)
	return ship


func find_link(a: int, b: int) -> int:
	for i in links.size():
		if links[i].connects(a, b):
			return i
	return -1


func add_link(a: int, b: int) -> int:
	var link := FleetLink.new()
	link.a = a
	link.b = b
	links.append(link)
	rebuild()
	return links.size() - 1


func remove_link(index: int) -> void:
	links.remove_at(index)
	for ship in ships:
		if ship.link == index:
			ship.link = -1
		elif ship.link > index:
			ship.link -= 1
	rebuild()


## Moves a pooled ship onto the link. False when the pool is empty.
func assign_idle(link: int) -> bool:
	var best: Ship = null
	for ship in ships:
		if ship.link == -1:
			# Prefer one that is already at either end.
			if ship.state == Ship.State.DOCKED and (ship.from == links[link].a or ship.from == links[link].b):
				best = ship
				break
			if best == null:
				best = ship
	if best == null:
		return false
	best.link = link
	if best.state == Ship.State.DOCKED:
		best.event_tick = sim.tick + 1
		_next_event = mini(_next_event, best.event_tick)
	return true


func release(link: int) -> bool:
	for i in range(ships.size() - 1, -1, -1):
		if ships[i].link == link:
			ships[i].link = -1
			return true
	return false


# --- routing ------------------------------------------------------------------

## Recomputes which item may travel along which lane, in which direction.
func rebuild() -> void:
	var item_count := db.items.size()
	var world_count := db.worlds.size()
	var cells := item_count * world_count
	_target = PackedFloat64Array()
	_target.resize(cells)
	_own_need = PackedFloat64Array()
	_own_need.resize(cells)
	_is_stockpile_goal = PackedByteArray()
	_is_stockpile_goal.resize(cells)
	_manifest = {}

	var producers: Array[PackedInt32Array] = []
	producers.resize(item_count)
	var demand := PackedFloat64Array()
	demand.resize(cells)
	for world in sim.worlds:
		if not world.colonized:
			continue
		for slot in world.slots:
			if slot.is_empty():
				continue
			var product := sim.economy.product_of(slot)
			if product >= 0 and not producers[product].has(world.index):
				producers[product].append(world.index)
			var inputs := sim.economy.inputs_of(slot)
			if inputs.is_empty() and slot.building == "lab":
				inputs = sim.research.known_packs()
			for item in inputs:
				demand[world.index * item_count + item] += maxf(0.05, inputs[item] * sim.economy.nominal_rate(world.index, slot))

	var next_hop := _next_hops()
	var ship_load := capacity()
	var fuel := db.item("fuel").index
	for item in item_count:
		if producers[item].is_empty() and sim.economy.home_stock(item) < 1.0:
			continue
		var sinks := {}
		for w in world_count:
			var need := demand[w * item_count + item]
			if need > 0.0:
				sinks[w] = maxf(need * BUFFER_SECONDS, ship_load * 1.5)
				_own_need[w * item_count + item] = need
		if _build_items.has(item):
			if not sinks.has(Sim.HOME):
				_is_stockpile_goal[item] = 1
			sinks[Sim.HOME] = INF
		if item == fuel:
			for w in world_count:
				if not next_hop[w].is_empty() and not sinks.has(w):
					sinks[w] = 20.0
		for sink: int in sinks:
			var cell := sink * item_count + item
			_target[cell] = maxf(_target[cell], sinks[sink])
			var sources := producers[item].duplicate()
			if sources.is_empty():
				sources.append(Sim.HOME)
			for source in sources:
				_mark_route(source, sink, item, next_hop, ship_load, item_count)

	for w in world_count:
		var cap := sim.economy.capacity(w)
		for item in item_count:
			var cell := w * item_count + item
			_target[cell] = minf(_target[cell], cap)


func _mark_route(source: int, sink: int, item: int, next_hop: Array, ship_load: float, item_count: int) -> void:
	var at := source
	while at != sink:
		var step: int = next_hop[at].get(sink, -1)
		if step < 0:
			return
		var key := at * 64 + step
		if not _manifest.has(key):
			_manifest[key] = PackedInt32Array()
		if not _manifest[key].has(item):
			_manifest[key].append(item)
		if step != sink:
			var cell := step * item_count + item
			_target[cell] = maxf(_target[cell], ship_load * 4.0)
		at = step


## next_hop[from][to] over the lane graph, by hop count (breadth first).
func _next_hops() -> Array:
	var neighbours := []
	for w in db.worlds.size():
		neighbours.append([])
	for link in links:
		neighbours[link.a].append(link.b)
		neighbours[link.b].append(link.a)
	var result := []
	for w in db.worlds.size():
		result.append({})
	for goal in db.worlds.size():
		var frontier: Array = [goal]
		var seen := {goal: true}
		while not frontier.is_empty():
			var current: int = frontier.pop_front()
			for next: int in neighbours[current]:
				if not seen.has(next):
					seen[next] = true
					result[next][goal] = current
					frontier.append(next)
	return result


func items_between(from: int, to: int) -> PackedInt32Array:
	return _manifest.get(from * 64 + to, PackedInt32Array())


func target(world: int, item: int) -> float:
	return _target[world * db.items.size() + item]


# --- flying -------------------------------------------------------------------

func next_event_tick() -> int:
	return _next_event


func process() -> void:
	if ships.is_empty():
		_next_event = sim.tick + 1000000
		return
	if sim.tick < _next_event:
		return
	var next := sim.tick + 1000000
	for ship in ships:
		if ship.event_tick <= sim.tick:
			if ship.state == Ship.State.FLYING:
				_arrive(ship)
			else:
				_try_depart(ship)
		next = mini(next, ship.event_tick)
	_next_event = next


func _arrive(ship: Ship) -> void:
	for item in ship.cargo:
		var amount: float = ship.cargo[item]
		_in_transit[ship.to * db.items.size() + item] -= amount
		sim.economy.add(ship.to, item, amount)
	if not ship.cargo.is_empty():
		sim.cargo_delivered.emit(ship.to, ship.cargo)
	ship.cargo = {}
	ship.state = Ship.State.DOCKED
	ship.from = ship.to
	ship.waited = 0.0
	ship.event_tick = sim.tick + roundi(db.balance.ship_dock_time / Sim.STEP)


func _try_depart(ship: Ship) -> void:
	if ship.link < 0:
		ship.event_tick = sim.tick + 50
		return
	var link := links[ship.link]
	if ship.from != link.a and ship.from != link.b:
		# Reassigned from elsewhere: ferry to the nearer end, empty.
		_depart(ship, link.a if sim.orrery.distance(ship.from, link.a, sim.time()) < sim.orrery.distance(ship.from, link.b, sim.time()) else link.b, {})
		return
	var destination := link.other(ship.from)
	var hold := capacity()
	var cargo := _plan_cargo(ship.from, destination, hold)
	var total := 0.0
	for item in cargo:
		total += cargo[item]
	var waiting := _waiting(destination, ship.from, hold)
	link.backlog += (maxf(_waiting(ship.from, destination, INF), _waiting(destination, ship.from, INF)) / hold - link.backlog) * FILL_BLEND
	if total >= hold * GOOD_LOAD or waiting >= hold * GOOD_LOAD or (ship.waited >= MAX_WAIT and total >= 1.0):
		link.fill += (total / hold - link.fill) * FILL_BLEND
		_depart(ship, destination, cargo)
		return
	ship.waited += 1.0
	if total < 1.0:
		link.fill += (0.0 - link.fill) * FILL_BLEND * 0.5
	ship.event_tick = sim.tick + 10


func _depart(ship: Ship, destination: int, cargo: Dictionary) -> void:
	for item in cargo:
		cargo[item] = sim.economy.take(ship.from, item, cargo[item])
		_in_transit[destination * db.items.size() + item] += cargo[item]
	var travel_speed := speed()
	var fuel := db.item("fuel").index
	ship.boosted = sim.economy.stock(ship.from, fuel) >= 1.0
	if ship.boosted:
		sim.economy.take(ship.from, fuel, 1.0)
		travel_speed *= db.balance.fuel_speed
	var now := sim.time()
	var duration := Trajectory.travel_time(sim.orrery, ship.from, destination, now, travel_speed)
	ship.cargo = cargo
	ship.state = Ship.State.FLYING
	ship.to = destination
	ship.depart_tick = sim.tick
	ship.event_tick = sim.tick + maxi(5, roundi(duration / Sim.STEP))
	ship.start = sim.orrery.position(ship.from, now)
	ship.end = sim.orrery.position(destination, ship.event_tick * Sim.STEP)


## How much of an item may leave `from` for `to` right now.
func _movable(from: int, to: int, item: int) -> float:
	var n := db.items.size()
	var economy := sim.economy
	var here := economy.stock(from, item)
	if here < 1.0:
		return 0.0
	var goal := _target[to * n + item]
	var there := economy.stock(to, item) + _in_transit[to * n + item]
	var room := goal - there
	if room < 1.0:
		return 0.0
	var own := _own_need[from * n + item]
	if own > 0.0 or (from == Sim.HOME and _build_items.has(item)):
		# Both ends want it: share so that the emptier side catches up.
		var goal_here := maxf(_target[from * n + item], 1.0)
		if here / goal_here <= there / maxf(goal, 1.0) + 0.05:
			return 0.0
		here = minf(here * 0.5, here - minf(own * 10.0, here * 0.5))
	return minf(here, room)


func _waiting(from: int, to: int, enough: float) -> float:
	var total := 0.0
	for item in items_between(from, to):
		total += _movable(from, to, item)
		if total >= enough:
			break
	return total


func _plan_cargo(from: int, to: int, hold: float) -> Dictionary:
	var n := db.items.size()
	var amounts := {}
	var weights := {}
	var weight_total := 0.0
	for item in items_between(from, to):
		var movable := _movable(from, to, item)
		if movable < 1.0:
			continue
		var goal := maxf(_target[to * n + item], 1.0)
		var there := sim.economy.stock(to, item) + _in_transit[to * n + item]
		var weight := clampf(1.0 - there / goal, 0.02, 1.0)
		if _is_stockpile_goal[to * n + item]:
			weight *= BUILD_WEIGHT
		amounts[item] = movable
		weights[item] = weight
		weight_total += weight
	if amounts.is_empty():
		return {}
	var cargo := {}
	var left := hold
	for item in amounts:
		var share := floorf(minf(amounts[item], hold * weights[item] / weight_total))
		if share > 0.0:
			cargo[item] = share
			left -= share
	# Fill what is left with whatever is still waiting, neediest first.
	var order := amounts.keys()
	order.sort_custom(func(x: int, y: int) -> bool:
		return weights[x] > weights[y] if weights[x] != weights[y] else x < y)
	for item in order:
		if left < 1.0:
			break
		var extra := floorf(minf(left, amounts[item] - cargo.get(item, 0.0)))
		if extra > 0.0:
			cargo[item] = cargo.get(item, 0.0) + extra
			left -= extra
	return cargo
