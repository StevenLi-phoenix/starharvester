class_name Hud
extends Control
## Everything around the edges. The middle always belongs to the planets.

signal chart_requested
signal doctrine_requested
signal settings_requested
signal guide_to_goal

var session: GameSession
var space: SpaceView
var stock: StockStrip

var colony_card: ColonyCard

var _worlds: VBoxContainer
var _world_buttons: Array[PlanetButton] = []
var _research: Medallion
var _packs: HBoxContainer
var _pack_key: String = ""
var _goal: Medallion
var _doctrine: Medallion
var _queue: HBoxContainer
var _queue_key: String = ""
var _surge: Medallion
var _pause: Medallion
var _system: Medallion
var _dyson: Medallion
var _plate: Control


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	theme = UiTheme.shared()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	stock = StockStrip.new()
	add_child(stock)
	stock.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stock.offset_left = 130
	stock.offset_right = -150
	stock.offset_top = 22
	stock.offset_bottom = 80
	stock.setup(session)

	_worlds = VBoxContainer.new()
	_worlds.add_theme_constant_override("separation", 14)
	_worlds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_worlds)

	_research = Medallion.make(null, 104.0, func() -> void: chart_requested.emit())
	_research.icon_scale = 0.56
	_research.key_hint = "R"
	add_child(_research)
	_packs = HBoxContainer.new()
	_packs.alignment = BoxContainer.ALIGNMENT_CENTER
	_packs.add_theme_constant_override("separation", 4)
	_packs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_packs)
	_goal = Medallion.make(null, 92.0, _on_goal)
	_goal.key_hint = "?"
	add_child(_goal)
	_doctrine = Medallion.make(Art.tex("ui/star"), 80.0, func() -> void: doctrine_requested.emit())
	_doctrine.tint = Art.GOLD_LIGHT
	_doctrine.calling = true
	add_child(_doctrine)

	_queue = HBoxContainer.new()
	_queue.add_theme_constant_override("separation", 12)
	_queue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_queue)

	_surge = Medallion.make(Art.tex("ui/bolt"), 88.0, _on_surge)
	_surge.tint = Art.SURGE
	_surge.key_hint = "F"
	_surge.progress_color = Art.SURGE
	add_child(_surge)
	_dyson = Medallion.make(Art.tex("ui/sphere"), 80.0, func() -> void: space.show_system(); space.rig.system_zoom = 0.9)
	_dyson.tint = Art.GOLD_LIGHT
	add_child(_dyson)

	_pause = Medallion.make(Art.tex("ui/pause"), 60.0, toggle_pause)
	_pause.key_hint = "␣"
	add_child(_pause)
	_system = Medallion.make(Art.tex("ui/emblem"), 60.0, func() -> void: space.show_system())
	_system.icon_scale = 0.84
	add_child(_system)
	var gear := Medallion.make(Art.tex("ui/gear"), 60.0, func() -> void: settings_requested.emit())
	gear.name = "Gear"
	add_child(gear)

	_plate = NamePlate.new()
	(_plate as NamePlate).setup(session, space)
	add_child(_plate)
	session.sim_changed.connect(_rebuild)


func _rebuild(sim: Sim) -> void:
	for button in _world_buttons:
		button.queue_free()
	_world_buttons.clear()
	for def in sim.db.worlds:
		var button := PlanetButton.create(session, def.index, 66.0)
		button.pressed.connect(func() -> void: space.rig.focus_on(def.index))
		button.key_hint = str(def.index + 1)
		_worlds.add_child(button)
		_world_buttons.append(button)
	_pack_key = ""
	_queue_key = "?"


func goal_center() -> Vector2:
	return _goal.global_position + _goal.size * 0.5


func celebrate_goal() -> void:
	_goal.celebrate()


## The blueprint tray is full: shake it so the player sees why nothing happened.
func refuse_queue() -> void:
	for child in _queue.get_children():
		(child as Medallion).refuse()


func toggle_pause() -> void:
	session.paused = not session.paused
	Sfx.play("open" if session.paused else "place")


func _on_surge() -> void:
	if session.sim.surge.charges <= 0:
		_surge.refuse()
		return
	if space.rig.focus >= 0 and session.sim.worlds[space.rig.focus].colonized:
		if not session.sim.use_surge(space.rig.focus):
			_surge.refuse()
	else:
		space.aiming_surge = not space.aiming_surge
		Sfx.play("open")


