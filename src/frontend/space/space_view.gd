class_name SpaceView
extends Node2D
## Everything in the sky, plus turning mouse input into intentions.

## Aimed at a world that is still running on the last surge.
signal surge_refused(world: int)
signal slot_clicked(world: int, slot: int)
signal lane_clicked(link: int)
signal emptiness_clicked
signal ore_tapped(world: int, slot: int, item: int)

const DRAG_START := 9.0
## Holding the button on a vein keeps digging, a little slower than eager clicks.
const DIG_EVERY := 0.24

enum Press { NONE, PAN, LANE, BUILDING }

var session: GameSession
var rig: CameraRig
var backdrop: Backdrop
var sun: SunView
var orbits: OrbitLayer
var belt: BeltLayer
var beam: BeamLayer
var boosts: BoostLayer
var lanes: LaneLayer
var knobs: LaneKnobs
var ships: FleetLayer
var sky: SkyLayer
var worlds: Array[WorldView] = []
## Set by menus that should keep the mouse to themselves.
var input_locked: bool = false
## While true the next click on a world spends a surge.
var aiming_surge: bool = false
var hovered_world: int = -1
var hovered_slot: int = -1

var _press: Press = Press.NONE
var _press_at: Vector2 = Vector2.ZERO
var _press_world: int = -1
var _press_slot: int = -1
var _moved: bool = false
var _holding: bool = false
## Vein under the pressed button, or -1.
var _digging: int = -1
var _dug: float = 0.0


func setup(p_session: GameSession) -> void:
	session = p_session
	backdrop = Backdrop.new()
	add_child(backdrop)
	backdrop.seeds.session = session
	rig = CameraRig.new()
	rig.session = session
	add_child(rig)
	session.sim_changed.connect(_rebuild)


func _rebuild(sim: Sim) -> void:
	for node: Node in [orbits, belt, beam, lanes, sun, ships, sky, knobs, boosts]:
		if node != null:
			node.queue_free()
	for view in worlds:
		view.queue_free()
	worlds.clear()
	orbits = OrbitLayer.new()
	belt = BeltLayer.new()
	beam = BeamLayer.new()
	lanes = LaneLayer.new()
	sun = SunView.new()
	ships = FleetLayer.new()
	sky = SkyLayer.new()
	knobs = LaneKnobs.new()
	boosts = BoostLayer.new()
	knobs.lanes = lanes
	lanes.boosts = boosts
	for node: Node in [orbits, belt, beam, lanes, sun]:
		add_child(node)
		node.call("setup", session, rig)
	for i in sim.worlds.size():
		var view := WorldView.new()
		add_child(view)
		view.setup(session, i, rig)
		worlds.append(view)
	for node: Node in [ships, knobs, boosts, sky]:
		add_child(node)
		node.call("setup", session, rig)
	hovered_world = -1
	hovered_slot = -1

	sim.building_changed.connect(func(world: int, slot: int, what: String) -> void: worlds[world].refresh_slot(slot, what))
	sim.world_changed.connect(func(world: int) -> void: worlds[world].refresh())
	sim.colony_landed.connect(_on_landed)
	sim.dyson_panel_closed.connect(func(panels: int) -> void:
		sun.flash_panel(panels - 1)
		sun.send_wave(1.0)
		rig.shake(0.22))
	sim.ring_closed.connect(func(_rings: int) -> void:
		sun.flash_ring()
		sun.send_wave(0.7))
	backdrop.seeds.reset()
	sim.seed_launched.connect(func(number: int) -> void:
		backdrop.seeds.launch(number, rig.to_screen(rig.display_position(Sim.HOME))))
	sim.meteor_popped.connect(func(world: int, index: int, _loot: Dictionary) -> void: _meteor_fx(world, index, true))
	sim.meteor_hit.connect(_on_meteor_hit)
	sim.surge_used.connect(_on_surge)
	sim.cargo_delivered.connect(_on_cargo)
	_update_all(0.0)


## Clears the sky of instruments for a show, and brings them back.
func set_bare(bare: bool) -> void:
	knobs.hushed = bare
	lanes.visible = not bare
	boosts.visible = not bare
	beam.visible = not bare
	sky.quiet = bare


