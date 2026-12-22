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
var local: WorldStock

var colony_card: ColonyCard

var _worlds: VBoxContainer
var _world_buttons: Array[PlanetButton] = []
var _research: Medallion
var _packs: HBoxContainer
var _pack_key: String = ""
var _goal: Medallion
var _hold: HoldRow
var _doctrine: Medallion
var _queue: HBoxContainer
var _queue_key: String = ""
var _surge: Medallion
var _align: Medallion
var _pause: Medallion
var _system: Medallion
var _gear: Medallion
var _dyson: Medallion
var _plate: Control
var _dusk: float = 0.0
var _panel_left: float = INF
var _panel_seen: int = -1
var _panel_pace: float = 0.0
var _panel_weight: float = 0.0
var _launch_power: int = 0


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	theme = UiTheme.shared()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	local = WorldStock.new()
	add_child(local)
	local.setup(session)
	stock = StockStrip.new()
	add_child(stock)
	stock.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stock.offset_left = 140
	stock.offset_right = -186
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
	_research.caption_stays = true
	_research.caption_size = 20
	add_child(_research)
	_packs = HBoxContainer.new()
	_packs.alignment = BoxContainer.ALIGNMENT_CENTER
	_packs.add_theme_constant_override("separation", 4)
	_packs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_packs)
	_goal = Medallion.make(null, 92.0, _on_goal)
	_goal.caption_stays = true
	_goal.caption_size = 20
	add_child(_goal)
	_hold = HoldRow.new()
	add_child(_hold)
	_doctrine = Medallion.make(Art.tex("ui/ways"), 80.0, func() -> void: doctrine_requested.emit())
	_doctrine.tint = Art.GOLD_LIGHT
	_doctrine.calling = true
	_doctrine.caption = tr("DOCTRINE")
	_doctrine.caption_stays = true
	add_child(_doctrine)

	_queue = HBoxContainer.new()
	_queue.add_theme_constant_override("separation", 38)
	_queue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_queue)

	_surge = Medallion.make(Art.tex("ui/bolt"), 88.0, _on_surge)
	_surge.tint = Art.SURGE
	_surge.key_hint = "F"
	_surge.caption_side = SIDE_LEFT
	_surge.progress_color = Art.SURGE
	add_child(_surge)
	_align = Medallion.make(Art.tex("ui/align"), 64.0, func() -> void: space.show_system())
	_align.tint = Art.GOLD_LIGHT
	_align.caption_side = SIDE_LEFT
	_align.caption_stays = true
	_align.caption_size = 24
	add_child(_align)
	_dyson = Medallion.make(Art.tex("ui/sphere"), 80.0, func() -> void: space.show_system(); space.rig.system_zoom = 0.48)
	_dyson.tint = Art.GOLD_LIGHT
	_dyson.caption_side = SIDE_LEFT
	_dyson.caption_stays = true
	_dyson.caption_size = 24
	add_child(_dyson)

	_pause = Medallion.make(Art.tex("ui/pause"), 60.0, toggle_pause)
	_pause.key_hint = "Space"
	_pause.caption_side = SIDE_TOP
	add_child(_pause)
	_system = Medallion.make(Art.tex("ui/emblem"), 60.0, func() -> void: space.show_system())
	_system.icon_scale = 0.84
	_system.caption_side = SIDE_TOP
	add_child(_system)
	var gear := Medallion.make(Art.tex("ui/gear"), 60.0, func() -> void: settings_requested.emit())
	gear.name = "Gear"
	gear.caption_side = SIDE_TOP
	add_child(gear)
	_gear = gear

	_plate = NamePlate.new()
	(_plate as NamePlate).setup(session, space)
	add_child(_plate)
	session.sim_changed.connect(_rebuild)
	space.surge_refused.connect(func(_world: int) -> void: _surge.refuse())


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
	_pack_key = "?"
	_queue_key = "?"
	rename()


