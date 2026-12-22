class_name ColonyCard
extends Control
## Shown on the face of a world nobody has settled yet: what it offers, what the
## pod costs, and one big button.

var session: GameSession
var space: SpaceView
var _root: VBoxContainer
var _button: Medallion
var _row: CostRow
var _world: int = -1
var _pending: bool = false


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	theme = UiTheme.shared()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var world := space.rig.focus
	if session.sim == null or world < 0 or session.sim.worlds[world].colonized:
		_clear()
		return
	var waiting := session.sim.queue.for_colony(world) != null or session.sim.worlds[world].landing_tick >= 0
	if world != _world or waiting != _pending:
		_clear()
		_world = world
		_pending = waiting
		_build()
	_root.position = space.worlds[world].center_on_screen() - _root.size * 0.5
	var entry := session.sim.queue.for_colony(world)
	if entry != null:
		_button.progress = entry.progress()
	elif waiting:
		_button.progress = 1.0
	else:
		_row.refresh(session.sim)
		var covered := 0.0
		var cost := session.sim.db.cost(session.sim.worlds[world].def.cost)
		for item: int in cost:
			covered += clampf(session.sim.economy.home_stock(item) / cost[item], 0.0, 1.0) / cost.size()
		_button.progress = covered
		_button.calling = covered >= 1.0


func _clear() -> void:
	_world = -1
	if _root != null:
		_root.queue_free()
		_root = null


func _build() -> void:
	var sim := session.sim
	var def := sim.worlds[_world].def
	_root = VBoxContainer.new()
	_root.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_theme_constant_override("separation", 12)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var gifts := HBoxContainer.new()
	gifts.alignment = BoxContainer.ALIGNMENT_CENTER
	gifts.add_theme_constant_override("separation", 10)
	var ores := {}
	for deposit in def.slots:
		if deposit != "":
			ores[deposit] = ores.get(deposit, 0) + 1
	for id: String in ores:
		gifts.add_child(UiTheme.icon(Art.item(sim.db.item(id).index), 40))
	_root.add_child(gifts)
	var perks := HBoxContainer.new()
	perks.alignment = BoxContainer.ALIGNMENT_CENTER
	perks.add_theme_constant_override("separation", 6)
	perks.add_child(UiTheme.icon(Art.tex("ui/sun"), 26, Art.GOLD_LIGHT if def.solar >= 1.0 else Art.MUTED))
	perks.add_child(UiTheme.label("×%s" % String.num(def.solar, 2), 22, Art.CREAM if def.solar >= 1.0 else Art.MUTED))
	for building: String in def.traits:
		perks.add_child(UiTheme.icon(Art.building(building), 36))
		perks.add_child(UiTheme.label("×%s" % String.num(def.traits[building], 1), 22, Art.TEAL))
	if def.richness > 1.0:
		perks.add_child(UiTheme.icon(Art.tex("ui/drill"), 26, Art.TEAL))
		perks.add_child(UiTheme.label("×%s" % String.num(def.richness, 1), 22, Art.TEAL))
	_root.add_child(perks)
	_button = Medallion.make(Art.tex("ships/pod"), 104.0, _launch)
	_button.icon_scale = 0.62
	_button.enabled = not _pending
	_root.add_child(_button)
	_row = CostRow.make(sim.db.cost(def.cost), sim, 26.0)
	_row.visible = not _pending
	_root.add_child(_row)


func _launch() -> void:
	if session.sim.colonize(_world) != null:
		Sfx.play("place")
	else:
		_button.refuse()
