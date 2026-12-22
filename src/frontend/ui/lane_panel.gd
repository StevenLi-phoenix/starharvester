class_name LanePanel
extends Control
## A small card next to a lane: which worlds it joins, what flies each way, how
## many ships it has, how full they are and whether goods pile up at the docks.

const WIDTH := 330.0

var session: GameSession
var space: SpaceView
var link: int = -1

var _panel: PanelContainer
var _ends: Array[Medallion] = []
var _names: Array[Label] = []
var _count: Label
var _plus: Medallion
var _minus: Medallion
var _cost: HBoxContainer
var _cost_key: String = ""
var _cargo: Array[HBoxContainer] = []
var _cargo_key: String = ""
var _load: Control
var _waiting: Control
var _at: Vector2 = Vector2.INF


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	theme = UiTheme.shared()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = WIDTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)

	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 10)
	column.add_child(header)
	for i in 2:
		_ends.append(Medallion.make(null, 48.0))
		_ends[i].pressed.connect(_visit.bind(i))
		_names.append(UiTheme.title("", 25))
	header.add_child(_ends[0])
	header.add_child(_names[0])
	header.add_child(UiTheme.icon(Art.tex("ui/lane"), 30, Art.GOLD))
	header.add_child(_names[1])
	header.add_child(_ends[1])

	for i in 2:
		_cargo.append(HBoxContainer.new())
		_cargo[i].alignment = BoxContainer.ALIGNMENT_CENTER
		_cargo[i].add_theme_constant_override("separation", 6)
		column.add_child(_cargo[i])

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	_minus = Medallion.make(Art.tex("ui/minus"), 56.0, func() -> void:
		if session.sim.remove_ship(link):
			Sfx.play("pick", 0.8)
		else:
			_minus.refuse())
	row.add_child(_minus)
	row.add_child(UiTheme.icon(Art.tex("ships/shuttle"), 62))
	_count = UiTheme.label("0", 40)
	_count.custom_minimum_size.x = 48
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_count)
	_plus = Medallion.make(Art.tex("ui/plus"), 64.0, func() -> void:
		if session.sim.add_ship(link):
			Sfx.play("place")
		else:
			_plus.refuse())
	row.add_child(_plus)
	_cost = HBoxContainer.new()
	_cost.alignment = BoxContainer.ALIGNMENT_CENTER
	_cost.add_theme_constant_override("separation", 8)
	column.add_child(_cost)

	_load = _gauge(column, _draw_load)
	_waiting = _gauge(column, _draw_waiting)
	_panel.visible = false
	space.lane_clicked.connect(open)
	space.emptiness_clicked.connect(close)
	space.rig.focus_changed.connect(func(_w: int) -> void: close())
	session.sim_changed.connect(func(_s: Sim) -> void: close())


func _gauge(column: VBoxContainer, painter: Callable) -> Control:
	var gauge := Control.new()
	gauge.custom_minimum_size = Vector2(WIDTH - 32.0, 28)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge.draw.connect(painter)
	column.add_child(gauge)
	return gauge


func is_open() -> bool:
	return link >= 0


func open(index: int) -> void:
	link = index
	space.lanes.selected = index
	_panel.visible = true
	_cost_key = ""
	_cargo_key = "?"
	_at = Vector2.INF
	var lane := session.sim.fleet.links[link]
	for i in 2:
		var world: int = [lane.a, lane.b][i]
		_ends[i].world_face = world
		_names[i].text = tr("WORLD_" + session.sim.db.worlds[world].id)
	Sfx.play("open")


func close() -> void:
	link = -1
	if space.lanes != null:
		space.lanes.selected = -1
	_panel.visible = false


func _visit(end: int) -> void:
	var lane := session.sim.fleet.links[link]
	space.rig.focus_on([lane.a, lane.b][end])


func _process(_delta: float) -> void:
	if link < 0 or session.sim == null:
		return
	if link >= session.sim.fleet.links.size():
		close()
		return
	var sim := session.sim
	var pending := 0
	for entry in sim.queue.entries:
		if entry.kind == Blueprint.Kind.SHIP and entry.link == link:
			pending += 1
	_count.text = str(sim.fleet.ships_on(link)) + ("+%d" % pending if pending > 0 else "")
	_plus.calling = sim.fleet.links[link].backlog > 1.5 and sim.fleet.links[link].fill > 0.6
	_refresh_cost(sim)
	_refresh_cargo(sim)
	_load.queue_redraw()
	_waiting.queue_redraw()
	if _panel.size != _panel.get_combined_minimum_size():
		_panel.reset_size()
	_follow()


