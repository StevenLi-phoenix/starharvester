class_name WorldRoots
extends Node2D
## Ore veins and empty pads. Drawn before the planet, so the horizon covers their
## feet and they look grown out of the crust.

var view: WorldView
var detail: bool = true
var _key: int = -1


## Only bare ground glitters; what stands on it hides the rest.
func update(p_detail: bool) -> void:
	detail = p_detail
	var key := 2 if detail else 1
	var bare := false
	for slot in view.state.slots:
		key = hash([key, slot.deposit, slot.is_empty()])
		bare = bare or slot.is_empty()
	if bare or key != _key:
		_key = key
		queue_redraw()


func _draw() -> void:
	if not view.state.colonized:
		return
	for i in view.state.slots.size():
		var slot := view.state.slots[i]
		if slot.deposit >= 0:
			_draw_deposit(i, slot)
		elif detail and slot.is_empty():
			_draw_pad(i)


## Crystals in the colour of the ore; low stubs once a miner stands on them.
func _draw_deposit(index: int, slot: SlotState) -> void:
	var color := Art.item_color(slot.deposit)
	var up := Vector2.from_angle(view.slot_angle(index))
	var side := up.orthogonal()
	var bare := slot.is_empty()
	var tall := 1.0 if bare else 0.42
	var hovered := bare and index < view.slots.size() and view.slots[index].hovered
	var shimmer := 0.5 + 0.5 * sin(view.session.now() * 2.2 + index * 1.7)
	var base := up * view.def.radius
	if bare:
		var halo := 30.0 + 4.0 * shimmer + (8.0 if hovered else 0.0)
		draw_texture_rect(Art.glow(), Rect2(base + up * 8.0 - Vector2.ONE * halo, Vector2.ONE * halo * 2.0), false, Color(color, 0.50 if hovered else 0.30))
	for shard: Array in [[-15.0, 11.0, 4.4, -0.34], [15.0, 13.0, 4.8, 0.36], [-7.5, 20.0, 5.6, -0.15], [8.0, 17.0, 5.2, 0.17], [0.5, 25.0, 6.2, 0.02]]:
		var axis := up.rotated(shard[3])
		var across := axis.orthogonal()
		var foot: Vector2 = base + side * float(shard[0]) * -1.0 - up * 9.0
		var height: float = shard[1] * tall + 9.0
		var width: float = shard[2] * (1.0 if bare else 0.8)
		var tip := foot + axis * height
		var neck := foot + axis * (height - width * 1.5)
		var light := color.lightened(0.30 + (0.20 * shimmer if bare else 0.0) + (0.15 if hovered else 0.0))
		draw_colored_polygon(PackedVector2Array([foot + across * width, neck + across * width, tip, neck - across * width * 0.15, foot - across * width * 0.15]), light)
		draw_colored_polygon(PackedVector2Array([foot - across * width * 0.15, neck - across * width * 0.15, tip, neck - across * width, foot - across * width]), color.darkened(0.24))
	if bare and detail:
		var spark := base + up * 20.0 + side * 10.0 * sin(view.session.now() * 0.9 + index)
		draw_texture_rect(Art.glow(), Rect2(spark - Vector2.ONE * 6.0, Vector2.ONE * 12.0), false, Color(color.lightened(0.7), 0.85 * shimmer))


## A low plinth hugging the horizon: quiet until the cursor finds it.
func _draw_pad(index: int) -> void:
	var angle := view.slot_angle(index)
	var up := Vector2.from_angle(angle)
	var chosen := view.selected_slot == index or (index < view.slots.size() and view.slots[index].hovered)
	var r := view.def.radius
	var half := 13.5 / r
	draw_arc(Vector2.ZERO, r + 0.6, angle - half, angle + half, 10, Color(Art.GOLD_DARK, 1.0) if chosen else Color("4a5284"), 6.0, true)
	draw_arc(Vector2.ZERO, r + 3.4, angle - half, angle + half, 10, Art.GOLD_LIGHT if chosen else Color("8791c4"), 1.7, true)
	if not chosen:
		return
	var side := up.orthogonal()
	var at := up * (r + 18.0 + 1.5 * sin(Time.get_ticks_msec() * 0.006))
	draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * 20.0, Vector2.ONE * 40.0), false, Color(Art.GOLD, 0.45))
	draw_line(at - up * 6.0, at + up * 6.0, Art.GOLD_LIGHT, 3.0, true)
	draw_line(at - side * 6.0, at + side * 6.0, Art.GOLD_LIGHT, 3.0, true)
