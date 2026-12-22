class_name TechChart
extends Control
## Research as a star chart. Each row is one line of machines or ships getting
## better, each group of columns is paid with one kind of pack. Finished
## technologies shine, reachable ones are bright, the rest are faint.

signal closed
signal doctrine_requested

const STEP := Vector2(156, 98)
const FIRST := Vector2(150, 130)
const NODE := 74.0
## First column of each kind of pack, and one past the last.
const BANDS := [0, 3, 6, 9, 12]
const PACKS := ["red_pack", "green_pack", "blue_pack", "violet_pack", "gold_pack"]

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
var _hovered_way: int = -1
var _leaving: float = -1.0
## One seat per tier along the lower edge: the way chosen, or an empty star.
var _ways: Array[Medallion] = []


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


func _seat_ways(sim: Sim) -> void:
	for seat in _ways:
		seat.queue_free()
	_ways.clear()
	for def in sim.db.doctrines:
		if def.tier < _ways.size():
			continue
		var tier := def.tier
		var seat := Medallion.make(Art.tex("ui/ways"), 56.0, func() -> void:
			if session.sim.open_doctrine_tiers().has(tier):
				doctrine_requested.emit())
		seat.hovered.connect(func(inside: bool) -> void: _describe_way(tier if inside else -1))
		add_child(seat)
		_ways.append(seat)


func _rebuild(sim: Sim) -> void:
	_seat_ways(sim)
	for id: String in _nodes:
		_nodes[id].queue_free()
	_nodes.clear()
	for tech in sim.db.techs:
		var node := Medallion.make(null, NODE)
		node.caption = tr("TECH_" + tech.id)
		node.caption_stays = true
		node.caption_clamped = false
		node.caption_size = 18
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
	for id: String in _nodes:
		_nodes[id].caption = tr("TECH_" + id)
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
		if session.sim.research.is_available(tech.id) or session.sim.research.completed.has(tech.id):
			front = maxf(front, tech.chart.y)
	return maxf(0.0, front * STEP.x - size.x * 0.55)


func _place(tech: TechDef) -> Vector2:
	return FIRST + Vector2(tech.chart.y * STEP.x, tech.chart.x * STEP.y)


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
	else:
		node.refuse()
		if research.can_queue(id):
			# The queue is full: shake what fills it.
			for waiting in research.queue:
				(_nodes[waiting] as Medallion).refuse()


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
	return not tech.endless or session.sim.research.completed.has("launcher")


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
	_scroll_target = clampf(_scroll_target, 0.0, maxf(0.0, FIRST.x * 2.0 + last * STEP.x - size.x))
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
		node.badge = str(place + 1) if place >= 0 else "+%d" % research.completed[tech.id] if tech.endless and research.completed.has(tech.id) else ""
		node.badge_color = Art.TEAL if place >= 0 else Art.GOLD
		node.calling = ready and research.queue.is_empty() and research.is_available(tech.id)
		node.progress = research.progress_of(tech.id) if not done and research.progress_of(tech.id) > 0.0 else -1.0
		node.caption_color = Art.GOLD_LIGHT if done else Art.CREAM if ready or place >= 0 else Color(Art.MUTED, 0.8)
	_update_ways()
	if _card.visible:
		_card.position = _free_spot(_nodes[_hovered]) if _hovered != "" else _above(_ways[_hovered_way])
	queue_redraw()


func _update_ways() -> void:
	var sim := session.sim
	var open_tiers := sim.open_doctrine_tiers()
	var left := (size.x - (_ways.size() - 1) * 92.0) * 0.5
	for tier in _ways.size():
		var seat := _ways[tier]
		var chosen: String = sim.doctrines.get(tier, "")
		seat.position = Vector2(left + tier * 92.0, size.y - 62.0) - Vector2(seat.size.x * 0.5, seat.size.y * 0.5 - 12.0)
		seat.icon = Art.tex(Art.DOCTRINE_ICONS[chosen] if chosen != "" else "ui/ways")
		seat.tint = Art.GOLD_LIGHT if chosen != "" or open_tiers.has(tier) else Art.MUTED
		seat.rim = Art.GOLD_LIGHT if chosen != "" else Art.GOLD if open_tiers.has(tier) else Art.INK_LINE
		seat.face = Color("4a3a22") if chosen != "" else Color(Art.INK_PANEL, 0.98)
		seat.dimmed = chosen == "" and not open_tiers.has(tier)
		seat.calling = open_tiers.has(tier)