## Names follow the language.
func rename() -> void:
	for pair: Array in [[_doctrine, "DOCTRINE"], [_surge, "SURGE"], [_system, "SYSTEM"], [_gear, "TITLE_SETTINGS"]]:
		(pair[0] as Medallion).caption = tr(pair[1])
	_queue_key = "?"


func goal_center() -> Vector2:
	return _goal.global_position + _goal.size * 0.5


func surge_center() -> Vector2:
	return _surge.global_position + _surge.size * 0.5


func blueprint_button(id: int) -> Medallion:
	for button in _queue.get_children():
		if button.has_meta("entry") and (button.get_meta("entry") as Blueprint).id == id and not button.is_queued_for_deletion():
			return button
	return _goal


## Where to give up a blueprint: its cross, or its picture while that is hidden.
func cancel_button(id: int) -> Medallion:
	var button := blueprint_button(id)
	if not button.has_meta("cross"):
		return button
	var cross: Medallion = button.get_meta("cross")
	return cross if cross.visible else button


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
	if session.sim.goals.active().condition["type"] == "voyage" and session.sim.launch_seed():
		return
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


func _process(delta: float) -> void:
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
	_update_local()
	_update_research(sim)
	_update_goal(sim)
	_update_queue(sim)
	_doctrine.visible = not sim.open_doctrine_tiers().is_empty()
	_surge.visible = sim.surge.capacity() > 0
	_surge.badge = str(sim.surge.charges) if sim.surge.charges > 0 else ""
	_surge.badge_color = Art.SURGE
	_surge.dimmed = sim.surge.charges == 0
	_surge.progress = sim.surge.charge_progress if sim.surge.charges < sim.surge.capacity() else 1.0
	# Full charges go to waste: ask for a target.
	_surge.caption_stays = space.aiming_surge
	_surge.caption = tr("SURGE_AIM") if space.aiming_surge else tr("SURGE")
	_surge.calling = space.aiming_surge or (sim.surge.capacity() > 0 and sim.surge.charges >= sim.surge.capacity())
	_update_alignment(sim)
	_update_sphere(sim, delta)
	_pause.icon = Art.tex("ui/play") if session.paused else Art.tex("ui/pause")
	_pause.calling = session.paused
	_pause.caption = tr("PAUSED") if session.paused else tr("PAUSE")
	_pause.caption_stays = session.paused
	_pause.caption_color = Art.GOLD_LIGHT if session.paused else Art.CREAM
	_dusk = move_toward(_dusk, 1.0 if session.paused else 0.0, delta * 5.0)
	queue_redraw()
	_system.visible = space.rig.focus >= 0 and _worlds.visible
	_research.visible = sim.research.is_running() or sim.research.completed.size() > 0 or _has_lab(sim)


## Orbits are clockwork: count down to the next alignment, so that a surge can wait for it.
func _update_alignment(sim: Sim) -> void:
	var left := sim.events.next_alignment()
	var now := not sim.events.aligned_worlds.is_empty()
	_align.visible = left >= 0.0
	if not _align.visible:
		return
	_align.calling = now
	_align.progress = 1.0 - left / SkyEvents.FORECAST
	_align.caption = "×" + Art.factor(sim.db.balance.syzygy_power + sim.mods.add("syzygy.power")) if now else Art.clock_text(left)
	if _align._is_hover:
		_align.caption = "%s  %s" % [tr("ALIGN"), _align.caption]
	_align.caption_color = Art.GOLD_LIGHT if now or left < 15.0 else Art.CREAM


