class_name BeltLayer
extends Node2D
## Hundreds of rocks on real orbits, tugged by the giant. Scenery only: it runs
## on the native N-body solver, independent of the simulation.

const COUNT := 520
const STAR := 0
const GIANT := 1

var session: GameSession
var rig: CameraRig
var _solver: RefCounted
var _mesh: MultiMesh
var _buffer: PackedFloat32Array
var _last_time: float = -1.0


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig
	if not ClassDB.class_exists(&"NBodySolver"):
		return
	var balance := session.sim.db.balance
	var mu := pow(TAU / balance.home_period, 2.0) * pow(balance.home_orbit, 3.0)
	_solver = ClassDB.instantiate(&"NBodySolver")
	_solver.set_gravitational_constant(mu)
	_solver.add_body(STAR, 1.0, Vector2.ZERO, Vector2.ZERO, false)
	_solver.add_body(GIANT, 0.0009, Vector2(9000, 0), Vector2.ZERO, false)
	_mesh = MultiMesh.new()
	_mesh.transform_format = MultiMesh.TRANSFORM_2D
	_mesh.use_colors = true
	_mesh.mesh = _rock_mesh()
	_mesh.instance_count = COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in COUNT:
		var r := 2250.0 + rng.randfn(0.0, 92.0)
		var angle := rng.randf() * TAU
		var at := Vector2.from_angle(angle) * r
		var speed := sqrt(mu / r) * rng.randf_range(0.985, 1.015)
		_solver.add_body(100 + i, 0.0, at, at.orthogonal().normalized() * -speed, true)
		var size := 2.2 + 8.0 * pow(rng.randf(), 3.0)
		_mesh.set_instance_transform_2d(i, Transform2D(rng.randf() * TAU, Vector2(size, size * rng.randf_range(0.6, 1.0)), 0.0, at))
		_mesh.set_instance_color(i, Color("7d7590").lerp(Color("b9a58a"), rng.randf()) * rng.randf_range(0.7, 1.15))
	_buffer = _mesh.buffer
	var node := MultiMeshInstance2D.new()
	node.multimesh = _mesh
	add_child(node)


func _rock_mesh() -> ArrayMesh:
	var points := PackedVector2Array()
	for i in 7:
		points.append(Vector2.from_angle(TAU * i / 7.0) * [1.0, 0.86, 1.05, 0.9, 1.0, 0.82, 0.98][i])
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 7:
		var a := points[i]
		var b := points[(i + 1) % 7]
		vertices.append_array([Vector2.ZERO, a, b])
		var shade := 0.72 + 0.28 * ((a + b).normalized().dot(Vector2(-0.7, -0.7)) * 0.5 + 0.5)
		for k in 3:
			colors.append(Color(shade, shade, shade))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func update() -> void:
	# Without a renderer the mesh has no buffer to update.
	if _solver == null or _buffer.size() < COUNT * 12:
		return
	visible = session.sim.is_world_unlocked("anvil") or session.sim.is_world_unlocked("prism")
	modulate.a = 1.0
	if not visible:
		return
	var now := session.now()
	var elapsed := clampf(now - _last_time, 0.0, 1.0) if _last_time >= 0.0 else 0.0
	_last_time = now
	if elapsed <= 0.0:
		return
	var giant := session.sim.db.world("goliath").index
	var at := session.sim.orrery.position(giant, now)
	_solver.set_body_state(GIANT, at, Vector2.ZERO)
	_solver.set_body_state(STAR, Vector2.ZERO, Vector2.ZERO)
	_solver.step_n(elapsed, 1)
	_solver.set_body_state(STAR, Vector2.ZERO, Vector2.ZERO)
	_buffer = _solver.write_particle_origins(_buffer, 12)
	_mesh.buffer = _buffer
