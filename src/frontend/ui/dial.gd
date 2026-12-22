class_name Dial
extends Control
## The menu lives on the face of the planet itself: choose a slot on the rim and
## its options appear in the middle, always upright and always the same distance
## from the cursor.

signal closed

enum Page { NONE, BUILD, RECIPE, INSPECT }

## Radius of the home world's face; layouts are drawn for it and scaled.
const FACE := 253.0
const LAUNCH_ROOM := 96.0
const SMALLEST := 60.0

var session: GameSession
var space: SpaceView
var page: Page = Page.NONE
var world: int = -1
var slot: int = -1

var _building: String = ""
var _open: float = 0.0
var _buttons: Array[Medallion] = []
var _center: Control
var _hint: Control
var _costs: Array[CostRow] = []
var _refreshers: Array[Callable] = []
var _signature: String = ""
## Outer edge of a fan of buttons too wide for a small face.
var _reach: float = 0.0
var _upgrade: Medallion


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center = Control.new()
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)
	space.slot_clicked.connect(open)
	space.emptiness_clicked.connect(close)
	space.rig.focus_changed.connect(func(_w: int) -> void: close())
	session.sim_changed.connect(func(_s: Sim) -> void: close())


func is_open() -> bool:
	return page != Page.NONE


func open(p_world: int, p_slot: int) -> void:
	var state := session.sim.slot_at(p_world, p_slot)
	if is_open() and world == p_world and slot == p_slot:
		close()
		return
	world = p_world
	slot = p_slot
	_building = ""
	_open = 0.0
	Sfx.play("open")
	if state.is_empty() and session.sim.queue.at_slot(world, slot) == null:
		_show(Page.BUILD)
	else:
		_show(Page.INSPECT)


## Where to go on when the slot has changed under the open menu. A blueprint can
## be given up in the tray, and then there is nothing left to inspect.
func _page_left() -> Page:
	if session.sim.slot_at(world, slot).is_empty() and session.sim.queue.at_slot(world, slot) == null:
		return Page.RECIPE if page == Page.RECIPE and _building != "" else Page.BUILD
	return Page.INSPECT if page == Page.BUILD else page


func close() -> void:
	if page == Page.NONE:
		return
	if world >= 0 and world < space.worlds.size():
		space.worlds[world].preview_slot = -1
		space.worlds[world].preview_building = ""
		space.worlds[world].selected_slot = -1
	page = Page.NONE
	_clear()
	closed.emit()


## A button under a pressed finger stays when only the figures change.
func _clear(keep_held: bool = false) -> void:
	for child in _center.get_children():
		if not (keep_held and child == _upgrade and _upgrade.is_held()):
			child.queue_free()
	_buttons.clear()
	_costs.clear()
	_refreshers.clear()
	_hint = null
	_reach = 0.0


func _show(p_page: Page) -> void:
	_clear(page == Page.INSPECT and p_page == Page.INSPECT)
	page = p_page
	var view := space.worlds[world]
	view.selected_slot = slot
	view.preview_slot = -1
	view.preview_building = ""
	_reach = _face() if _face() > face_radius() * 1.02 else 0.0
	_hint = Control.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.add_child(_hint)
	match page:
		Page.BUILD:
			_build_page()
		Page.RECIPE:
			_recipe_page()
		Page.INSPECT:
			_inspect_page()
	_signature = _state_signature()


## Rebuild the page when what it describes has changed underneath it.
func _state_signature() -> String:
	var sim := session.sim
	var state := sim.slot_at(world, slot)
	var pending := sim.queue.at_slot(world, slot)
	return "%s|%d|%s|%d|%d|%s" % [state.building, state.level, state.recipe, pending.id if pending != null else -1, sim.level_cap(), str(state.pipes)]


func face_radius() -> float:
	return space.worlds[world].def.radius * space.rig.target_zoom()


## Small worlds have small faces: everything shrinks a little to fit, and the
## dial grows past the rim before the words get too small to read.
func _fit() -> float:
	return clampf(face_radius() / FACE, 0.88, 1.10)


func _face() -> float:
	return maxf(face_radius(), FACE * _fit())


func _font(size_at_home: int) -> int:
	return maxi(18, roundi(size_at_home * _fit()))


# --- pages --------------------------------------------------------------------

func _place(button: Medallion, angle: float, distance: float) -> void:
	button.set_meta("angle", angle)
	button.set_meta("distance", distance)
	if button.get_parent() == null:
		_center.add_child(button)
	_buttons.append(button)