## A golden wave from the star, answered by every settled world.
func celebrate() -> void:
	sun.send_wave(1.0)
	rig.shake(0.25)
	for view in worlds:
		if view.state.colonized:
			view.fx.ring(Vector2.ZERO, view.def.radius, view.def.radius + 150.0, Art.GOLD_LIGHT, 1.1)


## Radius that contains every world the player can reach.
func known_radius() -> float:
	var reach := 1330.0
	if session.sim != null:
		for world in session.sim.worlds:
			if world.colonized or session.sim.is_world_unlocked(world.def.id):
				var body := world.def if world.def.parent == "" else session.sim.db.world(world.def.parent)
				var moon := world.def.orbit_radius * 2.0 if world.def.parent != "" else 180.0
				reach = maxf(reach, body.orbit_radius + moon + 100.0)
	return reach


func show_system() -> void:
	rig.system_zoom = rig.fit_radius(known_radius())
	rig.center_system()
	rig.focus_on(-1)


func _process(delta: float) -> void:
	if session == null or session.sim == null:
		return
	_update_all(delta)
	if _digging >= 0:
		_dig(delta)


func _dig(delta: float) -> void:
	if input_locked or not session.is_running() or rig.focus != _press_world or not worlds[rig.focus].state.slots[_digging].is_empty() or session.sim.queue.at_slot(rig.focus, _digging) != null:
		_digging = -1
		return
	_dug += delta
	if _dug >= DIG_EVERY:
		_dug = 0.0
		_tap(rig.focus, _digging)


func _update_all(delta: float) -> void:
	rig.update(delta)
	backdrop.update(rig, delta, 0.8 if not session.sim.events.aligned_worlds.is_empty() else 0.0)
	sun.update(delta)
	orbits.update()
	belt.update()
	beam.update(delta)
	boosts.aiming = aiming_surge
	boosts.update(delta)
	for view in worlds:
		view.update(delta)
	sky.update(delta)
	_update_hover()


# --- picking ------------------------------------------------------------------

func world_at(point: Vector2) -> int:
	var best := -1
	var best_gap := INF
	for view in worlds:
		if not view.reachable:
			continue
		var reach := maxf((view.def.radius + 40.0) * view.scale.x, 34.0 / rig.current_zoom())
		var gap := view.position.distance_to(point)
		if gap < reach and gap < best_gap:
			best_gap = gap
			best = view.index
	return best


func _update_hover() -> void:
	var world := -1
	var slot := -1
	sky.hovered_meteor = -1
	lanes.hovered = -1
	if not input_locked and get_viewport().gui_get_hovered_control() == null:
		var point := rig.to_world(get_viewport().get_mouse_position())
		sky.hovered_meteor = sky.meteor_at(point)
		if rig.focus >= 0:
			var view := worlds[rig.focus]
			if view.state.colonized:
				slot = view.slot_at(point - view.position)
				if slot >= 0:
					world = rig.focus
		else:
			lanes.hovered = knobs.at(point)
			if lanes.hovered < 0:
				world = world_at(point)
			if world < 0 and lanes.hovered < 0:
				lanes.hovered = lanes.lane_at(point)
	if world != hovered_world or slot != hovered_slot:
		hovered_world = world
		hovered_slot = slot
		if (slot >= 0 or (world >= 0 and rig.focus < 0)) and not _holding:
			Sfx.play("hover")
	for view in worlds:
		for i in view.slots.size():
			view.slots[i].hovered = view.index == hovered_world and i == hovered_slot


# --- input --------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if input_locked or session.sim == null:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					_wheel(1.13, event.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_wheel(1.0 / 1.13, event.position)
			MOUSE_BUTTON_LEFT:
				_digging = -1
				if event.pressed:
					_begin(event.position)
				else:
					_finish(event.position)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				if event.pressed:
					_press = Press.PAN
					_press_at = event.position
					_holding = true
					_moved = event.button_index == MOUSE_BUTTON_MIDDLE
				else:
					_holding = false
					if not _moved and event.button_index == MOUSE_BUTTON_RIGHT:
						if rig.focus >= 0:
							show_system()
						emptiness_clicked.emit()
					_press = Press.NONE
	elif event is InputEventMouseMotion and _holding:
		_drag(event)
	elif event is InputEventMagnifyGesture:
		_wheel(event.factor, event.position)
	elif event is InputEventPanGesture:
		_wheel(1.0 - event.delta.y * 0.06, get_viewport().get_mouse_position())


