class_name SlotView
extends Node2D
## One building on the rim. Its state is told by motion first: working machines
## move, starved ones stop and hold up the item they lack, dark ones lack power.

## World units per drawing unit; the art is drawn on 192x224 with y=208 as ground.
const UNIT := 0.262
const RASTER := 1.5
const ORIGIN := Vector2(96, 208)

var session: GameSession
var world: int
var slot: int
var fx: FxLayer

var state: SlotState
var _shown: String = ""
var _body: Node2D
## Drawn once per level, not once per frame.
var _pips: Node2D
var _parts: Dictionary = {}
var _lit: Sprite2D
var _drop: float = 1.0
var _flash: float = 0.0
var _phase: float = 0.0
var _activity: float = 0.0
var _smoke: float = 0.0
var _starved_for: float = 0.0
var _bubble_item: int = -1
var _bubble_kind: String = ""
var _bubble_size: float = 0.0
var _lift: float = 0.0
## Another machine nearby already says what is missing.
var echo: bool = false
## Something else is missing in more places on this world.
var quiet: bool = false
var dragged: bool = false
var hovered: bool = false


func setup(p_session: GameSession, p_world: int, p_slot: int, p_fx: FxLayer) -> void:
	session = p_session
	world = p_world
	slot = p_slot
	fx = p_fx
	_phase = slot * 1.7 + world
	_pips = Node2D.new()
	_pips.draw.connect(_draw_pips)
	add_child(_pips)
	_body = Node2D.new()
	add_child(_body)
	refresh()


func up() -> Vector2:
	return Vector2.UP.rotated(rotation)


## Middle of the building in the parent's frame.
func chest(height: float = 22.0) -> Vector2:
	return position + up() * height


func refresh(what: String = "") -> void:
	state = session.sim.slot_at(world, slot)
	var key := "" if state.is_empty() else "%s_%d" % [state.building, Art.tier(state.level)]
	if key != _shown:
		_shown = key
		_rebuild()
	match what:
		"built":
			_drop = 0.0
		"upgraded":
			_flash = 1.0
			fx.ring(chest(), 6.0, 44.0, Art.GOLD_LIGHT, 0.6)
			fx.ring(chest(), 2.0, 26.0, Art.CREAM, 0.35)
			fx.burst(chest(8.0), up(), Art.GOLD_LIGHT, 26, 95.0)
	_pips.queue_redraw()
	queue_redraw()


func _rebuild() -> void:
	for child in _body.get_children():
		child.queue_free()
	_parts.clear()
	_lit = null
	if state.is_empty():
		return
	var tier := Art.tier(state.level)
	match state.building:
		"miner":
			_part("drill", "miner_drill", Vector2(96, 128))
		"solar":
			pass
		"launcher":
			_part("sail", "launcher_sail", Vector2(96, 120))
	_part("base", "%s_%d" % [state.building, tier], Vector2(96, 112))
	match state.building:
		"miner":
			_part("wheel", "miner_wheel", Vector2(96, 42 - tier * 8)).scale *= 0.8
			_part("heap", "miner_heap", Vector2(66, 184)).modulate = Art.item_color(state.deposit)
		"smelter":
			_part("glow", "smelter_glow", Vector2(96, 171))
		"assembler":
			_part("gear", "assembler_gear", Vector2(92, 167)).scale *= 0.88
			_part("small", "assembler_small", Vector2(114, 147)).scale *= 0.8
		"lab":
			var drum := 138 - tier * 8
			_part("light", "lab_light", Vector2(42 + 52, drum - 52 + 53)).material = Art.additive()
			_part("scope", "lab_scope", Vector2(96, drum - 34)).scale *= 0.62
		"solar":
			_part("head", "solar_head_%d" % tier, Vector2(96, 96))
		"depot":
			_part("hook", "depot_hook", Vector2(94, 74))
		"amplifier":
			_part("orb", "amplifier_orb", Vector2(96, 150 - (5 + tier) * 13 - 8)).scale *= 0.8
		"reactor":
			_part("plasma", "reactor_plasma", Vector2(96, 110)).material = Art.additive()
	_lit = _part("lit", "%s_%d_lit" % [state.building, tier], Vector2(96, 112))