## Everything keeps its place on the ring for the whole game, so hands can learn
## it; what is not known yet leaves a gap.
func _ring(buttons: Array[Medallion], places: Array[int], count: int) -> void:
	var step := TAU / count
	var distance := maxf(_face() * 0.69, (SMALLEST + 8.0) * 0.5 / sin(step * 0.5))
	# As large as the fan allows.
	var diameter := clampf(2.0 * distance * sin(step * 0.5) - 12.0, SMALLEST, LAUNCH_ROOM * _fit())
	_reach = maxf(_reach, distance + diameter * 0.5 + 14.0)
	for i in buttons.size():
		_place(buttons[i], -PI * 0.5 + step * places[i], distance)
		# Only a control inside the tree forgets the size it was made with.
		buttons[i].custom_minimum_size = Vector2.ONE * diameter
		buttons[i].size = Vector2.ONE * diameter


func _build_page() -> void:
	var sim := session.sim
	var options := sim.buildable(world, slot)
	var buttons: Array[Medallion] = []
	for def in options:
		var button := Medallion.make(Art.building(def.id), LAUNCH_ROOM)
		button.icon_scale = 0.78
		var cost := sim.build_cost(def.id)
		button.pressed.connect(_pick_building.bind(def.id))
		button.hovered.connect(func(inside: bool) -> void:
			_preview(def.id if inside else "")
			_describe(tr("BUILDING_" + def.id) if inside else "", cost if inside else {}, []))
		_refreshers.append(func() -> void: button.price = _coverage(cost))
		buttons.append(button)
	var ring: Array[String] = []
	for def in sim.db.buildings:
		if (def.id == "miner") == (sim.slot_at(world, slot).deposit >= 0):
			ring.append(def.id)
	var places: Array[int] = []
	for def in options:
		places.append(ring.find(def.id))
	_ring(buttons, places, maxi(ring.size(), 6))


func _pick_building(id: String) -> void:
	var options := session.sim.recipes_for(id)
	if options.size() > 1:
		_building = id
		_show(Page.RECIPE)
	else:
		_order_build(id, options[0].id if not options.is_empty() else "")


func _recipe_page() -> void:
	var changing := not session.sim.slot_at(world, slot).is_empty()
	var id := session.sim.slot_at(world, slot).building if changing else _building
	var buttons: Array[Medallion] = []
	for recipe in session.sim.recipes_for(id):
		var button := Medallion.make(Art.item(recipe.main_output()), LAUNCH_ROOM)
		button.icon_scale = 0.62
		button.face = Color(Art.INK_PANEL.lerp(Art.item_color(recipe.main_output()), 0.16), 0.97)
		if changing and session.sim.slot_at(world, slot).recipe == recipe.id:
			button.rim = Art.GOLD_LIGHT
			button.dimmed = true
		if _would_pipe(id, recipe.id):
			button.mark = Art.tex("ui/pipe")
		button.pressed.connect(func() -> void:
			if changing:
				if session.sim.set_recipe(world, slot, recipe.id):
					Sfx.play("recipe")
				close()
			else:
				_order_build(id, recipe.id))
		button.hovered.connect(func(inside: bool) -> void:
			_preview(id if inside and not changing else "")
			_describe_recipe(recipe if inside else null))
		buttons.append(button)
	var ring := _recipe_order(id)
	var places: Array[int] = []
	for recipe in session.sim.recipes_for(id):
		places.append(ring.find(recipe.id))
	_ring(buttons, places, maxi(ring.size(), 6))


## All recipes of a building in the order research reveals them.
func _recipe_order(building: String) -> Array[String]:
	var db := session.sim.db
	var ranked := []
	for recipe: RecipeDef in db.recipes_of(building):
		var column := -1.0
		for tech in db.techs:
			for effect: Dictionary in tech.effects:
				if effect["op"] == "unlock" and effect["kind"] == "recipe" and effect["id"] == recipe.id:
					column = tech.chart.y
		ranked.append([column, ranked.size(), recipe.id])
	ranked.sort()
	var order: Array[String] = []
	for entry: Array in ranked:
		order.append(entry[2])
	return order


func _would_pipe(building: String, recipe: String) -> bool:
	var state := space.worlds[world].state
	var probe := SlotState.new()
	probe.building = building
	probe.recipe = recipe
	for n: int in [state.left_of(slot), state.right_of(slot)]:
		if n != slot and not state.slots[n].is_empty() and session.sim.economy.pipe_item(probe, state.slots[n]) >= 0:
			return true
	return false


