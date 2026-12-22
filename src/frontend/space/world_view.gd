class_name WorldView
extends Node2D
## A planet with everything standing on it.

const EXTENT := 1.7
## An unsettled world shows this much of its colours.
const HINT := 0.5
## One nobody can reach yet.
const RUMOUR := 0.34

var session: GameSession
var index: int
var state: WorldState
var def: WorldDef
var slots: Array[SlotView] = []
var fx: FxLayer
var rig: CameraRig

var _planet: Sprite2D
var _material: ShaderMaterial
var _roots: WorldRoots
var _ground: WorldGround
var _reveal: float = 0.0
var reachable: bool = false
## Slot whose ghost building is previewed by the menu.
var preview_slot: int = -1
var preview_building: String = ""
var selected_slot: int = -1


func setup(p_session: GameSession, p_index: int, p_rig: CameraRig) -> void:
	session = p_session
	index = p_index
	rig = p_rig
	state = session.sim.worlds[index]
	def = state.def
	_material = Art.planet_material(def, EXTENT)
	_roots = WorldRoots.new()
	_roots.view = self
	add_child(_roots)
	_planet = Sprite2D.new()
	_planet.texture = Art.white()
	_planet.scale = Vector2.ONE * def.radius * EXTENT * 2.0 / 4.0
	_planet.material = _material
	add_child(_planet)
	_ground = WorldGround.new()
	_ground.view = self
	add_child(_ground)
	fx = FxLayer.new()
	_reveal = 1.0 if state.colonized else HINT if session.sim.is_world_unlocked(def.id) else RUMOUR
	_sync_slots()
	add_child(fx)


func radius() -> float:
	return def.radius


func slot_angle(slot: int, count: int = -1) -> float:
	return -PI * 0.5 + TAU * slot / float(count if count > 0 else state.slots.size())


func slot_position(slot: int) -> Vector2:
	return Vector2.from_angle(slot_angle(slot)) * def.radius


## Slot under a point in this node's frame, or -1.
func slot_at(point: Vector2) -> int:
	var distance := point.length()
	if distance < def.radius * 0.80 or distance > def.radius + 62.0:
		return -1
	var step := TAU / state.slots.size()
	return posmod(roundi((point.angle() + PI * 0.5) / step), state.slots.size())


func refresh_slot(slot: int, what: String) -> void:
	_sync_slots()
	# Out of sight it simply stands there when the player comes by.
	slots[slot].refresh(what if visible else "")
	for view in slots:
		if view.slot != slot:
			view.refresh()


func _sync_slots() -> void:
	if not state.colonized:
		return
	while slots.size() < state.slots.size():
		var view := SlotView.new()
		add_child(view)
		view.setup(session, index, slots.size(), fx)
		slots.append(view)
	for i in slots.size():
		slots[i].position = slot_position(i)
		slots[i].rotation = slot_angle(i) + PI * 0.5


func refresh() -> void:
	_sync_slots()
	for view in slots:
		view.refresh()


func update(delta: float) -> void:
	var now := session.now()
	position = rig.display_position(index)
	scale = Vector2.ONE * rig.world_scale()
	var sun := -position.normalized()
	# The world in focus is the stage; its neighbours fall back into the dark.
	var back := rig.closeness() if rig.focus >= 0 and rig.focus != index else 0.0
	modulate = Color.WHITE.lerp(Color(0.34, 0.37, 0.56), back)
	var unlocked := session.sim.is_world_unlocked(def.id)
	reachable = state.colonized or unlocked
	visible = (reachable or def.parent == "") and is_on_screen()
	# What nobody sees costs nothing.
	if not visible:
		return
	_ground.visible = reachable
	_reveal = move_toward(_reveal, 1.0 if state.colonized else HINT if unlocked else RUMOUR, delta * 0.8)
	_material.set_shader_parameter("light", sun)
	_material.set_shader_parameter("reveal", _reveal)
	_material.set_shader_parameter("flare", 1.0 if session.sim.events.sunlight() > 1.0 else 0.0)
	var detail := rig.current_zoom() > 0.75
	# Several machines often lack the same thing: one says so, the others nod.
	var said := {}
	var most := ""
	for view in slots:
		var lack := view.lack()
		view.echo = lack != "" and said.has(lack)
		said[lack] = said.get(lack, 0) + 1
		if lack != "" and (most == "" or said[lack] > said[most]):
			most = lack
	for view in slots:
		view.quiet = view.lack() != most
	for view in slots:
		view.animate(delta, sun, detail)
	_roots.update(detail)
	_ground.update(detail)


## With room for buildings, labels and effects around the planet.
func is_on_screen() -> bool:
	var reach := (def.radius * EXTENT + 160.0) * scale.x * rig.current_zoom()
	return Rect2(Vector2.ZERO, rig.view_size()).grow(reach).has_point(rig.to_screen(position))


func center_on_screen() -> Vector2:
	return rig.to_screen(position)