func _wheel(factor: float, at: Vector2) -> void:
	if factor > 1.0 and rig.focus < 0 and rig.system_zoom >= CameraRig.MAX_ZOOM * 0.98:
		var world := world_at(rig.to_world(at))
		if world >= 0 and session.sim.worlds[world].colonized:
			rig.focus_on(world)
			return
	if rig.focus >= 0 and factor < 1.0:
		show_system()
		emptiness_clicked.emit()
		return
	rig.zoom_by(factor, at)


func _begin(at: Vector2) -> void:
	_press_at = at
	_moved = false
	_holding = true
	_press_world = -1
	_press_slot = -1
	var point := rig.to_world(at)
	var meteor := sky.meteor_at(point)
	if meteor >= 0:
		_holding = false
		session.sim.pop_meteor(meteor)
		return
	if sky.comet_hit(point):
		_holding = false
		if session.sim.catch_comet():
			Sfx.play("launch", 1.3)
		return
	if rig.focus >= 0:
		var view := worlds[rig.focus]
		_press = Press.NONE
		if view.state.colonized:
			_press_slot = view.slot_at(point - view.position)
			if _press_slot >= 0:
				_press_world = rig.focus
				var state := view.state.slots[_press_slot]
				if state.deposit >= 0 and state.is_empty() and session.sim.queue.at_slot(rig.focus, _press_slot) == null:
					_tap(rig.focus, _press_slot)
					_digging = _press_slot
					_dug = 0.0
					_holding = false
				elif not state.is_empty():
					_press = Press.BUILDING
		return
	_press_world = world_at(point) if knobs.at(point) < 0 else -1
	_press = Press.LANE if _press_world >= 0 and session.sim.worlds[_press_world].colonized else Press.PAN


func _drag(event: InputEventMouseMotion) -> void:
	if not _moved and event.position.distance_to(_press_at) < DRAG_START:
		return
	if not _moved:
		_moved = true
		if _press == Press.BUILDING:
			Sfx.play("pick")
	var point := rig.to_world(event.position)
	match _press:
		Press.PAN:
			if rig.focus < 0:
				rig.pan_by(event.relative)
		Press.LANE:
			var target := world_at(point)
			var valid := target >= 0 and target != _press_world and session.sim.worlds[target].colonized and session.sim.fleet.find_link(_press_world, target) < 0
			lanes.draft = {"from": _press_world, "to": target if valid else -1, "point": point}
		Press.BUILDING:
			var view := worlds[_press_world]
			var slot := view.slots[_press_slot]
			slot.dragged = true
			var local := point - view.position
			var over := view.slot_at(local)
			if over >= 0 and session.sim.can_move(_press_world, _press_slot, over):
				slot.position = view.slot_position(over) + Vector2.from_angle(view.slot_angle(over)) * 16.0
				slot.rotation = view.slot_angle(over) + PI * 0.5
			else:
				slot.position = local
				slot.rotation = local.angle() + PI * 0.5


func _finish(at: Vector2) -> void:
	if not _holding:
		return
	_holding = false
	var point := rig.to_world(at)
	if _moved:
		match _press:
			Press.LANE:
				var target := world_at(point)
				lanes.draft = {}
				var link := session.sim.connect_worlds(_press_world, target) if target >= 0 and target != _press_world else -1
				if link >= 0:
					Sfx.play("link")
					# Nobody wants a lane without a ship: with none to spare, order one.
					if session.sim.fleet.ships_on(link) == 0:
						session.sim.add_ship(link)
			Press.BUILDING:
				var view := worlds[_press_world]
				var over := view.slot_at(point - view.position)
				view.slots[_press_slot].dragged = false
				if over >= 0 and session.sim.move(_press_world, _press_slot, over):
					Sfx.play("land", 1.1)
				else:
					Sfx.play("pick", 0.8)
				view.refresh()
		_press = Press.NONE
		return
	_press = Press.NONE
	_click(point)