func _order_build(id: String, recipe: String) -> void:
	var entry := session.sim.build(world, slot, id, recipe)
	if entry != null:
		Sfx.play("place")
		close()
	else:
		for button in _buttons:
			button.refuse()


## Top to bottom: what it is, what it does, what it could become.
func _inspect_page() -> void:
	var sim := session.sim
	var state := sim.slot_at(world, slot)
	var pending := sim.queue.at_slot(world, slot)
	var fit := _fit()
	if pending != null:
		var cancel := Medallion.make(Art.tex("ui/close"), 70.0 * fit, func() -> void:
			sim.cancel_blueprint(pending.id)
			Sfx.play("pick", 0.8)
			close())
		cancel.tint = Art.CORAL
		_seat(cancel, Vector2(0, 172) * fit)
		_describe_pending(pending)
		return
	_describe_machine(state)

	var cost := sim.upgrade_cost(world, slot)
	if _upgrade == null or not is_instance_valid(_upgrade) or not _upgrade.is_held():
		_upgrade = Medallion.make(Art.tex("ui/upgrade"), 96.0 * fit)
		_upgrade.repeats = true
		_upgrade.key_hint = "U"
		_upgrade.pressed.connect(upgrade_now)
		_upgrade.repeated.connect(func() -> void:
			# Holding buys what can be paid for; it never piles up orders.
			var next := session.sim.upgrade_cost(world, slot)
			if not next.is_empty() and session.sim.queue.affordable(next):
				_upgrade.spend_hold()
				upgrade_now())
	var upgrade := _upgrade
	upgrade.tint = Art.GOLD_LIGHT
	upgrade.badge = str(state.level)
	upgrade.badge_color = Art.GOLD
	if cost.is_empty():
		upgrade.enabled = false
		upgrade.price = -1.0
		upgrade.dimmed = true
		upgrade.mark = Art.tex("ui/lock")
		# Not the end: a technology lifts the cap.
		for tech in sim.db.techs:
			if not sim.research.is_done(tech.id) and tech.effects.any(func(effect: Dictionary) -> bool: return effect.get("key", "") == "level_cap"):
				upgrade.caption = tr("TECH_" + tech.id)
				upgrade.caption_icon = Art.tex("ui/chart")
				upgrade.caption_stays = true
				break
	else:
		_refreshers.append(func() -> void: upgrade.price = _coverage(cost))
	_seat(upgrade, Vector2(0, 122) * fit)
	if not cost.is_empty():
		var row := CostRow.make(cost, sim, 29.0 * fit)
		row.set_meta("anchor", Vector2(0, 28.0) * fit)
		_center.add_child(row)
		_costs.append(row)

	if sim.recipes_for(state.building).size() > 1:
		var recipe := Medallion.make(Art.tex("ui/recipe"), 70.0 * fit, func() -> void: _show(Page.RECIPE))
		_seat(recipe, Vector2(-128, 106) * fit)
	var remove := Medallion.make(Art.tex("ui/remove"), 70.0 * fit)
	remove.tint = Art.CORAL
	remove.caption = tr("REMOVE")
	remove.pressed.connect(func() -> void:
		# The first click only asks: a slip should not cost a grown machine.
		if state.level > 1 and not remove.calling:
			remove.calling = true
			remove.caption = tr("REMOVE_SURE")
			remove.caption_stays = true
			remove.caption_color = Art.CORAL
			Sfx.play("hover")
			return
		sim.demolish(world, slot)
		Sfx.play("remove")
		close())
	remove.hovered.connect(func(inside: bool) -> void:
		if not inside:
			remove.calling = false
			remove.caption = tr("REMOVE")
			remove.caption_stays = false
			remove.caption_color = Art.CREAM)
	_seat(remove, Vector2(128, 106) * fit)


func upgrade_now() -> void:
	if session.sim.upgrade(world, slot) != null:
		Sfx.play("upgrade")
	elif _upgrade != null and is_instance_valid(_upgrade):
		_upgrade.refuse()


func _seat(button: Medallion, at: Vector2) -> void:
	_place(button, at.angle(), at.length())


# --- centre read-outs ---------------------------------------------------------

func _preview(building: String) -> void:
	space.worlds[world].preview_slot = slot if building != "" else -1
	space.worlds[world].preview_building = building


