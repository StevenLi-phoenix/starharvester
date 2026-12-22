class_name WorldGround
extends Node2D
## Ore veins, empty pads, blueprints and the pipes between neighbours.

var view: WorldView
var detail: bool = true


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
		if slot.deposit >= 0:
			_draw_deposit(at, up, slot)
		elif slot.is_empty() and detail:
			_draw_pad(at, up, i)
		var pending := sim.queue.at_slot(view.index, i)
		if pending != null:
			_draw_blueprint(at, up, pending)
		elif view.preview_slot == i and view.preview_building != "" and slot.is_empty():
			_draw_ghost(at, up, view.preview_building, 0.55, 0.0)
	if detail:
		for i in count:
			var next := (i + 1) % count
			if next != i and view.state.slots[i].pipes.has(next):
				_draw_pipe(i, next)


## Crystals growing out of the crust, in the colour of the ore.
func _draw_deposit(at: Vector2, up: Vector2, slot: SlotState) -> void:
	var color := Art.item_color(slot.deposit)
	var side := up.orthogonal()
	var tall := 1.0 if slot.is_empty() else 0.45
	var shimmer := 0.5 + 0.5 * sin(view.session.now() * 2.2 + at.x)
	for shard: Array in [[-13.0, 11.0, 4.6], [12.0, 13.0, 5.0], [-5.0, 20.0, 5.8], [6.0, 16.0, 5.2]]:
		var foot := at + side * shard[0] - up * 4.0
		var height: float = shard[1] * tall + 4.0
		var width: float = shard[2]
		var lean := side * shard[0] * 0.22
		var tip := foot + up * height + lean
		var shoulder := up * height * 0.68 + lean * 0.7
		draw_colored_polygon(PackedVector2Array([foot - side * width, foot - side * width * 0.8 + shoulder, tip, foot + shoulder * 0.9]), color.lightened(0.25 + 0.15 * shimmer))
		draw_colored_polygon(PackedVector2Array([foot, foot + shoulder * 0.9, tip, foot + side * width * 0.8 + shoulder, foot + side * width]), color.darkened(0.22))
	if slot.is_empty() and detail:
		var spark := at + up * 14.0 + side * 9.0 * sin(view.session.now() * 0.9 + at.y)
		draw_texture_rect(Art.glow(), Rect2(spark - Vector2.ONE * 7.0, Vector2.ONE * 14.0), false, Color(color.lightened(0.5), 0.55 * shimmer))


func _draw_pad(at: Vector2, up: Vector2, slot: int) -> void:
	var selected := view.selected_slot == slot
	var hovered := slot < view.slots.size() and view.slots[slot].hovered
	var side := up.orthogonal()
	var color := Color(Art.GOLD_LIGHT, 0.95) if selected or hovered else Color(Art.CREAM, 0.34)
	draw_line(at - side * 15.0 + up * 0.8, at + side * 15.0 + up * 0.8, Color(Art.INK, 0.5), 4.2, true)
	draw_line(at - side * 14.0 + up * 1.2, at + side * 14.0 + up * 1.2, color, 2.2, true)
	if hovered or selected:
		draw_line(at + up * 9.0, at + up * 19.0, color, 2.2, true)
		draw_line(at + up * 14.0 - side * 5.0, at + up * 14.0 + side * 5.0, color, 2.2, true)


func _draw_ghost(at: Vector2, up: Vector2, building: String, alpha: float, progress: float) -> void:
	var texture := Art.building(building)
	var size := Vector2(192, 224) * SlotView.UNIT
	draw_set_transform(at, up.angle() + PI * 0.5, Vector2.ONE)
	var foot := size.y * 208.0 / 224.0
	draw_texture_rect(texture, Rect2(-size.x * 0.5, -foot, size.x, size.y), false, Color(0.55, 0.78, 1.0, alpha * 0.75))
	if progress > 0.0:
		var source := texture.get_size()
		var line := lerpf(208.0, 20.0, progress) / 224.0
		draw_texture_rect_region(texture, Rect2(-size.x * 0.5, -foot + size.y * line, size.x, size.y * (1.0 - line)),
			Rect2(0, source.y * line, source.x, source.y * (1.0 - line)), Color(1, 1, 1, 0.92))
		draw_line(Vector2(-20, -foot + size.y * line), Vector2(20, -foot + size.y * line), Color(Art.GOLD_LIGHT, 0.9), 0.9, true)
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


## A conduit hugging the rim, with the goods sliding through it.
func _draw_pipe(from: int, to: int) -> void:
	var a := view.state.slots[from]
	var b := view.state.slots[to]
	var item := view.session.sim.economy.pipe_item(a, b)
	if item < 0:
		return
	var step := TAU / view.state.slots.size()
	var start := view.slot_angle(from) + step * 0.30
	var end := view.slot_angle(from) + step * 0.70
	var r := view.def.radius + 5.4
	draw_arc(Vector2.ZERO, r, start, end, 12, Color(Art.INK, 0.8), 6.6, true)
	draw_arc(Vector2.ZERO, r, start, end, 12, Art.GOLD, 5.0, true)
	draw_arc(Vector2.ZERO, r + 0.9, start, end, 12, Color(Art.GOLD_LIGHT, 0.8), 1.2, true)
	for edge: float in [start, end]:
		draw_circle(Vector2.from_angle(edge) * r, 3.9, Art.GOLD_DARK, true, -1.0, true)
		draw_circle(Vector2.from_angle(edge) * r, 2.7, Art.GOLD_LIGHT, true, -1.0, true)
	var forward := view.session.sim.economy.product_of(a) == item
	var travel := fposmod(view.session.now() * 0.55 + from * 0.37, 1.0)
	var angle := lerpf(start, end, travel if forward else 1.0 - travel)
	var at := Vector2.from_angle(angle) * (r + 0.4)
	draw_set_transform(at, angle + PI * 0.5, Vector2.ONE)
	draw_circle(Vector2.ZERO, 4.6, Color(Art.INK, 0.85), true, -1.0, true)
	draw_texture_rect(Art.item(item), Rect2(-3.9, -3.9, 7.8, 7.8), false)
	draw_set_transform(Vector2.ZERO)


## A world waiting to be claimed: a slowly turning dashed ring.
func _draw_beacon() -> void:
	var time := view.session.now() if view.session.is_running() else Time.get_ticks_msec() * 0.001
	var r := view.def.radius + 16.0
	var width := clampf(2.0 / view.rig.current_zoom(), 1.5, 8.0)
	for i in 12:
		var from := time * 0.25 + TAU * i / 12.0
		draw_arc(Vector2.ZERO, r, from, from + TAU / 24.0, 6, Color(Art.GOLD_LIGHT, 0.75), width, true)
