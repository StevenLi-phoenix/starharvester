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


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig


func update(delta: float) -> void:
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
	for index: int in _shown:
		if rig.focus >= 0 and rig.focus != index and rig.closeness() > 0.5:
			continue
		var world := session.sim.worlds[index]
		var alpha: float = _shown[index]
		var at := rig.display_position(index)
		var radius := (world.def.radius + lerpf(46.0, 72.0, rig.closeness())) * rig.world_scale()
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
		# Between two machines, where neither has a word to say.
		var step := TAU / world.slots.size()
		var gap := (roundf(PI * 0.25 / step - 0.5) + 0.5) * step - PI * 0.5
		_draw_factor(at + Vector2.from_angle(gap) * radius, "×" + Art.factor(_last[index]), color, alpha, pixel * (1.0 + 0.5 * rig.closeness()))


func _draw_factor(at: Vector2, text: String, color: Color, alpha: float, pixel: float) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * pixel)
	var wide := UiTheme.numbers.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(FULL_TEXT)).x
	var half := Vector2(wide * 0.5 + 12.0, 18.0)
	draw_style_box(UiTheme.panel(Color(Art.INK, 0.94 * alpha), Color(color, alpha), 18, 2), Rect2(-half, half * 2.0))
	draw_string(UiTheme.numbers, Vector2(-wide * 0.5, FULL_TEXT * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(FULL_TEXT), Color(Art.CREAM, alpha))
	draw_set_transform(Vector2.ZERO)
