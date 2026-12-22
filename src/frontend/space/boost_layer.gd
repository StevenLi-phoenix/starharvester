class_name BoostLayer
extends Node2D
## Around every world that runs faster for a while: how much faster, and an arc
## that burns down with the time that is left.

const FULL_TEXT := 25.0

var session: GameSession
var rig: CameraRig
## World -> 0..1, fading in and out.
var _shown: Dictionary = {}
var _last: Dictionary = {}
## The player is about to choose a world for a surge.
var aiming: bool = false
var _aim: float = 0.0
## World -> 1..0 after a surge that could not be used there.
var _refused: Dictionary = {}


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig


func refuse(world: int) -> void:
	_refused[world] = 1.0


## Where factors stand in the view from afar, for others to keep away from.
func labels() -> PackedVector2Array:
	var places := PackedVector2Array()
	for index: int in _shown:
		var world := session.sim.worlds[index]
		if world.surge_until > session.now_ticks():
			places.append(_label(world))
	return places


func _radius(world: WorldState) -> float:
	return (world.def.radius + lerpf(46.0, 72.0, rig.closeness())) * rig.world_scale()


## Between two machines, where neither has a word to say.
func _label(world: WorldState) -> Vector2:
	var step := TAU / world.slots.size()
	var gap := (roundf(PI * 0.25 / step - 0.5) + 0.5) * step - PI * 0.5
	return rig.display_position(world.index) + Vector2.from_angle(gap) * _radius(world)


func update(delta: float) -> void:
	_aim = move_toward(_aim, 1.0 if aiming else 0.0, delta * 6.0)
	if _aim > 0.0 or not _refused.is_empty():
		queue_redraw()
	for world: int in _refused.keys():
		_refused[world] -= delta * 2.0
		if _refused[world] <= 0.0:
			_refused.erase(world)
	for world in session.sim.worlds:
		var boost := session.sim.economy.boost_of(world)
		var on := boost > 1.0 and world.colonized
		if on:
			_last[world.index] = boost
		if on or _shown.has(world.index):
			_shown[world.index] = move_toward(_shown.get(world.index, 0.0), 1.0 if on else 0.0, delta * 4.0)
			if _shown[world.index] <= 0.0:
				_shown.erase(world.index)
			queue_redraw()


func _draw() -> void:
	if session.sim == null or session.scenery:
		return
	UiTheme.shared()
	var pixel := 1.0 / rig.current_zoom()
	_draw_targets(pixel)
	for index: int in _shown:
		if rig.focus >= 0 and rig.focus != index and rig.closeness() > 0.5:
			continue
		var world := session.sim.worlds[index]
		var alpha: float = _shown[index]
		var at := rig.display_position(index)
		var radius := _radius(world)
		if _refused.has(index):
			at += Vector2(sin(_refused[index] * 24.0) * _refused[index] * 9.0 * pixel, 0.0)
		var left := clampf((world.surge_until - session.now_ticks()) * Sim.STEP / session.sim.surge.duration(), 0.0, 1.0)
		var color := Art.SURGE if left > 0.0 else Art.GOLD_LIGHT
		var share := left if left > 0.0 else 1.0
		var tip := -PI * 0.5 + TAU * share
		draw_arc(at, radius, 0.0, TAU, 96, Color(color, 0.20 * alpha), 3.0 * pixel, true)
		draw_arc(at, radius, -PI * 0.5, tip, 96, Color(color, 0.95 * alpha), (5.0 if left > 0.0 else 3.0) * pixel, true)
		if left > 0.0:
			draw_circle(at + Vector2.from_angle(tip) * radius, 6.0 * pixel, Color(Art.CREAM, alpha), true, -1.0, true)
		# From afar the line and its button already say what an alignment does.
		if left <= 0.0 and rig.focus < 0:
			continue
		_draw_factor(_label(world), "×" + Art.factor(_last[index]), color, alpha, pixel * (1.0 + 0.5 * rig.closeness()))


## While a surge waits for its target, every world that could take it calls.
func _draw_targets(pixel: float) -> void:
	if _aim <= 0.0:
		return
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	for world in session.sim.worlds:
		if not world.colonized or world.surge_until > session.now_ticks() or (rig.focus >= 0 and rig.focus != world.index):
			continue
		var at := rig.display_position(world.index)
		var radius := _radius(world) + (13.0 + 5.0 * beat) * pixel
		draw_circle(at, radius, Color(Art.SURGE, (0.10 + 0.08 * beat) * _aim), true, -1.0, true)
		for k in 6:
			var from := TAU * k / 6.0 + Time.get_ticks_msec() * 0.0006
			draw_arc(at, radius, from, from + TAU / 9.0, 10, Color(Art.SURGE, (0.65 + 0.35 * beat) * _aim), 3.5 * pixel, true)


func _draw_factor(at: Vector2, text: String, color: Color, alpha: float, pixel: float) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * pixel)
	var wide := UiTheme.numbers.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(FULL_TEXT)).x
	var half := Vector2(wide * 0.5 + 12.0, 18.0)
	draw_style_box(UiTheme.panel(Color(Art.INK, 0.94 * alpha), Color(color, alpha), 18, 2), Rect2(-half, half * 2.0))
	draw_string(UiTheme.numbers, Vector2(-wide * 0.5, FULL_TEXT * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(FULL_TEXT), Color(Art.CREAM, alpha))
	draw_set_transform(Vector2.ZERO)
