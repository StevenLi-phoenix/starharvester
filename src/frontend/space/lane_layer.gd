class_name LaneLayer
extends Node2D
## Shipping lanes. Short means bright and thick: distance is throughput.

var session: GameSession
var rig: CameraRig
var hovered: int = -1
var selected: int = -1
## While the player drags out a new lane: {from, to (world or -1), point}
var draft: Dictionary = {}


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig


func curve(index: int) -> PackedVector2Array:
	var link := session.sim.fleet.links[index]
	return _arc(rig.display_position(link.a), rig.display_position(link.b))


func _arc(from: Vector2, to: Vector2) -> PackedVector2Array:
	var control := Trajectory.control_point(from, to)
	var points := PackedVector2Array()
	for i in 33:
		points.append(Trajectory.point(from, control, to, i / 32.0))
	return points


## 0 = as far apart as they get, 1 = closest approach.
func nearness(index: int) -> float:
	var link := session.sim.fleet.links[index]
	var span := session.sim.orrery.distance_range(link.a, link.b)
	if span.y - span.x < 1.0:
		return 1.0
	return 1.0 - clampf(inverse_lerp(span.x, span.y, session.sim.orrery.distance(link.a, link.b, session.now())), 0.0, 1.0)


func lane_at(world_point: Vector2) -> int:
	var reach := 16.0 / rig.current_zoom()
	for i in session.sim.fleet.links.size():
		var points := curve(i)
		for k in range(4, points.size() - 5):
			if Geometry2D.get_closest_point_to_segment(world_point, points[k], points[k + 1]).distance_to(world_point) < reach:
				return i
	return -1


func middle(index: int) -> Vector2:
	return curve(index)[16]


## Where a lane's button sits. Between a planet and its moon there is no room on
## the lane itself, so it moves aside.
func knob(index: int) -> Vector2:
	var link := session.sim.fleet.links[index]
	var from := rig.display_position(link.a)
	var to := rig.display_position(link.b)
	var bodies := (session.sim.db.worlds[link.a].radius + session.sim.db.worlds[link.b].radius + 100.0) * rig.world_scale()
	var crowded := clampf(bodies + 60.0 / rig.current_zoom() - from.distance_to(to), 0.0, 90.0 / rig.current_zoom())
	var at := middle(index)
	var bulge := at - (from + to) * 0.5
	var side := bulge.normalized() if bulge.length() > 1.0 else (to - from).orthogonal().normalized()
	return at + side * crowded


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if session == null or session.sim == null:
		return
	var zoom_now := rig.current_zoom()
	var fade := 1.0 - 0.8 * rig.closeness()
	for i in session.sim.fleet.links.size():
		var near := nearness(i)
		var active := i == hovered or i == selected
		var points := curve(i)
		var color := Art.TEAL.lerp(Art.GOLD_LIGHT, near)
		var width := (2.0 + 2.6 * near + (2.0 if active else 0.0)) / zoom_now
		if session.sim.fleet.ships_on(i) == 0:
			color = Art.MUTED
		draw_polyline(points, Color(color, (0.75 if active else 0.20 + 0.22 * near) * fade), width, true)
		_draw_dashes(points, color, zoom_now, fade)
	if not draft.is_empty():
		var from := rig.display_position(draft["from"])
		var valid: bool = draft["to"] >= 0
		var to: Vector2 = rig.display_position(draft["to"]) if valid else draft["point"]
		var points := _arc(from, to)
		draw_polyline(points, Color(Art.GOLD_LIGHT if valid else Art.CREAM, 0.95 if valid else 0.6), 4.0 / zoom_now, true)
		draw_circle(to, 9.0 / zoom_now, Art.GOLD_LIGHT if valid else Color(Art.CREAM, 0.7), true, -1.0, true)


func _draw_dashes(points: PackedVector2Array, color: Color, zoom_now: float, fade: float) -> void:
	var phase := fposmod(Time.get_ticks_msec() * 0.00022, 1.0)
	for k in 5:
		var t := fposmod(phase + k / 5.0, 1.0) * (points.size() - 1)
		var at := points[int(t)].lerp(points[mini(int(t) + 1, points.size() - 1)], t - int(t))
		draw_circle(at, 1.8 / zoom_now, Color(color.lightened(0.3), 0.55 * fade), true, -1.0, true)
