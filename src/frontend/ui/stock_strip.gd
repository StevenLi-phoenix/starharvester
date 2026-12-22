class_name StockStrip
extends Control
## The home stockpile across the top. Items appear when first owned. Each chip
## has a fill line; it pulses when something arrives and turns coral when a
## blueprint or a machine is waiting for it.

const CHIP := Vector2(82, 58)

var session: GameSession
var _seen: Dictionary = {}
var _pulse: PackedFloat32Array = []
var _shown: PackedFloat64Array = []
var _hover: int = -1
var _order: Array[int] = []
var _owner_face: Medallion


func setup(p_session: GameSession) -> void:
	session = p_session
	mouse_filter = Control.MOUSE_FILTER_PASS
	# The home world's face tells whose stock this is.
	_owner_face = Medallion.make(null, 44.0)
	_owner_face.world_face = Sim.HOME
	_owner_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_owner_face)
	session.sim_changed.connect(_reset)


func _reset(sim: Sim) -> void:
	_seen.clear()
	_order.clear()
	_pulse.resize(sim.db.items.size())
	_pulse.fill(0.0)
	_shown.resize(sim.db.items.size())
	_shown.fill(0.0)
	# A loaded game knows more goods than happen to lie here right now.
	for item in sim.db.items:
		if sim.economy.flow[item.index] > 0.001 and sim.economy.home_stock(item.index) < 1.0:
			_seen[item.index] = true


func pulse(item: int) -> void:
	_pulse[item] = 1.0


func chip_center(item: int) -> Vector2:
	var at := _order.find(item)
	return global_position + _rect_of(maxi(at, 0)).get_center() + Vector2(-20, 0)


func _rect_of(position_in_row: int) -> Rect2:
	var scale_x := minf(1.0, (size.x - 56.0) / maxf(CHIP.x * _order.size(), 1.0))
	var width := CHIP.x * scale_x
	var left := (size.x - width * _order.size()) * 0.5 + 20.0
	return Rect2(left + width * position_in_row, 0, width, CHIP.y)


func _process(delta: float) -> void:
	if session == null or session.sim == null:
		return
	var sim := session.sim
	var changed := false
	for item in sim.db.items:
		var amount := sim.economy.home_stock(item.index)
		if amount >= 1.0 and not _seen.has(item.index):
			_seen[item.index] = true
			changed = true
			_pulse[item.index] = 1.0
		_shown[item.index] = lerpf(_shown[item.index], amount, 1.0 - exp(-delta * 9.0)) if absf(_shown[item.index] - amount) > 0.5 else amount
		_pulse[item.index] = move_toward(_pulse[item.index], 0.0, delta * 2.4)
	if changed:
		_order.clear()
		for item in sim.db.items:
			if _seen.has(item.index):
				_order.append(item.index)
	_hover = -1
	var mouse := get_local_mouse_position()
	for i in _order.size():
		if _rect_of(i).has_point(mouse):
			_hover = _order[i]
	_owner_face.visible = not _order.is_empty()
	if not _order.is_empty():
		_owner_face.position = Vector2(_rect_of(0).position.x - 50.0, 3.0)
	queue_redraw()


