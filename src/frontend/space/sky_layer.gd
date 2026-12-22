class_name SkyLayer
extends Node2D
## Comets, meteors, alignments, colony pods and star sails in flight.

var session: GameSession
var rig: CameraRig
var fx: FxLayer
## Drawn below the worlds, see SpaceView.
var beam: BeamLayer
var _sails: Array[Dictionary] = []
var _sail_debt: float = 0.0
## No rings that ask to be clicked.
var quiet: bool = false
var hovered_meteor: int = -1
## Kept after the comet is gone, so its loot can fly from the right place.
var last_comet: Vector2 = Vector2.ZERO


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig
	fx = FxLayer.new()
	add_child(fx)


func comet_position() -> Vector2:
	var comet := session.sim.events.comet
	if comet.is_empty():
		return Vector2.INF
	var t := clampf((session.now_ticks() - comet["start"]) / float(comet["end"] - comet["start"]), 0.0, 1.0)
	# A long chord past the inner system, bent by the star.
	var reach := 1500.0
	var spin: float = comet["spin"]
	var angle: float = comet["angle"] + spin * lerpf(-1.25, 1.25, t)
	var r := lerpf(380.0, reach, pow(absf(t * 2.0 - 1.0), 1.4))
	return Vector2.from_angle(angle) * r


func comet_hit(world_point: Vector2) -> bool:
	return not session.sim.events.comet.is_empty() and session.sim.events.comet["probe"] < 0 \
			and comet_position().distance_to(world_point) < maxf(60.0, 46.0 / rig.current_zoom())


func meteor_position(index: int) -> Vector2:
	var shower := session.sim.events.meteors
	var rock: Dictionary = shower["rocks"][index]
	var world := session.sim.worlds[shower["world"]]
	var left := maxf(0.0, (rock["hit"] - session.now_ticks()) * Sim.STEP)
	var angle: float = -PI * 0.5 + TAU * rock["slot"] / float(world.slots.size())
	var direction := Vector2.from_angle(angle + 0.35 * sin(index * 2.4))
	return rig.display_position(world.index) + (Vector2.from_angle(angle) * (world.def.radius + 14.0) + direction * left * 44.0) * rig.world_scale()


func meteor_at(world_point: Vector2) -> int:
	var shower := session.sim.events.meteors
	if shower.is_empty():
		return -1
	var reach := maxf(17.0, 26.0 / rig.current_zoom())
	var best := -1
	for i in shower["rocks"].size():
		if not shower["rocks"][i]["done"]:
			var gap := meteor_position(i).distance_to(world_point)
			if gap < reach:
				reach = gap
				best = i
	return best


func update(delta: float) -> void:
	if not session.sim.events.comet.is_empty():
		last_comet = comet_position()
	_launch_sails(delta)
	queue_redraw()


## Sails leave in proportion to the real launch rate.
func _launch_sails(delta: float) -> void:
	var sim := session.sim
	var rate := sim.economy.made[sim.economy.dyson_cell]
	if session.is_running() and rate > 0.001:
		_sail_debt += delta * clampf(rate * 1.6, 0.4, 9.0)
		while _sail_debt >= 1.0:
			_sail_debt -= 1.0
			var sources: Array[int] = []
			for m in sim.economy.machine_slots.size():
				if sim.economy.machine_slots[m].building == "launcher" and session.utilization[m] > 0.05:
					sources.append(sim.economy.machine_worlds[m])
			if not sources.is_empty() and _sails.size() < 160:
				_sails.append({"world": sources[randi() % sources.size()], "t": 0.0, "bend": randf_range(0.10, 0.32), "turn": randf() * TAU, "from": Vector2.INF})
	for i in range(_sails.size() - 1, -1, -1):
		var sail := _sails[i]
		if sail["from"] == Vector2.INF:
			var world: int = sail["world"]
			var at := rig.display_position(world)
			sail["from"] = at - at.normalized().rotated(randf_range(-0.6, 0.6)) * (sim.worlds[world].def.radius + 60.0) * rig.world_scale()
		sail["t"] += delta * 0.42
		if sail["t"] >= 1.0:
			_sails.remove_at(i)