## How long the open panel will take, and what the launchers are short of.
func _update_sphere(sim: Sim, delta: float) -> void:
	_dyson.visible = sim.is_building_unlocked("launcher") or sim.dyson.panels > 0
	var layers := sim.dyson.panels + sim.dyson.rings
	_dyson.progress = sim.dyson.parts_done() / sim.dyson.parts_needed() if sim.dyson.is_complete() else sim.dyson.progress()
	_dyson.badge = ("+%d" % sim.dyson.rings if sim.dyson.rings > 0 else "") if sim.dyson.is_complete() else str(layers) if layers > 0 else ""
	_dyson.badge_color = Art.GOLD
	# Launchers fire in bursts, as their goods arrive: judge by the last while.
	var pace := sim.economy.made[sim.economy.dyson_cell]
	var power := 0
	for slot in sim.economy.machine_slots:
		if slot.building == "launcher":
			power += slot.level
	if _panel_seen < 0 or power != _launch_power:
		# More launchers, a new pace: what was measured before counts for little.
		var keep := 0.0 if _panel_seen < 0 else 0.1
		_launch_power = power
		_panel_weight *= keep
		_panel_pace *= keep
	if session.is_running() and (pace > 0.0 or _panel_weight > 0.0):
		var share := 1.0 - exp(-delta / 20.0)
		_panel_pace = lerpf(_panel_pace, pace, share)
		_panel_weight = lerpf(_panel_weight, 1.0, share)
	# Shortly after the first sail the average is young: weigh it accordingly.
	var left := (sim.dyson.parts_needed() - sim.dyson.parts_done()) / maxf(_panel_pace / maxf(_panel_weight, 0.0001), 0.0001)
	_panel_left = left if left < 3600.0 else INF
	_panel_seen = layers
	_dyson.caption = Art.about_text(_panel_left)
	if _dyson._is_hover:
		_dyson.caption = "%s  %s" % [tr("GOAL_dyson"), _dyson.caption]
	var short := _launchers_lack(sim)
	_dyson.caption_icon = Art.item(short) if short >= 0 else null
	_dyson.caption_color = Art.CORAL if _panel_left == INF else Art.CREAM


## The item launchers wait for, or -1 while they fire away.
func _launchers_lack(sim: Sim) -> int:
	for m in sim.economy.machine_slots.size():
		if m < session.limits.size() and sim.economy.machine_slots[m].building == "launcher" and session.limits[m] == 1 and session.utilization[m] < 0.85:
			return session.limit_cells[m] % sim.economy.item_count
	return -1


## While paused the sky falls into dusk and a hairline frames the still picture.
func _draw() -> void:
	if _dusk <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.027, 0.075, 0.42 * _dusk))
	var frame := Rect2(Vector2.ZERO, size).grow(-10.0)
	draw_rect(frame, Color(Art.GOLD, 0.55 * _dusk), false, 2.0)


## The stock of the world being looked at or pointed at. The strip on top is the
## home stockpile, which pays for everything; elsewhere only this list tells.
func _update_local() -> void:
	var shown := space.rig.focus if space.rig.focus != Sim.HOME else -1
	for button in _world_buttons:
		if button.visible and button._is_hover and button.world != Sim.HOME:
			shown = button.world
	local.world = shown if shown >= 0 and session.sim.worlds[shown].colonized and _worlds.visible else -1
	for button in _world_buttons:
		button.caption_side = SIDE_RIGHT
		button.caption = "" if button.world == local.world or local.world >= 0 else tr("WORLD_" + session.sim.db.worlds[button.world].id)
		button.key_hint = str(button.world + 1) if local.world < 0 else ""
		if button.world == local.world:
			local.anchor = button.global_position + Vector2(button.size.x + 14.0, button.size.y * 0.5)


