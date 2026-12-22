class_name Main
extends Node
## Wires session, sky and interface together and decides which screen is on.

## Coming back sooner than this is not worth a time-lapse.
const AWAY_THRESHOLD := 60.0
## Seconds after which a game is put aside rather than replaced by a new one.
const WORTH_KEEPING := 90.0
const DEMO_PATH := "res://data/title_demo.json"

## Tools point this somewhere else so they never touch a player's saves.
static var save_directory: String = "user://saves"

var session: GameSession
var space: SpaceView
var hud: Hud
var dial: Dial
var chart: TechChart
var picker: DoctrinePicker
## Escape right after a menu closed by itself was meant for the menu.
const ESCAPE_GRACE := 900
var _dial_closed_at: int = -ESCAPE_GRACE
var toasts: Toasts
var flying: FlyingItems
var guide: Guide
var lanes: LanePanel
var title: TitleScreen
var settings: SettingsPanel
var time_lapse: TimeLapse
var finale: Finale
var chorus: Chorus
var audio: AudioDirector

var _game_ui: Control
var on_title: bool = true
## Tick of the ending when the player last left; it may also happen while away.
var won_before_leaving: int = -1


func _ready() -> void:
	get_tree().auto_accept_quit = false
	Settings.load_file()
	Settings.install_strings()
	Settings.apply_window()
	audio = AudioDirector.new()
	add_child(audio)
	session = GameSession.new(SaveStore.new(save_directory))
	add_child(session)
	audio.session = session
	space = SpaceView.new()
	add_child(space)
	space.setup(session)
	_build_ui()
	session.sim_changed.connect(_connect_sim)
	space.ore_tapped.connect(_on_ore_tapped)
	dial.closed.connect(func() -> void: _dial_closed_at = Time.get_ticks_msec())
	space.backdrop.seeds.arrived.connect(_on_star)
	space.backdrop.seeds.sang.connect(func(note: int) -> void:
		if not on_title:
			Sfx.play("panel", _note(note))
			chorus.sing(note))
	show_title()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_game_ui = Control.new()
	_game_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_ui.theme = UiTheme.shared()
	layer.add_child(_game_ui)

	dial = Dial.new()
	_game_ui.add_child(dial)
	dial.setup(session, space)
	var colony := ColonyCard.new()
	_game_ui.add_child(colony)
	colony.setup(session, space)
	hud = Hud.new()
	_game_ui.add_child(hud)
	hud.setup(session, space)
	hud.colony_card = colony
	lanes = LanePanel.new()
	_game_ui.add_child(lanes)
	lanes.setup(session, space)
	flying = FlyingItems.new()
	flying.stock = hud.stock
	_game_ui.add_child(flying)
	toasts = Toasts.new()
	_game_ui.add_child(toasts)
	chart = TechChart.new()
	_game_ui.add_child(chart)
	chart.setup(session)
	picker = DoctrinePicker.new()
	_game_ui.add_child(picker)
	picker.setup(session)
	guide = Guide.new()
	_game_ui.add_child(guide)
	guide.setup(session, space, dial, hud, chart, lanes)
	time_lapse = TimeLapse.new()
	_game_ui.add_child(time_lapse)
	time_lapse.setup(session)
	time_lapse.finished.connect(func() -> void:
		if session.sim.won_tick > won_before_leaving:
			finale.play())
	finale = Finale.new()
	_game_ui.add_child(finale)
	finale.setup(session, space)
	finale.curtain = [hud, toasts, flying]
	chorus = Chorus.new()
	_game_ui.add_child(chorus)
	chorus.setup(session, space)
	chorus.curtain = finale.curtain

	title = TitleScreen.new()
	layer.add_child(title)
	settings = SettingsPanel.new()
	layer.add_child(settings)

	hud.chart_requested.connect(chart.toggle)
	hud.doctrine_requested.connect(picker.open)
	chart.doctrine_requested.connect(picker.open)
	picker.chosen.connect(func(id: String) -> void:
		toasts.show_banner(Art.tex(Art.DOCTRINE_ICONS[id]), tr("DOCTRINE_" + id), Art.GOLD_LIGHT)
		space.celebrate())
	hud.settings_requested.connect(func() -> void: settings.open(true))
	title.continue_requested.connect(continue_game)
	title.new_requested.connect(new_game)
	title.earlier_requested.connect(func(stamp: String) -> void:
		session.store.take_back(stamp, _stamp())
		continue_game())
	title.settings_requested.connect(func() -> void: settings.open(false))
	title.quit_requested.connect(quit)
	settings.title_requested.connect(func() -> void:
		session.save()
		show_title())
	settings.language_changed.connect(title.refresh)
	settings.language_changed.connect(hud.rename)
	settings.closed.connect(audio.apply_volumes)


