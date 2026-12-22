class_name WorldGround
extends Node2D
## Blueprints and the pipes between neighbours, in front of the planet.

var view: WorldView
var detail: bool = true
## The tubes stand still, the goods in them do not.
var _tubes := Node2D.new()
var _goods := Node2D.new()
var _tube_key: int = -1
var _had_plans: bool = true


func _init() -> void:
	_tubes.draw.connect(_draw_tubes)
	_goods.draw.connect(_draw_goods)
	add_child(_tubes)
	add_child(_goods)


func update(p_detail: bool) -> void:
	detail = p_detail
	_tubes.visible = detail and view.state.colonized
	_goods.visible = _tubes.visible
	# Plans fill up and the beacon turns; without them there is nothing to draw.
	var plans := not view.state.colonized or view.preview_slot >= 0 or view.session.sim.queue.entries.any(func(entry: Blueprint) -> bool: return entry.world == view.index)
	if plans or _had_plans:
		queue_redraw()
	_had_plans = plans
	if not _tubes.visible:
		return
	var key := 0
	for slot in view.state.slots:
		key = hash([key, slot.pipes, slot.recipe, slot.building, slot.deposit])
	if key != _tube_key:
		_tube_key = key
		_tubes.queue_redraw()
	_goods.queue_redraw()


func _draw() -> void:
	if not view.state.colonized:
		_draw_beacon()
		return
	var sim := view.session.sim
	var count := view.state.slots.size()
	for i in count:
		var slot := view.state.slots[i]
		var angle := view.slot_angle(i)
		var up := Vector2.from_angle(angle)
		var at := up * view.def.radius
		var pending := sim.queue.at_slot(view.index, i)
		if pending != null:
			_draw_blueprint(at, up, pending)
		elif view.preview_slot == i and view.preview_building != "" and slot.is_empty():
			_draw_ghost(at, up, view.preview_building, 0.55, 0.0)


## Calls `draw_one` with every slot that has a pipe to the next, and that one.
func _each_pipe(draw_one: Callable) -> void:
	var count := view.state.slots.size()
	for i in count:
		var next := (i + 1) % count
		if next != i and view.state.slots[i].pipes.has(next):
			draw_one.call(i, next)


func _draw_tubes() -> void:
	_each_pipe(_draw_tube)


func _draw_goods() -> void:
	_each_pipe(_draw_good)


func _draw_ghost(at: Vector2, up: Vector2, building: String, alpha: float, progress: float) -> void:
	var texture := Art.building(building)
	var size := Vector2(192, 224) * SlotView.UNIT
	draw_set_transform(at, up.angle() + PI * 0.5, Vector2.ONE)
	var foot := size.y * 208.0 / 224.0
	draw_texture_rect(texture, Rect2(-size.x * 0.5, -foot, size.x, size.y), false, Color(Art.BLUEPRINT, alpha * 0.85))
	if progress > 0.0:
		var source := texture.get_size()
		var line := lerpf(208.0, 20.0, progress) / 224.0
		draw_texture_rect_region(texture, Rect2(-size.x * 0.5, -foot + size.y * line, size.x, size.y * (1.0 - line)),
			Rect2(0, source.y * line, source.x, source.y * (1.0 - line)), Color(1, 1, 1, 0.92))
	draw_set_transform(Vector2.ZERO)


func _draw_blueprint(at: Vector2, up: Vector2, entry: Blueprint) -> void:
	if entry.kind == Blueprint.Kind.BUILD:
		_draw_ghost(at, up, entry.building, 0.6, entry.progress())
	if not detail:
		return
	# What is still missing floats above, with a ring filling up.
	var spot := at + up * 66.0
	var upright := -view.global_rotation
	draw_set_transform(spot, upright, Vector2.ONE)
	draw_circle(Vector2.ZERO, 9.0, Color(Art.INK, 0.92), true, -1.0, true)
	draw_arc(Vector2.ZERO, 9.0, 0, TAU, 32, Color(Art.GOLD_DARK, 0.8), 1.8, true)
	draw_arc(Vector2.ZERO, 9.0, -PI * 0.5, -PI * 0.5 + TAU * entry.progress(), 32, Art.GOLD_LIGHT, 1.8, true)
	var lacking := _most_missing(entry)
	var icon := Art.item(lacking) if lacking >= 0 else Art.tex("ui/upgrade")
	draw_texture_rect(icon, Rect2(-5.8, -5.8, 11.6, 11.6), false)
	draw_set_transform(Vector2.ZERO)


func _most_missing(entry: Blueprint) -> int:
	var worst := -1
	var share := 0.0
	for item: int in entry.cost:
		var open: float = entry.missing(item) / entry.cost[item]
		if open > share:
			share = open
			worst = item
	return worst


## A conduit hugging the rim ...
func _draw_tube(from: int, to: int) -> void:
	if view.session.sim.economy.pipe_item(view.state.slots[from], view.state.slots[to]) < 0:
		return
	var step := TAU / view.state.slots.size()
	var start := view.slot_angle(from) + step * 0.30
	var end := view.slot_angle(from) + step * 0.70
	var r := view.def.radius + 5.4
	_tubes.draw_arc(Vector2.ZERO, r, start, end, 12, Color(Art.INK, 0.8), 6.6, true)
	_tubes.draw_arc(Vector2.ZERO, r, start, end, 12, Art.GOLD, 5.0, true)
	_tubes.draw_arc(Vector2.ZERO, r + 0.9, start, end, 12, Color(Art.GOLD_LIGHT, 0.8), 1.2, true)
	for edge: float in [start, end]:
		_tubes.draw_circle(Vector2.from_angle(edge) * r, 3.9, Art.GOLD_DARK, true, -1.0, true)
		_tubes.draw_circle(Vector2.from_angle(edge) * r, 2.7, Art.GOLD_LIGHT, true, -1.0, true)


## ... with the goods sliding through it.
func _draw_good(from: int, to: int) -> void:
	var a := view.state.slots[from]
	var item := view.session.sim.economy.pipe_item(a, view.state.slots[to])
	if item < 0:
		return
	var step := TAU / view.state.slots.size()
	var forward := view.session.sim.economy.product_of(a) == item
	var travel := fposmod(view.session.now() * 0.55 + from * 0.37, 1.0)
	var angle := view.slot_angle(from) + step * lerpf(0.30, 0.70, travel if forward else 1.0 - travel)
	_goods.draw_set_transform(Vector2.from_angle(angle) * (view.def.radius + 5.8), angle + PI * 0.5, Vector2.ONE)
	_goods.draw_circle(Vector2.ZERO, 4.6, Color(Art.INK, 0.85), true, -1.0, true)
	_goods.draw_texture_rect(Art.item(item), Rect2(-3.9, -3.9, 7.8, 7.8), false)
	_goods.draw_set_transform(Vector2.ZERO)


## A world waiting to be claimed: a slowly turning dashed ring.
func _draw_beacon() -> void:
	var time := view.session.now() if view.session.is_running() else Time.get_ticks_msec() * 0.001
	var r := view.def.radius + 16.0
	var width := clampf(2.0 / view.rig.current_zoom(), 1.5, 8.0)
	for i in 12:
		var from := time * 0.25 + TAU * i / 12.0
		draw_arc(Vector2.ZERO, r, from, from + TAU / 24.0, 6, Color(Art.GOLD_LIGHT, 0.75), width, true)
