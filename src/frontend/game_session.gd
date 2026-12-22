class_name GameSession
extends Node
## Owns the running Sim: real-time stepping, autosave and offline catch-up.

signal sim_changed(sim: Sim)

const AUTOSAVE_SECONDS := 30.0
const MAX_TICKS_PER_FRAME := 20

var sim: Sim
var store: SaveStore
var paused: bool = false
## The system only serves as a backdrop: no hints, no counters.
var scenery: bool = false
## True while a menu that hides the game is open.
var held: bool = true
var saving_enabled: bool = true

## Solver read-outs, fetched once per frame for all views.
var utilization: PackedFloat64Array = []
var limits: PackedInt32Array = []
var limit_cells: PackedInt32Array = []

## Ticks spent away that still have to be simulated.
var pending: int = 0

var _accumulator: float = 0.0
var _since_save: float = 0.0


func _init(p_store: SaveStore = null) -> void:
	store = p_store if p_store != null else SaveStore.new()


func start(new_sim: Sim) -> void:
	if sim != null:
		sim.dispose()
	sim = new_sim
	pending = 0
	_accumulator = 0.0
	_since_save = 0.0
	paused = false
	sim_changed.emit(sim)


## Simulates up to `ticks` of the time spent away.
func catch_up(ticks: int) -> void:
	var chunk := mini(ticks, pending)
	pending -= chunk
	sim.advance_ticks(chunk)


## Continuous simulation time in seconds, for smooth drawing between ticks.
func now() -> float:
	return sim.time() + _accumulator if sim != null else 0.0


func now_ticks() -> float:
	return sim.tick + _accumulator / Sim.STEP if sim != null else 0.0


func is_running() -> bool:
	return sim != null and not paused and not held


func read_machines() -> void:
	utilization = sim.economy.native.get_utilization()
	limits = sim.economy.native.get_limits()
	limit_cells = sim.economy.native.get_limit_cells()


func _process(delta: float) -> void:
	if sim == null:
		return
	if is_running():
		_step(delta)
	read_machines()


func _step(delta: float) -> void:
	_accumulator += minf(delta, 0.25)
	var ticks := mini(int(_accumulator / Sim.STEP), MAX_TICKS_PER_FRAME)
	if ticks > 0:
		_accumulator -= ticks * Sim.STEP
		sim.advance_ticks(ticks)
	_since_save += delta
	if _since_save >= AUTOSAVE_SECONDS:
		save()


func save() -> void:
	_since_save = 0.0
	if sim == null or not saving_enabled:
		return
	# Closing the game in the middle of the time-lapse must not lose the hours.
	catch_up(pending)
	var error := store.save(sim, Time.get_unix_time_from_system())
	if error != OK:
		push_error("Save failed: %s" % error_string(error))


func _notification(what: int) -> void:
	# The parts of a Sim refer to each other and would never be freed.
	if what == NOTIFICATION_PREDELETE and sim != null:
		sim.dispose()
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save()
