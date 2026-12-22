class_name WorldStock
extends Control
## What one world other than home has in store: every item it makes, uses or
## holds, how much, and what its own machines add or take per minute. Coral means
## machines here are waiting for it.

const ROW := 34.0
const WIDTH := 196.0
const MOST := 11

var session: GameSession
## -1 hides the list.
var world: int = -1
## Middle of the left edge.
var anchor: Vector2 = Vector2.ZERO

var _rows: Array[int] = []
var _shown_world: int = -1
var _alpha: float = 0.0
var _since: float = INF
var _wanted: Dictionary = {}


func setup(p_session: GameSession) -> void:
	session = p_session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	session.sim_changed.connect(func(_sim: Sim) -> void:
		world = -1
		_shown_world = -1
		_alpha = 0.0)


func _process(delta: float) -> void:
	_alpha = move_toward(_alpha, 1.0 if world >= 0 else 0.0, delta * 7.0)
	_since += delta
	if world >= 0 and (world != _shown_world or _since > 0.25):
		if world != _shown_world:
			_rows.clear()
		_shown_world = world
		_since = 0.0
		_collect()
	visible = _alpha > 0.0 and _shown_world >= 0
	if not visible:
		return
	size = Vector2(WIDTH, 58.0 + ROW * _rows.size())
	position = Vector2(anchor.x, clampf(anchor.y - 28.0, 100.0, get_viewport_rect().size.y - size.y - 150.0)).round()
	queue_redraw()


func _collect() -> void:
	var sim := session.sim
	var known := {}
	_wanted.clear()
	for slot in sim.worlds[world].slots:
		var product := sim.economy.product_of(slot)
		if product >= 0:
			known[product] = true
		for item: int in sim.economy.inputs_of(slot):
			known[item] = true
		if slot.machine >= 0 and slot.machine < session.limits.size() and session.limits[slot.machine] == 1 and session.utilization[slot.machine] < 0.7:
			_wanted[session.limit_cells[slot.machine] % sim.economy.item_count] = true
	for item in sim.db.items:
		if sim.economy.stock(world, item.index) >= 1.0:
			known[item.index] = true
	# A row stays while the list is open, or the rest would jump about.
	for item in _rows:
		known[item] = true
	_rows.clear()
	for item in sim.db.items:
		if known.has(item.index) and _rows.size() < MOST:
			_rows.append(item.index)


func _draw() -> void:
	var sim := session.sim
	if sim == null or _shown_world < 0:
		return
	var a := _alpha
	var font := UiTheme.numbers
	draw_style_box(UiTheme.panel(Color(Art.INK_PANEL, 0.90 * a), Color(Art.GOLD, 0.45 * a), 16), Rect2(Vector2.ZERO, size))
	draw_string(UiTheme.display, Vector2(16, 34), tr("WORLD_" + sim.db.worlds[_shown_world].id), HORIZONTAL_ALIGNMENT_LEFT, 110, 25, Color(Art.GOLD_LIGHT, a))
	draw_string(font, Vector2(104, 33), tr("PER_MINUTE"), HORIZONTAL_ALIGNMENT_RIGHT, 78, 16, Color(Art.MUTED, 0.8 * a))
	var cap := sim.economy.capacity(_shown_world)
	for i in _rows.size():
		var item := _rows[i]
		var y := 46.0 + ROW * i
		var amount := sim.economy.stock(_shown_world, item)
		var cell := sim.economy.cell(_shown_world, item)
		var net := (sim.economy.made[cell] - sim.economy.used[cell]) * 60.0
		var short: bool = _wanted.has(item)
		draw_texture_rect(Art.item(item), Rect2(14, y + 2, 27, 27), false, Color(1, 1, 1, a))
		draw_string(font, Vector2(48, y + 23), Art.short_number(amount), HORIZONTAL_ALIGNMENT_LEFT, 60, 21, Color(Art.CORAL if short else Art.CREAM, a))
		draw_line(Vector2(48, y + 29), Vector2(92, y + 29), Color(Art.INK, 0.9 * a), 3.0)
		draw_line(Vector2(48, y + 29), Vector2(48 + 44.0 * clampf(amount / cap, 0.0, 1.0), y + 29), Color(Art.item_color(item), a), 3.0)
		if absf(net) >= 0.95:
			var text := "%s%s" % ["+" if net > 0.0 else "−", Art.short_number(absf(net))]
			draw_string(font, Vector2(104, y + 23), text, HORIZONTAL_ALIGNMENT_RIGHT, 78, 20, Color(Art.TEAL if net > 0.0 else Art.CORAL if short else Art.MUTED, a))
