extends GdUnitTestSuite
## The real main scene without a screen: start, open everything, come back.

const FOLDER := "user://test_front"

var main: Main


func before_test() -> void:
	Main.save_directory = FOLDER
	main = auto_free(Main.new())
	add_child(main)


func after_test() -> void:
	main.session.saving_enabled = false
	remove_child(main)
	Main.save_directory = "user://saves"
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + "/" + file)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func test_title_then_new_game_then_menus() -> void:
	await _frames(5)
	assert_bool(main.on_title).is_true()
	main.new_game()
	await _frames(10)
	assert_bool(main.on_title).is_false()
	main.space.rig.focus_on(0, true)
	for slot: int in [0, 1]:
		main.dial.open(0, slot)
		await _frames(4)
		assert_bool(main.dial.is_open()).is_true()
		main.dial.close()
	main.chart.open()
	await _frames(4)
	main.chart.close()
	main.settings.open(true)
	await _frames(3)
	assert_bool(main.session.held).is_true()
	main.settings.close()
	await _frames(3)
	assert_bool(main.session.held).is_false()


func test_saved_game_continues_with_a_time_lapse() -> void:
	var sim := Play.after(1500.0)
	main.session.store.save(sim, Time.get_unix_time_from_system() - 1800.0)
	var tick := sim.tick
	sim.dispose()
	main.continue_game()
	assert_bool(main.time_lapse.visible).is_true()
	while main.session.pending > 0:
		main.time_lapse._process(0.5)
	assert_int(main.session.sim.tick - tick).is_between(17990, 18010)
	await _frames(3)


func test_every_state_of_the_game_draws() -> void:
	for seconds: float in [200.0, 1500.0, 4000.0]:
		main._enter(Play.after(seconds))
		main.session.saving_enabled = false
		for world in main.session.sim.worlds:
			if world.colonized:
				main.space.rig.focus_on(world.index, true)
				await _frames(3)
		main.space.show_system()
		await _frames(5)


func test_sphere_completion_plays_the_finale() -> void:
	var sim := Sim.new()
	Play.unlock_all(sim)
	sim.dyson.panels = sim.dyson.total_panels() - 1
	sim.rebuild()
	main._enter(sim)
	main.session.saving_enabled = false
	sim.economy.native.add_stock(sim.economy.dyson_cell, 1e6)
	sim.advance(1.0)
	assert_bool(main.finale.visible).is_true()
	for i in 80:
		main.finale._process(0.15)
	await _frames(2)
	assert_bool(main.finale._struck).is_true()


func test_a_panel_seen_from_the_edge_is_not_filled() -> void:
	var flat := PackedVector2Array([Vector2(0, -80), Vector2(0.0001, -20), Vector2(0, 60), Vector2(0.0002, 90), Vector2(0, 100)])
	assert_bool(SunView.has_area(flat)).is_false()
	assert_bool(SunView.has_area(PackedVector2Array([Vector2.ZERO, Vector2(40, 0), Vector2(40, 40), Vector2(0, 40)]))).is_true()
	assert_bool(SunView.has_area(PackedVector2Array([Vector2.ZERO, Vector2(0, 40), Vector2(40, 40), Vector2(40, 0)]))).is_true()
