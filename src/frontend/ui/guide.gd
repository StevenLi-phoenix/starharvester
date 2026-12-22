class_name Guide
extends Control
## Teaches without words: a pointing hand shows where the current goal can be
## advanced, and only when the player has hesitated for a while.

const PATIENCE := 7.0

var session: GameSession
var space: SpaceView
var dial: Dial
var hud: Hud
var chart: TechChart

var _still: float = 0.0
var _alpha: float = 0.0
var _progress_key: String = ""
var _target: Dictionary = {}
var _shown_at: Vector2 = Vector2.ZERO
var _summoned: float = 0.0


func setup(p_session: GameSession, p_space: SpaceView, p_dial: Dial, p_hud: Hud, p_chart: TechChart) -> void:
	session = p_session
	space = p_space
	dial = p_dial
	hud = p_hud
	chart = p_chart
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.guide_to_goal.connect(func() -> void:
		_summoned = 6.0
		var world := _goal_world()
		if world >= 0 and space.rig.focus != world:
			space.rig.focus_on(world))
	session.sim_changed.connect(func(_s: Sim) -> void: _still = 0.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_still = 0.0 if _summoned <= 0.0 else _still


func _process(delta: float) -> void:
	if session.sim == null or not session.is_running() or chart.visible:
		_alpha = move_toward(_alpha, 0.0, delta * 5.0)
		queue_redraw()
		return
	var goal := session.sim.goals.active()
	var key := "%s%d" % [goal.id if goal != null else "", session.sim.queue.entries.size()]
	if key != _progress_key:
		_progress_key = key
		_still = 0.0
	_still += delta
	_summoned = maxf(0.0, _summoned - delta)
	# Newcomers get help sooner; later the hand stays away unless summoned.
	var patience := 2.5 if session.sim.goals.current < 1 else PATIENCE if session.sim.goals.current < 17 else INF
	_target = _find_target(goal) if goal != null and (_still > patience or _summoned > 0.0) else {}
	_alpha = move_toward(_alpha, 1.0 if not _target.is_empty() else 0.0, delta * 4.0)
	if not _target.is_empty():
		_shown_at = _target["at"] if _alpha < 0.2 else _shown_at.lerp(_target["at"], 1.0 - exp(-delta * 9.0))
	queue_redraw()


func _goal_world() -> int:
	var goal := session.sim.goals.active()
	if goal == null:
		return -1
	match goal.condition["type"]:
		"colony":
			return session.sim.db.world(goal.condition["world"]).index
		"mine":
			var item := session.sim.db.item(goal.condition["item"]).index
			for world in session.sim.worlds:
				if world.colonized:
					for slot in world.slots:
						if slot.deposit == item and slot.is_empty():
							return world.index
		"colonies":
			for world in session.sim.worlds:
				if session.sim.can_colonize(world.index):
					return world.index
		"building", "recipe":
			# Wherever there is still room, home first.
			for world in session.sim.worlds:
				if world.colonized and world.free_slot() >= 0:
					return world.index
			return Sim.HOME
		"pipes", "level":
			return Sim.HOME
	return -1


## With every slot taken, the machine whose product nobody wants makes way.
func _surplus_slot(world: int, building: String, recipe: String) -> int:
	var fallback := -1
	for i in session.sim.worlds[world].slots.size():
		var slot := session.sim.slot_at(world, i)
		if slot.machine < 0 or slot.machine >= session.limits.size() or slot.deposit >= 0 or slot.recipe == recipe:
			continue
		if session.limits[slot.machine] == 2 and session.utilization[slot.machine] < 0.5:
			if slot.building == building:
				return i
			fallback = i
	return fallback


func _find_target(goal: GoalDef) -> Dictionary:
	var sim := session.sim
	if not sim.queue.entries.is_empty() and space.rig.focus == Sim.HOME:
		var vein := _vein_for_blueprints()
		if vein >= 0:
			return _slot_target(space.worlds[Sim.HOME], vein, true)
	if not sim.queue.entries.is_empty() and _summoned <= 0.0:
		return {}
	match goal.condition["type"]:
		"tech":
			return {"at": hud._research.global_position + hud._research.size * 0.5}
		"doctrine":
			return {"at": hud._doctrine.global_position + hud._doctrine.size * 0.5} if hud._doctrine.visible else {}
		"ships", "dyson":
			return {}
	var world := _goal_world()
	if world < 0:
		return {}
	if space.rig.focus != world:
		var button := hud._world_buttons[world]
		if hud._worlds.visible and button.visible:
			return {"at": button.global_position + button.size * 0.5}
		return {"at": space.worlds[world].center_on_screen()}
	if not sim.worlds[world].colonized:
		return {"at": space.worlds[world].center_on_screen() + Vector2(0, 30)}
	return _target_on_world(goal, world)


## A bare home vein that yields what a blueprint is missing, or -1.
func _vein_for_blueprints() -> int:
	var sim := session.sim
	for entry in sim.queue.entries:
		for i in sim.worlds[Sim.HOME].slots.size():
			var slot := sim.slot_at(Sim.HOME, i)
			if slot.deposit >= 0 and slot.is_empty() and entry.missing(slot.deposit) > 0.0 and sim.queue.at_slot(Sim.HOME, i) == null:
				return i
	return -1


func _target_on_world(goal: GoalDef, world: int) -> Dictionary:
	var sim := session.sim
	var view := space.worlds[world]
	var building := ""
	var recipe := ""
	var item := -1
	match goal.condition["type"]:
		"building":
			building = goal.condition["building"]
		"mine":
			building = "miner"
			item = sim.db.item(goal.condition["item"]).index
		"recipe":
			recipe = goal.condition["recipe"]
			building = sim.db.recipe(recipe).building
		"level":
			for i in view.state.slots.size():
				var slot := view.state.slots[i]
				if not slot.is_empty() and slot.level < goal.condition["level"]:
					if dial.is_open() and dial.slot == i and not dial._buttons.is_empty():
						return _button_target(dial._buttons[0])
					return _slot_target(view, i)
			return {}
		"pipes":
			return {}
	if dial.is_open() and dial.world == world:
		return _dial_target(building, recipe)
	# Bare ore first when the player cannot yet pay for a machine.
	var cost := sim.build_cost(building)
	for wanted: int in cost:
		if sim.economy.home_stock(wanted) < cost[wanted]:
			for i in view.state.slots.size():
				var slot := view.state.slots[i]
				if slot.deposit == wanted and slot.is_empty() and sim.queue.at_slot(world, i) == null:
					return _slot_target(view, i, true)
			return {}
	var best := -1
	for i in view.state.slots.size():
		var slot := view.state.slots[i]
		if not slot.is_empty() or sim.queue.at_slot(world, i) != null or (slot.deposit >= 0) != (building == "miner"):
			continue
		if item >= 0 and slot.deposit != item:
			continue
		if best < 0:
			best = i
		if recipe != "" and _fits(view.state, i, building, recipe):
			best = i
			break
	if best < 0 and building != "miner":
		best = _surplus_slot(world, building, recipe)
	return _slot_target(view, best) if best >= 0 else {}


func _fits(state: WorldState, slot: int, building: String, recipe: String) -> bool:
	var probe := SlotState.new()
	probe.building = building
	probe.recipe = recipe
	for n: int in [state.left_of(slot), state.right_of(slot)]:
		if not state.slots[n].is_empty() and session.sim.economy.pipe_item(probe, state.slots[n]) >= 0:
			return true
	return false


func _dial_target(building: String, recipe: String) -> Dictionary:
	if dial.page == Dial.Page.BUILD:
		var options := session.sim.buildable(dial.world, dial.slot)
		for i in options.size():
			if options[i].id == building:
				return _button_target(dial._buttons[i])
	elif dial.page == Dial.Page.RECIPE:
		var options := session.sim.recipes_for(building)
		for i in options.size():
			if options[i].id == recipe and i < dial._buttons.size():
				return _button_target(dial._buttons[i])
	elif dial.page == Dial.Page.INSPECT:
		var state := session.sim.slot_at(dial.world, dial.slot)
		if not state.is_empty() and state.building != "miner" and state.recipe != recipe and not dial._buttons.is_empty():
			# Same kind of machine: change its recipe. Otherwise: clear the slot.
			return _button_target(dial._buttons[1] if state.building == building and dial._buttons.size() > 2 else dial._buttons[-1])
	return {}


func _button_target(button: Medallion) -> Dictionary:
	return {"at": button.global_position + button.size * 0.5}


func _slot_target(view: WorldView, slot: int, tapping: bool = false) -> Dictionary:
	var local := Vector2.from_angle(view.slot_angle(slot)) * (view.def.radius + (13.0 if tapping else 6.0))
	return {"at": space.rig.to_screen(view.position + local), "fast": tapping}


func _draw() -> void:
	if _alpha <= 0.0:
		return
	var time := Time.get_ticks_msec() * 0.001
	var beat := fposmod(time * (2.6 if _target.get("fast", false) else 1.1), 1.0)
	var push := maxf(0.0, sin(beat * PI)) * 12.0
	draw_arc(_shown_at, 20.0 + beat * 34.0, 0, TAU, 48, Color(Art.GOLD_LIGHT, (1.0 - beat) * _alpha), 4.0, true)
	var tip := _shown_at + Vector2(6, 8) + Vector2(12, 14) * (1.0 - push / 12.0)
	var box := Rect2(tip - Vector2(29, 4), Vector2(68, 68))
	draw_texture_rect(Art.tex("ui/hand"), Rect2(box.position + Vector2(2, 4), box.size), false, Color(Art.INK, 0.6 * _alpha))
	draw_texture_rect(Art.tex("ui/hand"), box, false, Color(Art.CREAM, _alpha))