func _connect_sim(sim: Sim) -> void:
	sim.goal_completed.connect(_on_goal)
	sim.tech_completed.connect(_on_tech)
	sim.colony_launched.connect(func(_world: int) -> void: Sfx.play("launch"))
	sim.colony_landed.connect(_on_colony)
	sim.comet_gone.connect(func(loot: Dictionary) -> void: _shower(loot, space.rig.to_screen(space.sky.last_comet)))
	sim.comet_appeared.connect(func() -> void: Sfx.play("comet"))
	sim.meteors_appeared.connect(func(_world: int) -> void: Sfx.play("alarm"))
	sim.meteor_popped.connect(func(_world: int, index: int, loot: Dictionary) -> void: _shower(loot, space.rig.to_screen(space.sky.meteor_position(index))))
	sim.alignment_changed.connect(_on_alignment)
	sim.surge_ready.connect(func(_charges: int) -> void: Sfx.play("ready"))
	sim.queue_refused.connect(func() -> void: hud.refuse_queue())
	sim.dyson_panel_closed.connect(func(panels: int) -> void:
		if panels < sim.dyson.total_panels():
			Sfx.play("panel", pow(2.0, [0, 2, 4, 7, 9][panels % 5] / 12.0))
		if sim.db.doctrines.any(func(def: DoctrineDef) -> bool: return def.unlocked_by == "" and def.unlocked_panels == panels):
			toasts.show_banner(Art.tex("ui/ways"), tr("DOCTRINE_PICK"), Art.GOLD_LIGHT))
	sim.ring_closed.connect(func(rings: int) -> void:
		if time_lapse.visible:
			return
		Sfx.play("panel", _note(rings % 5))
		toasts.show_banner(Art.tex("ui/sphere"), "+%d%%" % roundi(sim.db.balance.ring_rate * 100.0), Art.GOLD_LIGHT))
	sim.seed_launched.connect(_on_seed)
	sim.sphere_completed.connect(func() -> void:
		if not time_lapse.visible and not on_title:
			finale.play())


# --- screens ------------------------------------------------------------------

func show_title() -> void:
	on_title = true
	time_lapse.cancel()
	finale.cancel()
	chorus.cancel()
	session.saving_enabled = false
	_game_ui.visible = false
	title.can_continue = session.store.exists()
	title.current = session.store.about()
	title.earlier = session.store.shelf()
	title.refresh()
	title.visible = true
	space.input_locked = true
	session.scenery = true
	session.start(_demo())
	session.held = false
	space.rig.focus = -1
	_frame_title()
	audio.silent_events = true


func _frame_title() -> void:
	# Rings need room below the words.
	space.rig.system_zoom = 0.9 if session.sim.dyson.rings == 0 else 0.72
	space.rig.center_system(Vector2(0, -90))


## A living system to look at behind the title.
func _demo() -> Sim:
	# Whoever closed the sphere sees their own.
	if session.store.exists() and int(session.store.about().get("panels", 0)) >= GameDB.shared().balance.dyson_panels:
		var saved := session.store.load_latest()
		if not saved.is_empty():
			return saved["sim"]
	if FileAccess.file_exists(DEMO_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEMO_PATH))
		if data is Dictionary:
			var sim := SaveCodec.decode(data)
			if sim != null:
				return sim
	return Sim.new()


func new_game() -> void:
	# A start that led nowhere is not worth a place on the shelf.
	if session.store.exists() and session.store.about().get("seconds", INF) > WORTH_KEEPING:
		session.store.archive(_stamp())
	_enter(Sim.new(null, randi()))
	space.rig.system_zoom = space.rig.fit_radius(900.0)
	space.rig.center_system()
	get_tree().create_timer(0.7).timeout.connect(func() -> void:
		if not on_title:
			space.rig.focus_on(Sim.HOME))


func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "-")


func continue_game() -> void:
	var saved := session.store.load_latest()
	if saved.is_empty():
		new_game()
		return
	_enter(saved["sim"])
	var away := Time.get_unix_time_from_system() - float(saved["saved_at"])
	space.show_system()
	won_before_leaving = session.sim.won_tick
	if away > AWAY_THRESHOLD:
		time_lapse.run(away)
	else:
		space.rig.focus_on(Sim.HOME)


func _enter(sim: Sim) -> void:
	on_title = false
	time_lapse.cancel()
	finale.cancel()
	chorus.cancel()
	# Whatever happened behind the title stays there.
	toasts.clear()
	flying.clear()
	title.visible = false
	_game_ui.visible = true
	audio.silent_events = false
	session.scenery = false
	session.start(sim)
	session.saving_enabled = true
	session.held = false
	Sfx.play("start")


