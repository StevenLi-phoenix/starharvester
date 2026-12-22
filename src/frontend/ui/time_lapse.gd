class_name TimeLapse
extends Control
## Coming back: the orrery spins through the hours you were away, on screen,
## with the real simulation. Then it shows what was gained.

signal finished

const SECONDS_ON_SCREEN := 5.0

var session: GameSession
var _total: int = 0
var _before: PackedFloat64Array = []
## [icon, tint, how many more], what matters most first.
var _gains: Array[Array] = []
var _marks_before: PackedInt32Array = []
var _age: float = 0.0
var _away: float = 0.0
var _done: bool = false


func setup(p_session: GameSession) -> void:
	session = p_session
	theme = UiTheme.shared()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func run(seconds: float) -> void:
	_away = minf(seconds, session.sim.db.balance.offline_limit)
	_total = int(_away / Sim.STEP)
	session.pending = _total
	_age = 0.0
	_done = false
	_gains = []
	_marks_before = _marks()
	_before = session.sim.economy.native.get_produced()
	visible = true
	session.held = true
	Sfx.play("whoosh", 0.7)


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	if not _done:
		var share := clampf(_age / SECONDS_ON_SCREEN, 0.0, 1.0)
		var wanted := int(_total * share * share * (3.0 - 2.0 * share))
		var budget := Time.get_ticks_msec() + 24
		while _total - session.pending < wanted and session.pending > 0 and Time.get_ticks_msec() < budget:
			session.catch_up(100)
		if session.pending == 0:
			_collect()
	queue_redraw()


func cancel() -> void:
	visible = false
	session.pending = 0


## Stars lit, faces and rings of the sphere, technologies.
func _marks() -> PackedInt32Array:
	var sim := session.sim
	return [sim.voyages.launched, sim.dyson.panels + sim.dyson.rings, sim.research.completed.values().reduce(func(a: int, b: int) -> int: return a + b, 0)]


func _collect() -> void:
	_done = true
	_age = 0.0
	var marks := _marks()
	var icons := ["ships/seed", "ui/sphere", "ui/chart"]
	for i in marks.size():
		if marks[i] > _marks_before[i]:
			_gains.append([Art.tex(icons[i]), Color.WHITE if i == 0 else Art.GOLD_LIGHT, float(marks[i] - _marks_before[i])])
	var after: PackedFloat64Array = session.sim.economy.native.get_produced()
	var totals := {}
	for c in session.sim.economy.research_cell:
		var item := c % session.sim.economy.item_count
		totals[item] = totals.get(item, 0.0) + after[c] - _before[c]
	var ranked := totals.keys()
	ranked.sort_custom(func(a: int, b: int) -> bool:
		return session.sim.db.items[a].tier * 1e9 + totals[a] > session.sim.db.items[b].tier * 1e9 + totals[b])
	for item: int in ranked:
		if totals[item] >= 1.0 and _gains.size() < 8:
			_gains.append([Art.item(item), Color.WHITE, totals[item]])
	Sfx.play("goal")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _done and _age > 0.4:
		visible = false
		session.held = false
		finished.emit()
	accept_event()


func _draw() -> void:
	if not visible:
		return
	UiTheme.shared()
	var center := size * 0.5
	var shade := 0.35 if not _done else lerpf(0.35, 0.80, clampf(_age * 3.0, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.027, 0.075, shade))
	var passed := _away * (1.0 - session.pending / maxf(_total, 1.0))
	var clock := Vector2(center.x, size.y - 150.0) if not _done else center - Vector2(0, 170)
	draw_circle(clock, 66, Color(Art.INK, 0.9), true, -1.0, true)
	draw_arc(clock, 66, 0, TAU, 80, Color(Art.GOLD, 0.7), 3.0, true)
	draw_arc(clock, 66, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - session.pending / maxf(_total, 1.0)), 80, Art.GOLD_LIGHT, 7.0, true)
	draw_string(UiTheme.numbers, clock + Vector2(-66, 11), Art.time_text(passed), HORIZONTAL_ALIGNMENT_CENTER, 132, 30, Art.CREAM)
	if not _done:
		return
	var i := 0
	var columns := mini(_gains.size(), 4)
	for gain in _gains:
		var show := clampf(_age * 5.0 - i * 0.5, 0.0, 1.0)
		var row := i / 4
		var x := center.x + (i % 4 - (columns - 1) * 0.5) * 190.0
		var y := center.y + row * 118.0
		var icon: Texture2D = gain[0]
		var fit := icon.get_size() * 64.0 / maxf(icon.get_width(), icon.get_height())
		draw_texture_rect(icon, Rect2(Vector2(x, y - 10) - fit * 0.5, fit), false, Color(gain[1], show))
		draw_string(UiTheme.numbers, Vector2(x - 80, y + 54), "+" + Art.short_number(gain[2] * show), HORIZONTAL_ALIGNMENT_CENTER, 160, 27, Color(Art.CREAM, show))
		i += 1
	var pulse := 0.5 + 0.5 * sin(_age * 4.0)
	draw_circle(Vector2(center.x, size.y - 150), 42 + 4 * pulse, Color(Art.TEAL, 0.25), true, -1.0, true)
	draw_texture_rect(Art.tex("ui/check"), Rect2(center.x - 28, size.y - 178, 56, 56), false, Art.TEAL.lerp(Art.CREAM, pulse * 0.5))
