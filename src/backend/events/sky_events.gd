class_name SkyEvents
extends RefCounted
## Things that happen overhead. Each one is an opening, never a repair bill:
## catching a comet or popping meteors pays, ignoring them costs next to nothing.

const COMET_LIFE := 45.0
const COMET_GAP := Vector2(150.0, 260.0)
const PROBE_FLIGHT := 3.0
const METEOR_GAP := Vector2(260.0, 420.0)
const METEOR_FLIGHT := Vector2(7.0, 13.0)
const METEOR_STUN := 8.0
const FLARE_GAP := Vector2(300.0, 480.0)
const FLARE_LIFE := 25.0
const FLARE_SUNLIGHT := 3.0
## How far ahead alignments are announced.
const FORECAST := 120.0

var sim: Sim
## {} or {id, start, end, angle, spin, probe_tick}
var comet: Dictionary = {}
## {} or {id, world, start, rocks: [{hit, slot, done}]}
var meteors: Dictionary = {}
var flare_until: int = 0
var flare_start: int = 0
var aligned_worlds: PackedInt32Array = []
var _next_comet: int = -1
var _next_meteors: int = -1
var _next_flare: int = -1
var _serial: int = 0
## Only a memory of what was worked out; never saved.
var _forecast_key: String = ""
var _forecast: float = -1.0
var _forecast_until: float = -1.0


func _init(p_sim: Sim) -> void:
	sim = p_sim


func sunlight() -> float:
	return FLARE_SUNLIGHT if flare_until > sim.tick else 1.0


func process() -> void:
	_process_alignment()
	var colonies := sim.colony_count()
	_process_comet(colonies)
	_process_meteors(colonies)
	_process_flare(colonies)


func _roll(gap: Vector2) -> int:
	return sim.tick + roundi(sim.rng.randf_range(gap.x, gap.y) / Sim.STEP)


# --- alignment ----------------------------------------------------------------

func candidates() -> PackedInt32Array:
	var result := PackedInt32Array()
	for world in sim.worlds:
		if world.colonized and world.def.parent == "":
			result.append(world.index)
	return result


func width() -> float:
	return sim.db.balance.syzygy_width + sim.mods.add("syzygy.width")


## Seconds until enough worlds line up again, 0 while they do, -1 when that is
## not in sight. Orbits are clockwork, so the answer is kept until it is due.
func next_alignment() -> float:
	if not aligned_worlds.is_empty():
		return 0.0
	var now := sim.time()
	var bodies := candidates()
	var key := "%s|%s" % [bodies, width()]
	if key != _forecast_key or now >= _forecast_until:
		_forecast_key = key
		var ahead := sim.orrery.next_alignment(bodies, now, width(), FORECAST)
		_forecast = now + ahead if ahead >= 0.0 else -1.0
		_forecast_until = _forecast if ahead >= 0.0 else now + FORECAST * 0.25
	return maxf(0.0, _forecast - now) if _forecast >= 0.0 else -1.0


## The worlds that will line up next and when, as {worlds, time}; {} if unknown.
func next_group() -> Dictionary:
	if not aligned_worlds.is_empty() or next_alignment() < 0.0:
		return {}
	return {"worlds": sim.orrery.alignment(candidates(), _forecast + 0.05, width()), "time": _forecast}


func _process_alignment() -> void:
	var group := sim.orrery.alignment(candidates(), sim.time(), width())
	if group == aligned_worlds:
		return
	var started := aligned_worlds.is_empty() and not group.is_empty()
	_align(group)
	sim.economy.refresh_rates()
	if started:
		sim.stats["alignments"] = sim.stats.get("alignments", 0) + 1
		sim.surge.grant(1)
	sim.alignment_changed.emit(group)


func _align(group: PackedInt32Array) -> void:
	aligned_worlds = group
	for world in sim.worlds:
		var body := world.index if world.def.parent == "" else sim.orrery.parent(world.index)
		world.aligned = world.colonized and group.has(body)


## An alignment that was running when the game was saved goes on; it is not a new
## one, which would pay another surge.
func resume_alignment() -> void:
	aligned_worlds = PackedInt32Array()
	for world in sim.worlds:
		if world.aligned and world.def.parent == "":
			aligned_worlds.append(world.index)


## Saves up to 0.2.0-alpha.3 do not tell whether one was running. Orbits are
## clockwork, so it is worked out again for the last settlement before the save.
func recall_alignment() -> void:
	_align(sim.orrery.alignment(candidates(), (sim.tick - sim.tick % Sim.SETTLE) * Sim.STEP, width()))


# --- comet --------------------------------------------------------------------

func _process_comet(colonies: int) -> void:
	if colonies < 2:
		return
	if _next_comet < 0:
		_next_comet = _roll(COMET_GAP)
	if comet.is_empty():
		if sim.tick >= _next_comet:
			_serial += 1
			comet = {
				"id": _serial,
				"start": sim.tick,
				"end": sim.tick + roundi(COMET_LIFE / Sim.STEP),
				"angle": sim.rng.randf() * TAU,
				"spin": 1.0 if sim.rng.randf() < 0.5 else -1.0,
				"probe": -1,
			}
			sim.comet_appeared.emit()
		return
	if comet["probe"] >= 0 and sim.tick >= comet["probe"]:
		_finish_comet(true)
	elif comet["probe"] < 0 and sim.tick >= comet["end"]:
		_finish_comet(sim.mods.add("auto_catch") > 0.0)