func _layout(view: Vector2) -> void:
	# Containers grow by themselves but never shrink again.
	for box: Control in [_worlds, _packs, _queue]:
		if box.size != box.get_combined_minimum_size():
			box.reset_size()
	_worlds.position = Vector2(26, (view.y - _worlds.size.y) * 0.5)
	_research.position = Vector2(view.x - 134, 26)
	_packs.position = Vector2(minf(view.x - 82 - _packs.size.x * 0.5, view.x - _packs.size.x - 14), 164)
	_goal.position = Vector2(view.x - 128, 220)
	_hold.position = Vector2(view.x - 82 - _hold.size.x * 0.5, 354)
	_doctrine.position = Vector2(view.x - 122, 450 if _hold.visible else 362)
	_queue.position = Vector2(34, view.y - 128)
	_align.position = Vector2(view.x - 114, view.y - 420)
	_surge.position = Vector2(view.x - 126, view.y - 326)
	_dyson.position = Vector2(view.x - 122, view.y - 212)
	(get_node("Gear") as Control).position = Vector2(view.x - 92, view.y - 98)
	_pause.position = Vector2(view.x - 170, view.y - 98)
	_system.position = Vector2(view.x - 248, view.y - 98)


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
	return machines > 0 and starving * 3 > machines * 2


func _update_research(sim: Sim) -> void:
	var tech := sim.research.current()
	if tech != null:
		var icons: Array = Art.TECH_ICONS.get(tech.id, ["ui/chart"])
		_apply_tech_icon(_research, icons)
		_research.progress = sim.research.progress()
		_research.caption = tr("TECH_" + tech.id)
		_research.calling = false
	else:
		var left := sim.db.techs.any(func(other: TechDef) -> bool: return not other.endless and sim.research.is_available(other.id))
		_research.world_face = -1
		_research.numeral = ""
		_research.icon = Art.tex("ui/chart")
		_research.tint = Art.GOLD_LIGHT
		_research.mark = null
		_research.progress = 0.0 if left else 1.0
		_research.caption = tr("RESEARCH")
		_research.calling = left
	var key := tech.id if tech != null else ""
	if key != _pack_key:
		_pack_key = key
		for child in _packs.get_children():
			child.queue_free()
		if tech != null:
			for item in tech.pack_items:
				var icon := UiTheme.icon(Art.item(item), 30)
				icon.set_meta("item", item)
				icon.draw.connect(_draw_shortage.bind(icon))
				_packs.add_child(icon)
	var missing := _missing_packs(sim)
	for icon in _packs.get_children():
		if icon.has_meta("item"):
			var short: bool = missing.has(icon.get_meta("item"))
			if short or icon.get_meta("short", false):
				icon.queue_redraw()
			icon.set_meta("short", short)


## The pack all research waits for wears the colour of every other shortage.
func _draw_shortage(icon: Control) -> void:
	if icon.get_meta("short", false):
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		icon.draw_arc(icon.size * 0.5, 15.0 + 1.5 * beat, 0, TAU, 40, Color(Art.CORAL, 0.65 + 0.35 * beat), 2.6, true)


## Packs that labs are waiting for right now.
func _missing_packs(sim: Sim) -> Dictionary:
	var missing := {}
	for m in sim.economy.machine_slots.size():
		if m < session.limits.size() and sim.economy.machine_slots[m].building == "lab" and session.limits[m] == 1:
			missing[session.limit_cells[m] % sim.economy.item_count] = true
	return missing


static func _apply_tech_icon(button: Medallion, icons: Array) -> void:
	var main: String = icons[0]
	var second: String = icons[1] if icons.size() > 1 else ""
	button.tint = Art.GOLD_LIGHT if main.begins_with("ui/") else Color.WHITE
	if main.begins_with("world:"):
		button.world_face = GameDB.shared().world(main.trim_prefix("world:")).index
	else:
		button.world_face = -1
		button.icon = Art.tex(main)
	button.numeral = second.trim_prefix("#") if second.begins_with("#") else ""
	button.mark = Art.tex(second) if second != "" and not second.begins_with("#") else null