func _on_goal() -> void:
	guide_to_goal.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if session.sim == null or session.held or not event.is_pressed() or event.is_echo():
		return
	var key := (event as InputEventKey).keycode
	if key >= KEY_1 and key <= KEY_9:
		var index := key - KEY_1
		if index < _world_buttons.size() and _world_buttons[index].visible:
			space.rig.focus_on(index)
		return
	match key:
		KEY_SPACE:
			toggle_pause()
		KEY_R, KEY_TAB:
			chart_requested.emit()
		KEY_F:
			if _surge.visible:
				_on_surge()
		KEY_QUOTELEFT, KEY_0, KEY_M:
			space.show_system()


func _process(_delta: float) -> void:
	if session == null or session.sim == null:
		return
	var sim := session.sim
	var view := size
	_layout(view)
	for button in _world_buttons:
		var world := sim.worlds[button.world]
		button.visible = world.colonized or sim.is_world_unlocked(world.def.id)
		button.rim = Art.GOLD_LIGHT if space.rig.focus == button.world else Art.GOLD if world.colonized else Art.MUTED
		button.calling = not world.colonized and sim.can_colonize(button.world)
		button.badge = "!" if world.colonized and _troubled(world) else ""
		button.mark = Art.tex("ui/bolt") if world.surge_until > sim.tick else null
		button.mark_tint = Art.SURGE
	_worlds.visible = sim.colony_count() > 1 or _any_unlocked(sim)
	_update_research(sim)
	_update_goal(sim)
	_update_queue(sim)
	_doctrine.visible = not sim.open_doctrine_tiers().is_empty()
	_surge.visible = sim.surge.capacity() > 0
	_surge.badge = str(sim.surge.charges) if sim.surge.charges > 0 else ""
	_surge.badge_color = Art.SURGE
	_surge.dimmed = sim.surge.charges == 0
	_surge.progress = sim.surge.charge_progress if sim.surge.charges < sim.surge.capacity() else 1.0
	_surge.calling = space.aiming_surge
	_dyson.visible = sim.is_building_unlocked("launcher") or sim.dyson.panels > 0
	_dyson.progress = sim.dyson.progress()
	_dyson.badge = str(sim.dyson.panels) if sim.dyson.panels > 0 else ""
	_dyson.badge_color = Art.GOLD
	_pause.icon = Art.tex("ui/play") if session.paused else Art.tex("ui/pause")
	_pause.calling = session.paused
	_system.visible = space.rig.focus >= 0 and _worlds.visible
	_research.visible = sim.research.is_running() or sim.research.completed.size() > 0 or _has_lab(sim)


func _layout(view: Vector2) -> void:
	# Containers grow by themselves but never shrink again.
	for box: Control in [_worlds, _packs, _queue]:
		if box.size != box.get_combined_minimum_size():
			box.reset_size()
	_worlds.position = Vector2(26, (view.y - _worlds.size.y) * 0.5)
	_research.position = Vector2(view.x - 134, 26)
	_packs.position = Vector2(minf(view.x - 82 - _packs.size.x * 0.5, view.x - _packs.size.x - 14), 138)
	_goal.position = Vector2(view.x - 128, 192)
	_doctrine.position = Vector2(view.x - 122, 312)
	_queue.position = Vector2(26, view.y - 106)
	_surge.position = Vector2(view.x * 0.5 - 44 + (260 if space.rig.focus >= 0 else 0), view.y - 116)
	_dyson.position = Vector2(view.x - 122, view.y - 186)
	(get_node("Gear") as Control).position = Vector2(view.x - 86, view.y - 86)
	_pause.position = Vector2(view.x - 158, view.y - 86)
	_system.position = Vector2(view.x - 230, view.y - 86)


func _any_unlocked(sim: Sim) -> bool:
	for def in sim.db.worlds:
		if not def.at_start and sim.is_world_unlocked(def.id):
			return true
	return false


func _has_lab(sim: Sim) -> bool:
	for world in sim.worlds:
		if world.colonized and world.count("lab") > 0:
			return true
	return false


## A world needs a look when power is short or much of it stands still.
func _troubled(world: WorldState) -> bool:
	var sim := session.sim
	if sim.economy.power_demand[world.index] > sim.economy.power_supply[world.index] * 1.03:
		return true
	var starving := 0
	var machines := 0
	for slot in world.slots:
		if slot.machine >= 0 and slot.machine < session.limits.size():
			machines += 1
			if session.limits[slot.machine] == 1 and session.utilization[slot.machine] < 0.25:
				starving += 1
	return machines > 0 and starving * 2 > machines


