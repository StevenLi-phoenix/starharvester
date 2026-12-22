class_name FleetLayer
extends Node2D
## Ships in flight and parked. Crates on deck show what they really carry.

const LENGTH := 30.0

var session: GameSession
var rig: CameraRig
var _angles: Dictionary = {}


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if session == null or session.sim == null:
		return
	var sim := session.sim
	var ticks := session.now_ticks()
	var zoom_now := rig.current_zoom()
	# Never smaller than a legible dart, never larger than the art is sharp.
	var length := clampf(LENGTH, 21.0 / zoom_now, 80.0 / zoom_now)
	var view := Rect2(rig.to_world(Vector2.ZERO), rig.view_size() / zoom_now).grow(length)
	var parked := {}
	for ship in sim.fleet.ships:
		if ship.state == Ship.State.FLYING:
			_draw_flying(ship, ticks, length, view)
		else:
			parked[ship.from] = parked.get(ship.from, 0) + 1
			_draw_parked(ship, parked[ship.from] - 1, length, view)


func _draw_flying(ship: Ship, ticks: float, length: float, view: Rect2) -> void:
	var t := ship.progress(ticks)
	var eased := t * t * (3.0 - 2.0 * t) * 0.5 + t * 0.5
	var control := Trajectory.control_point(ship.start, ship.end)
	# Leave from and arrive at the skyline rather than the planet's core.
	var at := Trajectory.point(ship.start, control, ship.end, eased) + _display_shift(ship.from).lerp(_display_shift(ship.to), eased)
	var heading := Trajectory.tangent(ship.start, control, ship.end, eased).angle()
	var fade := 1.0
	for end: int in [ship.from, ship.to]:
		var gap := at.distance_to(rig.display_position(end)) - session.sim.worlds[end].def.radius * rig.world_scale()
		fade = minf(fade, clampf((gap - 6.0) / 40.0, 0.0, 1.0))
	if fade <= 0.0 or not view.has_point(at):
		return
	# From afar the trail takes the colour of the main cargo: flows read as colour.
	var flame := Color("6fe0ff") if ship.boosted else Color("ffb45e")
	var far := 1.0 - clampf(rig.current_zoom() / 0.8, 0.0, 1.0)
	if not ship.cargo.is_empty():
		flame = flame.lerp(Art.item_color(ship.cargo.keys()[0]).lightened(0.1), far)
	var flicker := 0.85 + 0.15 * sin(ticks * 3.1 + ship.id)
	var tail := length * ((1.9 if ship.boosted else 1.2) + 1.6 * far * minf(1.0, ship.cargo.size())) * flicker
	var back := -Vector2.from_angle(heading)
	draw_set_transform(at, heading, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(-length * 0.42, -length * 0.085), Vector2(-length * 0.42 - tail, 0), Vector2(-length * 0.42, length * 0.085)]), Color(flame, 0.55 * fade))
	draw_colored_polygon(PackedVector2Array([Vector2(-length * 0.42, -length * 0.045), Vector2(-length * 0.42 - tail * 0.5, 0), Vector2(-length * 0.42, length * 0.045)]), Color(flame.lightened(0.6), 0.9 * fade))
	_draw_hull(ship, length, fade, back)
	draw_set_transform(Vector2.ZERO)


func _display_shift(world: int) -> Vector2:
	return rig.display_position(world) - session.sim.orrery.position(world, session.now())


func _draw_hull(ship: Ship, length: float, alpha: float, _back: Vector2) -> void:
	var texture := Art.tex("ships/shuttle")
	var size := Vector2(length, length * 72.0 / 110.0)
	draw_texture_rect(texture, Rect2(-size * 0.5, size), false, Color(1, 1, 1, alpha))
	if ship.cargo.is_empty():
		return
	# Four bays shared in proportion to the load.
	var total := ship.load_total()
	var bays := ceili(4.0 * clampf(total / session.sim.fleet.capacity(), 0.0, 1.0))
	var items := ship.cargo.keys()
	var unit := length / 110.0
	for bay in bays:
		var target := (bay + 0.5) / bays * total
		var sum := 0.0
		var item: int = items[0]
		for candidate: int in items:
			sum += ship.cargo[candidate]
			item = candidate
			if sum >= target:
				break
		var corner := Vector2(-55.0 + 25.5 + bay * 11.2, -36.0 + 32.0) * unit
		draw_rect(Rect2(corner, Vector2(9.6, 8.4) * unit), Color(Art.item_color(item), alpha))
		draw_rect(Rect2(corner, Vector2(9.6, 3.0) * unit), Color(Art.item_color(item).lightened(0.4), alpha * 0.8))


func _draw_parked(ship: Ship, order: int, length: float, view: Rect2) -> void:
	var world := session.sim.worlds[ship.from]
	var center := rig.display_position(ship.from)
	var radius := (world.def.radius + 74.0) * rig.world_scale()
	var angle := session.now() * 0.18 + order * 0.34 + ship.from
	var at := center + Vector2.from_angle(angle) * radius
	if not view.has_point(at):
		return
	var alpha := 0.9 if ship.link >= 0 else 0.55
	draw_set_transform(at, angle + PI * 0.5, Vector2.ONE * 0.8)
	_draw_hull(ship, length, alpha, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