func catch_comet() -> bool:
	if comet.is_empty() or comet["probe"] >= 0:
		return false
	comet["probe"] = sim.tick + roundi(PROBE_FLIGHT / Sim.STEP)
	sim.comet_probed.emit()
	return true


func _finish_comet(caught: bool) -> void:
	comet = {}
	_next_comet = _roll(COMET_GAP)
	var loot := {}
	if caught:
		loot = _loot(40.0, 40.0, 3)
		sim.stats["comets"] = sim.stats.get("comets", 0) + 1
		sim.surge.grant(1)
	sim.comet_gone.emit(loot)


# --- meteors ------------------------------------------------------------------

func _process_meteors(colonies: int) -> void:
	if colonies < 3:
		return
	if _next_meteors < 0:
		_next_meteors = _roll(METEOR_GAP)
	if meteors.is_empty():
		if sim.tick >= _next_meteors:
			_spawn_meteors()
		return
	var open := 0
	for i in meteors["rocks"].size():
		var rock: Dictionary = meteors["rocks"][i]
		if rock["done"]:
			continue
		if sim.tick < rock["hit"]:
			open += 1
			continue
		if sim.mods.add("auto_catch") > 0.0:
			pop_meteor(i)
			continue
		rock["done"] = true
		var slot := sim.worlds[meteors["world"]].slots[rock["slot"]]
		slot.stunned_until = sim.tick + roundi(METEOR_STUN / Sim.STEP)
		sim.economy.refresh_rates()
		sim.meteor_hit.emit(meteors["world"], rock["slot"])
	if open == 0:
		meteors = {}
		_next_meteors = _roll(METEOR_GAP)


func _spawn_meteors() -> void:
	var targets: Array[int] = []
	for world in sim.worlds:
		if world.colonized:
			targets.append(world.index)
	_serial += 1
	var target := targets[sim.rng.randi() % targets.size()]
	var rocks := []
	for i in sim.rng.randi_range(5, 8):
		rocks.append({
			"hit": sim.tick + roundi(sim.rng.randf_range(METEOR_FLIGHT.x, METEOR_FLIGHT.y) / Sim.STEP),
			"slot": sim.rng.randi() % sim.worlds[target].slots.size(),
			"done": false,
		})
	meteors = {"id": _serial, "world": target, "start": sim.tick, "rocks": rocks}
	sim.meteors_appeared.emit(target)


func pop_meteor(index: int) -> bool:
	if meteors.is_empty() or index < 0 or index >= meteors["rocks"].size():
		return false
	var rock: Dictionary = meteors["rocks"][index]
	if rock["done"]:
		return false
	rock["done"] = true
	var loot := _loot(5.0, 6.0, 1)
	sim.stats["meteors"] = sim.stats.get("meteors", 0) + 1
	sim.meteor_popped.emit(meteors["world"], index, loot)
	return true


# --- flare --------------------------------------------------------------------

func _process_flare(colonies: int) -> void:
	if colonies < 2 or not sim.is_building_unlocked("solar"):
		return
	if _next_flare < 0:
		_next_flare = _roll(FLARE_GAP)
	if flare_until > 0:
		if sim.tick >= flare_until:
			flare_until = 0
			_next_flare = _roll(FLARE_GAP)
			sim.economy.refresh_power()
			sim.flare_changed.emit(false)
	elif sim.tick >= _next_flare:
		flare_start = sim.tick
		flare_until = sim.tick + roundi(FLARE_LIFE / Sim.STEP)
		sim.economy.refresh_power()
		sim.flare_changed.emit(true)


# --- loot ---------------------------------------------------------------------

## A few goods the player already makes, worth `seconds` of current production.
func _loot(seconds: float, minimum: float, kinds: int) -> Dictionary:
	var pool: Array[int] = []
	for item in sim.db.items:
		if item.tier <= 3 and sim.economy.flow[item.index] > 0.02:
			pool.append(item.index)
	var loot := {}
	var yield_factor := sim.mods.mul("comet.yield")
	for i in mini(kinds, pool.size()):
		var item: int = pool.pop_at(sim.rng.randi() % pool.size())
		var amount := roundf(maxf(minimum, sim.economy.flow[item] * seconds) * yield_factor)
		var stored := sim.economy.add(Sim.HOME, item, amount)
		if stored >= 1.0:
			loot[item] = stored
	return loot


func to_dict() -> Dictionary:
	return {
		"comet": comet.duplicate(true),
		"meteors": meteors.duplicate(true),
		"flare_start": flare_start,
		"flare_until": flare_until,
		"next": [_next_comet, _next_meteors, _next_flare],
		"serial": _serial,
	}


func from_dict(data: Dictionary) -> void:
	comet = SaveCodec.ints(data.get("comet", {}), ["id", "start", "end", "probe"])
	meteors = SaveCodec.ints(data.get("meteors", {}), ["id", "world", "start"])
	if not meteors.is_empty():
		for i in meteors["rocks"].size():
			meteors["rocks"][i] = SaveCodec.ints(meteors["rocks"][i], ["hit", "slot"])
	flare_start = int(data.get("flare_start", 0))
	flare_until = int(data.get("flare_until", 0))
	var next: Array = data.get("next", [-1, -1, -1])
	_next_comet = int(next[0])
	_next_meteors = int(next[1])
	_next_flare = int(next[2])
	_serial = int(data.get("serial", 0))
