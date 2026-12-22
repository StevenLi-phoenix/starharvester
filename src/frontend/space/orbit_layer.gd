class_name OrbitLayer
extends Node2D
## Engraved orbit rings with graduations, like the rete of an astrolabe.

var session: GameSession
var rig: CameraRig
var _drawn_zoom: float = 0.0
var _drawn_key: int = -1
var _moons: Node2D


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig
	_moons = Node2D.new()
	_moons.draw.connect(_draw_moons)
	add_child(_moons)


func update() -> void:
	var key := 0
	for world in session.sim.worlds:
		if world.colonized or session.sim.is_world_unlocked(world.def.id):
			key |= 1 << world.index
	var zoom_now := rig.current_zoom()
	if key != _drawn_key or absf(zoom_now / maxf(_drawn_zoom, 0.0001) - 1.0) > 0.04:
		_drawn_key = key
		_drawn_zoom = zoom_now
		queue_redraw()
	_moons.queue_redraw()


func _line_width() -> float:
	return 1.5 / _drawn_zoom


func _draw() -> void:
	if session.sim == null:
		return
	var width := _line_width()
	var fade := 1.0 - 0.75 * rig.closeness()
	var done := {}
	for world in session.sim.worlds:
		if world.def.parent != "" or done.has(world.def.orbit_radius):
			continue
		var known := world.colonized or session.sim.is_world_unlocked(world.def.id)
		done[world.def.orbit_radius] = known
		var r := world.def.orbit_radius
		if not known:
			# Only guessed at: a thread of an orbit, no graduations.
			for i in 90:
				draw_arc(Vector2.ZERO, r, TAU * i / 90.0, TAU * (i + 0.45) / 90.0, 4, Color(Art.MUTED, 0.22 * fade), width, true)
			continue
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 360, Color(Art.GOLD, 0.40 * fade), width, true)
		for i in 72:
			var direction := Vector2.from_angle(TAU * i / 72.0)
			var length := (13.0 if i % 6 == 0 else 6.0) / _drawn_zoom * 0.55
			draw_line(direction * r, direction * (r + length), Color(Art.GOLD, (0.5 if i % 6 == 0 else 0.26) * fade), width * 0.9, true)


func _draw_moons() -> void:
	var width := _line_width()
	var fade := 1.0 - 0.75 * rig.closeness()
	for world in session.sim.worlds:
		if world.def.parent == "" and not (world.colonized or session.sim.is_world_unlocked(world.def.id)):
			var at := rig.display_position(world.index)
			var r := world.def.radius * rig.world_scale()
			_moons.draw_circle(at, r, Color(Art.INK_PANEL.lerp(Art.MUTED, 0.16), 0.9 * fade), true, -1.0, true)
			_moons.draw_arc(at, r, (-at).angle() - 1.1, (-at).angle() + 1.1, 24, Color(Art.MUTED, 0.55 * fade), 2.0 / rig.current_zoom(), true)
	for world in session.sim.worlds:
		if world.def.parent == "" or not (world.colonized or session.sim.is_world_unlocked(world.def.id)):
			continue
		var center := session.sim.orrery.position(session.sim.orrery.parent(world.index), session.now())
		_moons.draw_arc(center, world.def.orbit_radius * rig.world_scale(), 0.0, TAU, 128, Color(Art.GOLD, 0.30 * fade), width, true)