## Over the seat, inside the screen.
func _above(seat: Medallion) -> Vector2:
	return Vector2(clampf(seat.position.x + seat.size.x * 0.5 - _card.size.x * 0.5, 16.0, size.x - _card.size.x - 16.0), seat.position.y - _card.size.y - 16.0)


## Beside the star, wherever it hides the fewest others.
func _free_spot(node: Medallion) -> Vector2:
	var taken: Array[Rect2] = []
	for id: String in _nodes:
		var other: Medallion = _nodes[id]
		if other != node and other.visible:
			taken.append(_with_name(other))
	return Placement.beside(_with_name(node), _card.size, taken, Rect2(Vector2(16, 16), size - Vector2(32, 32)))


## A star and the name written under it.
func _with_name(node: Medallion) -> Rect2:
	var wide := maxf(node.size.x, UiTheme.numbers.get_string_size(node.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, node.caption_size).x)
	return Rect2(node.global_position + Vector2((node.size.x - wide) * 0.5, 0), Vector2(wide, node.size.y + 26.0))


func _clear_card() -> void:
	for child in _card_body.get_children():
		_card_body.remove_child(child)
		child.queue_free()


## What a chosen way does; an empty seat shows what will open it.
func _describe_way(tier: int) -> void:
	_hovered = ""
	_hovered_way = tier
	_clear_card()
	_card.visible = tier >= 0
	if tier < 0:
		return
	var chosen: String = session.sim.doctrines.get(tier, "")
	if chosen != "":
		var title := UiTheme.title(tr("DOCTRINE_" + chosen), 30)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_card_body.add_child(title)
		_card_body.add_child(UiTheme.label(tr("DOCTRINE_HINT_" + chosen), 22))
	elif session.sim.open_doctrine_tiers().has(tier):
		_card_body.add_child(UiTheme.title(tr("DOCTRINE_PICK"), 30))
	else:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		for def in session.sim.db.doctrines:
			if def.tier == tier:
				row.add_child(UiTheme.icon(Art.tex("ui/chart" if def.unlocked_by != "" else "ui/sphere"), 34, Art.GOLD_LIGHT))
				row.add_child(UiTheme.label(tr("TECH_" + def.unlocked_by) if def.unlocked_by != "" else "%d / %d" % [session.sim.dyson.panels, def.unlocked_panels], 24))
				break
		_card_body.add_child(row)
	_card.reset_size()


func _describe(id: String) -> void:
	_hovered = id
	_clear_card()
	_card.visible = id != ""
	if id == "":
		return
	var tech := session.sim.db.tech(id)
	for effect: Dictionary in tech.effects:
		_card_body.add_child(_effect(effect))
	if not session.sim.research.is_done(id):
		var cost := {}
		for item in tech.pack_items:
			cost[item] = session.sim.research.total_cycles(id)
		_card_body.add_child(CostRow.make(cost, null, 26.0))
	_card.reset_size()


