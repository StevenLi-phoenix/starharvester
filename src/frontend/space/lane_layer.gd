class_name LaneLayer
extends Node2D
## Shipping lanes. Short means bright and thick: distance is throughput.

const CENTER := Vector2(0.5, 0.0)
## Pixels between a lane and a button that had to leave it.
const STEP_ASIDE := 34.0
## Left and right share of the screen that belongs to the columns of buttons.
const EDGES := Vector2(110.0, 170.0)

static var _places: PackedVector2Array = _all_places()

var session: GameSession
var rig: CameraRig
## Its labels go first.
var boosts: BoostLayer
var hovered: int = -1
var selected: int = -1
## While the player drags out a new lane: {from, to (world or -1), point}
var draft: Dictionary = {}

## Where each button settles and where it is now: share of the way along the
## lane, and steps to the side of it.
var _goal: PackedVector2Array = []
var _slide: PackedVector2Array = []
var _since_spread: float = INF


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


## The point of the lane its button belongs to: the middle, or as near to it as
## the other buttons allow.
func middle(index: int) -> Vector2:
	return _along(index, _slide[index].x if index < _slide.size() else 0.5)


func _along(index: int, t: float) -> Vector2:
	var link := session.sim.fleet.links[index]
	var from := rig.display_position(link.a)
	var to := rig.display_position(link.b)
	return Trajectory.point(from, Trajectory.control_point(from, to), to, t)


## Where a lane's button sits. Between a planet and its moon there is no room on
## the lane itself, so it moves aside.
func knob(index: int) -> Vector2:
	return _seat(index, _slide[index] if index < _slide.size() else CENTER)


func _seat(index: int, place: Vector2) -> Vector2:
	var at := _along(index, place.x)
	var link := session.sim.fleet.links[index]
	var from := rig.display_position(link.a)
	var to := rig.display_position(link.b)
	var bodies := (session.sim.db.worlds[link.a].radius + session.sim.db.worlds[link.b].radius + 100.0) * rig.world_scale()
	var crowded := clampf(bodies + 60.0 / rig.current_zoom() - from.distance_to(to), 0.0, 90.0 / rig.current_zoom())
	var bulge := _along(index, 0.5) - (from + to) * 0.5
	var side := bulge.normalized() if bulge.length() > 1.0 else (to - from).orthogonal().normalized()
	return at + side * (crowded + place.y * STEP_ASIDE / rig.current_zoom())


## Buttons that would touch slide along their lanes, or step off them where many
## lanes run together, and stay where they went for as long as that works.
func _spread() -> void:
	var count := session.sim.fleet.links.size()
	while _goal.size() < count:
		_goal.append(CENTER)
		_slide.append(CENTER)
	_goal.resize(count)
	_slide.resize(count)
	var gap := LaneKnobs.RADIUS * 2.0 + 8.0
	var taken := PackedVector2Array()
	var bodies: Array[Vector3] = []
	for world in session.sim.worlds:
		if world.colonized:
			var at := rig.display_position(world.index)
			bodies.append(Vector3(at.x, at.y, (world.def.radius + 30.0) * rig.world_scale()))
	bodies.append(Vector3(0.0, 0.0, Orrery.STAR_RADIUS * SunView.SHELL * rig.star_scale()))
	for label in boosts.labels() if boosts != null else PackedVector2Array():
		bodies.append(Vector3(label.x, label.y, 40.0 / rig.current_zoom()))
	for i in count:
		var chosen := _goal[i]
		var best := _room(_seat(i, chosen), taken, bodies, gap / rig.current_zoom())
		for option in _places:
			if best >= 0.0:
				break
			var room := _room(_seat(i, option), taken, bodies, gap / rig.current_zoom())
			if room > best:
				best = room
				chosen = option
		_goal[i] = chosen
		taken.append(_seat(i, chosen))


## Distance to the nearest thing in the way beyond what is needed; negative
## where the button would touch something.
func _room(at: Vector2, taken: PackedVector2Array, bodies: Array[Vector3], gap: float) -> float:
	var room := INF
	var screen := rig.to_screen(at)
	var edge := minf(screen.x - EDGES.x, rig.view_size().x - EDGES.y - screen.x)
	if edge < 0.0 and screen.x > 0.0 and screen.x < rig.view_size().x:
		room = edge / rig.current_zoom()
	for other in taken:
		room = minf(room, other.distance_to(at) - gap)
	for body in bodies:
		# Covering a planet's edge is ugly, covering another button is a trap.
		room = minf(room, (Vector2(body.x, body.y).distance_to(at) - body.z) * 0.5 - gap * 0.2)
	return room


static func _all_places() -> PackedVector2Array:
	var places := PackedVector2Array()
	for aside: float in [0.0, 1.0, -1.0, 2.0, -2.0]:
		for along: float in [0.5, 0.42, 0.58, 0.34, 0.66, 0.26, 0.74]:
			places.append(Vector2(along, aside))
	return places


func _process(delta: float) -> void:
	if session != null and session.sim != null and rig.focus < 0:
		_since_spread += delta
		if _since_spread > 0.3 or _goal.size() != session.sim.fleet.links.size():
			_since_spread = 0.0
			_spread()
		for i in _goal.size():
			_slide[i] = _slide[i].lerp(_goal[i], 1.0 - exp(-delta * 5.0))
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
