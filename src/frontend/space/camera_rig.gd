class_name CameraRig
extends Camera2D
## Two resting places: the whole system, or one world filling the screen. It
## rides along with the world it looks at, so a focused planet never drifts.

signal focus_changed(world: int)

## World units around a focused planet that must stay visible (buildings).
const SKYLINE := 66.0
const FOCUS_FILL := 0.765
const MIN_ZOOM := 0.07
const MAX_ZOOM := 0.95
## In the system view worlds are drawn larger than life, so that a planet never
## shrinks below this many pixels per Haven radius.
const READABLE := 31.0
const LARGEST := 2.3
## The star and its shell, kept large enough to show every panel.
const READABLE_STAR := 52.0

var session: GameSession
var focus: int = -1
## Zoom the system view settles on.
var system_zoom: float = 0.4
var trauma: float = 0.0
## Grows during the finale, when the star is the hero.
var star_boost: float = 1.0

var _offset: Vector2 = Vector2.ZERO
var _pan: Vector2 = Vector2.ZERO
var _zoom_now: float = 0.4
var _anchor: Vector2 = Vector2.ZERO
var _anchored: bool = false


func _ready() -> void:
	ignore_rotation = true
	make_current()


func view_size() -> Vector2:
	return get_viewport_rect().size


func focus_on(world: int, instant: bool = false) -> void:
	var from := position
	if focus != world:
		focus = world
		focus_changed.emit(world)
		Sfx.play("whoosh", 1.15 if world >= 0 else 0.9, -8.0)
	_anchored = false
	_offset = from - _target()
	if instant:
		_offset = Vector2.ZERO
		_zoom_now = target_zoom()
		_apply()


func target_zoom() -> float:
	if focus < 0:
		return system_zoom
	var radius := session.sim.worlds[focus].def.radius + SKYLINE
	return view_size().y * FOCUS_FILL / (radius * 2.0)


func fit_radius(radius: float) -> float:
	return clampf(view_size().y * 0.46 / radius, MIN_ZOOM, MAX_ZOOM)


## Frames the star and every settled world where they are right now, inside a
## share of the screen.
func frame_settled(share: Vector2) -> void:
	var area := Rect2(Vector2.ZERO, Vector2.ZERO).grow(400.0)
	for world in session.sim.worlds:
		if world.colonized:
			area = area.merge(Rect2(session.sim.orrery.position(world.index, session.now()), Vector2.ZERO).grow(world.def.radius * 2.0))
	var room := view_size() * share
	system_zoom = clampf(minf(room.x / area.size.x, room.y / area.size.y), MIN_ZOOM, MAX_ZOOM)
	center_system(area.get_center())


func zoom_by(factor: float, at: Vector2) -> void:
	if focus >= 0:
		if factor < 1.0:
			system_zoom = clampf(system_zoom, MIN_ZOOM, MAX_ZOOM)
			_pan = position
			focus_on(-1)
		return
	var before := (at - view_size() * 0.5) / _zoom_now + position
	system_zoom = clampf(system_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	_anchor = before - (at - view_size() * 0.5) / system_zoom
	_pan = _anchor
	_offset = position - _target()


func pan_by(pixels: Vector2) -> void:
	_pan -= pixels / _zoom_now
	_pan = _pan.limit_length(3800.0)


func center_system(on: Vector2 = Vector2.ZERO) -> void:
	_pan = on
	_offset = position - _target()


func shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


func _target() -> Vector2:
	if focus >= 0 and session.sim != null:
		return display_position(focus)
	return _pan


## How much larger than life worlds are drawn at the present zoom.
func world_scale() -> float:
	return clampf(READABLE / (104.0 * _zoom_now), 1.0, LARGEST)


## The same for the star.
func star_scale() -> float:
	return clampf(READABLE_STAR / (Orrery.STAR_RADIUS * SunView.SHELL * _zoom_now), 1.0, 1.7) * star_boost


## Where a world is drawn. Moons keep their distance in proportion to the
## enlarged planet, everything else is where the simulation says.
func display_position(world: int) -> Vector2:
	var orrery := session.sim.orrery
	var at := orrery.position(world, session.now())
	var parent := orrery.parent(world)
	if parent < 0:
		return at
	var center := orrery.position(parent, session.now())
	return center + (at - center) * world_scale()


func current_zoom() -> float:
	return _zoom_now


## 0 = system view, 1 = fully on a world.
func closeness() -> float:
	return clampf(inverse_lerp(1.0, 1.6, _zoom_now), 0.0, 1.0)


func update(delta: float) -> void:
	var ease_out := 1.0 - exp(-delta * 6.5)
	_offset = _offset.lerp(Vector2.ZERO, ease_out)
	_zoom_now = exp(lerpf(log(_zoom_now), log(target_zoom()), ease_out))
	trauma = move_toward(trauma, 0.0, delta * 1.9)
	_apply()


func _apply() -> void:
	position = _target() + _offset
	zoom = Vector2(_zoom_now, _zoom_now)
	var time := Time.get_ticks_msec() * 0.001
	var power := trauma * trauma * (0.0 if Settings.reduce_motion else 1.0)
	offset = Vector2(sin(time * 61.0), cos(time * 53.0)) * power * 14.0 / _zoom_now


func to_screen(world_position: Vector2) -> Vector2:
	return (world_position - position - offset) * _zoom_now + view_size() * 0.5


func to_world(screen_position: Vector2) -> Vector2:
	return (screen_position - view_size() * 0.5) / _zoom_now + position + offset