func quit() -> void:
	if not on_title:
		session.save()
	# The mixer lets go of the music a moment after it stops.
	audio.hush()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true


func _process(_delta: float) -> void:
	space.input_locked = on_title or settings.visible or chart.visible or picker.visible or time_lapse.visible or finale.visible or chorus.visible
	if not on_title and not time_lapse.visible:
		# Reading the chart or choosing a doctrine should never cost anything.
		session.held = settings.visible or picker.visible


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or on_title:
		return
	if (event as InputEventKey).keycode == KEY_U and not space.input_locked:
		_upgrade_pointed()
	if (event as InputEventKey).keycode != KEY_ESCAPE:
		return
	if space.aiming_surge:
		space.aiming_surge = false
	elif dial.is_open():
		dial.close()
		_dial_closed_at = -ESCAPE_GRACE
	elif lanes.is_open():
		lanes.close()
	elif Time.get_ticks_msec() - _dial_closed_at > ESCAPE_GRACE:
		settings.open(true)


## Upgrades the machine whose menu is open, or the one under the mouse.
func _upgrade_pointed() -> void:
	if dial.is_open():
		if dial.page == Dial.Page.INSPECT:
			dial.upgrade_now()
	elif space.rig.focus >= 0 and space.hovered_slot >= 0:
		Sfx.play("upgrade" if session.sim.upgrade(space.rig.focus, space.hovered_slot) != null else "deny")


# --- moments ------------------------------------------------------------------

func _on_ore_tapped(world: int, slot: int, item: int) -> void:
	var view := space.worlds[world]
	flying.fly(item, space.rig.to_screen(view.position + view.slot_position(slot) * 1.1))
	# Digging also offers the machine that would do it, and its ring fills up
	# with every hit.
	if not dial.is_open() or dial.world != world or dial.slot != slot:
		dial.open(world, slot)


func _shower(loot: Dictionary, from: Vector2) -> void:
	for item: int in loot:
		flying.fly(item, from.clamp(Vector2.ZERO, space.rig.view_size()), clampi(int(loot[item] / 3.0) + 1, 1, 8))


func _on_goal(_goal: GoalDef, reward: Dictionary) -> void:
	hud.celebrate_goal()
	_shower(reward, hud.goal_center())
	Sfx.play("goal")


func _on_seed(_number: int) -> void:
	hud.celebrate_goal()
	Sfx.play("launch")


func _on_star(number: int) -> void:
	if on_title:
		return
	var prize := "+%d%%" % roundi(session.sim.db.balance.star_rate * 100.0)
	if not Voyages.closes_constellation(number):
		Sfx.play("panel", 1.5)
		toasts.show_banner(Art.tex("ui/star"), prize, Art.GOLD_LIGHT)
		return
	if posmod(number, Voyages.total_stars()) == 0:
		# The whole sky is lit: the second ending.
		chart.close()
		picker.close()
		chorus.play()
		return
	space.celebrate()
	toasts.show_banner(Art.tex("ui/star"), "%s  %s" % [tr("CONSTELLATION_%d" % SeedSky.seat(number).x), prize], Art.GOLD_LIGHT)
	flying.fly_to(Art.tex("ui/bolt"), Art.SURGE, space.backdrop.seeds.place(number), hud.surge_center, session.sim.surge.capacity())


## A scale that never sounds wrong, going up.
func _note(step: int) -> float:
	return pow(2.0, [0, 2, 4, 7, 9][step % 5] / 12.0 + minf(floorf(step / 5.0), 2.0) * 0.5)


func _on_tech(id: String) -> void:
	var icons: Array = Art.TECH_ICONS.get(id, ["ui/chart"])
	var main: String = icons[0]
	var picture := Art.tex("ships/pod") if main.begins_with("world:") else Art.tex(main)
	toasts.show_banner(picture, tr("TECH_" + id), Art.GOLD_LIGHT if main.begins_with("ui/") else Color.WHITE)
	Sfx.play("tech")


func _on_colony(world: int) -> void:
	toasts.show_banner(Art.tex("ships/pod"), tr("WORLD_" + session.sim.db.worlds[world].id))
	if world == 1:
		Sfx.play("tech", 0.75)


func _on_alignment(worlds: PackedInt32Array) -> void:
	if worlds.is_empty() or time_lapse.visible:
		return
	toasts.show_banner(Art.tex("ui/align"), "%s ×%s" % [tr("ALIGNED"), Art.factor(session.sim.db.balance.syzygy_power + session.sim.mods.add("syzygy.power"))], Art.GOLD_LIGHT)
	Sfx.play("align")