func _click(point: Vector2) -> void:
	if aiming_surge:
		var aimed := rig.focus if rig.focus >= 0 else world_at(point)
		if aimed < 0:
			aiming_surge = false
		elif session.sim.use_surge(aimed):
			aiming_surge = false
		else:
			boosts.refuse(aimed)
			surge_refused.emit(aimed)
		return
	if rig.focus >= 0:
		if _press_slot >= 0:
			slot_clicked.emit(rig.focus, _press_slot)
		else:
			emptiness_clicked.emit()
		return
	if _press_world >= 0:
		rig.focus_on(_press_world)
		return
	var lane := knobs.at(point)
	if lane < 0:
		lane = lanes.lane_at(point)
	if lane >= 0:
		lane_clicked.emit(lane)
	else:
		emptiness_clicked.emit()


func _tap(world: int, slot: int) -> void:
	var item := session.sim.tap(world, slot)
	if item < 0:
		return
	var view := worlds[world]
	var up := Vector2.from_angle(view.slot_angle(slot))
	var at := up * (view.def.radius + 12.0)
	view.fx.chip(at, up, item)
	view.fx.burst(at, up, Art.item_color(item), 7, 60.0, 1.5)
	rig.shake(0.10)
	Sfx.play("tap", randf_range(0.92, 1.12))
	ore_tapped.emit(world, slot, item)


# --- reactions ----------------------------------------------------------------

func _on_landed(world: int) -> void:
	var view := worlds[world]
	view.refresh()
	view.fx.ring(Vector2.ZERO, view.def.radius, view.def.radius * 2.2, Art.GOLD_LIGHT, 1.1)
	view.fx.dust(Vector2.UP * view.def.radius, Vector2.UP, 60.0, Color(Art.CREAM, 0.6))
	rig.shake(0.35)
	Sfx.play("landing")


func _meteor_fx(world: int, index: int, popped: bool) -> void:
	var at := sky.meteor_position(index)
	var color := Color("ffcf8a") if popped else Color("ff7a4a")
	sky.fx.burst(at, (at - worlds[world].position).normalized(), color, 14, 90.0, 2.4)
	sky.fx.ring(at, 4.0, 34.0, color, 0.35)
	Sfx.play("pop", randf_range(0.9, 1.2))


func _on_meteor_hit(world: int, slot: int) -> void:
	var view := worlds[world]
	var at := view.slot_position(slot)
	view.fx.burst(at * 1.1, at.normalized(), Color("ff7a4a"), 16, 80.0, 2.0)
	view.fx.dust(at, at.normalized(), 40.0, Color("8a7c98", 0.7))
	rig.shake(0.25 if rig.focus == world else 0.0)
	Sfx.play("impact", 1.0, 0.0 if rig.focus == world else -10.0)


func _on_surge(world: int) -> void:
	var view := worlds[world]
	view.fx.ring(Vector2.ZERO, view.def.radius * 0.6, view.def.radius + 80.0, Art.SURGE, 0.7)
	view.fx.glow(Vector2.ZERO, view.def.radius * 1.8, Color(Art.SURGE, 0.9), 0.7)
	for i in view.slots.size():
		view.fx.burst(view.slot_position(i), Vector2.from_angle(view.slot_angle(i)), Art.SURGE, 5, 90.0, 1.6)
	rig.shake(0.3)
	Sfx.play("surge")


## Unloaded goods drift down to the surface.
func _on_cargo(world: int, cargo: Dictionary) -> void:
	if rig.focus != world:
		return
	var view := worlds[world]
	var angle := randf() * TAU
	var shown := 0
	for item: int in cargo:
		for i in clampi(ceili(cargo[item] / 8.0), 1, 3):
			if shown < 6:
				shown += 1
				view.fx.fall(Vector2.from_angle(angle + randf_range(-0.25, 0.25)), view.def.radius, item)
