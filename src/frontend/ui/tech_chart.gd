class_name TechChart
extends Control
## Research as a star chart: finished technologies shine, reachable ones pulse,
## the rest are faint. Click a star to queue it.

signal closed

const STEP := Vector2(150, 118)

var session: GameSession
var _nodes: Dictionary = {}
var _sky: Control
var _card: PanelContainer
var _card_body: VBoxContainer
var _open: float = 0.0
var _scroll: float = 0.0
var _scroll_target: float = 0.0
var _dragging: bool = false
var _close_button: Medallion
var _hovered: String = ""
var _leaving: float = -1.0


func setup(p_session: GameSession) -> void:
	session = p_session
	theme = UiTheme.shared()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_sky = Control.new()
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sky)
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_body = VBoxContainer.new()
	_card_body.add_theme_constant_override("separation", 8)
	_card_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_body)
	_card.visible = false
	add_child(_card)
	_close_button = Medallion.make(Art.tex("ui/close"), 64.0, close)
	add_child(_close_button)
	session.sim_changed.connect(_rebuild)


func _rebuild(sim: Sim) -> void:
	for id: String in _nodes:
		_nodes[id].queue_free()
	_nodes.clear()
	for tech in sim.db.techs:
		var node := Medallion.make(null, 84.0)
		Hud._apply_tech_icon(node, Art.TECH_ICONS.get(tech.id, ["ui/chart"]))
		node.pressed.connect(_choose.bind(tech.id, node))
		node.hovered.connect(func(inside: bool) -> void: _describe(tech.id if inside else ""))
		_sky.add_child(node)
		_nodes[tech.id] = node


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	visible = true
	_leaving = -1.0
	_open = 0.0
	_scroll = _focus_scroll()
	_scroll_target = _scroll
	Sfx.play("chart")


func close() -> void:
	if not visible:
		return
	visible = false
	_card.visible = false
	Sfx.play("pick", 0.9)
	closed.emit()


func _focus_scroll() -> float:
	var front := 0.0
	for tech in session.sim.db.techs:
		if session.sim.research.is_available(tech.id) and not tech.endless:
			front = maxf(front, tech.chart.y)
	return maxf(0.0, front * STEP.x - size.x * 0.55)


func _place(tech: TechDef) -> Vector2:
	# The tree grows to the right; a small jitter keeps it from looking like a grid.
	var wobble := Vector2(sin(tech.chart.x * 5.1 + tech.chart.y * 2.3), cos(tech.chart.x * 3.7 + tech.chart.y * 4.9)) * 17.0
	return Vector2(190.0 + tech.chart.y * STEP.x, size.y * 0.5 + (tech.chart.x - 1.0) * STEP.y) + wobble


func _choose(id: String, node: Medallion) -> void:
	var research := session.sim.research
	if research.queue.has(id):
		if research.queue[0] != id and research.prioritise(id):
			Sfx.play("queue", 1.1)
		else:
			research.remove(id)
			Sfx.play("pick", 0.8)
	elif research.enqueue(id):
		Sfx.play("queue")
		# The first few times there is nothing else to do here: lead back.
		if research.queue.size() == 1 and research.completed.size() < 3:
			_leaving = 0.9
	elif research.is_available(id) and research.prioritise(id):
		Sfx.play("queue")
	else:
		node.refuse()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_target -= 130.0
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_target += 130.0
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			close()
	elif event is InputEventMouseMotion and _dragging:
		_scroll_target -= event.relative.x
		_scroll = _scroll_target
	elif event is InputEventPanGesture:
		_scroll_target += (event.delta.x + event.delta.y) * 26.0
	accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_R, KEY_TAB]:
		get_viewport().set_input_as_handled()
		close()


func _known(tech: TechDef) -> bool:
	return not tech.endless or session.sim.dyson.is_complete()


func _process(delta: float) -> void:
	if not visible or session.sim == null:
		return
	_open = move_toward(_open, 1.0, delta * 4.0)
	if _leaving > 0.0:
		_leaving -= delta
		if _leaving <= 0.0:
			close()
			return
	var research := session.sim.research
	var last := 0.0
	for tech in session.sim.db.techs:
		if _known(tech):
			last = maxf(last, tech.chart.y)
	_scroll_target = clampf(_scroll_target, 0.0, maxf(0.0, 380.0 + last * STEP.x - size.x))
	_scroll = lerpf(_scroll, _scroll_target, 1.0 - exp(-delta * 12.0))
	_sky.position.x = -_scroll
	_close_button.position = Vector2(size.x - 92, 28)
	for tech in session.sim.db.techs:
		var node: Medallion = _nodes[tech.id]
		node.visible = _known(tech)
		node.position = _place(tech) - node.size * 0.5
		var done := research.is_done(tech.id)
		var ready := research.can_queue(tech.id)
		var place := research.queue.find(tech.id)
		node.rim = Art.GOLD_LIGHT if done else Art.GOLD if ready or place >= 0 else Art.INK_LINE
		node.face = Color("4a3a22") if done else Color(Art.INK_PANEL, 0.98)
		node.dimmed = not done and not ready and place < 0
		node.enabled = not done
		node.badge = str(place + 1) if place >= 0 else str(research.completed.get(tech.id, 0)) if tech.endless and research.completed.has(tech.id) else ""
		node.badge_color = Art.TEAL
		node.calling = ready and research.queue.is_empty() and research.is_available(tech.id)
		node.progress = research.progress_of(tech.id) if not done and research.progress_of(tech.id) > 0.0 else -1.0
	if _card.visible:
		var node: Medallion = _nodes[_hovered]
		var at := node.global_position + Vector2(node.size.x * 0.5 - _card.size.x * 0.5, node.size.y + 18)
		if at.y + _card.size.y > size.y - 20:
			at.y = node.global_position.y - _card.size.y - 18
		_card.position = at.clamp(Vector2(20, 20), size - _card.size - Vector2(20, 20))
	queue_redraw()


