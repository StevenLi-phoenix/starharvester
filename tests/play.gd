class_name Play
extends RefCounted
## Shared test helpers: ready-made situations and whole-state comparison.


## A Sim that a normal bot has played for `seconds`.
static func after(seconds: float, seed_value: int = 5, style: String = "normal") -> Sim:
	var sim := Sim.new(null, seed_value)
	var bot := Bot.new(sim, style, seed_value)
	while sim.time() < seconds:
		bot.think()
		sim.advance(1.0)
	bot.plan.sim = null
	return sim


## Rich, everything researched up to (and excluding) nothing: for order tests.
static func rich(amount: float = 140.0) -> Sim:
	var sim := Sim.new()
	for item in sim.db.items:
		sim.economy.add(Sim.HOME, item.index, amount)
	return sim


static func unlock_all(sim: Sim) -> void:
	for tech in sim.db.techs:
		if not tech.endless:
			sim.research.completed[tech.id] = 1
	sim.refresh_unlocks()
	sim.rebuild()


static func fingerprint(sim: Sim) -> String:
	return JSON.stringify(SaveCodec.encode(sim), "", true, true).sha256_text()


static func copy_of(sim: Sim) -> Sim:
	return SaveCodec.decode(JSON.parse_string(JSON.stringify(SaveCodec.encode(sim), "", true, true)))


## First place where two games differ by more than the text form of a number
## can hold, or "".
static func difference(a: Sim, b: Sim) -> String:
	return _compare("", SaveCodec.encode(a), SaveCodec.encode(b))


static func _compare(path: String, x: Variant, y: Variant) -> String:
	if x is Dictionary and y is Dictionary:
		if x.size() != y.size():
			return "%s has %d entries, not %d" % [path, y.size(), x.size()]
		for key: Variant in x:
			var found := _compare("%s/%s" % [path, key], x[key], y.get(key))
			if found != "":
				return found
		return ""
	if x is Array and y is Array:
		if x.size() != y.size():
			return "%s has %d entries, not %d" % [path, y.size(), x.size()]
		for i in x.size():
			var found := _compare("%s/%d" % [path, i], x[i], y[i])
			if found != "":
				return found
		return ""
	if (x is float or x is int) and (y is float or y is int):
		return "" if absf(x - y) <= 1e-7 * maxf(1.0, absf(x)) else "%s: %s is not %s" % [path, y, x]
	return "" if x == y else "%s: %s is not %s" % [path, y, x]


## Everything that exists of an item: stocks, holds, blueprints and buildings.
static func total(sim: Sim, item: int) -> float:
	var sum := 0.0
	for world in sim.worlds:
		sum += sim.economy.stock(world.index, item)
	for ship in sim.fleet.ships:
		sum += ship.cargo.get(item, 0.0)
	return sum