func _update_research(sim: Sim) -> void:
	var tech := sim.research.current()
	if tech != null:
		var icons: Array = Art.TECH_ICONS.get(tech.id, ["ui/chart"])
		_apply_tech_icon(_research, icons)
		_research.progress = sim.research.progress()
		_research.calling = false
	else:
		_research.icon = Art.tex("ui/chart")
		_research.tint = Art.GOLD_LIGHT
		_research.mark = null
		_research.progress = 0.0
		_research.calling = true
	var key := tech.id if tech != null else ""
	if key != _pack_key:
		_pack_key = key
		for child in _packs.get_children():
			child.queue_free()
		if tech != null:
			for item in tech.pack_items:
				var icon := UiTheme.icon(Art.item(item), 30)
				icon.set_meta("item", item)
				_packs.add_child(icon)
	var missing := _missing_packs(sim)
	for icon in _packs.get_children():
		if icon.has_meta("item"):
			var short: bool = missing.has(icon.get_meta("item"))
			(icon as TextureRect).modulate = Color(1, 1, 1, 0.35 + 0.35 * sin(Time.get_ticks_msec() * 0.008)) if short else Color.WHITE


## Packs that labs are waiting for right now.
func _missing_packs(sim: Sim) -> Dictionary:
	var missing := {}
	for m in sim.economy.machine_slots.size():
		if m < session.limits.size() and sim.economy.machine_slots[m].building == "lab" and session.limits[m] == 1:
			missing[session.limit_cells[m] % sim.economy.item_count] = true
	return missing


static func _apply_tech_icon(button: Medallion, icons: Array) -> void:
	var main: String = icons[0]
	button.tint = Art.GOLD_LIGHT if main.begins_with("ui/") else Color.WHITE
	if main.begins_with("world:"):
		main = "ui/comet"
		button.tint = Art.GOLD_LIGHT
		button.icon = Art.tex("ships/pod")
		button.tint = Color.WHITE
	else:
		button.icon = Art.tex(main)
	button.mark = Art.tex(icons[1]) if icons.size() > 1 else null


func _update_goal(sim: Sim) -> void:
	var goal := sim.goals.active()
	_goal.visible = goal != null
	if goal == null:
		return
	var condition := goal.condition
	var progress := sim.goals.progress(condition)
	_goal.mark = null
	_goal.tint = Color.WHITE
	_goal.icon_scale = 0.66
	match condition["type"]:
		"building":
			_goal.icon = Art.building(condition["building"])
			_goal.icon_scale = 0.78
		"mine":
			_goal.icon = Art.item(sim.db.item(condition["item"]).index)
			_goal.mark = Art.tex("ui/drill")
		"recipe":
			_goal.icon = Art.item(sim.db.recipe(condition["recipe"]).main_output())
		"level":
			_goal.icon = Art.tex("ui/upgrade")
			_goal.tint = Art.GOLD_LIGHT
		"pipes":
			_goal.icon = Art.tex("ui/pipe")
			_goal.tint = Art.GOLD_LIGHT
		"tech":
			_apply_tech_icon(_goal, Art.TECH_ICONS.get(condition["tech"], ["ui/chart"]))
			_goal.mark = Art.tex("ui/chart")
		"colony", "colonies":
			_goal.icon = Art.tex("ships/pod")
		"lanes":
			_goal.icon = Art.tex("ui/ship")
			_goal.tint = Art.GOLD_LIGHT
		"ships":
			_goal.icon = Art.tex("ships/shuttle")
		"doctrine":
			_goal.icon = Art.tex("ui/star")
			_goal.tint = Art.GOLD_LIGHT
		"dyson":
			_goal.icon = Art.tex("ui/sphere")
			_goal.tint = Art.GOLD_LIGHT
	_goal.progress = progress.x / progress.y
	_goal.progress_color = Art.TEAL
	_goal.badge = "%d/%d" % [progress.x, progress.y] if progress.y > 1.0 else ""
	_goal.badge_color = Art.TEAL


func _update_queue(sim: Sim) -> void:
	var key := ""
	for entry in sim.queue.entries:
		key += "%d," % entry.id
	if key != _queue_key:
		_queue_key = key
		for child in _queue.get_children():
			child.queue_free()
		for entry in sim.queue.entries:
			var icon: Texture2D
			match entry.kind:
				Blueprint.Kind.COLONY:
					icon = Art.tex("ships/pod")
				Blueprint.Kind.SHIP:
					icon = Art.tex("ships/shuttle")
				_:
					icon = Art.building(entry.building)
			var button := Medallion.make(icon, 76.0)
			button.icon_scale = 0.72
			button.set_meta("entry", entry)
			if entry.kind == Blueprint.Kind.UPGRADE:
				button.mark = Art.tex("ui/upgrade")
			button.pressed.connect(func() -> void:
				if entry.world >= 0:
					space.rig.focus_on(entry.world))
			_queue.add_child(button)
	for button in _queue.get_children():
		if button.has_meta("entry"):
			(button as Medallion).progress = (button.get_meta("entry") as Blueprint).progress()
