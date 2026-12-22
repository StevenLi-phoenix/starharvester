extends GdUnitTestSuite
## Every order through real mouse and key events, the way a player gives it.
## Calling the menus directly would hide a click that never reaches them.

const FOLDER := "user://test_input"
const SCREEN := Vector2(1920, 1080)

var main: Main
var viewport: SubViewport
var mouse := Vector2(960, 1000)


func before_test() -> void:
	Main.save_directory = FOLDER
	viewport = auto_free(SubViewport.new())
	viewport.size = Vector2i(SCREEN)
	viewport.handle_input_locally = true
	add_child(viewport)
	main = Main.new()
	viewport.add_child(main)


func after_test() -> void:
	main.session.saving_enabled = false
	remove_child(viewport)
	Main.save_directory = "user://saves"
	for folder: String in [FOLDER + "/archive", FOLDER]:
		if DirAccess.dir_exists_absolute(folder):
			for file in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder + "/" + file)


func _frames(count: int = 3) -> void:
	for i in count:
		await get_tree().process_frame


func _play(sim: Sim, focus: int = Sim.HOME) -> void:
	main._enter(sim)
	main.session.saving_enabled = false
	if focus >= 0:
		main.space.rig.focus_on(focus, true)
	else:
		main.space.show_system()
		main.space.rig._zoom_now = main.space.rig.target_zoom()
		main.space.rig._offset = Vector2.ZERO
	await _frames()


