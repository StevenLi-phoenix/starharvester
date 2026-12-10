class_name OrbitalSystem
extends RefCounted

var _solver: RefCounted = null
var _cache: OrbitCache = OrbitCache.new()
var _kepler: KeplerSolver = KeplerSolver.new()
var _bodies: Dictionary = {}
var _orbital_elements: Dictionary = {}
var _approximate_mode := false
var _time_scale_threshold := 100.0
var _mu := 1.0

signal mode_changed(approximate: bool)


func init_solver(use_native: bool = true) -> void:
	if use_native and ClassDB.class_exists(&"NBodySolver"):
		_solver = ClassDB.instantiate(&"NBodySolver")
		_solver.set_gravitational_constant(_mu)
	else:
		_solver = null


func set_mu(mu: float) -> void:
	_mu = mu
	if _solver and _solver.has_method("set_gravitational_constant"):
		_solver.set_gravitational_constant(mu)


func add_body(id: int, mass: float, pos: Vector2, vel: Vector2, is_test_particle: bool = false) -> void:
	_bodies[id] = {
		"mass": mass,
		"position": pos,
		"velocity": vel,
		"is_test_particle": is_test_particle,
	}
	if _solver:
		_solver.add_body(id, mass, pos, vel, is_test_particle)

	_orbital_elements[id] = _kepler.state_to_elements(pos, vel, _mu)


func remove_body(id: int) -> void:
	_bodies.erase(id)
	_orbital_elements.erase(id)
	if _solver:
		_solver.remove_body(id)


func tick(delta: float, game_time: float, time_scale: float = 1.0) -> void:
	var new_approx := time_scale >= _time_scale_threshold
	if new_approx != _approximate_mode:
		_approximate_mode = new_approx
		mode_changed.emit(_approximate_mode)

	if _approximate_mode:
		_tick_kepler(delta, game_time)
	else:
		_tick_nbody(delta, game_time)


func _tick_nbody(delta: float, game_time: float) -> void:
	if _solver == null:
		_tick_kepler(delta, game_time)
		return

	var substeps := maxi(1, int(delta / 0.01))
	var sub_dt := delta / float(substeps)
	_solver.step_n(sub_dt, substeps)

	for id in _bodies:
		var pos: Vector2 = _solver.get_position(id)
		var vel: Vector2 = _solver.get_velocity(id)
		_bodies[id]["position"] = pos
		_bodies[id]["velocity"] = vel
		_cache.record(id, game_time, pos, vel)


func _tick_kepler(delta: float, game_time: float) -> void:
	for id in _bodies:
		if not _orbital_elements.has(id):
			continue
		var elements: Dictionary = _orbital_elements[id]
		var pos := _kepler.solve_position(elements, delta, _mu)
		var vel := _kepler.solve_velocity(elements, delta, _mu)
		_bodies[id]["position"] = pos
		_bodies[id]["velocity"] = vel
		_cache.record(id, game_time, pos, vel)
		_orbital_elements[id]["mean_anomaly"] += delta * sqrt(_mu / (elements["semi_major_axis"] ** 3))


func query_position(body_id: int, game_time: float) -> Vector2:
	var cached := _cache.query(body_id, game_time)
	if not cached.is_empty():
		return cached["position"]
	if _bodies.has(body_id):
		return _bodies[body_id]["position"]
	return Vector2.ZERO


func get_body_position(body_id: int) -> Vector2:
	if _bodies.has(body_id):
		return _bodies[body_id]["position"]
	return Vector2.ZERO


func get_body_velocity(body_id: int) -> Vector2:
	if _bodies.has(body_id):
		return _bodies[body_id]["velocity"]
	return Vector2.ZERO


func get_total_energy() -> float:
	if _solver and _solver.has_method("get_total_energy"):
		return _solver.get_total_energy()
	return 0.0


func is_approximate_mode() -> bool:
	return _approximate_mode


func get_all_body_ids() -> Array:
	return _bodies.keys()


func get_cache() -> OrbitCache:
	return _cache