func _draw() -> void:
	if session == null or session.sim == null or _order.is_empty():
		return
	var sim := session.sim
	var font := UiTheme.numbers
	var cap := sim.economy.capacity(Sim.HOME)
	var first := _rect_of(0)
	var last := _rect_of(_order.size() - 1)
	var bar := Rect2(first.position.x - 60, -14, last.end.x - first.position.x + 72, CHIP.y + 20)
	draw_style_box(_bar_style(), bar)
	var wanted := {}
	for entry in sim.queue.entries:
		for item: int in entry.cost:
			if entry.missing(item) > 0.0:
				wanted[item] = true
	var tier := -1
	# Late in the game twenty kinds share the strip: tighten up, never cut a number.
	var dense := first.size.x < CHIP.x - 1.0
	var picture := 25.0 if dense else 30.0
	var text_x := 30.0 if dense else 40.0
	for i in _order.size():
		var item := _order[i]
		var rect := _rect_of(i)
		if sim.db.items[item].tier != tier:
			if tier >= 0:
				draw_line(Vector2(rect.position.x, 6), Vector2(rect.position.x, CHIP.y - 12), Color(Art.GOLD, 0.28), 1.5, true)
			tier = sim.db.items[item].tier
		var grow := 1.0 + 0.28 * sin(_pulse[item] * PI)
		var icon_size := picture * grow
		var icon_at := Vector2(rect.position.x + text_x - 3.0 - picture * 0.5, 23)
		# Among so many, what the store is full of steps back; what runs short stands out.
		var plenty := dense and _shown[item] >= cap * 0.97 and not wanted.has(item) and _hover != item
		draw_texture_rect(Art.item(item), Rect2(icon_at - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size), false, Color(1, 1, 1, 0.5 if plenty else 1.0))
		var color := Art.MUTED if plenty else Art.CREAM
		if wanted.has(item):
			color = Art.CORAL
		elif _pulse[item] > 0.0:
			color = Art.CREAM.lerp(Art.GOLD_LIGHT, _pulse[item])
		draw_string(font, Vector2(rect.position.x + text_x, 30), Art.short_number(_shown[item]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if dense else 21, color)
		var line := Rect2(rect.position.x + 8, CHIP.y - 13, rect.size.x - 18, 3)
		draw_rect(line, Color(Art.INK, 0.9))
		draw_rect(Rect2(line.position, Vector2(line.size.x * clampf(_shown[item] / cap, 0, 1), 3)), Color(Art.item_color(item), 0.45 if plenty else 0.95))
	if _hover >= 0:
		_draw_tip(_hover, font)


func _bar_style() -> StyleBoxFlat:
	var style := UiTheme.panel(Color(Art.INK_PANEL, 0.86), Color(Art.GOLD, 0.40), 16)
	style.shadow_size = 6
	return style


func _draw_tip(item: int, font: Font) -> void:
	var sim := session.sim
	var net := 0.0
	var cell := sim.economy.cell(Sim.HOME, item)
	net = sim.economy.made[cell] - sim.economy.used[cell]
	if absf(net) * 60.0 < 0.05:
		net = 0.0
	var name_text := tr("ITEM_" + sim.db.items[item].id)
	var rate := "%s%s%s" % ["+" if net > 0.0 else "−" if net < 0.0 else "", Art.rate_text(absf(net)), tr("PER_MINUTE")]
	var name_width := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var width := name_width + font.get_string_size(rate, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 44
	var x := clampf(_rect_of(_order.find(item)).get_center().x - width * 0.5, 0.0, size.x - width)
	# The same goods may pile up elsewhere while home runs dry.
	var elsewhere: Array[WorldState] = []
	for world in sim.worlds:
		if world.colonized and world.index != Sim.HOME and sim.economy.stock(world.index, item) >= 1.0:
			elsewhere.append(world)
	width = maxf(width, 210.0 if not elsewhere.is_empty() else 0.0)
	x = clampf(x, 0.0, size.x - width)
	draw_style_box(UiTheme.panel(Color(Art.INK, 0.96), Color(Art.GOLD, 0.5), 10), Rect2(x, CHIP.y + 12, width, 36 + 30 * elsewhere.size()))
	for i in elsewhere.size():
		var world := elsewhere[i]
		var y := CHIP.y + 37 + 30 * (i + 1)
		var there := sim.economy.cell(world.index, item)
		var gain := sim.economy.made[there] - sim.economy.used[there]
		draw_circle(Vector2(x + 23, y - 7), 8.0, Color(Art.PLANETS[world.def.kind]["mid"]), true, -1.0, true)
		draw_string(font, Vector2(x + 40, y), tr("WORLD_" + world.def.id), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Art.CREAM)
		draw_string(font, Vector2(x, y), Art.short_number(sim.economy.stock(world.index, item)), HORIZONTAL_ALIGNMENT_RIGHT, width - 68, 18, Art.CREAM)
		if absf(gain) * 60.0 >= 0.95:
			draw_string(font, Vector2(x, y), ("+" if gain > 0.0 else "−") + Art.rate_text(absf(gain)), HORIZONTAL_ALIGNMENT_RIGHT, width - 14, 18, Art.TEAL if gain > 0.0 else Art.MUTED)
	draw_string(font, Vector2(x + 14, CHIP.y + 37), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Art.CREAM)
	draw_string(font, Vector2(x + 26 + name_width, CHIP.y + 36), rate, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Art.TEAL if net > 0.0 else Art.CORAL if net < 0.0 else Art.MUTED)
