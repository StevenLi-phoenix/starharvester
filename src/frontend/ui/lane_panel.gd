class_name LanePanel
extends Control
## A small card riding on a lane: how many ships, how full they are, and whether
## goods are piling up at the docks.

var session: GameSession
var space: SpaceView
var link: int = -1

var _panel: PanelContainer
var _count: Label
var _plus: Medallion
var _minus: Medallion
var _cost: HBoxContainer
var _cost_key: String = ""
var _cargo: HBoxContainer
var _cargo_key: String = ""
var _meter: Control


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	theme = UiTheme.shared()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	_minus = Medallion.make(Art.tex("ui/minus"), 52.0, func() -> void:
		if session.sim.remove_ship(link):
			Sfx.play("pick", 0.8)
		else:
			_minus.refuse())
	row.add_child(_minus)
	row.add_child(UiTheme.icon(Art.tex("ships/shuttle"), 62))
	_count = UiTheme.label("0", 38)
	_count.custom_minimum_size.x = 44
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_count)
	_plus = Medallion.make(Art.tex("ui/plus"), 60.0, func() -> void:
		if session.sim.add_ship(link):
			Sfx.play("place")
		else:
			_plus.refuse())
	row.add_child(_plus)
	_cost = HBoxContainer.new()
	_cost.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_cost)
	_meter = Control.new()
	_meter.custom_minimum_size = Vector2(250, 34)
	_meter.draw.connect(_draw_meter)
	column.add_child(_meter)
	_cargo = HBoxContainer.new()
	_cargo.alignment = BoxContainer.ALIGNMENT_CENTER
	_cargo.add_theme_constant_override("separation", 6)
	column.add_child(_cargo)
	_panel.visible = false
	space.lane_clicked.connect(open)
	space.emptiness_clicked.connect(close)
	space.rig.focus_changed.connect(func(_w: int) -> void: close())
	session.sim_changed.connect(func(_s: Sim) -> void: close())


func open(index: int) -> void:
	link = index
	space.lanes.selected = index
	_panel.visible = true
	_cost_key = ""
	_cargo_key = "?"
	Sfx.play("open")


func close() -> void:
	link = -1
	if space.lanes != null:
		space.lanes.selected = -1
	_panel.visible = false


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
	_meter.queue_redraw()
	var at := space.rig.to_screen(space.lanes.middle(link)) + Vector2(-_panel.size.x * 0.5, 26)
	_panel.position = at.clamp(Vector2(110, 110), size - _panel.size - Vector2(150, 40))


func _refresh_cost(sim: Sim) -> void:
	var idle := sim.fleet.idle_ships()
	var cost := sim.fleet.next_ship_cost()
	var key := "idle%d" % idle if idle > 0 else str(cost)
	if key != _cost_key:
		_cost_key = key
		for child in _cost.get_children():
			child.queue_free()
		if idle > 0:
			_cost.add_child(UiTheme.icon(Art.tex("ui/check"), 22, Art.TEAL))
			_cost.add_child(UiTheme.label("×%d" % idle, 22, Art.TEAL))
		else:
			_cost.add_child(CostRow.make(cost, sim, 24.0))
	elif idle == 0 and _cost.get_child_count() > 0 and _cost.get_child(0) is CostRow:
		(_cost.get_child(0) as CostRow).refresh(sim)


func _refresh_cargo(sim: Sim) -> void:
	var lane := sim.fleet.links[link]
	var there := sim.fleet.items_between(lane.a, lane.b)
	var back := sim.fleet.items_between(lane.b, lane.a)
	var key := "%s|%s" % [there, back]
	if key == _cargo_key:
		return
	_cargo_key = key
	for child in _cargo.get_children():
		child.queue_free()
	var used := {}
	for item in there + back:
		if not used.has(item) and used.size() < 9:
			used[item] = true
			_cargo.add_child(UiTheme.icon(Art.item(item), 26))


## Four holds: filled share = how loaded ships are; crates to the right = waiting.
func _draw_meter() -> void:
	if link < 0:
		return
	var lane := session.sim.fleet.links[link]
	var color := Art.TEAL if lane.fill > 0.6 else Art.GOLD if lane.fill > 0.3 else Art.MUTED
	_meter.draw_texture_rect(Art.tex("ui/ship"), Rect2(0, 4, 26, 26), false, color)
	_meter.draw_line(Vector2(40, 17), Vector2(150, 17), Art.INK, 12, true)
	_meter.draw_line(Vector2(40, 17), Vector2(40 + maxf(1.0, 110.0 * lane.fill), 17), color, 8, true)
	for i in 4:
		var waiting := lane.backlog > i + 0.5
		_meter.draw_texture_rect(Art.tex("ui/crate"), Rect2(168 + i * 21, 7, 20, 20), false, Art.CORAL if waiting else Color(Art.MUTED, 0.3))
