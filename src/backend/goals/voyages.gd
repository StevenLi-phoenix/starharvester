class_name Voyages
extends RefCounted
## After the ending: seed ships. Each takes three kinds of goods from the home
## store, waits for the word to go, leaves for another star and lights it. Every
## star adds to all output, every finished constellation refills the surges.

## Stars per constellation.
const CONSTELLATIONS: Array[int] = [5, 6, 7, 8]
const KINDS := 3
## A cargo is what the system makes of an item in this many minutes, but not more
## than one home store, and a little more with every ship ...
const MINUTES := 2.0
const LEAST := 60.0
const GROWTH := 0.1
const MOST_GROWTH := 2.0
## ... and loading takes at least this many seconds, however full the store is.
const LOADING := 75.0
## Seconds over which production is averaged, so that a surge does not count.
const STEADY := 180.0
## Finished goods only: most of what lies in between is used up on the way.
const GOODS: Array[String] = ["circuit", "motor", "core", "frame", "cell"]

var sim: Sim
## Seed ships sent so far.
var launched: int = 0
## Item index -> needed, and loaded so far.
var cargo: Dictionary = {}
var loaded: Dictionary = {}
## Item index -> best steady output per minute seen so far, and the present one.
var best: Dictionary = {}
var steady: Dictionary = {}


func _init(p_sim: Sim) -> void:
	sim = p_sim


static func total_stars() -> int:
	var total := 0
	for stars in CONSTELLATIONS:
		total += stars
	return total


func is_open() -> bool:
	return sim.dyson.is_complete()


func wants(item: int) -> bool:
	return cargo.has(item) and loaded.get(item, 0.0) < cargo[item]


## 0..1 over the whole hold.
func progress() -> float:
	var share := 0.0
	for item: int in cargo:
		share += loaded.get(item, 0.0) / cargo[item]
	return share / maxf(cargo.size(), 1.0)


## What the ship waits for most, or -1.
func scarcest() -> int:
	var worst := -1
	var least := 0.999
	for item: int in cargo:
		var share: float = loaded.get(item, 0.0) / cargo[item]
		if share < least:
			least = share
			worst = item
	return worst


func process(seconds: float) -> void:
	if sim.dyson.panels == 0:
		return
	var weight := seconds / STEADY
	for id in GOODS:
		var item := sim.db.item(id).index
		steady[item] = lerpf(steady.get(item, 0.0), sim.economy.flow[item] * 60.0, weight)
		best[item] = maxf(best.get(item, 0.0), steady[item])
	if not is_open():
		return
	if cargo.is_empty():
		_plan()
		return
	# A line that was torn down must not hold the ship for good.
	if sim.tick % 200 == 0:
		_replace_unmade()
	for item: int in cargo:
		if not wants(item) or _is_ordered(item):
			continue
		var most := minf(cargo[item] - loaded.get(item, 0.0), cargo[item] * seconds / LOADING)
		# Machines at home keep at least as much as the ship takes.
		loaded[item] = loaded.get(item, 0.0) + sim.economy.take(Sim.HOME, item, minf(most, sim.economy.home_stock(item) * 0.5))


func is_ready() -> bool:
	return not cargo.is_empty() and cargo.keys().all(func(item: int) -> bool: return loaded.get(item, 0.0) >= cargo[item] - 0.001)


## The ship waits for the player: a sky that fills by itself is nobody's sky.
func launch() -> bool:
	if not is_open() or not is_ready():
		return false
	launched += 1
	cargo = {}
	loaded = {}
	if closes_constellation(launched):
		sim.surge.grant(sim.surge.capacity())
	_plan()
	sim.seed_launched.emit(launched)
	return true


## Was this the last star of a constellation?
static func closes_constellation(number: int) -> bool:
	var star := posmod(number - 1, total_stars()) + 1
	for stars in CONSTELLATIONS:
		star -= stars
		if star == 0:
			return true
	return false


func _plan() -> void:
	var options := _makeable()
	var chosen := {}
	for k in mini(KINDS, options.size()):
		chosen[options[(launched * KINDS + k) % options.size()]] = true
	# Always in the order of the list, as a loaded game has it.
	for item in options:
		if chosen.has(item):
			cargo[item] = _amount(item)
	sim.mark_dirty()


func _replace_unmade() -> void:
	var options := _makeable()
	for item: int in cargo.keys():
		if not wants(item) or options.has(item):
			continue
		var spare := options.filter(func(other: int) -> bool: return not cargo.has(other))
		if spare.is_empty() and cargo.size() == 1:
			continue
		# What is aboard already goes back to the store it came from.
		sim.economy.refund(item, loaded.get(item, 0.0))
		cargo.erase(item)
		loaded.erase(item)
		if not spare.is_empty():
			cargo[spare[0]] = _amount(spare[0])
			_sort_hold()
		sim.mark_dirty()


func _sort_hold() -> void:
	var sorted := {}
	for id in GOODS:
		var item := sim.db.item(id).index
		if cargo.has(item):
			sorted[item] = cargo[item]
	cargo = sorted


func _amount(item: int) -> float:
	var room := sim.economy.capacity(Sim.HOME) * (1.0 + minf(GROWTH * launched, MOST_GROWTH))
	return float(Goals.round_up(clampf(best.get(item, 0.0) * MINUTES, LEAST, room)))


## Goods whose whole line stands, from the ore up.
func _makeable() -> Array[int]:
	var makers := {}
	for world in sim.worlds:
		if world.colonized:
			for slot in world.slots:
				var product := sim.economy.product_of(slot)
				if product >= 0 and not makers.has(product):
					makers[product] = sim.economy.inputs_of(slot).keys()
	var result: Array[int] = []
	for id in GOODS:
		var item := sim.db.item(id).index
		if _stands(item, makers):
			result.append(item)
	return result


func _stands(item: int, makers: Dictionary) -> bool:
	return makers.has(item) and makers[item].all(func(input: int) -> bool: return _stands(input, makers))


## Blueprints come first.
func _is_ordered(item: int) -> bool:
	for entry in sim.queue.entries:
		if entry.missing(item) > 0.0:
			return true
	return false