## What it gives: picture, name, amount.
func _effect(effect: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	if effect["op"] == "unlock":
		var id: String = effect["id"]
		match effect["kind"]:
			"building":
				row.add_child(UiTheme.icon(Art.building(id), 48))
				row.add_child(UiTheme.label(tr("BUILDING_" + id), 24))
			"recipe":
				var product := session.sim.db.recipe(id).main_output()
				row.add_child(UiTheme.icon(Art.item(product), 38))
				row.add_child(UiTheme.label(tr("ITEM_" + session.sim.db.items[product].id), 24))
			"world":
				var planet := Medallion.make(null, 46.0)
				planet.mouse_filter = Control.MOUSE_FILTER_IGNORE
				planet.world_face = session.sim.db.world(id).index
				row.add_child(planet)
				row.add_child(UiTheme.label(tr("WORLD_" + id), 24))
		return row
	var icon := _effect_icon(effect["key"])
	row.add_child(UiTheme.icon(Art.tex(icon), 38, Color.WHITE if not icon.begins_with("ui/") else Art.GOLD_LIGHT))
	row.add_child(UiTheme.label(tr("EFFECT_" + effect["key"]), 24))
	var value := float(effect["value"])
	row.add_child(UiTheme.label("×%s" % Art.factor(value) if effect["op"] == "mul" else "+%d" % int(value), 27, Art.TEAL))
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
	_draw_bands()
	var research := session.sim.research
	for lit_pass: bool in [false, true]:
		for tech in session.sim.db.techs:
			if not _known(tech):
				continue
			for id in tech.prerequisites:
				if research.completed.has(id) == lit_pass:
					_draw_link(session.sim.db.tech(id), tech)
	for tech in session.sim.db.techs:
		if _known(tech) and research.is_done(tech.id):
			var at := _place(tech) + _sky.position
			draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * 78, Vector2.ONE * 156), false, Color(Art.GOLD, 0.34 * _open))


## Which pack pays for these columns, and whether anyone can make it yet.
func _draw_bands() -> void:
	var packs := session.sim.research.known_packs()
	var bottom := FIRST.y + STEP.y * 8.0 + 60.0
	for i in BANDS.size():
		var left: float = FIRST.x + (BANDS[i] - 0.5) * STEP.x - _scroll
		var right: float = FIRST.x + ((BANDS[i + 1] if i + 1 < BANDS.size() else 15) - 0.5) * STEP.x - _scroll
		if right < 0.0 or left > size.x:
			continue
		var item := session.sim.db.item(PACKS[i])
		var known := packs.has(item.index)
		var tone := Color(item.color, (0.055 if known else 0.022) * _open)
		var wash := left if i > 0 else minf(left, 0.0)
		draw_rect(Rect2(wash, 0, right - wash, size.y), tone)
		if i > 0:
			draw_line(Vector2(left, 34), Vector2(left, bottom), Color(Art.GOLD, (0.42 if known else 0.16) * _open), 1.6, true)
		var x := clampf((left + right) * 0.5, left + 60.0, maxf(left + 60.0, right - 60.0))
		var at := Vector2(x, 54)
		draw_line(Vector2(left + 24, 54), Vector2(x - 44, 54), Color(Art.GOLD, 0.28 * _open), 1.4, true)
		draw_line(Vector2(x + 44, 54), Vector2(right - 24, 54), Color(Art.GOLD, 0.28 * _open), 1.4, true)
		draw_texture_rect(Art.item(item.index), Rect2(at - Vector2.ONE * 26, Vector2.ONE * 52), false, Color(1, 1, 1, (1.0 if known else 0.38) * _open))


## Out of the parent, over to the child's row right away, then straight along it:
## rows are laid out so that nothing stands in between.
func _draw_link(parent: TechDef, child: TechDef) -> void:
	var research := session.sim.research
	var from := _place(parent) + _sky.position + Vector2(NODE * 0.5 + 5.0, 0)
	var to := _place(child) + _sky.position - Vector2(NODE * 0.5 + 5.0, 0)
	if to.x < 0.0 or from.x > size.x:
		return
	var lit := research.completed.has(parent.id)
	var both := lit and research.completed.has(child.id)
	var color := Color(Art.GOLD_LIGHT, 0.95 * _open) if both else Color(Art.GOLD, 0.62 * _open) if lit else Color(Art.MUTED, 0.30 * _open)
	var points := PackedVector2Array([from])
	if absf(from.y - to.y) > 1.0:
		var bend := STEP.x - NODE - 10.0
		var middle := Vector2(from.x + bend, to.y)
		for i in 17:
			var t := i / 16.0
			points.append(from.bezier_interpolate(from + Vector2(bend * 0.62, 0), middle - Vector2(bend * 0.62, 0), middle, t))
	points.append(to)
	draw_polyline(points, color, 3.6 if both else 2.4, true)