func _coverage(cost: Dictionary) -> float:
	var total := 0.0
	for item: int in cost:
		total += clampf(session.sim.economy.home_stock(item) / cost[item], 0.0, 1.0)
	return total / maxf(cost.size(), 1.0)


## Null once the menu is gone: a button may still report the mouse leaving it.
func _reset_hint() -> VBoxContainer:
	if _hint == null:
		return null
	for child in _hint.get_children():
		child.queue_free()
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_child(column)
	column.set_meta("centered", true)
	return column


func _describe(text: String, cost: Dictionary, _extra: Array) -> void:
	var column := _reset_hint()
	if text == "" or column == null:
		return
	var title := UiTheme.title(text, _font(32))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	if not cost.is_empty():
		column.add_child(CostRow.make(cost, session.sim, 29.0 * _fit()))


## inputs -> product, all in icons.
func _describe_recipe(recipe: RecipeDef) -> void:
	var column := _reset_hint()
	if recipe == null or column == null:
		return
	var title := UiTheme.title(tr("ITEM_" + session.sim.db.items[recipe.main_output()].id), _font(32))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(_formula(recipe.input_items, recipe.main_output(), 1.0, false))


func _formula(inputs: Dictionary, output: int, scale_by: float, as_rate: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item: int in inputs:
		row.add_child(UiTheme.icon(Art.item(item), 33.0 * _fit()))
		var amount: float = inputs[item] * scale_by
		row.add_child(UiTheme.label(Art.rate_text(amount) if as_rate else "×%d" % int(amount), _font(24), Color(Art.CREAM, 0.8)))
	if output >= 0:
		if not inputs.is_empty():
			var arrow := UiTheme.icon(Art.tex("ui/play"), 18, Art.GOLD)
			row.add_child(arrow)
		row.add_child(UiTheme.icon(Art.item(output), 44.0 * _fit()))
	return row


func _describe_pending(entry: Blueprint) -> void:
	var column := _reset_hint()
	var title := UiTheme.title(tr("BUILDING_" + entry.building), _font(32))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var ring := Medallion.make(Art.building(entry.building), 104.0 * _fit())
	ring.icon_scale = 0.74
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(ring)
	_refreshers.append(func() -> void: ring.progress = entry.progress())
	for item: int in entry.cost:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		row.add_child(UiTheme.icon(Art.item(item), 30.0 * _fit()))
		var text := UiTheme.label("", _font(24))
		row.add_child(text)
		column.add_child(row)
		_refreshers.append(func() -> void:
			var left := entry.missing(item)
			text.text = "%s / %s" % [Art.short_number(entry.cost[item] - left), Art.short_number(entry.cost[item])]
			text.add_theme_color_override("font_color", Art.CORAL if left > 0.0 else Art.TEAL))


func _describe_machine(state: SlotState) -> void:
	var sim := session.sim
	var column := _reset_hint()
	column.set_meta("top", -212.0 * _fit())
	column.add_theme_constant_override("separation", roundi(3.0 * _fit()))
	var title := UiTheme.title(tr("BUILDING_" + state.building), _font(34))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var product := sim.economy.product_of(state)
	var inputs := sim.economy.inputs_of(state)
	var rate := sim.economy.nominal_rate(world, state)
	if product >= 0 or not inputs.is_empty():
		var out := 1.0
		if state.recipe != "" and product >= 0:
			out = sim.db.recipe(state.recipe).output_items[product]
		column.add_child(_formula(inputs, product, rate, true))
		var made := UiTheme.label("", _font(44), Art.CREAM)
		made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(made)
		var steady := [-1.0]
		_refreshers.append(func() -> void:
			var share := session.utilization[state.machine] if state.machine >= 0 and state.machine < session.utilization.size() else 0.0
			# Goods come by the shipload; show the average of a few seconds.
			if steady[0] >= 0.0 and session.is_running():
				share = lerpf(steady[0], share, 1.0 - exp(-get_process_delta_time() / 3.0))
			steady[0] = share
			made.text = "%s%s" % [Art.rate_text(sim.economy.nominal_rate(world, state) * out * share), tr("PER_MINUTE")]
			made.add_theme_color_override("font_color", Art.CREAM if share > 0.6 else Art.CORAL))
	elif state.building == "solar":
		var supply := sim.db.building("solar").power_supply * state.level * sim.worlds[world].def.solar * sim.mods.mul("solar") * state.boost
		column.add_child(_badge_row([["ui/sun", "×%s" % Art.factor(sim.worlds[world].def.solar)], ["ui/bolt", "+%d" % roundi(supply)]], _font(34)))
	elif state.building == "amplifier":
		column.add_child(_badge_row([["ui/upgrade", "+%d%%" % roundi(sim.economy.amplifier_bonus(state.level) * 100.0)]], _font(38)))
	elif state.building == "depot":
		column.add_child(_badge_row([["ui/crate", Art.short_number(sim.economy.capacity(world))]], _font(38)))
	var notes := []
	if not state.pipes.is_empty():
		notes.append(["ui/pipe", "+%d%%" % roundi(state.pipes.size() * sim.db.balance.adjacency_bonus * sim.mods.mul("adjacency") * 100.0)])
	var draw := sim.db.building(state.building).power_draw * state.level * sim.mods.mul("power.draw")
	if draw > 0.0:
		notes.append(["ui/power", str(roundi(draw))])
	var beam := sim.economy.sphere_bonus(world)
	if beam > 0.005 and state.building != "solar":
		notes.append(["ui/sphere", "+%d%%" % roundi(beam * 100.0)])
	if not notes.is_empty():
		column.add_child(_badge_row(notes, _font(24)))


func _badge_row(entries: Array, size: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for entry: Array in entries:
		row.add_child(UiTheme.icon(Art.tex(entry[0]), size * 1.05, Art.GOLD))
		row.add_child(UiTheme.label(entry[1], size, Art.CREAM))
	return row


# --- layout -------------------------------------------------------------------

func _process(delta: float) -> void:
	if page == Page.NONE or session.sim == null:
		_open = move_toward(_open, 0.0, delta * 8.0)
		queue_redraw()
		return
	if _state_signature() != _signature:
		var before := _open
		if page == Page.BUILD and session.sim.queue.at_slot(world, slot) != null:
			close()
			return
		_show(_page_left())
		_open = before
	_open = move_toward(_open, 1.0, delta * 5.5)
	var eased := 1.0 - pow(1.0 - _open, 3.0)
	_center.position = space.worlds[world].center_on_screen()
	for button in _buttons:
		var direction := Vector2.from_angle(button.get_meta("angle"))
		button.position = direction * float(button.get_meta("distance")) * (0.55 + 0.45 * eased) - button.size * 0.5
		button.modulate.a = eased
	for refresher in _refreshers:
		refresher.call()
	for row in _costs:
		row.refresh(session.sim)
		row.position = row.get_meta("anchor") - Vector2(row.size.x * 0.5, 0)
	if _hint != null:
		for child: Control in _hint.get_children():
			child.position = -child.size * 0.5
			if child.has_meta("top"):
				child.position.y = child.get_meta("top")
			elif page == Page.INSPECT:
				child.position.y -= 34.0 * _fit()
	queue_redraw()


func _draw() -> void:
	if _open <= 0.0 or world < 0 or world >= space.worlds.size():
		return
	var center := space.worlds[world].center_on_screen()
	var eased := 1.0 - pow(1.0 - _open, 3.0)
	var radius := space.worlds[world].def.radius * space.rig.current_zoom()
	if _reach > radius:
		radius = lerpf(radius, _reach, eased)
		draw_circle(center, radius * 0.985, Color(Art.INK, 0.55 * eased), true, -1.0, true)
	draw_circle(center, radius * (0.90 + 0.085 * eased), Color(Art.INK, 0.80 * eased), true, -1.0, true)
	draw_arc(center, radius * 0.965, 0, TAU, 128, Color(Art.GOLD, 0.65 * eased), 2.0, true)
	for i in 60:
		var direction := Vector2.from_angle(TAU * i / 60.0)
		draw_line(center + direction * radius * (0.925 if i % 5 == 0 else 0.942), center + direction * radius * 0.958, Color(Art.GOLD, (0.6 if i % 5 == 0 else 0.3) * eased), 1.6, true)
	if page != Page.NONE:
		# The needle: which slot these options belong to.
		var needle := Vector2.from_angle(space.worlds[world].slot_angle(slot))
		var side := needle.orthogonal()
		draw_colored_polygon(PackedVector2Array([center + needle * radius * 0.995, center + needle * radius * 0.90 + side * 12.0, center + needle * radius * 0.90 - side * 12.0]), Color(Art.GOLD_LIGHT, eased))