func _describe(id: String) -> void:
	_hovered = id
	for child in _card_body.get_children():
		child.queue_free()
	_card.visible = id != ""
	if id == "":
		return
	var tech := session.sim.db.tech(id)
	var title := UiTheme.title(tr("TECH_" + id), 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_body.add_child(title)
	_card_body.add_child(_effects(tech))
	if not session.sim.research.is_done(id):
		var cost := {}
		for item in tech.pack_items:
			cost[item] = session.sim.research.total_cycles(id)
		_card_body.add_child(CostRow.make(cost, null, 26.0))
	_card.reset_size()


func _effects(tech: TechDef) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	for effect: Dictionary in tech.effects:
		if effect["op"] == "unlock":
			match effect["kind"]:
				"building":
					row.add_child(UiTheme.icon(Art.building(effect["id"]), 58))
				"recipe":
					row.add_child(UiTheme.icon(Art.item(session.sim.db.recipe(effect["id"]).main_output()), 42))
				"world":
					row.add_child(UiTheme.icon(Art.tex("ships/pod"), 40))
					row.add_child(UiTheme.label(tr("WORLD_" + effect["id"]), 22, Art.CREAM))
			continue
		var icon := _effect_icon(effect["key"])
		row.add_child(UiTheme.icon(Art.tex(icon), 40, Color.WHITE if not icon.begins_with("ui/") else Art.GOLD_LIGHT))
		var value := float(effect["value"])
		row.add_child(UiTheme.label("×%s" % String.num(value, 2) if effect["op"] == "mul" else "+%d" % int(value), 26, Art.TEAL))
	return row


func _effect_icon(key: String) -> String:
	match key:
		"rate.miner": return "buildings/miner_0"
		"rate.smelter": return "buildings/smelter_0"
		"rate.assembler": return "buildings/assembler_0"
		"rate.lab": return "buildings/lab_0"
		"rate.launcher": return "buildings/launcher_0"
		"rate.all": return "ui/gear"
		"solar": return "buildings/solar_head_0"
		"level_cap": return "ui/upgrade"
		"extra_slots": return "ui/slot"
		"storage", "ship.capacity": return "ui/crate"
		"ship.speed": return "ships/shuttle"
		"surge.max", "surge.recharge": return "ui/bolt"
		"dyson.power": return "ui/sphere"
	return "ui/star"


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.020, 0.027, 0.075, 0.965 * _open))
	if session.sim == null:
		return
	# Engraved celestial grid behind the constellation.
	var pole := Vector2(size.x * 0.5 - _scroll * 0.35, size.y * 1.9)
	for i in 9:
		draw_arc(pole, size.y * (0.75 + i * 0.16), PI * 1.02, PI * 1.98, 96, Color(Art.GOLD, 0.07 * _open), 1.6, true)
	for i in 23:
		var ray := Vector2.from_angle(PI * 1.02 + PI * 0.96 * i / 22.0)
		draw_line(pole + ray * size.y * 0.75, pole + ray * size.y * 2.1, Color(Art.GOLD, 0.05 * _open), 1.4, true)
	var research := session.sim.research
	for tech in session.sim.db.techs:
		if not _known(tech):
			continue
		var to := _place(tech) + _sky.position
		for id in tech.prerequisites:
			var from := _place(session.sim.db.tech(id)) + _sky.position
			var lit := research.completed.has(id)
			var both := lit and research.completed.has(tech.id)
			var gap := (to - from).normalized() * 50.0
			draw_line(from + gap, to - gap, Color(Art.GOLD_LIGHT, 0.95 * _open) if both else Color(Art.GOLD, 0.5 * _open) if lit else Color(Art.MUTED, 0.20 * _open), 3.6 if both else 2.2, true)
		if research.is_done(tech.id):
			draw_texture_rect(Art.glow(), Rect2(to - Vector2.ONE * 86, Vector2.ONE * 172), false, Color(Art.GOLD, 0.34 * _open))