func _part(name_in: String, texture: String, center: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = Art.tex("buildings/" + texture)
	sprite.scale = Vector2.ONE * UNIT / RASTER
	sprite.position = (center - ORIGIN) * UNIT
	_body.add_child(sprite)
	_parts[name_in] = sprite
	return sprite


func animate(delta: float, sun: Vector2, detail: bool) -> void:
	var day := smoothstep(-0.35, 0.35, up().dot(sun))
	var target := 0.0
	if state.machine >= 0:
		if state.machine < session.utilization.size():
			target = session.utilization[state.machine]
	elif state.building == "solar":
		target = day
	_activity = lerpf(_activity, target if session.is_running() else 0.0, 1.0 - exp(-delta * 4.0))
	_drop = minf(1.0, _drop + delta * 2.6)
	_flash = move_toward(_flash, 0.0, delta * 2.2)
	_lift = move_toward(_lift, 1.0 if dragged else 0.35 if hovered and not state.is_empty() else 0.0, delta * 7.0)
	if state.is_empty():
		return

	# Landing: fall from above, squash on contact.
	var fall := 1.0 - _drop
	var height := pow(fall, 2.0) * 90.0
	if _drop >= 1.0 and has_meta("falling"):
		remove_meta("falling")
		fx.dust(position, up(), 40.0, Color(Art.CREAM, 0.55))
		fx.ring(position, 8.0, 34.0, Color(Art.CREAM, 0.8), 0.4)
		Sfx.play("land", randf_range(0.95, 1.05))
	elif _drop < 1.0:
		set_meta("falling", true)
	_body.position = Vector2(0, -height - _lift * 6.0)
	# An upgrade hops: crouch, leap, land.
	var hop := 1.0 - clampf(_flash, 0.0, 1.0)
	if _flash > 0.0:
		_body.position.y -= 13.0 * maxf(0.0, sin((hop - 0.18) / 0.52 * PI)) if hop > 0.18 and hop < 0.70 else 0.0
	var squash := 0.22 * sin(hop * TAU * 1.5) * (1.0 - hop) * -1.0 if _flash > 0.0 else 0.0
	_body.scale = Vector2(1.0 - squash * 0.6, 1.0 + squash)
	var shade := Art.NIGHT.lerp(Art.DAY, day)
	if state.stunned_until > session.sim.tick:
		shade = shade.lerp(Color(0.35, 0.35, 0.45), 0.6)
	if session.sim.worlds[world].surge_until > session.sim.tick:
		shade = shade.lerp(Color(1.25, 1.1, 1.5), 0.45 + 0.25 * sin(session.now() * 14.0 + _phase))
	shade = shade.lerp(Color(2.4, 2.1, 1.5), _flash)
	_body.modulate = Color(shade, 0.55 if dragged else 1.0)
	if _lit != null:
		_lit.modulate = Color(2.8, 2.4, 1.8, clampf(1.0 - day * 1.6, 0.0, 1.0) * (1.0 if _activity > 0.05 or state.machine < 0 else 0.35))
	if detail:
		_animate_parts(delta, sun)
		var before := _bubble_size
		_update_bubble(delta)
		if _bubble_size > 0.0 or before > 0.0:
			queue_redraw()


func _animate_parts(delta: float, sun: Vector2) -> void:
	var speed := _activity * (0.7 + 0.08 * state.level)
	_phase += delta * speed
	match state.building:
		"miner":
			var stroke := absf(sin(_phase * 4.2))
			(_parts["drill"] as Sprite2D).position = (Vector2(96, 116 + stroke * 26) - ORIGIN) * UNIT
			(_parts["wheel"] as Sprite2D).rotation = _phase * 4.2
			(_parts["heap"] as Sprite2D).modulate = Art.item_color(state.deposit)
			_emit(delta, speed * 1.3, func() -> void:
				fx.burst(position + up() * 2.0, up(), Art.item_color(state.deposit), 2, 34.0, 1.2))
		"smelter":
			var flame := _parts["glow"] as Sprite2D
			flame.modulate = Color(1, 1, 1, 0.12 + 0.88 * _activity) * (0.86 + 0.14 * sin(_phase * 13.0))
			flame.scale = Vector2.ONE * UNIT / RASTER * Vector2(1.0, 0.92 + 0.08 * sin(_phase * 9.0))
			_emit(delta, speed * 1.7, func() -> void:
				var tops := [[Vector2(96, 34)], [Vector2(76, 46), Vector2(116, 28)], [Vector2(64, 52), Vector2(96, 20), Vector2(128, 40)]]
				var options: Array = tops[Art.tier(state.level)]
				var mouth: Vector2 = (options[randi() % options.size()] - ORIGIN) * UNIT
				fx.puff(position + mouth.rotated(rotation), up().rotated(randf_range(-0.2, 0.3)) * randf_range(9.0, 15.0), randf_range(1.6, 2.6), Color(0.80, 0.82, 0.95, 0.32), 2.0))
		"assembler":
			(_parts["gear"] as Sprite2D).rotation = _phase * 1.6
			(_parts["small"] as Sprite2D).rotation = -_phase * 2.6
		"lab":
			(_parts["scope"] as Sprite2D).rotation = sin(session.now() * 0.35 + slot) * 0.22
			var tech := session.sim.research.current()
			var color := Color(0.5, 0.6, 0.8)
			if tech != null:
				var packs := tech.pack_items
				color = Art.item_color(packs[int(_phase * 0.8) % packs.size()])
			(_parts["light"] as Sprite2D).modulate = Color(color, 0.10 + _activity * (0.60 + 0.30 * sin(_phase * 5.0)))
		"solar":
			var head := _parts["head"] as Sprite2D
			var aim := clampf(wrapf(sun.angle() + PI * 0.5 - rotation, -PI, PI), -1.05, 1.05)
			head.rotation = lerp_angle(head.rotation, aim, 1.0 - exp(-delta * 2.0))
		"depot":
			(_parts["hook"] as Sprite2D).position = (Vector2(110 - 18 * sin(_phase * 1.1), 74) - ORIGIN) * UNIT
		"amplifier":
			(_parts["orb"] as Sprite2D).modulate = Color.WHITE * (0.75 + 0.55 * _activity * (0.5 + 0.5 * sin(_phase * 5.0)))
		"reactor":
			var plasma := _parts["plasma"] as Sprite2D
			plasma.rotation = _phase * 5.0
			plasma.modulate = Color(1, 1, 1, 0.08 + 0.92 * _activity)
		"launcher":
			var lift := fmod(_phase * 0.55, 1.0)
			var sail := _parts["sail"] as Sprite2D
			sail.position = (Vector2(96, 150 - 150 * lift * lift) - ORIGIN) * UNIT
			sail.modulate = Color(1, 1, 1, _activity * minf(1.0, lift * 4.0))


func _emit(delta: float, per_second: float, action: Callable) -> void:
	_smoke += delta * per_second
	if _smoke >= 1.0:
		_smoke = 0.0
		action.call()


func _update_bubble(delta: float) -> void:
	var kind := ""
	var item := -1
	if state.machine >= 0 and state.stunned_until <= session.sim.tick:
		if state.machine < session.limits.size():
			match session.limits[state.machine]:
				1:
					kind = "wants"
					var cell := session.limit_cells[state.machine]
					item = cell % session.sim.economy.item_count
				2:
					kind = "full"
				3:
					kind = "power"
	if kind != "" and _activity < (0.12 if kind == "full" else 0.55):
		_starved_for += delta
	else:
		_starved_for = 0.0
	var show := _starved_for > (6.0 if kind == "full" else 1.2) and not dragged and not session.scenery
	if show:
		_bubble_kind = kind
		_bubble_item = item
	_bubble_size = move_toward(_bubble_size, 1.0 if show else 0.0, delta * 5.0)


## What this machine is asking for, "" if nothing.
func lack() -> String:
	return "" if _bubble_size <= 0.0 or _bubble_kind in ["", "full"] else "%s%d" % [_bubble_kind, _bubble_item]


func _draw() -> void:
	if state == null or state.is_empty():
		return
	if _bubble_size > 0.0 and _bubble_kind != "":
		var bob := sin(session.now() * 3.0 + slot) * 1.2
		if _bubble_kind == "full":
			_draw_surplus(bob)
			return
		if echo:
			draw_circle(Vector2(0, -56.0 + bob), 3.4 * _bubble_size, Color(Art.INK, 0.9), true, -1.0, true)
			draw_circle(Vector2(0, -56.0 + bob), 2.3 * _bubble_size, Color(Art.CORAL, 0.9), true, -1.0, true)
			return
		draw_set_transform(Vector2(0, -62.0 + bob), -global_rotation, Vector2.ONE * _bubble_size * (0.76 if quiet else 1.0))
		draw_circle(Vector2.ZERO, 9.4, Color(Art.INK, 0.92), true, -1.0, true)
		draw_arc(Vector2.ZERO, 9.4, 0, TAU, 32, Color(Art.CORAL, 0.45) if quiet else Art.CORAL, 1.5, true)
		var icon := Art.tex("ui/power") if _bubble_kind == "power" else Art.item(_bubble_item)
		var tint := Art.GOLD_LIGHT if _bubble_kind == "power" else Color.WHITE
		draw_texture_rect(icon, Rect2(-6.2, -6.2, 12.4, 12.4), false, tint)
		draw_set_transform(Vector2.ZERO)


## Nobody takes what this makes: a quiet hint that the slot could serve better.
func _draw_surplus(bob: float) -> void:
	draw_set_transform(Vector2(0, -59.0 + bob), -global_rotation, Vector2.ONE * _bubble_size)
	draw_circle(Vector2.ZERO, 6.2, Color(Art.INK, 0.80), true, -1.0, true)
	draw_arc(Vector2.ZERO, 6.2, 0, TAU, 28, Color(Art.MUTED, 0.75), 1.0, true)
	draw_texture_rect(Art.tex("ui/crate"), Rect2(-3.9, -3.9, 7.8, 7.8), false, Color(Art.MUTED, 0.95))
	draw_set_transform(Vector2.ZERO)


## Level as studs set into the ground below the building.
func _draw_pips() -> void:
	if state == null or state.is_empty():
		return
	var start: int = [1, 4, 9][Art.tier(state.level)]
	var filled := state.level - start + 1
	var color: Color = [Art.GOLD, Art.CREAM, Art.GOLD_LIGHT][Art.tier(state.level)]
	for i in filled:
		var x := (i - (filled - 1) * 0.5) * 5.0
		_pips.draw_circle(Vector2(x, 5.2), 1.9, Color(Art.INK, 0.75), true, -1.0, true)
		_pips.draw_circle(Vector2(x, 5.0), 1.25, color, true, -1.0, true)