## Stays next to the lane's button and off the planets.
func _follow() -> void:
	# Nothing may slip away from under a hand about to press it.
	if _at != Vector2.INF and _panel.get_global_rect().grow(40.0).has_point(get_global_mouse_position()):
		return
	var knob := space.rig.to_screen(space.lanes.knob(link))
	var worlds: Array[Rect2] = []
	for view in space.worlds:
		if view.visible:
			var reach := view.def.radius * view.scale.x * space.rig.current_zoom() + 14.0
			worlds.append(Rect2(view.center_on_screen() - Vector2.ONE * reach, Vector2.ONE * reach * 2.0))
	var bounds := Rect2(Vector2(110, 100), size - Vector2(260, 210))
	var spot := Placement.beside(Rect2(knob - Vector2.ONE * 24.0, Vector2.ONE * 48.0), _panel.size, worlds, bounds, 20.0)
	# Planets drift slowly: hop to a better side only when it is worth it.
	_at = spot if _at == Vector2.INF else _at.lerp(spot, 0.12)
	_panel.position = _at.round()


func _refresh_cost(sim: Sim) -> void:
	var idle := sim.fleet.idle_ships()
	var cost := sim.fleet.next_ship_cost()
	var key := "idle%d" % idle if idle > 0 else str(cost)
	if key != _cost_key:
		_cost_key = key
		_empty(_cost)
		if idle > 0:
			_cost.add_child(UiTheme.icon(Art.tex("ui/ship"), 26, Art.TEAL))
			_cost.add_child(UiTheme.label("%s ×%d" % [tr("IDLE_SHIPS"), idle], 22, Art.TEAL))
		else:
			_cost.add_child(CostRow.make(cost, sim, 28.0))
	elif idle == 0 and _cost.get_child_count() > 0 and _cost.get_child(0) is CostRow:
		(_cost.get_child(0) as CostRow).refresh(sim)


func _refresh_cargo(sim: Sim) -> void:
	var lane := sim.fleet.links[link]
	var ways := [sim.fleet.items_between(lane.a, lane.b), sim.fleet.items_between(lane.b, lane.a)]
	var key := str(ways)
	if key == _cargo_key:
		return
	_cargo_key = key
	for i in 2:
		_empty(_cargo[i])
		_cargo[i].visible = not ways[i].is_empty()
		if i == 1:
			_cargo[i].add_child(_arrow(true))
		for item: int in ways[i].slice(0, 8):
			_cargo[i].add_child(UiTheme.icon(Art.item(item), 30))
		if i == 0:
			_cargo[i].add_child(_arrow(false))


func _arrow(back: bool) -> TextureRect:
	var arrow := UiTheme.icon(Art.tex("ui/play"), 20, Art.GOLD)
	arrow.flip_h = back
	return arrow


func _empty(row: HBoxContainer) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()


func _draw_load() -> void:
	if link < 0:
		return
	var full := clampf(session.sim.fleet.links[link].fill, 0.0, 1.0)
	var color := Art.TEAL if full > 0.6 else Art.GOLD if full > 0.3 else Art.MUTED
	_name_of(_load, "LANE_LOAD")
	_load.draw_line(Vector2(96, 14), Vector2(226, 14), Art.INK, 13, true)
	_load.draw_line(Vector2(96, 14), Vector2(96 + maxf(1.0, 130.0 * full), 14), color, 9, true)
	_load.draw_string(UiTheme.numbers, Vector2(242, 21), "%d%%" % roundi(full * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, color)


func _draw_waiting() -> void:
	if link < 0:
		return
	var backlog := session.sim.fleet.links[link].backlog
	_name_of(_waiting, "LANE_WAITING")
	for i in 5:
		var filled := backlog > i + 0.5
		_waiting.draw_texture_rect(Art.tex("ui/crate"), Rect2(94 + i * 29, 2, 24, 24), false, Art.CORAL if filled else Color(Art.MUTED, 0.28))
	if backlog > 5.5:
		_waiting.draw_string(UiTheme.numbers, Vector2(242, 21), "×%d" % roundi(backlog), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Art.CORAL)


func _name_of(gauge: Control, words: String) -> void:
	gauge.draw_string(UiTheme.numbers, Vector2(4, 21), tr(words), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Art.MUTED)
