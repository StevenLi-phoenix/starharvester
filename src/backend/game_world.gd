extends Node

var command_queue: CommandQueue = CommandQueue.new()
var game_time: float = 0.0
var time_scale: float = 1.0
var paused: bool = false

var orbital: OrbitalSystem = OrbitalSystem.new()
var _systems: Array[RefCounted] = []
var _bodies_data: Array[Dictionary] = []

const ECONOMY_TICK_INTERVAL: float = 1.0


func _ready() -> void:
	_init_solar_system()


func _init_solar_system() -> void:
	var mu := CelestialPresets.G_AU
	orbital.set_mu(mu)
	orbital.init_solver(true)

	_bodies_data = CelestialPresets.create_sol_system()
	for body in _bodies_data:
		orbital.add_body(
			body["id"],
			body["mass"],
			body["position"],
			body["velocity"],
			body.get("body_type", &"PLANET") == &"ASTEROID",
		)

	var belt_params := CelestialPresets.create_asteroid_belt_params()
	var belt := AsteroidBelt.new()
	belt.set_seed(12345)
	var asteroids := belt.generate(
		belt_params["center_radius"],
		belt_params["width"],
		belt_params["count"],
		belt_params["mu"],
	)
	var next_id := 100
	for ast in asteroids:
		orbital.add_body(next_id, 0.0, ast["position"], ast["velocity"], true)
		_bodies_data.append({
			"id": next_id,
			"name": "",
			"mass": 0.0,
			"position": ast["position"],
			"velocity": ast["velocity"],
			"body_type": &"ASTEROID",
			"color": Color(0.5, 0.5, 0.5, 0.6),
			"radius": 0.001,
		})
		next_id += 1


func register_system(system: RefCounted) -> void:
	_systems.append(system)


func unregister_system(system: RefCounted) -> void:
	_systems.erase(system)


func _physics_process(delta: float) -> void:
	if paused:
		return

	var scaled_delta := delta * time_scale
	game_time += scaled_delta

	orbital.tick(scaled_delta, game_time, time_scale)

	_process_commands()
	_tick_systems(scaled_delta)


func _process_commands() -> void:
	while not command_queue.is_empty():
		var cmd := command_queue.dequeue()
		match cmd.type:
			CommandTypes.Type.SET_TIME_SCALE:
				time_scale = cmd.payload.get("scale", 1.0)
			CommandTypes.Type.PAUSE:
				paused = true
			CommandTypes.Type.UNPAUSE:
				paused = false
			_:
				_dispatch_command(cmd)


func _dispatch_command(cmd: CommandQueue.Command) -> void:
	for system in _systems:
		if system.has_method("handle_command"):
			system.handle_command(cmd)


func _tick_systems(delta: float) -> void:
	for system in _systems:
		if system.has_method("tick"):
			system.tick(delta, game_time)


func get_body_position(body_id: int) -> Vector2:
	return orbital.get_body_position(body_id)


func get_bodies_data() -> Array[Dictionary]:
	return _bodies_data