func _move(to: Vector2, held: bool = false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - mouse
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	mouse = to
	viewport.push_input(event, true)
	await _frames(1)


func _button(down: bool, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.pressed = down
	event.position = mouse
	event.global_position = mouse
	viewport.push_input(event, true)
	await _frames(1)


## One notch: a press and a release, as every mouse sends it.
func _wheel(which: MouseButton) -> void:
	await _button(true, which)
	await _button(false, which)
	await _frames(20)


func _click(at: Vector2, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _move(at)
	await _button(true, which)
	await _button(false, which)
	await _frames(2)


func _drag(from: Vector2, to: Vector2) -> void:
	await _move(from)
	await _button(true)
	for i in 6:
		await _move(from.lerp(to, (i + 1) / 6.0), true)
	await _button(false)
	await _frames(2)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		viewport.push_input(event, true)
	await _frames(2)


func _slot(world: int, slot: int) -> Vector2:
	var view := main.space.worlds[world]
	return main.space.rig.to_screen(view.position + Vector2.from_angle(view.slot_angle(slot)) * (view.def.radius + 10.0))


func _world(world: int) -> Vector2:
	return main.space.worlds[world].center_on_screen()


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


## Waits for the menu to finish opening, then presses its nth button.
func _choose(index: int) -> void:
	await _frames(20)
	await _click(_middle(main.dial._buttons[index]))


func test_from_the_title_to_the_first_miner() -> void:
	await _frames(5)
	await _click(_middle(main.title._new))
	assert_bool(main.on_title).is_false()
	main.space.rig.focus_on(Sim.HOME, true)
	await _frames()
	var sim := main.session.sim
	for i in 10:
		await _click(_slot(0, 0))
	assert_float(sim.economy.home_stock(sim.db.item("iron_ore").index)).is_greater_equal(10.0)
	assert_bool(main.dial.is_open()).override_failure_message("digging must offer the miner").is_true()
	await _choose(0)
	await _frames(5)
	assert_str(sim.slot_at(0, 0).building).is_equal("miner")


func test_build_upgrade_retool_move_and_remove() -> void:
	var sim := Play.rich()
	await _play(sim)
	var smelter := sim.buildable(0, 1).map(func(def: BuildingDef) -> String: return def.id).find("smelter")
	await _click(_slot(0, 1))
	await _choose(smelter)
	assert_int(main.dial.page).is_equal(Dial.Page.RECIPE)
	await _choose(0)
	assert_str(sim.slot_at(0, 1).building).is_equal("smelter")
	var recipe := sim.slot_at(0, 1).recipe

	await _click(_slot(0, 1))
	await _choose(0)
	assert_int(sim.slot_at(0, 1).level).is_equal(2)
	await _choose(1)
	assert_int(main.dial.page).is_equal(Dial.Page.RECIPE)
	await _choose(1)
	assert_str(sim.slot_at(0, 1).recipe).is_not_equal(recipe)

	await _drag(_slot(0, 1), _slot(0, 3))
	assert_bool(sim.slot_at(0, 1).is_empty()).is_true()
	assert_str(sim.slot_at(0, 3).building).is_equal("smelter")

	await _click(_slot(0, 3))
	await _choose(2)
	assert_bool(sim.slot_at(0, 3).is_empty()).override_failure_message("a grown machine asks first").is_false()
	await _choose(2)
	assert_bool(sim.slot_at(0, 3).is_empty()).is_true()


func test_holding_upgrade_goes_on_while_it_can_be_paid() -> void:
	var sim := Play.rich(5000.0)
	Play.unlock_all(sim)
	sim.build(0, 1, "smelter", "plate")
	sim.advance(1.0)
	for item in sim.db.items:
		sim.economy.refund(item.index, 5000.0)
	await _play(sim)
	await _click(_slot(0, 1))
	var upgrade := _middle(main.dial._buttons[0])
	await _move(upgrade)
	await _button(true)
	await get_tree().create_timer(1.4).timeout
	var level := sim.slot_at(0, 1).level
	assert_int(level).is_greater(2)
	await _button(false)
	await _frames(20)
	assert_int(sim.slot_at(0, 1).level).override_failure_message("letting go buys nothing more").is_equal(level)
	assert_int(sim.queue.entries.size()).is_equal(0)
	await _key(KEY_ESCAPE)
	await _move(_slot(0, 1))
	await _key(KEY_U)
	assert_int(sim.slot_at(0, 1).level).is_equal(level + 1)
	# Held or not, what cannot be paid for becomes a blueprint once.
	for item in sim.db.items:
		sim.economy.take(Sim.HOME, item.index, 1e9)
	await _click(_slot(0, 1))
	await _move(_middle(main.dial._buttons[0]))
	await _button(true)
	await get_tree().create_timer(0.9).timeout
	assert_int(sim.queue.entries.size()).is_equal(0)
	await _button(false)
	await _frames(3)
	assert_int(sim.queue.entries.size()).is_equal(1)


func test_a_blueprint_can_be_cancelled() -> void:
	var sim := Sim.new()
	await _play(sim)
	await _click(_slot(0, 0))
	await _choose(0)
	assert_int(sim.queue.entries.size()).is_equal(1)
	await _click(_slot(0, 0))
	await _choose(0)
	assert_int(sim.queue.entries.size()).is_equal(0)


func test_any_blueprint_can_be_given_up_in_the_tray() -> void:
	var sim := Play.after(900.0)
	sim.queue.entries.clear()
	for item in sim.db.items:
		sim.economy.take(Sim.HOME, item.index, 1e9)
	sim.add_ship(0)
	assert_int(sim.queue.entries.size()).is_equal(1)
	await _play(sim)
	await _frames(3)
	var chip: Medallion = main.hud._queue.get_child(0)
	await _move(_middle(chip))
	await _frames(3)
	var cross: Medallion = chip.get_meta("cross")
	assert_bool(cross.visible).is_true()
	await _click(_middle(cross))
	assert_int(sim.queue.entries.size()).is_equal(0)


func test_research_and_doctrine() -> void:
	var sim := Play.rich()
	sim.build(0, 1, "lab")
	sim.research.completed["electronics"] = 1
	sim.refresh_unlocks()
	await _play(sim)
	await _click(_middle(main.hud._research))
	assert_bool(main.chart.visible).is_true()
	await _frames(5)
	await _click(_middle(main.chart._nodes["solar"]))
	assert_array(sim.research.queue).contains(["solar"])
	await _click(_middle(main.chart._close_button))
	assert_bool(main.chart.visible).is_false()
	await _click(_middle(main.hud._doctrine))
	assert_bool(main.picker.visible).is_true()
	await _frames(40)
	await _click(SCREEN * 0.5)
	await _frames(40)
	assert_int(sim.doctrines.size()).is_equal(1)


func test_the_chart_still_answers_after_the_wheel() -> void:
	var sim := Sim.new()
	await _play(sim)
	main.chart.open()
	await _frames(5)
	await _move(Vector2(960, 700))
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await _wheel(MOUSE_BUTTON_WHEEL_UP)
	await _click(_middle(main.chart._nodes["solar"]))
	assert_array(sim.research.queue).contains_exactly(["solar"])
	# A full queue refuses instead of dropping something silently.
	for id: String in ["drill1", "rocketry", "refit1", "surge"]:
		assert_bool(sim.research.enqueue(id)).is_true()
	var before := sim.research.queue.duplicate()
	await _click(_middle(main.chart._nodes["electronics"]))
	assert_array(sim.research.queue).contains_exactly(before)


func test_doctrine_cards_are_centred_every_time() -> void:
	var sim := Sim.new()
	await _play(sim)
	for unlocked: String in ["electronics", "metallurgy", "deep_space"]:
		sim.research.completed[unlocked] = 1
		main.picker.open()
		await _frames(30)
		assert_float(main.picker._row.get_global_rect().get_center().x).is_equal_approx(SCREEN.x * 0.5, 1.0)
		await _click(_middle(main.picker._row.get_child(1) as Control))
		assert_bool(main.picker.visible).is_false()
	assert_int(sim.doctrines.size()).is_equal(3)


func test_menu_places_never_change() -> void:
	var sim := Sim.new()
	await _play(sim)
	var places := {}
	var spot := sim.worlds[Sim.HOME].free_slot()
	for step in ["", "solar", "depot", "amplifier", "launcher"]:
		if step != "":
			sim.unlocked["building"][step] = true
		main.dial.open(Sim.HOME, spot)
		await _frames(3)
		var options := sim.buildable(Sim.HOME, spot)
		for i in options.size():
			var angle: float = main.dial._buttons[i].get_meta("angle")
			assert_float(places.get(options[i].id, angle)).is_equal(angle)
			places[options[i].id] = angle
		main.dial.close()


## The smallest world offers the longest list.
func test_menu_buttons_never_overlap() -> void:
	for id: String in ["haven", "anvil", "prism"]:
		var sim := Play.rich()
		Play.unlock_all(sim)
		var world := sim.db.world(id).index
		sim.worlds[world].colonized = true
		await _play(sim, world)
		main.dial.world = world
		main.dial.slot = 1
		main.dial._building = "assembler"
		main.dial._open = 0.0
		main.dial._show(Dial.Page.RECIPE)
		await _frames(30)
		var buttons := main.dial._buttons
		assert_int(buttons.size()).is_equal(11)
		for i in buttons.size():
			var next := buttons[(i + 1) % buttons.size()]
			assert_float(_middle(buttons[i]).distance_to(_middle(next))).override_failure_message("%s: buttons %d and the next touch" % [id, i]).is_greater((buttons[i].size.x + next.size.x) * 0.5)


func test_settle_connect_and_add_ships() -> void:
	var sim := Play.rich()
	Play.unlock_all(sim)
	await _play(sim, -1)
	await _click(_world(1))
	assert_int(main.space.rig.focus).is_equal(1)
	main.space.rig.focus_on(1, true)
	await _frames(5)
	await _click(_middle(main.hud.colony_card._button))
	sim.advance(120.0)
	assert_bool(sim.worlds[1].colonized).is_true()
	await _click(_middle(main.hud._system))
	assert_int(main.space.rig.focus).is_equal(-1)
	main.space.rig._zoom_now = main.space.rig.target_zoom()
	main.space.rig._offset = Vector2.ZERO
	await _frames(3)
	await _drag(_world(0), _world(1))
	assert_int(sim.fleet.links.size()).is_equal(1)
	await _click(main.space.rig.to_screen(main.space.lanes.knob(0)))
	var lanes: LanePanel = main.guide.lanes
	assert_int(lanes.link).is_equal(0)
	await _frames(5)
	var before := sim.fleet.ships_on(0) + sim.queue.pending_ships()
	await _click(_middle(lanes._plus))
	assert_int(sim.fleet.ships_on(0) + sim.queue.pending_ships()).is_equal(before + 1)
	await _click(_middle(lanes._minus))
	assert_int(sim.fleet.ships_on(0)).is_less_equal(before)


func test_events_and_surge_answer_to_clicks() -> void:
	var sim := Play.after(1500.0)
	sim.events.comet = {}
	sim.events._next_comet = sim.tick
	sim.advance(3.0)
	await _play(sim, -1)
	assert_dict(sim.events.comet).is_not_empty()
	await _click(main.space.rig.to_screen(main.space.sky.comet_position()))
	assert_int(sim.events.comet.get("probe", -1)).is_greater(0)
	sim.events._spawn_meteors()
	main.space.rig.focus_on(sim.events.meteors["world"], true)
	await _frames(3)
	await _click(main.space.rig.to_screen(main.space.sky.meteor_position(0)))
	assert_bool(sim.events.meteors["rocks"][0]["done"]).is_true()
	sim.surge.charges = 1
	main.hud._surge.visible = true
	await _key(KEY_F)
	assert_int(sim.worlds[main.space.rig.focus].surge_until).is_greater(sim.tick)


func test_a_surge_that_cannot_be_used_asks_again() -> void:
	var sim := Play.rich()
	Play.unlock_all(sim)
	sim.surge.charges = 2
	await _play(sim)
	main.space.show_system()
	await _frames(60)
	assert_bool(sim.use_surge(Sim.HOME)).is_true()
	await _click(_middle(main.hud._surge))
	assert_bool(main.space.aiming_surge).is_true()
	await _click(_world(Sim.HOME))
	assert_bool(main.space.aiming_surge).override_failure_message("still looking for a world").is_true()
	assert_int(main.space.rig.focus).is_equal(-1)
	assert_int(sim.surge.charges).is_equal(1)
	await _click(Vector2(400, 900))
	assert_bool(main.space.aiming_surge).is_false()


func test_the_open_panel_faces_the_player() -> void:
	var sim := Play.rich()
	Play.unlock_all(sim)
	await _play(sim)
	main.space.show_system()
	var sun := main.space.sun
	for panel in [0, 7, 19, 31]:
		sim.dyson.panels = panel
		await _frames(150)
		var center := Vector3.ZERO
		for corner in sun._faces[panel]:
			center += corner
		var seen := Basis(Vector3.UP, sun._spin) * SunView.TILT * center
		assert_float(seen.z).override_failure_message("panel %d is hidden behind the star" % panel).is_greater(0.0)


func test_keys_wheel_and_settings() -> void:
	var sim := Play.after(900.0)
	await _play(sim)
	await _key(KEY_SPACE)
	assert_bool(main.session.paused).is_true()
	await _click(_middle(main.hud._pause))
	assert_bool(main.session.paused).is_false()
	await _move(SCREEN * 0.5)
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	assert_int(main.space.rig.focus).is_equal(-1)
	await _key(KEY_1)
	assert_int(main.space.rig.focus).is_equal(0)
	await _click(Vector2(400, 540), MOUSE_BUTTON_RIGHT)
	assert_int(main.space.rig.focus).is_equal(-1)
	await _key(KEY_R)
	assert_bool(main.chart.visible).is_true()
	await _key(KEY_ESCAPE)
	assert_bool(main.chart.visible).is_false()
	await _key(KEY_ESCAPE)
	assert_bool(main.settings.visible).is_true()
	await _frames(5)
	var height := main.settings._panel.size.y
	await _key(KEY_ESCAPE)
	assert_bool(main.settings.visible).is_false()
	await _key(KEY_ESCAPE)
	assert_float(main.settings._panel.size.y).is_equal_approx(height, 0.5)
	await _key(KEY_ESCAPE)


func test_escape_closes_the_lane_card_first() -> void:
	await _play(Play.after(900.0), -1)
	await _click(main.space.rig.to_screen(main.space.lanes.knob(0)))
	assert_bool(main.lanes.is_open()).is_true()
	await _frames(5)
	assert_bool(Rect2(Vector2.ZERO, SCREEN).encloses(main.lanes._panel.get_global_rect())).is_true()
	await _key(KEY_ESCAPE)
	assert_bool(main.lanes.is_open()).is_false()
	assert_bool(main.settings.visible).is_false()


func test_edges_of_the_screen_stay_in_view() -> void:
	for seconds: float in [900.0, 4000.0]:
		await _play(Play.after(seconds))
		await _frames(5)
		for control: Control in main.hud.get_children():
			if control.is_visible_in_tree() and control.size.x > 0.0:
				assert_bool(Rect2(Vector2.ZERO, SCREEN).grow(1.0).encloses(control.get_global_rect())).override_failure_message("%s at %s" % [control.name, control.get_global_rect()]).is_true()


func test_the_goal_button_calls_the_hand() -> void:
	var sim := Sim.new()
	await _play(sim)
	await _click(_middle(main.hud._goal))
	await _frames(5)
	assert_dict(main.guide._intention).is_not_empty()
	assert_dict(main.guide._target).is_not_empty()


func test_a_loaded_seed_ship_leaves_when_it_is_told_to() -> void:
	var sim := Play.after(900.0)
	sim.dyson.panels = sim.dyson.total_panels()
	sim.goals.current = sim.db.goals.size()
	sim.advance(1.0)
	var circuit := sim.db.item("circuit").index
	sim.voyages.cargo = {circuit: 100.0}
	sim.voyages.loaded = {circuit: 99.0}
	await _play(sim)
	await _click(_middle(main.hud._goal))
	assert_int(sim.voyages.launched).override_failure_message("the hold is not full").is_equal(0)
	sim.voyages.loaded = {circuit: 100.0}
	await _frames(5)
	assert_bool(main.hud._goal.calling).is_true()
	assert_int(sim.voyages.launched).is_equal(0)
	await _click(_middle(main.hud._goal))
	assert_int(sim.voyages.launched).is_equal(1)
	assert_bool(main.hud._goal.calling).is_false()
	var lit := []
	main.space.backdrop.seeds.arrived.connect(func(number: int) -> void: lit.append(number))
	await get_tree().create_timer(SeedSky.FLIGHT + 0.3).timeout
	assert_array(lit).is_equal([1])


func test_the_title_shows_a_finished_sphere_as_its_own() -> void:
	var sim := Play.after(900.0)
	sim.dyson.panels = sim.dyson.total_panels()
	sim.goals.current = sim.db.goals.size()
	sim.advance(1.0)
	sim.voyages.cargo = {sim.db.item("circuit").index: 100.0}
	await _play(sim)
	await _frames(5)
	assert_bool(main.hud._hold.visible).is_true()
	main.session.saving_enabled = true
	main.session.save()
	main.show_title()
	await _frames(5)
	assert_bool(main.session.sim.dyson.is_complete()).is_true()
	assert_bool(main.session.saving_enabled).is_false()
	assert_bool(main.finale.visible).is_false()
	main.continue_game()
	await _frames(5)
	assert_bool(main.session.sim.dyson.is_complete()).is_true()
	assert_int(main.hud.stock._order.size()).is_greater(3)


func test_starting_over_by_accident_loses_nothing() -> void:
	var sim := Play.after(600.0)
	main.session.store.save(sim, Time.get_unix_time_from_system())
	main.show_title()
	await _frames()
	var again := _middle(main.title._new)
	await _click(again)
	await _click(again)
	assert_bool(main.on_title).is_false()
	assert_float(main.session.sim.time()).is_less(5.0)
	main.session.save()
	main.show_title()
	await _frames()
	assert_int(main.title.earlier.size()).is_equal(1)
	var shelf := main.title._shelf.get_child(1).get_child(0) as Medallion
	await _click(_middle(shelf))
	assert_bool(main.on_title).is_false()
	assert_float(main.session.sim.time()).is_greater_equal(sim.time())
	sim.dispose()


func test_holding_the_button_keeps_digging() -> void:
	var sim := Sim.new()
	await _play(sim)
	var view := main.space.worlds[Sim.HOME]
	await _move(main.space.rig.to_screen(view.position + view.slot_position(0) * 1.1))
	await _button(true)
	for i in 5:
		main.space._dig(SpaceView.DIG_EVERY)
	await _button(false)
	assert_float(sim.economy.home_stock(sim.slot_at(Sim.HOME, 0).deposit)).is_greater_equal(6.0)
	assert_int(main.space._digging).is_equal(-1)


func test_the_hand_does_not_wander() -> void:
	var sim := Play.after(2400.0)
	await _play(sim)
	main.guide._reconsider({"do": "upgrade", "world": 0, "slot": 1})
	main.guide._reconsider({"do": "upgrade", "world": 0, "slot": 3})
	assert_int(main.guide._intention["slot"]).is_equal(1)
	sim.links_changed.emit()
	main.guide._reconsider({"do": "upgrade", "world": 0, "slot": 3})
	assert_int(main.guide._intention["slot"]).is_equal(3)


func test_leaving_a_game_lets_go_of_it() -> void:
	await _play(Play.after(300.0))
	var left: WeakRef = weakref(main.session.sim)
	main.show_title()
	await _frames()
	assert_object(left.get_ref()).is_null()


func test_lane_buttons_never_cover_each_other() -> void:
	var sim := Play.after(2700.0)
	await _play(sim, -1)
	var lanes := main.space.lanes
	assert_int(sim.fleet.links.size()).is_greater(4)
	for moment in 40:
		sim.advance(20.0)
		lanes._spread()
		lanes._slide = lanes._goal.duplicate()
		for i in sim.fleet.links.size():
			for other in i:
				var gap := lanes.knob(i).distance_to(lanes.knob(other)) * main.space.rig.current_zoom()
				assert_float(gap).override_failure_message("buttons %d and %d at %d s" % [i, other, int(sim.time())]).is_greater(LaneKnobs.RADIUS * 2.0)


func test_worlds_out_of_sight_rest_and_come_back_whole() -> void:
	var sim := Play.after(4000.0)
	await _play(sim)
	var views := main.space.worlds
	var away: Array[WorldView] = []
	for view in views:
		if view.state.colonized and not view.is_on_screen():
			away.append(view)
	assert_int(away.size()).is_greater(1)
	assert_bool(views[Sim.HOME].visible).is_true()
	var slot := -1
	for i in away[0].state.slots.size():
		if not away[0].state.slots[i].is_empty():
			slot = i
	for view in away:
		assert_bool(view.visible).is_false()
	# What changed meanwhile stands there; it does not perform on arrival.
	sim.building_changed.emit(away[0].index, slot, "upgraded")
	sim.building_changed.emit(away[0].index, slot, "built")
	assert_float(away[0].slots[slot]._flash).is_equal(0.0)
	assert_float(away[0].slots[slot]._drop).is_equal(1.0)
	main.space.rig.focus_on(away[0].index, true)
	await _frames(5)
	assert_bool(away[0].visible).is_true()
	assert_int(away[0].slots.size()).is_equal(away[0].state.slots.size())
	main.space.show_system()
	main.space.rig._zoom_now = main.space.rig.target_zoom()
	main.space.rig._offset = Vector2.ZERO
	await _frames(5)
	for view in views:
		if view.state.colonized:
			assert_bool(view.visible).is_true()


func test_the_coming_alignment_draws_only_what_is_on_the_screen() -> void:
	await _play(Play.after(1500.0))
	var beam := main.space.beam
	for angle: float in [0.0, 0.7, 1.9, 3.0]:
		beam._coming_angle = angle
		assert_int(beam.dots().size()).is_less(100)
	# From afar the whole line is there, on both sides of the star.
	main.space.show_system()
	main.space.rig._zoom_now = main.space.rig.target_zoom()
	main.space.rig._offset = Vector2.ZERO
	await _frames(5)
	beam._coming_angle = 0.4
	var dots := beam.dots()
	assert_int(dots.size()).is_between(12, 100)
	assert_bool(dots[0].dot(dots[-1]) < 0.0).is_true()


func test_asking_what_to_do_is_always_answered() -> void:
	var sim := Play.after(900.0)
	await _play(sim)
	# One blueprint fills by itself and nothing else is worth an order.
	var entry := Blueprint.new()
	entry.kind = Blueprint.Kind.UPGRADE
	entry.world = Sim.HOME
	entry.slot = 0
	entry.building = sim.slot_at(Sim.HOME, 0).building
	entry.cost = {sim.db.item("plate").index: 5000.0}
	sim.queue.entries = [entry]
	main.guide._advisor = _Silent.new(sim)
	await _frames(5)
	await _click(_middle(main.hud._goal))
	await _frames(20)
	assert_bool(main.guide._target.get("wait", false)).is_true()
	assert_vector(main.guide._target["at"]).is_equal(_middle(main.hud.blueprint_button(entry.id)))
	sim.queue.entries = []
	await _frames(20)
	assert_bool(main.guide._target.has("at")).override_failure_message("something is always shown").is_true()


## An advisor with nothing to say.
class _Silent extends Advisor:
	func advise() -> Dictionary:
		return {}


func test_the_hand_leads_to_the_end_of_the_way() -> void:
	var sim := Play.after(2400.0)
	await _play(sim)
	var guide := main.guide
	guide._summoned = 1.0
	guide._reconsider({"do": "upgrade", "world": 1, "slot": 0})
	guide._held = Guide.HOLD - 0.05
	guide._alpha = 1.0
	main.space.rig.focus_on(1, true)
	await _frames(2)
	assert_float(guide._held).is_less(1.0)
	assert_float(guide._summoned).is_greater(Guide.LED - 1.0)


func test_a_new_lane_asks_for_its_ship() -> void:
	var sim := Play.rich()
	Play.unlock_all(sim)
	sim.colonize(1)
	sim.advance(120.0)
	# The ship that came with the world is gone.
	sim.fleet.ships.clear()
	await _play(sim, -1)
	await _drag(_world(0), _world(1))
	assert_int(sim.fleet.links.size()).is_equal(1)
	assert_int(sim.queue.entries.size() + sim.fleet.ships_on(0)).is_equal(1)


func test_the_last_star_of_all_makes_the_sky_sing() -> void:
	var sim := Play.after(900.0)
	sim.dyson.panels = sim.dyson.total_panels()
	sim.goals.current = sim.db.goals.size()
	sim.voyages.launched = Voyages.total_stars() - 1
	sim.advance(1.0)
	var circuit := sim.db.item("circuit").index
	sim.voyages.cargo = {circuit: 100.0}
	sim.voyages.loaded = {circuit: 100.0}
	await _play(sim)
	Engine.time_scale = 6.0
	await _click(_middle(main.hud._goal))
	assert_int(sim.voyages.launched).is_equal(Voyages.total_stars())
	await get_tree().create_timer(SeedSky.FLIGHT + 1.5).timeout
	assert_bool(main.chorus.visible).is_true()
	assert_float(main.hud.modulate.a).is_less(0.2)
	await get_tree().create_timer(SeedSky.SLOW_NOTE * Voyages.total_stars() + 8.0).timeout
	Engine.time_scale = 1.0
	assert_float(main.chorus._gathered()).is_equal(1.0)
	await _click(SCREEN * 0.5)
	assert_bool(main.chorus.visible).is_false()
	assert_float(main.hud.modulate.a).is_equal(1.0)
	assert_bool(main.space.lanes.visible).is_true()


## Following must not keep a hint alive that an order has just used up.
func test_a_used_up_hint_is_not_held() -> void:
	var sim := Play.after(2400.0)
	await _play(sim)
	var guide := main.guide
	guide._reconsider({"do": "upgrade", "world": 0, "slot": 1})
	guide._alpha = 1.0
	sim.links_changed.emit()
	main.dial.open(Sim.HOME, 3)
	guide._follow()
	guide._reconsider({"do": "upgrade", "world": 0, "slot": 5})
	assert_int(guide._intention["slot"]).is_equal(5)
	# Nor may opening and closing menus keep one for ever.
	var held := 0.0
	while held < Guide.LONGEST + 2.0:
		guide._held += 1.0
		guide._adopted += 1.0
		held += 1.0
		if main.dial.is_open():
			main.dial.close()
		else:
			main.dial.open(Sim.HOME, 3)
		guide._alpha = 1.0
		guide._follow()
	guide._held += Guide.HOLD
	guide._reconsider({"do": "upgrade", "world": 0, "slot": 7})
	assert_int(guide._intention["slot"]).is_equal(7)


func test_giving_up_a_blueprint_under_an_open_menu() -> void:
	var sim := Play.after(900.0)
	await _play(sim)
	var empty := -1
	for i in sim.worlds[Sim.HOME].slots.size():
		if not sim.slot_at(Sim.HOME, i).is_empty() and sim.slot_at(Sim.HOME, i).deposit < 0:
			empty = i
	sim.queue.entries = []
	sim.demolish(Sim.HOME, empty)
	for item in sim.db.items:
		sim.economy.take(Sim.HOME, item.index, sim.economy.home_stock(item.index))
	var entry := sim.build(Sim.HOME, empty, "smelter", sim.recipes_for("smelter")[0].id)
	assert_object(entry).is_not_null()
	main.dial.open(Sim.HOME, empty)
	await _frames(3)
	assert_bool(sim.slot_at(Sim.HOME, empty).is_empty()).is_true()
	assert_int(main.dial.page).is_equal(Dial.Page.INSPECT)
	sim.cancel_blueprint(entry.id)
	await _frames(3)
	assert_int(main.dial.page).is_equal(Dial.Page.BUILD)
	assert_int(main.dial._buttons.size()).is_greater(0)
	# The same for a machine that goes while its recipes are shown.
	main.dial.close()
	var maker := -1
	for i in sim.worlds[Sim.HOME].slots.size():
		if sim.slot_at(Sim.HOME, i).building == "smelter":
			maker = i
	main.dial.open(Sim.HOME, maker)
	main.dial._show(Dial.Page.RECIPE)
	sim.demolish(Sim.HOME, maker)
	await _frames(3)
	assert_int(main.dial.page).is_not_equal(Dial.Page.RECIPE)