func _update_goal(sim: Sim) -> void:
	var goal := sim.goals.active()
	_goal.visible = goal != null
	_hold.session = session
	_hold.visible = goal != null and goal.condition["type"] == "voyage"
	if goal == null:
		return
	var condition := goal.condition
	var progress := sim.goals.progress(condition)
	_goal.mark = null
	_goal.mark_tint = Art.GOLD_LIGHT
	_goal.numeral = ""
	if condition["type"] not in ["tech", "colony"]:
		_goal.world_face = -1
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
			_goal.numeral = ""
			_goal.mark = Art.tex("ui/chart")
		"colony":
			_goal.world_face = sim.db.world(condition["world"]).index
			_goal.mark = Art.tex("ships/pod")
			_goal.mark_tint = Color.WHITE
		"colonies":
			_goal.icon = Art.tex("ships/pod")
		"lanes":
			_goal.icon = Art.tex("ui/ship")
			_goal.tint = Art.GOLD_LIGHT
		"ships":
			_goal.icon = Art.tex("ships/shuttle")
		"doctrine":
			_goal.icon = Art.tex("ui/ways")
			_goal.tint = Art.GOLD_LIGHT
		"dyson":
			_goal.icon = Art.tex("ui/panel")
			_goal.tint = Art.GOLD_LIGHT
		"voyage":
			_goal.icon = Art.tex("ships/seed")
			_goal.icon_scale = 0.72
	_goal.caption = goal_name(sim, condition)
	_goal.progress = progress.x / progress.y
	_goal.progress_color = Art.TEAL
	_goal.badge = "%s/%s" % [Art.short_number(floorf(progress.x)), Art.short_number(progress.y)] if progress.y > 1.0 else ""
	if condition["type"] == "voyage" and sim.voyages.launched > 0:
		_goal.badge = str(sim.voyages.launched)
	_goal.badge_color = Art.TEAL
	# A loaded ship asks to be sent.
	var ready: bool = condition["type"] == "voyage" and sim.voyages.is_ready()
	if ready and not _goal.calling:
		Sfx.play("goal")
		_goal.celebrate()
	_goal.calling = ready
	if ready:
		_goal.caption = tr("LAUNCH_SEED")


## As few words as will do: usually just the thing itself.
func goal_name(sim: Sim, condition: Dictionary) -> String:
	var db := sim.db
	match condition["type"]:
		"building":
			return tr("BUILDING_" + condition["building"])
		"mine":
			return tr("ITEM_" + condition["item"])
		"recipe":
			return tr("ITEM_" + db.items[db.recipe(condition["recipe"]).main_output()].id)
		"tech":
			return tr("TECH_" + condition["tech"])
		"colony":
			return tr("WORLD_" + condition["world"])
		"level":
			return tr("GOAL_level") % condition["level"]
	return tr("GOAL_" + condition["type"])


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
			button.caption_stays = true
			button.caption_size = 22
			if entry.kind == Blueprint.Kind.UPGRADE:
				button.mark = Art.tex("ui/upgrade")
			button.pressed.connect(func() -> void:
				if entry.world >= 0:
					space.rig.focus_on(entry.world))
			_queue.add_child(button)
			# Changed your mind? The cross comes out when the mouse is near.
			var cross := Medallion.make(Art.tex("ui/close"), 34.0, func() -> void:
				session.sim.cancel_blueprint(entry.id)
				Sfx.play("pick", 0.8))
			cross.tint = Art.CORAL
			cross.rim = Art.CORAL
			cross.position = Vector2(54, -12)
			cross.visible = false
			button.add_child(cross)
			button.set_meta("cross", cross)
	for button in _queue.get_children():
		if button.has_meta("entry"):
			var entry: Blueprint = button.get_meta("entry")
			var near: bool = (button as Medallion).get_global_rect().grow(16.0).has_point(get_global_mouse_position())
			(button.get_meta("cross") as Medallion).visible = near and not space.input_locked
			var lacking := Bill.scarcest(entry)
			(button as Medallion).progress = entry.progress()
			(button as Medallion).caption_alarm = Art.short_number(entry.cost[lacking] - entry.missing(lacking)) if lacking >= 0 else ""
			(button as Medallion).caption = " / " + Art.short_number(entry.cost[lacking]) if lacking >= 0 else ""
			(button as Medallion).caption_icon = Art.item(lacking) if lacking >= 0 else null