func _draw() -> void:
	if session == null or session.sim == null:
		return
	var zoom_now := rig.current_zoom()
	_draw_sails(zoom_now)
	_draw_pods(zoom_now)
	if not session.sim.events.comet.is_empty():
		_draw_comet(zoom_now)
	if not session.sim.events.meteors.is_empty():
		_draw_meteors(zoom_now)


func _draw_sails(zoom_now: float) -> void:
	var size := maxf(5.0, 5.0 / zoom_now)
	for sail in _sails:
		var from: Vector2 = sail["from"]
		var to := from.normalized().rotated(0.9) * Orrery.STAR_RADIUS * SunView.SHELL * rig.star_scale()
		var control: Vector2 = (from + to) * 0.5 + (to - from).orthogonal() * sail["bend"]
		var at := Trajectory.point(from, control, to, sail["t"])
		var glint := 0.55 + 0.45 * sin(sail["t"] * 30.0 + sail["turn"])
		draw_set_transform(at, sail["turn"] + sail["t"] * 5.0, Vector2(1.0, 0.45 + 0.55 * glint))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -size), Vector2(size * 0.8, 0), Vector2(0, size), Vector2(-size * 0.8, 0)]), Color(Art.GOLD_LIGHT.lerp(Color.WHITE, glint), 0.95))
	draw_set_transform(Vector2.ZERO)


func _draw_pods(zoom_now: float) -> void:
	for world in session.sim.worlds:
		if world.landing_tick < 0:
			continue
		var t := clampf((session.now_ticks() - world.launch_tick) / float(world.landing_tick - world.launch_tick), 0.0, 1.0)
		var from := session.sim.orrery.position(Sim.HOME, world.launch_tick * Sim.STEP)
		var to := session.sim.orrery.position(world.index, world.landing_tick * Sim.STEP)
		var control := Trajectory.control_point(from, to)
		var at := Trajectory.point(from, control, to, t)
		var heading := Trajectory.tangent(from, control, to, t).angle()
		var size := maxf(26.0, 30.0 / zoom_now)
		var points := PackedVector2Array()
		for i in 25:
			points.append(Trajectory.point(from, control, to, lerpf(t, 1.0, i / 24.0)))
		draw_polyline(points, Color(Art.GOLD_LIGHT, 0.35), 2.0 / zoom_now, true)
		draw_set_transform(at, heading + PI * 0.5, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-size * 0.22, size * 0.36), Vector2(size * 0.22, size * 0.36), Vector2(0, size * (1.1 + 0.12 * sin(session.now() * 40.0)))]), Color("ffb45e", 0.85))
		draw_texture_rect(Art.tex("ships/pod"), Rect2(-size * 0.5, -size * 0.42, size, size * 52.0 / 64.0), false)
		draw_set_transform(Vector2.ZERO)


