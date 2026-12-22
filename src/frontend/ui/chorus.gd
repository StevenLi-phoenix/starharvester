class_name Chorus
extends Control
## The second ending. When the last of all constellations closes, every lit star
## answers in turn with a thread of light, until the sphere in the middle holds
## the light of the whole sky.

signal finished

## Seconds a thread needs from its star to the sphere.
const FALL := 1.0
## From the last thread to the burst, and from there to the title and the end.
const BREATH := 0.7
const TITLE := 0.8
const DONE := 3.4

var session: GameSession
var space: SpaceView
## Everything that should leave the stage meanwhile.
var curtain: Array[CanvasItem] = []

var _age: float = 0.0
## When each star sang; -1 for those still silent.
var _sang: PackedFloat32Array = []
var _burst: float = -1.0
var _light: Control


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	theme = UiTheme.shared()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light = Control.new()
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.show_behind_parent = true
	_light.material = Art.additive()
	_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light.draw.connect(_draw_light)
	add_child(_light)
	visible = false


func play() -> void:
	visible = true
	_age = 0.0
	_burst = -1.0
	_sang.resize(Voyages.total_stars())
	_sang.fill(-1.0)
	space.show_system()
	# The worlds stay in the middle, the stars have the corners.
	space.rig.frame_settled(Vector2(0.40, 0.58))
	space.set_bare(true)


func sing(note: int) -> void:
	if visible and note < _sang.size():
		_sang[note] = _age


func cancel() -> void:
	if not visible:
		return
	visible = false
	space.sun.dim = 0.0
	space.set_bare(false)
	for item in curtain:
		item.modulate.a = 1.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _since() > DONE:
		cancel()
		finished.emit()
	accept_event()


## Seconds since the burst, negative before.
func _since() -> float:
	return _age - _burst if _burst >= 0.0 else -1.0


## 0..1: how much of the sky's light has arrived.
func _gathered() -> float:
	var sum := 0.0
	for at in _sang:
		if at >= 0.0:
			sum += clampf((_age - at) / FALL, 0.0, 1.0)
	return sum / _sang.size()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	for item in curtain:
		item.modulate.a = 1.0 - smoothstep(0.0, 0.8, _age)
	space.sun.dim = 0.55 * smoothstep(0.0, 1.0, _age) * (1.0 - _gathered())
	if _burst < 0.0 and _sang[-1] >= 0.0 and _age > _sang[-1] + FALL + BREATH:
		_burst = _age
		Sfx.play("finale")
		space.rig.shake(0.6)
		space.celebrate()
		for i in session.sim.dyson.total_panels():
			space.sun.flash_panel(i)
	queue_redraw()
	_light.queue_redraw()


func _draw_light() -> void:
	var star := space.rig.to_screen(Vector2.ZERO)
	var ball := Orrery.STAR_RADIUS * SunView.SHELL * space.rig.star_scale() * space.rig.current_zoom()
	var calm := 1.0 - 0.6 * smoothstep(0.4, 2.0, _since())
	for i in _sang.size():
		if _sang[i] < 0.0:
			continue
		var from := space.backdrop.seeds.place(i + 1)
		var fall := clampf((_age - _sang[i]) / FALL, 0.0, 1.0)
		var head := from.lerp(star, fall * fall * (3.0 - 2.0 * fall))
		var shimmer := 0.85 + 0.15 * sin(_age * 5.0 + i * 1.9)
		_draw_thread(from, head, shimmer * calm)
		if fall < 1.0:
			_draw_glow(head, 26.0, Color(1.0, 0.86, 0.55, 0.95))
			_draw_glow(head, 9.0, Color.WHITE)
	var gathered := _gathered()
	_draw_glow(star, ball * (1.6 + 3.0 * gathered), Color(1.0, 0.68, 0.28, 0.65 * gathered * calm))
	if _burst >= 0.0:
		_draw_glow(star, 2600.0, Color(1.0, 0.76, 0.42, 0.9 * clampf(1.0 - _since() / 0.9, 0.0, 1.0)))


## A thread at the star, wider where it reaches the sphere.
func _draw_thread(from: Vector2, to: Vector2, strength: float) -> void:
	var length := from.distance_to(to)
	if length < 2.0:
		return
	var side := from.direction_to(to).orthogonal()
	for layer: Array in [[2.0, 9.0, Color(1.0, 0.66, 0.30, 0.20)], [0.7, 2.6, Color(1.0, 0.90, 0.68, 0.60)]]:
		var tint: Color = layer[2]
		var near := side * float(layer[0])
		var far := side * float(layer[1])
		var bright := Color(tint, tint.a * strength)
		var faint := Color(tint, tint.a * strength * 0.35)
		_light.draw_polygon(PackedVector2Array([from - near, to - far, to + far, from + near]), PackedColorArray([faint, bright, bright, faint]))


func _draw_glow(at: Vector2, radius: float, tint: Color) -> void:
	_light.draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)


func _draw() -> void:
	var show := smoothstep(TITLE, TITLE + 1.4, _since())
	if show <= 0.0:
		return
	var title := tr("CHORUS_TITLE")
	var line := size.y * 0.135
	draw_string_outline(UiTheme.display, Vector2(0, line), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 104, 18, Color(Art.INK, 0.7 * show))
	draw_string(UiTheme.display, Vector2(0, line), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 104, Color(Art.GOLD_LIGHT, show))
	# How many stars, and what they are worth.
	var launched := session.sim.voyages.launched
	var text := "%d    +%d%%" % [launched, roundi(session.sim.db.balance.star_rate * launched * 100.0)]
	var width := UiTheme.numbers.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 54.0
	var at := Vector2((size.x - width) * 0.5, size.y * 0.90)
	draw_style_box(UiTheme.panel(Color(Art.INK_PANEL, 0.88 * show), Color(Art.GOLD, 0.5 * show), 24), Rect2(at.x - 34, at.y - 46, width + 68, 92))
	draw_texture_rect(Art.tex("ui/star"), Rect2(at.x, at.y - 21, 42, 42), false, Color(Art.GOLD_LIGHT, show))
	draw_string(UiTheme.numbers, Vector2(at.x + 54, at.y + 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(Art.CREAM, show))
	if _since() > DONE:
		Finale.draw_go_on(self, Vector2(at.x + width + 100.0, at.y), _age)