func _draw_comet(zoom_now: float) -> void:
	var at := comet_position()
	var comet := session.sim.events.comet
	var away := at.normalized()
	var size := maxf(16.0, 13.0 / zoom_now)
	var lag := -signf(comet["spin"])
	# Dust falls behind on the way, gas is blown straight away from the star.
	_draw_tail(at, away, size * 13.0, size * 2.3, lag * 0.55, Color("ffe3b0"), 0.50)
	_draw_tail(at, away, size * 10.0, size * 1.5, lag * 0.22, Color("c9b8ff"), 0.40)
	_draw_tail(at, away, size * 18.0, size * 0.95, 0.0, Color("8fe4ff"), 0.62)
	for i in 26:
		var along := fposmod(session.now() * (0.16 + 0.05 * sin(i * 7.3)) + i * 0.387, 1.0)
		var bend := lag * 0.55 * fposmod(i * 0.618, 1.0)
		var spot := at + away.rotated(bend * along) * size * (1.0 + 14.0 * along) + away.orthogonal() * size * sin(i * 12.9) * (0.35 + 1.1 * along)
		draw_circle(spot, size * 0.085 * (1.4 - along), Color(Color("fff4dc").lerp(Color("a9ecff"), fposmod(i * 0.37, 1.0)), 0.85 * (1.0 - along) * minf(1.0, along * 8.0)), true, -1.0, true)
	draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * size * 3.4, Vector2.ONE * size * 6.8), false, Color("9fe8ff", 0.75))
	draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * size * 1.7, Vector2.ONE * size * 3.4), false, Color("ffffff", 0.9))
	var turn := session.now() * 0.5
	for layer: Array in [[0.74, Color("4f7ea6"), Vector2.ZERO], [0.60, Color("b9e6f5"), -away * 0.10], [0.34, Color("ffffff"), -away * 0.24]]:
		var rock := PackedVector2Array()
		for k in 9:
			rock.append(at + (Vector2.from_angle(TAU * k / 9.0 + turn) * [1.0, 0.84, 1.06, 0.92, 1.1, 0.82, 0.98, 1.05, 0.88][k] * layer[0] + layer[2]) * size)
		draw_colored_polygon(rock, layer[1])
	if comet["probe"] < 0:
		var pulse := fposmod(Time.get_ticks_msec() * 0.0012, 1.0)
		draw_arc(at, size * (1.6 + pulse * 2.2), 0, TAU, 40, Color(Art.GOLD_LIGHT, 1.0 - pulse), 2.4 / zoom_now, true)
	else:
		var left := clampf((comet["probe"] - session.now_ticks()) * Sim.STEP / SkyEvents.PROBE_FLIGHT, 0.0, 1.0)
		var home := rig.display_position(Sim.HOME)
		var probe := at.lerp(home, left)
		var probe_size := maxf(20.0, 24.0 / zoom_now)
		draw_line(home, probe, Color(Art.GOLD_LIGHT, 0.35), 2.0 / zoom_now, true)
		draw_texture_rect(Art.tex("ships/probe"), Rect2(probe - Vector2.ONE * probe_size * 0.5, Vector2.ONE * probe_size), false)


## A veil that thins out along its length and towards both edges.
func _draw_tail(at: Vector2, away: Vector2, length: float, width: float, bend: float, color: Color, strength: float) -> void:
	const PIECES := 14
	var spine := PackedVector2Array()
	var sides := PackedVector2Array()
	for i in PIECES + 1:
		var t := i / float(PIECES)
		var direction := away.rotated(bend * t)
		spine.append(at + direction * length * t)
		sides.append(direction.orthogonal() * width * (0.55 + 1.25 * t))
	for i in PIECES:
		var near := Color(color, strength * pow(1.0 - i / float(PIECES), 1.8))
		var far := Color(color, strength * pow(1.0 - (i + 1) / float(PIECES), 1.8))
		var clear := Color(color, 0.0)
		for side: float in [-1.0, 1.0]:
			draw_primitive(PackedVector2Array([spine[i], spine[i + 1], spine[i + 1] + sides[i + 1] * side, spine[i] + sides[i] * side]),
				PackedColorArray([near, far, clear, clear]), PackedVector2Array())


func _draw_meteors(zoom_now: float) -> void:
	var shower := session.sim.events.meteors
	var center := rig.display_position(shower["world"])
	for i in shower["rocks"].size():
		if shower["rocks"][i]["done"]:
			continue
		var at := meteor_position(i)
		var away := (at - center).normalized()
		var size := maxf(7.5, 8.0 / zoom_now) * (1.25 if i == hovered_meteor else 1.0)
		var side := away.orthogonal() * size * 0.7
		draw_polygon(PackedVector2Array([at - side, at + away * size * 7.0, at + side]), PackedColorArray([Color("ff9a4a", 0.75), Color("ff9a4a", 0.0), Color("ff9a4a", 0.75)]))
		var rock := PackedVector2Array()
		for k in 7:
			rock.append(at + Vector2.from_angle(TAU * k / 7.0 + session.now() * (1.0 + i * 0.2)) * size * [1.0, 0.82, 1.08, 0.9, 1.0, 0.8, 0.95][k])
		draw_colored_polygon(rock, Color("8a7c98"))
		draw_circle(at - away.rotated(0.8) * size * 0.25, size * 0.34, Color("5c5270"), true, -1.0, true)
		if not quiet:
			for k in 4:
				var from := TAU * k / 4.0 + 0.35 + session.now() * 0.9
				draw_arc(at, size * 1.9, from, from + 0.87, 8, Color("ff9a4a"), 2.6 / zoom_now, true)
